#!/usr/bin/env python3
"""Fails when a reel outside the allowed set names a preset look. The preset looks (the gold-rush cast) belong to the cabin
reel and the cast-parity test reels only; a feature reel, the moon demo or a deck picture uses cast blocks.
Usage: check-presets.py <reel> [<reel> ...]. Prints one line per use: the file, the scene, the actor and the look."""
import json
import pathlib
import sys

PRESETS = {"prospector", "partner", "dolly", "silas", "dancer"}
ALLOWED = {"the-cabin-on-the-cliff.reel", "every-trait.reel", "every-trait-clean.reel"}

status = 0
for arg in sys.argv[1:]:
    path = pathlib.Path(arg)
    if path.name in ALLOWED:
        continue
    try:
        data = json.loads(path.read_text())
    except (OSError, json.JSONDecodeError):
        print(f"check-presets: {path.name} is not readable JSON", file=sys.stderr)
        status = 1
        continue
    for scene in data.get("scenes", []):
        for actor, look in scene.get("actors", {}).items():
            if isinstance(look, str) and look in PRESETS:
                print(f"check-presets: {path.name} uses the preset look {look} for {actor} in scene {scene.get('id', '?')}; use a cast block", file=sys.stderr)
                status = 1
sys.exit(status)
