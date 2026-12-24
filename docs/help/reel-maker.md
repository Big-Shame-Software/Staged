---
title: Making a reel in Staged (first steps)
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Making a reel in Staged (first steps)

Written for the next version of Staged (unreleased) on macOS 27.0.1.

The reel maker is a window for making and changing a house-style reel without writing its text by hand. This version is small. It opens a reel, shows its scenes, plays it, and saves it. It changes the reel's title, which scenes there are and in what order, and each scene's place, time of day and name. It puts pieces on the stage (settings and interiors), and people, animals and vehicles, with where they start and where they go. A timeline sets when each action happens and how long it lasts.

It doesn't yet set captions, cards or cameras. For those, edit the reel's text as [Make your own reel](make-your-own-reel.html) describes. A later version adds them to this window.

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
- Click or drag the time ruler on the **Timeline** to see the scene at any moment.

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

For the rest of what a scene holds, such as captions, cards and cameras, edit the reel's text.

## Putting things on the stage

The window has three columns: the scene list with the **Library** under it on the left, the stage with the play head and the scene's fields in the middle, and the **Inspector** on the right.

### The Library

The **Library** lists people, animals, settings and interiors: house stock first, then the stock of the reel files added to this Mac. Vehicles are in it too. People and animals come first in each section. Type in the search field to filter by name.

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

## People and where they go

A person, an animal or a vehicle dropped on the stage joins the scene's cast as an actor. The reel gets `"actors": { "<name>": { "use": "<drawing>" } }` and `"start": { "<name>": [x, y] }`.

### Put a person on the stage

Drag a person, an animal or a vehicle from the **Library** onto the stage, or double-click it, as for a piece.

You should see: the actor on the stage, chosen, and the cast inspector on the right.

- `x` is the drawing's left edge and `y` is its ground line, so the drawing's middle lands where you let go. A person's height follows the same band rule as pieces.
- The name is the stock person's first name (`robin`), or else the drawing's name (`old-car`). If the name is taken, it is numbered.
- A vehicle's right-click menu in the **Library** also offers **Add as a Piece That Stays Put**, for a parked car as scenery.

A vehicle stands on the road. Dropped or dragged anywhere else on a street, it goes to the nearest lane (far lane y 1760, near lane y 1840), and a line under the stage says so.

### Choose, move and delete an actor

- **Choose:** click it. A click chooses whatever is drawn on top, person or piece.
- **Move:** drag it, or use the arrow keys (5 units, **⇧** 50). **Escape** lets go. These change only where the actor starts. Its walks still end where they did.
- **Delete:** press **Delete**, or click **Delete Actor**. The actor goes, with its own actions and its place as a vehicle's driver.

When there is something like that to lose, a dialog asks first and says what goes, for example "Delete jo? Its one action goes with it. You can undo this." Actions or marks of other actors that name it stay, and the **Check** list lists them.

Each change can be undone with **Edit ▸ Undo** (**⌘Z**).

### The cast inspector

When an actor is chosen, the **Inspector** shows these fields:

| Field | What it sets |
|---|---|
| **Name** | the actor's name. Renaming changes every place the scene names it |
| **Drawing** | another drawing of the same kind |
| **Look** | clothes, or a vehicle's livery such as POLICE or AMBULANCE |
| **Skin**, **Hair**, **Hair colour**, **Moustache**, **A child's head** | a person's head: **Hair** is the head's `top`, and **Hair colour** is `#rrggbb` |
| **Starts** | on the ground, on a named piece, or inside (for a driver or rider); then **X** and **Y** |
| **Holds** | an interiors drawing held in the hand from the start; not for vehicles |
| **Driver** | a vehicle's driver: a person in the scene; vehicles only |
| **Size**, **Layer**, **Glow at night** | as for a piece |

The Inspector keeps fields it doesn't show as written, and lists them. House reels describe an actor this way. The traits in the format spec's cast blocks (hat, top style, carrying) aren't house-reel fields, so the maker doesn't offer them.

### Say where they go

The **Actions** list shows the chosen actor's actions in order. Each has a button to change where it goes and one to remove it.

1. Choose an actor.
2. Click **Go to**, beside **Actions**.

    You should see: the stage dim slightly. Seats are boxed ("Sit on kitchen-chair") and so are vehicles ("Board old-car"). The actor's walk and drive targets show as numbered dots. For a vehicle, its two lanes show as dashed lines.

3. Click the stage. Each click adds one action at the end of the actor's list:

    | Where you click | What is added |
    |---|---|
    | A seat (an interiors drawing, such as a kitchen chair or the sofa) | `sit`, with `on` its id. A seat with no id gets one |
    | Another actor that is a vehicle | `board`, with `into` it |
    | Anywhere else on the ground | `walk`, with `to: [x, y]`. The walker ends with their middle on the click |
    | The road, for a vehicle | `drive`, with `to: x`, along its lane |

4. Press **Escape** to turn **Go to** off.

An animal only walks. A flying drawing gets no **Go to** target. The overlay is never in a saved, played or exported picture.

**Sit Down Here** adds a `sit` with no seat. The person sits on the ground where they are, for example on a doorstep after walking to it.

To change where an action goes, use its button in the **Actions** list, then click. A click can't change one kind into another. A walk's target is changed by clicking the ground, and a sit's by clicking a seat.

There is no window to stand at: house drawings have no window spots.

### Timing

Timing is set on the timeline. See [Timing a scene](#timing-a-scene).

A check line that names an actor, or one of its actions, chooses that actor when you click it.

### Example

With clicks only, make a street with a house front, a kitchen chair, Robin, Alex, Jo and the old car. Robin walks to the doorstep and sits down there. Alex sits on the chair. Jo boards the car.

You should see: the reel saves, passes the check and plays.

A car told to drive off at once leaves before Jo reaches it, and the check says Jo's board is left out. When things happen is set on the timeline. See [Timing a scene](#timing-a-scene).

## Timing a scene

The **Timeline** under the stage shows when each action happens.

### What the timeline shows

- A row for each actor, in the scene's order, then a row for any offstage voice.
- A bar for each action. A say or think bar shows its words.
- A grey **Card** band on the ruler, for the scene's title card and the reel's opening.

Each actor's actions run one after another, so each bar starts where that actor's previous bar ends. The bar's end tells you how its length was set:

- A solid end: the reel gives the seconds.
- A dashed end: the default length, 3 seconds, or the reading time for a say or think.
- A hatched bar marked "wait": a pause.
- A thin red mark: an action the reel leaves out.
- A red outline and a warning sign: an action the **Check** list names.

### Move the play head

Click or drag the time ruler, or click an empty part of a row. The stage shows that moment. The **−** and **+** buttons zoom, and **Fit** fits the scene to the width.

### Change how long an action lasts

Drag the right end of its bar. The reel gets the action's `seconds`, to a tenth of a second, and at least a tenth. A wait right after the action gives or takes the time, so later actions keep their times.

### Change when an action starts

Drag the bar. The reel gets the wait before it, changed or put in: a `stand` with `seconds`, or a vehicle's `stop`. A wait after the bar gives the time back. Bars snap to the play head and to the ends of other actors' bars, which helps you time one line after another.

### What it won't do

Staged beeps and says why in a line under the stage when you try to:

- start an action before the one before it ends;
- move a wait. Drag its end, or delete it;
- put a wait before a seated person's next action. A stand would stand them up, so the line says "Robin is seated; a wait would stand them up. Lengthen the sit, or add a Stand first." Lengthen the sit instead;
- move an offstage voice's line. A voice isn't in the scene, so it can't wait; drag the end of the line before it instead;
- make a wait longer than an hour (3600 seconds);
- drag while the **Check** list is catching up.

### Add an action

Click **+** on a row, or right-click the row. The action goes in at the play head. An offstage voice row has no **+**.

| Actor | Gets |
|---|---|
| A person | Walk To…, Sit Here, Sit On…, Wait (Stand), Say…, Think…, Take, Give To, Board, Alight…, Climb |
| An animal | Walk To…, Sit Here, Wait (Stand) |
| A vehicle | Drive To…, Stop (Wait), Park, Say… |
| A flying actor | Fly To…, Wait (Stand), Say… |

Walk To…, Sit On…, Drive To…, Fly To… and Alight… wait for a click on the stage. Say… and Think… ask for the words. An action inside a wait splits the wait. After the actor's last action, a wait fills the gap.

### Choose and delete an action

Click a bar. The **Inspector** shows its time, **Seconds** (empty means the default; **Default** empties it), **Words** for a say or think, and **Delete Action**. Delete, with a bar chosen, removes that action, not the person. Every change can be undone with **Edit ▸ Undo** (**⌘Z**).

### Example

1. In a scene with Robin and Alex, give Robin a walk. Drag the end of its bar to 6.5 seconds.
2. Move the play head to the end of Robin's walk. Click **+** on Robin's row and choose **Say…**. Type "Morning, Alex." and click **Add**.
3. Move the play head half a second after Robin's balloon goes. Click **+** on Alex's row, choose **Say…**, and type the answer.

You should see: Alex's bar starts half a second after Robin's say bar ends. The reel saves, passes the check and plays as timed.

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
