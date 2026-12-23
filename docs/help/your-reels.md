---
title: Your own reels
verified_version: 1.0.0
verified_commit: bce1cb6
macos: "27.0.1"
status: reviewed
---

# Your own reels

Staged can open a reel file of its own. There are two kinds: a file ending in `.reel`, and a plain reel file ending in `.json`.

## Open a reel

1. Choose **File ▸ Open…**, or press **⌘O**.
    - You should see: a file dialog. Choose a `.reel` or `.json` file, then click **Open**.
2. Or drag a file onto the Staged window, or onto the Staged icon in the Dock.
    - You should see: the file appears under **Opened** in the list on the left, with its first scene shown, paused. Press **Space** to play it.

The file is listed under **Opened** after you open it. A reel that is already listed is selected, not listed twice.

## Open a file you used before

1. Choose **File ▸ Open Recent**, then the file's name.
    - You should see: the file opens. **Clear Menu** empties this list.

## Remove a file from the list

1. Right-click the file under **Opened**, then choose **Remove from Opened List**.
    - You should see: the file leaves the list. The file itself is not deleted.

To remove every opened file at once, choose **File ▸ Clear Opened List**. This also empties **Open Recent**. The bundled reel and the examples stay.

## If a file cannot be opened

Staged shows a message that names the file and says what is wrong with it. For example:

- **the file could not be read as a staging file**: the file is not valid JSON, or it holds a number far too large to read, or a place in it is missing a field or has one in the wrong form.
- **not a JSON object**: the file is valid JSON, but it is a list and not a reel.
- **place yard is not a block of fields**: a place (here, `yard`) is written as a single value. A place is a set of fields inside `{` and `}`.
- **the staging file has no scenes**: the file has no scenes to play.
- **scene needs an id and a known place**: a scene has no `id`, or its place is missing or is not one the file defines.

The message does not change anything else. The reel on screen stays as it was, and Staged keeps running. Fix the file, then open it again.

## If a file cannot be found

When Staged starts, it looks for each file under **Opened**, and can find a file you have moved. A file it cannot find stays under **Opened**, greyed, with **Can't find** and the file's name. You cannot choose it. Right-click it to remove it from the list.
