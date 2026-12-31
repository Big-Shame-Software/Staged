# The house-style catalogue

Every drawing the house style has in use, one self-contained recipe each, so another program (Staged included) can
draw them without reading HouseStyle's run folders or tools. This copy is exported from the house style's catalogue for Staged; it is generated, so edit nothing in it.

## Files

- `catalogue.json`: the index.
- `recipes/<production>/<source>/<name>.json`: one recipe per drawing a production uses. `<source>` is `cast`,
  `settings` (outdoor scenery and set pieces), `interiors` (furniture, fittings, props) or `animals`.
- `recipes/examples/<name>.json`: the owner-approved house examples, which the drawing model is shown as samples.

## catalogue.json

```
{ "format": "house-catalogue/1", "built": "<time>",
  "productions": [ { "id": "turk-street", "folder": "productions/turk-street",
                     "heads": "productions/turk-street/heads.json", "breakdown": "productions/turk-street/breakdown.md",
                     "scenes": 11, "sources": { "cast": "<run folder>", ... },
                     "drawings": [ { "name": "Tai", "kind": "person", "source": "cast",
                                     "recipe": "recipes/turk-street/cast/tai.json", "size": {"w": 44, "h": 112},
                                     "variants": [], "used_in": ["bedroom-quarres", ...],
                                     "status": "approved" } ] } ],
  "examples": [ { "name": "...", "kind": "...", "recipe": "recipes/examples/....json", "approved": "2026-12-18" } ] }
```

- `status` is `approved`, or `waiting on the owner (D-NNNN)` while a change the owner hasn't accepted yet is in
  use; `DECISIONS.md` has the entry.
- `licence` (on a production and on each of its recipes), when present, is the source story's licence and credit:
  the drawings are adaptations and carry its terms (The Ant King: CC BY-NC-SA 2.0, credit the author, not for sale,
  share alike).
- `used_in` lists the production's frames (`scenes.json` ids) that draw it; empty means drawn but not placed yet.
- Paths are relative to the HouseStyle folder (`recipe` paths to this folder).

## A recipe

```
{ "format": "house-recipe/1", "name": "Tai", "kind": "person", "moves_by": "walk",
  "body_colour": "#b08a5a", "canvas": [1000, 1000], "ground": 980,
  "units": "staged (a grown-up is about 115)", "size": {"w": 44, "h": 112}, "variants": [],
  "pieces": [ { "id": "bar", "name": "straight block", "path": "M0 0H100V100H0Z", "fill": true, "stroke_width": 0 } ],
  "steps":  [ { "variant": false, "label": "",
                "add": [ { "piece": "bar", "x": 480, "y": 900, "w": 40, "h": 50, "rotate": 0,
                           "colour": "body", "part": "body", "pivot": {"x": 500, "y": 925} } ] } ],
  "house_head": { "skin": "skin3", "top": "bowler" } }
```

**Names.** A drawing is named by its role in its production (`Inspector Clay`, `The Narrator`), never by a real
person's name, and each production has its own drawings: none is reused from one production to another as a stock
figure of a person (D-0104, D-0105).

**Units and placement.** A drawing lives on a 1000 by 1000 canvas in Staged's world units (a grown-up is about 115;
a door 140), standing on the ground line `y = ground` (980). To place it in a scene, put its left edge at the scene x
and its ground line at the scene y; `size` is its width and its height above the ground.

**A piece** is one flat mark: an SVG path in a 100 by 100 box. `fill: true` fills it; otherwise it is a stroke of
`stroke_width` box units (never thinner than 4 world units on screen).

**A placed piece** (`add`): draw the piece's path scaled by `w/100` and `h/100`, rotated by `rotate` degrees about the
centre of its `w` by `h` box, with the box's top-left at (`x`, `y`). In SVG:
`<g transform="translate(x,y) rotate(rotate, w/2, h/2)"><path d="..." transform="scale(w/100, h/100)"/></g>`.

**Colour.** `colour: "body"` (or `"accent"`) is `body_colour`; `"black"` is `#222`. The house look adds: a thin
outline on coloured pieces (the colour at 55% brightness) and pieces of a far limb (`*-far` parts) in the colour at
72%. That is the look in a scene, and the one a player such as Staged uses (D-0097). Drawing sheets (HouseStyle's
step strips) also darken a coloured piece lying on an earlier piece of the same colour, to show the build; a scene
does not. Night and dim rooms darken colours; see `HOUSE-STYLE.md` §10.

**Steps.** Build steps (`variant: false`) in order make the finished drawing; draw pieces in step order (a
`hair-back` piece first). A variant step (`variant: true`, with a `label` such as `LIT`, `FIRE`, `GLOW`) adds a detail
to the finished drawing and is drawn only when that variant is wanted.

**Parts and pivots** (the rig). Every piece names the one part it rides on and the point it turns about:
- People: `body`, `head`, `arm-near`/`arm-far` (pivot at the shoulder; the stage bends them at the elbow, the middle of
  the arm), `hand-*`, `leg-near`/`leg-far` (pivot at the hip; bent at the knee, the middle of the leg), `foot-*`,
  `garment-body` (hangs from the body; legs swing behind it), `garment-arm-*`, `garment-leg-*` (a garment below the
  knee turns with the shin, one above it stays with the thigh, one across it bends; D-0072). "Near" is the side toward
  the viewer, drawn in front of the body. A grown-up's hips are 44 above the ground, shoulders 84, head centre 101.
- Animals: `body`, `neck` (pivot at its base), `head`, `face`, `leg-front-near`, `leg-front-far`, `leg-back-near`,
  `leg-back-far` (pivot at the top, bent at the middle), `foot-*`, `tail`; birds `leg-near`/`leg-far`,
  `wing-near`/`wing-far` (D-0068). Animals keep their own drawn heads.
- Props: a `grip` piece is where a hand holds it (a prop drawn into a person, such as a crutch, names its `grip` on
  the person). Vehicles: `wheel` pieces turn about their centre; a wheel on the far side (behind a near wheel on
  the same axle) is `wheel-far`, drawn with the far limbs before the body whatever step drew it, turning as a `wheel`
  does and shaded as a far limb (FORMAT-2 §15.3, D-0133); a pushed one has a `grip`, and a vehicle may carry
  its riders' parts (`head`, `face`, `arm-*`, `hand-*`, `leg-*`, `foot-*`: a cyclist, rowers) or walk on legs (a
  tripod's `leg-*` and `foot-*`). An animal may have still `detail` marks.
  A wheeled prop (a field gun, a barrow) may have `wheel` pieces too (D-0109).
- Scenery and buildings: `body` and `detail`, still.

**The house head** (people only). Every person's drawn `head` piece is replaced by the house head, and their `face`,
`hair`, `hair-back` and `hat` pieces are left out (D-0047, D-0076). `house_head` gives the `skin` (`skin1` to `skin5`)
and the `top` (the hair or hat shape), plus `moustache` and `child` (a child's head is 1.25 times bigger, growing up
from the neck) where set. The head is drawn centred on the head piece's box with that box's radius;
the house style's `front_head.py` (`head_for_piece`) is the reference drawing, with the skin colours (`SKINS`) and
every top shape (`TOPS`). A principal may have `"top": "own"` with an `own` block of shapes, and any head may have
`"beard": "short"` or `"full"` (D-0160, D-0162): `catalogue/heads/FORMAT.md` is that contract, and `validate.py`
checks an own head with `head_check.py`. An extra drawn in several versions (a villager with a hat, a kerchief or an apron) may carry
`variants`: a map from a variant label to the fields that change, such as `{"HAT": {"skin": "skin3", "top": "straw"}}`.
When that variant is drawn, its fields replace the plain head's; a scene may then give one extra its own head on top
(D-0063; `stage_people.py` merges them in that order).

**The vehicle block** (kind `vehicle` only; optional; FORMAT-2 §15.1, D-0132). Where people ride and get on and off,
in canvas units: a box is `[x, y, w, h]` with its top-left corner first (y counts down), a point is `[x, y]`.

```
"vehicle": { "faces": "right",
             "windows": { "back": [405, 886, 65, 29], "front": [477, 886, 82, 29] },
             "driver": "front", "door": [473, 980] }
```

- `faces`: `right` (the default) or `left`, the way the drawing faces.
- `windows`: named boxes where a rider's head shows: the house head at the drawing's scale, clipped to the box, its
  chin at the box's foot. For a closed car they are its black window pieces; for an open one, the space over the seats.
- `driver`: the window the driver's head shows in; it must name one of `windows` (default: the one nearest the front).
- `door`: where a rider steps off and walks to get on, on the ground line (default: the drawing's middle).
- Wheels need no field: they are the pieces with `part: "wheel"`, turning about their centre.
HouseStyle keeps each production's blocks in `productions/<production>/vehicles.json`, by drawing name, beside the
runs; `catalogue.py` copies them in. Boxes and the door must lie inside the canvas.

**The slope block** (any `kind`; optional; FORMAT-2 §16.2, D-0149). A hill a sled coasts down (Staged's `coast`
verb, FORMAT-2 §16) carries its surface as a line:

```
"slope": { "line": [[40, 720], [420, 790], [760, 900], [980, 975]] }
```

- `line` (needed): the slope's surface, as points `[x, y]` in canvas units (the drawing's own: y counts down, as
  `ground` does), **top first, foot last**, 2 to 16 points, each two finite numbers.
- No other key may be in the block; `catalogue.py` refuses one, as Staged does.
- The line runs along the top of the snow where a sled's runners touch it. The foot (the last point) must be lower
  in the picture (a larger y) than the top (the first).
- Staged places the line with the piece: its left edge at the piece's `x`, its `ground` line at the piece's `y`,
  scaled by `scale`, and flipped across the drawing's own span when the piece is flipped. A piece's `lean` and
  `rotate` don't turn it.
HouseStyle keeps each production's blocks in `productions/<production>/slopes.json`, by drawing name, beside the
runs; `catalogue.py` copies them in. Ethan Frome's slope has one; the elm beside it is a separate drawing.

**The sign block** (any `kind`; optional; FORMAT-2 §17.1, D-0153). A drawing still carries no words: it names its
sign boards, and a reel's or frame's piece gives each board its words (`"sign": "Hartley's Grocer"`, or a list, one
entry per board, `""` for a blank one).

```
"sign": { "boards": [ { "box": [326, 696, 348, 48], "colour": "body" } ] }
```

- `boards` (needed): 1 to 4 boards, in reading order (the first is the main sign).
- `box` (needed): the panel the words go in, `[x, y, w, h]` in canvas units, top-left first, y down: the inside of
  any frame, not the frame. Four finite numbers; `h` at least 10 and `w` at least `h`; inside the canvas.
- `colour` (optional): the board's own colour, as a placed piece's: `body` (the default), `accent` or `black`.
- No other key may be in the block or a board; `catalogue.py` refuses one, as Staged does.
- The words are lettered in Courier Prime, one line, centred in the box, the capitals half the box's height or less
  to fit, never under a quarter of it (words too long for that leave the board blank, never cut); in the house ink or
  the frame paper, whichever stands out more from the board, then lit with the scene as the board is; never mirrored.
  Staged and `compose.py` letter them the same way (FORMAT-2 §17.3).
HouseStyle keeps each production's blocks in `productions/<production>/signs.json`, by drawing name, beside the
runs; `catalogue.py` copies them in. House stock's grocer's shop, bakery and café front and Ethan Frome's brick store
have one board each.

**The seats block** (any `kind`; optional; FORMAT-2 §20.1, D-0172). Where people sit on a drawing, so Staged's
`sit on` puts the hips on the seat, not in the air:

```
"seats": [ { "at": [459, 945], "face": "right" }, { "at": [541, 945], "face": "right" } ]
```

- `at` (needed): `[x, y]` in canvas units (y counts down, as `ground` does). `x` is where the sitter's hip goes; `y` is
  the top of the seat under the hip.
- `face` (optional, `right`): `left` or `right`, the way the sitter faces in the drawing as drawn; a flipped piece flips
  it. `front` is not allowed (it waits for a front-facing seated pose).
- `feet` (optional, the drawing's `ground`): a canvas `y`, the line the sitter's feet rest on: a throne's step, a boat's
  floor, or feet dangling from a high seat. Never above `at` (a smaller y).
- `inside` (optional, `false`): `true` when the sitter sits inside the piece (a boat), so its front hides their legs.
- `step` (optional, `false`; FORMAT-2 §20.7, Staged D-0097): `true` or `false`. `true` says the `feet` line is a
  surface to stand on, such as a throne's step: standing up keeps the feet there. Without it, standing up from a seat
  whose `feet` is not the drawing's ground puts the feet on the piece's ground line, at the same `x`. It is valid only
  with `feet`. A Staged that doesn't know `step` refuses the drawing, so a pack that uses it needs a Staged that reads it.
- 1 to 8 seats, numbered from 1 in the order written, written left to right as drawn. A flipped piece keeps the
  numbers on the same seats, mirrored.
- Staged places the points with the piece, as it places a slope line: its left edge at the piece's `x`, its `ground`
  line at the piece's `y`, scaled, and mirrored when flipped. The house `sit` pose is fixed (the thighs about 20 above
  the feet), so `feet` and the pose give the hip height; `--check` notes a seat more than 12 off that.
- Any drawing with a block counts as a seat in Staged, whatever its kind (a boat, a log). A desk carries none: its
  chair is a separate piece, 6 units behind the desk's ground line.
- Refused by `catalogue.py`, as Staged refuses it: not a list, or 0 or more than 8 seats; a seat not an object or with
  any other key; `at` missing or not two finite numbers; a point outside the canvas; `face` not `left` or `right`;
  `feet` not a finite number, outside the canvas or above `at`; `inside` not `true` or `false`; `step` not `true` or
  `false`, or `step: true` without `feet`.
HouseStyle keeps each production's blocks in `productions/<production>/seats.json`, by drawing name, beside the runs
(house stock's in `productions/stock/seats.json`); `catalogue.py` copies them in. `the house style's seat_points.py`
estimates the points from each drawing's geometry and draws a sheet per drawing with them ringed, for the owner's deck.

## Checking

`the house style's validate.py` checks every recipe against this file, and `catalogue.py` fails if one breaks it
(an ERROR). It also lists house-rule findings (RULE: lines over 8 units on buildings, vehicles and furniture,
possible black on black, pieces that touch nothing), which do not fail the build. `the house style's export.py`
writes the copy for Staged into `export/staged/` (D-0089).

## What the catalogue is not

It holds the drawings, not the staging: where things stand in a frame, poses, cameras and motion are each
production's `scenes.json` and the composer's, and acting and motion are Staged's work (D-0078).
