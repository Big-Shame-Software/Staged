#!/usr/bin/env python3
"""Build the reel-pack fixtures in Tests/packs/ (chunk P2, FORMAT-2 §13, D-0043) from what Staged already bundles.

This script is the source of truth for every file under Tests/packs/: never edit them by hand. To rebuild them:

    (cd StageCore && swift build -c release --product StageRender)
    python3 scripts/make-pack-fixtures.py

It reads Tests/house/productions/{plan-9,stock}.reel and Tests/house/catalogue/, and writes:

- Tests/packs/plan-9.stagedreel: the good pack. Two lengths cut from Plan 9's bundled reel (trailer: introduction and
  sighting; summary: those plus washington and plan-nine). Plan 9 uses no house stock of its own, so two house stock
  drawings are placed in its scenes (a television in introduction, a saloon car in washington), marked `stock`; every
  plan-9 drawing is `specific`.
- Tests/packs/house-stock.stagedreel: a second good pack, one `full` length from the house stock reel, every drawing
  `stock`. It shares the television and the saloon car with Plan 9's pack (for the remove tests).
- Tests/packs/broken/<fault>.stagedreel: a copy of the good pack with one fault each (see FAULTS below).

The covers are drawn by StageRender (the first scene of the pack's first length, 1280 wide), so a renderer change
changes the cover bytes; nothing checks a cover's pixels. Only the standard library is used.
"""
import copy
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HOUSE = os.path.join(ROOT, "Tests", "house")
OUT = os.path.join(ROOT, "Tests", "packs")
RENDER = os.path.join(ROOT, "StageCore", ".build", "release", "StageRender")
DRAWING_CAP = 2_000_000          # HouseRecipe.maxBytes (D-0035)

FAULTS = [
    ("symlink", "a drawing is a symlink"),
    ("escape", "the trailer's reel path leaves the pack"),
    ("manifest", "the summary reel changed after the manifest was written"),
    ("spoilers", "the trailer is marked as giving the ending away"),
    ("missing-drawing", "a drawing the reels use is gone from the pack"),
    ("licensed-stock", "a stock drawing carries a licence"),
    ("stock-clash", "a newer version whose stock television has different contents under the same id"),
    ("over-cap", "a drawing over D-0035's 2,000,000-byte limit"),
]


def dump(obj):
    return json.dumps(obj, indent=1, ensure_ascii=False) + "\n"


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def write_manifest(pack):
    files = {}
    for dirpath, dirnames, filenames in os.walk(pack):
        dirnames.sort()
        for name in sorted(filenames):
            full = os.path.join(dirpath, name)
            rel = os.path.relpath(full, pack).replace(os.sep, "/")
            if rel == "MANIFEST.json" or os.path.islink(full):
                continue
            files[rel] = sha256(full)
    write(os.path.join(pack, "MANIFEST.json"), dump({"format": "reel-pack-manifest/1", "files": dict(sorted(files.items()))}))


def uses_of(scenes):
    seen = []
    for s in scenes:
        items = list(s.get("pieces", [])) + list((s.get("actors") or {}).values())
        for it in items:
            for u in (it.get("use"), (it.get("holds") or {}).get("use")):
                if u and u not in seen:
                    seen.append(u)
    return seen


def seconds_of(scene):
    per_actor = {}
    for a in scene.get("actions", []):
        per_actor[a.get("actor")] = per_actor.get(a.get("actor"), 0) + a.get("seconds", 3)
    return max([3] + list(per_actor.values()))


def cut(reel, ids, length):
    scenes = [copy.deepcopy(s) for s in reel["scenes"] if s["id"] in ids]
    places = {k: v for k, v in reel["places"].items() if k in {s["place"] for s in scenes}}
    out = {"format": reel["format"], "title": reel["title"], "credit": reel["credit"], "catalogue": "../catalogue",
           "places": places, "scenes": scenes}
    return out


def entries_by_recipe(catalogue):
    found = {}
    for p in catalogue["productions"]:
        for d in p["drawings"]:
            found[d["recipe"][len("recipes/"):-len(".json")]] = (p["id"], d)
    return found


def build_pack(path, pack_json, reels, cover_reel_length):
    """reels: {length: reel dict}. Copies every drawing the reels use from the bundled catalogue."""
    catalogue = load(os.path.join(HOUSE, "catalogue", "catalogue.json"))
    by_recipe = entries_by_recipe(catalogue)
    used = []
    for r in reels.values():
        for u in uses_of(r["scenes"]):
            if u not in used:
                used.append(u)
    productions = []
    for use in sorted(used):
        prod, entry = by_recipe[use]
        e = dict(entry)
        e["share"] = "stock" if use.startswith(("stock/", "house/")) else "specific"
        group = next((p for p in productions if p["id"] == prod), None)
        if group is None:
            group = {"id": prod, "drawings": []}
            productions.append(group)
        group["drawings"].append(e)
        src = os.path.join(HOUSE, "catalogue", "recipes", use + ".json")
        dst = os.path.join(path, "catalogue", "recipes", use + ".json")
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        shutil.copyfile(src, dst)
    write(os.path.join(path, "catalogue", "catalogue.json"),
          dump({"format": catalogue["format"], "about": "The drawings this pack's reels use (reel-pack/1).",
                "productions": productions}))
    for length, r in reels.items():
        write(os.path.join(path, "reels", length + ".reel"), dump(r))
    write(os.path.join(path, "pack.json"), dump(pack_json))
    # the cover: the first scene of the first length, drawn by StageRender at the player's 1280 width
    with tempfile.TemporaryDirectory() as tmp:
        reel_path = os.path.join(path, "reels", cover_reel_length + ".reel")
        subprocess.run([RENDER, reel_path, tmp, "--t", "0"], check=True, stdout=subprocess.DEVNULL)
        first = reels[cover_reel_length]["scenes"][0]["id"]
        shutil.copyfile(os.path.join(tmp, first + ".png"), os.path.join(path, "cover.png"))
    write_manifest(path)


def length_entry(length, reel, spoilers):
    return {"length": length, "reel": "reels/%s.reel" % length, "seconds": sum(seconds_of(s) for s in reel["scenes"]),
            "spoilers": spoilers}


def edit_json(path, change):
    obj = load(path)
    change(obj)
    write(path, dump(obj))


def main():
    if not os.access(RENDER, os.X_OK):
        sys.exit("make-pack-fixtures: build StageRender first: (cd StageCore && swift build -c release --product StageRender)")
    for name in os.listdir(OUT) if os.path.isdir(OUT) else []:
        if name.endswith(".stagedreel") or name == "broken":
            shutil.rmtree(os.path.join(OUT, name))
    os.makedirs(OUT, exist_ok=True)

    # the good pack: Plan 9, trailer and summary
    plan9 = load(os.path.join(HOUSE, "productions", "plan-9.reel"))
    for s in plan9["scenes"]:
        if s["id"] == "introduction":
            s["pieces"].insert(0, {"use": "stock/interiors/television", "x": s["camera"]["x"] + 20, "y": 1745})
        if s["id"] == "washington":
            s["pieces"].insert(1, {"use": "stock/settings/saloon-car", "x": 900, "y": 1690})
    trailer = cut(plan9, ["introduction", "sighting"], "trailer")
    summary = cut(plan9, ["introduction", "sighting", "washington", "plan-nine"], "summary")
    good = os.path.join(OUT, "plan-9.stagedreel")
    build_pack(good, {
        "format": "reel-pack/1", "id": "plan-9", "version": 1, "title": plan9["title"], "credit": plan9["credit"],
        "licence": None, "needs": "0.1",
        "lengths": [length_entry("trailer", trailer, False), length_entry("summary", summary, True)],
    }, {"trailer": trailer, "summary": summary}, "trailer")

    # the second good pack: the house stock, one full length, all stock
    stock = load(os.path.join(HOUSE, "productions", "stock.reel"))
    full = cut(stock, [s["id"] for s in stock["scenes"]], "full")
    build_pack(os.path.join(OUT, "house-stock.stagedreel"), {
        "format": "reel-pack/1", "id": "house-stock", "version": 1, "title": stock["title"], "credit": stock["credit"],
        "licence": None, "needs": "0.1", "lengths": [length_entry("full", full, False)],
    }, {"full": full}, "full")

    # the broken packs: a copy of the good one with one fault each
    for fault, _ in FAULTS:
        p = os.path.join(OUT, "broken", fault + ".stagedreel")
        shutil.copytree(good, p, symlinks=True)
        recipes = os.path.join(p, "catalogue", "recipes")
        if fault == "symlink":
            target = os.path.join(recipes, "plan-9", "cast", "jeff-trent.json")
            os.remove(target)
            os.symlink("../../../../pack.json", target)
            continue    # the walk refuses before reading anything; the manifest is left as it was
        if fault == "escape":
            edit_json(os.path.join(p, "pack.json"),
                      lambda o: o["lengths"][0].update(reel="../../plan-9.stagedreel/reels/trailer.reel"))
        elif fault == "manifest":
            with open(os.path.join(p, "reels", "summary.reel"), "a", encoding="utf-8") as f:
                f.write("\n")
            continue    # the manifest is not rewritten: that is the fault
        elif fault == "spoilers":
            edit_json(os.path.join(p, "pack.json"), lambda o: o["lengths"][0].update(spoilers=True))
        elif fault == "missing-drawing":
            os.remove(os.path.join(recipes, "plan-9", "interiors", "bookcase.json"))
            def drop(o):
                for g in o["productions"]:
                    g["drawings"] = [d for d in g["drawings"] if d["recipe"] != "recipes/plan-9/interiors/bookcase.json"]
            edit_json(os.path.join(p, "catalogue", "catalogue.json"), drop)
        elif fault == "licensed-stock":
            edit_json(os.path.join(recipes, "stock", "interiors", "television.json"),
                      lambda o: o.update(licence="Drawn for a story; all rights reserved."))
        elif fault == "stock-clash":
            edit_json(os.path.join(recipes, "stock", "interiors", "television.json"),
                      lambda o: o.update(name=o["name"] + " (redrawn)"))
            edit_json(os.path.join(p, "pack.json"), lambda o: o.update(version=2))
        elif fault == "over-cap":
            path = os.path.join(recipes, "plan-9", "interiors", "bookcase.json")
            with open(path, "rb") as f:
                data = f.read().rstrip(b"\n")
            with open(path, "wb") as f:
                f.write(data + b" " * (DRAWING_CAP + 1 - len(data) - 1) + b"\n")
        write_manifest(p)

    write(os.path.join(OUT, "README.md"), "\n".join([
        "# Reel-pack fixtures (generated)",
        "",
        "Built by `scripts/make-pack-fixtures.py` from Staged's bundled house reels and catalogue (chunk P2, D-0043).",
        "Never edit these files by hand. To rebuild them:",
        "",
        "```bash",
        "(cd StageCore && swift build -c release --product StageRender) && python3 scripts/make-pack-fixtures.py",
        "```",
        "",
        "- `plan-9.stagedreel`: the good pack, trailer and summary, two stock drawings (television, saloon car).",
        "- `house-stock.stagedreel`: a second good pack, all stock, sharing those two drawings.",
        "- `broken/`: copies of the good pack with one fault each:",
        ""] + ["  - `%s.stagedreel`: %s." % (f, why) for f, why in FAULTS] + [""]))
    print("make-pack-fixtures: wrote 2 good and %d broken packs in Tests/packs/" % len(FAULTS))


if __name__ == "__main__":
    main()
