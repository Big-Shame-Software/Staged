#!/usr/bin/env python3
"""Copy the starter set's reel packs from HouseStyle into Resources/Packs/ (chunk P3, D-0048, FORMAT-2 §13).

The app bundles every pack in Resources/Packs/ and reads it in place. This repo is public, so only packs with no
licence may enter it: a pack whose pack.json or catalogue names a licence is refused, and nothing is written.

    python3 scripts/bundle-packs.py                 # the starter set (STARTER below), from HouseStyle's export
    python3 scripts/bundle-packs.py "<Title>" ...   # named packs (with or without ".stagedreel")
    python3 scripts/bundle-packs.py --verify        # check the packs already in Resources/Packs/, copy nothing

Options: --from <folder> (default: HouseStyle's export/packs/, beside the main checkout), --to <folder> (default:
Resources/Packs/). Each pack is checked before it is copied, and the copy is checked again before it replaces an older
one; a refused pack leaves the destination as it was. The checks:

- the pack is a folder of plain files and folders: no symlinks, no other kinds of file;
- MANIFEST.json (`reel-pack-manifest/1`) lists every other file, and every SHA-256 matches;
- pack.json is `reel-pack/1` with `"licence": null`; no JSON key names a licence or copyright, no JSON object has a
  key twice, and no file mentions a licence or rights at all (pack.json's own `"licence": null` aside, and the text of
  a reel's own top-level `rights.notice`, Staged D-0058, which says where a public-domain reel may still be protected);
- no file names a path in HouseStyle's tools (`emberley/` or `api-test/`): HouseStyle's export strips those before
  anything reaches Staged (its D-0089), and they must not enter the public repo.

`StageRender --check <pack>` runs the app's own checks (FORMAT-2 13.5); the tests run them on every bundled pack.
Exit 0 when every pack passes, 1 when one is refused, 2 on a usage error. Only the standard library is used.
"""
import hashlib
import re
import json
import os
import shutil
import stat
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PACKS = os.path.join(ROOT, "Resources", "Packs")
# The owner's choice (FORMAT-2 13, "only Plan 9 ships in the app"), and Street Scene, 1.0's flagship reel (D-0021, chunk
# 7): every other pack arrives as an added pack. Ethan Frome left the bundle in P5: it is the first download in
# File > Get More Reels (make-pack-list.py).
STARTER = ["Plan 9 from Outer Space", "Street Scene"]
SUFFIX = ".stagedreel"
LICENCE_KEYS = ("licen", "copyright")
# words that name a licence or rights anywhere in a file's bytes (lower case); pack.json's own `"licence": null` is allowed
LICENCE_WORDS = (b"licen", b"copyright", b"creative commons", b"creativecommons", b"spdx", b"all rights reserved", b"cc by")
ALLOWED_NULL = re.compile(rb'"licence"\s*:\s*null')
# HouseStyle's private tools folders, also as JSON may write them ("emberley\\/")
TOOL_PATHS = (b"emberley/", b"api-test/", b"emberley\\/", b"api-test\\/")


def default_source():
    """HouseStyle's export/packs/ beside the main checkout (also right from inside a worktree)."""
    try:
        common = subprocess.run(["git", "-C", ROOT, "rev-parse", "--path-format=absolute", "--git-common-dir"],
                                capture_output=True, text=True, check=True).stdout.strip()
        main = os.path.dirname(common)
    except (OSError, subprocess.CalledProcessError):
        main = ROOT
    return os.path.normpath(os.path.join(main, "..", "HouseStyle", "export", "packs"))


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def walk(pack):
    """Every file under the pack, as a path relative to it, and the problems found on the way (links, odd kinds)."""
    files, problems = [], []
    for dirpath, dirnames, filenames in os.walk(pack, followlinks=False):
        for name in sorted(dirnames + filenames):
            full = os.path.join(dirpath, name)
            rel = os.path.relpath(full, pack)
            mode = os.lstat(full).st_mode
            if stat.S_ISLNK(mode):
                problems.append(f"{rel}: is a symlink")
            elif stat.S_ISREG(mode):
                files.append(rel)
            elif not stat.S_ISDIR(mode):
                problems.append(f"{rel}: is not a plain file or folder")
        dirnames[:] = [d for d in dirnames if not os.path.islink(os.path.join(dirpath, d))]
    return sorted(files), problems


def licences(value, where):
    """Every licence named in a JSON value: (where, text) for each non-null key that names a licence or a copyright
    (`licence`, `license_text`, `licenceUrl`, `copyright`, …)."""
    found = []
    if isinstance(value, dict):
        for k, v in value.items():
            if any(w in k.lower() for w in LICENCE_KEYS) and v not in (None, ""):
                found.append((where, str(v)))
            else:
                found.extend(licences(v, where))
    elif isinstance(value, list):
        for v in value:
            found.extend(licences(v, where))
    return found


def no_duplicates(pairs):
    keys = [k for k, _ in pairs]
    if len(keys) != len(set(keys)):
        raise ValueError("a key appears twice in one object")
    return dict(pairs)


def read_json(pack, rel, problems):
    try:
        with open(os.path.join(pack, rel), "rb") as f:
            return json.load(f, object_pairs_hook=no_duplicates)
    except (OSError, ValueError) as e:
        problems.append(f"{rel}: can't be read ({e.__class__.__name__})")
        return None


def notice_bytes(data):
    """The bytes of a reel's top-level `rights.notice` string as the file writes it (with its quotes), or None.

    Only that one string is spared the word scan (D-0058): a `rights` anywhere else, and every other field, is scanned.
    A notice written in an escaping this can't find is not spared, so the pack is refused rather than let through."""
    try:
        top = json.loads(data, object_pairs_hook=no_duplicates)
    except ValueError:
        return None
    rights = top.get("rights") if isinstance(top, dict) else None
    notice = rights.get("notice") if isinstance(rights, dict) else None
    if not isinstance(notice, str):
        return None
    for form in (json.dumps(notice, ensure_ascii=False).encode("utf-8"), json.dumps(notice).encode("utf-8")):
        if data.count(form) >= 1:
            return form
    return None


def check(pack):
    """The problems with one pack; an empty list means it may be bundled."""
    if os.path.islink(pack):
        return ["the pack is a symlink"]
    if not os.path.isdir(pack):
        return ["the pack is not there, or is not a folder"]
    files, problems = walk(pack)
    if problems:
        return problems

    manifest = read_json(pack, "MANIFEST.json", problems)
    if manifest is not None:
        listed = manifest.get("files") if isinstance(manifest, dict) else None
        if not isinstance(manifest, dict) or manifest.get("format") != "reel-pack-manifest/1" or not isinstance(listed, dict):
            problems.append("MANIFEST.json: not a reel-pack-manifest/1 with a files table")
        else:
            present = set(files) - {"MANIFEST.json"}
            for rel in sorted(present - set(listed)):
                problems.append(f"{rel}: is not in MANIFEST.json")
            for rel in sorted(set(listed) - present):
                problems.append(f"{rel}: is in MANIFEST.json but not in the pack")
            for rel in sorted(present & set(listed)):
                if sha256(os.path.join(pack, rel)) != listed[rel]:
                    problems.append(f"{rel}: does not match MANIFEST.json")

    info = read_json(pack, "pack.json", problems)
    if isinstance(info, dict):
        if info.get("format") != "reel-pack/1":
            problems.append("pack.json: the format is not reel-pack/1")
        if "licence" not in info:
            problems.append('pack.json: has no "licence" key (an unlicensed pack says "licence": null)')
    elif info is not None:
        problems.append("pack.json: not a JSON object")
    named = licences(info, "pack.json")
    for rel in files:
        if rel != "pack.json" and rel.endswith((".json", ".reel")):
            named += licences(read_json(pack, rel, problems), rel)
    for rel in files:
        with open(os.path.join(pack, rel), "rb") as f:
            data = f.read()
        low = data.lower()
        for marker in TOOL_PATHS:
            if marker in low:
                problems.append(f"{rel}: names a path in HouseStyle's tools ({marker.decode().replace(chr(92), '')}); it must not enter this public repo")
                break
        if rel == "pack.json":
            low = ALLOWED_NULL.sub(b"", low)
        elif rel.endswith(".reel"):
            spared = notice_bytes(data)
            if spared is not None:
                low = data.replace(spared, b'""', 1).lower()
        for word in LICENCE_WORDS:
            if word in low:
                problems.append(f"{rel}: mentions a licence or rights (\"{word.decode()}\"); only unlicensed packs may enter this public repo")
                break
    for where, text in named:
        short = text if len(text) <= 60 else text[:57] + "..."
        problems.append(f"{where} names a licence ({short}); only unlicensed packs may enter this public repo")
    return problems


def report(name, problems):
    for p in problems:
        print(f"problem: {name}: {p}", file=sys.stderr)


def tree_hashes(folder):
    files, _ = walk(folder)
    return {rel: sha256(os.path.join(folder, rel)) for rel in files}


def bundle(source, dest_dir, name):
    """Checks and copies one pack; True when it is in place. A refusal writes nothing."""
    src = os.path.join(source, name)
    problems = check(src)
    if problems:
        report(name, problems)
        print(f"refused: {name}: {len(problems)} problem(s); nothing was copied", file=sys.stderr)
        return False
    made = not os.path.isdir(dest_dir)
    os.makedirs(dest_dir, exist_ok=True)
    dest = os.path.join(dest_dir, name)
    new = os.path.join(dest_dir, f".{name}.new-{os.getpid()}")
    old = os.path.join(dest_dir, f".{name}.old-{os.getpid()}")
    had, placed = os.path.lexists(dest), False
    try:
        shutil.rmtree(new, ignore_errors=True)
        shutil.copytree(src, new, symlinks=True, copy_function=shutil.copyfile)
        problems = check(new)
        if not problems and tree_hashes(new) != tree_hashes(src):
            problems = ["the copy differs from the source (it changed during the copy?)"]
        if problems:
            report(name, problems)
            print(f"refused: {name}: the copy failed its check; nothing was replaced", file=sys.stderr)
            return False
        if had:
            os.rename(dest, old)
        os.rename(new, dest)
        placed = True
    finally:
        # whatever happened (a refusal, an error, an interrupt), no work folder stays and the old copy is back
        shutil.rmtree(new, ignore_errors=True)
        if had and not placed and os.path.lexists(old) and not os.path.lexists(dest):
            os.rename(old, dest)
        if had and placed:
            shutil.rmtree(old, ignore_errors=True)
        if made and not placed:
            shutil.rmtree(dest_dir, ignore_errors=True)
    n = len(tree_hashes(dest))
    print(f"bundled: {name} ({n} files, manifest ok, no licence){' (replaced the older copy)' if had else ''}")
    return True


def main(argv):
    args, names, source, dest, verify = list(argv), [], None, PACKS, False
    while args:
        a = args.pop(0)
        if a in ("--from", "--to"):
            if not args:
                print(f"usage: {a} needs a folder", file=sys.stderr)
                return 2
            if a == "--from":
                source = os.path.abspath(args.pop(0))
            else:
                dest = os.path.abspath(args.pop(0))
        elif a == "--verify":
            verify = True
        elif a in ("-h", "--help"):
            print(__doc__)
            return 0
        elif a.startswith("-"):
            print(f"usage: unknown option {a}", file=sys.stderr)
            return 2
        else:
            if os.path.basename(a) != a or a in (".", "..") or a.startswith("."):
                print(f"usage: {a} is not a pack name (a plain folder name, no path)", file=sys.stderr)
                return 2
            names.append(a if a.endswith(SUFFIX) else a + SUFFIX)

    if verify:
        if names or source:
            print("usage: --verify takes no pack names and no --from", file=sys.stderr)
            return 2
        # every entry counts, dot-names too: the app bundles the folder whole, so a leftover work folder would ship
        found = sorted(os.listdir(dest)) if os.path.isdir(dest) else []
        bad = 0
        for name in found:
            if name.startswith(".") or not name.endswith(SUFFIX):
                problems = ["is not a .stagedreel pack (a leftover work folder or a stray file?)"]
            else:
                problems = check(os.path.join(dest, name))
            if problems:
                report(name, problems)
                bad += 1
            else:
                print(f"ok: {name}")
        print(f"verify: {len(found)} pack(s), {bad} refused")
        return 1 if bad else 0

    source = source or default_source()
    if not os.path.isdir(source):
        print(f"usage: no source folder {source} (give --from)", file=sys.stderr)
        return 2
    ok = [bundle(source, dest, n) for n in (names or [n + SUFFIX for n in STARTER])]
    return 0 if all(ok) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
