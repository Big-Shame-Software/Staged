---
title: Your library
verified_version: 1.0.0
verified_commit: bce1cb6
macos: "27.0.1"
status: reviewed
---

# Your library

The library is the first thing Staged shows: a shelf of reels, each with its cover, ready to play. To come back to it from the player, click **Library** in the toolbar, or choose **View ▸ Show Library** or press **⇧⌘L**.

## What the library shows

The list on the left, under **Library**, has three parts. Each shows how many reels it holds.

- **All Reels**: every reel in the library.
- **Added**: reels you added from a reel file.
- **Comes with Staged**: the reels that come with the app (see "What comes with Staged" below).

The grid shows a cover for each reel, its title, and the lengths it has, in words. For example: "Trailer · Summary".

A warning-triangle symbol and the words "Not from Big Shame Software" under a reel's title mean the reel came from a list of reels that Big Shame Software doesn't keep. Lists of reels to download come in a later version, so this version of Staged doesn't show the mark yet.

## What comes with Staged

Seven reels come with Staged:

- **Ethan Frome**, from Edith Wharton's 1911 novel, drawn in the house style, in four lengths: **Trailer**, **Summary**, **Abridged** and **Full**. The characters speak lines from the book, and the narrator's telling shows as captions. Its opening card carries a content warning: "Content warning: this story includes a suicide attempt." The scene cuts away before the sled reaches the tree, and nothing shows the crash.
- **Plan 9 from Outer Space**, drawn in the house style, in the same four lengths. It's a public-domain film.
- **Street Scene**, from the 1929 play by Elmer Rice, drawn in the house style, in the same four lengths. The characters speak lines from the play. When someone says something bigoted, two small red horns show on their head, and on their speech balloon, while they say it. Its opening card carries this notice, which Help ▸ Credits also shows: "Adapted from *Street Scene* (1929) by Elmer Rice, which is in the public domain in the United States. It may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show this reel."
- **House stock**, a short sampler of ordinary drawings that any reel can use: a road, a waterside and a room. It shows the length **Full**.
- **The Cabin on the Cliff**, **The Last Roll** and **The Window**, Staged's own reels. Each shows the length **Full**.

Every other reel comes as a reel file that you add (see "Add a reel" below). The drawings that the house productions are made from are in the Catalogue window (**Window ▸ Catalogue**).

## Play a reel

1. Click a reel's cover.

    You should see: the player, with the reel playing from the start. A reel with more than one length asks which one first (see "Choosing a length" below). The reel you had open last picks up where you left it instead. The player works as described in [Quick Start](quick-start.html).

2. To go back, click **Library** in the toolbar.

    You should see: the library again. The reel is paused.

## Choosing a length

Some reels come in more than one length: a trailer, a summary, an abridged cut and the full reel. When you choose a reel like that, Staged lists its lengths before it plays.

- Each length shows its running time, for example "5 min 34 s".
- A length that gives away the ending says **Shows the ending**. A length that doesn't says **No spoilers**. A trailer never shows the ending.
- The first length is chosen at the start, so **Return** plays it. That's the trailer, when the reel has one.
- After you play a length, the list starts on that length next time, marked **Chosen last time**. The order of the list stays the same.

1. Click the length you want, or move to it with the arrow keys.
2. Click **Play**, press **Return**, or double-click the length.

    You should see: the player, with that length playing. The window's title names the reel and the length, for example "Plan 9 from Outer Space · Summary".

To close the list without playing, click **Cancel** or press **Escape**. You can also right-click a reel's cover and choose a length by name, such as **Play Summary**.

A reel with one length plays at once, with no list.

## Find a reel by title

1. Type part of a title in **Search by title** at the top of the window.

    You should see: only the reels in the chosen part of the list whose titles match.

2. To see the whole list again, clear the search field.

## Use the keyboard

Click in the shelf first if the keys do nothing.

- The arrow keys move the outline between covers.
- **Return** or **Space** plays the outlined reel, or lists its lengths first if it has more than one.
- **⌘Delete** asks to remove the outlined reel, if it is an added reel.

## Add a reel

A reel file ends in `.stagedreel`. It holds a reel's lengths, its drawings, a cover and its credits. To make one of your own, see **Make a reel file to share** in [Make your own reel](make-your-own-reel.html).

1. Choose **File ▸ Add Reel…**, or press **⇧⌘A**. You can also click **Add Reel…** in the toolbar.

    You should see: a file dialog.

2. Choose a `.stagedreel` file, then click **Add**.

    You should see: "Adding <name>…" in the toolbar while Staged adds the reel. Then the reel appears under **Added**.

The stock drawings the reel brings appear in the Catalogue window (**Window ▸ Catalogue**), under **From reels**. Its own cast and named things stay inside the reel.

You can also drop a `.stagedreel` file on the Staged window, or double-click one in Finder.

Until you add a reel, **Added** shows **No added reels yet**, with an **Add Reel…** button.

## If a reel is not added

Staged shows a message.

- **Staged didn't add “<name>”**: the message says "Nothing was added. This reel file has a problem:" (or "problems:"), then one line for each reason. For example: "The trailer must be spoiler-free ("spoilers": false)." Nothing in your library changes. Fix the file, then add it again.
- **“<title>” is already installed**: "Your library has version N. A reel file replaces it only when its version is higher." For a reel that comes with Staged, such as Plan 9 from Outer Space, it says "Staged comes with version N." instead.
- **Updated “<title>”**: "Version N replaces version M in your library." This is the result when the reel file's version is higher than the one you have.

## Remove a reel

1. Right-click the reel's cover under **Added** and choose **Remove from Library…**. Or outline an added reel and choose **File ▸ Remove from Library…**.

    You should see: a sheet that asks "Remove “<title>” from your library?" It says: "Its reels and drawings are deleted from Staged. Stock drawings that another reel uses stay. To have it back, add its reel file again."

2. Click **Remove**. To keep the reel, click **Cancel** or press **Escape**.

    You should see: the reel leaves the library. **Remove** has no key, so you have to click it.

Reels under **Comes with Staged** can't be removed. The menu item isn't offered for them.

Written for Staged 1.0.0 on macOS 27.0.1.
