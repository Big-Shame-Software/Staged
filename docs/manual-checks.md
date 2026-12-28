---
title: Manual checks
verified_version: 1.1.1
macos: "27.0.1"
status: reviewed
---

# Manual checks

These need a person. Tick a check in Ledger's checks sheet when it passes.

## 1. Owner checks before 0.1.0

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

- [x] **Typing in another window leaves the film alone** (added 2026-11-28; passed 2026-11-28; steps changed 2026-12-27, FB1: the Report a Problem window is gone; passed again 2026-12-29)
  - Do: start a reel playing, choose **File ▸ New Reel**, and type a few words with spaces in the reel title box. Use the arrow keys to move the cursor. Close the window, click the picture, and press Space.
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

## 3. Before 0.1.0 was set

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

## 5. Before 1.0.0

- [ ] **Plan 9's trailer and summary play** (added 2026-12-23)
  - Do: on the shelf, click **Plan 9 from Outer Space**, press **Return** to play the trailer, and watch it to the end. Click **Library**, click the cover again, choose **Summary**, and play its first minutes.
  - Look for: the trailer plays to its end with its balloons inside the picture; the summary says **Shows the ending** in the list, and the window's title reads "Plan 9 from Outer Space · Summary".
- [ ] **Street Scene's trailer and a marked line** (added 2026-12-23)
  - Do: play **Street Scene**'s trailer. Then play its **Abridged** length and scrub to a line listed in Help ▸ How we made Street Scene as marked with horns.
  - Look for: the trailer plays to its end; on the marked line, two small red horns sit on the speaker's head and the balloon has a red ring.
- [ ] **The opening card's notice and content note** (added 2026-12-23)
  - Do: play any length of **Street Scene** from its start.
  - Look for: the opening card shows the rights notice: public domain in the United States, maybe under copyright elsewhere until the end of 2037. It also says that bigoted remarks are marked with red horns. It stays up long enough to read.
- [ ] **Credits** (added 2026-12-23)
  - Do: choose **Help ▸ Credits**.
  - Look for: an entry for Street Scene that names Elmer Rice, with its rights notice beside it; an entry for Plan 9 from Outer Space; and entries for the house productions.
- [ ] **The Catalogue window** (added 2026-12-23)
  - Do: choose **Window ▸ Catalogue** (⇧⌘C). Look through House stock, choose a drawing, then search for "taxi".
  - Look for: the drawings by kind, a chosen drawing shown larger with its ID, kind and size, and the search finding the taxis.
- [ ] **Add and remove a reel file** (added 2026-12-23)
  - Do: choose **File ▸ Add Reel…** and add `Tests/packs/house-stock.stagedreel`. Then add `Tests/packs/broken/escape.stagedreel`. Right-click the added cover, choose **Remove from Library…**, and click **Remove**.
  - Look for: the first file appears under **Added**; the broken one is not added, and Staged says why; the remove asks first, then the cover is gone and the reels that come with Staged are still there.

## 6. Before 1.1.0

- [ ] **About says 1.1.0** (added 2026-12-26)
  - Do: choose **Staged ▸ About Staged**.
  - Look for: Version 1.1.0 (4), the one-line description and the N©! line.
- [ ] **A slower reading speed keeps a balloon up longer** (added 2026-12-26)
  - Do: play Plan 9's trailer and note the time under the picture when the first balloon goes. Choose **Playback ▸ Reading Speed ▸ Slower**, go back to the start, and play it again. Then choose **Standard**.
  - Look for: with **Slower**, the time shows a longer reel, the picture stays where it was when you change it, and the first balloon stays up longer. **Standard** gives the old length back.
- [ ] **Step through the words with Space and a click** (added 2026-12-26)
  - Do: click **Step Through** in the toolbar, and play Plan 9's trailer from its start. When it stops, press **Space**. At the next stop, click the picture, then press **Shift-Space**. Click **Step Through** again to turn it off.
  - Look for: the reading bar in the scrub bar's place, its count going up at each stop with **Space for the next**; Space and the click go on; Shift-Space plays the last words again and stops at their end. Turned off, the scrub bar is back and the reel plays straight through.
- [ ] **Export Video… by hand, with its sound, and Cancel** (added 2026-12-26)
  - Do: play Plan 9 and choose **File ▸ Export Video…**. Look at **Length**, **Size** and **Sound** in the save panel, keep **trailer**, **1080p** and **Sound** on, and save to the Desktop. Open the file in QuickTime Player and play it with the sound up. Then export **full** and click **Cancel** in the progress window.
  - Look for: the panel starts on the trailer with 1080p and Sound on; the trailer saves in under a minute; QuickTime plays it with black bars at the sides, the balloons in the picture and a quiet background sound; after Cancel, no file for the full reel is left on the Desktop.
- [ ] **Export as Web Page… plays in Safari** (added 2026-12-26)
  - Do: play Street Scene's trailer, choose **File ▸ Export as Web Page…**, keep the lengths it offers, and save to the Desktop. Click **Done**, then open the file in Safari and click **Play**.
  - Look for: the page plays the trailer with its opening card and rights notice, the **Chapter** list and **Speed** work, and **About this reel** shows the credit and the notice.
- [ ] **Get More Reels downloads Ethan Frome** (added 2026-12-26)
  - Do: if *Ethan Frome* is on the shelf under **Added**, remove it first (right-click the cover, **Remove from Library…**). Choose **File ▸ Get More Reels…**, and click **Download** on *Ethan Frome*'s row. Close the window, and play its trailer.
  - Look for: the list shows *Ethan Frome* with its size and four lengths; the row goes through a progress bar and **Checking…** to **Installed**; the cover is on the shelf under **Added**; the trailer opens on its content warning and plays.
- [ ] **The reel maker: a new reel with a person and a line** (added 2026-12-26)
  - Do: choose **File ▸ New Reel** (⌘N). Drag **Robin the grown-up** from the **Library** onto the stage. Click **+** on Robin's row in the timeline, choose **Say…**, type "Good morning." and click **Add**. Click **Play**, then **Edit**. Choose **File ▸ Save**, and save it to the Desktop. Close the window, and open the saved file with **File ▸ Open…**.
  - Look for: the **Check** list says **No problems.**; Robin stands where you dropped them and the say shows as a bar with its words; **Play** shows the balloon; the saved file plays in the player.
- [ ] **Home and Main Street drawings in the Catalogue** (added 2026-12-26)
  - Do: choose **Window ▸ Catalogue** (⇧⌘C). Under House stock, look through **Cast**, **Settings**, **Interiors** and **Animals**. Search for "house front", then "barn".
  - Look for: the household (Alex, Jo, Sam, Pip, Ada and Len), Ray, Meg and Ned, the cat, the horse, cow, sheep and hen, and the room, shop, church and farm pieces; each search finds its drawings, shown larger with an ID when chosen.
- [ ] **Sink and swim in house reels** (added 2026-12-27)
  - Do: choose **File ▸ Open…** and open `Tests/house/reels/sw1-sink.reel`. Play its first two scenes. Then open `Tests/house/reels/sw1-swim.reel` and play both its scenes.
  - Look for: the steamer goes down bow first and tips as it settles, and the submarine goes down level; a short wave line crosses each where it meets the water, and nothing of it shows below. Ned jumps from the stone quay, swims across, says "Cold, but fine.", treads water and walks out onto the landing stage; Robin wades in from the shore and swims. Each swimmer is in to the shoulders, bobbing, and nobody is shown hurt.

## 7. Before 1.1.1

Run these in the release build, the one `scripts/release-build.sh` made.

- [x] **About says 1.1.1** (added 2026-12-28; passed 2026-12-29)
  - Do: choose **Staged ▸ About Staged**.
  - Look for: Version 1.1.1 (5), the one-line description and the N©! line.
- [x] **Help ▸ Report an Issue… opens a filled-in GitHub issue** (added 2026-12-28; passed 2026-12-29)
  - Do: choose **Help ▸ Report an Issue…**. When the browser opens, read the page, then close the tab without submitting.
  - Look for: the browser opens at a new issue on Big-Shame-Software/Staged on GitHub. The text box starts with "**App:** Staged 1.1.1 (5)" and "**macOS:**" with this Mac's macOS version, then the headings What happened, What you expected and Steps to see it again. Nothing else from the Mac is in it.
- [x] **The Help menu has no old feedback items** (added 2026-12-28; passed 2026-12-29)
  - Do: open the **Help** menu.
  - Look for: **Staged Help**, **Credits** and **Report an Issue…**, and no **Report a Problem…**, **Suggest an Idea…** or **Manual Checks…**.
- [x] **Help and the README point to the privacy page** (added 2026-12-28; passed 2026-12-29)
  - Do: choose **Help ▸ Staged Help** and open **Limitations**. Then open the README on Staged's GitHub page.
  - Look for: Limitations has a **Privacy** line that describes Report an Issue… and names `PRIVACY.md`; the README's "It does not change your files" line links to PRIVACY.md, and the link opens Staged's privacy policy.
