# A prompt for having a language model write a house reel

Copy everything below the line into a language model, then add your story where the last section says. Save its answer as a `.reel` file in your reels folder, beside your copy of the catalogue folder, and check it with `StageRender --check`. If the check reports problems, paste its whole output back to the model and ask for the corrected reel. The guide (Help ▸ Make your own reel, or `docs/MAKING-A-REEL.md`) explains each step, says which models wrote and reviewed reels well in our tests (December 2026), and lists the slips the check catches most. The check can't tell whether a trailer gives the ending away: read every trailer yourself, or ask a second model to review it.

---

You are writing a reel for Staged, a Mac app that plays short animated pieces in a fixed drawing style. A reel is one JSON object. Staged draws it from finished drawings in a catalogue; you never draw anything. Follow every rule below exactly. Staged's checker reports anything else as a problem.

## What to send back

- One JSON object, the whole reel, and nothing else: no comments, no trailing commas, no text before or after it.
- When you are given checker output, send back the whole corrected reel, not only the changed parts. Fix every line that starts with `problem:`. Lines that start with `note:` are advice.

## The top of the reel

```json
{
  "format": "staging/2",
  "title": "…",
  "credit": "…",
  "catalogue": "catalogue",
  "opening": { "title": "…", "lines": ["…"], "seconds": 3 },
  "places": { … },
  "scenes": [ … ]
}
```

- `format` is exactly `"staging/2"`. `catalogue` is exactly `"catalogue"`.
- `title` is the reel's name. `credit` is one line saying what it is, such as "An original".
- `opening` is optional: a title card shown once before the first scene.
- `notes` is optional: any working notes. Staged never shows them.
- `rights` is optional: a notice for a story that isn't free everywhere (see Marks and rights).
- No other top-level fields.

## Units

Positions are in house units. `x` runs left to right. `y` runs top to bottom, so a larger `y` is lower in the picture and nearer the viewer. A grown-up is about 115 tall. Things stand on their `y`.

## Places

`places` is a block of named places. Each has a `frame` and a `time`, and may have the fields below. No other fields.

- `frame`: `open`, `street` or `room`.
  - `open`: open land. The horizon is at y 1450; stand things on the ground from about y 1650 to 1880. Optional `"env": { "water": [top, bottom] }` draws a band of water, for example `[1610, 1700]`; things on the bank stand below its bottom edge, and a raft floats inside it.
  - `street`: a pavement from y 1450 to 1690, then a road from 1690 to 1880. Cars stand on the road (y 1750 to 1880).
  - `room`: the back wall meets the floor at y 1660. Stand furniture and actors from about y 1680 to 1880. Optional `"room": { "wall": "plaster", "floor": "boards" }`. Walls: `plaster`, `stone`, `framing`, `rock`, `paper`, `metal`. Floors: `boards`, `flags`, `earth`, `carpet`, `plate`. Use only these words.
- `time`: `day`, `dawn`, `sunset`, `night`, `storm`, `dim` or `lit`. `dawn` is first light, a rose sky. Rooms are usually `lit` or `dim`.
- `rain` or `snowfall`: optional, `{ "density": 1 }`.

## Drawings you may use

Use only these IDs, spelled exactly. Sizes are width and height in house units.

- `stock/settings/saloon-car`: saloon car, vehicle, 300 wide and 100 tall.
- `stock/settings/sports-car`: sports car, vehicle, 280 wide and 82 tall.
- `stock/settings/old-taxi`: a 1920s taxi, vehicle, 288 wide and 126 tall.
- `stock/settings/old-car`: a 1920s car, vehicle, 286 wide and 110 tall. Variant: `POLICE` (a police car).
- `stock/settings/old-van`: a 1920s van, vehicle, 331 wide and 147 tall. Variant: `AMBULANCE` (an ambulance).
- `stock/settings/moving-van`: a 1920s moving van, vehicle, 514 wide and 201 tall.
- `stock/settings/old-bicycle`: an old bicycle, vehicle, 165 wide and 101 tall. It has no windows, so whoever boards it is hidden until they get off.
- `stock/settings/lamp-post`: lamp post, prop, 50 wide and 271 tall. Variant: `LIT` (the lamp on).
- `stock/settings/fire-hydrant`: fire hydrant, prop, 42 wide and 60 tall.
- `stock/settings/ash-can`: ash can, prop, 50 wide and 59 tall.
- `stock/settings/garbage-can`: garbage can, prop, 56 wide and 55 tall.
- `stock/settings/milk-bottles`: milk bottles, prop, 33 wide and 25 tall.
- `stock/settings/pram`: pram, prop, 99 wide and 101 tall.
- `stock/settings/shopping-cart`: shopping cart, prop, 65 wide and 68 tall.
- `stock/settings/round-raft`: round raft, prop, 116 wide and 28 tall.
- `stock/settings/crash-barrier`: crash barrier, prop, 250 wide and 50 tall.
- `stock/settings/reeds`: reeds, prop, 43 wide and 86 tall.
- `stock/settings/house-front`: a two-storey house front, building, 460 wide and 540 tall. Variant: `LIT` (the windows lit, for night). Put it in a `street` place at y 1450. Its doorway is empty: see the two front doors.
- `stock/settings/front-door`: the house front's door, shut, prop, 70 wide and 140 tall. Place it at the house front's `x` plus 50, at the same `y`.
- `stock/settings/front-door-open`: the same door, open, prop, 70 wide and 140 tall. Placed the same way. A door can't open during a scene: show it shut in one scene and open in the next.
- `stock/settings/garden-fence`: garden fence with a gate, prop, 300 wide and 62 tall.
- `stock/settings/landing-stage`: landing stage, building, 224 wide and 59 tall.
- `stock/settings/rope-bridge`: rope bridge, building, 326 wide and 80 tall.
- `stock/settings/rope-bridge-broken`: broken rope bridge, building, 335 wide and 80 tall.
- `stock/settings/rock-arch`: rock arch, building, 304 wide and 238 tall.
- `stock/settings/rock-ledge`: rock ledge, building, 230 wide and 165 tall.
- `stock/interiors/glass-desk`: glass desk, prop, 132 wide and 50 tall.
- `stock/interiors/office-chair`: office chair, prop, 46 wide and 73 tall.
- `stock/interiors/swivel-stool`: swivel stool, prop, 32 wide and 43 tall.
- `stock/interiors/computer-bench`: computer bench, prop, 190 wide and 102 tall.
- `stock/interiors/equipment-rack`: equipment rack, prop, 44 wide and 126 tall.
- `stock/interiors/golf-bag`: golf bag, prop, 19 wide and 64.5 tall.
- `stock/interiors/sofa`: sofa, prop, 162 wide and 58 tall.
- `stock/interiors/kitchen-chair`: kitchen chair, prop, 40 wide and 64 tall.
- `stock/interiors/rocking-chair`: rocking chair, prop, 60 wide and 89 tall.
- `stock/interiors/kitchen-table`: kitchen table, prop, 120 wide and 50 tall.
- `stock/interiors/chest-of-drawers`: chest of drawers, prop, 86 wide and 100 tall.
- `stock/interiors/iron-bedstead`: iron bedstead, prop, 136 wide and 90 tall.
- `stock/interiors/steamer-trunk`: steamer trunk, prop, 94 wide and 52 tall.
- `stock/interiors/rolled-mattress`: rolled mattress, prop, 96 wide and 42 tall.
- `stock/interiors/television`: television, prop, 50 wide and 45 tall. Variant: `ON` (the screen lit).
- `stock/interiors/armchair`: armchair, prop, 82 wide and 75 tall. A seat.
- `stock/interiors/floor-lamp`: floor lamp, prop, 44 wide and 159 tall.
- `stock/interiors/rug`: rug, prop, 190 wide and 12 tall. It lies flat: give it a `y` a little smaller than the people who stand on it.
- `stock/interiors/bookcase`: bookcase, prop, 86 wide and 144 tall.
- `stock/interiors/framed-picture`: framed picture, prop, 70 wide and 55 tall. It hangs on the wall: give it a `y` above the floor line, such as 1560.
- `stock/interiors/kitchen-stove`: kitchen stove, prop, 60 wide and 91 tall.
- `stock/interiors/sink-unit`: sink unit, prop, 116 wide and 130 tall.
- `stock/interiors/fridge`: fridge, prop, 62 wide and 170 tall.
- `stock/interiors/wall-cupboard`: wall cupboard, prop, 106 wide and 65 tall. It hangs on the wall, at about y 1520.
- `stock/interiors/double-bed`: double bed, prop, 136 wide and 90 tall. A seat.
- `stock/interiors/wardrobe`: wardrobe, prop, 102 wide and 180 tall.
- `stock/interiors/bedside-table`: bedside table, prop, 42 wide and 88 tall.
- `stock/interiors/bath`: bath, prop, 166 wide and 59 tall.
- `stock/interiors/washbasin`: washbasin, prop, 58 wide and 88 tall.
- `stock/interiors/toilet`: toilet, prop, 45 wide and 78 tall.
- `stock/interiors/bathroom-mirror`: bathroom mirror, prop, 50 wide and 61 tall. It hangs on the wall, like the framed picture.
- `stock/interiors/boiler`: boiler, prop, 60 wide and 123 tall.
- `stock/interiors/storage-shelves`: storage shelves, prop, 116 wide and 159 tall.
- `stock/interiors/cardboard-boxes`: cardboard boxes, prop, 90 wide and 75 tall.
- `stock/interiors/washing-machine`: washing machine, prop, 60 wide and 86 tall.
- `stock/interiors/crisp-packet`: crisp packet, prop, 10 wide and 14 tall.
- `stock/interiors/crisp`: one crisp, prop, 5.9 wide and 2.6 tall.
- `stock/interiors/tunnel-mouth`: tunnel mouth, building, 320 wide and 240 tall. It is under `interiors`, not `settings`.
- `stock/animals/heron`: heron, animal, 60 wide and 64 tall.
- `stock/animals/cat`: cat, animal, 51.4 wide and 37.8 tall.
- `stock/cast/robin-the-grown-up`: Robin, a grown-up person, 35 wide and 115 tall. Variants: `DRESS`, `PANTS`, `SLEEVES`, `STRIPES`.
- `stock/cast/kit-the-child`: Kit, a child, 29 wide and 83 tall. Variants: `SKIRT`, `CHEVRON`. (Don't use `CAP`: it shows no cap.)
- `stock/cast/alex-the-parent`: Alex, a parent, 48 wide and 118.4 tall. No variants.
- `stock/cast/jo-the-parent`: Jo, a parent, 35.5 wide and 115 tall. No variants.
- `stock/cast/sam-the-older-child`: Sam, an older child, 34.5 wide and 87.8 tall. No variants.
- `stock/cast/pip-the-little-child`: Pip, a little child, 34 wide and 80.5 tall. No variants.
- `stock/cast/ada-the-grandparent`: Ada, a grandparent, 36.5 wide and 110.4 tall. No variants.
- `stock/cast/len-the-grandparent`: Len, a grandparent, 53 wide and 111.6 tall. No variants.

The eight people, the heron, the cat, and anything you choose to move, are the actors. Alex and Jo, Sam and Pip, and Ada and Len are a household: two parents, two children and two grandparents. Give each of a story's characters a different person where you can. Other characters can be voices from off the picture, or a second Robin or Kit in a different variant; a second copy of a household person looks exactly like the first. Keep one variant per character through the whole reel, so they look the same in every scene.

The person running this may paste more IDs from Staged's Catalogue window (**Copy ID**). Those may be used too. Never invent an ID.

## Scenes

`scenes` is a list, played in order. Each scene has these fields and no others:

- `id`: a short name, different for every scene.
- `title`: optional, shown in the scene list.
- `place`: the name of one of the reel's places.
- `time`: optional, overrides the place's time for this scene.
- `camera`: required in practice (see Camera).
- `pieces`: things that stand still.
- `actors`: things that move or speak on screen.
- `start`: where each actor begins. Every actor needs one.
- `actions`: what happens, in order.
- `card`: optional, a title card before the scene.
- `captions`: optional, text along the bottom.
- `shots`: optional, camera moves (see Camera).

### Pieces

A list of `{ "id": …, "use": …, "x": …, "y": … }`.

- `use` is a drawing ID. `x` is the drawing's left edge. `y` is the line it stands on.
- `id` is optional, but give one to any piece the camera or an actor names. The camera's `fit`, `take`'s `what` and `on` name this `id`, never the drawing ID in `use`.
- Optional: `flip` (true faces it the other way), `scale` (1 is normal), `variant`, `on` (another piece's `id`: stand on that piece's outline at this `x`; the `y` is then not needed).
- Optional: `sign`, the words on a shop front's sign board, only for `stock/settings/grocer-s-shop`, `stock/settings/bakery` and `stock/settings/cafe-front`: `"sign": "Hartley's Grocer"`. At most 26 characters on the grocer's or the bakery's board, 33 on the café's; plain letters, digits, spaces and punctuation, no space at either end or two in a row. Leave it out for a blank board.
- A larger `y` is drawn in front. Don't put two pieces at the same `y` where they overlap, and don't put an actor at a `y` that puts it on top of a car or a table by accident.

### Actors

`"actors": { "robin": { "use": "stock/cast/robin-the-grown-up", "variant": "STRIPES" }, "heron": { "use": "stock/animals/heron" } }`. The name is yours. Optional: `scale`, `variant`, and for a person `holds`: `{ "use": a prop's ID, "hand": "near" }`, a prop in the hand from the start. For an older person, `"head": { "hair": "grey" }` gives grey hair (hats stay black), and `"scar": true` in the same block a short scar from the hairline down across the temple; `"beard": "short"` or `"full"` gives anyone a beard in their hair's colour. Leave `head` out otherwise. Don't write an `"own"` head (drawn shapes): those are made and checked in HouseStyle.

Any drawing listed as a vehicle can be an actor too, to drive (see Actions). Give it `"driver": "robin"` to put Robin inside from the start; a driver needs no `start`, and nor does someone whose first action is `alight`. People inside show as heads in its windows. The saloon car, the old car and the old taxi have two windows, driver in front; the sports car and the two vans have one, so they show only the driver.

`"start": { "heron": [1180, 1770] }` puts the actor's feet at `[x, y]`. To stand an actor on top of a piece, such as a rock ledge or a sofa, use `{ "on": "ledge", "x": 900 }`: the feet go on the piece's outline at that `x`, so you don't have to guess its height. Give that piece an `id`.

### Actions

A list. Each action has an `actor` and a `verb`, and may have `to`, `seconds`, `pose`, `facing`, `on`, `what`, `text`, `offstage`, `say`, `caption`, `into`, `from`, `land`. No other fields.

- `walk`: `to` must be a point `[x, y]`. The actor goes there in a straight line over `seconds`. Every `walk` needs a `to`; a walk without one is left out.
- Walk at about 80 units a second: a walk's `seconds` is its distance divided by 80 (400 units take 5 seconds). `--check` notes a walk or an enter that is less than half or more than double that pace.
- `stand`: stays where it is. With a `pose`, it holds that pose until another action changes it.
  - A person's poses: `advance`, `climb`, `kneel`, `listen`, `plead`, `point`, `recoil`, `shelter`, `sit`, `threaten`.
  - An animal's poses (the heron and the cat): `alert`, `fly`, `graze`, `lie`, `peck`, `run`, `sit`, `sniff`, `stand`, `walk`.
  - Use only the poses listed for that actor. `alert` is the heron's, not a person's.
- `sit`: a person with `on` and a seat piece's `id` (sofa, armchair, double bed, kitchen chair, office chair, swivel stool) walks there and sits. With no `on` they sit where they are. An animal always sits where it is: give it no `on`, and to have the heron on a sofa, start it there with `{ "on": "sofa", "x": … }`.
- `take` (people only): `what` is the `id` of a piece in this scene, not its drawing ID. The piece must be a `stock/interiors/` drawing with no variant: a small thing to carry, such as the crisp packet or the golf bag. Nothing from `stock/settings/` can be picked up, such as the raft or the shopping cart; those stay where they are as pieces. The person walks to it if needed and picks it up.
- `give` (people only): `to` is another actor's name. They must stand within 80 units of each other, and the other must not be walking at that moment. The giver doesn't walk, so place them close first.
- `say`: a speech balloon. Needs `text`. `think`: a thought balloon. Needs `text`. Any actor on screen may say or think, an animal too; the balloon points to its head.
- `drive` (vehicles only): `to` is an x, `road-left` or `road-right`. The vehicle keeps its lane and turns its wheels. It needs a `street` place, with the vehicle on the road (y 1700 to 1880; lanes at 1760 and 1840).
- `park` (vehicles only): pulls in to the kerb (y 1720), moving to `to` if given. `stop` (vehicles only): stays put for `seconds`.
- `board` (people only): `into` is a car actor's name. They walk to its door and get in. `alight`: `from` is the car's name, `to` a point `[x, y]`; they get out and walk there. The car must be standing still (a `stop`, or no action) for both. Inside, a person can only `say`, `think`, `stand` with no pose, and `alight`.
- `climb` (people only): `on` is the `id` of a ladder piece in this scene, `to` the rung the hands end on (1 is the bottom rung; leave it out for the top). The person walks to the ladder's foot and climbs rung by rung, and stays on the ladder until a `climb` with a lower `to` or a `walk` (which climbs down first). Give it about 2 seconds for each rung it climbs. The listed drawings have no ladder, so use `climb` only with a ladder drawing the person pastes. Example: `{ "actor": "robin", "verb": "climb", "on": "ladder", "to": 6, "seconds": 8 }`.
- `fly` (only a drawing with `moves_by: "fly"`, such as Plan 9's saucer `plan-9/settings/flying-saucer`): `to` is a point `[x, y]` anywhere in the picture, or `off-left`, `off-right` or `off-top`. It flies there in a straight line, tilting a little, and hovers while it waits in the air. Add `"land": true` to set it down on the ground at `to` (outdoors the ground starts at y 1450; a larger y is nearer the front). People can `board` it or `alight` from it only after it has landed. The listed drawings have nothing that flies, so use `fly` only with a flying drawing the person pastes. Example: `{ "actor": "saucer", "verb": "fly", "to": [700, 1640], "land": true, "seconds": 5 }`.
- `coast` (only a vehicle, such as a sled): `down` is the slope, the `id` of a hill piece whose drawing has a `slope` line, or points `[[x, y], …]` written top first along the hill's top; `riders` lists the people sitting on it, front first; `to` is an x on the slope where it ends (leave it out for the foot). It speeds up down the slope and stops at the end. With `"ends": "cut"` it is still going at the end instead, and the coast must be the scene's last action, so the scene cuts away while it moves. With written points, give the sled a `layer` of 1 so it is drawn in front of the hill. The listed drawings have no sled, so use `coast` only with a sled drawing the person pastes. Example: `{ "actor": "sled", "verb": "coast", "down": [[300, 1420], [1500, 1690]], "riders": ["kit", "ann"], "seconds": 6 }`.
- `sink` (only a vehicle that doesn't fly, such as a ship): it goes down into the water. `how` is `plunge` (the default: bow first, tipping as it settles) or `dive` (level, as a submarine); `to` is an x it moves ahead to; `depth` is how far below the surface it stops (leave it out and it goes all the way under and is gone). The surface is where the ship's `y` is when it starts, which must be inside the place's `env.water` band. No one may be inside it. The listed drawings have no ship, so use `sink` only with a ship drawing the person pastes. Example: `{ "actor": "liner", "verb": "sink", "how": "plunge", "seconds": 12 }`.
- `swim` (people only; also `bathe` or `tread-water`): in the water to the shoulders, bobbing. With `to` (an x) they swim across; without it they stay on the spot. `start` is `in` (the default), `wade` (walking in from an edge at the water's surface) or `jump` (off a deck or dock; then also write `surface`, the y of the water they land in). The surface is otherwise where the person's `y` is when the swim starts, inside the place's `env.water` band. Their next `walk` brings them out. Example: `{ "actor": "kit", "verb": "swim", "start": "wade", "to": 900, "seconds": 6 }`.
- `facing`: `left` or `right`.
- `seconds`: defaults to 3. A `say` or `think` without `seconds` lasts its reading time: 1.5 seconds plus 1 second for every 14 characters, at least 2.
- `say` on any other action: a balloon said while that action plays. `caption` on any other action: a caption shown for that action's `seconds`.

One actor's actions follow one another. Different actors act at the same time, all from the start of the scene. A scene lasts as long as its busiest actor.

To have two people take turns talking, give the one who answers a `stand` first, as long as the first line lasts (its `seconds`, or its reading time). A `say` field on another action can't name a listener; use a `say` action with `to` for that.

### Voices from off the picture

An action with `"offstage": "left"` or `"right"` is a voice from off that side. Its `actor` can be any name, and doesn't need to be in `actors`. Use it only with `say` or `think`, and give it no `pose`, `facing` or `to`. One voice's lines follow one another; two different voices both start at the beginning of the scene. This is how a reel with no people on screen has people in it.

## Camera

The picture is always 16:9. Give every scene a camera.

- `{ "x": 260, "y": 1300, "w": 1100 }`: `x`, `y` is the top-left corner, `w` the width. The picture is `w × 9 / 16` tall, so its bottom is at `y + w × 9 / 16`. Make the bottom a little below the lowest `y` in the scene, feet and pieces alike (about 20 to 60 units), so nothing is cut off at the bottom, and keep `w` at least 682.
- Or `{ "fit": ["sofa", "tv"] }`: the `id`s of pieces in this scene, or the names of its actors, never drawing IDs such as `stock/settings/saloon-car`. Staged frames them. An actor named in `fit` is followed as it moves. Optional `pad` (default 0.5).
- To move the camera across a scene, add `"shots": [ { "at": 0, "pan": { "x": 900, "y": 1100, "w": 1400 }, "seconds": 8 } ]` to the scene. The camera eases from the scene's `camera` to the `pan` camera, starting at second `at`, over `seconds`. Keep `at` plus `seconds` within the scene's length, keep `w` at least 682 at both ends, and stay over the scene's pieces: past them the ground is bare.

## Words on screen

- `card`: `{ "title": "…", "lines": ["…"], "seconds": 3 }`. Title at most 160 characters, at most 3 lines of at most 80. A long title is drawn whole, at one size, made smaller only as far as the card needs. `seconds` 0.5 to 60, default 4. The scene's actions start after it.
- `captions`: a list of `{ "text": "…", "at": 2, "seconds": 3, "sound": false }`. `at` counts in seconds from when the scene's actions start, which is after its card. `sound: true` is for a sound, such as "A door bangs.", shown in brackets. At most 200 characters.
- Balloons hold 140 characters. Longer text is split into several, which is allowed but slower.
- A caption must start before the scene's actions end, and should end before them too. Add up the busiest actor's `seconds` (the scene's length) and keep every caption's `at` plus `seconds` within it. If it runs past, make an actor's last action longer.

## Marks and rights

- To call out a bigoted line where it is said, add `"mark": "horns"` to that action. Red horns show on the speaker's head, and on their balloon, while the action lasts. Only people can wear it, and `horns` is the only mark.
- To mark someone for part of a scene instead, give the scene `"marks": [ { "mark": "horns", "actor": "robin", "from": 2, "to": 6 } ]`. `from` and `to` count seconds from when the scene's actions start.
- If the story adapts a work that isn't free everywhere, add `"rights": { "notice": "…" }` at the top of the reel, at most 400 characters. It shows on the opening card.

## Rules to keep

- Every scene has a `camera`, and every actor has a `start`, except a car's driver and someone whose first action is `alight`.
- Use only the field names on this page. Words from other formats, such as `features`, `kind`, `shot`, `interior` or named spots like `"table"`, are wrong here.
- Use only the drawing IDs listed, or ones the person pastes.
- Your own words only. Don't quote a book, film, play or song.
- Keep each scene short: 5 to 20 seconds of actions.

## Lengths

If asked for a length, follow it:

- `trailer`: 1 to 2 minutes. It never gives anything away: no ending, no twist, nothing past the turn in the story. Before you send a trailer, read it again: no drawing shows the turn (such as a broken bridge), and no line or caption says it. Hint at it instead.
- `summary`: the turning points, 5 to 10 minutes.
- `abridged`: the main storyline, about half the full length.
- `full`: the whole story.

## A complete example

```json
{
  "format": "staging/2",
  "title": "The Heron at the Bank",
  "credit": "An original",
  "catalogue": "catalogue",
  "places": {
    "bank": {
      "frame": "open",
      "time": "day",
      "env": {
        "water": [
          1610,
          1700
        ]
      }
    }
  },
  "scenes": [
    {
      "id": "bank",
      "place": "bank",
      "card": {
        "title": "Morning",
        "seconds": 3
      },
      "camera": {
        "x": 600,
        "y": 1420,
        "w": 760
      },
      "pieces": [
        {
          "id": "raft",
          "use": "stock/settings/round-raft",
          "x": 980,
          "y": 1668
        },
        {
          "id": "reeds",
          "use": "stock/settings/reeds",
          "x": 820,
          "y": 1745
        }
      ],
      "actors": {
        "robin": {
          "use": "stock/cast/robin-the-grown-up",
          "variant": "STRIPES"
        },
        "heron": {
          "use": "stock/animals/heron"
        }
      },
      "start": {
        "robin": [
          700,
          1760
        ],
        "heron": [
          1180,
          1770
        ]
      },
      "actions": [
        {
          "actor": "heron",
          "verb": "stand",
          "pose": "peck",
          "seconds": 2
        },
        {
          "actor": "heron",
          "verb": "walk",
          "to": [
            920,
            1780
          ],
          "seconds": 4
        },
        {
          "actor": "heron",
          "verb": "stand",
          "pose": "alert",
          "seconds": 3
        },
        {
          "actor": "robin",
          "verb": "say",
          "text": "Has anyone seen my raft?",
          "seconds": 3
        },
        {
          "actor": "robin",
          "verb": "walk",
          "to": [
            800,
            1770
          ],
          "seconds": 3
        },
        {
          "actor": "robin",
          "verb": "stand",
          "pose": "point",
          "seconds": 3,
          "say": "Oh. It's you."
        },
        {
          "actor": "ferryman",
          "verb": "say",
          "text": "Is that bird on my raft again?",
          "offstage": "left"
        }
      ],
      "captions": [
        {
          "text": "A splash.",
          "at": 6,
          "seconds": 2,
          "sound": true
        }
      ]
    }
  ]
}
```

## Your story

Write a reel of this story, in the length asked for (a full reel if none is):

[Write your story here, in a sentence or a paragraph.]
