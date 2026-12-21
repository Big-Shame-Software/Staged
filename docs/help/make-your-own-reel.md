---
title: Make your own reel
verified_version: 0.1.0
macos: "27.0.1"
status: reviewed
---

# Make your own reel

Written for Staged 0.1.0 on macOS 27.0.1.

A reel is a short piece made of scenes, played in order. You write a reel as a plain text file. Staged opens it and plays it, one scene at a time.

You can build a reel from any source: a silent film, a comic, a book, a family story, or something you made up. This guide uses a made-up example, and the examples in the app work the same way. Open **The Last Roll** under **Examples** to see a finished reel of three scenes. Read it beside this guide.

You need a text editor that keeps plain text, such as TextEdit set to plain text, or any code editor. You do not need Xcode for this part.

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

## House reels

A house reel draws its people, animals and things from a catalogue of drawings, the house style Staged shares with HouseStyle. It uses the format `staging/2`, and its places have a `frame`. Everything else on this page still works the same in a `staging/1` reel.

### A catalogue

A catalogue is a folder with a `recipes` folder inside it. Each drawing in it has a path of three names: the production, the source and the drawing's own name, for example `treasure-island/cast/jim-hawkins`. Put `"catalogue"` at the top of the reel, with the catalogue folder's path from the reel's own folder:

```json
"catalogue": "../catalogue"
```

### The smallest house reel

```json
{
  "format": "staging/2",
  "title": "The Candle",
  "credit": "An original by you",
  "catalogue": "../catalogue",
  "places": {
    "inn": { "frame": "room", "time": "lit", "room": { "wall": "stone", "floor": "flags" } }
  },
  "scenes": [
    {
      "id": "one",
      "place": "inn",
      "camera": { "x": 360, "y": 1360, "w": 880 },
      "actors": {
        "jim": { "use": "treasure-island/cast/jim-hawkins",
                 "holds": { "use": "treasure-island/interiors/candle", "hand": "near", "glow": true } }
      },
      "start": { "jim": [400, 1780] },
      "actions": [
        { "actor": "jim", "verb": "walk", "to": [650, 1780], "seconds": 3 },
        { "actor": "jim", "verb": "stand", "seconds": 2, "pose": "point" }
      ]
    }
  ]
}
```

What the new words do:

- **frame** is the kind of place: `open` land, a `street`, or a `room`. **time** is `day`, `sunset`, `night`, `storm`, `dim` or `lit`.
- **use** names a drawing in the catalogue. A person always gets the house head.
- **pieces** are things that stand still in the scene, each with a `use`, an `x` and a `y`. The `x` is the drawing's left edge and the `y` is where it stands.
- **holds** puts a prop in a person's `near` or `far` hand, by the prop's own grip. A prop with `"glow": true` lights up.
- **on** stands a piece, or an actor's `start`, on top of another piece, following its outline, curves and all. For example: `"start": { "tai": { "on": "couch", "x": 700 } }`.
- **pose** holds a person in one of the house poses, such as `point`, `plead` or `kneel`, while they `stand`.

You should see: Jim walks into the room with a lit candle, stops, and points.

### What reels can say

A house reel can put words on screen: speech and thought balloons, title cards, and captions along the bottom. The lettering is the same everywhere: dark plum letters on paper.

```json
"opening": { "title": "The Candle", "lines": ["An original by you"], "seconds": 3 },
"scenes": [
  {
    "id": "one",
    "card": { "title": "Act One", "lines": ["Late, at the inn"], "seconds": 4 },
    "captions": [ { "text": "A door bangs upstairs.", "at": 1, "seconds": 3, "sound": true } ],
    "actions": [
      { "actor": "jim", "verb": "walk", "to": [650, 1780], "seconds": 3, "say": "Is anyone there?" },
      { "actor": "jim", "verb": "think", "text": "It must be the wind." },
      { "actor": "cook", "verb": "say", "text": "Only me, lad.", "offstage": "right" }
    ]
  }
]
```

- **say** shows a speech balloon with a tail to the speaker's head, and **think** a thought balloon with a trail of small rings. `text` is the words. Each balloon stays up for its reading time: 1.5 seconds plus 1 second for every 14 characters (spaces count), and at least 2 seconds. A `seconds` of your own wins.
- A balloon holds up to 140 characters. Longer text is split at the ends of sentences into balloons that follow one another, and `StageRender --check` says so in a note.
- **to** names another actor in the scene, and the speaker turns to face them.
- **offstage** is `left` or `right`: a voice from off that side of the picture. The balloon stands near that edge with an arrow pointing off the picture, and its `actor` doesn't need to be in the scene.
- Any other action can carry **say** too, said while it plays, or **caption**, shown for as long as it lasts.
- **card** shows full screen before the scene, with a `title` and any `lines`, for `seconds` (4 if you leave it out). **opening** does the same once, before the first scene.
- **captions** run along the bottom of the picture. `at` counts seconds from the start of the scene, after its card. A caption with `"sound": true` shows in square brackets, in italics.
- **notes** at the top of the reel is for your own working notes. Staged keeps it and never shows it.
- Limits, so text always fits: a caption holds 200 characters, a card's title 60, and a card has at most 3 lines of 80 characters. `StageRender --check` reports anything longer, and the rest is left out.

Balloons stay inside the picture and never cover each other: a later balloon moves up, or beside. If they can't all fit, `StageRender --check` says when, and the nearest place is used. Give a scene with words a `camera`, so the picture is about as tall as a screen.

You should see: the opening card, then the Act One card, then Jim asking his question as he walks, a thought, the cook's voice from the right, and the caption [A door bangs upstairs.] along the bottom.

### Licences

Some drawings come from stories with a licence of their own. When a reel uses one, its licence shows under the reel's credit. Staged's own catalogue only holds drawings it may share.

## Reference

The rest of this page lists every word the app reads. It is written from the app's own tables, so it matches what the drawing accepts.

<!-- reference -->
