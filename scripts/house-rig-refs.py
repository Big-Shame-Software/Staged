#!/usr/bin/env python3
"""Reference pictures of house-style people in every pose, for StageCore's golden test (HouseRigTests, D-0032).

Each picture is one figure drawn by HouseStyle's own scene code (stage_people.py's _item_svg, which compose.py
draws every item with) on plain paper, in daylight, at compose.py's 2 pixels per world unit. HouseStyle is only
read: each production's scenes file is copied to a temporary folder with its heads file made absolute (as
framecheck.py does), nothing is written into HouseStyle and no bytecode is written there. Writes
<out>/<case>.png and <out>/rig.json, which lists each case.

Usage: python3 -I scripts/house-rig-refs.py <HouseStyle folder> <out folder>
"""
import json, os, subprocess, sys, tempfile

sys.dont_write_bytecode = True
house, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
API = os.path.join(house, "emberley", "api-test")

W, H, GROUND_Y, LEFT_X = 320, 360, 320, 110     # the picture in world units, where the figure stands, its left edge
PAPER = "#f4efe1"
POSES = ["stand", "recoil", "plead", "threaten", "shelter", "advance", "point", "listen", "climb", "kneel", "sit"]
PEOPLE = [("treasure-island", "Jim Hawkins", "jim-hawkins"),      # breeches above the knee, stockings across it
          ("frankenstein", "Strutt", "strutt"),                   # a boot shaft below the knee and a long coat
          ("turk-street", "Tai", "tai")]                          # trousers across the knee
EXTRA = [  # holding a prop by its grip, a flip, a variant (with its own head), a changed joint
    ("treasure-island", "Jim Hawkins", "jim-hawkins", "hold-candle",
     {"pose": "point", "holds": {"use": "interiors:Candle", "hand": "near"}}, {"pose": "point", "holds": "treasure-island/interiors/candle", "hand": "near"}),
    ("turk-street", "Tai", "tai", "hold-bag-far",
     {"pose": "plead", "holds": {"use": "interiors:Travelling bag", "hand": "far"}}, {"pose": "plead", "holds": "turk-street/interiors/travelling-bag", "hand": "far"}),
    ("frankenstein", "Strutt", "strutt", "flip-advance", {"pose": "advance", "flip": True}, {"pose": "advance", "flip": True}),
    ("frankenstein", "Villager", "villager", "variant-hat-kneel",
     {"pose": "kneel", "variant": "HAT"}, {"pose": "kneel", "variant": "HAT"}),
    ("treasure-island", "Jim Hawkins", "jim-hawkins", "plead-elbow",
     {"pose": {"name": "plead", "elbow-near": 80}}, {"pose": "plead", "joints": {"elbow-near": 80}}),
]

def child(production, jobs):
    """Run in a child process per production: stage_state reads its scenes file once, at import."""
    spec = json.load(open(os.path.join(house, "productions", production, "scenes.json")))
    spec["heads"] = os.path.join(house, "productions", production, spec["heads"])
    tmp = tempfile.mkdtemp(prefix="house-rig-")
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
for prod, name, key in PEOPLE:
    for pose in POSES:
        cid = f"{key}-{pose}"
        item = {"use": f"cast:{name}"} | ({} if pose == "stand" else {"pose": pose})
        jobs.setdefault(prod, []).append((cid, item))
        cases.append({"id": cid, "recipe": f"{prod}/cast/{key}", "pose": None if pose == "stand" else pose})
for prod, name, key, cid, item, case in EXTRA:
    jobs.setdefault(prod, []).append((cid, {"use": f"cast:{name}", **item}))
    c = {"id": cid, "recipe": f"{prod}/cast/{key}", "pose": case["pose"]}
    if "holds" in case: c["holds"] = {"recipe": case["holds"], "hand": case["hand"]}
    if "flip" in case: c["flip"] = True
    if "joints" in case: c["joints"] = case["joints"]
    if "variant" in case: c["variant"] = case["variant"]
    cases.append(c)
for prod, js in jobs.items():
    subprocess.run([sys.executable, "-I", "-B", os.path.abspath(__file__), house, out, "--child", prod, json.dumps(js)], check=True)
json.dump({"format": "house-rig-refs/1", "size": [W, H], "scale": 2, "paper": PAPER, "ground_y": GROUND_Y,
           "left_x": LEFT_X, "about": "Made by scripts/house-rig-refs.py with HouseStyle's stage_people.py "
           "(_item_svg, as compose.py draws an item) in daylight, rendered with rsvg-convert.", "cases": cases},
          open(os.path.join(out, "rig.json"), "w"), indent=1)
print(f"{len(cases)} figures written to {out}")
