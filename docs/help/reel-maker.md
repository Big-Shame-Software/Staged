---
title: Making a reel in Staged (first steps)
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Making a reel in Staged (first steps)

Written for the next version of Staged (unreleased) on macOS 27.0.1.

The reel maker is a window for making and changing a house-style reel without writing its text by hand. This first version is small. It opens a reel, shows its scenes, plays it, and saves it. It changes whole scenes only: the reel's title, which scenes there are and in what order, and each scene's place, time of day and name.

It doesn't yet put people or things on the stage, move them, or set what they do. For those, edit the reel's text as [Make your own reel](make-your-own-reel.html) describes. A later version adds them to this window.

## Start a new reel

1. Choose **File ▸ New Reel** or press **⌘N**.

    You should see: a window called **Untitled**, with one scene on a street by day and a lamp post at the kerb. The **Check** list under the stage says **No problems.**

    The lamp post is there because a scene with nothing in it isn't drawn. It is house stock, which every reel on this Mac can use.

2. Type a title in the box at the top. It's kept when you press **Return** or click anywhere else.
3. Choose **File ▸ Save** or press **⌘S**, and choose a name and a place for the file.

    You should see: the file name as the window's title. A saved reel is an ordinary `.reel` file.

## Open a reel you have

1. Choose **File ▸ Open in Reel Maker…** or press **⌥⌘O**.
2. Choose a `.reel` file and click **Open**.

    You should see: the reel's scenes in the list on the left, each with its place, its frame, its time of day and its length. The first scene is drawn on the stage.

To change the reel the player is showing, choose **File ▸ Edit in Reel Maker**. It is greyed on the library and for a reel in the older format.

### Two ways to open a reel

| | Opens the reel in | To |
|---|---|---|
| **File ▸ Open…** (**⌘O**), **Open Recent**, a double-click in Finder, a file dropped on Staged | the player | watch it |
| **File ▸ Open in Reel Maker…** (**⌥⌘O**), **File ▸ Edit in Reel Maker** | the reel maker | change it |

Both use the same **Open Recent** list, and **Open Recent** plays a reel in the player.

The reel maker opens only house-style reels (`"format": "staging/2"`). A reel in the older `staging/1` format doesn't open here; Staged says so, and it still plays with **File ▸ Open…**.

A reel inside a reel file (`.stagedreel`) or inside Staged itself opens, but it can't be changed in place. The window says so, and **Save** asks where to put a copy. A copy saved somewhere else may not find its drawings, because the reel names its drawings' folder relative to where it sat; the **Check** list then says which drawings it can't find.

## Look at a scene

- Click a scene in the list to show it on the stage.
- Drag the slider under the stage to see the scene at any moment.

## Play the reel

1. Click **Play** at the top right.

    You should see: the reel playing from the scene you chose, as the player plays it. The list follows the scene that's playing.

2. Click **Pause** to stop, or **From This Scene** to start again from the chosen scene.
3. Click **Edit** to go back to changing the reel.

## Change scenes

Each change can be undone with **Edit ▸ Undo** (**⌘Z**).

- **Add a scene:** click **+** under the list. The new scene follows the chosen one, on the same set: the same place, camera and pieces, with no people in it.
- **Duplicate a scene:** click the button beside **+**. The copy is the whole scene, people and all, with a new id.
- **Remove a scene:** click **−**. A reel keeps at least one scene.
- **Move a scene:** click the up and down arrows under the list.
- **Rename a scene:** type in **Scene name** under the stage, then press **Return** or click anywhere else. An empty name shows as "Scene 1", "Scene 2" and so on.
- **Change the place:** choose one of the reel's places from **Place**. **New Place** adds a place with a street, a room or open country, by day, and uses it for this scene.
- **Change the time of day:** choose from **Time**. **The place's** uses the place's own time; any other choice is for this scene only.

These are the choices the reel format has. For the rest of what a scene holds, edit the reel's text.

## The Check list

The **Check** list under the stage is the check `StageRender --check` makes, using the drawings on this Mac. It runs again after every change. On a long reel it takes a few seconds, and the stage shows **Drawing…** until it's done.

- A **problem** is something left out when the reel plays: a drawing that can't be found, a scene with nothing to draw. Click a problem to show its scene.
- A **note** is worth a look but isn't a mistake, such as a line of speech split into two balloons.

A reel with problems still saves. The list says so, and the player leaves out what each problem names.

## What saving keeps

- A reel you open and save without a change is saved exactly as it was, byte for byte.
- A change rewrites only what it changes. Fields the reel maker doesn't edit, including ones Staged doesn't know, stay as they are and where they are, and so do your line breaks and spacing.
- New text, such as an added scene, is written the way the rest of the file is written: the same indent, and the same way of writing letters beyond plain ASCII.

## Where a new reel's drawings come from

A reel with no `catalogue` field, such as a new one, draws from the drawings on this Mac: first the house stock that comes with Staged, then the stock of every reel file you've added. To share such a reel with someone, add it to a reel file as [Make your own reel](make-your-own-reel.html) describes.

## If something didn't work

- **"The reel maker can't edit this file."** The file is a `staging/1` reel, or not a house-style reel. Play it with **File ▸ Open…** instead.
- **A scene shows "not drawn".** The engine left it out; the **Check** list has a problem that says why. A scene needs at least one piece or person.
- **Save asks for a place for a reel you opened.** The reel sits inside a reel file or inside Staged, which the reel maker never changes. Save a copy.
