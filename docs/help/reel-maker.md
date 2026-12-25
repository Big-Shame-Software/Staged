---
title: Making a reel in Staged (first steps)
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Making a reel in Staged (first steps)

Written for the next version of Staged (unreleased) on macOS 27.0.1.

The reel maker is a window for making and changing a house-style reel without writing its text by hand. This version is small. It opens a reel, shows its scenes, plays it, and saves it. It changes the reel's title, which scenes there are and in what order, and each scene's place, time of day and name. It puts pieces on the stage (settings and interiors), and people, animals and vehicles, with where they start and where they go. A timeline sets when each action happens and how long it lasts. It also sets the words on screen (cards, captions, horns, the credit and the rights notice) and the camera, with its moves. A sled can coast down a slope with people on it.

A few things are still written in the reel's text, such as a camera's `fit` list, cuts between shots and marks other than horns. [Make your own reel](make-your-own-reel.html) describes the text. [Limitations](limitations.html) lists them.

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

Cards, captions and the camera are set in the **Inspector** and on the timeline. See [Words on screen](#words-on-screen) and [The camera](#the-camera).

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

A scene with no `camera` shows everything in it, so its picture changes shape as you add pieces. To hold the view still, give the scene a camera. See [The camera](#the-camera). Nothing is written to the reel as a band: the piece gets an `x` (its left edge) and a `y` (the line it stands on), as in a reel written by hand.

### Choose, move and change a piece

- **Choose:** click a piece. It gets a dashed outline with corner handles. The topmost piece under the pointer is chosen. The outline is the window's own; it never appears in the reel, in the player or in an export.
- **Move:** drag the chosen piece. It lands by the same band rule. The arrow keys move it 5 units, and **⇧** with an arrow moves it 50, exactly.
- **Remove:** press **Delete**, or click **Delete Piece** in the Inspector.
- **Let go:** press **Escape**.

Each change can be undone with **Edit ▸ Undo** (**⌘Z**): one for each drag, nudge or field.

The **Inspector** shows the chosen piece's drawing and its catalogue id, and these fields:

| Field | What it sets |
|---|---|
| **Name** | the piece's `id`, which actors and the camera use. Renaming it changes every place the scene names it: a sit's, a climb's or a start's `on`, a take's `what`, a coast's `down`, another piece's **Stands on** and the camera's fit. The same word anywhere else, such as an actor's name or a line's words, stays as written |
| **Sign** | the words on its sign board, when the drawing has one (in house stock, the grocer's shop, the bakery and the café front). A drawing with more boards shows **Sign 2** and so on. The words are kept when you press Return or leave the field. Clear the field for a blank board |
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

Drag the bar. The reel gets the wait before it, changed or put in: a `stand` with `seconds` (a sled's has no pose), or a vehicle's `stop`. A wait after the bar gives the time back. Bars snap to the play head and to the ends of other actors' bars, which helps you time one line after another.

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
| A vehicle that drives | Drive To…, Stop (Wait), Park, Coast Down…, Say… |
| A sled (a vehicle drawn to stay put, `moves_by: "still"`) | Coast Down…, Say…, Think…, Wait (Stand) |
| A flying actor | Fly To…, Wait (Stand), Say… |

Walk To…, Sit On…, Drive To…, Fly To… and Alight… wait for a click on the stage. Say… and Think… ask for the words. An action inside a wait splits the wait. After the actor's last action, a wait fills the gap.

### Choose and delete an action

Click a bar. The **Inspector** shows its time, **Seconds** (empty means the default; **Default** empties it), **Words** for a say or think, and **Delete Action**. Delete, with a bar chosen, removes that action, not the person. Every change can be undone with **Edit ▸ Undo** (**⌘Z**).

### Example

1. In a scene with Robin and Alex, give Robin a walk. Drag the end of its bar to 6.5 seconds.
2. Move the play head to the end of Robin's walk. Click **+** on Robin's row and choose **Say…**. Type "Morning, Alex." and click **Add**.
3. Move the play head half a second after Robin's balloon goes. Click **+** on Alex's row, choose **Say…**, and type the answer.

You should see: Alex's bar starts half a second after Robin's say bar ends. The reel saves, passes the check and plays as timed.

## Words on screen

Cards, captions and horns marks are the words and signs that aren't a balloon. Each change is one step for **Edit ▸ Undo** (**⌘Z**). Text you type is kept when you press **Return** or click away from the field. Text a field won't take beeps, and the field goes back to what is written.

### The scene and reel inspector

With no piece or person chosen (press **Escape** to let go), the **Inspector** shows two tabs:

- **Scene:** the chosen scene's **Card**, **Captions**, **Marks** and **Camera**. (The camera is in [The camera](#the-camera).)
- **Reel:** the reel's **Credit**, **Opening card** and **Rights notice**.

Fields that take a length of text show a count, such as "12 of 200". The count turns red when the text is too long.

The timeline has four rows under the actors' rows: **Cards**, **Captions**, **Marks** and **Camera**. Each has a **+** menu. Click an item to choose it; the **Inspector** shows it and scrolls to it. An item the reel leaves out is a thin red mark with a warning sign, and the **Inspector** says "Not shown: the check says why."

### A scene's card

A card is a full-frame title that shows before its scene.

1. Choose the scene. In the **Inspector**, on **Scene**, click **Add Card**. Or click **+** on the **Cards** row and choose **Add Card**.

    You should see: a **Title** field, filled with the scene's name (or its id, when it has no name), and a **Cards** row item named "Card" at the start of the scene.

2. Change **Title**. To add a line under it, click **Add Line** and type in the new line. A card has up to three.
3. Set **Seconds**, or leave it empty for the default of 4 seconds. **Default** empties it again.
4. Click **Remove Card** to take the card out.

On the timeline, drag the right end of the card's item to change how long it shows. A card comes before its scene, so it can't be dragged to another time.

### The opening card, the credit and the rights notice

The opening card shows before the first scene.

1. Click the **Reel** tab. Under **Opening card**, click **Add Opening Card**. (The **+** menu on the **Cards** row also has **Add Opening Card**, for the first scene only.)

    You should see: a card with the reel's title, and an "Opening" item at the start of the **Cards** row.

2. Edit its **Title**, lines and **Seconds** as for a scene's card.
3. Type who made the reel in **Credit**.
4. Type who owns what in **Rights notice**. The notice shows under the opening card's lines.

**Credit** and **Rights notice** are the reel's own. An empty field takes its text out of the reel.

### Captions

A caption is a line of words in a band along the bottom of the picture.

1. Move the play head to where the caption starts.
2. Click **Add Caption at Play Head…** on **Scene**, or click **+** on the **Captions** row and choose it.
3. Type the words under "What does the caption say?" and click **Add**.

    You should see: a caption item on the **Captions** row, starting at the play head, and a **Caption 1** block in the **Inspector**.

A caption shows for its reading time until you set **Seconds**. Its fields are **At** (when it starts, in seconds into the scene), **Seconds** and a **Sound: shown in square brackets** switch, which draws it in italics in square brackets, as a sound in a film's captions. Click the trash button to remove it.

Words given their own seconds can go by too fast to read. When a caption, a card, or a say or think, has more than 20 characters a second in any of its balloons, the **Check** list gives a note with the seconds that would do. It is a note, not a problem: the reel plays as written.

On the timeline, drag a caption's item to change when it starts, or its right end to change how long it shows. It starts inside its scene and before the scene's actions end.

### An action's own caption

An action can carry a caption that shows for as long as the action lasts.

1. Click an action's bar on its row.
2. Type in **Caption** in the **Inspector**. Empty it to take the caption out.

You should see: a lighter item on the **Captions** row, the length of the bar. It moves and changes length with its action. To move it, drag the action's bar. The **Inspector** for the caption has **Choose Action** and **Remove Caption**.

There is no **Caption** field for a say or a think, which show their own words, or for an offstage voice.

### Horns

Horns are the in-the-moment callout for a bigoted line: two small red horns on the speaker's head. They tell the viewer that the words are the speaker's, not the film's. They follow the head in every pose.

Only a person with a house head can wear them. A scene with no such person has no horns menu items; it says "No person with a head in this scene".

- **On a time:** on **Scene**, under **Marks**, choose **Add Horns at Play Head…** and then a person. Or click **+** on the **Marks** row and choose **Horns on** a name. The mark starts at the play head and lasts 3 seconds, or until the scene's actions end. Its fields are **Person**, **From** and **To**; an empty **To** runs to the scene's end.
- **On an action:** click the person's action bar and switch on **Horns: a mark on the head while this lasts**.

A mark written as `devil-ears` or `anti-halo` is read as horns. It shows as "devil-ears (read as horns)" and is kept as written until you turn it off. A mark with any other word isn't a mark; the **Inspector** says "(not a mark)" and keeps it.

### What it won't do

- A card shows for 0.5 to 60 seconds. A title is up to 160 characters, and a card has up to 3 lines of 80 characters each. A title can't be empty.
- A caption is up to 200 characters and can't be empty. It starts at 0 to 3600 seconds, and lasts 0.1 to 3600 seconds.
- A rights notice is up to 400 characters.
- A card isn't dragged to another time. The line under the stage says "A card comes before its scene; drag its end to change how long it shows." A card shows for 0.5 to 60 seconds when you drag its end; any other length gets "A card shows for 0.5 to 60 seconds."
- A caption or mark that rides on an action can't be moved or resized by itself. The line says "It rides on its action: drag the action's bar to move it."
- A caption can't start before its scene, or at or after the end of its actions. A mark has to stay inside its scene. The line under the stage says so.
- A mark can't end at or before its start.
- A say or a think has no **Caption** field, because a caption on one isn't shown. An offstage voice has none either, and can't wear horns, because it has no head in the picture. A person with no house head, an animal or a vehicle has no **Horns** switch.
- Horns are the only mark the maker adds.
- An item the reel leaves out can't be moved or resized, because it takes no time.
- A drag is refused with a beep while the **Check** list is catching up.

### Example

1. In a scene with Robin and no card, press **Escape** so nothing is chosen. Move the play head to 2 seconds.
2. Click **+** on the **Captions** row and choose **Add Caption at Play Head…**. Type "A door shuts." and click **Add**.
3. On the **Captions** row, drag the right end of the new item to 5 seconds. On the **Scene** tab, switch on **Sound: shown in square brackets**.
4. On **Scene**, click **Add Card**. Change **Title** to "Morning". Click **Add Line** and type "A June street".

    You should see: the card's 4 seconds at the start of the timeline, and the caption's item moved along with the rest of the scene, from 6 to 9 seconds. The ruler counts from the start of the card; the caption's **At** is still 2, the seconds into the scene.

5. Click the **Reel** tab. Type "Made at home" in **Credit** and click away.
6. Click **Play**.

You should see: a card reading "Morning" and "A June street", then the scene, with "[A door shuts.]" along the bottom from 2 to 5 seconds into the scene. **Edit ▸ Undo** takes each step back in turn.

## The camera

A scene's camera sets what part of the set the picture shows. A scene with no camera shows everything in it. A camera move changes the camera during the scene.

### The camera

On **Scene**, under **Camera**, a line shows the camera at the play head as "Now:" and three numbers: x, y and width, in the reel's units.

- **No camera:** the **Inspector** says "No camera: the scene is framed as drawn." Click **Add Camera**. A camera's picture is always 16:9, and a scene with no camera is framed to fit what is in it, so the picture's shape can change. The new camera holds everything the scene showed at its start, with the ground where it was; what is added is sky above, or a little at each side.
- **A camera of numbers:** fields **X**, **Y** and **W** change it. **W**, the width, is at least 10. The numbers are kept as whole units.
- **A camera that fits** (`fit`, a list of names): the **Inspector** shows "Fits:" and the names, with **Use Numbers**. It asks "Use numbers for the camera?" and says "This replaces the camera's fit with its view at the start of the scene." Click **Use Numbers** to go on or **Cancel** to keep the fit. The **X**, **Y** and **W** fields aren't offered for a fit camera.

### Camera moves

A camera move eases the camera from where it is to a new view.

1. Move the play head to where the move starts.
2. Click **Add Camera Move at Play Head** on **Scene**, or click **+** on the **Camera** row and choose it.

    You should see: a "pan" item on the **Camera** row, and a **Move 1** block in the **Inspector**. The move starts at the play head, lasts up to 4 seconds, and ends with the camera moved right by half its width.

3. Change **At**, **Seconds**, **To X**, **To Y** and **To W** in the block to set where it ends. **To W** is at least 10. **Seconds** is 0.1 to 3600.

Click the trash button to remove a move.

### On the timeline

The **Camera** row shows each move as a bar from its start to its end. Drag the bar to change when it starts, or its right end to change how long it takes. The play head and other bars' ends pull the drag in.

### The stage follows the play head

Click or drag the time ruler, or play the reel, and the stage shows the camera at that moment, part way through a move, and the "Now:" line follows. The stage is drawn the way the player draws it.

### What it won't do

- A camera move needs a camera. When the scene has none, **Add Camera Move at Play Head** adds one in the same step, as **Add Camera** does. **Edit ▸ Undo** takes both back.
- House reels have no cuts between shots, only moves. A `shots` entry that is a cut stays in the reel's text, and the **Inspector** says "A cut, which house reels don't play; kept." It can be removed, but not edited.
- A camera move can't start before its scene, or at or after the end of its actions. It lasts 0.1 to 3600 seconds. The line under the stage says so.
- **Use Numbers** replaces a fit camera: its `fit` list becomes the numbers of its view at the start of the scene. **Edit ▸ Undo** brings it back.
- There is no room for a move when the play head is at the end of the scene: the line says "There's no room for a camera move at the play head: move it earlier in the scene."

### Example

1. Choose a scene with no camera and no card. Move the play head to 1 second.
2. On **Scene**, under **Camera**, click **Add Camera Move at Play Head**.

    You should see: a camera, "Now:" numbers, and a "pan" item on the **Camera** row from 1 second.

3. In the **Move 1** block, set **To X** to a larger number than the camera's **X**.
4. Drag the pan item's right end to 5 seconds.
5. Drag the play head along the ruler, then click **Play**.

You should see: the stage's view slide as you drag the play head, and the same slide when the scene plays.

## Finishing

This part covers a sled's coast down a slope, then saving and sharing a finished reel.

### A coast down a slope

A coast is a vehicle's run down a slope, with people sitting on it. The usual case is a sled on a snowy hill.

1. Choose a scene with a vehicle (the sled) and a piece whose drawing has a slope. Move the play head to where the coast starts.
2. Click **+** on the vehicle's row and choose **Coast Down… (click the slope)**.
3. Click the piece with the slope.

    You should see: a coast bar on the vehicle's row, chosen, with its fields in the **Inspector**.

    If the piece you click has no slope, Staged beeps and says "Click a slope for the coast, or press Esc." Press **Escape** to stop. A slope piece with no id gets one, so the coast can name it, in the same step.

4. In the **Inspector**, set the coast:

    | Field | What it sets |
    |---|---|
    | **Slope** | the slope the coast goes down. It is read only: it shows the piece's id, or "a written line" when the reel gives a line of points |
    | **Riders** | a switch for each person in the scene. Riders already written keep their order, front first. A rider you switch on goes behind them |
    | **Ends** | **Rest** slows the sled to a stop. **Cut** has it still going when the scene cuts away, so the coast must be the last thing in its scene |
    | **To** | an x on the slope where the run ends. Empty is the foot of the slope |

    You should see: the stage and the bar change as you set each field. Each change is one step for **Edit ▸ Undo** (**⌘Z**).

5. Drag the right end of the bar to change how long the run takes, as for any action. Without a length, the default of 3 seconds holds.

Renaming a person in the **Inspector** updates the riders of every coast that names them. Renaming the slope piece updates the coast that goes down it.

### What it won't do

- It doesn't draw a slope. The piece's drawing must have one, such as the snowy slope in Ethan Frome's drawings. House stock has no sled and no stock hill with a slope in this version.
- Riders sit in the house sit pose, with their legs hanging. The maker has no other.
- Only a vehicle coasts. A person, an animal or a flying actor has no **Coast Down…**.
- A written line for the slope can't be edited here, only kept. The **Slope** field says "a written line".

### Example

1. In a scene with a hill that has a slope, a sled, Robin and Alex, move the play head to 1 second.
2. Click **+** on the sled's row, choose **Coast Down… (click the slope)** and click the hill.
3. In the **Inspector**, switch on **Robin** and **Alex** under **Riders**. Set **Ends** to **Cut**.
4. Click **Play**.

You should see: the sled start down the hill with both riders on it, and the scene cut away while it is still moving. If the coast isn't the last thing in the scene, the **Check** list says so.

### Saving and sharing a finished reel

- **Save** (**⌘S**) writes the `.reel` file.
- A reel with no `catalogue` field draws from this Mac's drawings, so it needs a reel file added if you share it. See [Where a new reel's drawings come from](#where-a-new-reels-drawings-come-from).
- Removing a reel file from the **Library** keeps any house stock drawing that a saved reel uses. Staged looks at the reels the maker opened or saved (the last 100), the **Open Recent** reels, the reels opened in the player, and every open maker window.
- Staged can't see a reel it never opened, such as one written in a text editor and never opened in Staged, or a reel moved or renamed since. A drawing only such a reel uses goes with the removed reel file.

### Check before you share

1. The **Check** list says **No problems.**
2. Click **Play** and watch the whole reel through.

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
