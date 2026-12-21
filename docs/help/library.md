---
title: Your library
verified_version: 0.1.0
macos: "27.0.1"
status: draft
---

# Your library

The library is the first thing Staged shows: a shelf of reels, each with its cover, ready to play. To come back to it from the player, click **Library** in the toolbar, or choose **View ▸ Show Library** or press **⇧⌘L**.

## What the library shows

The list on the left, under **Library**, has three parts. Each shows how many reels it holds.

- **All Reels**: every reel in the library.
- **Added**: reels you added from a reel file.
- **Comes with Staged**: reels that come with the app. Each shows the length **Full**.

The grid shows a cover for each reel, its title, and the lengths it has, in words. For example: "Trailer · Summary".

A warning-triangle symbol and the words "Not from Big Shame Software" under a reel's title mean the reel came from a list of reels that Big Shame Software doesn't keep. Lists of reels to download come in a later version, so this version of Staged doesn't show the mark yet.

## Play a reel

1. Click a reel's cover.

   You should see: the player, with the reel's first length playing from the start. The reel you had open last picks up where you left it instead. The player works as described in [Quick Start](quick-start.html).

2. To go back, click **Library** in the toolbar.

   You should see: the library again. The reel is paused.

A reel you added plays its first length. Choosing another length comes in a later version.

## Find a reel by title

1. Type part of a title in **Search by title** at the top of the window.

   You should see: only the reels in the chosen part of the list whose titles match.

2. To see the whole list again, clear the search field.

## Use the keyboard

Click in the shelf first if the keys do nothing.

- The arrow keys move the outline between covers.
- **Return** or **Space** plays the outlined reel.
- **⌘Delete** asks to remove the outlined reel, if it is an added reel.

## Add a reel

A reel file ends in `.stagedreel`. It holds a reel's lengths, its drawings, a cover and its credits.

1. Choose **File ▸ Add Reel…**, or press **⇧⌘A**. You can also click **Add Reel…** in the toolbar.

   You should see: a file dialog.

2. Choose a `.stagedreel` file, then click **Add**.

   You should see: "Adding <name>…" in the toolbar while Staged adds the reel. Then the reel appears under **Added**.

You can also drop a `.stagedreel` file on the Staged window, or double-click one in Finder.

Until you add a reel, **Added** shows **No added reels yet**, with an **Add Reel…** button.

## If a reel is not added

Staged shows a message.

- **Staged didn't add “<name>”**: the message says "Nothing was added. This reel file has a problem:" (or "problems:"), then one line for each reason. For example: "The trailer must be spoiler-free ("spoilers": false)." Nothing in your library changes. Fix the file, then add it again.
- **“<title>” is already installed**: "Your library has version N. A reel file replaces it only when its version is higher."
- **Updated “<title>”**: "Version N replaces version M in your library." This is the result when the reel file's version is higher than the one you have.

## Remove a reel

1. Right-click the reel's cover under **Added** and choose **Remove from Library…**. Or outline an added reel and choose **File ▸ Remove from Library…**.

   You should see: a sheet that asks "Remove “<title>” from your library?" It says: "Its reels and drawings are deleted from Staged. Stock drawings that another reel uses stay. To have it back, add its reel file again."

2. Click **Remove**. To keep the reel, click **Cancel** or press **Escape**.

   You should see: the reel leaves the library. **Remove** has no key, so you have to click it.

Reels under **Comes with Staged** can't be removed. The menu item isn't offered for them.

Written for Staged 0.1.0 on macOS 27.0.1.
