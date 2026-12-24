---
title: Making a reel in Staged (first steps)
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Making a reel in Staged (first steps)

Written for the next version of Staged (unreleased) on macOS 27.0.1.

The reel maker is a window for making and changing a house-style reel without writing its text by hand. This version is small. It opens a reel, shows its scenes, plays it, and saves it. It changes the reel's title, which scenes there are and in what order, each scene's place, time of day and name, and the pieces on the stage: settings and interiors.

It doesn't yet put people or animals on the stage, or set what they do. For those, edit the reel's text as [Make your own reel](make-your-own-reel.html) describes. A later version adds them to this window.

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

For the rest of what a scene holds, such as its people and what they do, edit the reel's text.

## Putting things on the stage

The window has three columns: the scene list with the **Library** under it on the left, the stage with the play head and the scene's fields in the middle, and the **Inspector** on the right.

### The Library

The **Library** shows the drawings a scene's pieces can use: house stock first, then the stock of the reel files added to this Mac. It holds settings and interiors only. People and animals aren't in it yet. Type in the search field to filter by name.

A drawing that carries a licence shows a © mark and "(licensed)". A reel that uses it can't be exported as a web page or shared, and Staged quotes the licence when you try.

### Put a drawing on the stage

- Drag it from the **Library** onto the stage. The point where you let go is where its feet go: its middle at that point, its feet on the line there.
- Or double-click it, or choose **Add to Stage** from its right-click menu. It goes in the middle of the view, on the scene's main ground: a street's sidewalk, a room's floor, open country's ground.

You should see: the drawing on the stage, with a dashed outline and corner handles, chosen.

If the scene's title card is showing, a drop is refused and a line under the stage says so. Move the play head past the card and try again.

### Where a drop lands

The stage reads the height of the point you let go at, and the band under it settles the height:

| Place | Band | Where it stands |
|---|---|---|
| A street | back line | the line where building fronts stand (1450) |
| | sidewalk | wherever on it you let go |
| | kerb | the kerb line (1690), for lamps and hydrants |
| | road | wherever on it you let go |
| A room | on the wall | wherever you let go, up to a height of 1300 |
| | against the wall | the floor line (1660) |
| | floor | wherever on it you let go |
| Open country | horizon | the horizon line (1450) |
| | ground | wherever on it you let go |
| | near | wherever on it you let go |

A band that is a line snaps the piece to it. A strip keeps the height you chose.

A scene with no `camera` shows everything in it, so its picture changes shape as you add pieces. To hold the view still, give the scene a `camera` in the reel's text, as [Make your own reel](make-your-own-reel.html) describes. Nothing is written to the reel as a band: the piece gets an `x` (its left edge) and a `y` (the line it stands on), as in a reel written by hand.

### Choose, move and change a piece

- **Choose:** click a piece. It gets a dashed outline with corner handles. The topmost piece under the pointer is chosen. The outline is the window's own; it never appears in the reel, in the player or in an export.
- **Move:** drag the chosen piece. It lands by the same band rule. The arrow keys move it 5 units, and **⇧** with an arrow moves it 50, exactly.
- **Remove:** press **Delete**, or click **Delete Piece** in the Inspector.
- **Let go:** press **Escape**.

Each change can be undone with **Edit ▸ Undo** (**⌘Z**): one for each drag, nudge or field.

The **Inspector** shows the chosen piece's drawing and its catalogue id, and these fields:

| Field | What it sets |
|---|---|
| **Name** | the piece's `id`, which actors and the camera use |
| **Look** | its `variant`: the drawing's own variants, such as a lamp post's `LIT` or a television's `ON` |
| **X**, **Y** | where it is |
| **Band** | a menu that moves it to a band |
| **Stands on** | `on`: the ground, or a named piece before it; then **Sink**, how far it sinks into that piece |
| **Layer** | what is drawn over what: higher over lower |
| **Size** | `scale`; 1 is its own size |
| **Lean** | its tilt, in degrees |
| **Flip** | face the other way |
| **Glow at night** | whether it glows at night |
| **Solid** | walkers go around it |

The Inspector doesn't show the fields `skip`, `head` and `far`. It keeps them as written and lists them. Pieces already in a reel, written by hand or from a production, can be chosen and changed the same way. Everything else in the file stays as written.

The **Check** list stays live while you place things. A problem that names a piece chooses that scene and that piece when you click it. A piece the check left out shows in the Inspector marked "Not drawn".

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
