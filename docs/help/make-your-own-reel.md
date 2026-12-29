---
title: Make your own reel
verified_version: 1.1.0
verified_commit: e7522ed
macos: "27.0.1"
status: draft
---

# Make your own reel

Written for Staged 1.1.0 on macOS 27.0.1.

A reel is a short piece made of scenes, played in order. A reel is a plain text file. Staged opens it and plays it, one scene at a time.

The easiest way to start is the reel maker: choose **File ▸ New Reel**. [Making a reel in Staged](reel-maker.html) shows how. Writing the text by hand is for what the maker doesn't do, for the older `staging/1` look, or for having a language model write the reel.

You can build a reel from any source: a silent film, a comic, a book, a family story, or something you made up. This guide uses a made-up example, and the examples in the app work the same way. Open **The Last Roll** under **Examples** to see a finished reel of three scenes. Read it beside this guide.

You need a text editor that keeps plain text, such as TextEdit set to plain text, or any code editor. You do not need Xcode for this part.

There are two kinds of reel. This page starts with the older kind, `staging/1`, drawn in the look of *The Cabin on the Cliff*. To make a reel in the house style from the drawings in the Catalogue, the look of *Plan 9 from Outer Space*, go to **Write a house reel** below. You can also have a language model write one for you; that is in the same part.

## Scenes

### The smallest reel

A reel needs a title, a credit line, a format and one scene. Copy this into a new file and save it as `my-first.reel`:

```json
{
  "title": "The Empty Cup",
  "credit": "An original by you",
  "format": "staging/1",
  "places": {
    "kitchen": {
      "name": "kitchen",
      "interior": true,
      "kind": "hall",
      "material": "plank",
      "ground": "plank",
      "weather": "clear",
      "time": "day",
      "features": ["table", "stool", "window"]
    }
  },
  "scenes": [
    {
      "id": "one",
      "title": "Sam walks to the table",
      "place": "kitchen",
      "actors": { "sam": { "cast": { "build": "man", "hat": "brim" } } },
      "start": { "sam": "off-left" },
      "actions": [
        { "actor": "sam", "verb": "walk", "to": "table", "seconds": 4 }
      ]
    }
  ]
}
```

What each part does:

- **title** is the name shown in the list of reels.
- **credit** is the line under the title. Say what the reel is based on, or who made it.
- **format** says which version of the reel format the file is written in. Use `staging/1`.
- **places** holds the places the scenes use. Here there is one, called `kitchen`.
- **scenes** is the list of scenes, in order. Here there is one, called `one`.

Open the file in Staged with **File ▸ Open…** (⌘O). It appears under **Opened** in the list of reels, paused. Then press **Space** to play it.

You should see: the title and credit in the sidebar, and one scene. Sam, a man in a brim hat, walks from the left edge to the table over four seconds.

### Scenes in order

Add a scene by adding another item to the `scenes` list, after a comma. Each scene needs its own `id`, which can be any name you choose, as long as no two scenes share one.

Each scene has a `place`, a list of `actors` (the people in it), a `start` for each actor, and a list of `actions`.

A scene lasts as long as its busiest actor's actions added together. In the example, Sam's one action takes four seconds, so the scene lasts four seconds. If Sam walks for four seconds and then stands at the table for three, the scene lasts seven.

You should see: while the reel plays, the scenes follow each other in order. Press the right arrow key, or choose a scene in the scene list, to jump to another scene.

## Places and people

### Places

A place sets the scene's setting: whether it is indoors or out, the walls or rock, the ground, the weather, and the features. Each feature is one thing in the picture, such as a table, a stove or a window.

Set `interior` to `true` for a room, and `false` for outdoors. A `pass` or a `claim` always draws outdoors, whatever `interior` says.

Every place needs all of these fields: `name`, `interior`, `kind`, `material`, `ground`, `weather`, `time` and `features`. Use the same word for the place's `name` and its key in `places`.

The reference below lists every word each field takes. In `material`, `ground` and `features`, a word the app does not know is matched to a close one, replaced with a usual one, or dropped, and Staged logs it. The reel still plays. The check described further down lists those words, so you can pick known ones. It does not report an unknown word in `kind`, `weather` or `time`, so copy those from the reference.

You should see: the place's features in the picture when the scene plays. Try a `window` and a `stove` and look for them.

### People and verbs

A person is an actor in a scene. Give each actor a name you choose, and say what they look like with a `cast` block. Then give the actor a `start` (where they begin) and a list of `actions`.

A `cast` block lists traits: the build, the skin tone, the hair, the facial hair, the clothes, the hat and the size. Leave out a trait to take its default. **Cast traits** in the reference lists every trait, its values and its default. Every trait takes only those values, so `--check` reports any other value, and the reel plays with the default in its place. A `scale` outside its range is different: it is brought to the nearest end of the range, and listed as a fallback. Here is a woman with a bob and a skirt:

```json
"actors": { "mira": { "cast": { "build": "woman", "hair": "bob", "bottom": "skirt" } } }
```

Some traits limit others. A `child` is drawn smaller than the other builds. A moustache is for a `man` or a `neutral` build only; on a woman or a child, `--check` reports it and the person is drawn without one.

To see what the traits look like before you write them, draw the cast sheets. Build the check tool first, as **Checking a reel** below describes, then run this from the Staged folder:

```bash
StageCore/.build/release/StageRender --cast-sheet cast-sheets
```

You should see: a `cast-sheets` folder holding pictures of every build, the hair styles, the five skin tones, the moustache and the preset looks.

There are two other kinds of actor. A dog is described further down. The **preset looks**, such as `prospector`, are the people of *The Cabin on the Cliff*. You can name one in place of a cast block, as in `"sam": "prospector"`, but a preset does not take traits. The reference describes each one.

Each action has one verb. Walk, enter, eat, stand, use, take, give and fight are the verbs the app draws. Nothing sits: a sit is read, and drawn standing. Other words that mean the same thing also work, such as `tiptoe` for walk, or `pause` for stand. A misspelled verb close to a known one is read as that one. Any other verb the app does not know makes the actor walk, and Staged logs it. The `build` verb and the dog's `wag` are described further down.

Give every action a spot in `to` (or `at`), including `stand`. The person does not act on an action that has no spot.

The spots a scene has depend on its place. A room with a `table` has `table` and `table-top`; outside a cabin there is `cliff-top`; every place has `off-left`, `off-right` and `edge`. **Named spots** in the reference lists them by kind of place, with the feature each one needs. A spot the place does not have is dropped, so the person stays where they are.

Actions for one actor happen one after another. Actions for different actors happen at the same time.

You should see: in the example reel **The Last Roll**, Mira walks to the table in the second scene and then takes the roll. Open that reel and watch it.

The example reel shows cast blocks. Mira and Tom are not preset looks; each is written as a `cast` block, and the reel names its format at the top with `"format": "staging/1"`. Mira is a woman with a bob, plum hair and a blue skirt. Tom is a man with a short cut, a walrus moustache, a red brim hat and a darker skin tone than Mira's:

```json
"actors": {
  "mira": { "cast": { "build": "woman", "hair": "bob", "hairInk": "plum", "bottom": "skirt", "bottomInk": "blue" } },
  "tom": { "cast": { "build": "man", "skin": "tone4", "hair": "short", "hairInk": "plum", "facial": "moustache", "hat": "brim", "hatInk": "red", "bottomInk": "plum" } }
}
```

You should see: the same three scenes as before, with Mira and Tom drawn from their traits. `StageRender --check` on the example reports no problems.

### Gags

A gag is a built-in effect: a thing that tilts, a person who is drawn as a prop for a while, or props that bob up and down. Gags are optional. A gag goes in the scene's `gags` list.

Here a cabin leans over the drop. Two seconds into the scene it starts to turn about a point on the cliff top, and three seconds later it holds a slight lean:

```json
"gags": [
  { "gag": "tilt", "target": "cabin", "pivot": [1280, 1250], "angle": 0.07, "from": 2, "period": 3 }
]
```

The reference below gives the fields of each gag, with an example of each. The effects are not tied to one story: a tilt can show a ship in a storm just as well as a cabin on a cliff.

You should see: the effect while the scene plays, at the times you set in the gag.

## Playing it

### Shots

A shot is how close the picture is. A scene shows the middle shot unless it says `"shot": "close"`, which frames the scene tight.

To show a shot for the whole reel, open the **Playback** menu and choose **Wide Shot**, **Middle Shot**, **Close Shot** or **Scene's Own Shot**, or use the **Shot** control under the picture. That choice is for your own viewing. The reel file does not set a wide shot.

You should see: the picture change when you choose a different shot.

### Checking a reel

Before you open a reel, you can check it. The check tool is part of the Staged source. Build it once, from the Staged folder:

```bash
cd StageCore && swift build -c release --product StageRender
```

That command leaves you in the `StageCore` folder. Go back to the Staged folder, then check your reel. If the file is somewhere else, give its path in place of `my-first.reel`:

```bash
cd ..
StageCore/.build/release/StageRender --check my-first.reel
```

It prints two kinds of line:

- **problem**: something is wrong, and the reel will not play as you meant. Fix every problem before you open the file.
- **fallback**: a word the app replaced or dropped. The reel still plays. Pick a word from the reference to remove it. A line about a plain placeholder dome counts as a fallback too.

When the check passes, it ends with a line that starts with `ok:` and says how many scenes it found. The check exits with a status of 0 when there are no problems, and 1 when there are. A fallback alone does not stop it.

You should see: `ok: 1 scene(s), no problems, 0 fallback(s)` for the example in this guide. Then open the file in Staged.

### When something won't open

Staged reads the file before it changes what you see. If the file does not read, Staged shows a message such as *my-first.reel could not be opened: the staging file has no scenes.* The reel on screen stays as it was. These are the problems the message can name:

- **not a JSON object**: the file is valid JSON, but it is a list that starts with `[`. A reel starts with `{` and ends with `}`.
- **place yard is not a block of fields**: a place (here, `yard`) is written as a single value. A place is a set of fields inside `{` and `}`.
- **the staging file has no scenes**: the `scenes` list is missing or empty. Add at least one scene.
- **scene needs an id and a known place**: a scene has no `id`, or its `place` does not match a name in `places`. Check the spelling of the place name.
- **the file could not be read as a staging file**: the file is not valid JSON, or a place is missing a field or has one in the wrong form, such as a number where a word belongs. Check the braces, quotes and commas, then each place's fields.

The check tool lists the problems it finds, and names the scene where a problem belongs to one, so run it after each change. It words some messages differently: for a file that is not valid JSON, it says **the file is not a JSON object**.

You should see: after the fix, the reel opens with no message.

### Borrowing from other works

You can take traits and set-pieces from a work you like: a kind of character, a way a scene is set up, a plot beat. Make your own names, your own drawings and your own words.

Do not copy frames, panels, pages, music, or a likeness of a real person from a work. Check the status of the work where you live before you publish a reel that is based on it. This guide does not give legal advice beyond that.

You should see: the credit line name the work your reel is based on, or say that it is an original.

## Night, the sky and building

A place can be set at night with `"time": "night"`. The outdoor sky turns indigo, the grass darkens, and the windows of a house light up. A reel named `"format": "staging/1"` can also have a moon. It is drawn behind every outdoor scene and moves across the whole reel, so it keeps moving across the scene cuts:

```json
"sky": [ { "object": "moon", "shape": "crescent", "from": "low-left", "to": "low-right", "over": "reel" } ]
```

You should see: in a night reel, a crescent moon that moves from the left toward the right over the whole reel.

A house is built from parts. Give a place of kind `pass` or `claim` the feature `plot`, then give a scene a build action:

```json
{ "actor": "tom", "verb": "build", "what": "house", "parts": ["base", "walls", "window", "door", "roof", "chimney"], "at": "plot", "seconds": 14 }
```

The builder walks to the plot, then puts the parts up one after another. Each part is traced like a pen drawing its outline, and its fill appears when the outline is complete. The walls take the place's `material`. A scene can also start with parts already standing, under a `built` key.

You should see: the walls drawn line by line, the fill appearing once each part is traced, and the builder at the part they are working on.

## Animals, extras and going inside

A dog is an actor of its own: `"rex": { "kind": "dog" }`. Its verbs are walk, stand and `wag`, which swings its tail. Nothing sits: a sit is drawn standing.

You should see: a dog that walks, stands and wags its tail.

A scene can ask for extras, drawn in the picture. Birds fly across the sky, outdoors, every so many seconds. Smoke rises from a house chimney once the chimney is built:

```json
"extras": [ { "kind": "birds", "count": 3, "every": 40 }, { "kind": "smoke", "from": "chimney" } ]
```

You should see: a flock of gulls crossing the sky, and smoke rising from the chimney once it is built. The gulls are dark, so they are hard to make out against a night sky.

To go into a house, give an `enter` action an `into` naming an interior place. The actor walks to the door and goes in: the door opens as they go, shuts after them, and they are no longer drawn. If the very next scene is at that interior, it starts them at its door.

```json
{ "actor": "mira", "verb": "enter", "to": "door", "into": "kitchen", "seconds": 4 }
```

You should see: Mira walk to the door, the door open, and then Mira gone; in the next scene, Mira stands at the kitchen door.

At night, someone inside a house shows as a dark figure in the lit window of that house, in the outdoor scenes after they went in.

You should see: a dark figure in the lit window of the house, after someone has gone in.

## Write a house reel

A house reel is drawn in the house style, the look of the reels that come with Staged, such as *Plan 9 from Outer Space*. You don't draw anything. You pick finished drawings from the catalogue, put them in places, and say what happens. The format is `staging/2`. The older format above (`staging/1`) still works, but it has its own look and none of these drawings.

This part of the guide follows one finished example, **The Heron on the High Road**, from start to end. It is in the Staged source as `Examples/house/the-heron-on-the-high-road.reel`. Open it in a text editor and read it beside this guide.

### What you need

- The Staged source folder, with the check tool built (see **Checking a reel** above).
- A text editor that saves plain text.
- The catalogue folder. It is in the Staged source at `Tests/house/catalogue`. The app holds the same drawings.

Make a folder for your reels, and copy the catalogue folder into it, so you have `My reels/catalogue`. Your reel then names it with `"catalogue": "catalogue"`, and the folder works wherever you move it.

You should see: inside `My reels/catalogue`, a file called `catalogue.json` and a folder called `recipes`.

### Find drawings

A drawing's ID has three names joined by `/`: where it comes from, what kind it is, and its own name. For example, `stock/interiors/sofa`.

1. In Staged, choose **Window ▸ Catalogue**, or press **⇧⌘C**.

    You should see: the Catalogue window, with **House stock** at the top of the list on the left.

2. Click a drawing under **House stock**, then click **Copy ID**.

    You should see: the button reads **Copied**. Paste the ID into your reel as the drawing's `use`.

The inspector also shows the drawing's size in house units. Use it to place things: a sofa is 162 wide and 58 tall.

What a reel of yours can use:

- **House stock** (`stock/...`): people and ordinary things with no story attached. Eight people (Robin and Kit, and a household of six), a heron and a cat; cars, vans, a taxi and a bicycle, old and new; street things such as a lamp post, a fire hydrant and a pram; furniture for a living room, a kitchen, a bedroom, a bathroom and a basement; a house front with a garden fence and a front door; and reeds, a raft, rocks and rope bridges. Use them in any reel. [The Catalogue](catalogue.html) has a picture of each.
- **Stock from reels you add**: listed under **From reels** in the Catalogue window, also with `stock/` IDs. To use one, copy its file from the reel file's `catalogue/recipes/stock/` folder into the same place in your own `catalogue` folder.
- **Not the house productions.** Their drawings (IDs that start with a production's name, such as `plan-9/...`) belong to that production. The check doesn't stop you naming one, but a reel you make shouldn't use them.


### Places

Each place has a `frame` and a `time`. The frame is the kind of place:

- `open`: open land, with the horizon at a height of 1450. Give it `"env": { "water": [top, bottom] }` for a band of water, as in the example (`[1610, 1700]`).
- `street`: a pavement from 1450 to 1690, then a road down to 1880.
- `room`: a back wall that meets the floor at 1660. Give it `"room": { "wall": …, "floor": … }`. Walls are `plaster`, `stone`, `framing`, `rock`, `paper` or `metal`. Floors are `boards`, `flags`, `earth`, `carpet` or `plate`.

The time is `day`, `dawn`, `sunset`, `night`, `storm`, `dim` or `lit`. `dawn` is first light: a rose sky with a pale band low behind the buildings, and everything a little cooler. A room is usually `lit` or `dim`. A scene can give its own `time` to change it for that scene only:

```json
{ "id": "morning", "place": "road", "time": "dawn" }
```

Rain and snow are `"rain": { "density": 1 }` and `"snowfall": { "density": 1 }` on a place. Leave them out for clear weather.

The check reports a wrong frame or time. It doesn't report a wall or floor word it doesn't know: that is drawn as plaster or boards. Copy those words from this page.

```json
"places": {
  "bank": { "frame": "open", "time": "day", "env": { "water": [1610, 1700] } },
  "road": { "frame": "street", "time": "sunset" },
  "flat": { "frame": "room", "time": "lit", "room": { "wall": "plaster", "floor": "carpet" } }
}
```

### Pieces: things that stand still

A piece is a drawing that stays put. Give it a `use`, an `x` and a `y`. The `x` is its left edge. The `y` is the line it stands on. Both are in house units, where a grown-up is about 115 tall. A piece that needs a name, so the camera or an actor can point at it, gets an `id`.

```json
"pieces": [
  { "id": "sofa", "use": "stock/interiors/sofa", "x": 830, "y": 1800 },
  { "id": "tv", "use": "stock/interiors/television", "x": 1080, "y": 1700, "variant": "ON" }
]
```

- A larger `y` is nearer the front, and is drawn over things behind it. In the example, the heron at 1880 walks in front of the cars at 1790. At 1720 it would have looked as if it stood on a car's roof.
- `flip: true` turns a drawing to face the other way. `scale` makes it larger or smaller.
- `variant` picks another look the drawing has. In house stock: the television `ON`, the lamp post `LIT`, the house front `LIT`, the old car `POLICE`, the old van `AMBULANCE`, and the people's clothes (below).
- `on` stands a piece on another piece's outline: `{ "use": …, "on": "sofa", "x": 900 }`.

### Actors and what they do

An actor is a drawing that moves. Name it, give it a `use`, a `start` and some `actions`:

```json
"actors": { "heron": { "use": "stock/animals/heron" } },
"start": { "heron": [1180, 1770] },
"actions": [
  { "actor": "heron", "verb": "stand", "pose": "peck", "seconds": 2 },
  { "actor": "heron", "verb": "walk", "to": [900, 1770], "seconds": 4 }
]
```

- `start` is `[x, y]` for the actor's feet, or `{ "on": a piece's id, "x": … }` to stand on top of a piece, as the heron does on the sofa. With `on`, Staged finds the piece's top at that `x`, so you don't have to work out its height.
- `walk` goes in a straight line to `to`, which is `[x, y]`, over `seconds`.
- Walk at about 80 units a second, as Plan 9 does: a walk's `seconds` is its distance divided by 80, so 400 units take 5 seconds. `--check` prints a note when a walk or an enter is less than half or more than double that pace.
- `stand` stays put. With a `pose`, it holds that pose. House stock has two animals: the heron (`stock/animals/heron`, 60 wide and 64 tall) and a cat (`stock/animals/cat`, 51 wide and 38 tall). An animal's poses are `alert`, `fly`, `graze`, `lie`, `peck`, `run`, `sit`, `sniff`, `stand` and `walk`.
- `facing` is `left` or `right`.
- `seconds` is 3 if you leave it out.

One actor's actions happen one after another. Different actors act at the same time. A scene lasts as long as its busiest actor, voices included, plus its title card if it has one (and the opening card, for the first scene). To have two actors take turns, give the one who answers a `stand` first, as long as the other's line lasts.

### People

House stock has eight people, made up for the house style and free to use in any reel. The size is height in house units, as the Catalogue window shows it.

| ID | Who | Tall | Variants |
|---|---|---|---|
| `stock/cast/robin-the-grown-up` | Robin, a grown-up | 115 | `DRESS`, `PANTS`, `SLEEVES`, `STRIPES` |
| `stock/cast/kit-the-child` | Kit, a child | 83 | `SKIRT`, `CHEVRON` |
| `stock/cast/alex-the-parent` | Alex, a parent | 118 | none |
| `stock/cast/jo-the-parent` | Jo, a parent | 115 | none |
| `stock/cast/sam-the-older-child` | Sam, an older child | 88 | none |
| `stock/cast/pip-the-little-child` | Pip, a little child | 81 | none |
| `stock/cast/ada-the-grandparent` | Ada, a grandparent | 110 | none |
| `stock/cast/len-the-grandparent` | Len, a grandparent | 112 | none |

Alex and Jo, Sam and Pip, and Ada and Len are a household: two parents, two children and two grandparents. They aren't related to Robin and Kit, and a reel can cast them however it likes.

Robin's and Kit's variants change their clothes, so the same person looks the same from scene to scene when you give the same `variant` each time. Robin and Kit have the plain house head. Kit's third variant, `CAP`, shows no cap yet, so leave it out. The household's six have their own hair and clothes drawn in, and no variants.

Eight people still won't cover every story. Two actors may use the same drawing in one scene: Robin and Kit can be told apart by their variants, but two Alexes look the same. The rest of a story's people can speak from off the picture (see **Words on screen**).

```json
"actors": {
  "robin": { "use": "stock/cast/robin-the-grown-up", "variant": "STRIPES" },
  "kit": { "use": "stock/cast/kit-the-child", "variant": "SKIRT" }
},
"start": { "robin": [640, 1760], "kit": [1180, 1600] },
"actions": [
  { "actor": "robin", "verb": "walk", "to": [760, 1770], "seconds": 3 },
  { "actor": "robin", "verb": "stand", "pose": "point", "seconds": 3, "say": "Oh. It's you." },
  { "actor": "kit", "verb": "say", "text": "Look, a heron!", "to": "heron" }
]
```

What a person can do, beyond walking and standing:

- **Poses**, held while they `stand`: `advance`, `climb`, `kneel`, `listen`, `plead`, `point`, `recoil`, `shelter`, `sit` and `threaten`. A pose eases in, and stays until another action changes it.
- **sit** with `on` and a seat piece's `id`, such as the sofa, the armchair, the double bed, a kitchen chair, an office chair or a swivel stool. The person walks to it, turns and sits, and stays seated until they next walk. With no `on`, they sit on the ground where they are.
- **hold** with `seconds`: wait in the pose they are in. Someone seated stays seated on the same seat; someone standing stays where they are. A `stand` is a wait too, but it stands a seated person up, so after a `sit` write `hold` when they should stay in the chair: `{ "actor": "len", "verb": "hold", "seconds": 6 }`. A hold never moves anyone and takes no `pose`; `--check` reports a `to` or a `pose` on it. A walk after it stands them up first, as it would after the sit.
- **take** with `what` and a piece's `id`: the person walks to it if it is out of reach, bends, and picks it up in the near hand. Give the piece the person's `scale` if you changed it. Take small things only: a car or the shopping cart stays a piece.
- **give** with `to` and another actor's name: the prop passes from the giver's hand to the other's. It works only when they stand within 80 units of each other and the other isn't walking at that moment; otherwise it stays a gesture, and `--check` says why. The giver never walks to the other, so place them close first.
- **holds** on an actor puts a prop in their hand from the start: `"holds": { "use": "stock/interiors/crisp-packet", "hand": "near" }`.

`StageRender --check` prints a note, not a problem, when a walk passes through a seat or a reach falls short. Read the notes: they usually mean a person is in the wrong place.

### A home

House stock has twenty pieces for the rooms of a home: a living room, a kitchen, a bedroom, a bathroom and a basement. [The Catalogue](catalogue.html) pictures them under **Rooms in a home**. Put them in a `room` place.

- The armchair and the double bed are seats, as the sofa and the chairs are, so `sit` works on them.
- The framed picture, the bathroom mirror and the wall cupboard hang on the wall. Give them a `y` above the floor line, which is at 1660: about 1560 for a picture or a mirror, and 1520 for a wall cupboard over a kitchen counter.
- The rug lies flat. Give it a `y` a little smaller than the people who stand on it, so they are drawn over it.

This living room has Len, Pip and the cat in it. Len walks over and sits in the armchair, then Pip answers:

```json
"places": {
  "living-room": { "frame": "room", "time": "lit", "room": { "wall": "paper", "floor": "boards" } }
},
"scenes": [
  {
    "id": "evening",
    "place": "living-room",
    "camera": { "x": 330, "y": 1300, "w": 960 },
    "pieces": [
      { "use": "stock/interiors/bookcase", "x": 380, "y": 1665 },
      { "use": "stock/interiors/framed-picture", "x": 600, "y": 1560 },
      { "use": "stock/interiors/floor-lamp", "x": 490, "y": 1668 },
      { "id": "sofa", "use": "stock/interiors/sofa", "x": 600, "y": 1690 },
      { "id": "tv", "use": "stock/interiors/television", "x": 1120, "y": 1668, "variant": "ON" },
      { "id": "armchair", "use": "stock/interiors/armchair", "x": 930, "y": 1720 },
      { "use": "stock/interiors/rug", "x": 660, "y": 1735 }
    ],
    "actors": {
      "len": { "use": "stock/cast/len-the-grandparent" },
      "pip": { "use": "stock/cast/pip-the-little-child" },
      "cat": { "use": "stock/animals/cat" }
    },
    "start": { "len": [1240, 1760], "pip": [720, 1750], "cat": [800, 1745] },
    "actions": [
      { "actor": "len", "verb": "walk", "to": [1060, 1760], "seconds": 2.5 },
      { "actor": "len", "verb": "sit", "on": "armchair", "seconds": 3 },
      { "actor": "len", "verb": "say", "text": "Is it my turn with the chair?", "to": "pip" },
      { "actor": "cat", "verb": "stand", "pose": "lie", "seconds": 6 },
      { "actor": "pip", "verb": "stand", "seconds": 9 },
      { "actor": "pip", "verb": "say", "text": "Ask the cat.", "to": "len" }
    ]
  }
]
```

You should see: `StageRender --check` prints `ok: 1 scene(s), no problems, 0 fallback(s)`. When it plays, Len sits in the armchair and asks about it, then Pip answers. The cat lies on the rug the whole time.

### The house front

The house front (`stock/settings/house-front`, 460 wide and 540 tall) is a two-storey house for a `street` place. Stand it at the back of the pavement, at `y` 1450.

Its doorway is empty. The door is two separate drawings, `stock/settings/front-door` (shut) and `stock/settings/front-door-open`, each 70 wide and 140 tall. To put one in the doorway, give it an `x` 50 more than the house front's `x`, and the same `y`. The garden fence (`stock/settings/garden-fence`, 300 wide and 62 tall, with a gate) stands in front, nearer the road.

The door doesn't open or shut during a scene. To open it, end one scene with `front-door` and start the next with `front-door-open`. The house front's `LIT` variant lights its windows, for night:

```json
"places": {
  "street-day": { "frame": "street", "time": "day" },
  "street-night": { "frame": "street", "time": "night" }
},
"scenes": [
  {
    "id": "shut",
    "place": "street-day",
    "camera": { "x": 215, "y": 885, "w": 1450 },
    "pieces": [
      { "use": "stock/settings/house-front", "x": 700, "y": 1450 },
      { "use": "stock/settings/front-door", "x": 750, "y": 1450 },
      { "use": "stock/settings/garden-fence", "x": 635, "y": 1600 }
    ]
  },
  {
    "id": "open",
    "place": "street-night",
    "camera": { "x": 215, "y": 885, "w": 1450 },
    "pieces": [
      { "use": "stock/settings/house-front", "x": 700, "y": 1450, "variant": "LIT" },
      { "use": "stock/settings/front-door-open", "x": 750, "y": 1450 },
      { "use": "stock/settings/garden-fence", "x": 635, "y": 1600 }
    ],
    "actors": { "jo": { "use": "stock/cast/jo-the-parent" } },
    "start": { "jo": [790, 1452] },
    "actions": [ { "actor": "jo", "verb": "say", "text": "Is anyone out there?" } ]
  }
]
```

In the second scene, Jo stands in the open doorway.

### Vehicles

A car is an actor too, once you list it under `actors` instead of `pieces`. It needs a road, so put it in a `street` place, on the road between y 1700 and 1880. The far lane is at 1760 and the near lane at 1840.

- **drive** with `to`: an x, `road-left` or `road-right` (just off the picture). The car keeps its lane, speeds up, slows down and turns its wheels.
- **park**: pulls in to the kerb, at y 1720, moving along to `to` if you give one. **stop**: stays put for its `seconds`.
- **driver** on the car names a person, who starts inside and needs no `start`.
- **board** with `into` and the car's name: the person walks to the door and gets in. **alight** with `from` and `to`: they step out at the door and walk to `to`. A person whose first action is an `alight` starts inside. The car must be standing still for both.

Inside, a person shows only as a head in a window, and their balloons point there. They can talk, think and wait, and nothing else until they get out.

House stock has seven things that drive: the saloon car, the sports car, the old car (`POLICE` makes it a police car), the 1920s taxi (`stock/settings/old-taxi`), the old van (`AMBULANCE` makes it an ambulance), the moving van and the old bicycle. The saloon car, the old car and the taxi have two windows: the driver in front and a passenger behind. The sports car and the two vans have one, for the driver. The bicycle marks no windows, so whoever boards it is hidden until they get off, and `--check` says so.

```json
"actors": {
  "car": { "use": "stock/settings/saloon-car", "driver": "robin" },
  "robin": { "use": "stock/cast/robin-the-grown-up" },
  "kit": { "use": "stock/cast/kit-the-child" }
},
"start": { "car": [-400, 1840], "kit": [900, 1600] },
"actions": [
  { "actor": "car", "verb": "drive", "to": 500, "seconds": 4 },
  { "actor": "car", "verb": "park", "to": 600, "seconds": 2 },
  { "actor": "car", "verb": "stop", "seconds": 3 },
  { "actor": "kit", "verb": "stand", "seconds": 6 },
  { "actor": "kit", "verb": "board", "into": "car", "seconds": 3 }
]
```

### Flying

A drawing that flies says so: `moves_by` is `fly`. No house stock drawing flies in this version. The one that comes with Staged is Plan 9's flying saucer (`plan-9/settings/flying-saucer`), and it belongs to Plan 9, so use it to try flying out, and leave it out of a reel you share. List it under `actors` and give it a `start`; with a y less than 1450 outdoors (above the ground), it starts in the air.

- **fly** with `to`: a point `[x, y]` anywhere in the picture, or `off-left`, `off-right` or `off-top`. It goes in a straight line, eases in and out, and tilts a little into its travel. While it waits in the air, it hovers.
- **land**: add `"land": true` to a `fly`, and it sets down on the ground at `to`, with its legs down. The next `fly` lifts off.
- People can **board** it or **alight** from it only once it has landed. `--check` says so if you try it in the air.

```json
"actors": {
  "saucer": { "use": "plan-9/settings/flying-saucer", "scale": 0.6 },
  "eros": { "use": "plan-9/cast/eros" }
},
"start": { "saucer": [300, 1150] },
"actions": [
  { "actor": "saucer", "verb": "fly", "to": [700, 1640], "land": true, "seconds": 5 },
  { "actor": "saucer", "verb": "stand", "seconds": 4 },
  { "actor": "saucer", "verb": "fly", "to": "off-right", "seconds": 4 },
  { "actor": "eros", "verb": "stand", "seconds": 5 },
  { "actor": "eros", "verb": "alight", "from": "saucer", "to": [1150, 1660], "seconds": 2 }
]
```

Eros starts inside, because his first action after waiting is an `alight`. The saucer has no windows, so he isn't seen until he steps out.

### Coasting downhill

A vehicle can `coast` down a slope, with people sitting on it: a sled on a snowy hill. No house stock drawing is a sled in this version, and no stock hill marks its slope. Try it with drawings of your own, or with any vehicle and a line you write over a hill.

- **down**: the slope. Name a piece whose drawing has a `slope` line, or write the line yourself as points `[x, y]`, top first and foot last, along the top of the hill where the runners touch it (2 to 16 points).
- **riders**: the people on it, front first. They sit on it, facing the way it goes, and tilt with it.
- **to**: an x on the slope where the run ends. Leave it out and the sled goes to the foot.
- **ends**: `rest` (the default) slows the sled to a stop and leaves it there. `cut` keeps it going to `to`, and the coast must be the last thing in its scene, so the scene cuts away while the sled still moves.

The sled starts where it is, put onto the line, and speeds up as it goes. Its `start` is its left edge, so for a sled 104 wide whose middle should sit on the top at x 300, start it at x 248. Walk the riders to it first; anyone far from it is put on it anyway, and `--check` notes it. They stay seated through `say`, `think` and waits, and a `walk` after the run stands them up where the sled stopped. With a line you write yourself, give the sled a `layer` above the hill's, or the hill is drawn over it.

```json
"actors": {
  "sled": { "use": "my-reel/settings/sled", "layer": 1 },
  "ann": { "use": "stock/cast/robin-the-grown-up" },
  "kit": { "use": "stock/cast/kit-the-child" }
},
"start": { "sled": [248, 1420], "kit": [330, 1420], "ann": [260, 1420] },
"actions": [
  { "actor": "sled", "verb": "coast", "down": [[300, 1420], [700, 1500], [1100, 1620], [1500, 1690]], "riders": ["kit", "ann"], "seconds": 6 },
  { "actor": "kit", "verb": "stand", "seconds": 6 },
  { "actor": "kit", "verb": "say", "text": "Again!" }
]
```

### In the water

A ship can `sink`, and a person can `swim`. The water is the place's band, `"env": { "water": [top, bottom] }`. The surface is wherever the actor's `y` is when the action starts, so put the ship or the swimmer inside the band. For water with no band, such as a pool you drew yourself, write the action's `surface` y. Below the surface nothing of the actor is drawn, and a short wave line crosses it where it meets the water. Anything drawn behind the actor there, such as a dock post, still shows, as if the water were clear. Neither move shows anyone hurt.

- **sink** takes a vehicle down. `how` is `plunge` (the default), bow first and tipping as it settles, or `dive`, level as a submarine goes down. `to` is an x it moves ahead to. `depth` is how far below the surface it stops; leave it out and it goes all the way under and is gone for the rest of the scene. Nobody may be inside it: `--check` reports a ship with anyone aboard, so have them `alight` first.
- **swim** puts a person in the water to the shoulders, bobbing. With `to` they swim across; without it they stay on the spot. `bathe` and `tread-water` mean the same. `start` is `in` (the default), `wade` to walk in from an edge at the surface, or `jump` to leap off a deck or a dock. A jump must say where the water is with `surface`, since where they stand is above it.
- **Getting out:** their next `walk` brings them up out of the water first. A `climb` takes them up a ladder from the water, and a `board` takes them into a boat.

No house stock drawing is a ship in this version. Try `sink` with a drawing of your own, or with a stock vehicle on a band of water. Here a cook jumps off the end of a landing stage and swims out:

```json
"places": { "river": { "frame": "open", "time": "day", "env": { "water": [1450, 1700] } } },
"scenes": [{
  "place": "river",
  "pieces": [{ "id": "stage", "use": "stock/settings/landing-stage", "x": 200, "y": 1660 }],
  "actors": { "ned": { "use": "stock/cast/ned-the-cook", "layer": 1 } },
  "start": { "ned": [395, 1606] },
  "actions": [
    { "actor": "ned", "verb": "swim", "start": "jump", "surface": 1640, "to": 560, "seconds": 5 },
    { "actor": "ned", "verb": "say", "text": "Cold, but fine." },
    { "actor": "ned", "verb": "tread-water", "seconds": 3 }
  ]
}]
```

### Words on signs

A drawing never carries words, so one shop front can be any shop. A piece gives its sign board words with `sign`, and Staged letters them on the board in Courier Prime, the house face, on one line.

```json
{ "id": "grocer", "use": "stock/settings/grocer-s-shop", "x": 300, "y": 1450, "sign": "Hartley's Grocer" }
```

- Only a drawing with a sign board takes words: in house stock, the grocer's shop, the bakery and the café front, and in *Ethan Frome*, the brick store. A drawing with two boards or more takes a list, board by board, with `""` for a board left blank: `"sign": ["The Bell", "Rooms"]`.
- The words fill the board, with room at each end. A long name gets smaller letters, down to half the size; one that would need smaller letters than that isn't drawn, and `--check` says how many characters fit. On the grocer's and the bakery's boards that is 26; on the café's, 33.
- The letters are dark on a light board and light on a dark one, and they darken at night as the board does. A flipped front still reads left to right.
- Up to 40 characters: letters (with accents), digits, spaces and common punctuation, such as `' & . , - ! ?` and curly quotes. No space at either end, and no two in a row.
- A piece without `sign` shows a blank board, as before. Actors can't carry a sign.

### Climbing

A person can **climb** a ladder: `on` names the ladder piece's `id`, and `to` is the rung the hands end on, counting the bottom rung as 1. Leave out `to` to climb to the top.

```json
{ "actor": "robin", "verb": "climb", "on": "ladder", "to": 6, "seconds": 8 }
```

- The person walks to the ladder's foot, steps on, and goes up a hand or a foot at a time. Give it about 2 seconds for each rung.
- They stay on the ladder until the next `climb` (a lower `to` climbs down) or a `walk`, which climbs down first. Up there, they can also talk, think and wait.
- `--check` reports a climb on a piece with no rungs, or a `to` past the top. It notes a hand or foot that misses its rung.

House stock has no ladder in this version. The one ladder in the Catalogue window belongs to a house production, so for now a reel of your own can't climb.

### Camera moves

A scene's `shots` list moves the camera. Each move starts at second `at`, eases from where the camera is to the `pan` camera over `seconds`, and the camera stays there afterwards:

```json
"camera": { "x": -400, "y": 1100, "w": 1400 },
"shots": [ { "at": 0, "pan": { "x": 900, "y": 1100, "w": 1400 }, "seconds": 8 } ]
```

- The scene needs a `camera` to start from.
- Keep `at` plus `seconds` within the scene's length, and keep `w` at least 682 at both ends when a grown-up is in the scene.
- Stay over the scene's pieces: past them the ground is bare, and `--check` notes it.
- The **Shot** control under the picture, set to **Wide**, **Middle** or **Close**, holds the scene's own camera still. **Scene's own** plays the moves.

### The parts of a person and a vehicle

The picture below is drawn by Staged from house stock, with labels added. It shows what a reel can name.

![A labelled house person, Robin, holding a crisp packet: the head, where the horns mark and a balloon's tail go; the near hand, which holds, takes and gives; the far hand; the near and far feet. The near side is lighter and drawn in front, the far side darker and behind. Below, a saloon car with a passenger in the back window and the driver in the front window, its door, its near wheel and a far wheel. Last, Robin in each of the ten person poses: advance, climb, kneel, listen, plead, point, recoil, shelter, sit and threaten.](images/actor-diagram.png)

- **Near and far.** A person has a near side, toward you, and a far side. The near arm and leg are lighter and drawn over the body; the far ones are darker and behind it.
- **Hands.** `holds` puts a prop in the `near` or `far` hand. `take` and `give` always use the near hand.
- **Head.** Balloons point to the head, and a `mark` sits on it.
- **Feet.** The feet stand on the actor's `y`.
- **Poses.** `stand` with a `pose` holds it until another action changes it.
- **A vehicle** has wheels that turn as it drives, a door where people `board` and `alight`, and windows where the people inside show. The driver takes the front window.

### The camera

The camera says what part of the place is in the picture. The picture is always 16:9.

```json
"camera": { "x": 260, "y": 1300, "w": 1100 }
```

- `x` and `y` are the top-left corner, and `w` is the width. The picture is `w × 9 ÷ 16` tall, so this one runs down to 1919.
- Check that the bottom (`y + w × 9 ÷ 16`) is a little below the lowest feet and the lowest piece, so nothing is cut off, and that the top shows enough sky or wall.
- When a grown-up is in the picture, make `w` at least 682. A grown-up then takes up at most 30% of the picture's height, which is the house rule.

The easier way is to name what must be in the picture, and let Staged frame it:

```json
"camera": { "fit": ["sofa", "tv"] }
```

`fit` takes pieces' `id`s and actors' names. It frames them at 16:9, follows the 30% rule by itself, and adds a margin (`pad`, 0.5 by default, in grown-up heights). An actor named in `fit` is followed: the camera moves as it walks. For a camera that stays still, name only pieces, or give `x`, `y` and `w`. A `fit` on one small thing shows a picture at least 383 units tall around it, which may be all ground and no sky.

You should see: every scene filled edge to edge, with no bare paper. A scene with no camera shows the whole place, which is usually a long thin strip.

### Words on screen

A house reel can put words on screen: speech and thought balloons, title cards, and captions along the bottom. The lettering is the same everywhere: dark plum letters on paper.

```json
"opening": { "title": "The Heron on the High Road", "lines": ["An original"], "seconds": 3 },
"scenes": [
  {
    "id": "road",
    "card": { "title": "The high road", "lines": ["Later the same day"], "seconds": 3 },
    "captions": [ { "text": "A splash.", "at": 6, "seconds": 2, "sound": true } ],
    "actions": [
      { "actor": "heron", "verb": "walk", "to": [760, 1640], "seconds": 6, "caption": "The traffic waits." },
      { "actor": "driver", "verb": "say", "text": "Mind the bird!", "offstage": "right" }
    ]
  }
]
```

- **say** shows a speech balloon with a tail to the speaker's head, and **think** a thought balloon with a trail of small rings. `text` is the words. Each balloon stays up for its reading time: 1.5 seconds plus 1 second for every 14 characters (spaces count), and at least 2 seconds. A `seconds` of your own wins. `StageRender --check` notes one that gives any balloon more than 20 characters a second, which is faster than most people read; it does the same for a caption or a card with its own `seconds`.
- A balloon holds up to 140 characters. Longer text is split at the ends of sentences into balloons that follow one another, and `StageRender --check` says so in a note.
- Any actor on screen can say or think, an animal too. **to** names another actor in the scene, and the speaker turns to face them.
- **offstage** is `left` or `right`: a voice from off that side of the picture. The balloon stands near that edge with an arrow pointing off the picture, and its `actor` doesn't need to be in the scene. One voice's lines follow one another, but two different voices both start at the beginning of the scene. To have one answer the other, use one voice, or a caption with an `at`.
- Any other action can carry **say** too, said while it plays, or **caption**, shown for as long as the action lasts.
- **card** shows full screen before the scene, with a `title` and any `lines`, for `seconds` (4 if you leave it out). **opening** does the same once, before the first scene.
- **captions** run along the bottom of the picture. `at` counts seconds from the start of the scene, after its card. A caption with `"sound": true` shows in square brackets, in italics.
- **notes** at the top of the reel is for your own working notes. Staged keeps it and never shows it.
- Limits, so text always fits: a caption holds 200 characters, a card's title 160, and a card has at most 3 lines of 80 characters. `StageRender --check` reports anything longer, and the rest is left out. A long title is drawn whole and all one size. If the card is full, the title gets smaller until it fits, and the lines stay as they are.

Balloons stay inside the picture and never cover each other: a later balloon moves up, or beside. If they can't all fit, `StageRender --check` says when, and the nearest place is used.

You should see: in the example, the opening card, Robin asking about the raft, and the caption *[A splash.]* along the bottom.

### Marks and rights

To call out a bigoted line where it's said, put `"mark": "horns"` on the action. Two small red horns show on the speaker's head for as long as the action lasts. They stay on the head when the speaker leans, sits or looks out of a car window, and the speaker's balloon wears horns and a red ring too. `devil-ears` and `anti-halo` mean the same. To mark someone for a stretch of a scene instead, give the scene a list:

```json
"marks": [ { "mark": "horns", "actor": "robin", "from": 2, "to": 6 } ]
```

`from` and `to` count seconds from the start of the scene, after its card. Only people with a house head can wear the mark, and `horns` is the only mark there is.

If your reel adapts a work that isn't free everywhere, give it a rights notice at the top of the reel: `"rights": { "notice": "Adapted from … Check its status where you live before you share or show this reel." }`, in at most 400 characters. Staged shows it on the opening card, or on a plain card with the reel's title if there is no opening. The card stays up long enough to read it. Help ▸ Credits shows it too.

### Check it, read what it says, fix it

Check the reel from the Staged folder, giving your reel's path:

```bash
StageCore/.build/release/StageRender --check "My reels/my-reel.reel"
```

Each line starts with what it is:

- **problem:** something is wrong. The line names the scene and the item, and says what was done instead, such as "it is left out". Fix every problem.
- **note:** something you may want to know, such as a balloon split in two. Notes don't stop a reel.
- The last line is `ok:` with no problems, or `not ok:` with the count.

Here is a real one, from writing the example. The flat scene's caption started at 4 seconds and lasted 2, but the scene's actions ended sooner:

```text
problem: scene flat caption 1: runs past the end of the scene (to 6 seconds; the scene's actions last 4.64286); it is cut at the end
```

The fix was to make the heron's last `stand` longer, so the scene lasts long enough for the caption.

Problems you are likely to meet, and their fixes:

- **is not in the catalogue**: the `use` is misspelled, or the `catalogue` path doesn't lead to your catalogue folder. Copy the ID again with **Copy ID**.
- **a walk needs a "to" of [x, y]**: a walk's `to` is a point, not a name.
- **names …, who is not an actor in this scene**: an action names someone missing from `actors`. Add them, or give the line `offstage` to make it a voice.
- **"…" is not used here; it is ignored**: a field that doesn't belong there, often a `staging/1` word such as `features` or `shot`.
- **has no start; it is left out**: every actor needs a `start`.
- **camera fit names …, which is not a piece or an actor**: give that piece an `id`.

The check doesn't see everything. It can't tell that a heron looks as if it stands on a car, or that the camera shows mostly wall. To look, draw one picture of each scene:

```bash
StageCore/.build/release/StageRender "My reels/my-reel.reel" stills --t 5
```

You should see: a `stills` folder with one picture per scene, five seconds into each.

### Open it in Staged

1. Choose **File ▸ Open…**, or press **⌘O**.
2. Choose your `.reel` file, then click **Open**.

    You should see: the reel in the player, listed under **Opened**, paused at its first scene. Press **Space** to play it.

If Staged can't open it, run the check again: it names what is wrong. See [Your own reels](your-reels.html) for more about opened files.

### Lengths: trailer, summary, abridged and full

A reel you open from a file is one reel. A reel file you add to the library (a `.stagedreel`, below) can hold up to four lengths of the same story, and the reader picks one before it plays:

- **trailer**: one to two minutes. It never gives anything away: no ending, no twist, no fate of a main character, nothing past the turn in the story.
- **summary**: the turning points, five to ten minutes.
- **abridged**: the main storyline, about half the full length.
- **full**: everything.

Each length is a reel of its own, written as above. Shorter lengths usually keep the same places and actors, with fewer scenes, and a `card` to bridge a gap ("Three days later").

### Have a language model write it

A language model can write a whole reel, if it is given the rules. The Staged source has a prompt ready to paste: `docs/LLM-REEL-PROMPT.md`. It holds the format, the drawing IDs a reel may use, and the rules to keep.

1. Open `docs/LLM-REEL-PROMPT.md` and copy everything below its first line.
2. Paste it to the model, and add your story in a sentence or two at the end, where it says.

    You should see: the model answers with one block of JSON.

3. Save that block as a `.reel` file in your reels folder, and run the check.
4. If the check reports problems, paste its whole output back to the model and ask for the corrected reel. Then check again.

Some reels pass the first time, and some take a few rounds. When it passes, draw the stills and look at them, because the check can't judge how a picture looks.

#### Which model to use

In our tests, December 2026, we gave nine models this prompt with seven short tasks, from six one-sentence stories, three times each, checked every reel with `StageRender --check`, and read every trailer by hand. For reviewing, each model got four reels that pass the check, each with one fault planted in it. Three runs each is a small test, so take this as a guide, not a promise.

- **Writing a reel:** Claude Sonnet 5.5, Claude Opus 5.5, and Codex with gpt-6.3-astra did it well: reels of several scenes that passed the check, and trailers that kept the ending back.
- gpt-6.3-astra through the API and Claude Haiku 5.5 passed the check too, but their trailers often gave the ending away.
- The local models we tried, up to Qwen 3.8 27B, mostly wrote one short scene, and the smallest failed the check in up to 9 of 21 tries.
- **Reviewing a reel:** Claude Opus 5.5, Claude Sonnet 5.5, gpt-6.3-astra and Codex found every planted fault, with no false alarms.

#### What the check catches most

These were the problems the check reported most in the models' first tries. The prompt now warns about each one.

- A camera `fit` that names a drawing ID, such as `stock/settings/saloon-car`, instead of a piece's own `id` or an actor's name.
- A `take` whose `what` names a drawing ID instead of a piece's `id`, or names something that can't be picked up, such as the raft.
- A caption that runs past the end of the scene's actions, or starts after they end.
- A `walk` with no `to`.
- A pose the actor doesn't have, such as `alert` for a person (it is the heron's).
- `stock/settings/tunnel-mouth`. The tunnel mouth is `stock/interiors/tunnel-mouth`. The prompt lists it there, and models still guess `settings`.

Other things models get wrong:

- Words from the older format, such as `features`, `kind`, `shot`, or named spots like `table`. A house reel uses points `[x, y]`.
- Drawing IDs that aren't in the list, or IDs from a house production.
- An actor with no `start`, or a line said by someone who isn't in the scene, with no `offstage`.
- Two pieces at the same `y`, one over the other, or an actor whose `y` puts it on top of a car.

#### What the check can't catch: a trailer that gives the ending away

A trailer must keep the ending back. The check can't tell whether it does, and that is where the models slipped most in our tests. Read every trailer yourself before you use it: no drawing that shows the turn in the story, and no line or caption that says it.

Or ask a second model to review it. Give it the prompt's rules, your story, the length, and the reel, and ask it to list anything wrong, with the scene for each. The models that reviewed well are listed above.

### Make a reel file to share

A reel file (`.stagedreel`) is a folder that Finder shows as one file. It holds a story's lengths, every drawing they use, a cover and a list of checksums. Adding and removing one is in [Your library](library.html).

```text
The Heron on the High Road.stagedreel/
  pack.json
  reels/trailer.reel        (and summary.reel, abridged.reel, full.reel: the lengths you have)
  catalogue/catalogue.json
  catalogue/recipes/...     (every drawing the reels use)
  cover.png
  MANIFEST.json
```

- **pack.json**: `format` is `reel-pack/1`. `id` is a short name in lower-case letters, digits and hyphens (not `stock` or `house`). `version` is a whole number from 1, raised every time you change the file. `title`, `credit`, `licence` (`null`, or the text that covers the reel's own drawings) and `needs` (the lowest Staged version, such as `"0.1"`). `lengths` is a list of one to four, in the order trailer, summary, abridged, full, each written as `{ "length": "trailer", "reel": "reels/trailer.reel", "seconds": 95, "spoilers": false }`. `seconds` is the running time. `spoilers` says whether that length gives the ending away. A trailer must say `false`.
- **reels**: one house reel per length, named after the length, each with `"catalogue": "../catalogue"`.
- **catalogue**: every drawing the reels use, stock ones too, so the reel file plays on its own. `catalogue.json` is `house-catalogue/1`: a `productions` list, each with a `drawings` list, each drawing with its `recipe` path and `"share": "stock"` or `"share": "specific"`. Stock drawings keep their `stock/` IDs and have no licence. Drawings of your own go under your `id`.
- **cover.png**: a PNG picture, 1280 pixels wide.
- **MANIFEST.json**: `{ "format": "reel-pack-manifest/1", "files": { … } }`, the SHA-256 checksum of every other file, by its path inside the folder. Write it last, and again after any change. This command, run inside the `.stagedreel` folder, writes it:

```bash
python3 -c 'import hashlib,json,os; f={os.path.relpath(os.path.join(d,n)):hashlib.sha256(open(os.path.join(d,n),"rb").read()).hexdigest() for d,_,ns in os.walk(".") for n in ns if n!="MANIFEST.json"}; json.dump({"format":"reel-pack-manifest/1","files":dict(sorted(f.items()))},open("MANIFEST.json","w"),indent=1)'
```

Check the whole reel file before you add it:

```bash
StageCore/.build/release/StageRender --check "My reels/The Heron on the High Road.stagedreel"
```

It checks what Staged checks when you add one: plain files only, and nothing that leads outside the folder; the size limits (200 MB, 5,000 files); every checksum; `pack.json`; that the trailer is spoiler-free; that every reel passes the reel check; that every drawing the reels use is in the folder; that stock drawings have no licence; and the cover.

You should see: a last line that starts `ok: pack`, with the number of lengths and drawings.

### Licences

Some drawings come from stories with a licence of their own. When a reel uses one, its licence shows under the reel's credit. Staged's own catalogue only holds drawings it may share.

## Reference

The rest of this page lists every word the app reads. It is written from the app's own tables, so it matches what the drawing accepts.

<!-- reference -->
