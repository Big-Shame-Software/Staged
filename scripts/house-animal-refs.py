#!/usr/bin/env python3
"""Reference pictures of house-style animals in every pose, for StageCore's golden test (HouseAnimalTests, D-0033).

Each picture is one animal drawn by HouseStyle's own scene code (stage_people.py's _item_svg, which hands an animal
to stage_animals.py's animal_svg, as compose.py draws every item) on plain paper, in daylight, at compose.py's 2 pixels per world unit. HouseStyle is only
read: each production's scenes file is copied to a temporary folder with its heads file made absolute (as
framecheck.py does), nothing is written into HouseStyle and no bytecode is written there. Writes
<out>/<case>.png and <out>/animals.json, which lists each case.

Usage: python3 -I scripts/house-animal-refs.py <HouseStyle folder> <out folder>
"""
import json, os, subprocess, sys, tempfile

sys.dont_write_bytecode = True
house, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
API = os.path.join(house, "emberley", "api-test")

W, H, GROUND_Y, LEFT_X = 320, 360, 320, 110     # the picture in world units, where the figure stands, its left edge
PAPER = "#f4efe1"
POSES = ["stand", "walk", "run", "graze", "sniff", "alert", "sit", "lie", "peck", "fly"]
ANIMALS = [("bremen", "Donkey", "donkey"), ("bremen", "Hound", "hound"), ("bremen", "Cat", "cat"),
           ("bremen", "Rooster", "rooster")]
EXTRA = [  # a flip, and a pose with one joint changed
    ("bremen", "Hound", "hound", "flip-run", {"pose": "run", "flip": True}, {"pose": "run", "flip": True}),
    ("bremen", "Donkey", "donkey", "graze-tail", {"pose": {"name": "graze", "tail": 30}}, {"pose": "graze", "joints": {"tail": 30}}),
]

def child(production, jobs):
    """Run in a child process per production: stage_state reads its scenes file once, at import."""
    spec = json.load(open(os.path.join(house, "productions", production, "scenes.json")))
    spec["heads"] = os.path.join(house, "productions", production, spec["heads"])
    tmp = tempfile.mkdtemp(prefix="house-animal-")
    spec["scenes"] = []
    path = os.path.join(tmp, "scenes.json")
    json.dump(spec, open(path, "w"))
    sys.argv = [sys.argv[0], path]
    sys.path.insert(0, API)
    import stage_state as S
    import stage_people
    S.CURRENT["time"] = "day"
    for cid, item in jobs:
        S.JOINT_SEQ[0] = 0
        it = {"x": LEFT_X, "y": GROUND_Y, **item}
        g = stage_people._item_svg(it)
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W * 2}" height="{H * 2}" viewBox="0 0 {W} {H}">'
               f'<rect width="{W}" height="{H}" fill="{PAPER}"/>{g}</svg>')
        subprocess.run(["rsvg-convert", "-o", os.path.join(out, cid + ".png"), "-"], input=svg.encode(), check=True)

if len(sys.argv) > 3 and sys.argv[3] == "--child":
    child(sys.argv[4], json.loads(sys.argv[5]))
    sys.exit(0)

os.makedirs(out, exist_ok=True)
cases, jobs = [], {}
for prod, name, key in ANIMALS:
    for pose in POSES:
        cid = f"{key}-{pose}"
        item = {"use": f"animals:{name}", "pose": pose}
        jobs.setdefault(prod, []).append((cid, item))
        cases.append({"id": cid, "recipe": f"{prod}/animals/{key}", "pose": pose})
for prod, name, key, cid, item, case in EXTRA:
    jobs.setdefault(prod, []).append((cid, {"use": f"animals:{name}", **item}))
    c = {"id": cid, "recipe": f"{prod}/animals/{key}", "pose": case["pose"]}
    if "holds" in case: c["holds"] = {"recipe": case["holds"], "hand": case["hand"]}
    if "flip" in case: c["flip"] = True
    if "joints" in case: c["joints"] = case["joints"]
    if "variant" in case: c["variant"] = case["variant"]
    cases.append(c)
for prod, js in jobs.items():
    subprocess.run([sys.executable, "-I", "-B", os.path.abspath(__file__), house, out, "--child", prod, json.dumps(js)], check=True)
json.dump({"format": "house-animal-refs/1", "size": [W, H], "scale": 2, "paper": PAPER, "ground_y": GROUND_Y,
           "left_x": LEFT_X, "about": "Made by scripts/house-animal-refs.py with HouseStyle's stage_animals.py "
           "(animal_svg, through _item_svg as compose.py draws an item) in daylight, rendered with rsvg-convert.", "cases": cases},
          open(os.path.join(out, "animals.json"), "w"), indent=1)
print(f"{len(cases)} animals written to {out}")
