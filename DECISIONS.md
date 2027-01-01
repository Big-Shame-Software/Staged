# Decisions

The decisions that shape Staged, oldest first. Entries up to D-0008 were written down on 2026-11-28, after the fact; each date is when the decision was made.

## D-0001 — Releases are source only, ad hoc signed

Date: 2026-11-23
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** Staged is released as source. The build is ad hoc signed, with no developer ID, no notarization and no downloadable app.
**Why:** People build it themselves and choose how it is signed on their own Mac.
**Alternatives:** Developer ID signing and notarized downloads.
**Consequences:** The README and Help say there is no prebuilt app.
**Verified:** `project.yml` signs ad hoc with an empty team; the release build gate checks the built app (2026-11-28).

## D-0002 — All the 1.0 features ship in 1.0.0

Date: 2026-11-25
Status: Superseded by D-0013
Approval: User-approved
Made by: user

**Decision:** Long reels, night skies, stroke-by-stroke builds, a dog, birds, smoke, moving snow and going indoors are part of 1.0.0. There is no separate 1.1 release.
**Why:** A reel needs to be able to do these things from the first release.
**Alternatives:** Release 1.0.0 first and add the features in 1.1.0.
**Consequences:** 1.0.0 was held until the features and the manual checks were done.
**Verified:** The features are committed, with unit tests in `StageCore`.

## D-0003 — Gold-rush looks stay in the gold-rush reel

Date: 2026-11-25
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** The preset looks (prospector, partner, dolly, silas, dancer) appear only in *The Cabin on the Cliff* and the two `every-trait` test reels. Wilf stays in every cabin scene he is in. Other reels use cast blocks.
**Why:** The presets belong to that story.
**Alternatives:** Use the presets in feature reels.
**Consequences:** `scripts/check-presets.py` fails any other reel that names a preset.
**Verified:** `scripts/check-examples.sh` passes (2026-11-28).

## D-0004 — The cabin reel draws night

Date: 2026-11-25
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** A place marked `night` draws as night, including in *The Cabin on the Cliff*, whose changed pictures were approved.
**Why:** The reel already said night.
**Alternatives:** Draw night only in reels using the newer format name.
**Consequences:** Some cabin pictures differ from earlier builds.
**Verified:** The changed pictures were approved before they replaced the old ones.

## D-0005 — Nothing sits

Date: 2026-11-25
Status: Superseded by D-0015
Approval: User-approved
Made by: user

**Decision:** No figure sits. A `sit` is still read, and drawn standing; `sit` with `on` is reported by `--check`. Eating is drawn standing too.
**Why:** The seated poses did not look right.
**Alternatives:** Keep the stool sit only, or add ground and bench seats.
**Consequences:** Some cabin pictures and the dog's sit changed, with approval. Older reels still open.
**Verified:** Unit tests in `GoingInTests.swift`.

## D-0006 — One reel format name: staging/1

Date: 2026-11-25
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** The reel format for 1.0 is `staging/1`. `staging/1.1` and `staging/1.2` are read as aliases. Snow falls on the reel clock in `staging/1` and `staging/1.2` reels only; *The Cabin on the Cliff* keeps `staging/1.1` so its snow stays as drawn.
**Why:** Nothing had been published, so one name is enough.
**Alternatives:** Ship two format names.
**Consequences:** Every reel written so far still opens.
**Verified:** Unit tests and `--check` on the reels in the repo.

## D-0007 — Original stories and drawings only

Date: 2026-11-25
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** The example reels are Big Shame originals, and the demo reel retells no work that needs someone's permission. The picture-book drawing style borrows traits only: no traced or copied book art goes in the repo or the app.
**Why:** Rights.
**Alternatives:** Retell an existing program or trace reference drawings.
**Consequences:** *The Window* is an original written for 1.0.
**Verified:** Reel credits in `Resources/`.

## D-0008 — Accessibility checks wait for 2.0

Date: 2026-11-25
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** Checking the spoken labels from outside the app is deferred to 2.0.
**Why:** The owner moved it out of the 1.0 release.
**Alternatives:** Check them before 1.0.0.
**Consequences:** Listed as a known issue in the CHANGELOG and README.
**Verified:** Backlog entry `accessibility-2.0`.

## D-0009 — A house stays a pass or claim feature; other plots are reported

Date: 2026-11-28
Status: Superseded by D-0018
Approval: Agent-selected, not user-approved
Made by: lead

**Decision:** `plot` works only in `pass` and `claim` places. `--check` reports it anywhere else, and the guide and reference say so. An actor starts at an interior's door only in the very next scene, and the guide now says that.
**Why:** Other outdoor places already draw the cabin on the cliff where a house would go.
**Alternatives:** Build houses in every outdoor place, which needs new layouts and pictures.
**Consequences:** A reel that puts a plot elsewhere now fails the check. It still opens and plays as before.
**Verified:** `BadReelTests.swift`; the reels in the repo check as before.

## D-0010 — Limits on numbers in a reel

Date: 2026-11-28
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead

**Decision:** A scene's birds entries have at most 50 birds between them, and flocks are at least 1 second apart. An action lasts between 0 and 3600 seconds. A build lists each part once, a place lists each feature once (two stools), and a scene has one smoke. Anything outside these limits is brought to them or dropped, and listed as a fallback.
**Why:** Enormous numbers or lists stalled or crashed the app, and a remembered reel did so again at each launch.
**Alternatives:** Refuse such reels, or leave the numbers unlimited.
**Consequences:** The generated reference states the limits.
**Verified:** `BadReelTests.swift`.

## D-0011 — Space and arrow keys belong to the player's window

Date: 2026-11-28
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead

**Decision:** Space and the arrow keys control the film only while the player's window is the key window. The three matching Playback menu items are greyed otherwise.
**Why:** They took spaces and cursor keys from text fields in the app's other windows.
**Alternatives:** Pass the keys through only when a text field has focus.
**Consequences:** With Help or Settings in front, Space does not play or pause.
**Verified:** The manual check "Typing in another window leaves the film alone" passed (2026-11-28).

## D-0012 — Cast people have their own action poses

Date: 2026-11-28
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** A person made from a cast block has a pose for eating, taking and giving, fighting, and using or building, drawn with elbows and hands: one hand to the mouth, both forearms forward, both fists up with the feet apart, and a bend forward from the hips.
**Why:** These actions looked the same as standing.
**Alternatives:** Simpler straight-arm poses, or listing the missing poses as a limitation.
**Consequences:** Pictures change in reels where a cast person does one of these actions. The preset looks are drawn as before.
**Verified:** The poses were picked from rendered samples, and the changed pictures were approved. `CastPoseTests.swift`.

## D-0013 — The current build is 0.1.0; 1.0.0 is the first public release

Date: 2026-11-28
Status: Implemented
Approval: User-approved
Made by: user

**Decision:** The build that was prepared as 1.0.0 is renumbered 0.1.0 and is not published. The first public release is 1.0.0. Supersedes D-0002.
**Why:** The engine works, but one setting is not enough for people to make reels of their own.
**Alternatives:** Publish the current build as 1.0.0, or publish it as 0.1.0.
**Consequences:** The marketing version, the CHANGELOG and the Help stamps say 0.1.0. The build number is unchanged. No push or tag until 1.0.0.
**Verified:** `project.yml`, `Info.plist`, `CHANGELOG.md` and `docs/help/*.md` say 0.1.0.

## D-0014 — Releases ship as themed sets, starting with a city street in 1.0

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** 1.0.0 ships a city street set: an urban exterior with a range of buildings, the people who use it, vehicles and street furniture. Each later minor release adds one themed set: places, set pieces, people, animals or vehicles, and one new action, with an original example reel and a catalogue page in Help.
**Why:** A release people can name and use, rather than one large drop.
**Alternatives:** One release with every environment.
**Consequences:** A reel made for one version keeps playing in every later version. A set adds; it does not change what earlier sets draw.
**Verified:** Not yet: this is the plan.

## D-0015 — Figures sit

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** People can sit and lie on set pieces that offer a seat or a bed. The seated and lying poses are drawn new and approved from rendered samples before they ship. Supersedes D-0005.
**Why:** Benches, cafés, offices, homes and vehicles need people who sit.
**Alternatives:** Keep every figure standing.
**Consequences:** `sit` is drawn sitting where there is a seat. Older reels that use `sit` will draw differently, and their pictures are checked again.
**Verified:** Not yet.

## D-0016 — Three more inks: white, navy and orange

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** The ink list gains white, navy and orange, for clothing first (shirts, uniforms, work wear).
**Why:** The city roles need a white shirt, a navy uniform and orange work wear.
**Alternatives:** Make do with the current seven inks.
**Consequences:** The brand palette and the reference's ink lists change.
**Verified:** Not yet.

## D-0017 — Set pieces are data, built from a small alphabet of shapes

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** Every set piece, building and prop is a recipe: a list of simple shapes, and of other recipes, with inks, layers, the spots it offers and where a person can sit or lie on it. Recipes can take traits and a seed for variation. The recipe format is public, and a reel or a user library can add recipes of its own.
**Why:** Hundreds of pieces cannot each be hand-written in code. Reuse (one window, one wheel) gives breadth, and users can extend the library.
**Alternatives:** Draw each piece in Swift.
**Consequences:** The current pieces are rewritten as recipes and must draw as before. `--check` validates recipes.
**Verified:** Not yet.

## D-0018 — Places are built from parts

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** A place is a frame (a room, a building front or street, open land, or a vehicle interior), a backdrop, set pieces placed in order or at a position, materials, time and weather, and later an era and modifiers. The cabin, hall, pass and claim become presets of this system. Supersedes D-0009.
**Why:** The fixed layouts draw the cabin on the cliff in every outdoor place, so users cannot set a scene anywhere else.
**Alternatives:** Add more fixed layouts.
**Consequences:** Every existing reel must draw as before. A house can stand on any outdoor place.
**Verified:** Not yet.

## D-0019 — A reel maker inside Staged, from 1.0

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** Staged gains File ▸ New Reel: a document window with Edit and Play modes, a library of places, pieces, people, animals and vehicles, an inspector for traits, a timeline of actions per actor, and the check shown as you edit. The `.reel` file stays the source; reels written by hand still work.
**Why:** Making a reel should not require writing JSON.
**Alternatives:** Text files only, or a separate editor app.
**Consequences:** New sets appear in the library without editor code, because pieces are data.
**Verified:** Not yet.

## D-0020 — A guide to scripting reels with a language model

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** Help includes a guide to writing a reel with a chat language model: what to give it (the reference and the format), a step-by-step method from outline to scenes to the file, and checking and fixing the result with the check. It names no particular service.
**Why:** Many people will draft a reel that way, and Staged itself is built with that help.
**Alternatives:** Leave it to users.
**Consequences:** The reference and format must be complete and plain enough to hand to a model.
**Verified:** Not yet.

## D-0021 — 1.0 includes an adaptation of Street Scene (1929)

Date: 2026-11-28
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** 1.0.0 bundles a reel adapted from Elmer Rice's play *Street Scene* (1929), set outside a city apartment building, with its dialogue shown on screen, and a guide to how it was made.
**Why:** The play is set on a single city street, with a large cast at windows, steps and sidewalk, over an evening, a night and a day: a full test of the city street set.
**Alternatives:** An original story, as for *The Window*.
**Consequences:** Reels need text on screen. Open: the play is in the public domain in the United States (published before 1931); its author died in 1967, so in places where copyright lasts the author's life plus 70 years it stays protected until 2037. How to handle that is not decided.
**Verified:** Rights status read from the Wikisource edition page (2026-11-28).

## D-0022 — Street Scene ships with its dialogue, under a public-domain notice

Date: 2026-11-29
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** The *Street Scene* reel (D-0021) uses the play's own dialogue, on the basis that the play is in the public domain in the United States. A notice goes with it: on the reel's credit line, in Help ▸ Credits, on the Limitations page and in the README. Draft wording: "Adapted from *Street Scene* (1929) by Elmer Rice, which is in the public domain in the United States. It may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show this reel."
**Why:** The play was published in 1929, before 1931; its author died in 1967, so terms of life plus 70 years still apply in some countries.
**Alternatives:** Paraphrase the dialogue (the story would still be protected in those countries), or write an original story instead.
**Consequences:** Settles the open rights question in D-0021. The notice is checked as part of the 1.0.0 release.
**Verified:** Rights status read from the Wikisource edition page (2026-11-28). The notice does not exist yet.

## D-0023 — How Street Scene is shown: text, length and period language

Date: 2026-11-29
Status: Proposed
Approval: User-approved
Made by: user

**Decision:** Reels can show three kinds of text: speech balloons, title cards and captions. *Street Scene* uses balloons for dialogue, title cards for acts and times of day, and captions for offscreen sounds. The bundled reel is abridged to about 45 to 60 minutes: the Maurrant storyline, Rose and Sam, and the neighbourhood around them, in the play's own lines. Dialect spellings are rewritten in standard spelling throughout. When a character says something bigoted, a mark appears on them for that moment (devil ears: an anti-halo), so the behaviour is called out where it happens. A note in the credits and in the guide to how the reel was made says what was changed and why.
**Why:** Balloons show who is speaking in a crowd at windows and on the stoop. The full play's dialogue would run for hours at reading pace. The demo keeps the play's portrait of prejudice on the street without repeating 1929 dialect writing, and marks the prejudice instead of hiding it.
**Alternatives:** Title cards only, balloons only or captions only; the full play as three reels, or a 20 to 30 minute version; keeping the dialect and remarks as written with a note, or cutting the remarks.
**Consequences:** The format and engine need text on screen (balloon placement that avoids faces and other balloons) and a timed mark on an actor. The devil-ears mark is new art for approval. The abridgment, the respelling and each marked line are listed in the making-of guide.
**Verified:** Not yet.

## D-0024 — The 1.0 reel format (`staging/2`) and the recipe format (`recipe/1`)

Date: 2026-11-29
Status: Proposed
Approval: User-approved
Made by: lead (spec), approved by user

**Decision:** 1.0 adds the reel format `staging/2`, which stays the format for every 1.x release; sets only add words, and a reel may say which version it `needs`. Every `staging/1` reel draws exactly as in 0.1.0. Set pieces are `recipe/1` files: shapes from the engine's existing path helpers and Printshop prints, with reuse, repeats, traits and seeds, and the spots, seats, windows, doors and buildable parts they give a scene. Recipes can be bundled, carried in a reel, or kept in a user library, and `StageRender --recipe` draws one. In a recipe, heights count up from the base (`[x, up]`); reels keep `y` counting down. Places have a frame (`street`, `room`, `open`) with bands, a row placed in order and pieces placed at a position, `morning` light and lit or dark windows; `era` and `modifiers` are reserved words. One `building` recipe with traits covers the Process City building types plus brownstone and tenement. Scenes gain script order (`"order": "script"`, with `with` and `after`), balloons from `say` and `think`, title cards, captions, cuts between shots, crowds and a timed `horns` mark. New verbs: sit on a seat, leave, window, carry, put, drive, stop, park, board, alight. Vehicles are actors, with an `old` and a `new` look. The street's middle shot is closer than the 0.1.0 outdoor shot. A bigoted line marked with horns also gets a short caption the first time in a reel, pointing to the note in the credits. The text face is chosen later from three candidates.
**Why:** One format for all of 1.x keeps every reel playable in every later version. Pieces as data make them extensible by users and writable by a language model, which a one-off drawing function is not. Script order is the natural way to write a long play's dialogue.
**Alternatives:** A new format per set; recipes in Swift; `y` counting down in recipes too (every height negative); per-actor clocks with waits for dialogue; one timeless vehicle look; keeping the 0.1.0 outdoor shot width.
**Consequences:** The 0.1.0 pieces are rewritten as recipes under a pixel-parity gate; the log wall, peaks, drifts and snow stay as built-in parts to keep parity. New poses, the horns, vehicles, inks and the text face each need approval in Lightbox. The reel maker writes the same JSON a person would. The full spec is kept privately with the release plan; its public parts become the generated reference and a guide to recipes.
**Verified:** Not yet: nothing is implemented.

## D-0025 — Recipe details settled while building the engine

Date: 2026-11-29
Status: Implemented
Approval: User-approved (2026-12-05)
Made by: lead

**Decision:** Amendments to D-0024's recipe format. In a recipe, `parts` is an ordered list. The outline ink is `stroke`. Draw order is given by `layer` and `sort` (counted up from the base) or `sortY`. Numbers may be written in standing heights (`"0.45h-14"`). `unless` joins `when`, and both can test the place's time, ground, weather, material and door as well as the piece's traits. A `traced` shape is a fill plus an outline drawn stroke by stroke. Three more shapes from the engine's helpers: `lines`, `mound` and `asterisk`. Frames (sky, ground, printed walls and floors, weather) and the log walls stay engine code; there are no built-in parts. Every recipe is bounded: at most 6 deep, 4,000 shapes drawn and 20,000 shapes visited per piece, counts held to safe ranges, and non-finite numbers refused, so a recipe from outside the app can't crash or stall a frame. `StageRender --samples N` draws N stills per scene, and `scripts/check-parity.sh` compares every bundled and test reel's stills, and the cast sheets, with `Tests/parity/0.1.0.md5`.
**Why:** The 0.1.0 pieces must draw pixel for pixel as before (the chunk 2 gate). That needs exact draw order, ordered parts, the host's figure height for furniture, and the house's stroke-by-stroke build. A JSON object has no order, and `line` was both a shape and a field.
**Alternatives:** A `depth` word only (can't reproduce 0.1.0's order); furniture heights as fixed numbers (wrong for a host with a different figure); built-in parts that call Swift (they would hide drawing in code and give a user recipe a way to run long loops).
**Consequences:** Recipe authors see layer and sort numbers. A friendlier `depth` can be added later as shorthand. The 0.1.0 manifest is a permanent check that old reels never change.
**Verified:** All 32 0.1.0 pieces (props, furniture, scenery, the house) are drawn from recipes. `swift test` gives 74 passed and 0 failed, including tests for hostile recipes. `check-parity.sh` gives 744 of 744 stills identical. HulotDemo stage parity is 11 of 11, the guard has 0 mismatches in 111, and Gate 3 passes. The Debug app build bundles the recipes. An independent review found crash and hang paths for untrusted recipes; they are fixed and tested. On 2026-12-05 the owner played the three bundled reels in the Debug build and found they look as before.

## D-0026 — Walking figures stride with the ground

Date: 2026-12-19
Status: Implemented
Approval: User-approved
Made by: user (the choice); lead (the change)

**Decision:** A walking figure gets the distance it has walked so far in the scene: each walk, the walk to a door or plot, and a builder's moves between work spots. Its stride follows that distance at `sin(dist / (6k)) * 6`, where `k` is the figure's scale, so the foot that is down stops against the ground once a step and never slides back. A preset figure strides only when walking or running, as a cast figure already did. This overrides the part of D-0024 and D-0025 that says `staging/1` reels draw exactly as in 0.1.0: every reel's walking frames change. The parity manifest is captured again; it still checks that nothing else changes.
**Why:** The distance was always 0, so walkers never moved their legs and both feet slid at the full walking speed. Earlier, a walk preview compared the old foot law (`dist / 14`) with a stride matched to the leg, and the owner picked the matched one.
**Alternatives:** Stride only in `staging/2` reels and keep 0.1.0 parity; keep the old `dist / 14` law, under which the planted foot still slides (at its slowest, 25% of walking speed for a grown-up and 46% for a child).
**Consequences:** 408 of the 744 parity stills changed, all of them walking frames, in every bundled and test reel; the cast sheets did not. The planted foot stops only for an instant each step; averaged over a step, it moves at about 36% of walking speed. Standing, bending and action poses draw as before.
**Verified:** The owner picked "After" in the Lightbox deck `walk-stride-2026-12-19` (2026-12-19). `WalkStrideTests.swift` measures the slip: a planted foot's slowest point drops from 100% of walking speed to 0%, with no backward slide, for a grown-up, a child and every preset. `swift test` gives 78 passed and 0 failed. The parity manifest was captured again (744 stills). HulotDemo stage parity is 11 of 11, and the guard has 0 mismatches in 111.

## D-0027 — StageCore reads and draws HouseStyle's `house-recipe/1` drawings

Date: 2026-12-19
Status: Implemented
Approval: User-approved (works, 2026-12-19); reading directly, with no conversion, is the owner's choice (HouseStyle D-0092)
Made by: lead

**Decision:** StageCore gets a strict reader for `house-recipe/1` (`HouseRecipe.swift`), an SVG path parser (`SVGPath.swift`: M L H V C S Q T A Z and their relative forms, arcs by the SVG spec's own endpoint-to-centre method, cut into Béziers of at most 90°), and a drawer (`HouseRecipeDraw.swift`) that works out marks in canvas units and then paints them. The reader refuses an unknown `format`, a missing field, an unknown piece or colour, a path that doesn't parse, a boolean or string where a number goes, and numbers that aren't finite; it accepts extra fields it doesn't use. It bounds what a file can ask for: 2 MB, 500 pieces, 200 steps, 4,000 placed pieces, 20,000 characters a path, numbers and points within 100,000 of 0 (in paths and on the canvas), sizes above 0, strokes at most 100 box units; the arc code also refuses to turn anything non-finite into a segment count. Build steps are drawn in order and a variant step only when its label is asked for. Draw order is render.py's: `hair-back`, then legs and feet, then the rest as added. On a person (`person` or `figure`) the first `head` piece is a plain disc in the house head's skin, painted last, and `face`, `hair`, `hair-back` and `hat` are left out; the house head itself is A2. `marks` takes each piece's transform from a `place` function, so the rig (A3) can move pieces without another drawing path. Nothing in `staging/1` or `recipe/1` changes.
**Why:** HouseStyle's look depends on drawing exactly what its recipes say, in its order; a conversion to `recipe/1` would be a second copy to keep in step.
**Alternatives:** Convert to `recipe/1` (ruled out by the owner); a lenient reader that skips unknown pieces as render.py does (a bad file would then draw wrong without a word).
**Consequences:** 14.5 MB of fixtures in `Tests/house/` (HouseStyle's `export/staged/` catalogue, reference strips and MANIFEST, copied unchanged; their SHA-256s match the manifest). The reference frames are not copied yet (A7). The Ant King is not in the export and is not here.
**Verified:** `swift test`: 90 passed, 0 failed, including `HouseRecipeTests` (parser commands, arcs, flags run together, bad paths, strict loader, transform, colour rules, order, variants, child heads) and the golden test (D-0029). All 245 exported recipes load. An independent review found that a path such as `A1 1 0 0 1 1e200 1e200` crashed the arc code (`Int(NaN)`); the bounds above fix it, and tests cover it. In the Lightbox deck `house-recipes-a1-2026-12-19` (2026-12-19) the owner rated all seven side-by-sides 5 of 5 ("the same"), noting "other than the head" on the two people (the house head is A2).

## D-0028 — Two house looks: the strip's and the frame's

Date: 2026-12-19
Status: Implemented (answered 2026-12-20: see D-0030)
Approval: User-approved (2026-12-20, HouseStyle D-0097)
Made by: lead

**Decision:** `HouseLook` has two presets. `.strip` is what HouseStyle's step strips (render.py) do, and what the golden test checks: a coloured piece touching (within canvas/200, measured on render.py's boxes) a piece from an earlier build step shown in the same colour takes the 72% shade; far parts are not darkened; outlines are 3.2 device pixels. `.frame` is what HouseStyle's frames do (stage_people.py, stage_animals.py): `*-far` parts at 72%, no shading for touching; outlines 2.8 device pixels. Both: `body` and `accent` are `body_colour`, `black` is #222, outlines are the shown colour at 55%, black pieces have none, strokes are at least 4 units, round caps and joins.
**Why:** The contract (HouseStyle `staged/HANDOVER.md`, `FORMAT.md`) lists far parts at 72% and the same-colour shade together, but neither HouseStyle renderer applies both: the strips shade and the frames darken far parts. Matching the strips is how A1 is checked; the frames are what reels will look like.
**Alternatives:** Apply both rules at once as the contract reads (matches neither renderer); only one look.
**Consequences:** HouseStyle should say which is meant for `staging/2` reels. *Answered 2026-12-20:* the owner chose the scene look for reels (HouseStyle D-0097, Lightbox deck `control-compare-2026-12-20`, option B): a 55% outline on coloured pieces and only `*-far` parts at 72%, with no shading for touching. HouseStyle's drawing sheets, and so the reference strips in `Tests/house/`, keep the touch shading. HouseStyle's contract and `FORMAT.md` now say so; D-0030 makes it the default here. This is a rendering rule, not a change to `house-recipe/1`. Which look reels use is settled in A5.
**Verified:** `.strip` by the golden test. `.frame` by unit test only; nothing compares it with HouseStyle's frames yet (A5, A7).

## D-0029 — The golden test for house recipes and its tolerance

Date: 2026-12-19
Status: Implemented
Approval: User-approved (works, 2026-12-19)
Made by: lead

**Decision:** `HouseGoldenTests` draws each of the 230 production recipes into a 440 by 480 panel laid out as render.py lays out its strip's last panel (the ink box over all steps padded 8% at the sides and top and 4% below, fitted and set on its bottom edge, at 2×, with the dashed ground line), and compares it with that panel of the reference PNG. The last step's variant is drawn when the strip ends on one. Each piece is placed with render.py's printed precision (translate, rotate and centre to 0.1, scale to 4 places, the viewBox to 0.1), which the test supplies through `place`. Not compared: the 3-pixel frame, the step number, and on a person the house head's area (from 2.4 head radii above its centre: a brim band 2.6 radii either side down to 0.2 below the centre, and the head and hair 1.8 radii either side down to 1.8 below). A pixel differs when a channel is off by more than 24 (less than the 28 a 72% shade moves the darkest body colour); a drawing passes when at most 0.5% of its ink pixels differ. `HOUSE_GOLDEN_OUT=<folder>` writes each comparison and `report.tsv`.
**Why:** The tolerance was set once, after the printed precision was matched: at slack 24, 207 drawings differ in no pixel and the worst (war-of-the-worlds red-weed, anti-aliasing on thin strokes) in 19 of 24,119 (0.08%). 0.5% leaves room for anti-aliasing between Core Graphics and cairo without letting a misplaced piece through (pieces half a pixel off showed 2–6% before). Slack 16 brought red-weed to 0.46%, too near the line.
**Alternatives:** 2% with a smaller head mask (passed, but would hide small errors); slack 48 (misses a shade on dark colours) or 16 (anti-aliasing nearly fails); comparing whole strips (the key band below each panel is a teaching aid, not the drawing).
**Consequences:** On people, about 4 head radii round the head go unchecked until A2 draws the house head. Only each strip's last panel is compared, so a variant step is checked only where it ends its strip (28 drawings), and the `.frame` look not at all.
**Verified:** 230 of 230 pass; 23 have any differing pixel, the worst 0.08%. No failures to list. The owner's deck ratings (D-0027) agree with the test on the seven drawings shown.

## D-0030 — `staging/2` reels draw house recipes in the scene look

Date: 2026-12-20
Status: Implemented
Approval: User-approved (2026-12-20, HouseStyle D-0097)
Made by: user (the look); lead (the change)

**Decision:** D-0028's `.frame` look is renamed `.scene`, HouseStyle's own word for it. It is the default for `HouseRecipeDraw.marks` and `draw`, and so what `staging/2` will use: coloured pieces outlined at 55%, `*-far` parts at 72%, and no shading for touching. `.strip` stays as it was, for comparing with HouseStyle's drawing sheets. `Tests/house/` takes HouseStyle's rebuilt export: only `FORMAT.md`'s text and `catalogue.json`'s build time changed, and no recipe or reference picture did.
**Why:** The owner chose the scene look for reels (HouseStyle D-0097), which answers D-0028.
**Alternatives:** Keep `.strip` as the default (that is the sheets' look, not the reels'); keep the name `.frame`.
**Consequences:** The golden tests still compare `.strip` with the reference strips. Nothing yet compares `.scene` with HouseStyle's frames; that comes in A5 and A7. The scene outline width (2.8 device pixels, HouseStyle's 1.4 at 2×) is settled in A5.
**Verified:** A unit test shows the default is `.scene`: a near arm touching the body keeps the body colour, where `.strip` shades it. Golden test: 230 of 230 pass, the worst at 0.08%. The fixture SHA-256s match the new MANIFEST.

## D-0031 — The house head in StageCore

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead

**Decision:** `HouseHead` is a line-for-line port of HouseStyle's `front_head.py` (`head_svg`, `head_for_piece`): all 21 tops, the five skins, the moustache, the child head (1.25 times bigger, growing up from the neck), the gaze, the brows, hair and hats in the house black, a fedora's or crown's own colour and a feather in the drawing's colour. It replaces A1's plain disc on every person and is painted last. Its lines are device pixels, as HouseStyle's non-scaling strokes are (`HouseMark.Paint.pen`). `house_head` is now read strictly: the skin and top must be known, the flags must be booleans, the colour a hex value. Its `variants` (an extra's head per variant, HouseStyle D-0063, not yet in FORMAT.md) are merged over the plain head, and the first variant drawn that has one is used. The golden references for the head are made by `scripts/house-head-refs.py`, which runs `front_head.py` from HouseStyle (read only, no bytecode written there) and keeps 32 pictures in `Tests/house/heads/`. The recipes' golden test now counts the head area.
**Why:** Step A2 (`staging/2` people wear the house head only). A direct port keeps the head identical to HouseStyle's, which the golden test can then hold to.
**Alternatives:** Draw the head from HouseStyle's SVG at run time (needs an SVG renderer, a new dependency); keep masking the head in the golden test (leaves it unchecked).
**Consequences:** HouseStyle's strips for Frankenstein's cast were drawn without its heads file: their people wear the default head (skin2, short), not the ones their recipes name. The golden test compares those 12 with the default head (`staleHeads`) and fails once HouseStyle redraws them, so the list must then be emptied. HouseStyle has been told. Resolved 2026-12-20: HouseStyle redrew those 12 with the heads file (its D-0101) and documented `house_head.variants` in FORMAT.md; `Tests/house/` was re-copied (exactly those 12 PNGs, FORMAT.md and MANIFEST.json changed; every SHA-256 matches), `staleHeads` is gone, and all 12 pass (11 with no differing pixel, one with 1). Time-of-day colours for the head come in A5.
**Verified:** Head golden test: 32 of 32 cases, every top and every skin, no differing pixels. Recipe golden test, head included: 230 of 230 pass, the worst at 0.08%; the 12 Frankenstein references fail with the heads their recipes name, as expected. Unit tests for the strict reader, the variant heads and the drawing order. Lightbox deck house-head-a2-2026-12-20: the owner rated all six (Tai, the Princess, a fedora, a feather, a child, a moustache) 5 of 5, "the same".

## D-0032 — The house people rig in StageCore

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead

**Decision:** `HouseRig` poses a house-style person as HouseStyle's scenes do. It ports stage_people.py's `_item_svg` and `hand_point`, stage_draw.py's `split_limb` and walk.py's matched walk.
- **Joints:** arms turn at the shoulder and legs at the hip (the pieces' pivots). Elbows and knees bend at the limb's middle: the limb is cut across its axis there (`HouseMark.clip`) and a round joint covers the seam. Hands and feet ride the forearm and shin.
- **Garments:** a leg garment follows the knee by where it sits (D-0072). The torso leans about the hip while the legs stay planted. `drop` lowers the figure and shortens a long skirt to match.
- **Order:** BACK_FIRST, far limbs first (D-0086). The house head goes over the arms. A held prop goes last, its grip (or a fifth of the way up its height) at the hand. Variant pieces come after the build's, as stage_people.py's `adds + extra`, before that sort.
- **Poses:** `HousePose` holds the eleven poses of `POSES` (standing is no pose). Joints can be changed one at a time, and a pose is strict: an unknown joint or an angle beyond ±360 is an error.
- **Walk:** `HouseRig.walk` gives walk.py's matched-law walk as a pose. The stride is matched to the leg, legs swing ±11.5°, arms ±14° and the body bobs.

The golden references are made by `scripts/house-rig-refs.py`. It runs stage_people.py from a copy of each production's scenes file, as framecheck.py does, and keeps 38 pictures in `Tests/house/rig/`: Jim Hawkins, Strutt and Tai in every pose, two held props, a flip, the Frankenstein villager kneeling in his HAT variant (with its own head) and a changed joint.
**Why:** Step A3, so `staging/2` people move as HouseStyle draws them. A direct port lets the golden test hold the rig to HouseStyle.
**Alternatives:** Keep Staged's own Cast rig for house people (it has no elbows, knees or garments rules); use walk.py's drawing order for walking figures (scenes use BACK_FIRST, and one order keeps a figure from changing as it starts to walk).
**Consequences:**
- A walking figure is drawn in scene order, not walk.py's, which differs slightly in the preview.
- The walk's bob and the elbows aren't in Staged's reel words yet; that is A6.
- `drop` and the flip are in drawing units. A6 decides how a reel places the figure.
- walk.py's matched law plants the foot exactly only at mid-stance; away from it the foot slips by about (1 - cos phase) of the walking speed. Staged keeps that law as it is.
- A pose with a NaN or infinite joint, set by hand past `init(joints:)`, is drawn standing.
**Verified:**
- Rig golden test: 38 of 38 within tolerance, the worst 2 pixels (0.02%) different.
- Unit tests: strict poses; the near foot, measured from the rig's own marks, holds its place at mid-stance and slips by (1 - cos phase) at ±0.6.
- An independent review (Sonnet) found no critical defects; its variant-order, walk-test, clip and non-finite-pose findings are fixed.
- Walk clip against walk.py's preview: about 190 pixels a frame differ outside walk.py's text, mostly video compression. Lightbox deck house-rig-a3-2026-12-20: the owner rated the walk 5 of 5, "the same".

## D-0033 — The house animal rig in StageCore

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead

**Decision:** `HouseAnimalRig` poses a house-style animal as HouseStyle's scenes do. It ports stage_animals.py's `animal_svg` (HouseStyle D-0068) and stage_draw.py's `path_points`, which measures how far a pose must settle.
- **Joints:** four named legs (a bird's near and far) turn at the top and fold at the knee, with the feet riding them. The neck lowers the neck and head. The head nods, and the tail and wings rise. `pitch` tilts the whole animal about its back hips.
- **Worked-out poses:** `graze` lowers the neck until the mouth reaches the grass. `sit` brings the rump down with the front legs upright.
- **Settling and order:** the posed animal settles onto the ground unless the pose says not to (`fly`). It is drawn in `ANIMAL_ORDER`.
- **Poses:** `HouseAnimalPose` holds the ten `ANIMAL_POSES` (stand, walk, run, graze, sniff, alert, sit, lie, peck, fly), with keys changeable one at a time. It is strict: an unknown key, a word other than `reach` or `sit`, or an angle beyond ±360 is an error.
- **Walk:** `HouseAnimalRig.walk` gives walk.py's animal walk as a pose: diagonal pairs (near fore with far hind), the stride matched to the legs, the body bobbing, no settling.

The golden references are made by `scripts/house-animal-refs.py` (as for the people, D-0032) and kept as 42 pictures in `Tests/house/animals/`: Bremen's donkey, hound, cat and rooster in all ten poses, a flip and a changed joint.
**Why:** Step A4, so `staging/2` animals move as HouseStyle draws them.
**Alternatives:** Pose animals with the people rig (they have no shoulders or knees in the same sense); keep Staged's own animals (they don't read house recipes).
**Consequences:** Some poses read oddly on some animals, as in HouseStyle: a donkey's `sit`, a mammal's `peck` or `fly`. A reel can still ask for them. The animal walk uses walk.py's preview law; scenes don't walk, so there is no scene reference for it. Left out of the walk on purpose: walk.py's alternating sign for a second piece of the same leg, and its glide for a figure whose legs reach below the ground (Staged stands it); no house animal has either.
**Verified:** Animal golden test: 42 of 42, no differing pixels. An independent review (Sonnet) found a pose naming only `settle` wasn't settled as in Python, and a JSON number accepted as `settle`; both are fixed and tested, with a NaN guard in the walk and leg sums in the order drawn. Unit tests cover the strict poses, `path_points`, grazing reaching the ground, and the walk's diagonal pairs and bob drawn through the rig.

## D-0034 — House scenes in StageCore

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead

**Decision:** `HouseScene` composes a whole HouseStyle frame as compose.py does. It ports compose.py's `scene_svg`, `resolve_camera` and `surface_y`, and stage_env.py's `background` (treatment B), `room_background` (treatment C, full pattern), `env_colour`, `rain_svg` and `snow_svg`.
- **Frames:** open, street and room, with the bands, paving, pebbles, water, road and kerb.
- **Times:** day, sunset, night, storm, dim and lit. Night and dim darken all but what glows. People darken less and their black lifts to slate. Warm discs sit behind what glows: outdoors after the sky, in a room just behind their light.
- **Weather:** rain and snowfall, with Python's own Mersenne Twister seeded from the scene id, so the bars and flakes fall where HouseStyle's do.
- **Rooms:** plaster, stone, framing, wallpaper and rock walls; boards, flags, carpet and earth floors; openings in the back wall onto a view.
- **Camera:** fixed or fitted to items, never showing bare paper.
- **Items:** drawn with HouseRig and HouseAnimalRig through a new `HouseItemStyle` (skip, solid, lean, tint, head colours, prop tint, a head for one item, and a drawn head kept when there is no house head). Strokes keep HouseStyle's 2 device pixels per unit in a close shot (`HouseLook.sceneFrame`, only for whole frames; `.scene` itself is unchanged).

A scene is read as `house-scene/1`: a production's scene with its drawings named as catalogue paths. `scripts/house-scene-refs.py` writes ten of them with HouseStyle's frames from export/staged into `Tests/house/scenes/`. The ten are Bremen's feast, Frankenstein's storm and hall, the Snow Queen's square and Lapland, Treasure Island's inn, Turk Street's parlour and street at night, and the War of the Worlds' common and heat-ray.

Staged does not print the scene's title in the header band, as HouseStyle's frames do. A reel has its own titles.
**Why:** Step A5, so `staging/2` reels can show HouseStyle's world. `house-scene/1` is the test form until A6 gives reels the words to name catalogue drawings. A6 builds `staging/2` on the same composer.
**Alternatives:** Use Staged's own frames and skies (D-0018) with house colours. They don't match HouseStyle's frames, which the owner approved.
**Consequences:**
- The rain and snow depend on a port of Python's random numbers. A change to how HouseStyle seeds them would need the same change here.
- The scene golden test takes about a minute in a debug build.
- Treatment A and C skies, the placeholder sky, and the rejected night rim (D-0061) are not ported.
- A scene from outside the app is bounded where compose.py trusts its own files: every number within ±100,000, a scale above 0 and up to 100, a camera at least 10 wide, weather density 0.01 to 100, at most 500 items, a frame at most 16,384 pixels a side and 20,000 units tall. An `on` naming a missing item or one without a ground point, an empty `fit`, or a scene where everything stands on something else is an error. An empty rain or snow table is no weather, and a repeated id names the last item, as in Python.
**Verified:** Scene golden test: 10 of 10 frames, the worst with 0.11% of pixels differing. Nearly all of that is the title text. The rest is hairline edges on slanted columns and 99 pixels on a held map in a dim room. CRC-32 and the random numbers (`random`, `uniform`, `choice`) were checked against CPython's values. An independent review (Sonnet) found traps on hostile scene JSON and a stroke rule leaking into `.scene`; both are fixed, with tests that the hostile scenes are refused. Lightbox deck house-world-a5-2026-12-20: the owner rated all six frames (one per production) 5 of 5, "the same".

## D-0035 — House reels: the house words in `staging/2`

Date: 2026-12-20
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (design); implementation-specialist (Sonnet) builds it

**Decision:** A `staging/2` reel whose places have a `frame` is a **house reel**. `StageRunner` opens it with a new `HouseReel` and draws it with A5's `HouseScene`. Every other reel, and all of `staging/1`, takes the path it took before.
- **Places** take HouseScene's world: `frame` (open, street, room), `time` (day, sunset, night, storm, dim, lit), `env`, `room`, `rain`, `snowfall`. A scene may override `time`.
- **Pieces and actors name catalogue drawings:** `"use": "<production>/<source>/<name>"`, from the reel's own `catalogue` folder or the host's list. An item's `x` is the drawing's left edge and `y` its ground line, as in HouseStyle.
- **Actors hold props** by their grip (`holds`, near or far hand). They stand on another drawing's outline, arcs included (`on`, and `start` with `on`).
- **Licences:** a drawing's `licence` is collected and shown with the reel.
- **Actions:** `walk` (the A3/A4 matched walk, facing the way it goes) and `stand` with an optional house `pose`. Other verbs are read by meaning and stand.
- **Frames** are drawn at the player's size (1280 wide, in the frame's own shape, so the player shows exactly HouseStyle's view), with HouseStyle's device-pixel widths scaled to match (`HouseLook.pixelScale`).
- **Checking:** `--check` and the generated reference cover the house words.
- **Not in this step:** the rest of D-0024's `staging/2` (recipe/1 pieces, buildings, script order, balloons, cards) is unchanged by this. Its words, when written in a house reel, are reported as not in this version.
**Why:** Step A6. The words come from HouseStyle's plan, and the shape fits D-0024's place and scene blocks (a place with a `frame`, pieces placed at a position). HouseStyle's converter (A7) can then write a production's scenes almost one to one: per-scene pieces, poses held by `stand`.
**Alternatives:** Build all of D-0024's `staging/2` first (months of work, not this step). Use `house-scene/1` itself as the reel format (no motion, no actors, and not the format D-0024 promises).
**Consequences:** House reels draw on the house path only; mixing a 0.1.0 place with house drawings in one scene isn't offered. The app has no export, so "kept with any export" has nothing to apply to yet. HouseStyle's `status` (approved only in a finished reel) isn't checked yet.
- **Safety:** a reel and its drawings are read only as plain files within their size limits, with symlinks resolved. A drawing must resolve inside its catalogue's `recipes/`, and `use` is three lower-case names. Floods are capped: 500 items a scene, 20,000 across the reel, and 200 problems listed. Every number is bounded, and a scale runs from 0.001 to 100.
- **App:** the sidebar shows each licence under the reel's credit ("Drawings: …").
**Verified:**
- **HouseReelTests (12):**
  - a reel scene draws pixel-identical to HouseScene at full size;
  - the walk moves;
  - a held prop sits at the hand;
  - feet stand on a piece's outline (±3);
  - licences are listed;
  - opening a `staging/1` reel after a house reel leaves nothing behind;
  - outline width scales with the output (2.8 px at scale 1, 1.4 at 0.5);
  - every bad reel in the brief is refused or reported, symlinks and FIFOs included;
  - a 500-scene reel opens in under a second in a debug build.
- **Test reels:** four, one per word (`use`, `holds`, `on`, `licence`), plus the guide's own example (`guide.reel`). Each passes `StageRender --check` and renders.
- **Reference:** `StageRender --reference` is unchanged for `staging/1`.
- **Gate:** passes, with 744 of 744 parity stills identical.
- **Not yet seen:** the licence line in the running app.
- **Reviews:** the implementation was reviewed independently (Sonnet). Its findings (open-time floods, symlinks, the trial render's cost, unchecked fields and weak tests) are fixed.

## D-0036 — The six productions as house reels

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead

**Decision:** The six public-domain productions (Bremen, Frankenstein, the Snow Queen, Treasure Island, Turk Street, the War of the Worlds) are house reels in `Tests/house/productions/`.
- **Source:** the reels are copied unchanged from HouseStyle's export (`export/staged/reels/`), written by its converter `to_reel.py` (HouseStyle D-0102). Their hashes are checked against its MANIFEST.json, and The Ant King is never included.
- **`far`:** house reels now read `far` on a piece or an actor, which HouseStyle's scenes write for distant scenery. In the house treatment it changes nothing (compose's colour rule uses it only in treatment C), so it isn't reported.
- **Tests:** `HouseProductionTests` opens every reel and draws every scene. With `HOUSE_FRAMES` pointing at HouseStyle's `reference/frames`, it also compares every scene at full size with the frame compose.py drew. The 65 frames aren't copied into the repo (about 20 MB); the comparison runs on demand.
**Why:** Step A7: the proof that Staged plays HouseStyle's productions as HouseStyle draws them.
**Alternatives:** Copy the 65 frames into `Tests/house/` so the comparison always runs (20 MB more in a public repo, for a check whose source can be re-exported any time). Keep reporting `far` (15 false alarms in HouseStyle's own reels).
**Consequences:**
- The reels play through `StageRunner` and `StageRender`. They aren't bundled in the app yet: bundling the catalogue and the reels is a release decision.
- The comparison needs HouseStyle's export on disk.
**Verified:**
- All six reels pass `--check` with no problems or fallbacks, and every one of the 65 scenes opens and draws.
- Against HouseStyle's frames, every frame is within 0.12% of pixels. Below the title band (which Staged leaves out, D-0034) the most is 822 pixels in about 8 million, all hairline edge smoothing; the largest clusters were checked by eye.
- The draw order of pieces and actors matches compose's, the parrot on Silver's shoulder included.
- In Lightbox deck house-productions-a7-2026-12-20, the owner rated every production's frames 5 of 5 ("the same"), all 65 frames, HouseStyle's beside Staged's.

## D-0037 — The app bundles the house style

Date: 2026-12-20
Status: Implemented
Approval: User-approved (2026-12-20: "Bundle the public catalogue and the six reels in the app")
Made by: user (to bundle); lead (how)

**Decision:** The app bundles HouseStyle's public catalogue and the six public-domain productions as house reels. The sidebar lists the productions in a new "House style" section, and Help ▸ Credits includes them.
- **Folders:** project.yml copies `Tests/house/catalogue` and `Tests/house/productions` into the app as the folders `catalogue/` and `productions/`. Each reel's `"catalogue": "../catalogue"` resolves inside the app as it does in the repo, and the repo keeps one copy of each.
- **Excluded:** the catalogue is HouseStyle's public export, without The Ant King. `scripts/check-bundled.sh` also checks that the folders are listed and, given the app, that it holds six house reels and the catalogue.
**Why:** The owner asked for it after A7.
**Alternatives:**
- Put the reels at the top of `Resources/`: the parity check renders every reel there, and its 0.1.0 manifest would change.
- Copy the catalogue into `Resources/` (a second 1.5 MB copy to keep in step).
**Consequences:** The app is about 1.6 MB bigger. A new export from HouseStyle updates the app's copy too, through `Tests/house/`.
**Verified:**
- The Debug app built, and the gate passes (parity 744 of 744).
- `check-bundled.sh` passes on the built app.
- All six reels pass `StageRender --check` from inside the app bundle.
- The running Debug app lists 9 reels (1 bundled, 2 examples, 6 house).
- Not seen: playing a house reel from the app's sidebar.

## D-0038 — Plan 9, and the metal wall, plate floor and window sill

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead

**Decision:** Plan 9, HouseStyle's seventh public-domain production, comes in from its export: 47 drawings, their reference strips and its house reel, `Tests/house/productions/plan-9.reel`. It is bundled with the other six (D-0037).
- **Its rooms:** they use three new words, ported from stage_env.py's `room_background` as HouseStyle wrote them:
  - the **metal** wall (#c3c8cf; HouseStyle D-0106): upright seams every 120, a 12-high rail at the wall line less 190, rivets every 40 on it;
  - the **plate** floor (#aab0b8; D-0106): every row at the floor gaps, with joints every 220 + 40 per row, out of step row to row;
  - a **sill** on a wall opening (D-0108): the window stops at its sill above the floor.
- **Checks:** `check-bundled.sh` now expects as many house reels in the app as `Tests/house/productions/` holds.
**Why:** The owner's go-ahead, to close HouseStyle's B4 chain (script, breakdown, production, reel).
**Alternatives:** None considered: the words are HouseStyle's, and a port has to match them.
**Consequences:** The bundled app now carries seven house reels. Like the rest of the scene port, the new words are only drawn in the full room pattern (treatment C).
**Verified:**
- Plan 9's reel passes `--check`, and its 9 frames match HouseStyle's to within 0.07%: the scene title, and hairline edges.
- The golden test passes for all 277 drawings. Plan 9's Officer Kelton is the highest at 0.38%, where only the dashed ground line's dashes start in a different place.
- All seven reels play, 74 scenes in all.
- The gate passes.
- `check-bundled.sh` passes on the built Debug app.
- In Lightbox deck plan-9-staged-2026-12-20, the owner rated Plan 9's frames 5 of 5 ("the same").

## D-0039 — StageRender draws a house reel at a given width and scene time

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk X1s)

**Decision:** `StageRender <reel> <outdir>` takes two optional flags.
- `--width W` (a whole number, 1 to 8192): each still of a **house reel** is W pixels wide, at the frame's own aspect. It goes through `StageRunner.image(…, width:)`, a new optional parameter (nil keeps the player's 1280), to `HouseReel.image(scene:t:width:)`, whose default is unchanged. `HouseReel.image` still caps a still at about 8 million pixels; a 3600-wide Plan 9 frame is under it.
- `--t S` (seconds, 0 or more): every still at scene time S, in place of the middle of its scene (at least 0.5 s).
- `--t` with `--samples`, `--width` on a reel that isn't a house reel (`HouseReel.peekIsHouseReel`, the test `open` uses), or a bad value exit 2 with a one-line message, like `--clock` and `--samples`. The usage line names both flags.
**Why:** HouseStyle's whole-chain check (its chunk X1) must compare Staged's pictures with HouseStyle's reference frames, which are 3600 px wide and drawn at scene time 0, with D-0029's measure at the same size. Without the flags it had to run `testEveryFrameAgainstHouseStyle` on a temporary copy of StageCore.
**Alternatives:** A `--native` flag that draws at the frame's own size (less general; X1 knows the frames' width). Compare downscaled stills with a looser limit (X1 measured 0.45% to 0.51% against the 0.5% limit; not D-0029's measure).
**Consequences:**
- The flags only reach house reels; a staging/1 reel is refused `--width` rather than silently ignoring it. `StageRunner.image`'s new parameter is ignored for staging/1 reels.
- `--width` works with `--samples`; `--t` does not, since the samples choose their own times.
- Plan 9's scenes stand still today, so `--t` changes nothing in its pictures until house reels move (chunk M1).
**Verified:** `RenderSizeTests`: Plan 9's first and last scenes at width 3600 and t 0 come out at the frame's own size and within D-0029's limit of `houseFrame(scene:t:0)` drawn directly; on the walking test reel `use`, t reaches the picture; without a width, a house still is byte-identical to before and 1280 wide, and a staging/1 reel ignores the width. `StageRender` on Plan 9 with `--width 3600 --t 0` wrote nine 3600-wide stills; without the flags, all 74 stills of the seven house reels are byte-identical to the build before the change; `check-parity.sh` 744 of 744.
**Works (2026-12-21, DOC1):** HouseStyle's whole-chain check draws with `--width 3600 --t 0` in its StageRender stages and passed at FX1; DOC1 drew the worked example's stills with `--t 5` and a 1280-wide cover with `--width 1280`.

## D-0040 — House reels play poses over time, sit, take and give (FORMAT-2 §4.1, §4.4)

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead (Staged Coding, chunk M1), with the Staged PM's ruling on seats; engine by implementation-specialist (Sonnet)

**Decision:** House reels are the first part of `staging/2` §4 that Staged plays. `HouseReel` keeps each actor's pose over time and adds three verbs, with new action keys `on` and `what`, and `to` naming an actor for `give`.
- **Poses hold and ease.** An actor keeps its pose until an action gives another. A change eases over `poseEase` = 0.4 s (§4.1's stand-up time), with smoothstep, joint by joint (`HousePose.blend`). Two exceptions:
  - A pose in effect at scene time 0, before the actor has moved, is there at once. This is what keeps every existing still and frame unchanged.
  - Animals change pose at once (`HouseAnimalPose` has no blend).
- **Verbs and the held pose.**
  - `stand` with no pose stands upright.
  - `use`, `eat`, `fight`, `build` and `wag` change the pose only if they give one. Before, they returned to standing when their action ended.
  - A walk that starts from a pose first stands up in place: 0.4 s, or at most half the action, as part of its `seconds`. It then eases out of its last stride into the next pose.
  - A walk straight after a walk keeps its stride.
- **sit.**
  - **No `on`, or `ground`:** the house `sit` pose (or the action's `pose`) where the actor stands. No seated-on-the-ground pose exists yet.
  - **`on` a piece:** the actor walks to it, turns to face as the piece does (`flip`, or the action's `facing`), and sits.
  - **Seat spot (the PM's ruling, 2026-12-20).** The seat spot follows HouseStyle's accepted frames, not the outline top. The sitter stands on the seat piece's ground line, hips (the middle of the leg pivots) over the middle of its drawing, and the sit pose's drop sets the height.
  - **What is a seat.** A seat is an `interiors` drawing, or a `prop` that is not under `cast`, `settings` or `animals`. That is a stand-in until recipes can mark a seat (a HouseStyle request: a `seat` point in `house-recipe/1`).
  - **One sitter per seat.** A second sitter sits on the ground in front of the seat (25 units nearer), and a note says so.
  - **Staying seated.** A seated actor stays seated through actions that give no pose. `stand`, a posed action or a move stands them up.
- **take `what`** (a seat-like piece with no `variant`, held by no one, into an empty hand).
  - Beyond `takeReach` = 60 units (hip to the piece's middle), the actor first walks to it. A seated actor doesn't walk, so out of reach it is a problem.
  - The reach lasts the last `reachSeconds` = 1 s, blended in with weight sin π·u. Its pose is solved (`solveReach`), so that the near hand lands on the prop's grip where it lies.
    - The solver is a coarse-to-fine grid over lean (up to `reachLeanMax` = 70°), arm, elbow and a crouch toward the named `kneel` legs.
    - A seated actor gets no crouch.
  - At the reach's midpoint the piece is hidden (its build pieces skipped, so layout and camera don't change) and the actor `holds` it, drawn at the hand by its grip through every later pose and walk. The hand is on the grip, so the prop doesn't jump.
- **give `"to": "<actor>"`.**
  - Both reach, giver and receiver, to a hand-off point between them: x midway between their hips, at the giver's hand height with the arm at 70°. The receiver turns to face the giver for it.
  - At the midpoint the held prop passes from hand to hand if their hips are within `giveReach` = 80 units (ground within 30) and the receiver's hand is empty. A receiver who is walking then makes it a gesture, with a problem.
  - Otherwise it stays a gesture and `--check` reports "too far to give", "has nothing to give" or "<x>'s hand is full".
- **Without `what` or `to`.** A take or give with no `what` or `to` is the reach alone (Plan 9's skeleton).
- **Order.** Seats, takes and gives are settled between actors in time order. Ties go by actor name, then action order.
- **`--check` problems:**
  - an unknown piece or actor;
  - a seat that isn't one;
  - a thing that can't be picked up;
  - a take of something held by another;
  - a full hand;
  - give to self;
  - too far to take while seated;
  - "on is for sit" and "what is for take";
  - an animal that takes or gives.
- **`--check` notes.** Notes are a new kind of line, neither problems nor fallbacks. Each is printed on its own line after the fallbacks and before the summary, whose wording is unchanged.
  - `note: scene <id> actor <name> action <n>: the walk passes through <piece> (<use>) on the same ground line`. This is when a person's walk takes their middle from one side of a seat-like piece on the same layer, within `onLine` = 8 units of the walk's ground line, to the other.
  - `note: … seat <id> is taken by <other>; sits on the ground in front of it`.
  - `note: … can only reach within <d> units of <id>`, when a solved reach misses by more than 15.
  - `note: … <id> is drawn at <name>'s size once held (piece scale X, actor scale Y)`.
- **Cost.** Reach solves are cached per reel and capped at `maxReachSolves` = 500. Past the cap the reach goes straight out (arm 80°, elbow 10°), and one problem says so. A reel of 5000 takes and gives opens in under a second (debug build).
- **The reference** (`StageRender --reference`) describes all of the above, its numbers taken from the constants.

**Why:** The board's chunk M1. The reach is solved, and both people reach in a give, because the owner rejected the first clips: the prop "zooms up to the hand (and changes size)", and it "appears in her other hand" (deck `m1-motion-2026-12-20`). HouseStyle's skeleton (D-0115 there) now writes Plan 9's actions as Staged verbs, and house reels played only walks. The spec (D-0024, owner-approved) already defines `on`, `what` and give's `to`, so no new keys were invented. Notes, rather than problems, keep HouseStyle's placeholder skeletons passing its chain check.

**Alternatives:**
- **Seat height from the outline top, as the brief first said.** Measured over every sitter in the seven bundled reels, the outline top under the hip is the back or an arm for armchairs (+32), settees (+54 to 58), the bed (+25) and the Ruler's seat (+117). Only plain chairs and benches came within about 10. HouseStyle's frames place sitters by ground line instead.
- **Wait for a `seat` point from HouseStyle.** The PM chose not to wait.
- **A fixed reach with the prop moving to the hand**, as the brief first said. The owner rejected it.
- **A lean limit of 40°.** The hand then stopped about 13 units short of a prop on the floor.
- **Ease animals too.** Out of scope; it needs an animal pose blend.
- **Keep the old rule** (a pose only during its action). It pops to standing between actions, and the spec says a waiting actor holds its last pose.

**Consequences:**
- Reels whose actors have more than one action look different between actions: poses hold and ease. No bundled house reel has such an actor, and all 74 stills are unchanged.
- Limits, all in `BACKLOG.md`:
  - `carry` and `put` (§4.4) aren't played;
  - a held prop is drawn at the actor's scale, not the piece's (noted by `--check`);
  - a near arm drawn under a coat stays under it while it moves (the rig's draw order, older than M1; chunk R1);
  - a picked-up piece can still be sat on, and a later walk through its old place is still noted;
  - the matched walk lets the planted foot creep forward (D-0026's law, for M2);
  - no seated-on-the-ground pose;
  - seats are found by category until recipes can mark one.

**Verified:**
- Engine:
  - `HouseMotionTests` (19 tests): feet in each stance, a held prop at the hand (within 0.1 units), actors ending where told, seats (y equal to the seat's ground line, hips over its middle) on a chair, the armchair and the settee, the ease, the stand-up, a short walk from a pose, give and its problems, the crossing note, Plan 9's skeleton, and single stands unchanged in all seven productions. Also: hands on the grip for a take from the floor, a table and a chair (within 6 units), the two hands meeting in a give (within 10), the reach cache not crossing casts, and open time for 5000 takes and gives and for 2500 gives passed back and forth (under 5 s; measured 0.9 s and 0.08 s in a debug build).
  - The feet, held-prop, end-where-told, seat, ease, stand-up, crossing, short-walk, take-reach (at a 40° lean), give-hands-meet and reach-cache tests were each shown failing once on a deliberate break, then restored.
- Pictures and checks:
  - All 74 stills of the seven house reels are byte-identical to the c7a571c build.
  - `testEveryFrameAgainstHouseStyle` (with `HOUSE_FRAMES`) passes, and `check-parity.sh` gives 744 of 744.
  - `StageRender --check` on Plan 9's skeleton: `ok: 52 scene(s), no problems, 0 fallback(s)`, with 12 notes.
- `scripts/gate.sh`: 138 passed, 0 failed, then parity, examples and the Debug build: `gate: PASS`. An independent review (Sonnet, read-only) twice; its findings were fixed.
- In use: the owner watched the clips in Lightbox (decks `m1-motion-2026-12-20` and `m1-motion-2-2026-12-20`, 2026-12-20).
  - Accepted at once: walk, enter, sit on a chair, the armchair and settee, and Plan 9's sit on nothing.
  - Rejected, fixed, then accepted: take, give and the pose ease. The ease was shown again with people whose arms are drawn over their coats; Tai's arm under his coat is the rig's draw order, now chunk R1.

## D-0041 — The house stock's reel is bundled as the eighth house reel

Date: 2026-12-20
Status: Implemented; the shelf and the reel list are now set by D-0048, which keeps the stock reel on the shelf as a showcase on the owner's answer (2026-12-21)
Approval: Agent-selected, not user-approved
Made by: lead (Staged Coding, chunk St-B)

**Decision:** The bundle in `Tests/house/` is re-copied from HouseStyle's export by D-0036's convention (files unchanged, `reels/` to `productions/`, the export's `MANIFEST.json` with them, the reference frames left out). It now holds HouseStyle's house stock (HouseStyle D-0116): 23 story-free drawings with no licence, their reference strips, and `productions/stock.reel`, titled "House stock" as the export gives it, with three scenes (road, waterside, room).
- The stock reel is bundled with the seven productions (D-0037), so the app lists it among the house reels.
- The tests that count the bundle now expect eight house reels with 77 scenes, 300 production drawings, and 315 recipe files.
**Why:** The stock shows people the ordinary things a reel can use (the owner's aim for the catalogue, chunk G3), and HouseStyle's whole-chain check needs Staged's bundle to match the export.
**Alternatives:** Bundle the stock drawings but leave the reel out, so the app's list doesn't change. Not chosen: the brief asked for the reel to appear, and nothing else would show the stock yet.
**Consequences:**
- The app shows a reel that is a sampler, not a story. Its credit, copied unchanged, reads "HouseStyle's sample production of House stock, from the public-domain story", which says there is a story; that is HouseStyle's text to change.
- Two stock pieces carry `far`, a key Staged doesn't read (the export's REPORT.md says so); it is kept and ignored, as in other productions.
**Verified:**
- All 626 bundled files the export lists match its `MANIFEST.json`; the 77 absent entries are the reference frames.
- No played file of an existing production changed; the catalogue's seven existing productions are unchanged.
- The seven existing reels' 74 stills are byte-identical to the build before the change; `check-parity.sh` 744 of 744.
- `StageRender --check` on the stock reel: no problems. Its three scenes draw, and at width 3600 and t 0 they differ from HouseStyle's reference frames by 0.021% to 0.026% of pixels (a scratch PIL compare, not D-0029's Swift measure).
- The gate passes; the built Debug app holds eight house reels (`check-bundled.sh` on the app).
- Not seen: the stock reel playing in the app.

## D-0042 — Reel packs (`reel-pack/1`) and the on-device catalogue (F1)

Date: 2026-12-20
Status: Proposed (engine and CLI built in P2, D-0043; the app's shelf and catalogue browser come in G1 and G3)
Approval: User-approved (2026-12-20): the owner's "approve F1 as written"
Made by: user, on the Staged PM's design (`FORMAT-2.md` §13 in the HouseStyle staged folder, the spec of record)

**Decision:** A reel arrives as one `.stagedreel` package, as `FORMAT-2.md` §13 sets out:
- **The file (§13.1):** `pack.json` (`reel-pack/1`: `id`, `version`, `title`, `credit`, `licence`, `needs`, and one to four `lengths` in the order trailer, summary, abridged, full, the first the default, each with its reel, seconds and `spoilers`); one `staging/2` house reel per length, each with `"catalogue": "../catalogue"`; `catalogue/` holding every drawing the reels use; `cover.png`, 1280 wide; `MANIFEST.json`, the SHA-256 of every other file.
- **Stock and specific (§13.2):** each drawing is `"share": "stock"` (story-free, no licence, id under `stock/` or `house/`) or `"specific"` (the production's own, id under the pack's id, may be licensed). No `share` means specific.
- **The on-device catalogue (§13.3):** installed packs live in `Packs/<id>/` in Staged's Application Support folder; `Catalogue/` is the union of the stock drawings of every installed pack and the app's own. Specific drawings never join it. One drawing per stock id: the same id with the same SHA-256 is shared, a different SHA-256 refuses the import. A pack's reel resolves in its own `catalogue/` first, then `Catalogue/`; a reel the owner made, in `Catalogue/` only.
- **Install, update, remove (§13.4):** install checks in a temporary folder and moves in one step; a higher `version` replaces, the same or lower is "already installed"; remove keeps stock drawings another pack or a saved reel uses. Bundled packs are read in place through the same code and can't be removed.
- **Checks (§13.5), on every pack, bundled or added:** plain files only, no symlinks, every path inside the pack; 200 MB, 5,000 files and D-0035's limits; the manifest matches; every reel passes `--check` with no problems; a trailer has `"spoilers": false`; every drawing a reel uses is in the pack; stock carries no licence. `StageRender --check <pack>` runs them.
- **Download lists (§13.6)** are P4: an org-signed official list on the org's GitHub releases, other sources shown as not from Big Shame Software, every download checked by hash and then as any pack, nothing fetched until a list is opened.
**Why:** The owner wants Staged to ship with some reels and take more, each one adding its ordinary drawings to what people can make with, while a production's own cast and objects stay with it (PM log, 2026-12-20). Only Plan 9 ships in the app; trailers are always spoiler-free.
**Alternatives:** Loose reels sharing one catalogue folder (no unit to install or remove, no place for lengths or a licence); every drawing joining the catalogue (would publish story-specific and licensed drawings as stock). Both set aside in `PLAN-REEL-PACKS.md`.
**Consequences:** A stock drawing never changes under a reel that uses it; a changed drawing needs a new id. A pack is data only, never verbs or frames. Exporting the owner's own reels as packs, and paid or private packs, are not in `reel-pack/1`.
**Verified:** The owner approved the design as written (2026-12-20). What P2 built against it is recorded in D-0043.

## D-0043 — The pack store's API, the pack checks and the CLI flags (P2)

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk P2); `ReelPack.swift` and `PackStore.swift` built by implementation-specialist (Sonnet), reviewed by the lead and an independent reviewer (Sonnet)

**Decision:** D-0042 (FORMAT-2 §13) is built as engine and command line, with no app UI and no network code.
- **`ReelPack.check(pack, limits:, installedStock:)`** is the one checks function (§13.5), used by `--check`, install and bundled packs. In order: a walk by `lstat` that never follows a link (only folders and plain files; names of ASCII letters, digits, `.`, `-`, `_`, not starting with a dot; `.DS_Store` ignored everywhere; 5,000 files and folders together, and 200 MB), stopping there on any problem; `pack.json`; `MANIFEST.json`; the catalogue; each length's reel; the cover. It returns every problem (once each, at most 200), notes, the pack's info and its drawings.
- **`PackStore(root:, bundled:)`**: `<root>/Packs/<id>/`, `<root>/Catalogue/` (`recipes/` plus an index `catalogue.json`, format `staged-catalogue/1`: id, SHA-256, the packs that hold it), `<root>/.work/` for temporaries, and `<root>/.lock` (`flock`). `install`, `remove(id, savedReelUses:)`, `list`, `catalogue`, `resolve(use, pack:)`, and `applicationSupportRoot()` (`Application Support/Staged`, for the app later; nothing calls it yet).
- **Install** copies the pack into `.work/` without following links (each folder and file opened with `O_NOFOLLOW` and read through its descriptor), checks the copy, refuses a `Packs/<id>` that is there but isn't a readable pack, then builds a new `Catalogue/` beside the old one and swaps it in (`renamex_np` with `RENAME_SWAP`), and then moves the pack in with one rename (a swap for an update). The catalogue goes first, so a crash in between leaves only extra stock; if the pack's move fails, the old catalogue is swapped back. An update never drops stock (an older version's stock that the new one no longer lists stays until the next remove clears it).
- **Remove** renames `Packs/<id>` into `.work/` in one step, then rebuilds the catalogue without every stock drawing no remaining pack (installed or bundled) holds and no saved reel uses. If the rebuild fails, the pack is put back.
- **A missing or unreadable index** is rebuilt when the store opens, from the stock of the installed and bundled packs.
- **Bundled packs** are checked and merged where they are when the store opens, by the same check and merge code; a refused one is listed in `bundledProblems` and not offered. An installed copy with a higher version shadows a bundled one; a bundled pack can't be removed.
- **CLI** (StageRender): `--check <pack> [--root <folder>]` (a folder is taken as a pack; with `--root`, stock clashes against that store are checked too, reading its index without writing anything); `--pack-install <pack> --root <folder>`, `--pack-remove <id> --root <folder>`, `--pack-list --root <folder>`. There is no default root, and only `--pack-install` makes a store where there is none. Exit 0 for ok, 1 for a refusal or a not-ok check, 2 for bad arguments.
- **What §13 left open, chosen here:**
  - `MANIFEST.json` is `{"format": "reel-pack-manifest/1", "files": {"<path>": "<sha256>"}}`, listing every file but itself.
  - The pack's `catalogue/catalogue.json` is HouseStyle's `house-catalogue/1` with `share` on each drawing.
  - A specific drawing's id must be under `<pack id>/`, and a stock one under `stock/` or `house/` (§13.2's wording, made a check). The pack ids `stock` and `house` are reserved.
  - Each length's reel must be exactly `reels/<length>.reel` (§13.1), and its `catalogue` exactly `"../catalogue"`, so a reel always draws from the pack's own `catalogue/` (an independent review found that a reel elsewhere could point `../catalogue` at another folder). `cover.png` must be a PNG 1280 wide, within 5 MB. `pack.json`'s unknown fields are problems, as in reels.
  - A stock drawing is licensed if its recipe or its catalogue entry has a licence.
  - A stock clash needs a store to compare with, so `--check` alone can't find one; `--check --root` and install can.
  - "A reel the owner saved" is given to `remove` by its caller as `savedReelUses`; the CLI gives none, as there is no reel maker yet.
  - `needs` is checked for its form only; nothing compares it with Staged's version yet (G1).
  - `resolve` is a store function; the player is unchanged, since a checked pack holds every drawing its reels use.
**Why:** P2's brief and §13. One checks function and one merge path keep bundled and added packs alike (§13.4). Building in `.work/` on the root's own volume makes each move a single rename, and building the whole catalogue beside the old one makes its change one swap.
**Alternatives:** Moving stock drawings into `Catalogue/` one file at a time (not atomic). Keeping no index and hashing `Catalogue/` on every install (slower; the index also says which packs hold each drawing). Reference-counting saved reels inside the store (there are no saved reels yet).
**Consequences:**
- Every install copies `Catalogue/` once (an APFS clone, so cheap at today's sizes).
- An `.work/` left by a crash is cleared the next time the store opens.
- The fixtures in `Tests/packs/` are made by `scripts/make-pack-fixtures.py` (never by hand). Plan 9's reel uses no stock, so the script places two house stock drawings (a television and a saloon car) in its scenes, and also builds a second good pack, `house-stock`, for the shared-stock tests. The stock-clash fixture is a version 2 of Plan 9, so it is offered as an update.
- HouseStyle's P1 writes packs to this layout; the manifest format above is its contract.
**Verified:** see the P2 hand-back in the tracker: `ReelPackTests`; the CLI on every fixture; an install, list and remove round trip; the gate; existing stills byte-identical.
**Works (2026-12-21, DOC1):** the pack store is in daily use: P1's chain installs Plan 9's pack in its pack stage, the app's library adds and removes packs through it, and DOC1 built a reel file by hand from the guide, then ran `--check`, `--pack-install`, `--pack-list` and `--pack-remove` on a temporary store: `ok: pack heron-high-road version 1, 1 length(s), 10 drawing(s)`, installed, listed, and removed with its 10 stock drawings dropped.

## D-0044 — The Catalogue window and its read-only view of the pack store (G3)

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead (Staged Coding, chunk G3), reviewed by independent-reviewer (Sonnet); `stockByPack` on the PM's ruling (option A)

**Decision:** Window ▸ Catalogue (⇧⌘C) shows what a reel can be made from, read only.
- **Three sections.** *House stock*: the bundled catalogue's `stock` production, one group per kind (settings, interiors, animals). *From reels*: the stock drawings in the on-device `Catalogue/`, one group per pack that holds them; a drawing two packs share is listed under both. *The house productions*: each bundled production's drawings by kind, as examples of the house style.
- **Stock or example, in words and a symbol.** Stock groups carry a tick and "use these in any reel you make"; production groups an eye and "Examples of the house style"; the inspector says "Stock: you can use it in a reel." or "Example only: drawn for <production>." Only stock drawings get **Copy ID**, since a reel you make resolves in `Catalogue/` only (FORMAT-2 §13.3). The chosen tile has a thicker outline as well as the accent colour.
- **No specific drawing.** From reels lists only ids of the form `stock/<kind>/<name>` or `house/<kind>/<name>` (`CatalogueBrowser.isStockID`), even if the store's index ever held another.
- **The store, read only.** New `PackStore.stockByPack(root:)`: public, static, read-only like `installedStock(root:)`; it reads `Catalogue/catalogue.json` (its `packs` field) and each `Packs/<id>/pack.json` for the title, and creates, locks and writes nothing. The app never constructs a `PackStore`, so opening the Catalogue makes no store. P2's existing behaviour is unchanged.
- **Data source in StageCore** (`CatalogueBrowser.swift`), so `swift test` covers it; the window is SwiftUI hosted in an `NSWindow` (as Help and About are), with the search field in the toolbar. The list is read again each time the window is shown.
- **Thumbnails** are drawn by `HouseRecipeDraw` (strip look) on the house paper, one at a time off the main thread, into an `NSCache` of 64 MB with each image's byte cost; a tile that scrolls away cancels its queued job.
- **The 15 house examples** (`recipes/examples/`) are left out (PM, 2026-12-20): two are people, and D-0105 rules out stock figures of people. BACKLOG `catalogue-house-examples`.
- **Debug only:** `--catalogue` opens the window at launch; `--catalogue-root`, `--catalogue-group`, `--catalogue-search` and `--catalogue-select` set it up for screenshots.
**Why:** The owner: "the catalogue needs to ship with Staged so people know what they can make". The owner's rules: only stock is for making with; a pack's specific drawings stay in the pack; never a meaning by colour alone.
**Alternatives:** The app parsing the store's index itself (copies the format into the app); constructing a `PackStore` (it creates folders: not read only); a SwiftUI `Window` scene (it did not open reliably from a launch argument, so screenshots could not be scripted); showing productions' drawings with Copy ID (would suggest they can be used).
**Consequences:** G1 and P4 add and remove packs; the window shows their stock when it is next shown. Bundled packs (P3) appear under their id until they have a title in the store. ⇧⌘C is also the usual Show Colors shortcut in apps with a Format menu; Staged has none.
**Verified:** `CatalogueBrowserTests` (11) pass, among them a temporary store with P2's fixture packs (Plan 9's 2 stock drawings under Plan 9, its 21 specific never shown) and a store listing that is byte-identical after reading; with the id guard removed, the specific-drawing test fails. The owner accepted all five screenshots of the Debug window in Lightbox deck `g3-catalogue-2026-12-20` (overview, a chosen drawing, a search, no reels added, the productions as examples), with no notes. The gate passes (178 tests, parity 744 of 744) and the house reels' 77 stills are byte-identical to `0399055`'s build.


## D-0045 — The reel library: the app opens on a shelf of reels (G1)

Date: 2026-12-20
Status: Implemented
Approval: User-approved (works, 2026-12-20)
Made by: lead (Staged Coding, chunk G1); data source by implementation-engineer (Haiku); reviewed by independent-reviewer (Sonnet). The layout is the owner's pick (Lightbox deck `g1-shelf-mockups-2026-12-20`, option C, sidebar and grid).

**Decision:** The app's one window opens on a library of reels, like a books app, and the player is reached from it.
- **The shelf.** A sidebar of three collections with counts (All Reels, Added, Comes with Staged) and a grid of covers, each with its title and its lengths in words ("Trailer · Summary"), plus a search by title. Added reels come first, then bundled ones, each sorted by title.
- **What is on it.** Added: every installed pack under the store's `Packs/<id>/` (Application Support), read from its `pack.json` without constructing `PackStore`, which creates folders. Bundled: the app's own reels in `Resources/` and the eight house reels, shown beside packs until P3 turns the bundled ones into packs. A bundled reel's only length is shown as "Full".
- **Covers.** An added pack's `cover.png`, read downsampled to the tile (Image I/O thumbnail). A bundled reel has none, so its first scene at t = 0 is drawn by StageCore (`ReelShelf.firstScene`), exactly as the player draws it, without touching the player's open reel, and restoring the engine's logs. It is drawn on the main thread one at a time and kept in Caches under the reel's SHA-256 and the app's build, with an `NSCache` of 48 MB in front.
- **Playing.** Choosing a cover opens the reel's first length in the existing player, from the start, playing. The reel already open in the player (the last one, restored at launch as before, or the one just left) picks up where it was instead, as a book does, so the player's remembered position still means something. The player's drawing, controls and keys (D-0011) are unchanged. While the shelf shows, Space, the arrow keys and the Playback menu do nothing. The window's **Library** button and View ▸ **Show Library** (⇧⌘L) go back, and the reel pauses. The player's own reel list gains an **Added** section, so a pack is remembered as the last reel (`pack:<id>`).
- **Adding.** File ▸ **Add Reel…** (⇧⌘A), a drop on the window, and opening a `.stagedreel` from Finder all go through `PackStore.install`, off the main thread. A refused pack installs nothing and shows each reason in a sentence. An update says "Updated … Version N replaces version M." The same or a lower version says "… is already installed".
- **Removing.** **Remove from Library…** is in a cover's context menu, in the File menu for the focused cover, on ⌘Delete, and as a VoiceOver action. It is offered only for added reels, never for a bundled one. A sheet asks first. Cancel takes Escape, and Remove is destructive with no key, so only a click or a VoiceOver press removes. Shared stock stays, as P2 does it. A reel removed while it is open in the player gives way to the bundled reel.
- **The file type.** `io.github.big-shame-software.staged.reel-pack`, conforming to `com.apple.package`, extension `stagedreel`, declared in `project.yml` with the app as its owner.
- **"Not from Big Shame Software"** (FORMAT-2 §13.6) is a symbol and words under the title. G1 only reads it, from `<store>/origins.json`: `{"format": "staged-origins/1", "outside": {"<pack id>": "<source>"}}`. P4 writes it, and may revise the shape, since nothing writes it yet.
- **Colour-blind safe and keyboard reachable.** The focused cover has a 3-point outline. The arrow keys move it, Return or Space plays, and ⌘Delete asks to remove. Each cover is one VoiceOver element whose value says where it is from, its lengths, and the mark when it applies.
- **Empty state:** "No added reels yet", pointing to File ▸ Add Reel… and the drop, with an **Add Reel…** button (`ContentUnavailableView`, as the Catalogue does).
- **Debug only:** `--library-root`, `--library-show`, `--library-focus`, `--library-add`, `--library-remove`, `--library-ask-remove`, `--library-play`, and `--player` (start on the player; `--selftest` and `--ax-dump` do too).

**Why:** The owner: a GUI "more like a books app where the user selects the reel". The owner picked the sidebar layout from three mockups. Packs are how reels arrive (§13), so the shelf is where they land.

**Alternatives:**
- One grid in two sections (mockup A, the lead's suggestion), or shelves by kind (B): the owner chose C.
- A separate library window beside the player: two windows for one job, and D-0011's keys are tied to one window.
- The SwiftUI confirmation dialog: replaced by an `NSAlert` sheet with explicit keys, so the destructive button never holds Return.
- Drawing bundled covers off the main thread: the engine isn't thread-safe.

**Consequences:**
- Plan 9 shows twice when its fixture pack is added (pack and bundled house reel) until P3 bundles it as a pack.
- G2 adds choosing a length; G1 always plays the first.
- `pack-needs-version` and `pack-player-resolve` stay open (the player still reads a pack reel's own `catalogue/`, which holds every drawing).
- The cover cache in Caches is never pruned (macOS may purge it).

**Verified:**
- `ReelShelfTests` (13) pass. They cover:
  - empty and missing stores, and the bundled order;
  - added before bundled;
  - install, already installed, refused (store byte-identical), update to version 2, and remove, each followed by the shelf;
  - a pack read in place is not listed, and junk folders are skipped;
  - the origins file, and that reads change nothing;
  - `firstScene` identical to `StageRunner`'s first frame for two staging/1 reels and a house reel, with the player's open reel and logs left alone.
- `scripts/gate.sh`: 191 passed, parity 744 of 744, BUILD SUCCEEDED, `gate: PASS`. The 77 house stills are byte-identical to `c539c7b`'s build.
- The owner accepted all four screenshots of the built window in Lightbox deck `g1-library-built-2026-12-20` (the shelf, a refused reel file, the remove question, no added reels), with no notes.
- After the review's fixes: the gate again passes (191 passed, parity 744 of 744, BUILD SUCCEEDED), and the 77 house stills are byte-identical to `c539c7b`'s build. Choosing the reel open last resumed it (The Window at 5.96 s after a relaunch), and another reel started at 0.
- In the Debug app on a temporary store, through the same function the menu calls: Plan 9's fixture added, refused for the spoilers fixture, "already installed" on a second add, played (its 2-scene trailer), and removed (the player fell back to the bundled reel). The owner also pressed Remove in the confirmation by hand, which removed the pack.

## D-0046 — Choosing a length before a reel plays (G2)

Date: 2026-12-21
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk G2); reviewed by independent-reviewer (Sonnet).

**Decision:** A reel on the shelf with more than one length lists its lengths before it plays.
- **The list.** A sheet over the shelf (layout C, D-0045): the reel's cover and title, "Choose a length to watch.", then one row per length in pack order (FORMAT-2 §13.1). Each row shows the length's name, its running time from `seconds` in plain words, and a second line: **Shows the ending** with an eye symbol for a length marked `"spoilers": true`, **No spoilers** with a crossed-out eye otherwise. The words carry the meaning; the symbols only sit beside them.
- **Running time.** Rounded to the second, parts that are 0 left out: "23 s", "1 min 35 s", "5 min", "1 h 2 min 3 s" (`ReelShelf.runningTime`).
- **Default.** The first length (the trailer, when there is one) is picked, so Return or the **Play <length>** button plays it. Escape or **Cancel** closes the list. A double-click plays a row. The cover's context menu also lists each length by name ("Play Summary (shows the ending)").
- **A trailer never shows the ending.** P2 refuses such a pack, and `ReelPack.parsePackJSON` gives no info for one, so a store edited by hand to mark its trailer `spoilers: true` keeps that pack off the shelf. A pack whose any length's reel leaves the pack is also kept off.
- **One length plays at once,** as in G1: a bundled reel ("Full") and a one-length pack.
- **Remembering.** The length played last for each reel is kept in the defaults key `staged.lengths` (item id to length) and is picked when the list next opens, marked **Chosen last time**. The order never changes. A reel never opened starts on its first length. Removing a reel forgets its choice; a remembered length the reel no longer has falls back to the first.
- **Playing.** That length's reel opens in the existing player, unchanged. The window's title reads "<pack title> · <length>" ("Plan 9 from Outer Space · Summary"), from the pack's title, not the reel file's. The player remembers the last length played: the first length keeps G1's key `pack:<id>`, and another length is `pack:<id>#<length>`. Only the first length has a row in the player's own reel list.
- **Debug only:** `--library-length <length>` with `--library-play <id>` plays that length at once.

**Why:** The owner wants reels offered in the lengths they have ("two options, or all four"), with trailers always spoiler-free (2026-12-20). The brief allows remembering if the trailer stays the default for a reel never opened.

**Alternatives:**
- A popover on the cover: harder to reach and test from the keyboard than a sheet with a default button.
- Reordering the list to put the last choice first: the brief requires pack order.
- A row in the player's reel list for every length: changes the player's list; left as BACKLOG `lengths-player-list`.
- Colour on the spoiler rows: not needed, and never alone.

**Consequences:**
- An added reel's row in the player's list now reads "<title> · <first length>".
- A bundled reel's "Full" carries `spoilers: false` internally; it is never shown, since a one-length reel has no list.
- The app side has no automated tests (BACKLOG `lengths-ui-tests`).

**Verified:**
- `ReelLengthsTests` (9): pack order and default on P2's two-length fixture; one-length reels (a pack and a bundled reel) skip the choice; the ending note only on lengths marked `true`; a store edited to mark its trailer `spoilers: true` keeps that pack off the shelf; a length whose reel leaves the pack keeps it off; running times (0, NaN, 23 s, 1 min 35 s, 13 min 3 s, 1 h 2 min 3 s and others); the remembered choice (never opened, remembered, another reel, unknown length, one-length reel, a shrunk reel, forget); play keys; and HouseStyle's real four-length Plan 9 pack, copied into a temporary store (four lengths, 23 s / 5 min 34 s / 7 min 40 s / 13 min 3 s, the trailer default with no note, the source unchanged).
- `scripts/gate.sh`: 205 passed, parity 744 of 744, BUILD SUCCEEDED, `gate: PASS`; the 77 house stills byte-identical to `49dcb51`'s build.
- In the Debug build on temporary stores: the real Plan 9 pack offered all four lengths with the trailer picked and no note on it; the two-length fixture offered two; `--library-length summary` played the summary ("Plan 9 from Outer Space · Summary", 20 scenes, 334 s).
- The owner accepted all four screenshots in Lightbox deck `g2-lengths-2026-12-21` (four lengths, two lengths, the length chosen last time, the player's title), with no notes.

## D-0047 — The player shows house frames at their own shape and the screen's resolution (G2)

Date: 2026-12-21
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk G2), on the PM's brief after the owner's screenshot of a squashed, soft Plan 9 trailer.

**Decision:**
- **The box.** The player's picture box takes the picture's own shape (`img.width / img.height`), the largest that fits the free space, never stretched (`PictureFit.box`). Before a picture exists, or for one with no size, it is 4:3, as before. Staged 1.0's reels are 4:3, so they look exactly as before.
- **The resolution.** A house reel's frames are drawn as wide as the box's pixels: the box width times the window's backing scale, rounded up, at most **2560** (`PictureFit.playerCap`, the PM's condition on B; StageRender's own limit stays 8192), through `StageRunner.image(…, width:)`. A staging/1 reel ignores the width, as it always has. Until the window has laid out, the engine's 1280 is used.
- **Redrawing.** A new width takes effect 0.2 s after the box stops changing, so a live resize scales the last frame instead of drawing one at every size. A change of 8 pixels or less is ignored, so a frame whose height rounds differently can't set off a redraw loop.
- **Threading and memory.** Frames are still drawn one at a time on the main thread, at 12 frames a second, as the player always has: the engine's state (`StageRunner`) isn't thread-safe. Nothing is cached; each frame is let go when the next is drawn. Measured with StageRender on Plan 9, including PNG encoding: about 13 ms a frame at 1280 px, 35 ms at 2600 and 60 ms at 3600, under the 83 ms a frame has. The brief asked for drawing off the main thread; the PM, asked (A: a render queue that owns the engine; B: this), chose B with the width capped at 2560 px, about 35 ms a frame, under half the budget, so the window stays responsive while playing. A is BACKLOG `player-render-queue`, the way to lift the cap.
- `StageRunner.isHouse` (new, public, read only) says whether the open reel is a house reel.

**Why:** The owner saw Plan 9's trailer squashed and soft in the player. The 4:3 box suited only Staged 1.0's reels.

**Alternatives:**
- Letterboxing inside a 4:3 box: wastes the space a wide frame could use.
- Drawing off the main thread (A above): a bigger change to the player's drawing, which G2 must not change.
- Always drawing at 8192, or capping at 4096: too slow for 12 frames a second (60 ms at 3600).

**Consequences:**
- HouseStyle's cut reels (the Plan 9 pack's trailer, summary, abridged and full) have no camera, so their frames really are 4 to 5 times as wide as they are tall (1280 × 245 to 332). They now show as a thin strip with space above and below, where the old box stretched them about four times taller. That is HouseStyle's to fix; reported to the PM.
- A window whose picture is wider than 1280 points on a Retina screen draws at 2560 and is scaled up a little. A slower Mac may still drop frames at 2560.
- StageRender, parity and the house stills are unchanged: the change is in the app's player only.

**Verified:**
- `PictureFitTests` (5): 4:3 inputs give the old box exactly, and no picture gives 4:3; a 1.7:1 frame keeps its shape and fills one side; tall and square; empty inputs; the draw width follows the box and the scale, rounds up, and is capped (2560 for the player, 8192 overall).
- `scripts/gate.sh`: 205 passed, parity 744 of 744, BUILD SUCCEEDED, `gate: PASS`; the 77 house stills byte-identical to `49dcb51`'s build (StageRender is unchanged).
- Window captures at the same 1280 × 800 window and 3 s: The Cabin on the Cliff identical pixel for pixel before and after; the bundled Plan 9 drawn 2042 px wide in a box of its own shape (log `picture: draw house frames 2042 px wide`).
- The owner, in Lightbox deck `g2-picture-2026-12-21`: the bundled Plan 9 **after**; the Cabin **accept** (unchanged); the trailer **neither**, note "the super wide framing is too wide". The PM read that note as the cut reels' camera framing, HouseStyle's HS5, and left Staged as it is.

## D-0048 — The starter set: Plan 9 ships as a bundled pack; the house reels leave the shelf (P3)

Date: 2026-12-21
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged Coding, chunk P3), on the PM's brief and the owner's decision that only Plan 9 ships in the app

**Decision:**
- **What ships.** The app ships one reel pack, HouseStyle's Plan 9 from Outer Space at version 3 (HouseStyle D-0122): four lengths, 25 drawings (1 stock, 24 specific), no licence. It sits unchanged in `Resources/Packs/` and is bundled as the folder `Contents/Resources/Packs`. Every other production comes as an added pack.
- **The bundling script.** `scripts/bundle-packs.py` copies the starter set (its `STARTER` list) from HouseStyle's `export/packs/`, beside the main checkout, into `Resources/Packs/`, or the named packs with `--from` and `--to`. It refuses a pack, and writes nothing, when:
  - it holds a link or another kind of file;
  - `MANIFEST.json` doesn't list every file, or a SHA-256 doesn't match;
  - `pack.json` isn't `reel-pack/1` with `"licence": null`;
  - a JSON key names a licence or a copyright, or a JSON object has the same key twice;
  - any file mentions a licence or rights in its words (pack.json's own `"licence": null` aside);
  - any file names a path in HouseStyle's tools (`emberley/`, `api-test/`, including JSON's `\/` form).

  It checks the copy again before it replaces an older one in a single rename. Whatever happens, no work folder is left and an older copy is put back. A pack name with a path is refused. `--verify` checks what is already bundled, and fails on any other entry in the folder, dot-names included, because the app bundles the folder whole. `check-bundled.sh` runs `--verify`, requires `Resources/Packs` in `project.yml`, and, given the built app, requires an identical copy of each pack there.
- **Read in place.** The shelf lists a bundled pack from its own folder in the app, through the same pack.json reading as an added pack (`ReelShelf.packItem`). It shows the pack's cover, every length (G2's choice) and no Remove, under "Comes with Staged". Adding and removing build `PackStore(root:bundled:)` with the bundled packs. So adding the same or a lower version reports "already installed", with "Staged comes with version N"; removal is refused; and the bundled stock joins the store's catalogue (§13.4). When a pack is both bundled and added, the shelf shows the one with the higher version, the bundled one on a tie.
- **The house productions leave the shelf and the reel list; House stock stays.** The shelf shows `<Resources>/*.reel` (Staged 1.0's three reels), `<Resources>/Packs/*.stagedreel`, and the house reels named in `ReelShelf.showcase` (`ReelShelf.starter`).
  - `ReelShelf.showcase` is `["stock.reel"]`. The owner answered **Yes** to "Should the House stock reel stay on the shelf as a showcase?" (deck `p3-starter-set-2026-12-21`, 2026-12-21, no note), against the lead's recommendation of No.
  - The player's list no longer has the seven productions. Its House style section holds House stock and the bundled Plan 9.
- **Still bundled.** `Tests/house/catalogue` and `Tests/house/productions` stay in the app, because the app still reads `productions/`:
  - the Catalogue window takes each production's title from its reel;
  - Help ▸ Credits credits the house reels, since their drawings are shown.

  Credits also lists each bundled pack's own credit, once. `Tests/house/` is unchanged.

**Why:** The owner decided that only Plan 9 ships in the app and that everything else arrives as a pack (FORMAT-2 §13). The house reels were placeholders for that.

**Alternatives:**
- Keep the house reels in the player's list and take them off the shelf only. Not chosen: the app would still offer them.
- Remove `productions/` from the app. Not chosen: the Catalogue window and Credits read it.
- Check the bundled pack (§13.5) each time the shelf loads. Not chosen: the tests and `check-bundled.sh` check it at build time, and the store checks it again on every add and remove.

**Consequences:**
- A last reel saved as `house:<file>` opens The Cabin on the Cliff at launch, silently. No release listed the house reels (BACKLOG `starter-house-saved-reel`).
- An older added Plan 9 stays in the store unseen (BACKLOG `starter-hidden-older-copy`).
- Once a store exists, the Catalogue window lists the bundled pack's stock again under From reels, titled "plan-9" (BACKLOG `catalogue-bundled-pack-stock`).
- Version 2 was refused before it was bundled: every recipe carried HouseStyle's run path. That is the reason for the tools-path check, and v3 is fixed in HouseStyle.

**Verified:**
- `StarterSetTests` (17):
  - the bundled pack passes `ReelPack.check`, has no licence, is version 3, and is the only pack;
  - its stock matches `Tests/house`'s byte for byte, and no file names the tools;
  - it is read in place, can't be removed, covers version 1, and stays unchanged;
  - the app's shelf lists exactly Plan 9 (four lengths), the three 1.0 reels and House stock; without a showcase, Plan 9 and the three only;
  - the newer copy wins, and a tie goes to the bundled copy;
  - the script copies an unlicensed pack unchanged and refuses a licensed pack, a licensed drawing, a licence named in words, a duplicate key, a tools path, a manifest mismatch and an unlisted file, leaving the earlier copy as it was;
  - `--verify` passes, and fails on a leftover work folder; a path as a pack name is refused.
- `scripts/gate.sh`: 221 passed, 0 failed; parity 744 of 744; BUILD SUCCEEDED; `gate: PASS`. The 77 house stills are byte-identical to `a812d64`'s build.
- The Debug app holds `Contents/Resources/Packs/Plan 9 from Outer Space.stagedreel` (`check-bundled.sh <app>`), and `StageRender --check` on it: `ok: pack plan-9 version 3, 4 length(s), 25 drawing(s) (1 stock, 24 specific), no problems`.
- In the Debug build with an empty library: the shelf shows the four reels, and Plan 9 offers four lengths. The trailer plays, titled "Plan 9 from Outer Space · Trailer". Adding version 1 logs `already installed plan-9 version 3`.
- An independent review (Sonnet, read-only) found no HIGH problems. Its two MEDIUM findings are fixed:
  - the player's list lost the bundled Plan 9 after a newer added copy was removed;
  - a failed copy could leave a work folder in `Resources/Packs`.

  Also fixed from its findings: a looser licence check, an unchecked pack name, an empty destination folder left by a refusal, and an untested tie.
- Not run: the player-list fix after an add and a remove was read, not driven in the app.
- The owner's deck `p3-starter-set-2026-12-21` (2026-12-21), with no notes:
  - the shelf: **accept**;
  - Plan 9's length choice: **accept**;
  - the trailer in the player, framed by HS5's camera: **accept**;
  - keeping House stock on the shelf: **Yes**.

  The shelf shot was taken before House stock was put back; a capture after the change shows it as a fifth reel.

## D-0049 — Text on screen in house reels: balloons, cards, captions and notes; the Courier Prime face (D1)

Date: 2026-12-21
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk D1), with implementation-specialist (Sonnet) building the engine; the owner chose the face

**Decision:**
- **The words.** House reels (`staging/2` with framed places) now read what FORMAT-2 §3.3, §4.6 and §6 define (D-0023, D-0024):
  - `say` and `think` take `text`, `to` (another actor in the scene, whom the speaker turns to face) and `offstage` (`left` or `right`: a voice off that side of the picture, which may name someone who isn't in the scene and has a clock of its own);
  - any other action may carry `say` (a balloon from its start, for the reading time) and `caption` (for that action's length);
  - a scene's `card` (`title`, `lines`, `seconds`, default 4, 0.5 to 60) shows full frame before the scene; the reel's `opening` shows before the first scene's card;
  - a scene's `captions` (`text`, `at`, `seconds`, `sound`) show in a band along the bottom; a `sound` caption is in square brackets and italic;
  - the reel's `notes` may be any JSON value: kept as `HouseReel.reelNotes`, never drawn, never a problem.
- **Timing.** Reading time is `max(2, 1.5 + n/14)` seconds for n characters. A balloon holds at most 140 characters; longer text splits at sentence ends into balloons that follow one another, each for its own reading time (a given `seconds` is shared in proportion), and `--check` notes the split. `say` and `think` sit on M1's per-actor clocks and keep the speaker's pose and seat. A scene's time is its cards' seconds plus its actions' time, and the actions start after the cards. `say`/`think` are read by the house loader itself, so staging/1's verb reading is unchanged.
- **Where balloons go.** Centred over the speaker's head, above it, kept inside the picture (below the paper header band and above the caption band). Balloons that show at once never overlap: a later one moves up, then beside. A long balloon that can't fit above its speaker is re-wrapped wider before it is allowed over the face. An offstage balloon stands 1.6 letters in from its edge, from the top down, with an arrow tail out to the edge (the owner's note). Tails and rings are drawn under every balloon body, so they never cross another balloon's words. When the rules can't all be met, `--check` notes the moment.
- **Look.** Paper `#f6ecd6` fill, plum `#2a1633` outline and letters, flat. Sizes follow the picture's width (a letter is 2.4% of it). Cards: paper, a plum border, the title large and the lines below.
- **The face: Courier Prime** (Regular and Italic), the owner's pick in Lightbox. Licence: SIL Open Font License 1.1, which allows bundling and redistributing the font with any software, including an Unlicense app, as long as the licence goes with it and the font isn't sold on its own. The files sit unchanged in `StageCore/Sources/StageCore/Fonts/` with `OFL.txt`, copied into the package's resources and loaded without installing them on the Mac. If they can't load, the system's monospaced font is used.
- **Limits.** A text makes at most 40 balloons; a caption holds 200 characters, a card's title 60, and a card at most 3 lines of 80. Anything past a limit is reported and left out. The balloon-fit check looks at no more than 2,000 moments in a reel, and says so when it stops.
- **The shelf cover** of a house reel whose first scene has a card shows the scene, not the card (it is drawn at the end of the cards).
- **`--check`** reports empty text, `to` naming someone who isn't in the scene, a bad `offstage`, a card or opening with no title, a caption past the scene's end, text words on the wrong verb, and wrong types. `--reference` documents every word.
- **Not in this chunk:** script order (§3.1, BACKLOG `house-script-order`), the `horns` caption (§11 answer 4, `house-horns-caption`), `rights` (`house-rights-notice`) and a balloon pointing at a window (`house-window-balloon`).

**Why:** The owner decided that reels show dialogue, cards and captions (D-0023), and the spec says how (D-0024). HouseStyle's next chunk (HS6) writes this text into reels from Shooting Script's dialogue and HS2's cut bridges, which ride in `notes`.

**Alternatives:**
- Draw text into the frame (HouseScene). Not chosen: the spec keeps text out of drawings, and the stills HouseStyle compares would change.
- A face with more character (Comic Neue) or a softer one (Nunito). The owner chose the typewriter face.
- Check balloon fit only in `--check`. Not chosen: notes come from the loader, and it costs about 0.06 s on a 50-scene reel with 2,000 lines (measured, release build).

**Consequences:**
- A reel with no text draws exactly as before.
- A scene with text but no camera is a very wide strip, so its balloons crowd (BACKLOG `house-text-no-camera`).
- The app's bundle grows by about 155 KB (two font files and the licence).

**Verified:** `scripts/gate.sh` PASS (272 passed, 0 failed; parity 744 of 744; Debug build). The 77 house stills are byte-identical to `c1fdd58`'s. `--check` on `Tests/house/reels/d1-text.reel` is ok, and `d1-text-problems.reel` gives each named problem. `HouseTextTests` (50 tests) checks reading time, the split, placement and overlap geometry, cards before the scene, caption timing, `notes`, the limits and the check messages. An independent review (Sonnet) found no HIGH issue, and its MEDIUM findings were fixed. The owner chose the face (deck `d1-face-2026-12-21`: **typewriter**) and accepted every look in the Debug player window: thought, two people talking, offstage, title cards and sound caption (deck `d1-text-look-2026-12-21`), The first deck's speech shot was taken after the line had ended (owner: "there's no line showing"). On the re-shot (deck `d1-speech-2026-12-21`) the owner asked for "a little more of an arrow off to the side indicator for off screen text"; offstage balloons now stand 1.6 letters in from their edge with an arrow tail to it, and the owner accepted both the offstage arrow and the speech balloon on the final build (deck `d1-offstage-2026-12-21`). Checked on macOS 27.

## D-0050 — Every part of a balloon stays inside the picture; short pictures scale a balloon down (FX1 b)

Date: 2026-12-21
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk FX1 b), on the PM's brief and the owner's "Yes, fix it"; implementation-specialist (Sonnet) built it

**Decision:**
- **Containment.** Every drawn part of every balloon stays inside the picture, inset by the outline's width: the body, the tail, the rings, and the outline itself. An offstage arrow's tip now stops 0.4 letter in from its edge; the body stays 1.6 letters in, as D-0049 left it after the owner's note. On-head tails are clamped the same way.
- **Short pictures.** A balloon that can't fit in the picture's height at the normal size, even after D-0049's widening, is laid out again at 0.9, 0.8 and 0.7 of the normal letter, down to a minimum of **0.6** (`HouseText.minBalloonScale`). Only that balloon shrinks: its text, padding, line height, tail and rings. If it still can't fit at 0.6, it is placed inside anyway, nothing is clipped, and `--check` notes the moment.
- A balloon that already fits at the normal size and touches no edge is laid out exactly as before.

**Why:** In Plan 9's trailer, scene u5 has no camera, so the picture is a strip about 4.6 times wider than tall. The offstage arrow's tip sat exactly on the right edge, so half its outline was cut off and the arrow ran into the picture's border. FORMAT-2 §3.3 says a balloon stays in the picture.

**Alternatives:**
- Clip balloons to the picture. Not chosen: a cut-off balloon loses words.
- Shrink all text in a short picture. Not chosen: only the balloon that doesn't fit needs it.
- Make the arrow tip touch the edge but draw its outline inside. Not chosen: the point would still meet the border.

**Consequences:**
- In D1's fixture, 29 of 80 stills change, each only within a strip at the left or right edge where an offstage balloon is. On-head-only stills and the cards are byte-identical.
- No existing house still changes (77 of 77), and parity holds.
- Text in a very short picture can be as small as 0.6 of the normal size.

**Verified:** `scripts/gate.sh` PASS (277 passed, 0 failed; parity 744 of 744; Debug build). The 77 house stills are byte-identical to `cfce1cf`'s. `HouseTextTests` (55) checks wide strips, short pictures, the 0.6 floor, the offstage tip 0.4 letter in at each edge, and a 600-layout random sweep in which every part stays inside. `--check` is ok on `d1-text.reel` and on the bundled trailer. In the Debug player window, Plan 9's trailer u5 shows the arrow whole and inside; the owner accepted it (deck `fx1b-balloon-inside-2026-12-21`).

## D-0051 — The house-reel guide's example and the LLM prompt: where they live

Date: 2026-12-21
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk DOC1)

**Decision:**
- The worked example for writing a house reel is `Examples/house/the-heron-on-the-high-road.reel`, in a subfolder of `Examples/`. It names the source's catalogue with `"catalogue": "../../Tests/house/catalogue"`.
- The ready-to-paste prompt for a language model is `docs/LLM-REEL-PROMPT.md`, in the repo and not in the app's Help, because it is copied whole into another program. Help ▸ Make your own reel names it and gives the write, check, fix loop.
- The walk-through, the prompt loop and the reel-file (pack) guide are new sections of the existing Help page **Make your own reel** (and so of `docs/MAKING-A-REEL.md`), not a new page.
**Why:** Every `Examples/*.reel` must match a bundled reel in `Resources/` (`check-examples.sh`), and every reel in `Resources/` is bundled and drawn by the parity check. A house example there would have bundled a new reel into the app and changed the parity count (744), which DOC1 must not do. The subfolder keeps it a plain file for readers. One Help page keeps one source for the guide and its Markdown copy (`build-help.py`).
**Alternatives:** Bundle the example (changes the app and parity). Put it under `docs/`, where people look for text, not reels. A separate Help page for house reels (the page is long, but the reference at its end covers both formats).
**Consequences:** The gate doesn't check the example; it was checked by hand (`StageRender --check`: ok, 3 scenes, no problems, 0 fallbacks). BACKLOG `examples-house-checked` proposes a gate line. The example uses house stock only, its people included (Robin and Kit, HouseStyle D-0125).
**Verified:** `StageRender --check Examples/house/the-heron-on-the-high-road.reel` ok; the same reel with `"catalogue": "catalogue"` beside a copied catalogue ok; a `.stagedreel` built by hand from the guide's pack section passed `--check <pack>` and installed, listed and removed on a temporary store; `scripts/gate.sh` PASS (277 passed, parity 744 of 744, check-examples unchanged and passing); the example plays in the Debug player; the owner accepted the worked example, the Help page and the cold test's reel in deck `doc1-2026-12-21`.

## D-0052 — The Catalogue window lists the stock people under House stock

Date: 2026-12-21
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk DOC1), on the PM's scope

**Decision:** `CatalogueBrowser.load` builds House stock from every source, `cast` included, so the stock people (`stock/cast/robin-the-grown-up`, `stock/cast/kit-the-child`, HouseStyle D-0125) show as a **Cast** group, first, with **Copy ID**. It refines D-0044 (G3), which left stock `cast` out because stock was then read as having no people; D-0044 itself is unchanged.
**Why:** The owner chose to add two invented people to stock (HouseStyle HS8). A reel of your own can use them, so the window that offers drawings for reels must list them.
**Alternatives:** Leave them out of the window and give their IDs only in the guide (people can't find them by looking).
**Consequences:** House stock shows 25 drawings in four groups (Cast, Settings, Interiors, Animals). The productions' sections are unchanged.
**Verified:** `CatalogueBrowserTests` (11 tests, 0 failures), with House stock's groups `["Cast", "Settings", "Interiors", "Animals"]`, 25 drawings, and a Cast group of exactly Robin and Kit; the window itself in the Debug build, where the owner accepted House stock ▸ Cast in deck `doc1-2026-12-21`.

## D-0053 — The near arm is drawn over the body and every garment (HouseStyle D-0126)

Date: 2026-12-21
Status: Implemented
Approval: User-approved (works, 2026-12-21)
Made by: lead (Staged Coding, chunk R1 part b), following HouseStyle D-0126

**Decision:** The house rig draws a person's near arm (`arm-near`, `garment-arm-near`, `hand-near`) after every other piece of the drawing, in their own step order, whatever step drew them. There is no exception for a cape or cloak. Only the house head and a held prop are drawn over them. `HouseRig.backFirst` gives the three parts rank 3 (after the rest at 2), which gives the same order as HouseStyle's `layer_order.layered`; the sheets' `HouseRecipeDraw.rank` does the same as `render.py`. Moving people use the same order, since every frame goes through `HouseRig.marks`.
- With it: `Tests/house/` re-copied from HouseStyle's export by D-0036's convention (50 recipe strips, `catalogue.json`, `MANIFEST.json`); the rig and scene reference pictures (`Tests/house/rig/`, `Tests/house/scenes/`) redrawn by `scripts/house-rig-refs.py` and `scripts/house-scene-refs.py` from HouseStyle's current code; and Plan 9 bundled as HouseStyle's pack version 7.
**Why:** The owner sent back M1's ease clip: "the guy with the cloak's arm moves under the cloak not over". A three-quarter figure's near arm is in front of its body. HouseStyle changed its order (D-0126, its deck `near-arm-2026-12-21`, where the owner also chose the arm over a cape), and Staged must draw what HouseStyle draws.
**Alternatives:** A cape exception (the PM's first choice); the owner chose against it in HouseStyle's deck.
**Consequences:** 58 of the 78 house-reel scenes look different, each one holding a person whose order changed; the other 20 are byte-identical. Staged's own reels and Staged 1.0's stills don't use the house rig, so parity is unchanged. A drawing with no house head (none ships) would get its near arm over its own head.
**Verified:**
- `scripts/gate.sh`: `277 passed, 0 failed`, `check-parity: 744 of 744 stills identical`, `BUILD SUCCEEDED`, `gate: PASS`.
- `testEveryFrameAgainstHouseStyle` against HouseStyle's new reference frames: passed.
- House stills at `--samples 10`, the previous release StageRender against this one: 580 of 780 differ, in exactly HouseStyle's 56 changed frames plus Snow Queen `river` and War of the Worlds `scullery` (one pixel by one level each; HouseStyle's SVG order changed there but its PNG didn't).
- In the Debug player window, deck `r1b-near-arm-2026-12-21` (Tai's ease clip that was sent back in M1, Thomas Quarre sitting and rising, Blind Pew and Ritzberg with capes): the owner accepted all three, no notes.

## D-0054 — The house walk of HouseStyle's accepted motion clips (M2)

Date: 2026-12-22
Status: Implemented
Approval: User-approved (works, 2026-12-22)
Made by: lead (Staged Coding, chunk M2), following HouseStyle D-0071 and D-0072

**Decision:** The house rig walks as HouseStyle's `motion.py` does in the clips the owner accepted (decks `motion-2026-12-19`, `motion-fixes-2026-12-19`), in place of walk.py's sine walk (D-0026's matched law).
- Each half-stride one leg is planted. It turns from +11.5° to −11.5° at the angle that keeps its ankle where it landed while the body goes forward evenly: sin θ = sin 11.5° − d / L, d the distance into the half-stride, L the leg. `motion.py` turns the leg evenly in time and moves the body unevenly; Staged moves the body evenly (its walks have a speed), so it solves the angle instead. The planted foot is the same.
- The other leg swings through: its thigh comes forward by 20° and its knee folds by 35° at mid-swing (sin of the half-stride), so the toe clears the ground. Leg garments bend at the knee by where they sit (D-0072, already in the rig).
- The figure is lowered (`drop`) so its lowest sole, from the foot pieces' corners, just meets the ground. The walk's old `bob` is gone. A floor-length dress keeps its hem on the floor through the drop and glides, as in the accepted clip (the owner kept it so).
- A free arm swings opposite its leg by 1.2 times the leg's angle, with the elbow bent 8°.
- An arm whose hand holds something keeps its angle and elbow through the stand-up before a walk and through the walk, swaying by half the leg's angle, and keeps them when the walk ends. A held prop was already drawn upright, so a torch held up stays up and upright, as in `torch.mp4`. Which hand holds something comes from what the actor starts with, its takes, and the hand-overs pass 2 settles: a give that stays a gesture leaves the prop (and the arm) with the giver, and a prop handed over goes, with its arm, to the receiver from its next action. Pass 2's gestures and hand-overs are fed back to pass 1 as its exclusions are, until nothing changes.
- `HouseRig.stance` and `HouseRig.swingStep` say which leg is planted, for tests.
**Why:** M2 (`M2-BRIEF.md`): Staged must play the motion the owner accepted, and fix `walk-foot-creep` (the planted foot slid forward by up to twice the body's speed, found in M1).
**Alternatives:** Turning the leg evenly in time as `motion.py` does, with the body evenly too: the foot slides back and forth a little (measured by the law test). Keeping the bob: `motion.py` has none.
**Consequences:**
- Every walking person looks different mid-walk; still people don't. No house production has a walking person, so no house still changed. Animals walk as before.
- A walk starts in stride (both legs ±11.5°), as the clips do, so the first frame of a walk jumps from standing, as before but with a wider stance.
- `HouseRig.armSwing` is now a factor (1.2), not degrees (14), and the walk no longer sets `bob`; nothing else used either. `HouseRig.walk` takes `holding` and `carry`; `stance` and `swingStep` are new.
- Climbing and camera moves are not built: FORMAT-2 had no words for them. The PM took M2's proposal to the owner, who approved both words (a climber stays on the ladder at the top); they are FORMAT-2 §14, for chunk M5.
**Verified:**
- `HouseWalkTests` (8 tests): the planted foot as drawn moves at most 1.24 world units over a stance (136 stances, six walkers; before, about a whole stride), the ankle by the law not at all (1e-6), the lowest sole on the ground (2e-13), garments below, above and across the knee, the dress hem (1e-13), the torch never turned (2e-13) and its arm within 10.7° of 115°. A give that stays a gesture keeps the arm up through the walk after it; a handed torch's arm goes to the receiver and the giver's arm swings free (fixture `m2-gives`). Each was shown failing on a temporary break (the old sine walk; the held arm dropped; gestures and hand-overs not fed back), then restored.
- An independent review (Sonnet) of the diff found the gesture case (a give that stays a gesture cleared the giver's arm); fixed as above.
- House stills at `--samples 10`, `75a5bec`'s release StageRender against this one: 780 of 780 identical.
- In the Debug player window, deck `m2-motion-2026-12-22` (Julio walking in trousers, Lisetta and Rosaura in skirts, the Monster with a torch, each beside HouseStyle's accepted clip): the owner accepted all three, no notes.

## D-0055 — Vehicles move in house reels (M3)

Date: 2026-12-22
Status: Implemented
Approval: User-approved (works, 2026-12-22): the owner accepted every clip in the Debug player (decks below). The vehicle block, `wheel-far` and `fly` are owner-approved words (FORMAT-2 §15); the strip allowances are the PM's choice.
Made by: lead (Staged Coding, chunk M3), following FORMAT-2 §4.5, §15.1 and §15.3; St-D folded in on the PM's word

**Decision:** House reels play FORMAT-2 §4.5 for catalogue drawings of kind `vehicle`, and read the §15.1 `vehicle` block of `house-recipe/1`.
- **How a recipe vehicle maps onto §4.5.** Wheels are the pieces with `part: "wheel"`. Each turns about its own pivot by the distance rolled over its radius, which is half the larger side of the biggest wheel piece on that pivot. It turns forward for the way the drawing faces. A drawing drives if it says `moves_by: "roll"`, or says nothing and has wheels. The block's `faces` (default right) is which way the drawing points, and a drive the other way flips it. Its `windows` are the places for heads. Its `driver` (default: the front-most window) is where the driver sits. Its `door` (default: the drawing's middle at its ground) is where people get in and out.
- **drive** moves along the vehicle's lane to `to`: an x, an `[x, y]` (a y on the road changes lane; one off it goes to the nearer lane, with a note), or `road-left`/`road-right`, 40 units past the camera's edge (0 to 1800 with a `fit` camera or none). It needs a road: a `street` place (1700 to 1880, or `env.road`), or another place whose `env.road` gives `y0` and `y1`. The lanes are 60 in from the road's back edge and 40 in from its front, as FORMAT-2 §2.2's 1760 and 1840. A vehicle that starts on the road keeps its start y as its lane. A drive speeds up and slows down evenly over 0.8 s each, or a third of the drive if that is less, and changes y with a smoothstep.
- **park** goes to the kerb, 20 in from the road's back edge (1720 on a street), moving along to `to` if given. The next drive goes back to the lane. **stop** holds for `seconds`, and `facing` turns it.
- **board** (`into`) walks the person to the door and takes them in over the last 0.4 s. **alight** (`from`, `to`) puts them out at the door over the first 0.4 s and walks them to `to`. The vehicle must stand still in those 0.4 s. The door spot is 3 units behind the vehicle's ground line, so the vehicle is drawn in front of the person. Vehicles' own actions are worked out first, since they depend on nobody, and people's boards and alights look at where they are.
- **Inside**, a person is not drawn; their house head shows in a window, clipped to the window's box, with its chin on the box's foot, at the rider's own head size. Their balloons point at that head. They may say, think, wait and alight; anything else is reported and left out. The `driver` and anyone whose first action (after says, thinks and waits) is an `alight` start inside, and need no `start`. The driver takes the driver's window; others take the free window nearest the back, never the driver's window when the vehicle has a driver. With no windows, or none free, the rider is hidden and a note says so.
- The five verbs are read only as written: by the typo rule `park` would be `walk`, and `drive` would be `give`. A vehicle that rolls may drive, park, stop, say, think and wait; a walk or a pose is reported and left out, since it would slide or bend the car. A vehicle that doesn't roll (the saucer, a sleigh, a ship, a walking machine) acts exactly as any actor did before M3, and a drive, park or stop by it is reported. A person may not drive, park or stop.
- **Far wheels** (FORMAT-2 §15.3, from the owner's "change" on M3's first driving clip): a piece with `part: "wheel-far"` is drawn with the far limbs, before the body, whatever step drew it (rank 1 in the rig's BACK_FIRST and in the strip order), takes the far-limb shade (72%, as every `*-far` part already does in a scene), and turns as a wheel does.
- **St-D, folded into M3:** `Tests/house/` re-copied from HouseStyle's export by D-0036's convention (HouseStyle D-0131 to D-0133: Street Scene round 2, seven new stock drawings with the 1920s taxi, the vehicle blocks, the re-parted far wheels of the saloon and sports car). House scenes have a `dawn` time as HouseStyle's composer draws it (D-0131, look A): sky `#e8cdd6`; a band of first light `#f4d8c4`, 260 high behind the buildings on a street and 160 on an open place; ground, road and water the day's moved 22% toward `#4a4a78`; scenery 22% and people 12% toward it, nothing that glows; no sun.
- **Two strips by allowance:** HouseGoldenTests keeps D-0029's 0.5% for every strip, and allows by name `street-scene/cast/willie-maurrant` 0.85% (measured 0.81%) and `street-scene/cast/abraham-kaplan` 0.65% (measured 0.61%). The differing pixels are the house head's outline and brows anti-aliased at a large head size; the heads match by eye (shared notes `m3-willie-head.png`). The next worst are vincent-jones 0.41% and plan-9 officer-kelton 0.38%. A strip over its allowance fails, and so does an allowance that names no strip. `house-head-strip-aa` is to find the cause and remove them.
- **Not built:** `fly` (FORMAT-2 §15.2, chunk M6); a door that opens (`house-vehicle-door`); aliases (`house-vehicle-aliases`).
**Why:** M3 (`M3-BRIEF.md`): the Street Scene reel needs a 1920s taxi that drives and people who get in and out (Shooting Script D-0022 makes acting vehicles actors).
**Alternatives:**
- Guessing windows from a drawing's dark `detail` pieces, with no new field: proposal B, which the owner turned down for the block.
- People standing in front of the vehicle at the door, which hides the car door and makes them walk through the car to the kerb.
- A constant speed: a car would start and stop dead.
**Consequences:**
- The recipe reader is strict about the block: an unknown key, a bad box or point, or a `driver` that names no window refuses the drawing, as a bad `house_head` does. HouseStyle's validator should catch the same.
- Riders' heads are drawn over the whole vehicle, so a window's frame bars inside the box are covered by the head.
- A rolling vehicle used as an actor can no longer `walk` (it slid before). No bundled, example or test reel had one; an independent review (Sonnet) found that the first version took the old verbs from every vehicle, saucers and walkers too, and that was narrowed to rolling vehicles.
- Someone with no `start` whose first move is an `alight` that is then left out (the vehicle is moving) stands at the door for the scene, with the problem reported. A rider who is inside keeps their place at the door for others' `to` and `give`; only facing uses it.
- `HouseItemStyle` gains `roll`, `facesLeft` and `riders`; HouseScene reads two internal item values a scene file can't write (a moving vehicle's frame, and a hidden rider).
- Stock cars carry no block until HouseStyle's re-copy, so people inside them are hidden (`house-vehicle-stock-blocks`). The tests use fixture cars in `Tests/house/m3-catalogue/`.
**Verified:**
- `HouseVehicleTests` (13 tests): a drive keeps its lane and ends at `to`, speeding up and slowing down; the wheels turn by the distance (a quarter turn moves the hub dot a quarter round, clockwise going right); a car drawn facing left flips to drive right and turns its wheels the other way; park reaches 1720 and stop holds; a drive after parking goes back to its lane, and `road-right` is past the camera; board hides the person and puts their head in the back window (the driver in the front), clipped to the window, riding with the car; alight starts inside and steps out at the door; a balloon from inside points into the driver's window; with no windows riders are hidden and noted; a car that never moves draws byte-identically to the same car as a piece; the words are read as written; `--check` reports the ten planted mistakes in `m3-problems`; the block is read strictly; a saucer walks and speaks as before and a car may speak (`m3-others`). Turning off the wheel turn and the hiding of riders failed five of them; restored, all 14 pass.
- House stills at `--samples 10`, `ad1a44f`'s release StageRender against this one, on the nine house productions, the test reels in `Tests/house/reels/` and the bundled Plan 9 pack's four lengths: 2270 of 2270 identical. The new stills are only the M3 test reels'.
- The owner's deck `vx1a-export-video-2026-12-25`: the window, accept; the clip, accept; no notes.
- `scripts/gate.sh` on the final tree: 298 passed, 0 failed; parity 744 of 744; BUILD SUCCEEDED; gate: PASS.
- After St-D: 671 of 671 bundled files match the export's MANIFEST (84 reference frames left out); `--check` ok on `stock.reel` and `street-scene.reel`; `testEveryFrameAgainstHouseStyle` passes (with HouseStyle's frames, dawn and stock road included); house stills against `ad1a44f`: 2260 identical, the 10 that differ are all stock `road`@0–9 (the re-parted cars, not moving), 210 new (M3's test reels, Street Scene's two new scenes, stock's `street-furniture`). The far-wheel test failed with `wheel-far` taken out of the order; the allowance test failed with an allowance set below its strip and with one naming no strip; each restored.
- Deck `m3-driving-2026-12-22`, re-shot on HouseStyle's re-parted stock saloon, with the 1920s taxi and Robin's head in its window: **accepted**.
- In the Debug player window, deck `m3-vehicles-2026-12-22` (2026-12-22): parking, getting out and getting in **accepted**. Driving in: **change**, "the far wheels are in front of the car body, but the head looks good". The stock saloon car draws its far wheels after its body (every wheel is part `wheel`); `ad1a44f`'s still shows the same. The fix needs a format word or a drawing change, so it went to the PM (shared notes `m3-far-wheels.md`).

## D-0056 — Climbing and camera moves in house reels (M5)

Date: 2026-12-22
Status: Implemented
Approval: User-approved (works, 2026-12-22): the owner accepted the climb and the pan in the Debug player (deck `m5-climb-pan-2026-12-22`). Not seen in use: the Shot control holding a pan (tested only), and the choices that no clip shows (the step on and off, the cap, the problems' wording)
Made by: lead (Staged Coding, chunk M5), following FORMAT-2 §14.1 and §14.2

**Decision:** House reels play the two owner-approved words of FORMAT-2 §14, matching HouseStyle's accepted `climb.mp4` and `pan.mp4` (its D-0071).
- **climb** (`HouseClimb.swift`) is a port of motion.py's `ladder_rungs`, `fit` and `climb_frames`, with the clip's numbers: the hips half a leg above the mean of the feet along the ladder and 16 units (at the climber's scale) off it toward the climber's back; a moving limb lifted 7 units clear mid-move; a sole 2 units above its rung's middle; each move eased (cosine) over an equal share of the time; the joints fitted by the same grid search over the same ranges. Rungs are found on the piece as the scene draws it (its variant, `skip`, flip, scale and `lean`).
- The lowest hold is hands on rung 3 and feet on rung 1; a ladder needs at least 3 rungs. From the ground the climber walks to the ladder's foot (the lowest hold's hip x, on the ladder's ground line) at the house pace, in at most half the action's seconds, then steps on in one move that blends from the standing pose to the hold. The rest of the seconds are shared equally by that step and the limb moves: whole rounds of four (near foot, far foot, near hand, far hand) up, or the same moves backwards down. A `to` below 3 stops at the lowest hold, with a note; past the top, the top is used, with a problem.
- **Staying on the ladder:** on a ladder only `climb`, the walking verbs, `say`, `think` and waits work; anything else is reported and left out, as inside a vehicle (D-0055). A wait keeps the hold pose and ignores `facing`. A walk first climbs down to the lowest hold and steps off at the foot, at the per-move pace of the climb that got there (0.5 s a move if that climb made no move), in at most half the walk's seconds. A climb on another ladder gets off the first in the same way.
- **Facing and drawing order:** the climber faces the ladder from its upper side (motion.py always climbs from the left; a ladder whose top leans left is climbed from its right, facing left, the lean mirrored). While walking to a ladder's foot and while on the ladder, a climber whose layer isn't above the ladder's is drawn at the ladder's layer + 0.5, in front of it (it drops back to its own layer when it walks off), as the clip's scene has Strutt (layer 1).
- **At most 200 climbs in a reel;** the rest are reported and left out, since each climbing frame is fitted as it is drawn and a reel may be hostile.
- **The miss note:** every climb is looked at twelve times a move (the clip's frames at 0.5 s a move), at most 3000 moments in a reel. A hand or foot whose fit ends more than 3 units from where it should be (moving limbs included, as motion.py prints them) gives one note per action with the worst miss.
- **pan** (a `shots` entry, the only kind a house reel takes; a `shot` cut is reported): from where the camera is at `at` (the pan before, or the scene's camera; a `fit` camera as it frames the scene then) to `pan` over `seconds`, eased with motion.py's cosine. After it the camera stays there. The scene needs a camera; a `w` below 10 is refused (§14.2's "0 or less", and a camera's own minimum).
- **The 30% rule at every moment:** `w` moves monotonically between its two ends, so the narrowest moment is an end. `--check` notes a pan whose narrower end is below 115 / 0.30 × 16 / 9 = 681.5 when a person is in the scene (cast, as an actor or a piece). **The dressing note:** x moves monotonically too, so the widest view is at the ends; a note when either end shows past the leftmost or rightmost piece.
- **The Shot control:** in a house reel Wide, Middle and Close have never changed the picture (`StageRunner` drew house frames without the shot). FORMAT-2 §14.2 says the Shot control still overrides a pan; with no house meaning for the three shots, any of them now holds the scene's own camera through its pans, and "Scene's own" plays them. Nothing else about the shots changes (BACKLOG `house-shot-control`).
- `climb` is read only as written in a house reel; a `staging/1` reel still reads it as a walk (StageKit's meaning table is unchanged).
**Why:** M5 (`M5-BRIEF.md`): FORMAT-2 §14, approved by the owner on 2026-12-22, for the Street Scene reel and others.
**Alternatives:**
- An analytic two-joint solve for hands and feet: exact where reachable, but a different answer from the clip's grid search wherever a limb can't reach (the near foot's 5.5-unit miss), so the clip would not be matched frame for frame.
- Climbing from the ground with no step-on move (snapping to the first hold), or a step off at the top: the owner chose "stays on the ladder".
- A `shot` meaning a fixed framing for house reels (Wide as the whole scene, Close as a tighter fit): new looks that need the owner.
- Fitting every frame once when the reel opens: the fits cost about 3 ms a frame in a debug build (well under a millisecond in release), so frames are fitted as they are drawn and nothing is kept.
**Consequences:**
- Any drawing with three crossbars is a ladder (a tenement, an ash can, a table): BACKLOG `house-ladder-mark`.
- A zooming pan changes the frame's shape by a hair (the 30-unit header band is a fixed part of the height), as a written camera of another `w` would.
- `HouseScene.camera` is settable inside StageCore (a pan sets it per frame); `PieceInfo` keeps a piece's `lean` and `skip`; `Seg` gains a climb path and a layer.
- The rung finder ignores a piece's own `rotate`, as motion.py does.
**Verified:**
- `HouseClimbTests` (15 tests) against `Tests/house/motion/climb-pan.json`, which `scripts/house-climb-refs.py` writes by running HouseStyle's own motion.py (read only). The rungs match to 1e-6. All 96 climb frames match: position within 5e-7, joints within 5e-7°, and the same 14 frames with a miss over 3 units (worst 5.5). The reel's second climb (`m5-climb-pan`, 3 to 7 s) is the clip frame for frame. With every limb holding, hands are within 1.65 units of their rungs and feet within 4.40 (bound 5.6), over 28 holds up and down. One limb moves at a time, in order. Strutt stays at the top through the say, climbs down to rung 4, and gets off before the walk (2.5 s) and walks to its end. The pan's camera is motion.py's at all 192 frames (within 1e-9), w never goes below its ends, and the drawn view is right at 0, 4, 8 and 8.5 s. A shot holds the scene's camera. `--check` reports all 17 problems and notes planted in `m5-problems`. staging/1 still reads `climb` as a walk, and no other house reel takes a new path.
- Break and undo: with the up order swapped and the pan turned off, 7 of the 15 tests failed. Restored, all pass.
- `scripts/gate.sh` on the final tree: 316 passed, 0 failed; parity 744 of 744; BUILD SUCCEEDED; gate: PASS.
- House stills at `--samples 10`, `f14138e`'s release StageRender against this tree's, on the nine house productions, the 19 test reels in `Tests/house/reels/` other than M5's, and the Plan 9 pack's four lengths: 32 reels, 2520 of 2520 identical.
- An independent review (Sonnet, read-only) found no correctness defect. Acted on: a cost cap (at most 200 climbs a reel), a wrong message for rungs that don't go up, and the climber drawn in front of the ladder from the walk up (it popped at the step on). Left as known: a holder's carried arm is dropped when stepping off a ladder, and the flip snaps at the step on.
- Deck `m5-climb-pan-2026-12-22`, Debug player window against the accepted clips: climb **accepted**, pan **accepted**, no notes.

## D-0057 — Flying in house reels (M6)

Date: 2026-12-22
Status: Implemented
Approval: User-approved (works, 2026-12-22): the owner accepted flying across and off the top, landing with a rider getting out, and hovering, in deck `m6-fly-2026-12-22` (StageRender clips and the Debug player window). Not seen in use, so still the lead's: the choices below that no clip shows (the spot refusal, the starting-in-the-air rule, the variant swap replacing an author's variant, the layout height, the problems' wording)
Made by: lead (Staged Coding, chunk M6, Opus), following FORMAT-2 §15.2

**Decision:** House reels play the owner-approved `fly` of FORMAT-2 §15.2 for vehicles whose drawing has `moves_by: "fly"` (`HouseRecipe.flies`; today only Plan 9's saucer).
- **The move:** a straight line from where it is to `to`, eased in and out with the pan's cosine (`0.5 − 0.5 cos πu`), at any height and in no lane; no wheels turn and no pose is drawn. It faces its travel as a drive does (the drawing's `faces`, or `facing`).
- **The tilt:** the whole drawing turns about the middle of its drawn box by 6° × (the across share of the move, signed: right is clockwise on screen) × sin(πu). So a level flight tilts the full 6° at its middle, a straight climb not at all, and it is level at both ends. It is drawn by a private item key (`_tilt`) that only a flier's frames carry.
- **The hover:** while a flier waits in the air (say, think, a wait), its y is offset by −3 sin(2π(t − t₀)/2) world units, t₀ being when it stopped moving, so it runs on without a jump across waits and after its last action.
- **In the air at the start:** a flier that has at least one `fly` in its scene starts in the air when its `start` y is above the ground (y 1450 in open and street places, the wall line 1660 in rooms). A flier with no `fly` in its scene acts exactly as before M6 (as any actor, M3), so no existing reel changes; it doesn't hover.
- **Off an edge:** `off-left` and `off-right` keep the height and end past the picture's side, and `off-top` keeps x and ends above the picture's top. Each end is a further 40 units plus the drawing's width × sin 6° past the edge, so a tilted drawing is gone whole. The picture is the camera's (its x span, and y − 30 for the top), or with a `fit` or no camera the frame as laid out at the scene's start, widened and raised by every pan in the scene's `shots`.
- **The frame keeps one size:** a scene with no camera grows to its tallest item, so a flier is laid out (`_layoutY`) at the highest point it flies to in the picture (its start and every `[x, y]` it flies to, a land counted at the ground), never at an off-edge end. A `fit` camera that names a flier fits the whole of that flight in the picture (`_fitBox`: its leftmost and rightmost x and lowest y), not where it is at the moment.
- **land:** ends standing on the ground at `to`; a `to` above the ground is moved down to where the ground starts, with a note. From the end of the landing move it is drawn with the drawing's `LANDED` variant if it has one, in place of any variant the scene gave (an item has one variant). The next `fly` lifts off and drops it. `land` on a fly off an edge is a problem and ignored.
- **Riders:** `board` and `alight` on a flier that is in the air at any time of the door seconds (moving, or waiting aloft) are refused, before M3's "is moving" check. Heads show in a flier's windows as in a car's when its drawing has a vehicle block; the saucer has none, so riders are hidden inside (M3's note).
- **`to` as a spot:** §15.2 allows a spot, but no house-recipe/1 drawing has spots and house reels resolve none anywhere. A `to` naming one (`a.b`) is reported ("house drawings have no spots yet; use an [x, y]") and the action is left out. Told to the PM in M6.
- **`--check`:** problems for a `fly` by a drawing that isn't `moves_by: "fly"` (with its own moves_by), a `drive`, `park` or `stop` by one that is (the M3 message for a saucer's drive is reworded to say so), a walk or a pose by a flier that flies, a fly with no or an unreadable `to`, `land` that isn't true or false, `land` on any other verb, and a board or alight while the flier is in the air. A note for a land with no ground under `to`.
- `fly` is read only as written, never by meaning or typo; `land` joins the action keys. Before M6 a person's or an animal's `"verb": "fly"` was read by meaning (a fallback); now it is a problem and left out. No reel in the repository or in HouseStyle's export uses it.
**Why:** M6 (`M6-BRIEF.md`): FORMAT-2 §15.2, approved by the owner on 2026-12-22, so that Plan 9's saucers can fly.
**Alternatives:**
- Hovering every flier that starts in the air, with or without a `fly`: closer to §15.2's wording, but it changes `m3-others` and would change any reel that places a saucer as an actor today.
- Sorting a flier in the draw order by its ground y rather than its drawn y: no ground y exists for a thing in the sky; authors give a `layer` as Plan 9's pieces do.
- Keeping an author's variant when landed: an item draws one variant, and §15.2 says it is drawn with LANDED.
- Resolving spots as piece ids: a new meaning the spec doesn't give.
**Consequences:**
- `Seg` gains a `flight`; `Actor` a `layoutY`; HouseScene reads two private item keys (`_tilt`, `_layoutY`), which a scene file can't usefully write (they are set per frame by the reel).
- A flier's drawn y sorts it behind things lower on the screen at the same layer, as before.
- The Snow Queen's white sleigh (`moves_by: still`) is the only other drawing that might fly; HouseStyle sets that, so it is not changed.
- Left as known (from the review): a flier's wait takes any verb that waits (as a rolling vehicle's does, M3); a flier that starts on the ground isn't drawn LANDED until it lands; a `fly` without `land` to a point on the ground hovers there; the ease ends at rest while the hover starts at its fastest, a slight kink.
**Verified:**
- `HouseFlyTests` (11 tests) on `Tests/house/reels/m6-fly.reel` and `m6-problems.reel`: the path is the cosine ease on a straight line at 51 moments; the tilt never passes 6° over 1203 samples, reaches 5.9° or more, leans the right way both ways, is 0 waiting and going straight up, and is drawn (the right rim lower mid-flight); the hover is 3 up, 3 down, every 2 s, with no jump across a say into a wait; the frame keeps one size through every scene; off-left, off-right and off-top leave the picture whole, with a camera and without; LANDED shows only from landing to lift-off, its legs on the ground line; the no-ground land moves to 1450 and to 1660 in a room; the rider gets out only once landed; all 14 `--check` problems and both notes; no other house reel (productions and test reels) has a flier or a layout height.
- Two more tests after the independent review: a `fit` camera on the saucer keeps one frame size through a landing and an off-left, with the landing in the picture; an off-right after a pan ends past the panned view.
- Break and undo: with the tilt reversed, the hover off and the airborne check off, 8 assertions failed; restored, all pass.
- Deck `sg1-signs-2026-12-24` (Debug player window shots): **accept** on all four questions, no notes.
- The owner's deck `p4-downloads-2026-12-24` (the window, a download through to installed, the checksum refusal): all three accepted, no notes.
- `scripts/gate.sh` on the final tree: `624 passed, 0 failed`; parity 744 of 744; `BUILD SUCCEEDED`; `check-export: PASS`; `gate: PASS`. The Debug app on the final engine: no request in 8 s without the window; Ethan Frome v2 installed; the tampered copy refused, store empty, no temp folder.
- An independent review (Sonnet, read-only): no critical or high finding. Acted on: a `fit` camera followed the flier (the frame changed size, and a landing could leave it), off-left and off-right ignored pans, and the `fly` verb's change for non-fliers is now recorded. Left as known: the four items under Consequences.
- House stills at `--samples 10`, `5eb6912`'s release StageRender against this tree's, on the house productions, every test reel in `Tests/house/reels/` other than M6's and the Plan 9 pack's four lengths: 34 reels, 2640 of 2640 identical.
- Deck `m6-fly-2026-12-22`: across and off the top **accepted**, landing **accepted**, hovering **accepted**, no notes.

## D-0058 — The horns mark and the rights notice in house reels (chunk 7b)

Date: 2026-12-22
Status: Implemented
Approval: Agent-selected, not user-approved. The horns' look is the owner's pick, "Swept", in deck `horns-designs-2026-12-22`; everything else below is the lead's
Made by: lead (Staged Coding, chunk 7b, Opus), following FORMAT-2 §3.6 and §6

**Decision:** House reels play the `horns` mark (FORMAT-2 §3.6, D-0023) and the reel's `rights` notice (FORMAT-2 §6, D-0022).
- **The look:** two red horns (`#c8402f`, the house red ink) with the house outline (2 px, round joins), swept up and in, their tips toward each other, rising from the crown either side of the middle. They are drawn in the house head's own units, after the head, with the head's own transform, so they take its lean, bob, seated drop, flip and a child's bigger head. Time of day tints them as it tints the head's accent.
- **In a vehicle window:** drawn over the rider's head and clipped to the window's sides and foot only, so they stand up out of the window.
- **Timing:** `"mark": "horns"` on an action shows from the action's start for its `seconds` (as a riding caption does); a scene's `marks` entry from `from` (default 0) to `to` (default the scene's action time), on the scene's clock after any card. `devil-ears` and `anti-halo` are read as `horns`, in any case; no other name.
- **Balloons:** while the speaker is marked, the tail points over the horns instead of at the top of the drawing, and the balloon wears the mark too (the owner's note on the v2 deck, "let's also do horns on their word balloon"): the head's two horns, 1.3 letters tall, one at each end of the top edge (1.8 letters in), their feet under the body (deck `balloon-horns-2026-12-22`: **Corners**), and a red ring one outline wide just outside the plum outline, round the tail and a thought balloon's rings too (deck `balloon-border-2026-12-22`: **Ring**). Balloons are placed exactly as before; the horns are clipped below the paper header band. Other balloons are drawn as before.
- **The notice:** shown under the opening card's lines, at the letter size (1.0 L), wrapped to 0.8 of the width, at most 9 lines and 400 characters. With no `opening`, a plain card with the reel's title (or "Notice" if it has none). The card stays up for the longer of its own seconds and the reading time (D1's formula) of all its text: the D-0022 notice alone reads in about 20 s. When the block doesn't fit inside the border, the whole card's letters scale down in steps (0.9 to 0.3); a card without a notice is laid out exactly as before.
- **Help ▸ Credits:** the notice follows the credit in its own paragraph with a red rule. A pack's notice is the first found among its lengths' reels. A pack whose title and credit match an entry already listed (Street Scene's house production reel) gives that entry its notice rather than being dropped as a duplicate. The page is now built by `ReelCredits` in StageCore so it can be tested.
- **Street Scene is bundled** beside Plan 9 (HouseStyle's pack v2, `bundle-packs.py`; `STARTER` lists both). Each reel has its own `opening` card: the title "Street Scene" and the owner's content note ("This 1929 play has bigoted remarks of its time." / "Each is marked with red horns on the speaker."), with the notice under them; 27.9 s by its reading time. The trailer plays 119.1 s with it (a trailer may run 120). The full cut plays 23 marks, the abridged cut 3; the one line that was spoken from off the picture in v1 (u11, Mrs. Jones) brings her on screen in v2.
- **`bundle-packs.py`** (the PM's ruling, 2026-12-22, "narrow it"): the word scan that keeps licensed packs out of this public repo spares the text of a reel's own top-level `rights.notice` string, and nothing else, since D-0022's wording says "copyright" on purpose. pack.json, the catalogue, every other field and a `rights` anywhere else keep the full word list; a second copy of the notice elsewhere is still read; a notice the script can't find as written is not spared; a pack with a licence is still refused.
- **`--check`:** an unknown mark (on an action or a scene), a mark on an actor who isn't in the scene (or an offstage voice), on one with no house head (an animal, a vehicle), `from`/`to` outside the scene (cut to it), `to` not after `from`, unknown keys in a mark or in `rights`, `rights` with no notice, and a notice past 400 characters.
**Why:** Chunk 7b (`C7B-BRIEF.md`): the Street Scene reel needs both, and both were approved in FORMAT-2 but not played.
**Alternatives:** HouseStyle rewording the notice without "copyright" (it would change the owner's D-0022 wording); Curled or Nubs horns (shown in the deck); clipping window horns to the window (they would be cut off); a notice as card lines (a line holds 80 characters, the notice about 270); a fixed card time (too short to read).
**Consequences:** `mark`, `marks` and `rights` join the reel's fields; HouseScene reads a private item value (`_horns`, a type no file can write). Reels without marks or rights draw exactly as before.
**Verified:** `HouseMarkTests` (19 tests) on the invented-line fixtures `c7-marks`, `c7-window`, `c7-rights`, `c7-rights-plain` and `c7-problems`: the horns sit on the head standing, leaning (and turn with it), seated, on a child, and in a car window; their timing on actions and scene marks; the aliases; the red; the card's text, time and fit (also the D-0022 wording at 16:9, unscaled); Credits' HTML and a pack's notice; every `--check` case; the same reel with its marks taken out draws the same pixels at unmarked times. `swift test`: 348 tests, 0 failures. House stills at `--samples 10`, `1bd814f`'s release StageRender against this tree's: 36 reels, 2730 of 2730 identical. HouseStyle's Street Scene pack v1 passes `StageRender --check` with this build (22 horns marks, the notice). `StarterSetTests` (18, one new): the notice is spared, and "copyright" in another field of the same reel, a second copy of the notice, a nested `rights`, the word in pack.json, and a licence with the notice are each refused. Deck `horns-designs-2026-12-22`: **Swept** picked, no note. Deck `street-scene-staged-2026-12-22` (Debug player window, v1): the marked line (Mrs. Jones, abridged cut) **accepted**, Credits **accepted**, the shelf **accepted**; the opening card **change**: "the rights notice is fine but we need to talk about the bigoty stuff in it". Asked in chat, the owner chose a content note on the card, written by HouseStyle as an `opening` card's lines (passed to the PM for v2). Deck `street-scene-v2-2026-12-22` (player window, v2): the new opening card **accepted**; u11 **change**, "when we've got horns on a character, let's also do horns on their word baloon somehow". Deck `balloon-horns-2026-12-22` (Centre, Large, Corners): **Corners**, "corners but also with a red border. give some options". Deck `balloon-border-2026-12-22` (Red, Thick, Ring): **Ring**. `HouseMarkTests` checks the balloon's mark (on only while the speaker is marked, the horns' places, the red drawn); with the balloon's mark switched off it fails twice, restored it passes.

## D-0059 — The 1.0 docs: marked lines described, not quoted; pictures inside the Help pages (chunk 8)

Date: 2026-12-22
Status: Implemented
Approval: User-approved (works, 2026-12-23)
Made by: lead (Staged Coding, chunk 8)

**Decision:**
- **Marked lines.** "How we made Street Scene" lists the 23 lines marked with horns by scene, speaker, the kind of remark and who it is aimed at. It quotes none of them, and doesn't quote the one hidden line, so no slur is repeated in Help. The reel itself shows them, marked.
- **Counts.** The page gives the respelling counts from the final export: 1,342 respellings in 441 pairs (apostrophes made straight, lower case), on 461 lines. The owner's review counted 1,334 in 440, before three hidden lines were shown again. The appendix page lists every pair.
- **Pictures.** Help's pictures live in `docs/help/images`. `scripts/build-help.py` writes them into each HTML page as data, so the app bundle gains no image files. The two new Help pages are added to the Xcode project with `xcodegen generate`, which adds two resource lines to `project.pbxproj` and nothing else.
- **What 1.0 can't do in a reel of your own.** The guide and Limitations say plainly that house stock has no ladder and nothing that flies. The ladder and the saucer belong to house productions.

**Why:** C8-BRIEF asks for the marks "by scene and speaker", and says to stop before quoting a slur. Describing them meets the first without the second. The export is what the shipped pack holds. Help is a flattened group of files, so separate image files would need more project entries and relative paths that survive flattening.
**Alternatives:** Quoting the lines with the slurs masked (still close to quoting; would need the PM's word); the review's counts (don't match the pack); image files beside the pages; folding the Street Scene page into an existing page (the brief asks for its own page).
**Consequences:** Help grows from 140 KB to about 550 KB. Pictures are rebuilt only when someone reruns the scratch renders; the PNGs are committed. `docs/MAKING-A-REEL.md` points at the same pictures under `docs/help/images`.
**Verified:** `scripts/build-help.py` builds all 10 pages. The pictures show in WebKit at the Help window's width (deck `docs-1-0-2026-12-22`). The counts were recomputed from the export and match the pack's balloons. `StageRender --check` on the Street Scene pack: `ok: pack street-scene version 2, 4 length(s), 39 drawing(s)`. On 2026-12-23 the owner looked at each rebuilt page in deck `docs-1-0-2026-12-22` (the guide, the actor diagram, the Catalogue, How we made Street Scene, the appendix, Limitations with the index, and the README) and accepted all seven as shown, with no changes.

## D-0060 — Export as a web page: baked shapes and time ranges, played by a hand-written player (HT1)

Date: 2026-12-23
Status: Implemented
Approval: Agent-selected, not user-approved (the PM's rulings of 2026-12-23 are folded in below; the owner accepted the four looks in deck ht1-export-2026-12-23, and the PM decides approval)
Made by: lead (Staged Coding, chunk HT1)

**Decision:**
- **Bake from the finished frame.** `ReelExport` (StageCore) samples each scene through the same calls the app draws through (`HouseReel.houseFrame`, `textLayout`, `cardLayout`) and reads only the finished marks. The renderer is not ported to JavaScript and StageCore's drawing code is unchanged.
- **Shapes once.** Each mark's path is matched to a stored shape by a similarity (a turn, a scale, a shift, possibly mirrored). A shape is stored once, centred on (0, 0), and each mark keeps only a 6-number transform. A path that matches no stored shape becomes a new one.
- **Time ranges.** Per scene, every shape instance (a track) keeps keyframes at 24 samples a second, dropped wherever a straight line between its neighbours is within 0.25 px at 1280 wide (the PM kept both). The player interpolates between them, so every speed is smooth. What changes in steps (which shapes are drawn in which order, the words over the frame, cards) is stored as runs whose start is found to the millisecond by halving the gap between samples. The camera is keyframed the same way.
- **Encoding (PM's ruling).** Keyframes are whole numbers, each less the one before (time in ms, turn and scale in 1/100000, place in 1/100). The page's data is JSON, gzip-compressed and base64-encoded, unpacked by the browser's own `DecompressionStream` (no library). Without `DecompressionStream`, the page shows one line naming the browsers it needs (Safari 16.4, Chrome 80, Firefox 113 or later).
- **Streamed and bounded (PM's ruling).** Scenes are baked in pieces of 120 s, at most 4 at a time and at most 8 ahead of the one being written. Each piece holds only its own tables and a buffer of at most 48 samples per shape, and finished pieces go straight through gzip and base64 into the file. The file is written under a temporary name and moved into place only when complete; Cancel leaves nothing.
- **The page.** A hand-written player (`Export/player.js`) and Courier Prime embedded with its OFL text. A Content-Security-Policy allows no network loads. The speeds are 0.5×, 0.75×, 1×, 1.5× and 2× (0.75× kept by the PM). Lettering is SVG text in the embedded face, placed where CoreText places it (kept by the PM). `page.html#selftest` checks the controls in the browser it is opened in.
- **What exports (PM's rulings).** One entry point, `ReelExport.source` and `write`, used by the app (File ▸ Export as Web Page…) and by `StageRender --export-html`, so both write the same bytes. A pack gives all its lengths or one; the save panel starts on the trailer plus the length being watched (the owner's pick), and the command line's default is all lengths.
- **Licences (PM's ruling).** Export, or share the reel file, only when the pack's licence and every licence on the drawings the reel uses are null, wherever a drawing resolves from (its own catalogue, the catalogues on the Mac, or the pack a reel file sits in). Otherwise refuse with one line quoting the licence. No allow-list and no new pack field. The rule is one function, `ReelExport.licenceRefusal`. A reel's `rights.notice` is never a refusal and always travels with the reel. A reel that can't be read is refused, never let through.
- **Older reels (PM's ruling).** HT1 covers house reels only. For the three staging/1 reels, Export as Web Page… is greyed with "This older kind of reel can't be saved as a web page yet."; `StageRender --export-html` refuses with the same line and exits 1. This narrows the brief's "any reel on the shelf". BACKLOG `ht1-staging1`.
- **Share Reel File… (the owner's addition).** Shares the reel's `.stagedreel` (or reel file) exactly as stored, through the share sheet or Finder, under the same licence rule. It stays available for staging/1 reels, which carry no licences.
- **Match tolerance (PM's ruling).** Against StageRender's stills at the parity sample times: mean at most 1.0/255, at most 2% of pixels over 32, at most 0.1% over 96. `scripts/check-export.sh` runs it on Plan 9's trailer's 54 stills.

**Why:** HT1-BRIEF's approach (the PM's). Similarity matching stores an actor's limbs once without knowing how the rig places them, so nothing in StageCore's drawing changes. Stroke widths stay exact under a similarity (the width is divided by its scale). Deltas plus gzip took Street Scene's full cut from 53.5 MB to 12 MB. Pieces share a long scene out among the workers.
**Alternatives:** Per-frame SVG (far bigger); a JavaScript port of the renderer (ruled out by the brief); glyph outlines instead of text (exact, but larger and not selectable); fewer samples a second (costs smoothness); a pack field saying whether sharing is allowed (changes the pack format).
**Consequences:** A scene's pieces are held until its last piece is written, so one very long scene holds its own tracks in memory (measured: Street Scene's full cut peaks at about 200 MB with 4 workers). Plan 9's trailer page is about 0.29 MB, of which 0.2 MB is the two fonts. Street Scene's full cut is 12.2 MB; it bakes in 458 s with 4 workers on this Mac (52 min in the trial) at a peak footprint of 187 MB (1.25 GB in the trial). A piece boundary starts new tracks, so a long scene stores a few more shapes and tracks. Pages need a 2023-or-later browser.
**Verified:** see the HT1 hand-back. The owner accepted the export panel, the step after saving, the page in a browser and Share Reel File… (deck ht1-export-2026-12-23, 2026-12-23, no notes). The page's self-test passed on Street Scene's full cut in Safari 27.0.1 and Firefox 161.0.1. 54 WebKit stills of Plan 9's trailer: worst mean 0.51/255, worst 1.155% of pixels over 32 (lettering anti-aliasing only), worst 0.012% over 96. The app's export and StageRender's are byte-identical. 1 and 4 workers give byte-identical files.

## D-0061 — The reel maker's window: NSDocument, faithful saves, staging/1 refused, the Mac's catalogues (RM1)

Date: 2026-12-23
Status: Implemented
Approval: Agent-selected, not user-approved (the owner's design talk of 2026-12-23 chose what RM1 delivers; the PM accepted the opening rules, the shared recents, the save-as-copy rule, staging/1's refusal and the concrete-syntax saving on 2026-12-23; the owner accepted the four looks in deck rm1-window-2026-12-23, 2026-12-23, no notes)
Made by: lead (Staged Coding, chunk RM1)

**Decision:**
- **Document approach.** AppKit's NSDocument, with an NSDocumentController subclass (`ReelDocumentController`, made first in `StagedApp.init` so it is the shared one) and a SwiftUI view in each window. SwiftUI's DocumentGroup was not used: the app is one `Window` scene for the shelf and the player, and DocumentGroup would take over File ▸ Open, Finder opens and the launch window. Classic save (`autosavesInPlace` false): Save, Save As…, Revert to Saved, the edited dot, undo through the document's undo manager, Open Recent (the system's list, which the player's Open Recent also shows) and restoration of a saved reel's window. No untitled window at launch.
- **Opening (PM, 2026-12-23).** File ▸ New Reel (⌘N), File ▸ Open in Reel Maker… (⌥⌘O) and File ▸ Edit in Reel Maker (the PM's addition: the house reel the player shows; greyed on the shelf and for staging/1 reels; a pack's or the app's reel opens under the save-as-copy rule) are the maker's. One recents list is shared: the maker's opens and saves join it, and Open Recent plays in the player. File ▸ Open in Reel Maker… runs the maker's own panel and opens each file through the same flagged path, so it doesn't depend on when AppKit's panel hands files over. A path that is a launch argument (Debug's `--log <file>`, `--reel <file>`) is ignored by the controller: with a document class registered, AppKit hands such paths to it. Any other open that reaches the document controller (Finder, the Dock, a path on the command line) goes to the player and the shelf as before, so File ▸ Open…, Add Reel… and `.stagedreel` handling are unchanged.
- **Typed text.** The reel's title and a scene's name become an edit (each undoable) on Return, when the field loses focus, and before a save, a close, choosing another scene, Play or any other edit, so typed text is never lost.
- **Save formatting.** The reel's text is kept as a tree of its own text (`ReelSource`): each value keeps its lexeme and each gap its white space, so an untouched reel writes the same bytes (the document also hands back the bytes it read). An edit replaces only the values it changes. A new member or element copies its neighbours' gaps; new values follow the file's own style (its indent, its colon, its line ending, and `\u` escapes when the file has no raw non-ASCII text); a byte-order mark is kept. Unknown keys, key order, numbers as written and hand formatting are kept. A new reel is written as HouseStyle writes reels (indent 1, `": "`, `\u` escapes) with a newline at the end.
- **staging/1 refused.** A staging/1 reel, or a staging/2 reel with no framed place, doesn't open in the maker; one plain line says why and that File ▸ Open… plays it.
- **Protected reels.** A reel inside a `.stagedreel` or the app bundle (`ReelDraft.savesAsCopy`, symlinks followed) opens, but the document drops its file URL, so Save asks where to put a copy and a pack or the app is never written.
- **The Mac's catalogues.** `HouseReel.catalogues` is set once, in `StagedApp.init`, to `HouseReel.macCatalogues(resources:store:)`: `<Resources>/catalogue` (the bundled house stock), then `<store>/Catalogue` (every installed and bundled pack's stock). Closes BACKLOG `ht1-catalogues-unset`.
- **A new reel** has one scene, `scene-1`, at place `street` (frame `street`, time `day`), no actors, and one house-stock piece, `stock/settings/lamp-post` at x 900, y 1600: HouseReel leaves out a scene with nothing in it, so an empty scene would fail the check.
- **Scene edits.** Place: one of the reel's places, or New Place with a frame from the format's three, by day. Time: the format's seven, or the place's own (the scene's `time` key removed). Name: the scene's `title` (empty removes it). Add Scene: after the chosen one, on its set (its place, and its `camera` and `pieces` copied as written), with no actors, actions, cards or captions. Duplicate copies the whole scene with a new id. A reel keeps at least one scene.
- **Drawing and the check.** The window draws through `HouseReel.image(scene:t:width:pans:)` and times scenes with `StageTimeline` (at least 1 s each), as `StageRunner` and the player do; no second renderer. The live check is `HouseReel.check` on the reel's text (`HouseReel.init(data:reelDir:)`, split out of `init(path:)` with no change to what it reads), run on one background queue (`ReelCheckQueue`); a request replaced before it starts never runs, and only the newest result is shown. The check's opened reel is what the window draws. Thread safety (from the review): the house reel path (HouseReel, HouseScene, HouseRecipe and their drawing) has no shared mutable state except `HouseReel.catalogues`, written once at launch before any check; the staging/1 caches in Printshop aren't touched. HT1's export already draws house reels on a concurrent queue (D-0060). A reel is built and checked on the queue, then only drawn on the main thread. Not run under Thread Sanitizer. The check takes 0.5 s for Street Scene in full (45 scenes; `StageRender --check`, load average about 37), so edits aren't debounced.

**Why:** The owner's plan (REEL-MAKER-PLAN): the `.reel` file is the source, hand-written reels keep working and an unchanged save gives the same bytes. A tree of the text is the only way to keep unknown keys and hand formatting through an edit; JSONSerialization loses key order, number spelling and layout.
**Alternatives:** DocumentGroup (fights the single-window app); JSONSerialization or Codable with re-pretty-printing (reorders keys and reformats hand-written reels; the brief's stop point); opening staging/1 read-only (more UI for reels that can't be edited anyway); an empty new scene (fails the check).
**Consequences:** A reel saved as a copy from inside a pack keeps its relative `catalogue` path, which may not resolve from the new place; the check says so. `StageRender --check` doesn't set the Mac's catalogues, so a reel with no `catalogue` key finds no house stock on the command line (BACKLOG `rm1-render-catalogues`). File ▸ Export as Web Page… still exports the player's reel, not the reel maker's.
**Verified:** see the RM1 hand-back. The pack-and-bundle save-as-copy rule is `ReelDraft.savesAsCopy`, tested (a pack's reel, a reel in the app, a link into a pack, a reel of your own, a look-alike path). File ▸ Edit in Reel Maker opened Plan 9's summary from the player as a copy; Finder's open of a `.reel` went to the player. Every bundled house reel (the nine productions, both packs' four lengths, the example) and a hand-written reel round-trip byte for byte; each edit and its undo restore the bytes; in the Debug app an unchanged save and an Add Scene then Undo then Save left a copy of Street Scene's abridged cut byte-identical.

## D-0062 — The reel maker's stage for pieces: the library, bands from the drop point, the overlay, hit-testing (RM2)

Date: 2026-12-23
Status: Implemented
Approval: Agent-selected, not user-approved (the owner's design talk of 2026-12-23 chose building scenes on the stage, with a library and an inspector; the choices below are the lead's; the owner accepted the four looks in deck rm2-stage-2026-12-23, 2026-12-23, no notes)
Made by: lead (Staged Coding, chunk RM2)

**Decision:**
- **The library panel** sits under the scene list. It is the Catalogue's data (`CatalogueBrowser.load`, read once, off the main thread): house stock first, then the stock of the reels on this Mac, with a search by name. It shows settings and interiors only: pieces, the things that don't act. People and animals join scenes as actors (RM3); the house productions' own drawings are left out, as a reel you make uses stock. A drawing that carries a licence shows a `c.circle` mark and "(licensed)" in its name, with a tooltip and an inspector line saying a reel that uses it can't be exported as a web page or shared (HT1's rule, `ReelExportSource.licenceRefusal`, unchanged). A drawing can be dragged onto the stage, double-clicked, or put there with Add to Stage from its menu.
- **Where a drop lands.** The drop point is the drawing's foot: its middle at the point's x, its ground line at the point's y. A house reel writes a piece's place as `x` (left edge) and `y` (ground line) and has no `band` field, so no band is ever written: the band is read from `y` by FORMAT-2 §2.2's table, and the maker uses it only to settle `y`. A line band puts the foot on its line (a street's back line 1450 and kerb 1690, a room's floor line against the wall at 1660, the open country's horizon 1450); a strip band keeps the y (a street's walk and road, a room's wall and floor, the open country's ground and near). A drop above the first band goes onto it (a room's wall keeps its height, up to 1300), and nothing stands nearer than 1900. The boundaries are in `StageBands`: street back < 1455 ≤ walk < 1685 ≤ kerb < 1695 ≤ road; room wall < 1652 ≤ back < 1668 ≤ floor; open far < 1460 ≤ ground < 1695 ≤ near. A drag ends with the same rule; the arrow keys move exactly (5 house units, 50 with ⇧) with no band applied. The inspector's Band menu moves `y` to a band's line, or to a strip's middle when the piece isn't on it. A drop while the scene's card shows is refused with a line under the stage; a scene that isn't drawn takes a drop in the middle of the view, on the frame's main band.
- **What is written.** A new piece is `{ "use", "x", "y" }`, whole house units, at the end of the scene's `pieces` (so it is drawn over others at the same depth), laid out like the piece before it: on one line, with the same gaps, next to a one-line piece. The inspector edits `id`, `variant` (the drawing's variant steps, then a person's clothes), `x`, `y`, band (as `y`), `on` (a named piece before it) and `sink`, `layer`, `scale`, `lean`, `flip`, `glow` and `solid`. `skip`, `head` and `far` are kept as written and listed as kept (`far` draws nothing in 1.0). False for `flip`, `glow` and `solid`, 1 for `scale`, 0 for `lean` and an empty name remove the key. A new key goes in `HouseReel.pieceKeys` order among the keys present (`ReelSource.set` gained `before:`); a fractional number is Swift's shortest form (`ReelSource.Value.double`). Each change is one edit (undoable, with the chosen piece restored); a move is one edit at the end of the drag. A typed X or Y is a whole house unit within ±100000 (`ReelDraft.unit`, which never traps); a typed number beyond that is refused with a beep, and one that shows the same as the written value is no edit. A scene-level edit lets the chosen piece go.
- **The selection outline** is the window's own SwiftUI overlay over the stage picture: an accent dashed line over a white one, with corner handles, so it isn't told by colour alone. The picture comes from `HouseReel.image` as before and never depends on the selection, so the outline can't reach a saved file, the player or an export.
- **Hit-testing.** `HouseReel.layout(scene:t:pans:)` lays the scene's pieces out as the frame draws them: the same view, each piece's marks from the same `HouseScene.item` drawing, in the frame's order (layer, then ground line, then the file's order), with `on` resolved and picked-up pieces hidden. A click chooses the topmost piece whose drawn shapes hold the point or come within about four pixels of it (so a thin lamp-post pole wins over the house front behind it); failing that, the topmost whose bounds, grown the same, hold it. While a check is running the drawn reel is older than the draft, so there is no outline, click or drag until it catches up; a drop maps through the last view. People and animals (actors) are not hit-tested and don't hide a piece from a click. To map pieces back to the file, the loader now keeps each kept piece's index in `pieces` and its resolved ground line in the scene's plan (`pieceSources`, `pieceGrounds`); nothing draws from them. No drawing code changed.
- **The check.** A check line naming a piece (`scene <id> piece <id or number>`) chooses its scene and that piece when clicked; the inspector shows a piece the check left out, with "Not drawn".

**Why:** The owner chose to build scenes on the stage. FORMAT-2 §2.2's bands are the natural words for where things stand, but house reels (staging/2 as built, D-0025) place pieces by `x` and `y` only; writing a `band` key would be a format change and the check would report it. Reading the band from `y` keeps every reel the maker writes plain to the format, lets the user put a thing anywhere, and still gives drops a sensible footing.
**Alternatives:** A `band` key on pieces (a format change; the brief's stop point); snapping every drop to a band's middle (loses the free position the format allows); hit-testing by recipe bounds alone (a big building's empty corners would take clicks meant for what's behind them; the drawn shapes decide first); drawing the outline into the picture (it could leak into a still or an export).
**Consequences:** The room's back line is the house wall line (1660), not FORMAT-2's 1690, because the house room's wall meets the floor at 1660. A piece's place in the file decides ties in draw order, as before. A reel with its own `catalogue` key draws only from that folder, so a library drawing it lacks is reported by the check and left out. Dropping a person or an animal waits for RM3.
**Verified:** see the RM2 hand-back. The independent review's findings F1 to F5, F7, F8, F10, F11 and F12 were fixed; F6 (layout cost on scrubbing), F9 (a check line's piece number after an earlier piece is left out) and F13 are in BACKLOG.

## D-0063 — The reel maker's cast: house actors, starts, Go to adding actions at the end, delete with what goes (RM3)

Date: 2026-12-23
Status: Implemented
Approval: Agent-selected, not user-approved (the owner's design talk of 2026-12-23 chose building scenes on the stage and clicking to set where people walk or sit; the PM agreed the house fields, no window target, the doorstep sit and the lane snap in place of the brief's FORMAT-2 §4.3 and §5, with no format change, 2026-12-23; the rest are the lead's; the owner accepted the four looks in deck rm3-cast-2026-12-23, 2026-12-23, no notes)
Made by: lead (Staged Coding, chunk RM3)

**Decision:**
- **House actors, not cast blocks.** FORMAT-2 §5's cast blocks (`cast`, `preset`, `topStyle`, `hat`, `carrying`, `kind: dog`, a vehicle's `vehicle`, `age`, `body`, `livery`) and §4.3's `window` are not house-reel fields: house reels (staging/2 with framed places, D-0025) refuse them. The maker writes only what a house actor has (`HouseReel.actorKeys`). The cast inspector edits the actor's name (its key in `actors`), its drawing (`use`, another drawing of the same kind from the library: a person for a person, an animal for an animal, a vehicle for a vehicle), its look (`variant`: clothes, or a vehicle's livery such as `POLICE` or `AMBULANCE`), a person's head (`head`: `skin`, hair `top`, `moustache`, `child`, hair `colour`, each from the house head's closed lists, and a flag is written only when it differs from the drawing's own), what it holds (`holds.use`, an interiors drawing), its size, layer and glow, a vehicle's `driver` (a person in the scene), and its start. `far`, and head or holds fields it doesn't show, are kept and listed as kept.
- **The start.** A dropped actor's start is the scene's `start` entry by its name, `[x, y]`: the drawing's left edge and its ground line, as a piece's `x` and `y` are, so the drawing's middle is at the drop point. A person's or an animal's y follows RM2's band rule. The inspector also offers "On <piece>" (`{ "on": id }`, with an `x` once moved) and "Inside" (no entry, for a driver or a rider). A move or a nudge changes only the start; one `on` a piece moves only along.
- **A vehicle stands on the road.** A vehicle dropped or dragged anywhere but the road (y 1700 to 1880 on a street, or a place's env road) goes to the nearest lane (far 1760, near 1840; a tie goes to the far lane, as a drive picks it), and a line under the stage says so. `--check` doesn't move a vehicle's start and isn't changed. A vehicle in the library also has **Add as a Piece That Stays Put**, for a parked car as scenery (RM2's behaviour); a plain drop makes it an actor.
- **Go to adds one action at the end.** With an actor chosen, Go to turns a click into one action at the end of the scene's `actions` list. A house scene runs each actor's actions in turn, on its own clock, so that makes it that actor's last action. A click on a seat (an interiors drawing, or a prop that isn't cast, a setting or an animal) adds `{ "actor", "verb": "sit", "on": <id> }`, and a seat with no `id` gets one (its drawing's name, numbered) in the same edit. A click on another actor that is a vehicle adds `board` with `into`. A click anywhere else adds `walk` with `to: [x, y]`, the same point a start is written with, so the walker stands with its middle on the click, its y by the band rule. For a vehicle, a click adds `drive` with `to: x`, along its lane. No `seconds` or other timing is written: the format's defaults hold until RM4's timeline. **Sit Down Here** adds a `sit` with no `on` (on the ground where they are). In the inspector's list, each action can be removed, or have its target changed by a click of the same kind. There is no window target: house drawings have no window spots and house reels have no `window` verb (BACKLOG `rm3-window-target`, a format change for the owner).
- **Delete with what goes.** Deleting an actor removes its entry, its start, its own actions, and the `driver` of each vehicle it drives. When any of that, or another action or mark naming it, is there, the window asks first and says so: "Its 3 actions go with it. old-car loses its driver. One other action or mark names robin; it stays, and the check will list it. You can undo this." Other actions and marks that name it stay as written.
- **Renaming** an actor renames every place the scene names it: its start, its actions' `actor`, a say's or a give's `to`, a board's `into`, an alight's `from`, a vehicle's `driver`, a mark's `actor`, a camera's `fit`. A name that is empty, or is another actor's or a piece's, is refused with a beep.
- **Hit-testing over actors.** `HouseReel.layout` now lays out actors too, where they are at the play head, from the same items the frame is drawn from (`HouseReel.frameItems`, taken out of `render` with no change to what it does). Pieces and actors are tested together in the frame's paint order, so the topmost wins. A rider inside a vehicle is hidden and can't be hit. The loader keeps each kept piece's seat flag and the scene's road for the layout (`pieceSeats`, `road`); nothing draws from them.
- **The Go to overlay** is the window's own drawing over the stage: a light wash, seats and vehicles boxed and labelled ("Sit on sofa", "Board old-car"), a vehicle's two lanes as dashed lines, and the chosen actor's walk and drive targets as numbered dots. It is never in a saved, played or exported picture.
- **The check.** A check line naming an actor (`scene <id> actor <name>`, with or without `action <n>`, the n-th of that actor's own actions) or a scene's action (`scene <id> action <n>`) chooses that scene and actor when clicked.

**Why:** House reels are the only reels the maker edits (D-0061), and the brief's rule is that the maker writes only fields the format has. Their actors are drawings with a few fields, so the inspector shows those fields and nothing invented. Adding at the end keeps each click one plain action, with its order clear and no timing choices, which belong to RM4. Writing a walk's target as the start's own point means the format's x and y mean the same thing everywhere an actor stands.
**Alternatives:** FORMAT-2 §5 cast blocks (house reels refuse them: a format change); a window target with invented spots (no format for it); a walk target as the walker's middle (not what the engine reads: `to` is the drawing's left edge); inserting a click's action after the play head (a timing choice: RM4); deleting the actions and marks that name a removed actor (they belong to other actors; the check lists them instead); snapping a vehicle's start in `--check` (the brief kept `--check` unchanged).
**Consequences:** A hand-written vehicle start off the road isn't reported. A Go to click's walk ends where the click was, but when it happens is set by the other actions' default lengths until RM4. Moving an actor moves its start; its walk targets stay where they were.
- **Review fixes:** the width a click and a start `on` a piece use is the drawing's own (the loader's), never the box drawn at the play head; an animal only walks (no seat or vehicle target); a flying drawing has no Go to target; deleting a vehicle names the people who start inside it; a leftover `start` entry's name is taken.
**Verified:** see the RM3 hand-back. Owner deck rm3-cast-2026-12-23: the library, the cast inspector, the Go to overlay and the scene played back, all accepted.

## D-0064 — Long card titles, all one size: 160 characters, fitted by the title's size alone (CT1)

Date: 2026-12-23
Status: Implemented
Approval: Agent-selected, not user-approved (the owner chose "All one size, large" and "Start CT1", 2026-12-23; the 160 limit was the brief's; the fitting rule, its steps, its floor and the note are the lead's; the owner accepted the four looks in deck ct1-long-titles-2026-12-23, 2026-12-23, no notes)
Made by: lead (Staged Coding, chunk CT1)

**Decision:**
- **160 characters.** A card's `title`, on a scene's `card` and on the reel's `opening`, may run to 160 characters (`HouseText.maxTitleChars`, was 60). `--check` reports a longer one ("opening title is longer than 160 characters; the rest is left out", or "scene <id>: card title …") and the rest is left out, as before. A reel's own `title`, used for a plain opening card beside a rights notice, is cut at the same 160.
- **A title of 60 or fewer is never fitted.** It takes the layout path it always had: 2.6 letters, at most 4 lines, and (with a rights notice) D-0058's uniform scales. `HouseText.shortTitleChars = 60` is the switch, so older reels draw from the same code, unchanged by construction.
- **A longer title is fitted.** It wraps at word breaks at its own size (2.6 letters), centred, to at most 12 lines (`maxLongTitleLines`). The block (title, the gap, the lines, any notice) must lie one letter inside the border at the top and bottom (`HouseText.cardRoom`). If it doesn't, only the title's size steps down through `titleScales` (1, 0.95, … 0.5), rewrapped at each, every title line at the one size; the card's lines keep 1.3 letters. The first step that fits is used, so the title is made smaller only as far as it must.
- **The floor is the lines' size.** The last step, 0.5, puts the title at 1.3 letters, the size of the card's lines. At 16:9 and at 4:3 every card the format allows fits above it: the fullest, 160 characters with three 80-character lines, lands at 0.55 at 16:9. A card with a rights notice that still doesn't fit then takes D-0058's `noticeScales` for its letters, the title trying its steps again at each (so with a notice, "only as far as it must" is per notice scale, and the floor is the lines' size at that scale). A step is taken only if it keeps every word of the title: a step whose wrap reaches the 12-line cap and cuts words doesn't count.
- **Beyond the floor**, which only a frame far wider than tall reaches (a scene with no camera, such as 1800 by 352), the card is drawn at the floor, centred, and may run past the border. `CardLayout.fits` is false, and `--check` gives a note, not a problem: "note: scene <id>: card does not fit inside its border, even with the title at the size of its lines; it may run past the border, so shorten the title or the lines".
- **One layout everywhere.** The player, StageRender's stills, the reel maker's stage (through `HouseReel.render`) and the web export (the exporter turns the same `HouseText.cardLayout` into SVG text, and the page's player only shows that SVG) all take `HouseText.cardLayout`. Each placed line now says whether it is title, line or notice (`PlacedCardLine.part`); nothing draws from it.

**Why:** The owner saw a Plan 9 bridge drawn in two sizes because the 60-character cap made HouseStyle's converter split it into a title and a small line. The owner chose the whole sentence as the title, all one size. Stepping only the title keeps the lines readable and the sentence even. A gate on the length, not on the fit, is what makes old titles draw exactly as before. Without it, a 60-character title with three long lines that already runs close to the border could change.
**Alternatives:** fitting every card that doesn't fit, any length (could change existing stills); scaling the whole card, lines too, as D-0058 does for a notice (the lines would shrink with the title); a continuous size solve (steps are simpler to reason about and test, and a 0.05 step is a small change); a problem rather than a note beyond the floor (balloons that can't fit are a note too, and the card is still drawn whole).
**Consequences:** HouseStyle's converter can put a whole bridge in the title (HS12); FORMAT-2 §8's limit is HouseStyle's to change. A title of 60 or fewer that runs past the border with three long lines is still not reported (as before). A long title in a wide frame without a camera gets a note.
**Verified:** see the CT1 hand-back. Owner deck ct1-long-titles-2026-12-23: the Plan 9 card whole, a 160-character title, a long title with two lines, and the web page, all accepted. Twelve cards with titles of 60 or fewer, at 16:9, 4:3 and a far-wide view, draw the same pixels as `a81bf3f` (FNV-1a hashes from that build, in `HouseCardTitleTests`); parity 744 of 744.

## D-0065 — The reel maker's timeline: bars read from the player's clock, waits as the only gap, what a drag writes (RM4)

Date: 2026-12-23
Status: Implemented
Approval: User-approved (works, 2026-12-24) (the owner's design talk of 2026-12-23 chose a timeline with bars; the refusal for a seated actor is the PM's choice, and the owner closed `after` waits for house reels on 2026-12-23: "i feel like not allowing wait times keeps things moving"; the rest are the lead's)
Made by: lead (Staged Coding, chunk RM4)

**Decision:**
- **The clock is the house reel's own.** House reels have no `order`, `with`, `after` or `id` on actions (`HouseReel.actionKeys`): each actor runs through its own actions in turn, from 0, on its own clock. An action lasts its `seconds`, else 3 s, else (a `say` or `think`) its reading time; one the reel leaves out takes no time. The owner chose to keep it so: no `after` waits in house reels.
- **Bars are read, never worked out.** A bar runs from the first to the last moment of the segments the frame is drawn from for that action (each segment carries its action's number), plus the scene's card and the reel's opening, on the play head's clock. So the bars are the player's own times; `HouseReel.swift` is unchanged. An offstage voice, which has no segments, is timed by the loader's own rule (seconds, else reading time, in turn), and tested against the balloons it shows. A left-out action is a thin red mark at its turn.
- **How each kind of timing is shown:** every start is in turn, so each bar butts against the actor's previous one; a written `seconds` has a solid end and a default length (3 s, or the reading time) a dashed end, and the tooltip says which; a wait is a pale hatched bar labelled "wait"; a `say` or `think` bar is yellow and shows its words; an action the check names has a red outline and a warning sign; the card and the opening are a grey "Card" band on the ruler.
- **A wait is the only gap.** A wait is a `stand` (or `wait`, `pause`, `stay`) with no keys but `actor`, `verb`, `seconds`, `pose` and `facing`, or a rolling vehicle's `stop` with no `pose`. A new wait is `{ "actor": …, "verb": "stand", "seconds": s }` (a vehicle: `"stop"`), laid out like its neighbours, with the `pose` of the action before it copied so the picture holds.
- **What a drag writes.** Everything the timeline writes is snapped to a tenth of a second.
  - *Its end* (resize): the action's `seconds`, at least a tenth (a wait may come to nothing and is then taken out as below). A wait right after it gives or takes the difference, so later bars stay put while it lasts; a plain wait (only `actor`, `verb`, `seconds`) that comes to 0 is taken out. Without a wait after, later bars follow.
  - *The bar* (move): the wait before it changes (taken out at 0 when plain, else `seconds: 0`), or a new one is put in just before it in `actions`. The wait after it gives or takes the difference, as above.
  - *Refused, with a beep and a line under the stage:* a move to before the end of the actor's previous action that isn't a wait ("<name>'s actions run in turn: this one can't start before the one before it ends."); moving a wait (it can be resized or deleted); dragging a left-out action; a wait growing past 3600 s, before or after the bar; moving an offstage voice's line (a voice isn't in the scene, so it has no wait; its lines can be lengthened) or an actor that isn't drawn; any drag while the check is catching up (the bars are older than the text); and **a new wait for a seated actor** ("<name> is seated; a wait would stand them up. Lengthen the sit, or add a Stand first."), since a `stand` stands a sitter up (FORMAT-2 §4.1). Seated follows HouseReel's person build: a sit seats them; a stand, a walk, a board, an alight, a climb or a fly stands them up, and so does any other verb with a `pose`; a take or a give, and any other verb with no pose (say, think, eat, use…), keeps them as they were. The sit's own end can be dragged: a sit that doesn't walk then holds them longer.
  - Drags snap to the play head and to other rows' bar ends within 4 points, to time one line after another.
- **Adding at the play head.** The row's + menu (and a right-click on the row) offers the verbs house reels take for the kind: a person walk, sit (here, or on a seat), wait, say, think, take, give, board, alight and climb; an animal walk, sit and wait; a vehicle drive, stop, park and say; a flier fly, wait and say. One that needs a place turns on Go to for that one action. The action goes after the last bar that starts at or before the play head; one that starts at the play head is pushed on. A wait there is split around it, so later actions keep their times while there is room; the rest of the wait carries the new action's own pose, and there is none after a new sit (a stand would undo it). After the actor's last action a wait fills the gap, except for someone seated, whose action then starts when the last one ends. A say or think asks for its words. No `seconds` is written.
- **Choosing and deleting.** A click chooses a bar, its actor and its action (the inspector's action list does too, and the timeline scrolls to it). The inspector shows the action's time, its `seconds` (empty: the default; **Default** takes it out), a say's or think's words, and the keys it keeps. Delete, with a bar chosen, removes its action, not its actor; later bars follow. Each edit is one undoable edit through the document.
- **The ruler replaces RM1's slider** as the play head: a click or a drag moves it, and the stage draws that moment through the same `image(scene:t:)`. The timeline is the window's own; it is never in a saved, played or exported picture.

**Why:** The owner chose bars. Reading the times from the segments means the bars can't drift from what plays, and leaves the engine alone. Waits are what house reels already use for a pause (over 300 in the bundled reels), so a drag writes nothing new. A wait for someone seated would change the picture, so the drag says why instead.
**Alternatives:** FORMAT-2 §3.1's `after` in house reels (declined by the owner); a `stand` with `pose: sit` to hold a sitter (frees the seat for others: the PM said no); lengthening the action before a gap (slows a walk, keeps a balloon up); a second clock in the maker (could drift from the player's); moving later bars back when a bar moves earlier with no wait after (would need a new wait after it).
**Consequences:** A seated actor's pause can only come from the sit's own length. A gap after a walk or a say is a new `stand`, which eases a posed actor back to standing unless the pose is copied (it is, from the action before). Captions and camera moves aren't on the timeline yet (RM5).
- **Review fixes:** voice lines and undrawn actors can't be moved; seated follows the engine's rule above (it had missed verbs like `use`); no wait after a sit added inside a wait; the wait after a bar can't grow past 3600 s; an action lasts at least a tenth; a new wait copies the pose of the last action that played; the timeline is kept by the draft's revision, not by its bytes.
**Verified:** `scripts/gate.sh` PASS (485 tests, parity 744 of 744); `ReelMakerTimelineTests` (24) including the clock over every bundled house reel's 260 drawn scenes within 0.05 s and byte-identical edit-and-undo; a scene made and timed in the maker saved, reopened, passed `--check` and played as timed; drags and a refusal checked with the mouse in the Debug app; the owner accepted the four-shot deck `rm4-timeline-2026-12-23` on 2026-12-24.

## D-0066 — The house head's grey hair and scar (HH2)

Date: 2026-12-23
Status: Implemented
Approval: Agent-selected, not user-approved (the keys and their look are HouseStyle D-0145, which the owner accepted 4 of 4; this is Staged's port of them)
Made by: lead (Staged Coding, chunk HH2)

**Decision:** `HouseHeadSpec` reads two more optional keys from a recipe's `house_head`, its `variants` and a scene's `head`, as strictly as the others: `"hair": "grey"` (any other value, or a value that isn't text, is refused: "bad house_head hair (only "grey")") and `"scar"`, a boolean. They merge over the plain head as the other fields do. `HouseHead` draws them as `front_head.py` does (HouseStyle D-0145): `HouseHead.grey` (`#b4b2ab`) replaces the house black for the hair shapes, every dome (also under hats) and the moustache; hats, the fedora's band, the antennae and the outline stay the house black (`hat` in the port, as in `front_head.py`). The scar is one open stroke from (−4.4, −2.4) to (−8.4, 1.4) in head units, 1.6 device pixels wide with round caps, drawn last, in the head's skin (already adjusted for the time of day) mixed 70% toward `#8c3a3a` with Python's rounding (halves to even). `HouseHead.Colours` gains `grey` (default `HouseHead.grey`); in a scene it is adjusted for the time of day as a coloured piece is, never glowing and without the black-to-slate lift, as `stage_people.py` passes it. `house-head-refs.py` makes five more references (37 in all). The reference lists the `head` fields for the first time, and the language-model prompt says how to give an older person grey hair and a scar.
**Why:** Ethan Frome's older Ethan, Mattie and Zeena (HouseStyle AD2 round 2). A line-for-line port keeps Staged's heads identical to HouseStyle's, which the golden test holds.
**Alternatives:** Accept any `hair` text and draw only `grey` (as `front_head.py` does; Staged refuses what it doesn't draw, as for `top` and `skin`); a general hair colour (not in HouseStyle's format).
**Consequences:** A reel made for an older Staged that has grey or scarred heads would draw them plain there. The reel maker's cast inspector doesn't show `hair` or `scar`; it keeps them as written (D-0063) (BACKLOG `hh2-inspector-grey-scar`).
**Verified:** see the HH2 hand-back: head golden test 37 of 37, worst 0.0000, 0 differing pixels; the 32 old references regenerate byte-identical and the 5 new ones match HouseStyle's byte for byte; with grey turned off in the port, 4 of the 5 new cases fail (4183 differing pixels), so the test sees it.

## D-0067 — Tests read Staged's bundled copies, never HouseStyle's live files (St-I)

Date: 2026-12-23
Status: Implemented
Approval: Agent-selected, not user-approved (the St-I brief from the PM asked for it; the details are the lead's)
Made by: lead (Staged Coding, chunk St-I)

**Decision:**
- A test that checks a real HouseStyle pack or reel reads the copy Staged bundles (`Resources/Packs/`, `Tests/house/`), with that copy's own numbers. `ReelLengthsTests.testRealPlan9OffersAllFourLengths` now reads `Resources/Packs/Plan 9 from Outer Space.stagedreel` (version 10) and always runs.
- When HouseStyle's live pack is beside the repository, `testHouseStylesLivePlan9MatchesTheBundledCopy` compares the two by file names and SHA-256s only. If they differ, it skips with a message naming both versions and saying to re-copy. It never fails, and it never checks or changes the live pack.
- Plan 9's bundled pack is HouseStyle's version 10, copied byte for byte (the film's own dialogue in place of the OCR'd script, HouseStyle D-0143).

**Why:** HouseStyle rewriting its own pack (HS11) broke every Staged gate, on `main` too, because the test read HouseStyle's live folder with the old version's numbers hard-coded. A gate should only change when Staged's tree changes.
**Alternatives:** keep reading the live pack and update the numbers each time (the next HouseStyle change breaks the gate again); fail on a difference (the same problem); drop the live comparison (a stale copy would go unnoticed outside `chain.py`).
**Consequences:** A new HouseStyle pack reaches Staged only by a re-copy, and the skip message is the reminder. `HouseMotionTests.testPlan9Skeleton` still reads HouseStyle's live `script-draft-ocr-0.2/skeleton.reel` (skipped when it isn't there); HS11 didn't change that draft, so it passes and is left as it is (BACKLOG `test-plan9-skeleton-live`).
**Verified:** see the St-I hand-back.

## D-0068 — Coasting down a slope in house reels (SL1)

Date: 2026-12-23
Status: Implemented
Approval: User-approved (works, 2026-12-23): the owner accepted the run to rest (deck `sl1-coast-2-2026-12-23`, on a filled hill) and the cut run (deck `sl1-coast-2026-12-23`) in the Debug player. Not seen in use, so still the lead's: the choices no clip shows (a written line's layer left to the author, the coaster refusing other verbs, the problems' wording, the 200 cap)
Made by: lead (Staged Coding, chunk SL1), from the proposal the PM approved

**Decision:** House reels play a new vehicle verb, `coast`: a vehicle (a sled) runs down a slope's line with its riders seated on it. It draws only the motion: no stop against anything, no strike, no hurt.
- **The words:** `{ "actor": <vehicle>, "verb": "coast", "down": <slope>, "riders": [names], "to": <x>, "ends": "rest" | "cut", "seconds": n }`, read only as written. `down` is a piece whose drawing has a `slope` block, or a line written in scene units, `[[x, y], …]`, top first, 2 to 16 points. `to` is an x on the slope (default: the foot). `ends` defaults to `rest`.
- **The drawing's `slope` block** (new in house-recipe/1): `"slope": { "line": [[x, y], …] }`, canvas units, along the surface, top first, 2 to 16 points, read strictly (no other key) on any kind. Placed as the piece is (left edge at x, ground line at y, scale, flipped across its own span); a piece's `lean` and `rotate` are ignored.
- **The run:** the sled starts where it is, put on the nearest point of the line (a note past 20 units), and its runners' middle follows the line to `to`. It is turned to the line's slant across its own length there (the chord between the points half its width either side), about that middle. Distance covered: `cut`, u² (speeding up the whole way); `rest`, u²/0.75 to three quarters of the time, then 1 − (1 − u)²/0.25, slowing to a stop with no jolt where the two meet. After it, the sled holds still where it stopped, still slanted.
- **`cut`:** the coast must be the last thing in its scene (nothing in the scene runs past its end); otherwise `--check` reports it. So the scene cuts away on a frame where the sled is still moving, and no frame shows it stopped short.
- **Riders:** people in the scene, front first, seated (the house sit pose) facing the way it goes. Their hips are spaced along the sled: n riders, a space of width / (n + 0.5), the front hip three quarters of a space from the front. Each sits with the underside of the thigh (the legs' pivots, lowered by the sit pose's drop, plus half the leg's width) on the drawing's top. They are turned with the sled about the same point and drawn a quarter layer above it. They board at the run's start wherever they are (a note past 40 units); say, think and waits keep them seated; a move before the run ends is reported and left out; a move after it stands them up where the sled stopped (the slant snaps level as they stand). A rider inside a vehicle or on a ladder then, or already on another run, is left off with a problem. Balloons point at the turned head.
- **Layers:** with a slope piece, the sled is drawn at that piece's layer + 0.5 when its own isn't above (as a climber in front of its ladder, D-0056). With a written line, the author gives the sled a `layer`.
- **The coaster's other verbs:** a vehicle with a `coast` in its scene is played by the coaster: it may also say, think and wait; anything else there (a drive, a walk) is reported and left out. A vehicle without a `coast` plays as before.
- **The frame keeps one size:** a sled and its riders are laid out at the highest point they reach in the scene, and a `fit` camera that names one counts the whole run (as fliers, D-0057).
- **`--check`:** problems for a coast by a person or a flier, a missing or unreadable `down`, a piece that isn't in the scene or has no slope, a line whose foot isn't below its top, a `to` that isn't on the slope below the start (or a run that wouldn't go downhill), riders that aren't a list of names, a rider named twice, one who isn't an actor or isn't a person, a bad `ends`, a `cut` that isn't last, `down`, `riders` or `ends` on another verb, a `pose` on a coast, and the riders' problems above. Notes for a start off the line, a rider far from the sled, under 45 units of sled a rider, and a slope steeper than 35° anywhere. At most 200 coasts in a reel.
- **The reel maker** (RM3) keeps a `coast` it doesn't edit, lists it by its verb and saves it as written; it adds no coast itself. Renaming an actor there doesn't yet rename them in a coast's `riders` (BACKLOG `rm-coast-riders`).

**Why:** SL1 (`SL1-BRIEF.md`): Ethan Frome's sled run (u39) needs a ride down a hill; no house verb moved riders down a slope. The owner chose a new Staged move; the PM approved this shape on 2026-12-23. The run that ends at the elm is the story's suicide attempt: the owner chose a content note on the opening card, and this verb makes only the motion, with `cut` so the reel cuts away before anything is struck.
**Alternatives:** `fly` with `land` along a slanted line (it tilts only 6°, eases in and out, and hovers); a new frame band or `env` for slopes (a frame change; a piece says it more simply); finding the slope from the drawing's outline (guesswork, and HouseStyle's composer would have to guess the same); riders `board`ing the sled (vehicles hide their riders or show only heads); a sled pose with the legs forward (a new look; the brief named the sit pose).
**Consequences:**
- HouseStyle adds the `slope` block to its catalogue format and `catalogue.py`, and draws the Ethan Frome slope with one (AD2 round 4). Its composer needs nothing for the motion.
- A rider's slant snaps level when they stand up off a sled. Riders' legs hang down in the sit pose, over the front of the sled.
- `Seg` gains a `coast`; `Run` carries the line; HouseScene reads a private `_pivot` item key beside `_tilt`.
- From the independent review: one action that spans two runs rides each in turn; a `pose` on a rider's say, think or wait is reported; notes for a coast of 0 seconds and for a line that turns back up or back across. Left as known: a wheeled vehicle that coasts turns its wheels at an even pace; a rider moved from one sled to another gets no distance note; the flip a give lends is skipped while seated on a sled.
**Verified:**
- `HouseCoastTests` (14 tests) on `sl1-coast` and `sl1-problems`: the speed (cut u², rest continuous, at rest at the end); the runners' middle on the line at 51 moments; the slant and pivot; the frame one size; riders seated over their seats, turned and drawn over the sled; drawn, the rider's thigh underside within 4 units of the sled's top; the end held still; Kai seated through a say, then standing to walk; the cut ending the scene still speeding up; a slope piece placed and flipped as its piece; the recipe block read strictly; a run down to the left; one wait over two runs; all 29 planted problems and the notes; the 200 cap; no other house reel coasts or turns.
- Break and undo: with the cut linear, the riders' layer dropped and the two-run fix undone, 4 of 14 tests failed; restored, all pass.
- `scripts/gate.sh` on the final tree: 460 passed, 0 failed; parity 744 of 744; BUILD SUCCEEDED; gate: PASS.
- House stills at `--samples 10`, `f3f2475`'s release StageRender against this tree's, on the 9 house productions, every test reel in `Tests/house/reels/` but SL1's, and both bundled packs' four lengths: 45 reels, 3420 of 3420 identical.
- An independent review (Sonnet, read-only): no critical or high finding; its medium finding (two runs in one action) fixed, test gaps filled.
- Decks `sl1-coast-2026-12-23` (cut **accepted**; rest **change**: the stand-in hill wasn't filled) and `sl1-coast-2-2026-12-23` (rest on Plan 9's filled cemetery hill **accepted**).

## D-0069 — The reel maker's words and camera: the scene and reel inspector, four timeline rows read from the plan, where new keys go (RM5a)

Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-24) (the PM split RM5 into RM5a and RM5b on 2026-12-24; the choices below are the lead's; the owner accepted the four looks in deck rm5a-words-2026-12-24, no notes)
Made by: lead (Staged Coding, chunk RM5a); built by implementation-specialist (Sonnet)

**Decision:**
- **The inspector with nothing chosen** shows a **Scene | Reel** picker. Scene: the card (title, up to three lines, seconds), the captions (text, at, seconds, sound), the horns marks (actor, from, to), the camera (x, y, w) and its camera moves (at, seconds, where it ends). Reel: the credit, the opening card and the rights notice. A chosen action's inspector gains its own **Caption** (not on say or think, which don't show one) and a **Horns** toggle (a person with a house head only).
- **What is written.** Only keys house reels read (HouseReel's lists). Times to a tenth of a second (whole seconds as whole numbers), camera and pan places in whole house units, w at least 10. Limits as the loader's: titles 160 characters, three lines of 80, captions 200, a notice 400, a card 0.5 to 60 s. A value beyond them is refused with a beep, never cut. A value that reads the same as what is written is no edit (`4.0` is `4`). An empty credit or notice takes the key out, and `rights` goes when nothing is left in it; removing the last caption, mark or camera move takes its list out.
- **Where a new key goes.** A scene's `card`, `captions`, `shots`, `marks` and `camera` go in `HouseReel.sceneKeys` order among the keys the scene has. At the top of the reel the house exporter's order holds: `credit` after the title, `rights` after the credit, `opening` after the rights. Keys in a block go in the format's order (a card's title, lines, seconds; a caption's text, at, seconds, sound; a mark's mark, actor, from, to; a shot's at, pan, seconds).
- **Marks are kept as written.** A mark written `devil-ears` or `anti-halo` keeps that word through every edit. A new mark is `horns`. There is no other mark to choose (the list is closed).
- **A camera move needs a camera.** A scene with no `camera` is framed to fit what is in it, at that shape; a written camera is always 16:9 (w × 9/16, under a 30-unit header). So **Add Camera**, and a camera move added to a scene with none (in the same edit), write the smallest 16:9 camera that holds the whole picture as drawn at the scene's start, with its bottom where that picture's bottom was: more sky above when the picture was wide, a little more at each side (centred) when it was tall. Whole units, rounded so the view never shrinks. Nothing that was in the picture leaves it, but its shape changes. Writing the view at the start as it was, top edge kept, left a blank band below the ground (the independent review's M4; checked in renders). A new move runs from the play head for 4 s (less when the scene ends sooner), to the camera there moved right by half its width. A `fit` camera is shown as written; **Use Numbers** asks first, then replaces it with its view at the start. A shot that is a cut (house reels play none) is kept and can only be removed.
- **Four timeline rows** under the actors: Cards (the opening and the scene's card), Captions, Marks and Camera, each with a **+**. Their times are read from the player's plan, never worked out (D-0065's rule): the loader's caption, mark and pan entries now record where in the text each came from (`source`, or the action a riding one rides on). Nothing draws from these, and `Mark`'s equality ignores them. A caption, mark or move is dragged to change when it starts (a mark keeps its length) and by its end to change its length; a card only by its end. A riding caption or mark moves with its action. An entry the loader leaves out is a thin red mark and can't be dragged. A drag past the scene's edge stops at the edge.
- **The stage follows the camera** at the play head, as before (`pans: true`); the Camera section shows the camera at the play head in numbers.

**Why:** RM5's brief: the words and the camera in the maker, so a reel made by hand needs no text editor. Reading the times from the plan keeps the rows from drifting from what plays, as the action bars don't. The exporter's top-key order keeps a maker-made reel laid out like the house productions.
**Alternatives:** working out caption and pan times in the maker (could drift from the player); `rights` and `opening` in `topKeys` order (after `scenes`, at the far end of a long file); clamping a too-long title to 160 (loses what was typed without saying so); a camera frame dragged on the stage (no such control in the window yet; the numbers and the "now" line do it).
**Consequences:** Adding a camera changes the shape of a camera-less scene's picture (none of 48 camera-less test and bundled scenes is 16:9). A camera-less scene's own frame holds still through the scene in 44 of 47 test and bundled scenes; in the other three (a sit or a rise) it moves by up to 15 units, and the written camera keeps the start's. The adds that read times or the drawn reel (a caption, horns, a camera, a camera move, Use Numbers) wait for the check: while it catches up they beep and say so, and typed text that commits just before one starts a check, so the add needs a second click. Typed fields and plain setters never wait. HouseReel's `Caption`, `Mark` and `Pan` carry fields nothing draws from; parity is unchanged. The app repeats a few of HouseText's limits (HouseText is internal to StageCore), so the two must agree. An opening card with a long notice shows for the notice's reading time when that is longer than its seconds, so dragging its end and back may not give the same bytes; the Seconds field sets it exactly.
**Verified:** `scripts/gate.sh` PASS on the final tree (526 tests, parity 744 of 744, Debug build); `ReelMakerWordsTests`: every edit's exact text and refusals, each edit and drag undone to the same bytes on every bundled house and pack reel, the four rows' times against an independent sum from the text over every bundled reel within 0.05 s, Add Camera over 48 camera-less scenes, and a reel made in the maker that saves, reopens, checks clean and follows its pan. In the Debug app, a short reel made from a new one with a card, a sound caption, an opening with credit and notice, a camera and a camera move saved, passed `StageRender --check` with no problems and played as made. An independent review (Sonnet, read-only), two rounds; every finding fixed or recorded above. The owner accepted all four looks in deck `rm5a-words-2026-12-24` (2026-12-24).

## D-0070 — The reel maker's finishing: which saved reels keep a removed pack's stock, and `coast` in the maker (RM5b)

Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-24) (the choices are the lead's; the owner accepted both looks in deck rm5b-finish-2026-12-24, no notes)
Made by: lead (Staged Coding, chunk RM5b); built by implementation-specialist (Sonnet), with the lead's fixes

**Decision:**
- **Saved reels' uses on pack removal** (BACKLOG `pack-saved-reel-uses`). When the Library removes a pack, it passes `PackStore.remove` the stock ids used by: every reel the reel maker opened (outside a pack or the app) or saved, remembered newest first as paths in the app's defaults (`staged.makerReels`, at most 100); the **Open Recent** reels; the reels opened in the player (`staged.opened`); and the current text of every maker window open at the time, unsaved edits included, except a pack's or the app's own reel. Files inside the store's `Packs/` folder or the app are never read. A file is read only when it exists, is a plain file once any link is followed, and is no bigger than a reel may be; a file that can't be read or isn't JSON adds nothing. A reel with its own `catalogue` key counts too. The ids come from `ReelPack.uses(of:)` (pieces, actors, what they hold). The reading is `SavedReelUses.collect` in StageCore, one file at a time on the remove's background queue; the drafts and the lists are gathered on the main thread first. `PackStore` and its rules are unchanged.
- **What it can't see:** a reel never opened in Staged (written in a text editor and only kept on disk), a reel moved or renamed since it was last opened or saved, one that has dropped off the 100 and off Open Recent, and one on a disk that isn't there. A stock drawing only such a reel uses goes with the pack.
- **`coast` in the maker** (SL1, D-0068; BACKLOG `rm-coast-riders`). Renaming a person renames them in every coast's `riders`. Renaming a piece rewrites every coast `down` in that scene that named the old id, in the same edit (`ReelDraft.renamePiece`); a piece rename still leaves a sit's or climb's `on`, a take's `what` and a start's `on` as written (as RM2 to RM4 did). Any vehicle that doesn't fly has **Coast Down… (click the slope)** on its row's + menu, a sled (`moves_by: "still"`, whose row is a person's row) included; Go to then takes a click on a piece whose drawing has a `slope`, gives that piece an id if it has none, and writes `down` with no `seconds` (the 3 s default). The bar inspector shows the slope (read only), a switch for each person as a rider, **Rest** or **Cut**, and **To**. Riders already written keep their order (front first, as written); a new rider goes behind them in the scene's actor order; none takes the key out. **Rest**, the default, takes `ends` out; an empty **To** takes `to` out. Keys go in `HouseReel.actionKeys` order, so `riders` and `ends` come after `seconds`.
- **Debug only:** `--store <folder>` points every part of the app at another pack store, so removal can be checked without touching the owner's; `--library-remove` takes a pack id; `--maker-coast-riders` and `--maker-coast-ends`.

**Why:** RM5's brief: removing a pack must never drop a drawing a saved reel needs, and the app should say how it finds those reels. Staged isn't sandboxed and has no index of reels on disk; the reels it has touched are the ones it can name without searching the disk. A pack's own reel open in the maker would otherwise keep the whole pack's stock (the independent review's M1). Following a link keeps more rather than less (its M2).
**Alternatives:** searching the disk for `.reel` files (slow, and reads files the owner never showed Staged); Open Recent alone (ten entries, and cleared by the owner); only reels with no `catalogue` key (a reel can name a folder that is a copy; counting them keeps more); giving a still vehicle a vehicle row (changes RM4's wait verb for it, `stop` for `stand`); riders always in the scene's order (rewrites the order the author wrote).
**Consequences:** A pack's stock may stay after removal because a reel that once used it is still remembered, until the reel changes or drops off the lists. Paths of reels the owner opened sit in the app's defaults. A new reel can't coast in this version: no house stock drawing has a slope, and Ethan Frome's slope and sled are that reel's own drawings, which the maker's Library doesn't list.
**Verified:** `scripts/gate.sh` (see RM5b's hand-back); `SavedReelUsesTests` (a saved file and a draft keep their stock through a real `PackStore.remove`; excluded folders, links into them, a `Packs2` sibling, missing, oversized, non-JSON files) and `ReelMakerCoastTests` (each edit's exact text and undo to the same bytes; the click takes only slope pieces); RM4's clock test now covers `sl1-coast.reel` within 0.05 s. In the Debug app with `--store` on a scratch store: Ethan Frome installed, a reel using `stock/settings/grocer-s-shop` opened in the maker, the pack removed: `stock kept 1, dropped 15`, and the grocer's shop stayed in the store's `Catalogue/` (no bundled pack holds it). A coast added through the timeline's add path and Go to on Ethan Frome's slope, riders switched on, saved; `StageRender --check` passed with no problems and the clip plays the run. The + menu itself and typing in **To** were not used by hand. The owner accepted both looks in deck `rm5b-finish-2026-12-24` (the coast added in the maker and played back; a whole short reel made in the maker and played back), 2026-12-24, no notes.

## D-0071 — The player stops itself at a reel's end; the web page's words are black; the export check doesn't stretch (HT2)

Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-24) (the choices are the lead's; the owner accepted all three looks in deck ht2-export-end-2026-12-24, no notes)
Made by: lead (Staged Coding, chunk HT2)

**Decision:**
- **The clock.** The player's clock is `PlayClock` in StageCore: a base time, a start date and a speed, with the time at a date clamped to the reel. Asking it the time changes nothing. `PlayEndTimer` is set from it after every play, pause, seek, speed change and open (`Player.sync()`), due when the clock reaches the end. When it comes, the clock stops at the reel's length (`stopAtEnd`) and `playing` is published false. The picture holds the last frame, the time reads the length, and the button says Play. `Player.now(_:)`, which SwiftUI asks while drawing, no longer changes state: a clock it finds at the end is stopped on the next turn of the main queue, the same stop. A stop that comes a moment early sets itself again.
- **Play at the end** starts the reel again from 0, as it has since 0.1.0 (`PlayClock.play` returns true when it restarted). Kept, as the brief allowed.
- **The page's words are black** (`Export/player.css`, `#stage text{fill:#000}`), because the player and the stills draw them black: CoreText draws a line in the line's own colour, and `HouseText.drawLine`'s plum context fill isn't used. Making them plum everywhere instead would change parity and the look; that is BACKLOG `house-words-plum-or-black`, for the owner.
- **The export check** (`scripts/export-stills.swift`) compares WebKit's still with StageRender's top-left aligned over the pixels both have, never stretching one to the other's size. More than a pixel apart in either direction is still a failure. The tolerance is unchanged (mean ≤ 1.0, ≤ 2% over 32, ≤ 0.1% over 96). `check-export.sh` takes a pack and a length, `--keep <folder>` and `--all`; `scripts/gate.sh` runs `--all` as step 5.
- **Debug only:** `--reel-play` (Play after `--reel-at`) and `--end-probe` (logs `playing` and the button every half second for 8 s without asking the clock; muted like `--selftest`).

**Why:** The owner: "our player keeps running after the reel is done playing". The old clock stopped only when a drawn frame asked for a time past the end, from inside SwiftUI's drawing. When nothing was drawing, the player stayed `playing` indefinitely (reproduced: still `playing=true` 5 s after SL1's 13.5 s reel ended, with no stop logged). The page's plum words failed check-export on Plan 9's trailer card. Street Scene's opening card failed on the same plum, plus the stretch: its frame is 762.5 CSS pixels tall, and WebKit's still comes back a row short.
**Alternatives:** a repeating timer while playing (wakes 12 times a second for nothing); keeping the stop in `now(_:)` and adding a timer beside it (two stops that change state from inside drawing); Play at the end staying at the end (changes a control); raising the check's tolerance (forbidden by the brief, and wrong: the pictures match when aligned); cropping WebKit's still to the reference's size in the page (changes the page).
**Consequences:** The stop is one `DispatchWorkItem` on the main queue, due on wall time (a Mac that sleeps through the end stops on waking), cancelled and set again by every control. Card, caption and balloon words on every exported page are black. check-export adds about 90 s to the gate (three trailers and the app's three exports, under a load average near 9).
**Verified:** `PlayEndAndPageTextTests` (10 tests). The colour test fails against the old stylesheet (`("#2a1633") is not equal to ("#000000")`). The clock tests cover the clamp, when the end is due at 1× and 2× and after a seek, the hold at the end, Play at the end restarting, the stop coming with nothing asking the time, a pause cancelling it, and SL1's coast-cut reel drawing its last frame at its length. In the Debug app, the end probe before and after (see HT2's hand-back), and `--selftest` on the base commit's build and on this one: the same log apart from 10 ms of timing. `check-export.sh --all`: PASS on Plan 9, Street Scene and Ethan Frome. On screen in the Debug app: SL1's reel started at 10.5 s with Play pressed stopped by itself 3.0 s later (`clock reached the end at 13.50 s; stopped`), holding the last frame with 14 / 14 s and Play showing; Play there restarted from 0. The player's Plan 9 card and Street Scene opening card draw black, as the page now does. The owner accepted all three in deck `ht2-export-end-2026-12-24`, 2026-12-24, no notes.

## D-0072 — Words on signs: a drawing names its boards, a reel gives them words, Staged letters them (SG1)

Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-24): the owner accepted all four looks in deck `sg1-signs-2026-12-24` (three fronts named, a long name at its smallest size, a flipped front, dark boards at night), no notes; the shape is FORMAT-2 §17 as the PM approved it. Not seen in use, so still the lead's: the problems' wording, the 8-unit note, the reel maker's Sign field (read in code and tested in StageCore, not clicked)
Made by: lead (Staged Coding, chunk SG1), from the proposal the PM approved

**Decision:** House drawings still carry no words (FORMAT-2 §3.3). A drawing names its sign boards; a reel's piece gives a board its words; Staged letters them, and HouseStyle's composer letters frames by the same rule.
- **The recipe block** (new in house-recipe/1, §17.1): `"sign": { "boards": [ { "box": [x, y, w, h], "colour": "body" } ] }`, canvas units, read strictly on any kind: 1 to 4 boards in reading order; `box` is the inner panel (four finite numbers, `h` at least 10, `w` at least `h`, inside the canvas); `colour` is `body` (the default), `accent` or `black`, named, never sampled from the picture. Anything else refuses the drawing.
- **The reel key** (§17.2): a piece's `sign`, a string for the first board or a list of strings board by board (`""` leaves a board blank). Pieces only; an actor's `sign` is reported as an unused key.
- **The lettering** (§17.3): Courier Prime Regular 3.018 (the bundled `CourierPrime-Regular.ttf`, unitsPerEm 2048, every glyph advancing 1228, capitals 1187), drawn as glyph outlines, one line, no kerning. Largest size: capitals half the box's height; fitted: `min(S, (w − h/2) / (advance × n))`; smallest `S/2`. Centred across by the advance width, capitals centred on the box's middle. Words too long at the smallest size are not drawn; nothing is cut. If the bundled face can't be loaded, no sign is drawn (never another face).
- **Colour:** ink `#222222` or paper `#f4efe1`, whichever has the higher WCAG contrast with the board's own colour (tie: ink), then lit by the scene as the board is (`HouseWorld.env`, glowing only with the piece's `glow`; a `LIT` variant doesn't light it).
- **Never mirrored:** the box is mirrored across the drawing's span with a flipped piece and the words laid out again in it; a `lean` (and a flier's tilt or a coast's turn) turns the words with the board.
- **The layer:** the words are the piece's last marks (part `sign`), so over the board and under anything drawn after the piece.
- **`--check`** (§17.4): problems for a `sign` that isn't words or a list of words, `""` alone, more words than boards, a drawing with no boards, over 40 characters, a character outside the allowed set, a space at an end or two in a row, and words too long at the smallest size (naming the most that fit). Notes: capitals under 8 scene units tall, every board blank. A sign with a problem isn't drawn.
- **Characters:** printable ASCII, U+00A1–U+017F but the soft hyphen and the three Courier Prime lacks (ĸ U+0138, ŉ U+0149, ſ U+017F), and ‘ ’ “ ” – — €. The proposal listed U+00A1–U+017F whole; the PM asked to drop any the face lacks.
- **The reel maker:** the piece inspector shows a Sign field per board when the drawing has boards (or the piece has words). Typing commits on Return or leaving the field, as one undoable "Change Sign"; one board's words are written as a string, more as a list, none removes the key (`ReelDraft.setSign`).

**Why:** SG1 (`SG1-BRIEF.md`): the owner asked for store names on HS10's blank boards. Words in the reel keep one drawing for every story. Glyph outlines are ordinary marks, so the player, StageRender's stills and the web export draw the same shapes with nothing new in `player.js`.
**Alternatives:** words drawn into recipes (breaks §3.3); CoreText or SVG text in the export (a font to load in the page, and a second drawing path); sampling the board's colour from the drawn picture (guesswork both sides would have to repeat); cutting or squeezing words that don't fit (a surprise); a note rather than a problem for those (they'd silently not show).
**Consequences:**
- HouseStyle adds the block to its three HS10 fronts and Ethan Frome's brick store, `catalogue.py` refuses as §17.1 does, and `compose.py` letters frames from the same font file with fontTools (HouseStyle's own decision).
- `HouseRecipe.signBoards`; `HouseReel.pieceKeys` gains `sign`; `ReelDraft.Piece.sign` and `shownPieceKeys` gain it.
- A vehicle that drives is an actor, so it can't carry a sign in this version; a parked vehicle piece can.
- The fixtures are `Tests/signs/` (copies of house drawings with the block); `Tests/house/` waits for HouseStyle's export. Re-copied in round 2 (HouseStyle SG1h), with the Ethan Frome pack re-bundled as v2 (HS14: the signed grocer's shop and brick store); the help and the prompt now name the boarded drawings.
- HouseScene draws a valid `sign` on an item of a `house-scene/1` file too (scene files aren't key-checked), so HouseStyle's frames, once composed with words, can be compared with Staged's.
- A character that doesn't show (a combining accent, a no-break space, a control) is named by its code point in the problem. Words are not normalised, so an accent typed in two parts is refused.
- Known, left (BACKLOG `sign-follow-ups`): a `sign` that isn't words can be replaced from the inspector but not cleared; the outlines are rebuilt every frame (no cache); words on a drawing of `kind: "animal"` pass the check and aren't drawn; a driving vehicle (an actor) can't carry a sign.
**Verified:**
- `HouseSignTests` (16 tests) on `Tests/signs/`: the block read and refused; strings and lists; every allowed character in Courier Prime and its metrics; fit, smallest size and the most that fit; letters inside and centred on the board; ink or paper on every board and every grey; the scene's light, glow and LIT; flipped and scaled pieces (the same letters moved, not mirrored); a lean; the layer; a piece without or with a bad sign drawing as before; `sg1-signs` checks ok; `sg1-problems`'s 13 problems and 2 notes; the reel maker's writes, undo and a non-word sign replaced.
- Break and undo: with the box not mirrored, letters always ink and the baseline at the box's foot, 130 failures; restored, 0.
- `check-export.sh` on a scratch pack of `sg1-signs`: `export-stills: PASS` (27 stills, worst mean 0.03).
- `scripts/gate.sh` (before the reference text): `572 passed, 0 failed`; parity 744 of 744; `BUILD SUCCEEDED`; `check-export: PASS`; `gate: PASS`.
- Round 2: `testEveryFrameAgainstHouseStyle` with HouseStyle's composed frames: `stock/main-street-names` 0.0004, `ethan-frome/street-dusk` 0.0002 (Staged's letters against compose.py's); golden 491 of 491; house stills against `d26150b` 4740 of 4790 identical, the 50 differing all sign scenes.
- `scripts/gate.sh` on the final tree: `573 passed, 0 failed`; parity 744 of 744; `BUILD SUCCEEDED`; the app's export and StageRender's byte-identical on all three packs; `check-export: PASS`; `gate: PASS`.
- House stills at `--samples 10`, `d26150b`'s release StageRender against this tree's, on the 9 house productions, every test reel in `Tests/house/reels/` and the three bundled packs' four lengths: 52 reels, 4750 of 4750 identical.
- An independent review (Sonnet, read-only): no critical or high finding, no way found for an existing reel to change. Its medium finding (the docs promised stock boards that aren't bundled yet) fixed; a combining mark named by code point and a quoting round trip tested; the rest left as above.

## D-0073 — The download list: where it lives, the download's form and its checks, no signature
Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-24); the PM approved the proposal, and the owner chose no signature on 2026-12-23
Made by: lead (Staged Coding, P4); the engine by implementation-specialist (Sonnet)

**Decision:**
- **The list:** a `packs.json`, format `pack-list/1`, at a fixed address. It is the `packs.json` asset of a pre-release tagged `packs` in Staged's own repository: `https://github.com/Big-Shame-Software/Staged/releases/download/packs/packs.json` (`PackList.officialURL`). Its assets are replaced in place.
  - Each entry has `id`, `version`, `title`, `size`, `sha256` and `url` (https at github.com or `*.githubusercontent.com`, standard port; Debug local lists may use any https host, file: or local http), and optionally `needs`, `credit`, `lengths` (`length`, `seconds`) and a one-line `note`.
  - The file is at most 1 MB and 500 entries. A malformed entry refuses the whole list, and unknown keys are ignored.
  - The list isn't signed (owner, 2026-12-23: "i'm not worried about the security being ironclad"). It is trusted over HTTPS.
- **The download:** one zip of the `<Title>.stagedreel` folder (one top folder), made by `scripts/make-pack-list.py`. The same pack always gives the same bytes: sorted entries, fixed times and unix modes. It is unpacked only by `/usr/bin/ditto -x -k --norsrc --noextattr --noacl --noqtn`, with an empty environment. The checks run in this order:
  1. the bytes are capped at the entry's `size` while streaming;
  2. the exact size;
  3. the SHA-256;
  4. `PackArchive.inspect` reads the end record, every central header and every local header. It refuses absolute paths, `..`, `.` and empty parts, backslashes, control characters, `__MACOSX`, links and other non-file kinds, encryption, zip64, multi-disk, methods other than store and deflate, local and central names that differ, duplicates (case-insensitive, canonical Unicode), more than one top folder, overlapping entries, more than one end record, a directory that doesn't end at the end record, entries not starting at 0, local sizes differing from central ones, an entry expanding more than 250 times, and more than 5,000 entries or 200 MB declared;
  5. ditto unpacks into an empty temporary folder, measured every 0.1 s and killed past 200 MB or 5,000 entries, after 120 s, or when the task is cancelled;
  6. `PackArchive.checkUnpacked` walks the unpacked tree with `lstat` (the PM's rule: ditto reads the local headers, so the central directory alone isn't trusted). It requires one `.stagedreel` folder, plain files and folders only, and stays within the caps;
  7. the pack's `id` and `version` equal the entry's;
  8. `PackStore.install` runs all of §13.5 again.

  A refusal installs nothing. The temporary folder is removed on every path.
- **The network:** `URLSessionTransport` uses an ephemeral session with no cookies and no cache, a 30 s timeout and `User-Agent: Staged`. It accepts only status 200 and gives up on a download after 30 minutes. Redirects are followed only to https at github.com or a host ending `.githubusercontent.com`, on port 443. A URL with a user or password is refused.
- **The window:** **File ▸ Get More Reels…**. The model is made the first time the window is shown, and the list is fetched each time the window opens. Nothing is fetched at launch or in the background, and closing the window cancels the fetch and every download.
  - Each row shows the title, the credit, the size and the lengths with their minutes.
  - Its action is **Download**, **Update to Version N**, **Installed**, **Comes with Staged** or **Needs Staged N**.
  - A download shows a progress bar with **Cancel**, then **Checking…**. A failure shows one plain line and **Try Again**.
- **Debug only:** `--pack-list <url or path>` points at a local list (file:, or http on localhost) and allows local entry URLs. `--hide-bundled <id>` leaves a bundled pack out of the starter set. `--get-more-reels` and `--get-more-download <id>` are for the owner's deck.
- **Other sources:** left for later (BACKLOG `pack-list-sources`).

**Why:** P4 (`P4-BRIEF.md`), on the owner's "lets use ethan frome as the first thing you can download separately" and "leave publishing out".
- A release in Staged's own repository needs no new hosting.
- A pre-release tagged `packs` never becomes the app's Latest and never takes the `vX.Y.Z` form.
- A zip unpacked by ditto adds no dependency.
- Checking the archive both before and after unpacking means neither ditto nor the zip's own directory has to be trusted.

**Alternatives:**
- A signed list (§13.6 as first written), dropped by the owner.
- A separate repository for packs: more to keep up.
- A tar or Apple Archive file: no better than zip here, and zip is what people can open.
- Unpacking with our own inflater: more code to get wrong.
- Using `ditto -c -k` to make the zip: its output isn't reproducible, so the script uses Python's `zipfile`. The proposal had said ditto.

**Consequences:**
- Staged now has network code. Help says when it runs and what it sends.
- Until the publish chunk (BACKLOG `packs-publish`) makes the release, a Release build's window says there's no list ("there's no list there yet").
- Ethan Frome stays bundled, so a real list will show it as **Comes with Staged**.
- A zip that lies about its sizes can write about 0.1 s of ditto's output past 200 MB before the watchdog kills it; it is never installed (BACKLOG `pack-download-follow-ups`).

**Verified:**
- `PackListTests` and `PackDownloadTests` (51 tests, after the review) cover:
  - the list parsed and every refusal;
  - offers;
  - the redirect rule;
  - hostile zips (`..`, absolute, backslash, a link, local and central names differing, two tops, encryption, duplicates by case, caps, a truncated file) and an unpacked tree with a link;
  - a stub download that installs, then reports already installed;
  - checksum, size and over-size refusals, and the wrong pack, with the store unchanged and no temp folder left;
  - `file:` URLs and their cap;
  - the real `URLSessionTransport` through a `URLProtocol` stub: refused and followed redirects, 404, over-cap bodies and Content-Length, cancel mid-stream, and non-GitHub hosts refused in Release;
  - the ditto watchdog (a 400 MB sparse file against a 50 MB cap), its timeout and cancellation; a double end record; updates that need a newer Staged;
  - the model making no fetch and no store before `windowOpened()`, exactly one after, and a close that cancels a download.
- The Debug app, a scratch store and a slow local server (stopped afterwards):
  - a launch without the window made no request in 8 s;
  - the window fetched the list once, and Ethan Frome v2 downloaded, installed and played (its trailer, from the store);
  - a copy with one byte flipped was refused with "The download didn't match the list (checksum). Nothing was installed.", and the store stayed empty.
- An independent review (Sonnet, read-only): no critical or high finding. Two medium findings (writes past the size limit during unpack, the network code untested) and seven low ones were all fixed and tested.
- `scripts/make-pack-list.py` run twice gave byte-identical zips. The zip unpacked by ditto is identical (`diff -r`) to HouseStyle's export.

## D-0074 — A reading speed: the scene's clock stretches while words are on screen; the formula stays (RT1)

Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-24). The owner chose to keep the formula after the reading test, and accepted the three speeds in deck `rt1-reading-speeds-2026-12-24`, with no note. The speeds and approach A were the PM's choice ("the owner had no preference"). Not clicked by anyone, so still the lead's: the Settings picker and the Playback menu item.
Made by: lead (Staged Coding, chunk RT1); approach A approved by the Staged PM

**Decision:**
- **The formula stays:** `HouseText.readingSeconds = max(2, 1.5 + characters / 14)` (D1), and so does HouseStyle's `reading_seconds`. Standard is the reel as written.
- **Three reading speeds** in the player: **Slower** gives words 1.25 times their time, **Standard** 1, **Faster** 0.75. One setting for every reel, kept between launches (`staged.readingSpeed`; absent means Standard). It is in Settings and in Playback ▸ Reading Speed.
- **The warp (approach A):** while words are on screen, the scene's clock runs at 1/k of the player's; with no words up, it runs at the player's own rate.
  - Words are the union of the scene's lead (the opening and the title card), every balloon and every caption, on the scene's clock. Where they overlap, the clock warps once over the union (`WordClock`), not once per item.
  - A scene's length at a speed is `length + (k − 1) × word seconds`, still at least 1 s in the timeline.
  - The scrub bar, the time and the scene ticks show the reel's length at the chosen speed. Scrubbing maps back to the scene's time exactly (`WordClock.sceneTime` inverts `shown`).
  - Changing the speed keeps the picture at the same moment (`StageRunner.reelTime(_:from:to:)`), playing or paused as it was.
- **Standard is never warped:** every call returns its input when k = 1, so Standard's stills and lengths are the old ones exactly.
- **Who plays at Standard:** StageRender, the parity check, the web export (it reads `HouseReel.duration` and bakes at the written times) and the reel maker's stage and timeline ignore the setting. Help says the export plays at Standard.
- **For SP1:** `WordClock.spans` are public, and nothing assumes one factor for every span, so a step-through mode can hold the clock at a span's end.
- **The Debug reading test** (Help ▸ Reading Test…, Debug builds only): the owner's times, kept in `<Application Support>/Staged/Reading Test/` (format `staged-reading-test/1`); `ReadingTest` in StageCore.

**Why:** the owner asked how balloon timing is set and wanted a reading speed (RT1).
- **What the formula is:** 14 characters a second (a little slower than reading aloud at 183 words a minute, about 16 a second; Brysbaert 2019) plus 1.5 s a line. That is 2.9 s for 20 characters, 4.5 s for the median 42, 11.5 s for 140. It is slower than subtitle rules (Netflix English: up to 20 characters a second for adults, 17 for children; BBC/Ofcom: 160–180 words a minute), and within 2% of the formula the owner's pasted subtitle guide gives for newly made intertitles.
- **The owner's test** (2026-12-25 03:23 UTC, 40 lines): a median of 59% of the player's time (middle half 50–73%); their own line is 0.92 + characters / 22.3. Only 1 line in 40 needed longer than the formula gives. Faster at 0.75 covers 31 of their 40 lines.
- **Why keep the default anyway:** one practised reader who knows these reels, reading lines in a fixed place; the 1.5 s also covers finding a balloon in a busy picture. Keeping it changes no still, no length and nothing in HouseStyle.
- **Why the speed can't touch only the words' own `seconds`:** every bundled line carries its own `seconds`, written by HouseStyle's converter with the same formula (re-timing gives +0.0% on all 12 lengths). Turn-taking is written as `stand` waits sized to the other speakers' lines (Street Scene abridged u5: Jones stands 28.8 s while Mrs Jones talks).

**Alternatives:**
- (B) Scale only the words' own seconds: rejected. The waits stay put, so Faster leaves silent gaps, Slower overlaps speakers and loses their order, and lengths barely change.
- (C) Treat the converter's `stand` waits as word time: rejected. A dramatic pause and a wait for another speaker look the same in the file.
- Changing the default to 1 + c/17: rejected by the owner. It would make the packs 17–20% shorter once HouseStyle re-times them, and would change parity stills.

**Consequences:**
- **Action under words stretches with them:** someone walking or the camera panning while a balloon or caption is up goes 20% slower at Slower and 33% faster at Faster. Action with no words up keeps its timing exactly.
- **How much that is in the bundled packs:** at most 0.27% of a reel's time, all short gestures easing while a line is up; nobody walks, drives or coasts under a balloon. Lengths at Slower and Faster: about ±20–25%.
- **A measuring error, corrected:** the first measure, 0–17%, counted whole segments where only a pose eased or a sled waited after its run, and was sent to the PM before it was corrected. The corrected figure is 0–0.27% (0% in the trailers; Plan 9 full 0.22%; Street Scene full 0.20%; Ethan Frome full 0.16%).
- **Where it matters more:** reels with `say` or `caption` on a moving action (the format allows it; the reel maker can write it).
- The speed applies to house reels; staging/1 reels have no words and are never warped.
- The saved time (`staged.time`) is on the timeline of the reading speed in use, which is the saved one. A Debug run with `--reading-speed` doesn't save its speed but does save its position, so the next normal launch can open a few seconds off (Debug only; from the independent review, left as is).

**Verified:**
- `swift test`: ReadingClockTests (10): the speeds' factors; spans merged, clamped and cleaned; Standard exact; only word time stretched; the warp's round trip both ways and monotone.
- On `Tests/house/reels/rt1-words-over-action.reel`: the union warped once; a walk with no words up is 4 s at every speed, a walk under the balloon 3k; the timeline at Standard equals the old one; the scrub bar's length at each speed; the scrub and speed changes round-trip.
- On Street Scene's trailer: each scene's length at each speed. On The Cabin on the Cliff (no words): never warped.
- ReadingTestTests (6).
- The Debug app at each speed (`--reel … --reel-at … --reading-speed …`): 16 / 14 / 12 s, the same moment drawn pixel-identical in the player window. Clips through `StageRunner.sceneTime`: the same scene moments give byte-identical frames at all three speeds.
- `scripts/gate.sh` on the final tree: `589 passed, 0 failed`, parity 744 of 744, the export byte-identical, `gate: PASS`.
- The owner's deck `rt1-reading-speeds-2026-12-24`: accept, no note.
- Not clicked: the Settings picker and the Playback menu (screen control wasn't granted).

## D-0075 — Step-through reading: each card, balloon and caption waits for Space (SP1)

Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-25). The owner accepted all three questions of deck `sp1-step-through-2026-12-24`, with no notes: a held balloon with its cue (Street Scene), a conversation stepped through (Plan 9), and a card and a caption (Ethan Frome). The design was proposed by the lead and approved by the Staged PM, with one change: no ⌘T.
Made by: lead (Staged Coding, chunk SP1); design approved by the Staged PM

**Decision:**
- **What it is:** a player mode in which the words wait for the viewer. When an item has shown for its time, the player holds on it until Space. The action between words plays on its own clock.
- **The holds come per item, not per union of `WordClock.spans`.** The items are the opening card, the title card, each balloon and each caption.
  - A hold falls on the item's last drawn moment, its end minus 1 ms, since an item draws while start ≤ t < end.
  - Ends within 0.05 s of each other are one hold, the earliest.
  - Where items overlap, each end is a hold.
- **How it sits on `WordClock`:** it gains `items` and `holds` beside its spans. The spans, the warp and Standard are unchanged; nothing in the warp reads the new fields.
  - `HouseReel.wordClock` passes the opening and the title card as separate items. The spans are still built from the lead as one item.
  - `StepHolds` places the holds on the player's timeline through `WordClock.shown` at the reading speed, so an item shows for k × its time, then holds.
  - There is no second renderer: the player stops its clock at the hold.
- **Space with the mode on:**
  - At a hold, it plays on.
  - While a line is still within its time, it goes to that line's hold and plays on (one press, one line).
  - With no words up, or when paused, it plays and pauses as with the mode off.
  - A click on the picture does the same; with the mode off a click still does nothing. At a hold, the Play button plays on.
  - The arrow keys are unchanged.
  - Playback's first item reads **Next Words** at a hold, else Play or Pause.
- **Turning it on:** **Playback ▸ Step Through Words** (a checkmark) and a switch in Settings. **No keyboard shortcut.** ⌘T is the standard Show Fonts or new-tab shortcut. Every other free plain ⌘-letter, and ⇧⌘T, is a standard macOS or common app shortcut, so the PM's rule (a shortcut only if one is free and not standard) left none.
- **The cue:** "Space ▸" in the picture's bottom right corner while held. It is a SwiftUI overlay on the player's view, never in a frame, so never in stills, StageRender, clips or the export.
- **The scrub bar and time:** holds add no length. While held, the clock is stopped at the hold, and the time and the scrub knob show it.
  - A scrub or a scene change drops the hold and plays on, as the player was before the hold.
  - A hold that is scrubbed past doesn't fire; the next one ahead does.
  - At the reel's end, the last hold comes before the end stop (HT2).
- **VoiceOver:** at each hold, an announcement with the words on screen, then "Space for the next words." The picture's label adds "waiting".
- **Remembered:** one setting for every reel, `staged.stepThrough` (absent = off). A Debug run can use `--step-through` (not saved).
- **Out of scope:** the web export (plays straight through), the reel maker, StageRender and parity. staging/1 reels have no words, so the mode does nothing there. The format is unchanged.

**Why:** the owner asked for "a version where a viewer advances reels by space bar (just the text, not the action)".
- **Per item, not per span:** the 12 bundled lengths have no true overlaps, but their lines are written back to back. The spans merge them: Plan 9 full, scene 25, is one 171 s span of 33 lines; Street Scene full has 352 spans of 458 holding more than one balloon. A hold per span would be one wait after minutes of talk.
- **Space early jumps:** one press reads one line. It skips at most the short gestures under that line, 0–0.27% of a reel (D-0074).

**Alternatives:**
- A hold per span: rejected (above).
- Space early waits for the line's own time: rejected. It reads slower than the viewer.
- Space ignored during action: rejected by the PM. Space then sometimes does nothing.
- ⌘T: rejected by the PM (a standard shortcut).
- A setting per reel: rejected for one setting, like the reading speed.

**Consequences:**
- **Mode off:** the player is as before. The new paths run only with the mode on: the hold timer, the time clamp, the click and Space's branch.
- **The hold timer:** `PlayEndTimer` on a copy of the clock whose end is the hold.
  - The end stop hands over to the hold when both are due together. Found in the Debug app: a caption ending with the reel lost its hold to the end stop.
- **The menu title can lag:** it doesn't say "Next Words" while a line is still up, although Space then jumps. Read over accessibility, it showed the last state until the menu was next built. BACKLOG `step-through-menu-title`.
- **The web page:** BACKLOG `step-through-web`.
- **From the independent review (fixed):**
  - A press or a speed change in the milliseconds after the clock reaches a hold, before its stop runs, takes the hold first (`catchHold`).
  - A scrub to the very end while held stays stopped there, instead of restarting from 0.
  - A reading-speed change while held lands exactly on the same line's hold at the new speed.
  - `held` is written only when it changes, so the mode-off paths publish nothing new.
  - The click and its hit area are added to the picture only with the mode on.
- **From the review (left):**
  - The app-side hold state (`held`, the timers, the end handover) has no unit tests. It was checked in the Debug app only.
  - Space early goes to the next hold ahead. Where a line's hold was merged into an earlier one (under 0.05 s), that is the later line's.

**Verified:**
- `swift test --filter StepThroughTests`: 14 tests, 0 failures. They cover:
  - holds per item and merged ends;
  - overlapping items (`rt1-words-over-action.reel`);
  - a back-and-forth with an opening and a title card (`sp1-back-and-forth.reel`);
  - holds at Slower and Faster, and holds across scenes (Plan 9 trailer);
  - Space at a hold, early, during action and when paused;
  - scrubbing during a hold, and the hold timer's clock copy;
  - every bundled length's timeline unchanged.
- The Debug app, with real key presses, clicks and menu commands, and the log:
  - On the test reel: holds at 3, 7, 10, 12, 14 and 17 s; Space early from 9.31 s went to 10 s and held at 12 s; a click moved on; Space during action paused; Playback ▸ Next Words moved on.
  - At Slower: the card held at 5.00 s (4 × 1.25).
  - Scrubbing during a hold: back to 1.99 s held again at 5.00 s; on to 5.99 s held next at 12.75 s.
  - Turned off while held: Space played straight to the end with no holds.
  - All three packs' trailers stepped through (the deck).
- The gate and the independent review: see SP1's hand-back.
- Not checked: VoiceOver's announcement, heard by a person; the Settings switch, clicked.

## D-0076 — The reel maker follows a piece rename everywhere, a sled gets its own row, and `--check` notes words too fast to read (RM7)

Date: 2026-12-24
Status: Implemented
Approval: User-approved (works, 2026-12-25). Built, the gate passes, used in the Debug app, and the owner accepted both questions of deck `rm7-fixes-2026-12-24` (05:22 UTC) with no note. Not clicked by anyone, so still the lead's: the + menu by mouse, and Edit ▸ Undo from the menu after a rename.
Made by: lead (Staged Coding, chunk RM7)

**Decision:**
- **A piece rename follows the piece** (`ReelDraft.renamePiece`, one edit): besides a coast's `down` (RM5b), it rewrites a sit's and a climb's `on`, a take's `what`, a start's `on`, another piece's `on` and the scene camera's `fit` entries, wherever the value is exactly the old id.
  - This changes RM2's behaviour: before, only the `id` changed and the check reported the rest. The test that locked that in (`testRenamingAPieceLeavesASitsOnAsWritten`) is replaced by one that expects the sit to follow.
  - Left as written: an actor's name and its `start` key, an action's `actor`, a give's `to`, a sit `on: "ground"` (always the ground, even when a piece is called `ground`), a say's words, an `on` or `what` on a verb that doesn't use it, and any id that only looks alike.
  - A camera `fit` entry that is both a piece's id and an actor's name names the piece (the check already says so), so it follows the piece.
  - Clearing the id leaves every reference as written, as before. Renaming a piece to `ground` leaves a sit's `on` as written, since `ground` would make it the ground.
  - Two pieces with the same old id (the check already reports it): every reference moves to the renamed one.
  - The verb is read as the maker's timeline reads it (`ReelDraft.resolved`): the house words as written, the rest as StagePlay resolves them.
  - Beyond the brief: another piece's `on` and the camera `fit` follow too. They are the same kind of stale name, and leaving them would leave the check reporting them.
- **A still vehicle's row** (`TimelineRow.Kind.still`): a vehicle drawing with `moves_by: "still"` gets its own row kind. Its + menu offers Coast Down…, Say…, Think… and **Wait (Stand)**.
  - Its wait is written `{ "actor", "verb": "stand", "seconds" }`, with no pose (`ReelDraft.waitVerb`). `stand` is the format's own waiting verb (StageKit's known verbs). The coaster refuses `stop`. `wait`, the word FORMAT-2 §16 uses in prose, is read as `stand` by meaning, so the check lists it as a replaced word ("fallback: verb wait -> stand"); the review found that, and the first build's `wait` was changed. A sled is never seated, so RM4's refusal of a stand after a sit doesn't touch it. A pose isn't copied: a coaster refuses one.
  - A `stand`, `pause` or `stay` already written is still shown as its wait; nothing is rewritten, so existing reels open and save byte-identical.
  - The row's icon is a snowflake. So the row changes the menu and drops the pose from waits; the verb is a person's.
  - It applies to every `moves_by: "still"` vehicle drawing: the sleds, and the ships and the white sleigh, which no reel uses as an actor today. A vehicle that walks (`moves_by: "walk"`, the Martian machines) keeps a person's row, and RM5b's added Coast Down… stays for it.
- **A reading-speed note** (`HouseText.readingNote`): `--check` and the maker's **Check** list give a note, never a problem, when a say or think with its own `seconds`, a caption with its own `seconds`, or a scene's or the opening card with its own `seconds` goes faster than 20 characters a second.
  - Counted per balloon as shown (the split, and the seconds shared by reading time); trimmed characters, spaces counted. A card counts its title and lines, not the rights notice.
  - The note names the fastest balloon, its characters, seconds and rate, and the seconds for the whole text that would bring it to 20; past the most the text may have (60 s for a card, the action limit otherwise) it says to shorten the words. Exactly 20 is not noted. Zero seconds is noted without a rate. A caption that is left out (it starts after the scene ends) gets no note. A card counts its title and lines with a space between.
  - Not noted: words at their reading time (the formula tops out near 14), a `say` carried by another verb (it shows for its reading time), a card or caption without `seconds`.
  - No timing changes.

**Why:** three backlog items left by RM5b and RT1 (`rm-piece-rename-refs`, `rm-still-vehicle-row`, `check-reading-speed`), in the PM's RM7 brief. 20 a second is the subtitle guides' adult limit (Netflix English), and the backlog's own number.

**Alternatives:**
- A rename that asks which references to follow: more clicks for no case found where a stale name is wanted.
- `wait` for a sled's wait (built first): reads as the format's prose, but the check lists it as a replaced word on every sled wait. `stop`: refused by the coaster.
- A problem, or a warning at 25 a second as well: the brief asks for a note; one threshold keeps the list short.

**Consequences:** RM2's rename test changed. Ships and the sleigh as actors lose Walk To… in the maker's menu (a walk written by hand still plays and shows). The reading note adds no line to any bundled reel. Debug builds gain `--maker-rename-piece <n> <name>` (the Name field, typed and committed), `--maker-shot <png>` (the maker's window) and `--maker-menu-shot <row> <png>` (a row's + menu items drawn from the menu's own view), for the deck.

**Verified:**
- Tests: `ReelMakerCoastTests` (rename references, an actor with the same name, a piece called `ground` and a rename to `ground`, clearing an id, the still row and its verbs, a sled's wait written as `stand` and checked with no problem and no fallback, a written `stand` still a wait, the round trip and undo by bytes) and `ReadingSpeedNoteTests` (the rule, a split text, a text that can't be given enough, the formula never noted, notes in the check for each kind, a left-out caption not noted, no timing change, every bundled reel and pack length).
- A run of `StageRender --check` over the 3 `Resources/` reels, the 10 house productions, the 3 bundled packs and each of the packs' 12 lengths: exit 0 for all, no reading note. The highest rate in the 22 house reels and pack lengths is 12.2 a second (4,285 timed lines and captions).
- `scripts/gate.sh` on the final tree: `653 passed, 0 failed` (640 at `c234a6e`), parity 744 of 744, check-examples OK, `BUILD SUCCEEDED`, the export byte-identical, `gate: PASS`.
- The Debug app: a seat renamed through the Name field (the sit's bar follows, the check stays clean, the saved file differs only in the id and the sit's `on`); a sled's row with its snowflake, its menu items, and a wait added from the row (written `stand`, the gap filled, the saved reel checked with no problem and no fallback).
- Deck `rm7-fixes-2026-12-24`: both questions accepted, no notes.

## D-0077 — Export Video, silent: one length as an H.264 .mp4, black side bars, 3 workers (VX1a)

Date: 2026-12-25
Status: Implemented
Approval: User-approved (works, 2026-12-25). Built, the gate passes, used in the Debug app, and the owner accepted both questions of deck `vx1a-export-video-2026-12-25` (the window; a 30 s 1080p clip) at 18:55 UTC with no note. The video settings, the black bars, the split into VX1a and VX1b and the writer's rules were settled earlier by the owner and the PM (VX1's deck `vx1-video-trial-2026-12-25`; brief `VX1a-BRIEF.md`). Not clicked by anyone, so still the lead's: the menu item and the save panel's Length and Size choices.
Made by: lead (Staged Coding, chunk VX1a), from VX1's trial

**Decision:**
- **`VideoExport` in StageCore** (`VideoExport.swift`): one length of a house reel as an `.mp4`.
  - H.264 High (auto level), 30 fps, 1920×1080 at 8 Mb/s (the default) or 1280×720 at 5 Mb/s, a key frame every second, BT.709 colour tags, the index at the front. AVAssetWriter; no new dependency.
  - **No audio track at all.** The soundscape is VX1b's; the trial's sound code isn't in this chunk.
  - **Framing:** each scene's frame fits the video's height at its own shape (`HouseReel.frameSize`, new, draws nothing), at the width `HouseReel.image` rounds to the exact height, so the frame is drawn pixel for pixel; plain black bars at the sides (a 1280×776 frame is 1781×1080, or 1188×720). A frame wider than 16:9 would fit the width, with bars above and below. Never cropped or stretched. Bar widths change at a cut between places of different shapes.
  - **Timing:** the player's timeline at Standard reading speed (each scene `max(1, duration)`), frame k at k / 30 s. A length of T seconds gives every frame that starts inside it, `ceil(T × 30)`. Words are drawn as `HouseReel.image` draws them, as the player and StageRender do. No step-through holds, no subtitle track.
  - **The writer:** the video input pulls on its own queue (`requestMediaDataWhenReady`); frames are drawn a batch at a time (4 per worker) into a pixel-buffer pool and handed over; a watchdog on the calling thread fails the run cleanly after 60 s with no frame taken, and polls Cancel every 0.2 s. A refused frame or a failed writer stops it at once. A protocol (`VideoSink`) lets a test stand in for the writer.
  - **Files:** written in a temporary folder on the same disk (`itemReplacementDirectory`), with AVAssetWriter's own scratch file kept there too, then moved into place; an existing file is swapped for the new one in one step (`replaceItemAt`), so a failure keeps it. Cancel, a failure or the watchdog removes the folder, so nothing is left beside the destination.
  - **Finishing** (the encoder empties and the index moves to the front, which rewrites the file) has its own watchdog: it fails only after 60 s in which the scratch files didn't grow, so a long reel on a slow disk isn't cut off, and it still polls Cancel. (Found by the tests: with the temporary name beside the destination, AVAssetWriter left a `.sb-…` file there after finishing and after Cancel.)
  - **Workers:** 3 draw the frames of a batch at once (`concurrentPerform`, each taking every third frame) from one `HouseReel` the player doesn't use. Chosen after the Thread Sanitizer run below came out clean.
  - **Sources:** `VideoExport.source` takes a pack (the length named, else the trailer, else the first) or a house reel file. staging/1 reels are refused ("This older kind of reel can't be saved as a video yet."), so they are never drawn in parallel. The licence rule is HT1's, one place: `ReelExport.licenceRefusal(_:what:)` (new overload) says "can't be exported as a video"; the web page's and Share's words are unchanged.
- **File ▸ Export Video…** (`Sources/VideoExportWindow.swift`), beside Export as Web Page: greyed with the reason for an older reel; refusals shown before the save panel. The save panel has **Length** (a pack with several lengths; starts on the length being watched, else the trailer) and **Size** (1080p, 720p). The file name is the title and the length (`Plan 9 from Outer Space (trailer).mp4`) and follows the Length choice until the person types their own. Then a small window, as HT1's: progress and **Cancel**, then the length and size with **Show in Finder** and **Done**. The window's close box cancels a running export (the controller is the panel's delegate). No Share button: nothing is uploaded. Not on the library's right-click menu.
- **`StageRender --export-video <reel or pack> [--length L] [--height 720|1080] [--workers N] [-o file]`**, plus `--from`, `--limit`, `--fps`, `--watchdog` and `--hashes` for tests and clips. Debug builds: `--export-video … --export-video-to …` (with `-length`, `-height`, `-from`, `-limit`, `--export-video-shot <png>`, `--export-video-close-at F`, `--export-stay`) and `--export-video-panel`.

**Why:** the owner wants a video for YouTube (VX1); VX1's trial and deck settled the picture and the bars, and its two deadlocks settled the writer (one pull queue per input, never one loop polling both). Pixel-for-pixel framing keeps the video's picture the stills' picture, which the decoded-frame test checks.

**Alternatives:**
- One loop polling the input (VX1's first writer): deadlocked twice in the trial. Rejected by the brief.
- macOS 27's async input receivers: the pull-queue calls build with deprecation warnings on the macOS 27 SDK. The brief settled the pull queue, it works, and the rules carry over (BACKLOG `video-writer-receivers`).
- Scaling the frame to 1080 high with interpolation (the trial): softer and not comparable with the stills.
- Drawing each distinct picture once; HEVC: BACKLOG `video-draw-once`, `video-hevc`.

**Consequences:**
- Several-minute exports for a whole reel: Plan 9 full, 67.5 min at 1080p, about 9 min and 254 MB (measured below). Peak memory about 316 MB.
- The player and an export now draw at the same time from different `HouseReel`s, as the web export already does; the static caches StageCore has are on the staging/1 road, which videos refuse.
- Debug builds gain the launch arguments above. `HouseReel.frameSize` and `ReelExport.licenceRefusal(_:what:)` are new public API; nothing that existed changes behaviour.

**Verified:**
- `VideoExportTests` (12): the fit and frame count; a whole reel's frames and length read back by AVAssetReader (30 fps, 1280×720, avc1, no audio track, `moov` before `mdat`); a pack length at 1080p; the default length; a decoded frame (an I-frame and one between key frames) against `StageRunner.image` at the fitted width: mean difference 2.5–2.7 levels (limit 4), 0.06–0.12% of samples off by more than 24 (limit 1%), bars at most 5 levels (limit 8); 1 worker and 3 give identical frame hashes on SL1's coast reel; Cancel at the start and part way leaves nothing; the licence refusal (pack, pack's reel file, drawing) and the older reel; the watchdog fires on a writer that never asks, and on one that stops after 10 frames, and a refused frame fails at once, each leaving nothing; finishing's watchdog fires on a writer that never finishes, and Cancel while finishing stops in well under 5 s; saving over an existing file replaces it.
- Thread Sanitizer (`swift build --sanitize=thread`, StageRender, 3 workers, 720p): SL1's coast reel (first 30 s), the Plan 9, Street Scene and Ethan Frome trailers whole: 0 reports, exit 0 each.
- Plan 9 full, 1080p, 3 workers, niced, no gate running (2026-12-25 18:14–18:23 UTC; other sessions' load 12 to 62): 526.3 s wall, 590 s user, peak footprint 316,015,744 bytes, 254,011,533 bytes, 121,497 frames, 4,049.9 s. AVAssetReader decoded all 121,497 frames to the end (status completed); one video track, no audio.
- Independent review (Sonnet, read-only) of the diff: "requires correction" on three findings, all fixed: replacing an existing file deleted it before the move (now `replaceItemAt`); finishing had a fixed 60 s limit and ignored Cancel (now a growth watchdog that polls Cancel); the window's close box didn't cancel (now it does). Also taken: the pull re-checks the stop flag after drawing a batch, and holds the writer weakly (a retain cycle through the input's pull block). Answered, not changed: no free-space probe before drawing (a full disk fails cleanly, leaving nothing); the watchdog counts a slow first batch as idle (60 s against well under a second a batch); no source frame-rate hint or colour attachments on the buffers (the decoded frames match the stills within the stated tolerance); the test knobs on `StageRender --export-video` (documented as for tests and clips; the app always makes 30 fps); the save panel's name following (it stops if the panel rewrites the name, which only means the person's name is kept). The same close-box gap in the web page's export window is left for a backlog item (`export-window-close`), since the web export is out of scope.
- Thread Sanitizer again after those fixes: the same four reels, 0 reports.
- The Debug app: `--export-video-close-at 0.3` on 120 s of Plan 9 full: the close box stopped the run within 0.2 s and left nothing in the folder.
- `scripts/gate.sh` on the final tree: `679 passed, 0 failed` (667 at `7312279`), parity 744 of 744, check-examples OK, `BUILD SUCCEEDED`, the web export byte-identical, `gate: PASS`.
- The Debug app: `--export-video` on Plan 9's trailer and a 30 s clip of its full length; window shots of both states; the clip decodes (900 frames).

## D-0078 — The soundscape for Export Video: VX1's families, levelled per scene and family, on by default (VX1b)

Date: 2026-12-25
Status: Implemented
Approval: User-approved (works, 2026-12-25). The families, crossfades, fades, seed rule, AAC track, its pull queue and "on by default with a Sound checkbox and `--no-sound`" were settled by the owner and the PM (VX1's deck `vx1-video-trial-2026-12-25`, question 2; `VX1b-BRIEF.md`). The level rule below is the lead's; the owner heard it in deck `vx1b-soundscape-2026-12-25` and accepted the sound (question 1) and chose the levelled level over VX1's (question 2), with no notes.
Made by: lead (Staged Coding, chunk VX1b), from VX1's trial

**Decision:**
- **`Soundscape` in StageCore** (`Soundscape.swift`, new): a reel's background sound made in code from noise, filters and tones. No recordings, samples, speech, music or network; no new dependency.
  - **VX1's nine families, with VX1's rules for where each sounds** and its synthesis kept line for line: air bed (every scene), wind (open; a little on a street; stronger in a storm), rain (rain or storm), thunder (storm), snow hush (snowfall: the wind darkened, no birds or crickets), traffic (street; fewer cars at night), birds (open, day or dawn), crickets (open, sunset or night, dry), lamp hum (room, lit). A scene's place is read with `HouseReel.soundPlace(scene:)` (new, draws nothing): the frame, the scene's time (else the place's), and rain or snowfall as the scene is drawn (an empty block is no weather).
  - **The seed rule, VX1's:** FNV-1a 64 of `"staged-vx1" NUL <reel title> NUL <scene id>`. Each family now runs its **own** xorshift64* generator, seeded from the scene's seed and the family's name. (The trial drew most families from one shared generator; the samples differ, but not how they sound.)
  - **Levels: each scene's families levelled to a target.** Before a scene sounds, each of its families is run once on its own, from its first sample, over what the scene will play (an event family — traffic, birds, crickets, thunder — over at least 30 s), and given the gain that puts it at its target; the correction from VX1's gain is at most ±10 dB. The **targets** (dBFS RMS, before the limit): the **air bed at −30**, indoors and out (VX1's plan); every other family **where VX1 put it against the bed**, the balance the owner accepted. With VX1's fixed gains the bed measured −21.4 outdoors and −30.2 in (`StageRender --sound-vx1`, the power mean of 32 seeds × 60 s), so outdoors every family comes down 8.6 dB and indoors goes up 0.2 dB. Per family outdoors: wind −38.3 (open), −46.3 (street); snow hush −35.2 (open), −46.0 (street); rain −37.7; birds −50.4 (day), −49.2 (dawn); crickets −52.2 (night), −56.5 (sunset); **traffic −30.4 (day), −34.4 (sunset, dim), −36.6 (night)**; thunder −19.6. Indoors: rain −51.7, thunder −15.7, lamp hum −36.1. A scene's whole target is its families' targets summed as power: open −29.4, street sunset −28.6, street day −27.1, room dim −30.0.
  - **Street Scene's traffic** comes down 8.6 dB with the rest of the outdoor sound ("about 10 dB" in the brief). It wasn't the traffic alone that made Street Scene loud: VX1's outdoor bed was 8.6 dB over plan, and the bed was the loudest family there.
  - **Mixing:** equal-power crossfades at the cuts (the scene going out takes the cosine of the angle the scene coming in takes the sine of), 1.5 s, or half the shorter scene when a scene is shorter than that; 2 s fades at the start and end of the video (half a short clip); then VX1's soft limit, `0.5 × tanh(x / 0.5)`, whose **ceiling is −6 dBFS**, so no sample reaches it. VX1's +9.5 dB master is folded into each family's gain.
  - **Same bytes:** on the same Mac and macOS (the synthesis calls the system's `sinf`, `expf`, `powf` and `tanhf`); another OS version could differ in the last bits.
  - **In order, memory bounded:** made 0.1 s (4,800 samples) at a time; only the scenes sounding at that moment are held, and a scene's voice is dropped when its crossfade out ends. A clip of the reel makes the same samples as the same stretch of the whole reel: a scene that starts before the clip is run on silently to the clip's first sample.
- **The audio track (`VideoExport`):** AAC-LC, 48 kHz stereo, 160 kb/s, exactly as long as the video (its frames ÷ 30 s; 1,600 samples a frame). Its input is added after the video's and pulls on **its own** `requestMediaDataWhenReady` queue (`SoundPump`), never one loop polling both. The first scene's sound is levelled before either pull starts (`Soundscape.prepare`), so it isn't counted as a stall; a later scene is levelled on the sound's queue when its crossfade begins, while the video goes on (about 0.3 s of CPU a minute of scene, so only a scene of several hours could come near the 60 s watchdog). **VX1a's watchdog covers both inputs:** it fails the run when no input that is still owed anything has taken any for 60 s, and names the frame and the second of sound reached. Cancel, a failure or the watchdog stops both pumps and drains both queues; the file is still written in its temporary folder and moved into place.
- **On by default.** `VideoExport.Options.sound` is true. **File ▸ Export Video…**'s save panel has a **Sound** checkbox (on), and **`StageRender --export-video … --no-sound`**. Off, the writer gets only the video input, exactly as VX1a made it. The done window says "with its background sound" or "with no sound". Debug: `--export-video-no-sound`.
- **`StageRender --sound-levels <reel or pack> [--length L] [--vx1]`** (the sound of one length without the video, scene by scene: families, target, RMS, steady RMS, peak, seed; `--vx1` with VX1's fixed gains), **`--sound-vx1`** (the level table measured again) and **`--export-video … --sound-report`**.
- **No place sound hint** (the brief): no format change. Where the sound is wrong for the place is in BACKLOG `place-sound-hint`.

**Why:** the owner accepted VX1's sound but its levels were uneven: Street Scene about 10 dB over plan, and the wind's level swinging with the seed. Levelling each family to a measured target takes out the seed's swing and the outdoor excess without changing what any family sounds like. Keeping VX1's balance against the bed keeps the mix the owner heard. Bringing only the traffic down 10 dB would have left Street Scene within a decibel of where it was, because the bed set its level.

**Alternatives:**
- Traffic alone 10 dB down, the bed left at VX1's −21.4 outdoors: Street Scene −20.5 → about −20; doesn't meet the plan.
- Every family to one fixed level: changes the balance the owner accepted (the wind as loud as the bed, crickets far louder).
- Levelling the finished mix of each scene (one gain a scene): leaves the seed's swing between families, and a scene with a rare loud event (thunder) would pull its bed down.
- Fixed gains as in the trial: what the brief ruled out.
- A place sound hint: a format change, left to the owner (BACKLOG `place-sound-hint`).

**Consequences:**
- Exports with sound are about 1.2 MB a minute bigger: Plan 9 in full is 334 MB, against 254 MB silent. The time is the same (the sound for 67.5 min is made in about 20 s of CPU, on its own queue).
- Outdoors is now as loud as indoors; the outdoor scenes are 8.6 dB quieter than in VX1's clips (the deck's second question).
- **Storms are unheard:** no bundled reel uses `storm`. VX1's thunder is loud and rare, so a short storm scene comes out up to about 5 dB under its target (fewer claps than the 30 s it is measured over, and the limit takes their peaks). BACKLOG `sound-storm-unheard`.
- The sound knows only a place's kind: Plan 9's cockpit and the saucer's rooms are a plain room tone; Ethan Frome's snowbound village gets birds, crickets and motor traffic (Help ▸ Limitations; BACKLOG `place-sound-hint`).
- `VideoSink` gains sound members, with defaults for a writer that has none. New public API: `Soundscape`, `HouseReel.soundPlace(scene:)`, `VideoExport.Options.sound`, `Stats.sound`, `soundSeconds`, `soundReport`.

**Verified** (each command and its output is in the VX1b hand-back):
- Listened to by the owner on 2026-12-25 (deck `vx1b-soundscape-2026-12-25`): the sound accepted for the five clips of question 1, the levelled Street Scene trailer chosen over VX1's trial file.
- `SoundscapeTests` (11): VX1's seeds for Plan 9's trailer, and a generator per family; the same bytes twice, in chunks of different sizes; a clip's middle equal sample for sample to the whole reel's; no NaN or infinity and no sample over the ceiling in every kind of place (storms included) and the three trailers; crossfade gains whose squares sum to 1 within 1e-5 at every sample, with scenes of 1 s and 1.2 s; each scene's steady RMS within 1 dB of its target in 16 kinds of place (storms within 6 dB); the trailers' scenes within 1 dB; the bed at −30 everywhere; the families each place calls for; a one-scene reel, a 1 s clip's halved fades, and a reel with no scene (no sound); only the scenes sounding are held (two at most, none at the end); the level table re-measured (two seeds of 20 s, within 1 dB for the bed and 2.5 dB for wind and traffic).
- `VideoExportTests` (15, 3 new): sound on by default, one AAC track at 48 kHz stereo, the tracks' lengths within a frame, decoded samples within a frame of the video, and the file's level within 1 dB of the soundscape's; with sound off, one input, no audio track, and two runs identical apart from the writer's dates and the encoder's SEI field; the watchdog fires with both inputs stuck, with the video stuck after the sound is done, and with the sound stuck after the video is done; a writer with no sound input is refused when the export has sound. VX1a's tests unchanged except that the two stand-in-writer tests say `sound: false`.
- `--no-sound` against VX1a's own binary (`a7f656c`, release): SL1's coast reel at 720p and Plan 9's trailer at 1080p are the same size and the same bytes apart from the mvhd/tkhd/mdhd dates and the SEI messages, which also differ between two runs of VX1a's binary.
- Plan 9 full at 1080p with sound, 3 workers, niced, no gate running (2026-12-25 21:58–22:06 UTC; other sessions' load rose to 64 by the end): 511.9 s wall, 584.9 s user, peak footprint 315,262,104 bytes, 334,120,415 bytes. A separate AVFoundation reader: one video and one audio track, both 4,049.9 s; 121,497 frames and 194,395,200 samples (exactly 1,600 a frame) decoded to the end. Of its 52 scenes, the 44 with a steady middle of 10 s or more are within 0.1 dB of their targets; the loudest peak is −13.2 dBFS.
- Independent review (Sonnet, read-only) of the diff: "pass with minor findings", no concurrency defect found. Fixed: Limitations still said "Sound: there is none" (now the player and web pages are silent, videos have sound); a reel with no scene would trap (now no sound); the first scene's levelling counted against the watchdog (now `prepare` before the pulls); one drain semaphore for both queues (now one each); tests added for a one-scene reel and short clip, the voices held, and the level table. Answered: the level tests' 1 dB tolerance passes on every run so far; byte-for-byte holds per Mac and OS (above); the traffic is 8.6 dB down, not 10 (stated above); Cancel with sound is covered by VX1a's Cancel tests, which now run with sound on; `testNoSoundIsTheSilentExport` compares two runs, and the comparison with VX1a's own binary is the measurement above.

## D-0079 — The download list is published, and Ethan Frome is a download, not bundled (P5)

Date: 2026-12-26
Status: Implemented
Approval: User-approved (works, 2026-12-26) (the publish and the unbundling are the owner's; the details are the lead's; the owner accepted deck p5-first-download-2026-12-26, no notes)
Made by: lead (Staged Coding, chunk P5)

**Decision:**
- **Published.** The `packs` release in this repository is a pre-release (never Latest), its tag at `main`'s `92304ce`. It holds `packs.json` (`pack-list/1`, 864 bytes) and `ethan-frome-3.stagedreel.zip` (263,453 bytes, sha256 `7c166ba51f80ab6a9adec897fa5e88b6a226a2c18dda448500e6cba6ab937978`), made by `make-pack-list.py`; unzipped, the pack is HouseStyle's v3 byte for byte.
- **`needs` is 1.1.0** in the list, because Get More Reels is new in 1.1.0. The pack's own `pack.json` still says 0.1, so the list's value comes from a new `--needs` option on `make-pack-list.py`, and the pack's bytes stay HouseStyle's.
- **Unbundled.** Ethan Frome left `STARTER` and `Resources/Packs`. Plan 9 and Street Scene are unchanged. Its Get More Reels row reads **Download**, or **Installed** once downloaded.
- **Its checks.** Tests read bundled copies only (D-0067), so they now check that Ethan Frome isn't bundled, and the pack's own checks run where the download is made. `check-export.sh --all` (the gate's export step) still draws Ethan Frome's trailer, from HouseStyle's export beside the main checkout when it's there (about 60 s), and says it skipped it otherwise.
- **Saved reels.** A reel of your own can use only Ethan Frome's stock, which is the app's house stock byte for byte, so it keeps working without the pack. A scene that names one of Ethan Frome's own drawings by hand (the maker never offers them) can't be drawn until the pack is installed. No released Staged bundled Ethan Frome (1.0.0 had Plan 9 and Street Scene), so no user loses it.

**Why:** the owner chose Ethan Frome as the first download, out of the bundle, for 1.1.0 (`R11-PLAN.md`: "Do P5 now").
**Alternatives:** editing the pack's own `needs` (it would no longer be HouseStyle's bytes); editing `packs.json` by hand after the script (not reproducible); keeping Ethan Frome's content test by reading HouseStyle's files (against D-0067); dropping its export check (it costs a minute).
**Consequences:** Until 1.1.0 ships, no released Staged reads the list; 1.0.0 has no Get More Reels, and a 1.0.0 build shows **Needs Staged 1.1.0**. The release notes say 1.1.0 "isn't out yet", so R11 updates them. The Debug reading test draws on two packs, so it has captions in four bands, not six (BACKLOG `reading-test-downloads`). Help ▸ Credits lists bundled packs, so a downloaded Ethan Frome is credited there only through its house production's reel.
**Verified:** `curl -L` of both files from the official URLs: the same bytes, sizes and SHA-256 as the list, through GitHub's redirect to `release-assets.githubusercontent.com`. The unchanged Debug build (1.0.0) on a scratch store showed **Needs Staged 1.1.0**. A scratch copy of it with its version set to 1.1.0 (re-signed ad hoc, never installed), with `--hide-bundled ethan-frome` on a scratch store and no `--pack-list`, logged `packs: installed ethan-frome version 3`. The installed copy matches HouseStyle's v3 (`diff -rq`), and the trailer played (`open "Ethan Frome · Trailer" with 3 scenes, 104.50 s`). After the unbundling, the gate's Debug build (version set to 1.1.0 the same way) showed six reels, then **Download**, **Installed**, and Ethan Frome under **Added**. `scripts/gate.sh`: `gate: PASS` (693 passed, parity 744 of 744, three trailers' export checks). Deck p5-first-download-2026-12-26: accepted, no notes.

## D-0080 — In the water: `sink` and `swim` in house reels (SW1)

Date: 2026-12-26
Status: Implemented
Approval: User-approved (works, 2026-12-26): the owner chose "Approve as proposed" on SW1's proposal (through the PM) and accepted both looks in deck `sw1-water-2026-12-26` (a ship going down; someone swimming), no notes. Not seen in use, so still the lead's: the plunge's default depth past the brief's, a jump needing a written `surface`, `facing` on a sink ignored, the problems' wording and the 200 caps
Made by: lead (Staged Coding, chunk SW1); built by implementation-specialist (Sonnet) from the lead's brief

**Decision:** House reels play two new verbs for things in the water. They draw only the motion: nobody drowns, nobody is hurt, and nobody goes down inside a ship.
- **The water.** A place's `env.water: [top, bottom]` band, or a `surface` y written on the action (it wins, and needs no band). The surface for an actor is its own `y` where the action starts, which must be within 10 units of the band. No new frame band, `env` key or recipe block.
- **The hiding.** Frame items carry a private `_surface`; HouseScene clips each of the item's marks to the half-plane above it (intersected with any clip a mark has; an empty result becomes a far one-unit speck, since an empty clip path clips nothing) and draws one wave line across the item, in the band's wave colour at 2.5 units, only when part of it is above the surface and part below. Strokes stay strokes. Nothing is drawn in front. An item without `_surface` takes the old path. A held prop is in the actor's marks, so it is clipped too.
- **`sink`** (a vehicle that doesn't fly; read only as written): `how` `plunge` (default) or `dive`, `to` (the left edge's x it moves ahead to), `depth`, `surface`, `seconds`. A plunge settles as time², tips bow-down to 25° (smoothstep) over the first 60%, about the surface point a third of its length from the bow, and drifts ahead a tenth of its length without `to`. A dive is eased (cosine) and tips at most 4° (sin). The bow is the way the drawing faces (`vehicle.faces`, turned by a flip). The default depth clears the drawing as tipped at the end, plus 10 (a dive: its height + 10): then it is gone, hidden after, and anything it does later is reported and left out. A smaller `depth` holds it there. A vessel with anyone inside at the start (or boarding during the sink) is reported and the sink left out. It may say, think and wait in its scene; its wheels don't turn; a second sink is reported. Coming back up is not part of this (BACKLOG `house-surface`).
- **`swim`** (a person; read as `swim`, `bathe`, `tread-water`, as written): `to` (an x, or `[x, y]`'s x), `start` `in` (default), `jump` or `wade`, `surface`, `seconds`. The figure is set so the surface crosses 6 units (× scale) below the shoulders (the near arm's pivot at rest), bobbing 3 units every 1.2 s. Across: a crawl, the arm angle falling (the rig's 90 is forward, 180 up), near and far in opposite phase, a stroke every 1.6 s, leaning 10° into the travel. On the spot: both arms sweep at the sides every 2.4 s. A `jump` is a 0.8 s arc, 30 ahead and peaking 40 above where they stood, arms up, then 0.3 s down to the chin (the head box's foot) and 0.3 s up, with three wave lines widening at the entry over 0.6 s; it must write `surface`, since the surface is otherwise where they stand. A `wade` starts within 10 units of the surface and walks in, the water reaching the shoulders over 1.2 s. The next move rises them to stand at the surface over 0.8 s first; a `board` goes into a boat from the water and a `climb` up a ladder from it, clipped. Say, think and waits keep them swimming. No new pose.
- **`--check`**: the problems and notes in FORMAT-2 §18.4 (SW1's hand-back), with caps of 200 sinks and 200 swims.
- **The reel maker** reads the three swim words and `sink` as written (`ReelDraft.resolved`), never as a typo of `sit`; it keeps such actions as written and adds none itself.

**Why:** the adaptation engine's first live story, Caspak, stopped at a liner sinking and a U-boat diving (u3, u40) and at swimmers (u3, u12, u91, u190); the owner's rule is "always ask for a new move". SW1's proposal was approved as proposed.
**Alternatives:** a water piece drawn in front of the actor (new art, and a layering change); the band's top as the surface (it is the far edge of a side-on view, not where a near ship floats); a stroke pose (new art; the owner's look accepted the rig's arms); a jump's surface guessed from the band (the band holds depth, so any guess would be wrong somewhere); a separate verb per kind of ship.
**Consequences:**
- HouseStyle writes FORMAT-2 §18 from SW1's hand-back and draws Caspak's liner and U-33 as `kind: "vehicle"`, `moves_by: "still"`, keel on the ground line. No water piece and no swimming pose.
- Whatever is drawn behind an actor below the surface shows through where it is hidden (BACKLOG `house-water-show-through`). A board from the water shows the swimmer waist-deep beside the boat for its moment (`house-board-from-water`).
- A swimming reel's web page is about twice the size of a plain one: each clipped limb is a new shape per frame (`web-swim-size`). The wave line and clip rect are snapped to grids, which saved 4%.
- `Seg` gains `sink`, `swim` and `surface`; HouseScene reads `_surface` and `_splash`. Three existing tests that scan every reel for coast, climb or flight paths skip the `sw1-` reels, as they skip `sl1-`.
- From the independent review: no critical or high finding; the medium (web size) recorded above; `facing` on a sink is now reported; four test gaps filled.
**Verified:**
- `HouseWaterTests` (30): positions, tilts and pivots at set times against the formulas; every placed mark's clip above the surface; rendered pixels below the surface equal to a render without the actor (a steamer, a held sub, a swimmer, a climber); the wave line's place; gone and held; the jump, wade, rise, board and climb from the water; say keeping the swim; the frame one size; all 35 planted problems and the notes by exact text; the caps; no other reel in the water; the maker reading the words as written.
- `scripts/gate.sh` on the final tree: 722 passed, 0 failed; parity 744 of 744; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- House stills of 52 existing reels, `836ca22`'s release StageRender against this tree's (before the review round): 2020 of 2020 identical. WebKit export stills PASS for `sw1-sink` and `sw1-swim`.
- `StageRender --check`: `sw1-sink`, `sw1-swim` and `sw1-look` ok, no problems.
- An independent review (Sonnet, read-only): no critical or high; findings fixed or recorded above.
- Deck `sw1-water-2026-12-26`: both looks **accepted**, no notes (clips from `StageRender --export-video`). The player window itself was not yet seen (SW1's hand-back).

## D-0081 — Automated release checks: a runner beside the gate, a check copy with its own bundle id, `--isolated` (AC1)

Date: 2026-12-26
Status: Implemented
Approval: User-approved (works, 2026-12-26): built, the gate passes, and the runner ran on the real apps with the owner's files proved unchanged (Verified). Not seen: the refusal when a Staged app is running
Made by: lead (Staged Coding, chunk AC1), from the research and the PM's brief (`AUTOCHECK-RESEARCH.md`, `AC1-BRIEF.md`)

**Decision:** The machine part of the manual release checks runs from its own script, `scripts/release-checks.sh --release <app> --debug <app> [--network] [--only <id>] [--out <folder>]`, not from the gate.
- **Isolation by a check bundle id.** Every app run is a copy in scratch, with `CFBundleIdentifier` set to `io.github.big-shame-software.Staged.check` and ad hoc re-signed. Its preferences, caches and saved window state are its own. The runner refuses to start if it can't make the copy, if a gate is running, or if another check copy is running. It deletes the check domain, its saved state, its caches and the copy at the end. Debug runs always get `--isolated --store <scratch>` and `-ApplePersistenceIgnoreState YES`. The runner checksums the owner's preferences file, the domain as `defaults export` serves it, and every entry and file's bytes in `Application Support/Staged`, before and after; any difference fails the run, whatever the checks said.
- **`--isolated`** (Debug only) is belt and braces on top of the bundle id. It sets `Remembered.muted`, and routes the writes that went round `Remembered`:
  1. the reading speed (`Player.setReadingSpeed`) now saves through `Remembered.set`;
  2. keep speed: Settings' toggle and the self-test go through `Remembered.setKeepSpeed`, which keeps a muted run's change for that run only (the self-test used to write the owner's setting and then delete it);
  3. the sidebar's width (`@AppStorage`) keeps a muted run's drag for that run only;
  4. AppKit's and SwiftUI's window-frame autosave and window restoration are switched off on every window as it updates (`Remembered.isolateWindows`); the Catalogue and Get More Reels windows set no autosave name;
  5. recent documents are not noted;
  6. the Debug reading test saves into `--store`, not the real `Application Support/Staged/Reading Test`.

  `--isolated` without `--store` quits at launch (exit 2). In a normal run every one of these behaves as before. Items 1 to 3 also apply in the runs that were already muted (`--selftest`, `--ax-dump`, `--end-probe`), which is what `muted` already promised.
- **Check 7 and the guard** are `scripts/check-product.sh <app>`: version, build and copyright equal `project.yml`'s, the N©! line, `Packs/`, `catalogue/` and `productions/` present, `codesign --verify --deep --strict`, and none of seven Debug hook strings anywhere in the bundle. `release-build.sh` runs it after `check-bundled.sh` (one line). The hook strings are all longer than 15 bytes: Swift keeps shorter strings inside the code, where no search finds them.
- **The log reader** is `EndProbeLog` in StageCore, with tests, and a small `ReleaseCheck` executable in the StageCore package that the runner builds. It ticks nothing.
- **The report.** `report.md` and `results.json` in the scratch folder, with every log and still kept; the last line says how many passed and which checks still need the owner. It never ticks a box in `docs/manual-checks.md`.

**Why:** the owner's hour of manual checks can mostly be done by the app's existing Debug hooks. Debug and Release share one bundle id and one preferences file, and the pack store isn't bundle-id based, so a check run must never use the real id or the real store. The gate runs in worktrees, sometimes two at once, and must stay fast and windowless; these checks take the screen.
**Alternatives:** a gate step (fights over the screen, slows every chunk); XCUITest (a new target, a signed runner, permission prompts); a separate macOS user or a VM (heavy, the owner's grants don't carry); `-NSUserDefaults` arguments (writes still reach the shared file); `--isolated` alone without the bundle id (AppKit's own keys, such as the panels', can't be routed: BACKLOG `isolated-appkit-keys`); the log reader in the shell (no tests).
**Consequences:**
- AC2 to AC6 add their checks to the runner and `ReleaseCheck` (BACKLOG `ac2-pure-checks` to `ac6-release-layer-deck`). Docs last, after AC6.
- The StageCore package gains an executable target; nothing ships it.
- `release-build.sh` fails a Release product that carries a Debug hook string.
- **`--isolated` goes last** on the command line, or before another flag: AppKit reads `-name value` pairs from the arguments, and `--isolated --store <folder>` left the folder on its own to be opened as a file, so the player's picture never drew. Found in AC1's first run, by experiment; the runner puts it last.
- **The probe can't read the controls** of an app started from a shell (the Play button and scrub bar log "-"), with or without `--isolated`. The reader then checks the clock only, and says so in its verdict.
- The guard samples seven long hook strings; the short ones (`--end-probe`, `--isolated`, `--window-shot`) rest on `#if DEBUG` alone. A sample, not a proof.
**Verified:**
- `scripts/gate.sh` on the final tree: 735 passed (base 722), 0 failed; parity 744 of 744; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- `EndProbeLogTests` (13), including a real log from the run below.
- `check-product.sh`: PASS on this tree's Release build (made by `release-build.sh`'s new line, from a copy pointed at scratch so R11's candidate in `/Users/Shared/bss-release` was not touched); PASS on R11's 1.1.0 (4) product with R11's `project.yml`, FAIL (version, build) with this tree's; FAIL on that product with a planted `--export-video-to` (re-signed, so only the guard fails); FAIL on the Debug build, all seven strings found in `Staged.debug.dylib`.
- `release-checks.sh` (full, `--only 7`, `--only plan9-end`): 2 of 2, 1 of 1, 1 of 1 passed; isolation pass each time. Plan 9's trailer stopped at 77.70 s of 77.70 s; the window shot shows Play and 78 / 78 s. The isolated copy left no keys in its own domain. The owner's preferences file, defaults domain and Application Support/Staged had the same SHA-256 before the first run and after the last, by the runner's checksums and by separate ones.
- Refusals seen: a scratch folder inside the repository (nothing made); `--isolated` without `--store` (the app exits 2).
- An independent review (Sonnet, read-only): one high (bash 3.2's empty arrays under `set -u`, already found and fixed), three medium (a running Staged, overlapping runs, `swift build` in the repo) and lows; fixed, or answered in AC1's hand-back.
- Not seen: the refusal when a Staged app is running; a run with the owner's real Staged open.

## D-0082 — The release checks' driver: a Debug `--release-check-drive` that reads the windows' models (AC3)

Date: 2026-12-26
Status: Implemented
Approval: User-approved (works, 2026-12-26): built, the gate passes, and the full release-checks run passed with the owner's files proved unchanged (Verified)
Made by: lead (Staged Coding, chunk AC3), from the PM's brief (`AC3-BRIEF.md`) and `AUTOCHECK-RESEARCH.md`

**Decision:** `scripts/release-checks.sh` gains checks 1, 2, 5, 6, 9, 14 and 15 on AC1's isolated Debug copy, driven by one Debug-only driver in the `SelfTest` style: `CheckDriver` in `StagedApp.swift`, started by `--release-check-drive <verb>`.
- **It reads the models the windows show, not the accessibility tree.** An app started from a shell gives `--ax-dump` nothing below a window's root (AC3's first run, as AC1 found for the probe). The driver logs `check:` lines from `Player`, `Library` and `CatalogueModel`; `ReleaseCheck` (StageCore's runner tool) and the runner read them.
- **Verbs:** `step-through` (Space to play, then at each hold a stop logged and moved on, by Space and by the picture's click in turn, to the end); `catalogue` (every group and drawing, the chosen drawing in the inspector's own words, each `--release-check-search` through the window's search); `library` (the shelf, the length choice, a note and a sheet once the launch arguments' adds and removes are done; `--release-check-confirm-remove` clicks the sheet's own Remove button; `--release-check-play <length>` plays from the length choice as Return does). `--release-check-shot` saves a window; `--release-check-speed` sets the speed. Without `--isolated` and `--store` it refuses (exit 2); `muted` alone (which `--end-probe` also sets) is not enough (from the review).
- **Space is a real key event, the click is the handler.** Space is posted to the app's own queue, so it goes through the player's key monitor. A made-up mouse click never reached SwiftUI's tap gesture (tried: posted to the queue, `NSWindow.sendEvent`, straight to the hosting view): an app started from a shell is never the active app, because macOS keeps the front for the app in use (`NSApp.activate`, with or without `ignoringOtherApps`, and `open -a` all left it inactive), and a click on an inactive window only activates it. So the driver calls the picture's click handler, `player.press("click")`, what `StepClick` calls. The player's own log then says which way each stop was left (`key:` or `click:`), and the check counts both. The real click stays the owner's, once.
- **Window shots are compared inside the picture's border only** (`WindowShot` in StageCore): the picture is found by its 2-point black border, the still is drawn by `StageRunner` at the picture's pixel size and time, and the two are compared inside an 8-pixel margin: mean at most 2 of 255 a channel, at most 0.2% of pixels more than 32 apart. First good runs: worst mean 0.08, no pixel over 32.
- **Two app lines besides the driver:** `CatalogueWindow.model` and `CatalogueInspector.kind(_:)` lose `private` so the driver can read them. Nothing else in Standard code changes.
- `check-product.sh`'s guard looks for six more strings, every driver flag: `--release-check-drive`, `-confirm-remove`, `-search`, `-shot`, `-speed` and `-play` (13 in all).
- `RELEASE_CHECKS_BREAK=<check>` breaks one expected fact on purpose (a wrong title, a catalogue list one short, a planted file in the store, the wrong reel's holds, a missing drawing id, a still from the reel's start), so each check can be shown to fail. The report says so in bold when it is set.

**Why:** the brief asks for the player, library and Catalogue checks with one Debug driver as the chunk's only app change. The accessibility tree, which the research planned to read, is empty in a shell-started app, and synthetic clicks can't reach an inactive window; reading models and calling the handler were the ways left that still go through the app's own code.
**Alternatives:** XCUITest (a new target, a signed runner, permission prompts; the brief rules it out); System Events (needs an Accessibility grant, AC6); `--ax-dump` (empty here); a Debug log line in each window (more app changes than one driver); making the app active by a private API (not justified for a check).
**Consequences:**
- Debug-only code grows by one enum (about 240 lines). Release is unchanged; the guard passes on a Release product and finds both new strings in the Debug build.
- **Arguments:** every `--flag value` pair first, flags with no value last (before `--isolated`). A lone flag in the middle (`--step-through`, `--end-probe`) took the next flag as its value and left that one's value to be opened as a file, and no window was made. Found twice in AC3; written in `run_debug`'s comment.
- The real Space press, the real click on the picture, the Add Reel… panel and the cover's menu stay the owner's, once each; the report says so per check.
- The Catalogue window's shot draws its selected sidebar row black and its inspector blank (`cacheDisplay` doesn't draw materials), so that still is weak for the owner's glance. AC6's deck should take its stills another way.
**Verified:**
- `scripts/gate.sh` in the worktree, after the review's fixes: 741 passed (base 735), 0 failed; parity 744 of 744; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- `WindowShotTests` (6). The transparent-pixel test fails (2 failures) with the alpha test taken out of `Pixels.dark`, and passes with it.
- The driver refused, exit 2, on a check-id copy started without `--isolated` (with `--end-probe`, which sets `muted`).
- `check-product.sh`: PASS on a Release build made in scratch from this tree (13 strings looked for); FAIL on the Debug build, with all six driver strings found.
- An independent review (Sonnet, read-only): requires correction; two medium (the driver's guard on `muted`, a test that didn't discriminate) and four low. Fixed: both medium, the guard's list, a comment on the size text, the last line's wording. Answered: check 6's store path (`Packs/<id>`, PackStore's layout).
- `release-checks.sh --release <scratch Release build> --debug <worktree Debug build>` (after the review's fixes): 8 of 8 passed (1, 2, 5, 6, 7, 9, 14, 15), isolation pass; Plan 9's trailer stopped at 77.70 s of 77.70 s; 16 stops at StageCore's 16 holds, 8 left by Space and 8 by the click; window shots within mean 0.08.
- Each of 1, 2, 5, 6, 9, 14 and 15 failed with `RELEASE_CHECKS_BREAK` set to it.
- The owner's preferences file, defaults domain and Application Support/Staged had the same SHA-256 at the start of the day and after the last run.

## D-0083 — The house head draws a principal's own head and short and full beards (HD-S)

Date: 2026-12-26
Status: Implemented
Approval: Agent-selected, not user-approved. The look is HouseStyle D-0160, whose six study heads the owner accepted 6 of 6.
Made by: lead (Staged Coding worker, Opus), from the PM's HD-S brief

**Decision**
- `HouseHead` ports HouseStyle D-0160 line for line from `front_head.py`, as D-0031 and D-0066 did:
  - `"top": "own"` with `"own": {"about", "shapes": [{"layer", "ink", "d"}], "bald"}`;
  - `behind` shapes are drawn before the head disc, `over` shapes after every named top's code;
  - inks: `hair` (black, or grey with `"hair": "grey"`), `hat` (black) and `colour` (the head's own `colour`, not time-adjusted, as a fedora's isn't);
  - `"beard": "short"` or `"full"`, a key of any head, drawn in the hair's ink after the top and before the moustache; front_head.py's two path strings are kept verbatim.
- **Read strictly** (`HouseOwnHead`, `HouseHeadSpec`), in a drawing's `house_head`, its `variants` and a reel's `head`. Refused, each with a plain message:
  - relative or unknown path commands, a command without its numbers, numbers before `M` or after `Z`, a malformed number;
  - more than 8 shapes or 48 coordinate pairs;
  - a point outside head_check.py's box (x within ±24, y from −32 to 20, curves flattened to 8 steps);
  - an unknown layer, ink, beard or key;
  - `top: "own"` with no `own` block;
  - the `colour` ink with no head `colour` (front_head.py would fall back to black; head_check.py refuses it, and so does Staged).
- An `own` block on a head whose top isn't `own` is still read strictly, then ignored, as front_head.py ignores it, so a variant can change the top and keep the block.
- A `"beard": null` means no beard, as head_check.py allows; a scene can use it to take a drawing's beard off Any other value but `"short"` and `"full"` (`false` included) is refused.
- HouseStyle's look checks (eyes and brows clear, the scalp covered unless `bald`, distinct silhouettes) stay in `head_check.py`; Staged doesn't repeat them. `bald` is read and kept, and changes nothing drawn.

**Why:** Caspak's principals need their own heads (owner: "we need character specific heads"), and Staged must draw any head HouseStyle draws, exactly.

**Alternatives:**
- Read `own` from a promoted shared set (`house-tops.json`). That format comes with HouseStyle's HD2.
- Skip the box check. Rejected: a shape far outside the head would draw across the scene.
- Default the `colour` ink to black as front_head.py does. Rejected: head_check.py refuses it, and a silent black would hide the slip.

**Consequences:**
- A reel can give a person an own head through `head`. The LLM prompt says not to write one: those are made and checked in HouseStyle.
- The reel maker's cast inspector shows a blank Hair picker for an own head and has no beard field; both are kept as written (BACKLOG `hds-inspector-own-beard`).
- `house-tops.json` waits for HD2.

**Verified:**
- `HouseHeadTests`: 46 of 46 references, 0 differing pixels. The 9 new references, made by `scripts/house-head-refs.py` from front_head.py, are byte-identical over two runs. The 6 study specs equal `studies/heads-own/heads-own.json`'s. The 37 old ones regenerate byte-identical.
- Mutation: with the over shapes and beards turned off, the golden test failed on 9 cases.
- Refusal tests for every rule above, and tests for variants, merging and paint order.
- A scratch reel giving an actor the tug captain's head passed `StageRender --check` and drew as expected. A bad head was reported and ignored.
- `scripts/gate.sh` on the final tree: 739 passed (base 735), 0 failed; parity 744 of 744; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- An independent review (Sonnet, read-only): PASS WITH MINOR FINDINGS, no high or medium. A command written with no numbers (`M0,0 L`) was accepted; it is now refused, by test. Tests now assert how the parser reads implicit repeats, `1-2`, `3.5.5` and exponents.


## D-0084 — Release checks for the two exports: ReleaseCheck reads the video with AVFoundation and runs the page in WebKit (AC4)

Date: 2026-12-26
Status: Implemented
Approval: User-approved (works, 2026-12-26): built, the gate passes, and the release-checks runs passed with the owner's files proved unchanged in each run (Verified)
Made by: lead (Staged Coding, chunk AC4), from the PM's brief (`AC4-BRIEF.md`) and `AUTOCHECK-RESEARCH.md`

**Decision:** `scripts/release-checks.sh` gains checks 10 (Export Video) and 11 (Export as Web Page) on AC1's isolated Debug copy.
- **The checker is two new `ReleaseCheck` verbs, not a separate script:** `video` reads the file through AVFoundation (as a player does) and `web` runs the page in a `WKWebView`. Both take their expected facts from StageCore's reading of the reel (its timeline at Standard, its words, its rights notice) and from `pack.json`, never from the export's own numbers. The pure parts (the bars, where the picture sits, the compare, the sound's level, the file's facts) are `ExportCheck` in StageCore, with tests. No new dependency: AVFoundation, AppKit and WebKit only.
- **Check 10:**
  - the panel's defaults are read from the save panel's own controls by one new Debug hook, `--export-video-panel-read` (logs, cancels the panel, quits; in the guard's list);
  - Plan 9's trailer, exported by the Debug copy: H.264, 1920×1080, 30 fps, within 0.1 s of the reel's length, one video and one audio track;
  - the edge columns of five frames black within 2 of 255 (`ExportCheck.barLimit`): the export fills them with 0, but H.264 decodes some of that black as 1;
  - the frame in the middle of the first balloon after the opening card against StageCore's still, inside an 8-pixel margin, with AC3's tolerance (mean at most 2, at most 0.2% over 32). The frame is compared by the numbers the file holds: the decoder tags it as HDTV, and drawn into sRGB under that tag every value moves by several steps (mean 9.5 in the first run, none over 32), although the numbers equal the still's;
  - the sound: RMS from −36 to −24 dBFS over the whole file (Plan 9's trailer measures −30.2; 6 dB either way);
  - Cancel: the full length cut to 20 s, its window closed at 50%: the run stops (exit 1, "video: stopped, no export running" and no "wrote"), leaves nothing in its folder, and the export's own temporary folder (`TemporaryItems/NSIRD_Staged_…`), which the check sees during the run, is gone after;
  - the time: StageRender's release `--export-video` of the same trailer, wall time under 60 s, never the Debug app.
- **Check 11:** two pages exported by the Debug copy, Street Scene's trailer (the opening card carries the rights notice; one scene) and Plan 9's (two scenes, for the Chapter menu): the card's words and the notice in the picture at the card's middle; one Chapter entry per scene, and choosing the first, middle and last moves the clock to that scene's start; Speed 2× and 0.5× timed inside the page within 10%; About this reel opens with the pack's credit and the notice. The page's window sits at the screen's corner, 2% opaque, for a few seconds: WebKit runs no animation frames for a window off the screen, so the clock never moved there.
- `RELEASE_CHECKS_BREAK=10-panel|10-size|10-bars|10-frame|10-sound|10-cancel|10-time|11-card|11-chapter|11-speed|11-about` breaks one assertion group (a muted export, no Cancel, a wrong expected size, a spoiled page, and so on).
- The report says "mechanics pass"; the owner's part is the listen and the real save panel for 10, one open in real Safari for 11.

**Why:** the brief asks for an AVFoundation checker and DOM assertions in a headless WKWebView. One tool already holds the runner's readers; two more verbs keep them together and build with the runner.
**Alternatives:** a Swift script per check (as `export-stills.swift`: slower to start, and a second place for the same reel reading); ffprobe (a new dependency); a pixel-exact frame compare (H.264 is lossy); colour-managed frame compare (fails a good file on a tag, not on the picture); the page's own `#selftest` (the page judging itself).
**Consequences:**
- Check 11 shows a nearly clear window at the screen's corner for about ten seconds.
- The exported video is tagged in a way a colour-managed player may show a few steps away from the player's picture; noted in BACKLOG (`video-colour-tag`), not checked here.
- AppKit's save-panel keys land in the check copy's own domain and are removed at cleanup.
**Verified:**
- `scripts/gate.sh` in the worktree: 760 passed (base 755), 0 failed; parity 744 of 744; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- `ExportCheckTests` (5), among them a real 2 s export read back. At 720p and at 1080p an edge column decoded as 1, which is why the bars allow 2.
- `check-product.sh`: PASS on a Release build made in scratch from this tree (14 strings); on the Debug build it finds `--export-video-panel-read`.
- `release-checks.sh --only 10` on the Debug copy: pass. Panel trailer, 1080p, Sound on; avc1 1920×1080 at 30 fps, 77.700 s (the reel 77.700 s), one video and one audio track; bars at most 2 at five times; balloon frame mean 0.50, none over 32; sound −30.2 dBFS (peak −16.5) in the Debug export as in StageRender's; Cancel at 56%, nothing left, `NSIRD_Staged_…` seen during the run and gone after; StageRender's release export 10.0 s (10.2 and 11.2 s in other runs, the Mac's load average 15 to 55).
- `--only 11`: pass. Street Scene's card and notice at 13.9 s; Plan 9's chapters 1 at 0.00 s and 2 at 1.00 s; Speed 2× at 1.98 to 2.00×, 0.5× at 0.49 to 0.50×; About with the credit (and Street Scene's notice).
- Each of the eleven `RELEASE_CHECKS_BREAK` values failed its group: the panel said 1080p not 720p; 1920×1080 not 1280; column 300 brightest 244 to 254; the still at 0.5 s gave mean 76.8; the muted export had no audio track; without Cancel the (full) file was left and the run quit 0; 10.2 s not under 1 s; the card's words missing; the Chapter menu one short; Speed played at 1×; About's credit empty.
- The full run with a scratch Release build: 10 of 10 passed (1, 2, 5, 6, 7, 9, 10, 11, 14, 15), isolation pass.
- An independent review (Sonnet, read-only): PASS WITH MINOR FINDINGS. Fixed: the web verb's missing deadline (90 s), the timed export's file not checked, WebKit's persistent store, a typo; the report now says the colour tags are not checked. Answered: `blocking` is safe in Swift 5 mode (the package's), noted for Swift 6.
- In every run the owner's preferences file, defaults domain and Application Support/Staged were byte-identical before and after. Between runs they changed (a `caspak` pack installed in the owner's library at 17:05 and 18:06 local, the preferences written at 18:09), when none of these runs was going.

## D-0085 — Release checks 12 and 13: Get More Reels against a local list by default, and the reel maker through the driver (AC5)

Date: 2026-12-26
Status: Implemented
Approval: User-approved (works, 2026-12-26): built, the gate passes, and `--only 12`, `--only 13` and the full run passed with isolation proved in every run (Verified)
Made by: lead (Staged Coding, chunk AC5), from the PM's brief (`AC5-BRIEF.md`) and `AUTOCHECK-RESEARCH.md`

**Decision:** `scripts/release-checks.sh` gains checks 12 and 13 on AC1's isolated Debug copy, with two more verbs for AC3's driver (`CheckDriver`, D-0082).
- **Check 12 runs without the network by default.** It makes a list and a download file with `make-pack-list.py` from HouseStyle's copy of Ethan Frome beside the main checkout (the same folder `check-export.sh` uses), with `needs` set to the build's own version, and gives the app that list with `--pack-list` (a `file://` address, which Debug allows). Only `--network` makes the app fetch the real list on GitHub; the runner then fetches the same file to read it on its own. If the real list needs a newer Staged than the build (1.1.0 against 1.0.0 until R11's version lands), a second scratch copy says that version (P5's way); the report says so.
- **What check 12 asserts:** the row's own second line (`PackRow.details`, now a static function) against the list, read independently by `ReleaseCheck get-more`: the size as the row writes it (read, not hard-coded: 263 KB today) and each length with its minutes. It also asserts Download, then every state the row goes through, to Installed at the list's version; the app's `packs: installed <id> version <N>`; the pack on the shelf under Added; `diff -rq` of the installed folder against the pack it came from (HouseStyle's copy, refused if its version isn't the list's); the trailer's opening card has "Content warning" from 0 s, its window against the still there; and it plays to its end.
- **Check 13** saves a new reel through the maker's Debug hooks (`--maker-new`, `--maker-add stock/cast/robin-the-grown-up 0.45 0.8`, `--maker-bar-add robin say 1 "Good morning."`, `--maker-save-as` in scratch). The driver's `maker` verb waits for the save and the check, then logs the check's own summary line (`ReelMakerModel.checkSummary`, moved out of the view unchanged) and whether the maker's list noted the file (it must not, in an isolated run). It also asserts: the file has `actors.robin` using Robin and a `say` with those words; reopened in the player, the words are up (`ReleaseCheck find`) and the window at their middle matches the still (AC3's tolerance); it plays to its end.
- **`StageRender --check` runs on a copy of the saved reel that names the app's bundled catalogue.** A maker reel names none, and StageRender on the command line sets none (BACKLOG `rm1-render-catalogues`, as RM1 to RM7 did by hand). The plain file's result is kept in the log.
- **A known flaw is named, not failed:** after installing, the row offers Download again until the offers are recomputed. Check 12 reports it in its evidence; the PM made it fix chunk GM1 (BACKLOG `get-more-download-flash`).
- `RELEASE_CHECKS_BREAK=12` changes one installed file; `=13` saves a say with other words. `check-product.sh`'s guard looks for `--release-check-download` too (14 strings).

**Why:** the brief: routine runs with no network, the real list once per release behind `--network`, the same recipes as P5 and RM7, the maker's summary read from the app. The accessibility tree is empty in a shell-started app (D-0082), so the driver reads the models; two small refactors let it read the row's and the check's own words instead of restating them.
**Alternatives:** a local copy of the release's zip kept in the repo (it would go stale against HouseStyle's pack); hard-coding 263 KB (the brief rules it out); `StageRender --check` with a new `--catalogue` option (a CLI change outside this chunk; BACKLOG has it); failing check 12 on the flash (the PM made it a separate fix).
**Consequences:**
- Check 12 needs HouseStyle's export beside the main checkout (without it the check fails and says why). Once R11 sets 1.1.0, the `--network` run needs no second copy.
- The person's parts: for 13, the real drag from the Library onto the stage and the real Save panel, once each; for 12, nothing.
- App changes beyond the Debug driver: `GetMoreReelsWindow.model` is `private(set)`; `PackRow` is internal with `details(_:)` and `installedLabel(bundled:)`; `checkSummary` moved to a `ReelMakerModel` extension. Each gives the same strings as before.
**Verified:**
- `scripts/gate.sh` (worktree): 755 passed, 0 failed; parity 744 of 744; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- `check-product.sh`: PASS on a Release build made in scratch (14 strings); the Debug build carries `--release-check-download`.
- `release-checks.sh --only 13` and `--only 12` (local list) pass; `--only 12 --network` passed once against the real list (on a copy saying 1.1.0). The full run with a scratch Release build: 10 of 10 passed, isolation pass.
- `RELEASE_CHECKS_BREAK=12`: fails, "the installed folder differs from the pack it came from"; `=13`: fails, "the saved file: robin no-say … the player never shows "Good morning."".
- An independent review (Sonnet, read-only): accept, minor findings; fixed: the local list's URL is percent-encoded, Installed is matched exactly, the row's minutes are checked against the list's seconds, a redundant test removed.

## D-0086 — One list of moves in StageCore, printed by `StageRender --moves` as `stagerender-moves/1` (RB3-S)

Date: 2026-12-27
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged Coding, chunk RB3-S), from the PM's brief (`RB3-S-BRIEF.md`) and RB3A's proposal (HouseStyle D-0169)

**Decision:** `StageKit.allMoves` (`StageMoves.swift`) holds every move `StageRender --check` accepts as written, in the order Staged declares them: the eleven 0.1.0 verbs in `knownVerbs`' old order, then say, think, drive, stop, park, board, alight, climb, fly, coast, sink, swim, bathe and tread-water (25). Each has a family (which code reads it), its kinds (the reel maker's actor kinds it is for) and its FORMAT-2 section.
- The checker reads its words from the list: `knownVerbs`, `HouseReel.vehicleVerbs` and `riderVerbs`, the text verbs, and the climb, fly, coast, sink and swim tests are all made from it, and a house reel's action is read as written when its word is in the list. The per-move drawing code is unchanged.
- `StageRender --moves`, with no other argument, prints `{"format": "stagerender-moves/1", "moves": [{"move", "kinds", "spec"}, …]}` and exits 0; anything after it exits 2 with `usage: StageRender --moves`. The usage line lists it.
- Six of HouseStyle's 31 fallback words are not listed, because the check doesn't accept them as written: `leave`, `window`, `carry` and `put` are FORMAT-2 §4 verbs Staged doesn't play yet (BACKLOG `house-carry-put`; leave and window have no entry of their own), `pan` is a camera move in `shots` (§14.2) and `land` is a field of `fly` (§15.2).

**Why:** a new move had to be added by hand in Staged's several lists and in HouseStyle's copy. Now it lands in one list, and HouseStyle's engine and ReelBacklot read it from the StageRender they pinned.
**Alternatives:** printing the old lists joined at the CLI (two places still to keep in step); listing the six HouseStyle words anyway (the engine would then say Staged knows moves it walks); adding the kinds to the check (a behaviour change, out of scope).
**Consequences:**
- When HouseStyle's engine reads this list instead of its fallback, `leave`, `window`, `carry`, `put`, `pan` and `land` stop counting as known moves; a breakdown that names one gets a new-move ask, which is what the check does with them today. The PM is told in RB3-S's hand-back.
- staging/1 and plain staging/2 reels still read only the 0.1.0 verbs as written (`StagePlay.resolveVerb`); the family says which those are.
- `kinds` is information only: nothing checks an action's actor against it. A test holds the reel maker's add menus inside it.
**Verified:**
- `scripts/gate.sh` (worktree): 768 passed, 0 failed; parity 744 of 744; examples; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- `StageMovesTests` (7): the shape and plain ASCII; every listed word read as written by a real `HouseReel.check`; over 80 candidate words (the verb table, the maker's menus, HouseStyle's list, every verb in a bundled or test reel, near misses), the check accepts as written exactly the listed ones; the old lists unchanged in order; the six HouseStyle words not read as written; `StageRender --moves` exit 0 with stdout equal to the list, `--moves extra` exit 2.
- HouseStyle's `adapt/moves.probe` on the release StageRender, read only and under `LANG=C`: "25 moves from `StageRender --moves`", source stagerender.
- An independent review (Sonnet, read-only): no regression found; its four small findings were fixed (a dictionary lookup, ASCII-only JSON, a test that pinned HouseStyle's list dropped) or answered (the CLI test ran, not skipped).

## D-0087 — The Release layer: the Release check copy's real menus through Accessibility, and one Lightbox deck (AC6)

Date: 2026-12-27
Status: Implemented (its "cold open is named, not failed" part superseded by D-0088)
Approval: User-approved (works, 2026-12-27): built, the gate passes, and R and --deck ran in full runs with isolation proved (Verified)
Made by: lead (Staged Coding, chunk AC6), from the PM's brief (`AC6-BRIEF.md`) and `AUTOCHECK-RESEARCH.md`

**Decision:** `scripts/release-checks.sh` gains check **R** (`--release-ui` runs it alone), `--deck`, checks 3, 4 and 8, and a last line that counts.
- **R drives the Release product, not the Debug one.** The Release build made by `xcodebuild -configuration Release` into scratch is copied with the check bundle id and ad hoc signed, as before. Then `ReleaseCheck release-ui`, a Swift Accessibility driver (`ReleaseUI.swift`), opens it with `open`, as Finder does, and presses its real menu items. It reads About's "Version V (B)" against the copy's Info.plist. It chooses File ▸ Export Video… and reads the save panel's name, Length, Size and Sound from their ids (`video.*`); then it presses Cancel and checks that no window opened. It chooses Playback ▸ Reading Speed ▸ Slower, checks that the tick moved from Standard, and puts it back. It turns on Step Through Words, presses the player's `transport.play`, and waits until the player holds at the first words. Window shots come from `screencapture -l` of the window number.
- **Swift Accessibility, not System Events.** AppleScript to System Events needs an Automation grant as well, and that asks with a prompt. `AXIsProcessTrustedWithOptions` with the prompt off asks nothing. Without the Accessibility grant, R opens nothing and is reported "not run", with the one-time grant named (System Settings ▸ Privacy & Security ▸ Accessibility ▸ the app found up the parent chain). Shots likewise use `CGPreflightScreenCaptureAccess`, never the request.
- **The Release copy's store is redirected with `CFFIXED_USER_HOME`.** Release has no `--store`, and `PackStore.applicationSupportRoot()` has no bundle id in its path, so a plain Release copy would open the owner's `Application Support/Staged`. With CoreFoundation's fixed home set to a scratch folder, the copy's Application Support and caches go there. Its preferences don't: cfprefsd keeps them in the check domain, which the Debug copies share. So the runner clears the check domain and the copy's saved state right after R; AC6's first full run failed checks 1, 2, 9, 12 and 13 on R's Step Through Words before that. The runner's before-and-after checksums prove the owner's files are untouched.
- **The cold open is named, not failed.** Opening a reel while the app isn't running shows no window (BACKLOG `open-reel-at-launch-no-window`; the PM's fix chunk OR1). R tries it first and writes the result into its evidence. Then it launches with no file and opens the reel into the running copy (the PM's call).
- **The "Space ▸" cue is hidden from Accessibility**, so R reads the sign that goes with it: the Playback menu's first item reads "Next Words" exactly while `player.held`. The window shot shows the cue itself (BACKLOG `step-cue-hidden-from-accessibility`).
- **Checks 3, 4 and 8** run AC2's StageCore tests by class (`swift test --filter 'ReleaseCheck(3|4|8)'`), so each has its own result. When R passed in the same run, 8's "the menu itself, once" is done.
- **`--deck`** (`scripts/release-deck.py`) writes one Lightbox deck of every still and window shot into HouseStyle's `lightbox-decks/release-checks-<date>[-n]/`. It never writes into an existing folder and never removes one. There is one accept-change question per picture, asking what the research's "Still a person" column leaves the owner, with StageRender's still beside a window shot where the check compared one. The exported video is in it too, for the listen. The report links the deck and ticks nothing.
- **The last line** counts checks 1 to 15 and R in four piles: machine done, owner glance pending, not run and failed. `results.json` lists each pile.
- `RELEASE_CHECKS_BREAK=R-about|R-panel|R-speed|R-step` breaks one step on purpose; `R-grant` takes the missing-grant path.
- The runner's refusals match the gate's own shell and `pgrep -x Staged`, not any command line that mentions them (BACKLOG `release-checks-pgrep-self`). Not seen: a gate run from a path with a space or with shell flags.
- `--debug` is refused up front when a Debug check would run; `results.json` lists each pile as a JSON list (`[]` when empty); the isolation-fail path prints the same count line, marked as not counting (from the review).
- The `web` verb's `--shot` saves WebKit's own picture of the page at the opening card, for the deck.

**Why:** the brief asks for the real menus of the Release build, one grant and never a prompt, one deck for the owner's look, and a report that says what the machine did and what it didn't. Driving from outside is the only way to reach Release's menus without compiling hooks into it (the research's AC7 option, held back).
**Alternatives:**
- AppleScript to System Events: a second grant, with a prompt.
- XCUITest: a new target and a signed runner.
- A Check build configuration with hooks (AC7): risks shipping a hook.
- Leaving the store unredirected and running R on a scratch user: heavier, and the owner's grants don't follow.
- Failing R on the cold open: the PM chose to name it.
**Consequences:**
- R needs the Accessibility grant (and Screen Recording for its shots) for the app that runs the script; this Mac has both for the app that ran AC6.
- R takes the front for about half a minute, so run it on a quiet Mac, as the other checks.
- 3, 4 and 8 add a `swift test` to each full run.
- No app code changed; `check-product.sh`'s guard is unchanged (no new hook strings).
**Verified:**
- `scripts/gate.sh` on the final tree: 768 passed, 0 failed; parity 744 of 744; BUILD SUCCEEDED; check-export PASS; Help current; gate: PASS.
- The final full run (scratch Release build, the worktree's Debug build, `--deck`): every check passed. Last line: `of 16 (checks 1 to 15 and R): machine done 4 (7 4 8 12), owner glance pending 12 (R 3 1 2 5 14 6 9 15 10 11 13), not run 0`. Isolation pass. The deck `release-checks-2026-12-27-4` has 29 questions and passes Lightbox's `deck.py validate`.
- R: About "Version 1.0.0 (3)"; the save panel trailer, 1080p (1920 × 1080), Sound on, cancelled; Reading Speed Standard → Slower and back; Play held at the first words ("Next Words"), with the cue in the window shot. Each of `RELEASE_CHECKS_BREAK=R-about|R-panel|R-speed|R-step` fails R with what it saw; `R-grant` reports "not run: needs the one-time Accessibility grant: … ▸ Claude".
- The owner's four checksums were identical before and after every run (13 runner runs and both gates).
- An independent review (Sonnet, read-only): pass with minor findings, fixed (JSON lists, `--debug` refused up front, the deck's order and intro, the count line on the isolation-fail path, a wait before the domain reset, the person text without shots, the not-run line) or answered (no Files and Folders prompt was seen in any run).

## D-0088 — A file opened at launch opens the window itself, and check R fails a cold open with no window (OR1)

Date: 2026-12-27
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged Coding, chunk OR1), from the PM's brief (`OR1-BRIEF.md`)

**Decision:**
- **The cause.** RM1 (`6a82132`) made `ReelDocumentController` the shared document controller (`StagedApp.init`, `_ = ReelDocumentController()`), with a document class for the reel type. Since then a file given at launch (a Finder double-click with Staged not running) reaches its `openDocument(withContentsOf:display:)`, not `AppDelegate.application(_:open:)`. The override sends it to the player through `openAnyFile` and hands back no document, and SwiftUI opens no window of its own. The reel loaded, and nothing showed it.
- **The fix.** `openAnyFile` calls `MainWindow.showIfNeeded()` first. When the player's window isn't up and visible, it opens the `Window("Staged", id: "main")` scene with SwiftUI's own `openWindow` action, which `ReelCommands` keeps from its environment. The commands exist from launch, before any window. Until the action is there it tries again every 50 ms, for at most 2 s. The document controller keeps its role: the reel maker's opens still go to the maker, and every other open to the player.
- **Check R fails a cold open.** `ReleaseCheck release-ui` opens the Release copy cold on Plan 9's trailer first. If no window titled with a reel (not "All Reels", not "Staged") shows in 15 s, R fails. Before, it was a named finding (D-0087).

**Why:** The window has to show for the open from Finder, the most common way a person opens a reel. Opening the window where every file arrives covers a reel and a pack, at launch and later, the same way. A window that is already up is left alone.

**Alternatives:**
- `.defaultLaunchBehavior(.presented)` on the scene. Tried, built and run: still no window.
- Giving the document controller a document class only while the maker asks for an open. That would also change how maker windows restore, Save As and New Reel, for a bug outside them.
- Taking the controller out. That shows the window, which confirmed the cause, but it removes the reel maker's documents.
- Finding the Window menu's "Staged" item and pressing it. That leans on how SwiftUI builds its menus.

**Consequences:**
- A file opened while the app runs with its window closed now opens the window too. Not tried, before or after the fix.
- `MainWindow.open` holds an action from the commands' environment. If a later SwiftUI stops building commands at launch, the fallback logs `open: no window and no way to open one`, and check R fails.

**Verified:**
- Bisect by building Debug, each on a check copy (`open -n -a <copy> <trailer.reel>`, scratch store, `--isolated` where the tree has it). `6a82132^`: the window drew. `6a82132`: no `picture: draw` line. Today's tree without the `_ = ReelDocumentController()` line: the window drew.
- With the fix, cold: `open: the window isn't up, so it is opened`, then `picture: draw house frames 2026 px wide`.
- See the OR1 hand-back for the gate, check R and the full runs.


## D-0089 — `sit on` at a drawing's seat points: hips at `at`, feet at `feet`, the next free seat, and `seat <n>` (SEAT-S)

Date: 2026-12-27
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged Coding, chunk SEAT-S), from the PM's brief (`SEAT-S-BRIEF.md`), SEAT1's proposal §1 and §3, and FORMAT-2 §20 (HouseStyle D-0172, SEAT-H)

**Decision:**
- **The block.** `HouseRecipe` reads an optional `seats` list (`HouseSeat`, FORMAT-2 §20.1) on any kind, strictly: 1 to 8 objects of `at`, `face`, `feet` and `inside`, every point on the canvas, `feet` never above `at`, `inside` a real true or false. Anything else refuses the drawing, and `--check` says `the drawing <use> is refused: bad seat <n> …`. `face: front` is refused with its own line: `front is not supported yet (it waits for a front-facing seated pose)` (FP1).
- **Placement.** A seat is placed as a slope's line is (`HouseCoast.line`): the drawing's own span's left edge at the piece's `x`, its ground at the piece's `y`, scaled, mirrored when flipped (the numbers stay on the same seats). The hip goes at `at`'s x; the actor's ground line goes at `feet` (the drawing's ground when missing). The house `sit` pose is not bent.
- **Facing.** The seat's `face`, flipped with the piece, unless the action says `facing`.
- **Depth.** While a sitter is at their seat spot (seated, and standing up there before they walk off), their segments carry the seat piece's layer and a sort line `seatDepth` (0.001) below or above the piece's ground line (`inside` or not). `frameItems` hands it to HouseScene as `_depth`, a `HouseDepth` value no scene file can write, and HouseScene and StageLayout sort by it in place of `y`. A sitter on a drawing with no seats gets none, so nothing old changes.
- **Which seat.** Pass 2 gives each sit on a drawing with seats a seat, in the sits' time order (ties by actor name, as before): the `seat` asked for when free, else the first free seat in number order (with a note when a named seat was taken), else the floor 25 in front with a note naming every sitter. The seats each sit got are part of the steady-state test of the build loop. A sit with no `seat` by someone already seated on that piece keeps the seat they are in (the open claim's), so sitting again stays put and the loop settles (the independent review found it flipping between seats without this).
- **`seat`.** A new action key on `sit`, a whole number from 1 to 8 when read; the drawing's count is checked when played. `--check` reports it with no `on` or `on: ground`, on another verb, out of range, or on a piece without seats, and the sit plays as if it had none (§20.3).
- **A seat is a seat.** `PieceInfo.isSeat` is `seatLike` or a `seats` block. It is used for `sit on` and the reel maker's "Go to" list (`pieceSeats`) only; `take` and the walk-through note keep `seatLike`, so a lifeboat with seats can be sat in but not picked up.
- **Drive.** A `sit` names a piece, and pieces never drive, so a seated-on piece can't be driven. The one way to aim a sit at something that drives is to name a vehicle actor: that is now reported (`on names <x>, a vehicle actor …; sitting on a vehicle that moves isn't supported yet …; it is left out`), where before it said only that it is not a piece. FORMAT-2 §20.4's literal check (a `drive` of a seated-on piece) can't arise in Staged.
- **The height note.** For a sit in the house `sit` pose, `--check` notes a seat whose top is more than 12 units from where the pose puts the thighs (`feet` less `HouseCoast.thighHeight` times the actor's scale), §20.4.
- **`StageRender --moves`.** `StageMove` gains an optional `keys`, printed after `spec` only when set. `sit` has `["on", "seat"]`. The format stays `stagerender-moves/1`: HouseStyle's reader (`adapt/moves.py`) reads only `move`. Other moves don't list their keys yet.

**Why:** SR1 found people seated in midair or on nothing. The owner approved seat points (SEAT1, 2026-12-27). This chunk is Staged's half; HouseStyle writes the format and the points (SEAT-H).

**Alternatives:**
- Raising the sitter's layer to sort them over the seat: that would also draw them over a desk standing in front of the chair. A sort line at the piece's ground keeps the desk in front.
- A named seat that is taken going to the floor: FORMAT-2 §20.3 says the next free seat.
- Making seats-block pieces `seatLike`: that would let a lifeboat be taken and add walk-through notes for vehicles.
- Listing every move's keys in `--moves` now: more than this chunk needs, and a guess for many moves.

**Consequences:**
- A sitter walking to a raised seat rises along the walk (the walk eases y from the floor to the `feet` line), and walking off sinks back the same way; during that walk they sort by their own feet.
- On HouseStyle's real points, Staged notes three seats a little past 12 (the Ruler's seat 13, the horsehair sofa 13.5 for a grown-up and 15 to 25 for smaller people, the ship bunk's upper seat 14.5). They are notes, not problems.
- `take` of a piece someone sits on is not checked (as before).

**Verified:**
- `HouseSeatTests` (18 tests, among them a second sit on seat 2 that stays there, which fails with the fix switched off, and a scaled, flipped throne): the block and its refusals, the `face: front` line in `--check`, hips and feet where they should be (measured from the rig's hip), flipped seats, `facing`, the Ruler's step and depth, three inside a boat, the dangling upper bunk, a chair behind a desk, next free seat, a taken named seat, a seat freed by standing, the `seat` problems, a sit on a vehicle, the height note, and a piece with no seats unchanged. `StageMovesTests` checks `sit`'s keys.
- HouseStyle's real catalogue (read only): every drawing SEAT-H gave seats loads, and a scratch reel of the six SEAT1 scenes checks with no problems (deck `seat-s-sit-2026-12-27`).
- Parity and the gate: see the SEAT-S hand-back.

## D-0090 — The shipped reels' new pack versions (Plan 9 13, Street Scene 5, Ethan Frome 4) and Staged's house copies with seat blocks (SR4 S, SEAT-R)

Date: 2026-12-27
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged Coding, chunk SR4 part S, with SEAT-R folded in), from the PM's brief (`SR4-BRIEF.md`) and part H's hand-over (HouseStyle `8bd646f`)

**Decision:**
- **The bundle.** `Resources/Packs/Plan 9 from Outer Space.stagedreel` (version 13) and `Street Scene.stagedreel` (version 5) are HouseStyle's packs from `export/packs/`, copied by `scripts/bundle-packs.py` exactly as written (byte-identical, `diff -r`). They carry SR3's accepted drafts (HouseStyle D-0173, D-0174): seat points, desks' chairs, balloons for drawn speakers, principals and openers chosen case by case. No reel was edited in Staged.
- **SEAT-R.** `Tests/house/catalogue/` and `Tests/house/MANIFEST.json` are re-copied from HouseStyle's `export/staged/`, unchanged, by the rule HouseStyle's chain checks (catalogue as it is, `reels/` into `productions/`, `reference/recipes/` as it is, MANIFEST beside them). The only differences were the seat blocks on 11 recipes (each JSON-equal to the old copy with `seats` taken out), `catalogue.json`'s `built` stamp and FORMAT.md's text on seats and own heads. `productions/` and `reference/recipes/` were already identical. Tests/house's other folders are Staged's own and were left alone.
- **Ethan Frome.** The repo holds no copy of the download: `check-export.sh` and `release-checks.sh` make it from HouseStyle's export, so they read version 4 already. The download itself is the `packs` pre-release on GitHub (D-0073, D-0079). Version 4's `packs.json` and `ethan-frome-4.stagedreel.zip` are made by `make-pack-list.py --needs 1.1.0`, and are uploaded as an R11 release step when 1.1.0 is published, on the owner's yes then (the PM's call: the list should match the app that's out).

**Why:** Staged 1.1.0 (R11) ships with the staging fixes, and HouseStyle's chain keeps a seats-only allowance until Staged's copies carry the seat blocks (HouseStyle D-0172).

**Alternatives:** copying only the 11 recipes (the MANIFEST and FORMAT.md would stay stale, and the chain warns on both); editing the published `packs.json` by hand (not reproducible, D-0079).

**Consequences:**
- Until R11 uploads version 4, Get More Reels offers version 3, and `release-checks.sh --network` check 12 is expected to fail on the version, since it compares the download with HouseStyle's copy.
- The CHANGELOG's Ethan Frome lines give version 4's size and lengths.

**Verified:**
- `bundle-packs.py` then `--verify`: 2 packs, 0 refused; `diff -r` with HouseStyle's packs: identical. `StageRender --check` on each: `ok … no problems` (Plan 9 version 13, 32 drawings; Street Scene version 5, 40 drawings).
- `Tests/house`: `diff -r` with `export/staged/` (catalogue; reels against productions; reference/recipes): identical. MANIFEST.json matches every file beside it.
- Ethan Frome: `make-pack-list.py "Ethan Frome" --needs 1.1.0` into scratch, from the published `packs.json`: `ethan-frome-4.stagedreel.zip`, 264,877 bytes, sha256 `94ff250d…b000`; unzipped with `ditto`, it is HouseStyle's version 4 byte for byte, and `StageRender --check` says `ok … no problems`. Not published.
- `scripts/gate.sh`: `786 passed, 0 failed`, `check-parity: 744 of 744 stills identical` (744 before, no rebaseline: no still changed), check-export PASS for all three trailers, `gate: PASS`. Tests that pin the packs' versions, drawing counts and lengths were moved to the new values, and the step-through test reads the airliner scene at its new place (scene 3, after Criswell's introduction).

## D-0091 — Help ▸ Report an Issue… replaces the old feedback items, from a refreshed Gadgets copy (FB1)

Date: 2026-12-27
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged Coding, chunk FB1), from the PM's brief and the feedback-menus skill

**Decision:**
- `Sources/StagedApp.swift` calls `FeedbackCommands(repository: "Big-Shame-Software/Staged")` in place of `FeedbackCommands(app: "Staged")`. Help ▸ Report an Issue… opens `https://github.com/Big-Shame-Software/Staged/issues/new` in the browser, its body holding the app's name, version and build and the macOS version, and empty headings. Report a Problem…, Suggest an Idea… and their `.statusque` notes and git-exclude edits are gone from every build.
- `Packages/Gadgets` is refreshed from Gadgets `d1d9aa2` (fingerprint `ac05df893915`) by a new `scripts/update-gadgets.sh`, the same script the other vendored apps use, writing Staged's existing `fingerprint <hex>` line. Only `BSSFeedback`, `BSSDebugMenu` (its Show Problem Reports item and folder link went with them) and the one `Package.swift` line changed. Staged doesn't use `BSSDebugMenu`.
- `scripts/check-feedback.sh` runs the vendored `BSSFeedbackTests` (which build Staged's own issue URL) and checks the app passes `origin`'s `owner/name` and never the old call. It is not part of `gate.sh`.
- `PRIVACY.md`, the README, Help ▸ Limitations and `docs/manual-checks.md` say so; the manual check that typed into the Report a Problem window now types into a new reel's title box and is unticked until it passes again.

**Why:** the old items were the owner's private workflow and wrote into the user's folders. Published Big Shame apps use Report an Issue… (Gadgets D-0001); the owner's own notes go through Ledger's Quick Note.

**Alternatives:** leaving the menu out (no way to report from the app); editing the vendored copy by hand (the copy must match Gadgets).

**Consequences:** Gadgets removed `FeedbackCommands(app:)`, so any later refresh needed this change anyway. The policy now names one more thing that leaves the Mac, through the browser and only on submit.

**Verified:**
- `scripts/check-feedback.sh`: `BSSFeedback tests: 8 passed`, repository matches `origin`, no `FeedbackCommands(app:)`, `check-feedback: PASS`.
- Debug build (`xcodegen generate`, then `xcodebuild … Debug build`): `BUILD SUCCEEDED`. Launched in the background, its Help menu read by System Events is `Staged Help, Credits, Report an Issue…`. The binary holds `Report an Issue` and `Big-Shame-Software/Staged`, and no `Report a Problem`, `Suggest an Idea` or `statusque`. The menu item was not clicked, so the browser page was not opened.
- `scripts/gate.sh`: `786 passed, 0 failed`, `744 of 744 stills identical`, check-export PASS, `gate: PASS`.
- Not checked: a Release build, and the GitHub page itself in a browser (the skill's step 3).

## D-0092 — The gate holds the Mac's shared heavy-job lock (GL1)

Date: 2026-12-29
Status: Implemented
Approval: User-approved (works, 2026-12-29). The stale-lock clearing rule is the owner's choice, 2026-12-28.
Made by: implementation-specialist (Sonnet) from the lead's brief GL1, with the lead's fix for a second signal during a stop

**Decision:**
- `scripts/gate.sh` runs itself again under `scripts/heavy-lock.sh run`, which holds the shared lock for the gate's whole run. The lock is a folder at `/private/tmp/staged-heavy.lock`.
- **Waiting:** the gate waits for the lock, naming the holder every 5 minutes, and gives up after 60 minutes. It then prints `gate: BUSY (held by …)` and exits 75. The gate's steps and its `gate: PASS` / `gate: FAIL at <step>` line are unchanged.
- **The owner file:** `owner.json`, format `staged-heavy-lock/1`, holding job, pid, started (from `ps -o lstart=`), dir (relative to `BigShame/`) and since (UTC).
- **Release:** the lock is released on exit and on a signal, and only while `owner.json` still names this process.
- **Stopping:**
  - The command runs in its own process group. INT, TERM, HUP and QUIT go to the whole group, followed by TERM after 1 s and KILL after 10 s for anything left.
  - A second signal during a stop kills the group at once.
  - In every case the lock is released only after the group is gone. The exit codes are 130, 143, 129 and 131.
- **Terminal reads:** the command runs with TTIN and TTOU ignored, so a read from the terminal fails at once instead of hanging with the lock held. The terminal is never handed over.
- **Stale locks** (the owner's choice, 2026-12-28): the helper clears a lock only when it can prove it stale. That means `owner.json` is valid with pid and started, and either `kill -0` finds no such process or the process's `ps` start time differs.
  - If the process can't be checked, or the owner file is missing, unreadable or in another format, the lock counts as live. The helper waits and times out.
  - A folder holding only a plain `owner` file is an old hand-made lock. It is described as such and never cleared.
- **Clearing** runs under a short mutex folder, `<lock>.clearing`. The helper logs "cleared" only once the folder is really gone. If it can't remove the folder, it treats the lock as held.
- **`--no-lock`** is for a caller that already holds the lock, and works only when `STAGED_HEAVY_LOCK_OWNER` equals the holder's `pid|started`. A caller holding an old-style hand-made lock can't use it.
- `STAGED_HEAVY_LOCK_PATH` and `STAGED_HEAVY_LOCK_TIMEOUT` are for tests only.

**Why:** parallel sessions started gates at the same time and waited on each other by hand, and the timing checks then failed under load. ReelBacklot's busy check (its D-0014) reads the same folder, so the folder, its path and what its existence means are unchanged.

**Alternatives:**
- `fcntl.flock`, as in HouseStyle's own lock. Rejected: ReelBacklot reads the folder, and other briefs use the `mkdir` convention.
- Never clearing a dead owner's lock. Rejected by the owner.
- Clearing any lock with no live-looking owner. Rejected: it would remove locks the helper can't vouch for.

**Consequences:**
- A gate may now wait up to 60 minutes.
- A hand-made lock makes the helper wait and, if it is never released, exit 75.
- SIGKILL of the helper itself leaves its job running without the lock. The next taker then clears the lock as stale, because the owner process is gone.
- A signal between the `mkdir` and the helper noting that it holds the lock can leave an empty lock folder. It has no owner file, so it is never cleared automatically.
- Ctrl-C takes about a second, because the group gets TERM 1 s after INT.

**Verified:**
- `scripts/test-heavy-lock.sh` passes 45 checks. They cover:
  - one holder, and three takers with no overlap;
  - a timeout giving exit 75, and SIGKILL followed by stale clearing;
  - no, bad or old-style owner files never cleared, a reused PID cleared, and a live owner kept;
  - a holder leaving another's lock alone;
  - INT, TERM, HUP and QUIT killing a grandchild within 3 s, and a TERM-ignoring command killed after the grace period;
  - a second signal mid-stop keeping the lock until the group is gone. This test fails on the code before the fix.
  - an unremovable stale lock and an orphaned mutex, each without spinning;
  - pseudo-terminal Ctrl-C, hang-up and terminal-read checks;
  - the gate's BUSY line and the `--no-lock` handshake.
- `grep -nE 'pgrep|ps .*\| *grep'` on both scripts prints nothing.
- The real gate ran through the real lock, on the final code:
  - it waited behind another session's hand-made lock and left it alone;
  - it printed `gate: PASS`, with 785 passed, 0 failed and 744 of 744 stills identical;
  - afterwards the lock was free.
- ReelBacklot's tests passed through the lock in the first round. They were not re-run after the later signal changes, which don't touch the folder protocol.
- Not tested: Ctrl-C at a real terminal window. A pseudo-terminal was used.

## D-0094 — A `hold` move: a wait that keeps the pose the actor is in (HL1)

Date: 2026-12-28
Status: Implemented
Approval: User-approved (works, 2026-12-28)
Made by: lead (Staged Coding, chunk HL1), from the PM's brief; the owner asked for the move in deck `sa1-seats-2026-12-28` ("yes add the hold")

**Decision:**
- `hold` is a new house-reel move (`staging/2` only), in `StageKit.allMoves` under its own family `.hold`, spec FORMAT-2 §21, for every actor kind but voice. `StageRender --moves` lists it. It is read only as written, never by meaning or typo, and `staging/1` doesn't know it (it walks it, with the usual `no near verb` fallback, as any verb it lacks).
- In a person's or animal's build it keeps the held pose for its seconds: a sitter stays seated and keeps the seat's claim (no `unseat`), someone standing stays where they are, a climber stays on the ladder facing it. `facing` turns someone standing, swimming or flying; a sitter keeps the seat's facing (`--check` reports `facing` on a seated hold, since turning in place would slide the hips off the seat point), and a climber or rider keeps theirs. It counts as a wait (`waitsInside`), so riders on a sled or in a vehicle, swimmers and fliers keep doing what they were doing. It ends with `afterWalk = false`, so a walk after it stands up first, as after the sit.
- `--check` reports a `to` or a `pose` on a hold as a problem, and both are ignored.
- The reel maker's timeline reads `hold` as written (`ReelDraft.resolved`), so it knows the actor is still seated after one. Its menus don't offer `hold` yet.
- `stand` and every other verb are unchanged.

**Why:** a wait written as `stand` stands a sitter up, so a person who sits and then waits bobs down and up (SR1 counted 39 `sit-cut-short`). The owner wants seated people to stay seated, and asked for a new move rather than a change to `stand`.

**Alternatives:** changing `stand` to keep a sitter seated (would change every existing reel and parity); a `pose: "sit"` on the stand (puts the sit pose where they stand, off the seat, and frees the seat).

**Consequences:** HouseStyle can write `hold` for waits after a sit (SA1 part B, later); until it does, no shipped reel changes. FORMAT-2 needs a §21 (drafted in the HL1 hand-back for the PM).

**Verified:**
- `HouseHoldTests` (11 tests) pass: seated stays seated on the same seat and keeps it, standing stays put, a posed stand's pose is kept, a seated hold keeps the seat's facing, a climber stays at the top of the ladder, a walk after a hold stands up as after the sit, the check refuses `to` and `pose`, staging/1 walks `hold`, and the reel maker reads a sitter as seated through a hold. Seven mutations of the hold code (unseat, keep the stride pose, skip the stand-up, drop the refusal, turn a sitter, drop the ladder layer, read a refused pose in the reel maker) each make a test fail.
- `scripts/gate.sh` on the code before the review fixes: `792 passed, 0 failed`, `744 of 744 stills identical`, `gate: PASS`. On the final tree: `796 passed, 0 failed`, `744 of 744 stills identical`, `gate: PASS`.
- The scratch deck `hl1-hold-2026-12-28` shows the same reel at 5 s with `stand` (up) and with `hold` (seated); the owner picked "New: hold" there on 2026-12-28, with no note. Not checked: the reel maker's menus (they don't offer `hold`) and the player window itself.

## D-0095 — Stepping through the words gets a reading bar, a toolbar switch and Last Words (ST1)

Date: 2026-12-27
Status: Implemented
Approval: Agent-selected, not user-approved. The owner chose design D, a reading bar, and yes to going back a line with ⇧Space, in deck `st1-options-2026-12-27`; the three small choices below are the lead's.
Made by: lead (Staged Coding, chunk ST1 part B)

**Decision:**
- **The switch:** a **Step Through** toggle button (`text.bubble`) in the player's toolbar, beside Playback ▸ Step Through Words and Settings, all one setting (`staged.stepThrough`, D-0075). Still no keyboard shortcut.
- **The reading bar:** while the mode is on, the scrub bar, the time and the scene ticks give way to **‹ Last Words**, the count and a hint, and **Next Words ›** (the accent button). Off, the scrub bar is back as it was. The Play, scene, speed and shot controls above it don't change.
- **The count:** "Words N of M", M the reel's holds (all scenes), N the words held now or else the next to come. A reel with no words reads "No words in this reel".
- **The hint:** at a hold "Space for the next"; at the last hold "Space plays to the end" (choice 2); paused "Space to play"; at the reel's end "The end"; nothing while playing.
- **Last Words (⇧Space, Playback ▸ Last Words, the ‹ button):** plays the words before those held (or before the next to come) again from their start, and holds at their end as before. Their start is the earliest start of the items that end at that hold, never before the hold ahead of it. It crosses into the previous scene like any other words (choice 3). At the reel's first words it plays them again; before any words have started it does nothing.
- **Return** does nothing new (choice 1): Next Words is drawn as the prominent button but isn't the default button. Making it one is one modifier (`.keyboardShortcut(.defaultAction)`).
- **The "Space ▸" cue over the picture is gone.** The reading bar carries what it said, and VoiceOver finds the two buttons and the count. The hold announcement (D-0075) stays.
- The model is in StageCore (`StepHolds.position/back/start(ofWords:)`, `ReadingBar.state`), so it is tested without the app.

**Why:** the owner found SP1's cue and interface wanting ("the space to continue indicator isn't great either") and picked D from four designs. The choices were kept small: Return as default is easy to add and risks taking Return from other controls; crossing scenes matches the count, which spans the reel.

**Alternatives:** the other three designs in `HouseStyle/staged/ST1-PROPOSAL.md` (the transport, a mark in the balloon, a prompt over the picture); a count per scene; ⇧Space stopping at a scene's first words.

**Consequences:** with the mode on there is no scrub bar; turn the mode off to scrub. Release check R still reads Playback's "Next Words"; its deck questions now ask about the reading bar. The BACKLOG idea `step-cue-hidden-from-accessibility` no longer applies (the cue is gone).

- **Debug launch flags** for the deck: `--no-step-through`, and with `--reel <file> --reel-at S`: `--reel-hold N`, `--reel-back`, `--shot-after S --window-shot <png>` (the whole window, toolbar too). Debug only; none saves a setting.
- Known and accepted: the reading bar is a little shorter than the scrub bar and its ticks, so the picture changes size by a few points when the mode is switched.

**Verified:**
- `swift test --filter "ReadingBarTests|StepThroughTests"`: 23 tests, 0 failures. The new `ReadingBarTests` (9) cover the count, Last Words and its edges (the reel's first words, before any words, after the last, merged and overlapping items, into the scene before on Plan 9's trailer), the hint, and no bar with the mode off.
- `scripts/gate.sh`: `795 passed, 0 failed`, `744 of 744 stills identical`, check-export PASS, check-help PASS (Help rebuilt with `build-help.py`), `gate: PASS`.
- On screen, Debug build, Plan 9's trailer (23 holds), window shots in deck `st1-built-2026-12-28`: off (the scrub bar as before); on at 0 ("Words 1 of 23 · Space to play", Last Words greyed); held at 88.0 s ("Words 10 of 23 · Space for the next"); held at 146.5 s ("Words 23 of 23 · Space plays to the end"); held at 77.7 s, then Last Words: back to 59.01 s, held at 66.80 s, "Words 7 of 23" (the log shows each step). The owner's saved setting was unchanged after the runs.
- An independent review (Sonnet, read-only) found no correctness bug in the model or `Player.back()`. Acted on: Help HTML rebuilt, stale "Space ▸" text in Quick Start, `release-checks.sh` and `ReleaseUI.swift`, and Playback ▸ Last Words no longer greys from a value the menu doesn't refresh (it does nothing when there's nowhere to go).
- Not checked: a real Space, ⇧Space or click typed by a person; VoiceOver speaking the bar; the Release build and release check R; Return.

## D-0096 — Release check 10 follows the export's own working folder, named in the Debug log (VT1b)

Date: 2026-12-29
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged worker, brief VT1b), the approach chosen by the PM

**Decision:**
- `VideoExport` tells a hook when it makes its working folder (with the path, and whether it is the fallback `$TMPDIR/staged-video-<UUID>` because the item replacement folder couldn't be made) and when it removes it. The hook is `VideoExport.workFolderEvents`, behind `@_spi(StagedDebug)`, nil by default. Only the Debug app sets it, at launch, and writes three lines through its `debugLog`: `video: working folder made <path>`, `… removed <path>`, and, before them, `… fallback <path>` when it fell back.
- Release check 10, part 3 (Cancel), no longer guesses at `TemporaryItems/NSIRD_Staged_*`. It reads the path from the cancelled export's log, and passes only if that path was logged, the watcher saw it as a folder during the run, and it is gone after Cancel. If `TemporaryItems` can't be listed, it fails with "cannot list TemporaryItems" and says why.
- A new break, `10-leave`, puts the working folder back after the run. It and `10-cancel` must each make check 10 fail.

**Why:** in R12's three quiet runs check 10 failed with "no temporary folder was seen during the export", though the export itself passed and nothing was left. The cause is **inferred, not proven**:
- R12's shell listed `TemporaryItems` fine with the same `TMPDIR`, and its loaded run did see two `NSIRD_Staged_*` folders, so a shell that can't read the folder is unlikely.
- Here, with a 5 ms tracer and in two full check 10 runs, the folder was always `TemporaryItems/NSIRD_Staged_*`, lived 2.7 to 2.9 s, and the old watcher saw it.
- The stronger lead is that the app took a different folder in those runs (the fallback, or another path the guess didn't cover). Now the check names the folder from the app's own word, so either way it watches the right one, and the log says when it fell back.

**Alternatives:**
- (a) Widen the guess to more folders. Rejected: still a guess. Only its loud "cannot list" failure was kept.
- A literally `internal` callback, as the brief first said. Not possible: StageCore is a separate module, and the app can't see its internal symbols. `@_spi(StagedDebug)` is invisible to a plain `import StageCore`, so the public interface is unchanged.
- A notification posted by StageCore, or a public property. Rejected: either is public interface.
- Weakening the check to "nothing left". Ruled out by the brief: the check must prove the folder it watched existed and is gone.

**Consequences:**
- Exports behave as before for users. The hook is nil in Release and costs one optional read per export.
- Check 10 now depends on the Debug log's wording of those three lines.
- The fallback path itself was not exercised in an app run, only by the unit test's tolerance of it.

**Verified:**
- `testTheWorkingFolderIsToldMadeAndRemoved` (new): made then removed, same path, existing then gone. `VideoExportTests`: 16 tests, 0 failures.
- Debug `xcodebuild`: BUILD SUCCEEDED. `release-checks.sh --only 10` on that build, under the shared lock, three normal runs (load 6 to 28): each exit 0, "Cancel at 50 to 54% left no (full) file, and its working folder NSIRD_Staged_…, seen during the run, is gone", the log naming the folder made and removed 2.5 to 2.8 s apart.
- Breaks: `10-cancel` exit 1 (the window never closed, the file was left, and more); `10-leave` exit 1, "Cancel left the working folder …", and the folder it put back was removed after.
- After the review, "removed" is told only once the folder is really gone. The check runs above came before that one-line change; check 10 doesn't read that line.

## D-0097 — Standing up from a raised seat lands on the floor; `step`; a walk up to a raised seat stays in front (SU1)

Date: 2026-12-29
Status: Implemented
Approval: Agent-selected, not user-approved as a whole. The owner chose each behaviour from pictures (see Decision); the code that carries them was not yet seen running in the app.
Made by: lead (Staged worker session, SU1), from the owner's four deck answers via the PM; independent-reviewer (Sonnet) reviewed the diff

**Decision:**
- **Floor rule.** A seat block (FORMAT-2 §20) can give `feet` above the drawing's ground. Standing up from such a seat (a `stand`, or a walk or pose that unseats) now eases the actor straight down to the drawing's ground, at the same x, over 0.4 s (smoothstep), and a walk after it starts on the ground. Before, the stander was left at the `feet` line in midair (Ethan Frome u42, Horsehair sofa, feet 966, 14 up). Implemented as `Seg.drop` on the stand-up still segment, and `floorPoint()` in the plan builder (the floor is kept from the sit until the stand-up uses it once).
- **`step`.** New seat key, `step: true` (FORMAT-2 §20.7): the seat's `feet` line is a surface to stand on (a throne's step), so standing keeps the actor there. It must be a boolean; `step: true` without `feet` is refused. Allowed seat keys are now `at, face, feet, inside, step`.
- **Walk-in (owner's pick A).** A walk that ends at a raised seat (the seat's `feet` line above the piece's ground; `step` seats included) carries the seat's draw depth for the whole walk, so the walker is drawn in front of the piece and never passes behind it. Sorting is by feet y, so a walker above the ground line used to go behind it. This covers walks into a seat and sitting again on the seat just left (a walk from the floor point up to the seat, in front, ending seated). It does not apply to seats on the ground, or to walks that do not end on a seat. A walk out of a seat needs nothing more: the floor rule makes it start on the floor, in front.
- **The owner's answers (2026-12-29, from Lightbox decks):** floor rule ACCEPT; Ruler "On the step, as today" (so `step`); sitting again, two decks: "neither" to both (a climb in the walking pose, a rise into the seat; the second deck showed the walk passing behind the sofa); walking up to a raised seat, deck `su1-walkin-2026-12-29`: A, "Walks in front of the sofa all the way" (over B walk to the floor then rise, C step in from the side, D as it was).

**Why:** a stander in midair is plainly wrong, and it blocked HouseStyle's SA1B (iron bedstead feet 970, steamer trunk feet 958). The Ruler's step is a real surface, so it needs its own switch. The walk behind the sofa was the same sorting that the seated draw already avoided.

**Alternatives:**
- Treat every raised seat as a step, or never: rejected, the Ruler stands on his step and a sofa is sat on.
- Sit-again as a separate rise (B), a side approach (C), or the walk as it was (D): the owner chose A.
- Reject standing up from a raised seat in `--check`: not wanted.

**Consequences:**
- The bundled Plan 9 pack's Ruler (`ruler-s-seat`, feet 962, ground 980) has no `step` yet, so he now steps down 18 units from the throne's step (u23, u35); HouseStyle must add `step: true` to its drawing (task SU1H, the PM's). The boat seats (feet 968) will lower sitters to the ground too, until they have `step`.
- A pack that uses `step` needs a Staged that reads it; an older Staged refuses the seat block ("only at, face, feet and inside"). So a pack using it needs this version or later.
- Known limits, not fixed:
  - A walker coming from behind the piece pops to the front when the depth applies.
  - The depth covers the whole walk. A walker who starts in front of another piece (further down the frame than the seat piece's ground) is drawn behind that piece for the whole walk.
  - A raised `inside` seat (the rowboat): the walk in is drawn behind the piece, like the seated draw.
  - A `take` or `give` with a pose that unseats leaves the actor at the `feet` line (no drop); a `sit` with no `on` from a raised seat leaves it raised. Both are as before.
  - The stander lands at the same x, so on a low seat (a trunk or bed) the stander overlaps the piece (noted for SA1B).
- Files overlapping main since 05127aa: `HouseReel.swift`, `StageReference.swift`, `Help/make-your-own-reel.html`, `docs/MAKING-A-REEL.md`, `DECISIONS.md`.

**Verified:**
- `swift test --filter HouseSeatTests`: 27 tests, 0 failures. Mutations: the floor rule off, 6 failures; `step` ignored, 8; the walk-in depth off, 2 (the walk-in and the sit-again tests).
- Gate, once, on the final tree: `gate: PASS`, 793 tests, `check-parity: 744 of 744 stills identical`, Debug app build, web export, `check-help` current.
- Stills (HouseStyle reports, SU1): before and after of u42, the walk-in clips, and the Ruler in u23 (seated, standing, on the floor beside the step).
- Not verified: the running app, and a test that fails without the position guard added in `floorPoint()` after the review.

## D-0098 — Plan 9 pack 15 bundled, with Staged's house copies refreshed (SU1S)

Date: 2026-12-30
Status: Implemented
Approval: Agent-selected, not user-approved
Made by: lead (Staged worker, brief SU1S), from the PM's brief

**Decision:**
- `Resources/Packs/Plan 9 from Outer Space.stagedreel` is HouseStyle's version 15 (`needs` 1.2), copied by `scripts/bundle-packs.py` exactly as written. Version 14 (HouseStyle D-0175: stands for people who sat on nothing, the Colonel's seat, the sled) was never bundled, so 15 brings it in along with HouseStyle D-0177 (the Ruler's seat has `"step": true`, so he stays on the step as D-0097 allows). Street Scene is still version 5 in the export, so it is unchanged.
- `Tests/house/catalogue/` and `Tests/house/MANIFEST.json` are re-copied from HouseStyle's `export/staged/` by D-0090's rule. Only four files differ: Plan 9's `ruler-s-seat.json` (adds `step: true`), `catalogue.json`'s `built` stamp, `FORMAT.md` (text on `step`) and MANIFEST.json. `productions/` and `reference/recipes/` were already identical.
- Tests that pin Plan 9's version were moved from 13 to 15 (`ReelLengthsTests`, `StarterSetTests`); the "newer copy wins" test now uses version 16 as the newer one. Nothing else in them changed.

**Why:** HouseStyle's chain check fails until Staged's copies match its export.

**Alternatives:** bundling 14 first (it was never a pack Staged needed, and 15 supersedes it).

**Consequences:**
- A `needs: 1.2` pack means older Staged versions refuse it; it ships in the app, not as a download. Plan 9 is not in Get More Reels, so no pack list is made. Any pack list waits for Staged 1.2.0.
- No still changed, so parity was not rebaselined and there is no parity deck.

**Verified:**
- `bundle-packs.py --verify`: 2 packs, 0 refused; `diff -r` with HouseStyle's packs: identical for both.
- `diff -r` of Tests/house catalogue, productions and reference/recipes, and MANIFEST.json, with `export/staged/`: identical.
- `scripts/gate.sh`: `814 passed, 0 failed`, `check-parity: 744 of 744 stills identical`, examples, Debug build, web export and Help current all pass; `gate: PASS`.
- Not verified: the running app on Plan 9's changed scenes.

## D-0099 — The shared heavy-job lock gets a second slot and two modes (GL2)

Date: 2026-12-30
Status: Implemented; its hold-slot-1-while-waiting choice and the `wants-slot-2` marker are superseded by D-0101
Approval: The two-slot rule is User-approved (2026-12-30, "Yes, go", relayed from the coordinating session). The hold-slot-1-while-waiting choice and the `wants-slot-2` marker are Agent-selected, not user-approved.
Made by: lead (this session, Sonnet) from the PM's brief GL2

**Decision:**
- **Two slots**, each a folder with the same mechanics and the same `owner.json` (format `staged-heavy-lock/1`, unchanged): slot 1 is `/private/tmp/staged-heavy.lock` as before, slot 2 is `/private/tmp/staged-heavy-2.lock`.
- **The Mac-wide rule:** one slot for builds, gates, correctness tests, exports and identity renders, at a 5-minute load under 40; both slots for timing-sensitive checks and big-memory jobs, at a load under 20. The load figures stay working rules; the script only prints the load.
- **`heavy-lock.sh run --slots one|both`.**
  - `one`, the default and what `gate.sh` uses: slot 1 if free, else slot 2.
  - `both`: slot 1, then slot 2, in that order only.
  - A both-slots job **holds slot 1 while it waits for slot 2**, so a stream of one-slot jobs can't keep taking slot 1 from under it. No deadlock: nobody holds slot 2 while waiting for slot 1, and a one-slot job never waits while holding a slot.
  - **The marker:** while it waits for slot 2, the both-slots job keeps a file, `wants-slot-2`, in slot 1's folder beside `owner.json`. A one-slot job that finds slot 1 held with the marker present leaves slot 2 alone and waits, so a stream of one-slot jobs can't keep slot 2 from it either. The job removes the marker once it has slot 2, and it goes with the folder when slot 1 is released or cleared as stale, so a crash can't leave it behind. `owner.json` is unchanged. Old scripts never take slot 2, so they are unaffected.
  - Every exit path releases what was taken (slot 2 first): success, failure, signals, the timeout. The timeout covers the whole wait; exit 75 as before.
  - Stale-lock rules are unchanged and apply to each slot alike.
- **Readers.**
  - `status` prints slot 1's lines as before, then `slot 2: free` or `slot 2: held by …`, then the load.
  - `holder-pid` and `holder-id` with no option print exactly what they printed before: slot 1's value only, nothing if slot 1 has no owner, never a second line. `--slot 1|2` gives one slot's value, bare; `--all` gives slot 1's value, then `slot 2: <value>` when slot 2 has an owner.
  - A both-slots job writes the same pid and started in both owner files.
- **`gate.sh`** runs under `--slots one`. Its `--no-lock` check passes when `STAGED_HEAVY_LOCK_OWNER` matches the holder of either slot.
- `STAGED_HEAVY_LOCK_PATH_2` moves slot 2 in tests; set but empty, there is no slot 2 and `--slots both` is refused (exit 2). Tests only.

**Why:** one slot made every gate wait behind a long Kokoro or render job. Two slots let a build run beside one heavy job, while timing-sensitive and big-memory jobs still get the Mac to themselves.

**Alternatives:**
- A both-slots job that waits without holding slot 1. Rejected: one-slot jobs could starve it.
- A different owner format for slot 2. Rejected: ReelBacklot reads slot 1's `owner.json`, which stays exactly as it was.

**Consequences:**
- Old scripts that take only slot 1 stay correct, but a one-slot job from this script may now run on slot 2 while they hold slot 1. That is the point of the rule.
- A both-slots job's wait blocks all other both-slots and one-slot work on slot 1.
- A one-slot job can wait for a free slot 2 while a both-slots job is waiting for it. That is the marker's purpose.

**Verified:**
- `scripts/test-heavy-lock.sh`: the earlier checks run unchanged with no slot 2; the new section 14 covers:
  - one-slot with slot 1 held taking slot 2, and with both held waiting then exit 75;
  - the negative test: both-slots waiting while slot 1 is held, while slot 2 is held (holding slot 1 meanwhile) and while both are held, never running its command;
  - both-slots taking both and releasing both on success, failure and TERM, and releasing slot 1 on TERM while waiting for slot 2;
  - order: slot 2 never held without slot 1;
  - `status`; `holder-pid` and `holder-id` byte-identical to before by default, with slot 2 held and slot 1 free or held; `--slot` and `--all`;
  - the marker: a one-slot job waits instead of taking a free slot 2 while it is present, takes slot 2 when it is not, and it goes with a TERM or a stale clear;
  - a stale slot 2 cleared;
  - bad options refused;
  - `gate.sh --no-lock` with the holder in slot 1 or slot 2, and the gate taking slot 2 when slot 1 is held.
- Four mutations on a scratch copy each fail the new tests: a both-slots job that takes only slot 1, a one-slot job that tries only slot 1, a one-slot job that ignores the marker, and a default `holder-pid`/`holder-id` that prints the slot 2 line.
- The gate ran once on the final tree through the real lock (see the hand-back for the result).
- Not verified: a real both-slots job run on the real locks.

## D-0100 — `heavy-lock.sh` honours DotLift's priority file (GL3)

Date: 2026-12-31
Status: Implemented; its hold-slot-1 choice is superseded by D-0101
Approval: The rule is User-approved: the owner's word, relayed by the handover PM on 2026-12-30, "dotlift is supposed to be all the slots. only run other things if they don't interfere", and, asked whether to enforce it in the script, "whatever's most reliable" (2026-12-31, in the PM's session). The hold-slot-1 choice is Agent-selected, not user-approved (the PM's design).
Made by: lead (this session, Sonnet) from the PM's brief GL3

**Decision:**
- DotLift's session writes `/private/tmp/staged-heavy.priority` by hand while it has heavy work running or queued, and removes it itself. DotLift's repo never calls `heavy-lock.sh`.
- While the file exists, `heavy-lock.sh run` takes **no free slot**, in either mode. It waits inside the same overall timeout (exit 75 as before), re-checking the file on every poll, so the job goes ahead soon after the file is removed.
- **A both-slots job that already holds slot 1 keeps it** and takes no slot 2 while the file exists (agent-selected: DotLift doesn't use the slots, so holding one doesn't interfere). A job that already holds its slots and is running is never touched.
- It prints one line per wait saying it is waiting for the priority file, with the path.
- **The file's text is opaque.** If a line says `pid: N` or `pid=N` and that process isn't running (`kill -0`, the stale-lock code's check, no name matching), it prints one warning naming the pid and "Tell the handover PM", and keeps waiting. A file with no pid, or one that can't be parsed, is simply honoured.
- The script **never writes, moves or deletes** the priority file, whatever it contains.
- `status` gains one line before the load line: `priority file: absent`, or `priority file: present (first line: …)`. Slot 1 and slot 2 lines are unchanged.
- `STAGED_HEAVY_PRIORITY_PATH` moves the file in tests. `gate.sh` is unchanged: it goes through `run --slots one`, so it waits behind the file, and `--no-lock` with a matching owner still runs.
- Unchanged: `owner.json` and its format, the stale-lock rules, the default `holder-pid` and `holder-id` output, and the `wants-slot-2` marker.

**Why:** the owner's rule was enforced by every worker checking by hand; enforcing it in the script is more reliable. Prior art: UrbanWalker's `detail-shots.sh` refuses to take a free slot while the file exists and keeps a slot it holds.

**Alternatives:**
- Clearing the file when its pid is dead. Rejected: only DotLift's session removes it.
- Releasing slot 1 while the file exists. Rejected: it gives the slot away and the job then queues behind others.

**Consequences:**
- A gate or any heavy job can now wait up to its whole timeout behind DotLift. A forgotten file blocks every new job until someone removes it; the stale-pid warning is the only signal.
- A job already past the lock is never stopped, so DotLift's work can briefly overlap a job that started just before the file appeared.
- Anything that reads the folders directly, not through this script, is not affected.

**Verified:**
- `scripts/test-heavy-lock.sh`: all of the 76 earlier checks pass, plus 15 on the priority file, at temporary paths. They cover:
  - file present with both slots free: one-slot and both-slots take nothing, exit 75, the file is kept;
  - the file removed mid-wait: the job then runs;
  - a held slot stays held when the file appears;
  - a both-slots job holding slot 1 takes no free slot 2 meanwhile;
  - a stale pid (in both forms) warns once and the file is untouched; a live pid, no pid and an unparseable pid warn about nothing and are honoured;
  - `status`;
  - `gate.sh --no-lock`, and the gate waiting behind the file.
- Three mutations on a scratch copy each fail them: no priority check, a check only on the first pass, and deleting the file when its pid is dead.
- The gate ran once on the final tree (see the hand-back for the result).
- Not verified: a real DotLift session writing the real file.

## D-0101 — `--slots both` is all-or-nothing, holds nothing while it waits, and drains after a long wait (GL4)

Date: 2026-12-31
Status: Implemented
Approval: The rule is User-approved: "Yes, start GL4", the owner in the PM's session on 2026-12-31, for a both-slots job that takes slot 1, tries slot 2 at once, gives slot 1 back if slot 2 is busy, and is tested with slot 2 held and slot 1 staying free. The no-reservation choice, the drain (after 1200 s, its bounded idling, one drain at a time, other both-slots jobs also waiting behind a live drain) and the known gap are Agent-selected, not user-approved (the PM's design; the drain idea is the handover PM's).
Made by: lead (this session, Sonnet) from the PM's brief GL4

**Decision:**
- On each poll, `heavy-lock.sh run --slots both` does this: if the priority file exists, take nothing; otherwise take slot 1, try slot 2 straight away, and if slot 2 is busy release slot 1 at once and wait for the next poll. Order stays slot 1 then slot 2, so nobody holds slot 2 without slot 1. The timeout, exit 75, stale-lock clearing and the once-per-wait message are as before.
- **No reservation of any kind.** The `wants-slot-2` marker is retired: nothing writes it, one-slot jobs no longer leave slot 2 alone because of it, and the text about it is gone from `blockers` and the header. A marker left in a slot 1 folder by an old run is ignored and goes with the folder.
- `--slots one` is unchanged apart from the marker branch going. `owner.json`, the stale-lock rules, the default `holder-pid`/`holder-id`/`status` lines and the priority-file rules (D-0100) are unchanged, except that a both-slots job no longer holds slot 1 while the priority file exists (it holds nothing).
- **The drain, after a long wait.** A both-slots job that has waited longer than `--drain-after` seconds (default 1200, `0` = never; `STAGED_HEAVY_DRAIN_AFTER` sets the default in tests) writes `/private/tmp/staged-heavy.drain` (`STAGED_HEAVY_DRAIN_PATH` in tests): a folder made by `mkdir` (atomic, one writer) holding an `owner.json` in the existing `staged-heavy-lock/1` format, unchanged.
  - While a live drain exists, no new job through `heavy-lock.sh` takes a slot: a one-slot job waits within its timeout and says once that it waits for a drain, naming the job. Another both-slots job also waits and writes no second drain (agent-selected: otherwise it could take both slots ahead of the drain's owner). Jobs already running are never touched.
  - The drain's owner takes both slots on the first poll that finds both free, and removes the drain at once; it also removes it on every exit path (timeout, failure, signals). A drain whose owner is gone is cleared by the stale-lock rules, as for a slot. The priority file beats the drain: while it exists the drain's owner takes nothing, and no new drain is written.
  - **An empty drain folder** (its writer was interrupted between the `mkdir` and writing `owner.json`, or killed) would block every job for ever, since it has no owner to judge stale. So a drain folder with no readable `owner.json` that is older than 60 s is removed by the next job, by `rmdir` only (a non-empty folder is never removed), with a message. Agent-selected (the PM's choice). It applies to the drain only; the slots' rules are unchanged. `status` flags such a folder.
- **The same rule for the slots.** A slot folder with no readable `owner.json` that is empty and older than 60 s is removed by `rmdir` only, with a message naming it; a folder holding anything (even a hidden temp file) is never touched, and the existing stale rules are unchanged. Agent-selected (the PM's choice, lifting the brief's "stale-lock rules must not change" for this one addition). Why: GL4 takes slot 1 on every poll, so a TERM landing between the `mkdir` and the helper noting it holds the folder (looped test 16h: 1 in 50 runs) leaves an empty slot 1 that would otherwise block the Mac for ever. Checked first, read only: every outside script that takes a slot by `mkdir` writes its owner file in the same shell step (UrbanWalker's `detail-shots.sh`, `perf-run.sh`, ReelWorld's `ondemand.sh` and `run-locked-1cd.sh`, the old VT1 and SA1 job scripts); ReelBacklot only reads; no lock script was found in SR, SimMarvels or DotLift (DotLift's hand-made lock is typed by its session). `status` flags an empty slot folder like an empty drain.
- A both-slots job that loses the race to write the drain (its `mkdir` fails) waits for the next poll and takes nothing on that poll.
- `status` gains `drain: absent` or `drain: present (JOB, process PID, draining for N s)` after the priority line.
- **Supersedes** D-0099's hold-slot-1-while-waiting choice and the marker, and D-0100's "a both-slots job holding slot 1 keeps it".

**Why:** on 2026-12-31 a both-slots job (UrbanWalker's streaming test) held slot 1 and left it idle while DotLift held slot 2, which DotLift takes by hand with an old-style lock. D-0100's premise, that DotLift never uses the slots, was wrong. Holding a slot while waiting idles it, which is the problem the owner raised.

**Alternatives:**
- Pure all-or-nothing with no drain. Rejected after the handover PM's note: ReelWorld's both-slots jobs waited all afternoon and SR's and UrbanWalker's are queued the same way, so on a busy day they might never run.
- Keep holding slot 1 (D-0099). Rejected: it idles a slot for the whole wait.
- Keep a marker or any other reservation, so one-slot jobs leave a slot for the both-slots job. Rejected: it would idle a slot too.

**Consequences:**
- **Accepted cost:** before the drain starts (the first 1200 s) a both-slots job reserves nothing, so under steady one-slot traffic it may wait that long. After the drain starts, one slot can sit idle until the other job finishes; that idling lasts at most as long as the job still running. A drain written by a job that then times out is removed with it.
- **Known gap:** scripts that take a slot without `heavy-lock.sh` ignore the drain: DotLift's hand-made slot 2 lock, and other projects' own scripts (UrbanWalker's `detail-shots.sh` `take_slot()`, ReelBacklot's, SimMarvels', SR's, ReelWorld's) that take slot 1 or 2 by folder. In Staged only `gate.sh` calls `heavy-lock.sh`.
- A both-slots job's poll takes slot 1 for a few tens of milliseconds every 5 seconds; a one-slot job that tries slot 1 in that moment moves to slot 2 or waits one poll. Readers of slot 1's folder (ReelBacklot and others) can see it briefly held by a both-slots job that is waiting.
- Outside readers: a search of the BigShame folder and the projects folder found no reader of `wants-slot-2` outside this script, its tests and the docs.

**Verified:** `scripts/test-heavy-lock.sh` exit 0, 120 checks; seven mutations each fail the new tests (see the GL4 hand-back). `scripts/gate.sh` result: see the GL4 hand-back. Test 14e had a day-1-to-9 date bug since GL2 (an unquoted `echo $STAGED_HEAVY_LOCK_OWNER` collapsed the padded day in `ps -o lstart`); its expansion is now quoted.

## D-0102 — A pack's stock drawing may differ from the installed copy by `seats` alone (PK2)

Date: 2027-01-01
Status: Implemented
Approval: The rule: User-approved (2026-12-29, the owner's PK1 answers, HouseStyle `staged/PK1-PROPOSAL.md`). The comparison and the replace: Agent-selected, not user-approved
Made by: the rule, the owner; the way it is built, lead (Staged worker, brief PK2)

**Decision:**
- **The rule (owner).** A stock id (`stock/…` or `house/…`) already installed, with a pack copy that differs by hash:
  - the pack's copy has `seats` and the installed one has none: the pack's copy **replaces** the installed one;
  - the installed copy has `seats` and the pack's has none: the installed copy is **kept** and the pack installs;
  - anything else is refused with the message D-0042 always gave, and nothing is copied (both have `seats` but different, a difference outside `seats`, any other added block).
- **The comparison (agent).** `ReelPack.stockRelation` parses both recipes, removes the top-level `seats` key from each and compares what is left as JSON values, not bytes, with a recursive comparison (`sameJSON`): `true` and `false` are kept apart from 1 and 0 (Foundation's `isEqual` doesn't), numbers compare by value so 50 equals 50.0 (the PM's choice, agent-selected), and strings, null, arrays (in order) and objects (by key) compare exactly. A `seats` that is null or an empty array or object counts as absent on both sides; no real recipe has one, and `HouseRecipe` refuses an empty `seats` anyway. `seats` is one top-level key in every recipe that has it (checked on HouseStyle's export), so the comparison is well defined. The additive list is one constant, `ReelPack.additiveStockBlocks = ["seats"]`; nothing reads it from a pack or from the format.
- **Where it applies (agent).** The pack pre-check (`ReelPack.check`, which takes the installed recipe as a new optional closure), the merge (`PackStore.merge`, which also runs for the startup merge of bundled packs and `rebuildFromPacks`), and `StageRender --check --root`. A bundled pack no longer lands in `bundledProblems` because the store holds a plain copy.
- **The replace (agent).** It happens inside the merge's work folder, in the new `Catalogue` that is swapped in with the same atomic rename as any merge. The recipe file and the index hash are the pack's; the holders list is kept. The index and `catalogue.json` formats are unchanged; no new field.
- **A plain pack's own reels keep its own copy.** When the installed copy is richer and a plain pack installs, the pack's reels still resolve its own plain copy first (FORMAT-2 13.3), so that pack's chairs have no seats; the shared `Catalogue/` copy, used by other packs and the owner's reels, stays seated. That is consistent with D-0042: the plain pack's pictures don't change.
- **D-0042 has one exception.** "A stock drawing never changes under a reel that uses it" now holds for every block except `seats`, which only adds places to sit and moves nothing already drawn.

**Why:** 1.1.0 bundled the seated kitchen chair (D-0090), so Ethan Frome version 3, with the plain chair, was refused. The owner chose to let an added `seats` block through rather than give every such change a new id.

**Alternatives:** a version on stock drawings (PK1's rule B: format change, and one pack's edit could change another's pictures); renaming changed stock (PK1's rule A, still the rule for everything but `seats`).

**Consequences:**
- Get More Reels and the published pack list are unchanged: no pack list was made or uploaded.
- FORMAT-2 §13.3 (HouseStyle's) needs one sentence, reported to the PM.
- An installed pack's own `catalogue/` copy of a replaced drawing is not rewritten; the shared `Catalogue/` copy is the one that changes, and a pack's own copy is still read first for that pack's reels.

**Verified:**
- `PackSeatsTests` (12 tests) on planted temporary stores: replace (file byte-equal to the pack's, index hash the pack's), keep-richer (same bytes and hash, pack installs), a change outside `seats` refused with today's exact message and the folder listing unchanged, both `seats` different refused, an added `foo` refused, both orders of a bundled pack meeting an installed one, the pre-check with and without the installed recipe, and a pack with the plain kitchen chair installing on a store holding the bundled seated chair.
- The plain chair in that test is the bundled Street Scene's chair with `seats` removed, and that equals HouseStyle's kitchen chair from git history before SEAT-H (its `source` block aside). No Ethan Frome 3 download was available or fetched.
- After review: `PackSeatsTests` is 20 tests (true vs 1, false vs 0, 50 vs 50.0, a nested array change, null and empty `seats`, holders kept on a replace and added on a keep, a mixed pack where one drawing adds seats and another really clashes is refused whole with the folder byte-identical and `.work` empty, and the index rebuilt from the installed packs in both orders).
- Mutations, each on a scratch copy: exception removed, 15 tests fail; plain copy replaces the richer one, 7 fail; byte comparison in place of the JSON comparison, 15 fail; Foundation's `isEqual` back in place of `sameJSON`, 1 fails (the true-vs-1 test).
- `StageRender --check <seated pack> --root <store with the plain copy>` by hand: `ok … no problems`; with an extra `foo` key: the D-0042 message.
- Not verified: an install into a real store, and the running app.
