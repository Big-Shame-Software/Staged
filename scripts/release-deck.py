#!/usr/bin/env python3
"""release-deck.py: one Lightbox deck of every still and window shot a release-checks.sh run took (AC6, D-0087).

    release-deck.py <run folder> <new deck folder> <deck id>

It reads the run's results.json and stills/ (and the exported video), copies each picture into the deck's media/,
and asks one plain question per picture: what the research's "Still a person" column says the owner still judges.
Each question is accept-change, one option, the picture being judged (with StageRender's still beside it where the
check compared one). It never ticks a box, and it refuses to write into a folder that exists.
"""
import glob
import json
import os
import re
import shutil
import sys

# (file pattern under the run folder, check id, title, question, what to look at). A pattern may match several files;
# each gets its own question. Order is the order asked.
PICTURES = [
    # the Release build first: they are what only check R takes, and a deck over 30 questions loses its last ones
    ("stills/release-about.png", "R", "About Staged (Release build)",
     "Does the Release build's About window read right: the version, the mark, the N©! line?", ""),
    ("stills/release-export-panel.png", "R", "Export Video's save panel (Release build)",
     "Does the Release build's Export Video save panel look right with its defaults?",
     "Opened from the real File menu and cancelled; nothing was saved."),
    ("stills/release-step-cue.png", "R", "The reading bar at a stop (Release build)",
     "Does the reading bar show clearly that the player stopped and what Space does?",
     "Step Through Words turned on from the real Playback menu, then Play."),
    ("stills/plan9-trailer-end.png", "1", "Plan 9's trailer, near its end",
     "Does Plan 9's trailer look right here, three seconds before its end?",
     "The player's window, played to the end by the Debug copy."),
    ("stills/plan9-summary.png", "1", "Plan 9's summary",
     "Does Plan 9's summary open looking right, under its own title?",
     "Summary chosen from the shelf as Return plays it."),
    ("stills/street-trailer-end.png", "2", "Street Scene's trailer, near its end",
     "Does Street Scene's trailer look right here, three seconds before its end?",
     "The player's window, played to the end."),
    ("stills/street-marked-window.png", "2", "Horns at a marked line",
     "Do the horns sit on the speaker's head and read as horns, with the red ring on the balloon?",
     "The first marked line of the Abridged length."),
    ("stills/street-card-window.png", "3", "The opening card",
     "Does the opening card read clearly, notice and content note included?",
     "Street Scene's trailer at its opening card. AC2's test checks its words and how long it stays."),
    ("stills/catalogue-old-taxi.png", "5", "The Catalogue",
     "Does the old taxi's larger picture in the Catalogue look right?",
     "The window shot draws the selected sidebar row black and the inspector blank (BACKLOG release-checks-catalogue-shot); "
     "judge the drawing, not those."),
    ("stills/library-added.png", "6", "A reel file added",
     "Does the shelf show House stock under Added, looking as it should?", ""),
    ("stills/library-removed.png", "6", "The reel file removed",
     "Does the shelf look right after House stock was removed, with the bundled reels still there?", ""),
    ("stills/step-first-stop.png", "9", "Step through: the first stop (Debug)",
     "Does the player stop on the first words, with the reading bar saying Space for the next?", ""),
    ("stills/sw1-sink-*-window.png", "15", "Sink",
     "Does the ship read as going under, cut cleanly at the water line with one wave line across?", ""),
    ("stills/sw1-swim-*-window.png", "15", "Swim",
     "Do the people read as in the water, cut cleanly at the water line?", ""),
    ("stills/video-window.png", "10", "The Export Video window",
     "Does the Export Video window look right while it works?", ""),
    ("stills/video-window-done.png", "10", "The Export Video window, done",
     "Does the Export Video window say clearly that the video is saved?", ""),
    ("stills/video-frame-*.png", "10", "A frame of the exported video",
     "Does this frame from the middle of the exported video look like the player, with black bars at the sides?", ""),
    ("stills/video-balloon-frame.png", "10", "A balloon in the exported video",
     "Does the balloon in the exported video read as clearly as in the player?", ""),
    ("video/*(trailer).mp4", "10", "The exported video, with its sound",
     "Is the background sound quiet and pleasant under the picture? (Sound up, 30 seconds.)",
     "Plan 9's trailer as Export Video makes it by default: 1080p, Sound on. No machine judges the sound."),
    ("stills/web-notice.png", "11", "The web page: Street Scene",
     "Does the exported web page show the opening card and its notice clearly?",
     "WebKit's own picture of the page at the card. One open in real Safari is still yours."),
    ("stills/web-chapters.png", "11", "The web page: Plan 9",
     "Does Plan 9's exported web page look right?", ""),
    ("stills/get-more-installed.png", "12", "Get More Reels: installed",
     "Does Get More Reels look right with Ethan Frome installed?", ""),
    ("stills/ef-warning-window.png", "12", "Ethan Frome's content warning",
     "Does Ethan Frome's content warning read clearly before its trailer starts?", ""),
    ("stills/ef-trailer-end.png", "12", "Ethan Frome's trailer, near its end",
     "Does Ethan Frome's trailer look right here, near its end?", ""),
    ("stills/maker-saved.png", "13", "The reel maker after the save",
     "Does the reel maker look right with Robin on the street and the say saved?", ""),
    ("stills/maker-say-window.png", "13", "The made reel in the player",
     "Does Robin's balloon read \"Good morning.\" clearly in the player?", ""),
    ("stills/maker-reel-end.png", "13", "The made reel, at its end",
     "Does the made reel look right at its end?", ""),
]


def slug(s):
    return re.sub(r"-+", "-", re.sub(r"[^a-z0-9]+", "-", s.lower())).strip("-")


def main():
    if len(sys.argv) != 4:
        sys.exit("usage: release-deck.py <run folder> <new deck folder> <deck id>")
    run, deck, deck_id = sys.argv[1], sys.argv[2], sys.argv[3]
    if os.path.exists(deck):
        sys.exit(f"release-deck: {deck} exists; a deck folder is never written into or removed")
    results = {}
    try:
        with open(os.path.join(run, "results.json")) as f:
            r = json.load(f)
        results = {c["id"]: c for c in r.get("checks", [])}
        when = r.get("when", "")
    except (OSError, ValueError):
        when = ""

    questions, used, seen = [], set(), set()
    for pattern, check, title, prompt, note in PICTURES:
        for src in sorted(glob.glob(os.path.join(run, pattern))):
            rel = os.path.relpath(src, run)
            if rel in seen:
                continue
            seen.add(rel)
            base = os.path.basename(src)
            ext = os.path.splitext(base)[1].lower()
            kind = "video" if ext in (".mp4", ".mov", ".m4v") else "image"
            name = slug(os.path.splitext(base)[0]) + ext
            media = [{"src": f"media/{name}", "type": kind, "slot": "shot", "title": title}]
            copies = [(src, name)]
            # the still the check compared the window with, beside it
            still = None
            if base.endswith("-window.png"):
                still = src[: -len("-window.png")] + "-still.png"
            elif base == "video-balloon-frame.png":
                still = os.path.join(os.path.dirname(src), "video-balloon-still.png")
            if still and os.path.exists(still):
                sname = slug(os.path.splitext(os.path.basename(still))[0]) + ".png"
                media.append({"src": f"media/{sname}", "type": "image", "slot": "still",
                              "title": "StageRender's still", "caption": "What the check compared the shot with."})
                copies.append((still, sname))
                seen.add(os.path.relpath(still, run))
            qid = slug(f"c{check}-{os.path.splitext(base)[0]}")[:60]
            while qid in used:
                qid += "-2"
            used.add(qid)
            c = results.get(check)
            said = f"Check {check}: {c['result']}." if c else f"Check {check}."
            sub = re.search(r"-s(\d)-window", base)
            label = title + (f", scene {sub.group(1)}" if sub else "")
            context = " ".join(x for x in (said, note) if x)
            questions.append({"q": {"id": qid, "title": label, "prompt": prompt, "kind": "accept-change",
                                    "context": context[:780],
                                    "options": [{"id": "shown", "label": label[:40], "media": media}]},
                              "copies": copies})

    # anything the run saved that no question names yet: asked plainly, so nothing is left out of the owner's pass
    for src in sorted(glob.glob(os.path.join(run, "stills", "*.png"))):
        rel = os.path.relpath(src, run)
        if rel in seen or rel.endswith("-still.png"):
            continue
        seen.add(rel)
        base = os.path.basename(src)
        name = slug(os.path.splitext(base)[0]) + ".png"
        qid = slug("other-" + os.path.splitext(base)[0])[:60]
        questions.append({"q": {"id": qid, "title": base, "prompt": "Does this look right?", "kind": "accept-change",
                                "context": "A shot the run saved that no question names yet.",
                                "options": [{"id": "shown", "label": base[:40],
                                             "media": [{"src": f"media/{name}", "type": "image", "slot": "shot"}]}]},
                          "copies": [(src, name)]})

    if not questions:
        sys.exit("release-deck: the run saved no stills")
    left_out = [q["q"]["title"] for q in questions[30:]]
    questions = questions[:30]   # the format's limit
    os.makedirs(os.path.join(deck, "media"))
    for q in questions:
        for src, name in q["copies"]:
            shutil.copyfile(src, os.path.join(deck, "media", name))
    intro = ("Every still and window shot from one run of Staged's release checks"
             + (f" ({when})" if when else "") + ". Each question asks what a machine can't judge: does it read right. "
             "Accept if it does; Change, with a note, if it doesn't. Answering ticks nothing in Help ▸ Manual Checks.")
    if left_out:
        # the count always fits; the names as far as the format's 600 characters allow
        intro = (intro + f" {len(left_out)} more left out (over 30): " + ", ".join(left_out))[:600]
    out = {"format": "lightbox-deck/1", "id": deck_id, "title": "Staged release checks: the owner's look",
           "intro": intro[:600], "questions": [q["q"] for q in questions]}
    with open(os.path.join(deck, "deck.json"), "w") as f:
        json.dump(out, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(f"release-deck: {len(questions)} question(s) in {deck}")


if __name__ == "__main__":
    main()
