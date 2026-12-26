#!/usr/bin/env python3
"""Make a reel pack's download file and its packs.json entry (chunk P4, D-0073, FORMAT-2 §13.6). Builds files only:
it uploads nothing and makes no release.

    python3 scripts/make-pack-list.py "Ethan Frome" --out <folder>
    python3 scripts/make-pack-list.py "Ethan Frome" --out <folder> --base-url file:///<folder>/   # a local list (Debug)
    python3 scripts/make-pack-list.py "Ethan Frome" --out <folder> --needs 1.1.0   # the list's lowest Staged version

The pack is read from HouseStyle's export/packs/ beside the main checkout (as bundle-packs.py does), or from --from.
It is checked with bundle-packs.py's own checks first (plain files, MANIFEST.json, no licence, no tools paths), and
refused, writing nothing, if any fails.

Writes, in --out:
- `<id>-<version>.stagedreel.zip`: one zip of the `<Title>.stagedreel` folder. The same pack always gives the same
  bytes: entries sorted, every time 1980-01-01, folders 0755 and files 0644 (unix), deflated.
- `packs.json` (`pack-list/1`): the entry for this pack, added or replacing one with the same id; other entries kept.

Each entry: id, version, title, credit, needs (--needs, else the pack's own), lengths (length and seconds), size, sha256, url (--base-url plus the
file's name; the default is the official list's release, https://github.com/Big-Shame-Software/Staged/releases/download/packs/).
Prints the file's size and sha256. Exit 0 made, 1 refused, 2 usage.
"""
import hashlib
import importlib.util
import json
import os
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
OFFICIAL_BASE = "https://github.com/Big-Shame-Software/Staged/releases/download/packs/"
LIST_FORMAT = "pack-list/1"
FIXED_TIME = (1980, 1, 1, 0, 0, 0)


def bundle_packs():
    spec = importlib.util.spec_from_file_location("bundle_packs", os.path.join(HERE, "bundle-packs.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def usage(msg=None):
    if msg:
        print(f"make-pack-list: {msg}", file=sys.stderr)
    print('usage: make-pack-list.py <pack name> --out <folder> [--from <folder>] [--base-url <url ending />] [--needs <version>]',
          file=sys.stderr)
    return 2


def make_zip(pack, dest):
    """One zip of the pack folder, the folder's own name at the top, reproducible."""
    top = os.path.basename(os.path.normpath(pack))
    entries = []
    for dirpath, dirnames, filenames in os.walk(pack):
        dirnames.sort()
        rel = os.path.relpath(dirpath, pack)
        base = top if rel == "." else top + "/" + rel.replace(os.sep, "/")
        entries.append((base + "/", None))
        for f in sorted(filenames):
            entries.append((base + "/" + f, os.path.join(dirpath, f)))
    entries.sort(key=lambda e: e[0])
    with zipfile.ZipFile(dest, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name, path in entries:
            info = zipfile.ZipInfo(name, date_time=FIXED_TIME)
            info.create_system = 3
            if path is None:
                info.external_attr = (0o40755 << 16) | 0x10
                info.compress_type = zipfile.ZIP_STORED
                z.writestr(info, b"")
            else:
                info.external_attr = 0o100644 << 16
                info.compress_type = zipfile.ZIP_DEFLATED
                with open(path, "rb") as fh:
                    z.writestr(info, fh.read())


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main(argv):
    args, opts, i = [], {}, 0
    while i < len(argv):
        a = argv[i]
        if a in ("--out", "--from", "--base-url", "--needs"):
            if i + 1 >= len(argv):
                return usage(f"{a} needs a value")
            opts[a] = argv[i + 1]
            i += 2
        elif a.startswith("--"):
            return usage(f"unknown option {a}")
        else:
            args.append(a)
            i += 1
    if len(args) != 1 or "--out" not in opts:
        return usage()
    name = args[0]
    if name.endswith(".stagedreel"):
        name = name[: -len(".stagedreel")]
    if "/" in name or name in ("", ".", ".."):
        return usage("a pack name, not a path")
    base = opts.get("--base-url", OFFICIAL_BASE)
    if not base.endswith("/"):
        return usage("--base-url must end with /")
    needs = opts.get("--needs")
    if needs is not None and not all(p.isdigit() for p in needs.split(".")):
        return usage("--needs must be a version such as 1.1.0")

    bp = bundle_packs()
    source = opts.get("--from") or bp.default_source()
    pack = os.path.join(source, name + ".stagedreel")
    if not os.path.isdir(pack) or os.path.islink(pack):
        print(f"make-pack-list: no pack named {name} in the source folder", file=sys.stderr)
        return 1
    problems = bp.check(pack)
    if problems:
        bp.report(name, problems)
        return 1

    with open(os.path.join(pack, "pack.json"), encoding="utf-8") as fh:
        info = json.load(fh)
    out = opts["--out"]
    os.makedirs(out, exist_ok=True)
    file_name = f"{info['id']}-{info['version']}.stagedreel.zip"
    dest = os.path.join(out, file_name)
    fd, tmp = tempfile.mkstemp(dir=out, prefix=".make-", suffix=".zip")
    os.close(fd)
    try:
        make_zip(pack, tmp)
        os.replace(tmp, dest)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)

    entry = {
        "id": info["id"],
        "version": info["version"],
        "title": info["title"],
        "credit": info.get("credit"),
        "needs": needs or info.get("needs"),
        "lengths": [{"length": l["length"], "seconds": l["seconds"]} for l in info.get("lengths", [])],
        "size": os.path.getsize(dest),
        "sha256": sha256(dest),
        "url": base + file_name.replace(" ", "%20"),
    }
    entry = {k: v for k, v in entry.items() if v is not None}

    list_path = os.path.join(out, "packs.json")
    packs = []
    if os.path.exists(list_path):
        with open(list_path, encoding="utf-8") as fh:
            old = json.load(fh)
        if old.get("format") != LIST_FORMAT:
            print("make-pack-list: the existing packs.json isn't pack-list/1; nothing changed there", file=sys.stderr)
            return 1
        packs = [p for p in old.get("packs", []) if p.get("id") != entry["id"]]
    packs.append(entry)
    packs.sort(key=lambda p: p["id"])
    with open(list_path + ".tmp", "w", encoding="utf-8") as fh:
        json.dump({"format": LIST_FORMAT, "packs": packs}, fh, indent=2, ensure_ascii=False)
        fh.write("\n")
    os.replace(list_path + ".tmp", list_path)

    print(f"made: {file_name}, {entry['size']} bytes, sha256 {entry['sha256']}")
    print(f"list: packs.json, {len(packs)} pack(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
