---
title: Manual checks
verified_version: 1.0.0
macos: "27.0.1"
status: reviewed
---

# Manual checks

These need a person. Tick a check in Help ▸ Manual Checks… when it passes.

## 1. Owner checks before 1.0

- [x] **Drag a file onto the window and onto the Dock icon** (added 2026-11-23; passed 2026-11-25)
  - Do: drag a `.reel` or `.json` reel onto the Staged window, then drag another onto the Dock icon.
  - Look for: each file is listed under **Opened** and its first scene plays.

- [x] **A long reel scrubs from start to end** (added 2026-11-25; passed 2026-11-25)
  - Do: open `Tests/reels/long-25min.reel` and drag the scrub bar from the start to the end.
  - Look for: the picture keeps up, and the clock stops at the end of the reel with no stall.
- [x] **A house is built stroke by stroke** (added 2026-11-25; passed 2026-11-25)
  - Do: open `Tests/reels/build-house.reel` and play the first scene.
  - Look for: the walls traced line by line, their fill appearing once traced, and the builder walking between the parts.
- [x] **Going indoors, and the window at night** (added 2026-11-25; passed 2026-11-25)
  - Do: open `Tests/reels/house-inside.reel` and play the scenes after the first.
  - Look for: Ana walks to the door, the door opens, and she is gone; in the kitchen, she stands at the door; in the night scene, a dark figure shows in the lit window.
- [x] **The moon crosses the cuts** (added 2026-11-25; passed 2026-11-25)
  - Do: open `Resources/the-window.reel` and play its first three scenes.
  - Look for: the moon keeps moving from one scene into the next, with no jump back to the start.

- [x] **Typing in another window leaves the film alone** (added 2026-11-28; passed 2026-11-28)
  - Do: start a reel playing, choose **Help ▸ Report a Problem…**, and type a few words with spaces in the text box. Use the arrow keys to move the cursor. Close the window, click the picture, and press Space.
  - Look for: the spaces are typed, the cursor moves, and the film never pauses or jumps while you type. Back in the main window, Space pauses and plays, and the arrow keys change scenes.
- [x] **A listed reel that stops reading says so** (added 2026-11-28; passed 2026-11-28)
  - Do: copy `Examples/the-last-roll.reel` to your Desktop and open it. Choose another reel. Delete the last `}` from the copy, save it, then click it under **Opened**. Put the `}` back, click it again, and leave it on screen. Quit, delete the `}` once more, and open Staged again.
  - Look for: a message naming the file, with the other reel still on screen; the fixed file opens; after the relaunch, a message again, with **The Cabin on the Cliff** playing.
- [x] **Relaunch returns to the same example** (added 2026-11-28; passed 2026-11-28)
  - Do: play *The Window* for a few seconds, pause, quit, and open Staged again.
  - Look for: *The Window*, paused at the same time.
- [x] **Staged Help keeps its title** (added 2026-11-28; passed 2026-11-28)
  - Do: choose **Help ▸ Credits**, then **Help ▸ Staged Help**.
  - Look for: the window is titled **Staged Help** again.

## 2. Release check

- [x] **About and Help read well** (added 2026-11-23; passed 2026-11-25)
  - Do: open Staged ▸ About Staged, then Help ▸ Staged Help.
  - Look for: the app name, version, the one-line description, the N©! line and the Unlicense line are all there, and every Help link opens its page.
- [x] **The rename reads through** (added 2026-11-23; passed 2026-11-25)
  - Do: check the app, its menus, About, Help and a Finder Get Info on a `.reel` file.
  - Look for: each says Staged and reel; nothing says Stage Left or level.
- [x] **The Window is under Examples and plays through** (added 2026-11-25; passed 2026-11-25)
  - Do: open Staged, look in the reel list under **Examples**, and play *The Window* from its first scene to its end.
  - Look for: *The Window* listed after *The Last Roll*, and the reel plays to its end with the moon crossing the cuts.

## 3. Before 1.0.0 is tagged

- [x] **Dark and tinted icon** (added 2026-11-23; passed 2026-11-25)
  - Do: switch the system to dark appearance, then to tinted, and look at Staged in the Dock and in a Finder list view. Switch back afterwards.
  - Look for: the plum dark version, and a readable tinted version. Note anything that does not read.
- [x] **16 pt icon** (added 2026-11-23; passed 2026-11-25)
  - Do: look at the Staged icon at its smallest size in a Finder list view.
  - Look for: whether the frame and the curtain read. The curtain and spotlight are known not to read at 16 pt.

## 4. Make your own reel

- [x] **Follow "Make your own reel" from scratch** (added 2026-11-23; passed 2026-11-25)
  - Do: open Help ▸ Staged Help, then Make your own reel. Follow it without the sample, in a new file, and make a one-scene reel with a place, a person and one action. Run the check tool it names, then open the file in Staged.
  - Look for: every step works as written, the check ends with `ok:`, and the reel opens and plays. Note each step that was unclear or wrong.
- [x] **A cast block draws the person it describes** (added 2026-11-24; passed 2026-11-25)
  - Do: in that one-scene reel, replace the person's look name with a `cast` block that sets a build, a skin tone, a hair style and one piece of clothing, for example `"mira": { "cast": { "build": "woman", "skin": "tone4", "hair": "bob", "bottom": "skirt" } }`. Set `"format": "staging/1"` at the top. Run the check, then open the reel.
  - Look for: the check ends with `ok:` and no problems, and the person on screen has those traits: the build, the skin tone, the hair and the skirt.
