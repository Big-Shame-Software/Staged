#!/usr/bin/env python3
"""The climb and pan of HouseStyle's accepted motion clips, frame by frame, for StageCore's climb and pan tests (M5).

HouseStyle's `motion.py` (D-0071) is the reference: this script loads it as a module (its `main` is not run) and
asks its own `ladder_rungs` and `climb_frames` for Frankenstein's `climb` clip, and its pan ease for the `pan` clip.
HouseStyle is only read: nothing is written into it and no bytecode is written there. Writes <out>/climb-pan.json.

Usage: python3 -I scripts/house-climb-refs.py <HouseStyle folder> <out folder>
"""
import importlib.util, io, json, math, os, sys, contextlib

sys.dont_write_bytecode = True
house, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
api = os.path.join(house, "emberley", "api-test")
motion_json = os.path.join(house, "productions", "frankenstein", "motion.json")

sys.argv = [os.path.join(api, "motion.py"), motion_json]
sys.path.insert(0, api)
spec = importlib.util.spec_from_file_location("motion", os.path.join(api, "motion.py"))
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)

clips = {c["id"]: c for c in m.motion["clips"]}
climb = clips["climb"]
base = next(s for s in m.spec["scenes"] if s["id"] == climb["scene"])
actor = climb["actors"][0]
it = base["items"][actor["item"]]
n = int(round(climb["seconds"] * m.FPS))
printed = io.StringIO()
with contextlib.redirect_stdout(printed):            # climb_frames prints each rung miss over 3 units
    frames = m.climb_frames(base, actor, m.Figure(it), it, n)
misses = [l for l in printed.getvalue().splitlines() if "misses" in l]
rungs = m.ladder_rungs(base, actor["climb"]["ladder"])

pan = clips["pan"]
pn = int(round(pan["seconds"] * m.FPS))
c0, c1 = pan["camera"]["from"], pan["camera"]["to"]
cams = []
for f in range(pn):
    e = 0.5 - 0.5 * math.cos(math.pi * f / max(1, pn - 1))
    cams.append({k: c0[k] + (c1[k] - c0[k]) * e for k in ("x", "y", "w")})

doc = {
    "about": "HouseStyle motion.py (D-0071) for Frankenstein's climb and pan clips: per frame at 24 fps, the climber's item x, y and pose, and the pan's camera. Written by scripts/house-climb-refs.py.",
    "fps": m.FPS,
    "climb": {"seconds": climb["seconds"], "params": actor["climb"], "ladder": base["items"][actor["climb"]["ladder"]],
              "rungs": [[round(x, 6), round(y, 6)] for x, y in rungs],
              "frames": [{"x": round(f["x"], 6), "y": round(f["y"], 6), "pose": {k: round(v, 6) for k, v in f["pose"].items()}} for f in frames],
              "misses": len(misses), "worst_miss": max([float(l.split("by ")[1].split(" ")[0]) for l in misses] or [0])},
    "pan": {"seconds": pan["seconds"], "from": c0, "to": c1, "cameras": cams},
}
os.makedirs(out, exist_ok=True)
with open(os.path.join(out, "climb-pan.json"), "w") as fh:
    json.dump(doc, fh, indent=1)
print(f"climb: {len(frames)} frames, {len(rungs)} rungs, {len(misses)} misses over 3 units (worst {doc['climb']['worst_miss']}); pan: {len(cams)} cameras -> {os.path.join(out, 'climb-pan.json')}")
