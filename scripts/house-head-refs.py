#!/usr/bin/env python3
"""Reference pictures of the house head for StageCore's golden test (HouseHeadTests, D-0031).

Draws heads with HouseStyle's own front_head.py (head_for_piece, as render.py places them on its sheets) and renders
them with rsvg-convert, as HouseStyle does. HouseStyle is only read: its folder is put on the import path and no
bytecode is written there. Writes <out>/<case>.png and <out>/heads.json, which lists each case.

Usage: python3 -I scripts/house-head-refs.py <HouseStyle folder> <out folder>
"""
import json, os, subprocess, sys

sys.dont_write_bytecode = True
house, out = sys.argv[1], sys.argv[2]
sys.path.insert(0, os.path.join(house, "emberley", "api-test"))
import front_head  # noqa: E402

SIZE = 100                         # the picture's own units; written at 2x, as HouseStyle's sheets are
PIECE = {"x": 35, "y": 45, "w": 30, "h": 30}    # the drawn head piece the house head replaces: centre (50, 60), R 15
PAPER = "#f4efe1"
ACCENT = "#c0392b"                 # the drawing's body colour, which a feather's plume takes

cases = []
def case(cid, spec):
    cases.append({"id": cid, "spec": spec})
for t in front_head.TOPS:
    case(f"top-{t}", {"skin": "skin2", "top": t})
for s in front_head.SKINS:
    case(f"skin-{s}", {"skin": s, "top": "short"})
case("child-short", {"skin": "skin3", "top": "short", "child": True})
case("child-bun", {"skin": "skin1", "top": "bun", "child": True})
case("moustache-short", {"skin": "skin4", "top": "short", "moustache": True})
case("moustache-bald", {"skin": "skin2", "top": "bald", "moustache": True})
case("colour-fedora", {"skin": "skin2", "top": "fedora", "colour": "#8a6d3b"})
case("colour-crown", {"skin": "skin1", "top": "crown", "colour": "#a3c9dc"})
case("scar-short", {"skin": "skin2", "top": "short", "scar": True})            # grey hair and the scar (HouseStyle D-0145)
case("grey-bun", {"skin": "skin1", "top": "bun", "hair": "grey"})
case("scar-moustache-peak-grey", {"skin": "skin2", "top": "peak", "moustache": True, "hair": "grey", "scar": True})
case("grey-cloud", {"skin": "skin3", "top": "cloud", "hair": "grey"})
case("grey-fedora", {"skin": "skin2", "top": "fedora", "hair": "grey"})

os.makedirs(out, exist_ok=True)
for c in cases:
    g = front_head.head_for_piece(c["spec"], PIECE, accent=ACCENT)
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE * 2}" height="{SIZE * 2}" viewBox="0 0 {SIZE} {SIZE}">'
           f'<rect width="{SIZE}" height="{SIZE}" fill="{PAPER}"/>{g}</svg>')
    png = os.path.join(out, c["id"] + ".png")
    subprocess.run(["rsvg-convert", "-o", png, "-"], input=svg.encode(), check=True)

json.dump({"format": "house-head-refs/1", "size": SIZE, "scale": 2, "paper": PAPER, "accent": ACCENT, "piece": PIECE,
           "about": "Made by scripts/house-head-refs.py from HouseStyle's front_head.py (head_for_piece), rendered "
                    "with rsvg-convert.", "cases": cases},
          open(os.path.join(out, "heads.json"), "w"), indent=1)
print(f"{len(cases)} heads written to {out}")
