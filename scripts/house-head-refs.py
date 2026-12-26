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
STUDY = {          # HouseStyle's six study heads (HD1, D-0160), as in studies/heads-own/heads-own.json
    'own-bowen': {"skin": "skin2", "top": "own", "own": {"about": "short hair with a side parting, combed flat, a soft lift at the front (1916); no hat", "shapes": [{"layer": "over", "ink": "hair", "d": "M-9.9,-2.6 C-10.4,-7.6 -6,-10.6 0,-10.6 C6,-10.6 10.4,-7.6 9.9,-3.0 L7.6,-2.6 Q6.4,-5.0 3.8,-6.0 L-3.8,-6.2 Q-6.6,-5.0 -7.6,-2.6 Z"}, {"layer": "over", "ink": "hair", "d": "M-2,-10.4 Q4,-13.2 10.2,-8.6 L9.6,-6.2 Q5,-10.4 -2,-10.4 Z"}]}},
    'own-lys': {"skin": "skin1", "top": "own", "own": {"about": "loose hair, parted in the middle, falling in soft waves past the shoulders", "shapes": [{"layer": "behind", "ink": "hair", "d": "M-10.4,-4 Q-14,4 -12.2,9 Q-14.2,12 -11.6,15.6 L-6,13 Q-7.6,6 -7,0 L7,0 Q7.6,6 6,13 L11.6,15.6 Q14.2,12 12.2,9 Q14,4 10.4,-4 Z"}, {"layer": "over", "ink": "hair", "d": "M0,-10.8 C-6.6,-10.8 -11,-7 -10.6,1.6 Q-9.4,4 -8.2,3 L-7.6,-2.6 Q-6.4,-5 -3.8,-6 Q-1.6,-6.4 0,-7.4 Q1.6,-6.4 3.8,-6 Q6.4,-5 7.6,-2.6 L8.2,3 Q9.4,4 10.6,1.6 C11,-7 6.6,-10.8 0,-10.8 Z"}]}},
    'own-baron': {"skin": "skin1", "top": "own", "moustache": True, "colour": "#e8e4d8", "own": {"about": "a German naval officer's peaked cap (white top, black band and visor) over short hair; his moustache", "shapes": [{"layer": "over", "ink": "hair", "d": "M-9.9,-2.6 C-10.4,-7.6 -6,-9.8 0,-9.8 C6,-9.8 10.4,-7.6 9.9,-3.0 L7.6,-2.6 Q6.4,-5.0 3.8,-6.0 L-3.8,-6.2 Q-6.6,-5.0 -7.6,-2.6 Z"}, {"layer": "over", "ink": "colour", "d": "M-10.4,-12 L-13.8,-16.2 Q0,-19.6 13.8,-16.2 L10.4,-12 Z"}, {"layer": "over", "ink": "hat", "d": "M-10.4,-12.4 L10.4,-12.4 L10.4,-8.6 L-10.4,-8.6 Z"}, {"layer": "over", "ink": "hat", "d": "M2,-8.8 L10.4,-8.8 Q14.4,-8.4 15.2,-6.4 Q8,-5.6 2,-7.2 Z"}]}},
    'own-tug-captain': {"skin": "skin2", "top": "own", "hair": "grey", "beard": "full", "moustache": True, "own": {"about": "a skipper's soft peaked cap over grey hair, a full grey beard and moustache", "shapes": [{"layer": "over", "ink": "hair", "d": "M-9.9,0.6 C-10.4,-7.6 -6,-9.6 0,-9.6 C6,-9.6 10.4,-7.6 9.9,0.19999999999999996 L7.6,-2.6 Q6.4,-5.0 3.8,-6.0 L-3.8,-6.2 Q-6.6,-5.0 -7.6,-2.6 Z"}, {"layer": "over", "ink": "hat", "d": "M-10.6,-8.4 Q-12.6,-15.6 -4,-16.4 Q8,-17.2 11.4,-11 L10.8,-8.4 Z"}, {"layer": "over", "ink": "hat", "d": "M3,-8.6 L10.8,-8.6 Q15,-8.4 16,-6.6 Q9,-5.8 3,-7 Z"}]}},
    'own-submarine-hand': {"skin": "skin1", "top": "own", "own": {"about": "a German sailor's flat round cap with no visor, two ribbons hanging behind; short hair under it", "shapes": [{"layer": "behind", "ink": "hat", "d": "M-8,-10 L-12.6,4.4 L-10.4,5.6 L-6,-9 Z"}, {"layer": "behind", "ink": "hat", "d": "M-6.4,-10 L-9,6.8 L-6.8,7.2 L-4.4,-9.6 Z"}, {"layer": "over", "ink": "hair", "d": "M-9.9,-2.6 C-10.4,-7.6 -6,-9.8 0,-9.8 C6,-9.8 10.4,-7.6 9.9,-3.0 L7.6,-2.6 Q6.4,-5.0 3.8,-6.0 L-3.8,-6.2 Q-6.6,-5.0 -7.6,-2.6 Z"}, {"layer": "over", "ink": "hat", "d": "M-10.2,-11.6 Q-14.6,-13.4 -11.6,-15.4 Q0,-17.6 11.6,-15.4 Q14.6,-13.4 10.2,-11.6 Z"}, {"layer": "over", "ink": "hat", "d": "M-10.2,-12 L10.2,-12 L10,-8.4 L-10,-8.4 Z"}]}},
    'own-tribe-chief': {"skin": "skin3", "top": "own", "beard": "short", "own": {"about": "a shaggy, uncut mane falling behind, rough on top; a short beard; no feather", "shapes": [{"layer": "behind", "ink": "hair", "d": "M-9.6,-6 L-13.6,-2 L-11.6,1 L-15,5 L-11.4,6.6 L-12.4,11 L-8,8 L-7,0 L7,0 L8,8 L12,9.6 L11.4,5 L13.4,1.4 L10.6,-1 L12.6,-5 L9.6,-6 Z"}, {"layer": "over", "ink": "hair", "d": "M-10.4,1.2 L-12.2,-6.4 L-9.6,-8.2 L-10.4,-12 L-6,-11.2 L-4.6,-14.4 L-1,-11.8 L2.4,-14.6 L4,-11.4 L8.6,-12.8 L8,-9 L11.8,-8.2 L10.4,1.2 L7.6,-2.6 Q6.4,-5.0 3.8,-6.0 L-3.8,-6.2 Q-6.6,-5.0 -7.6,-2.6 Z"}]}},
}
for cid, spec in STUDY.items():                                                 # own heads and beards (HouseStyle D-0160)
    case(cid, spec)
case("beard-short-short", {"skin": "skin3", "top": "short", "beard": "short"})
case("beard-full-bald", {"skin": "skin2", "top": "bald", "beard": "full", "moustache": True})
case("own-grey-baron", dict(STUDY["own-baron"], hair="grey"))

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
