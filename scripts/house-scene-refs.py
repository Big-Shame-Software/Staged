#!/usr/bin/env python3
"""Scenes and their reference frames for StageCore's scene golden test (HouseSceneTests, D-0034).

For each chosen frame of a public-domain production, copies the scene from the production's scenes.json with every
drawing it names ("cast:Jim Hawkins") rewritten as the catalogue drawing Staged reads ("treasure-island/cast/
jim-hawkins"), as house-scene/1, and copies the frame HouseStyle rendered from export/staged/reference/frames/ (the
same picture as the production's baseline/). HouseStyle is only read. Writes <out>/<production>--<scene>.json and
.png, and <out>/scenes.json listing them.

Usage: python3 -I scripts/house-scene-refs.py <HouseStyle folder> <out folder>
"""
import json, os, shutil, sys

house, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
CHOSEN = [("bremen", "feast"), ("frankenstein", "forest-staged"), ("frankenstein", "hall"), ("snow-queen", "square"),
          ("snow-queen", "lapland"), ("treasure-island", "inn-map"), ("turk-street", "parlor-gun"),
          ("turk-street", "street-night"), ("war-of-the-worlds", "ray"), ("war-of-the-worlds", "common")]

cat = json.load(open(os.path.join(house, "export", "staged", "catalogue", "catalogue.json")))
by_name = {}
for p in cat["productions"]:
    for d in p["drawings"]:
        by_name[(p["id"], d["source"], d["name"])] = d["recipe"][len("recipes/"):-len(".json")]

def use(prod, u):
    src, name = u.split(":", 1)
    key = (prod, src, name)
    if key not in by_name:
        sys.exit(f"{prod}: {u} is not in the catalogue")
    return by_name[key]

os.makedirs(out, exist_ok=True)
listed = []
for prod, sid in CHOSEN:
    spec = json.load(open(os.path.join(house, "productions", prod, "scenes.json")))
    sc = json.loads(json.dumps(next(s for s in spec["scenes"] if s["id"] == sid)))
    for it in sc["items"]:
        it["use"] = use(prod, it["use"])
        if "holds" in it:
            it["holds"]["use"] = use(prod, it["holds"]["use"])
    sc.pop("focus", None)
    name = f"{prod}--{sid}"
    json.dump({"format": "house-scene/1", "production": prod, "scene": sc}, open(os.path.join(out, name + ".json"), "w"), indent=1)
    shutil.copyfile(os.path.join(house, "export", "staged", "reference", "frames", prod, sid + ".png"), os.path.join(out, name + ".png"))
    listed.append(name)
json.dump({"format": "house-scene-refs/1", "about": "Made by scripts/house-scene-refs.py: scenes from HouseStyle's "
           "scenes.json with catalogue names, and the frames compose.py drew, from export/staged.", "scenes": listed},
          open(os.path.join(out, "scenes.json"), "w"), indent=1)
print(f"{len(listed)} scenes written to {out}")
