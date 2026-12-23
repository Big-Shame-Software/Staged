# Changelog

All notable changes to Staged are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the version numbers follow the Big Shame Software rules in `bss-version`.

## [Unreleased]

### Added
- `StageRender --samples N` draws N stills of every scene instead of one. `scripts/check-parity.sh` uses it to check that every bundled and test reel, and the cast sheets, still draw the same pixels as in 0.1.0.
- `StageRender --width W --t S` draws each still of a house reel W pixels wide and at scene time S, so HouseStyle's whole-chain check can compare Staged's pictures with its reference frames at their own size and at the start of each scene. Without them, StageRender draws as before (D-0039).
- House reels move. A person keeps their pose between actions, and a change of pose eases in over 0.4 s. `sit` with `on` sits on a chair, a bench or a settee; `take` with `what` reaches down for a prop and holds it in the hand; and `give` with `to` hands it to another person, both reaching. `StageRender --check` reports bad seats, props and gives, and prints notes, such as a walk through a chair, that are not problems. Existing pictures are unchanged (D-0040).
- A new house reel, **House stock**: three scenes (a road, a waterside, a room) with 23 ordinary drawings from HouseStyle, such as cars, a raft, a rope bridge, a sofa and a television, that any reel can use (D-0041).
- Reel packs (`reel-pack/1`): StageCore checks a `.stagedreel` pack and keeps installed packs and their shared stock drawings in a pack store, installing, updating and removing in one step each. `StageRender --check <pack>` runs every pack check; `--pack-install`, `--pack-remove` and `--pack-list` work on a store folder named with `--root`. The app doesn't use packs yet (D-0042, D-0043).
- **Window ▸ Catalogue** (⇧⌘C) shows every drawing that comes with Staged: the house stock by kind, the stock that added reels bring, and the house productions' drawings as examples of the house style. Choose a drawing to see it larger with its ID, kind and size; copy a stock drawing's ID for a reel of your own; search by name. It only reads; it adds and removes nothing (D-0044).
- Staged opens on **your library**: a shelf of reels with a cover, a title and the lengths each one has. Choose a cover to play it, and choose **Library** to go back. **File ▸ Add Reel…**, dropping a reel file (`.stagedreel`) on the window, or opening one from Finder adds it. A reel file that fails its checks is not added, and Staged says why. An added reel has **Remove from Library…**, which asks first. The reels that come with Staged can't be removed (D-0045).
- **Choosing a length**: a reel with more than one length (a trailer, a summary, an abridged cut, the full reel) lists them before it plays, each with its running time. A length that gives away the ending says **Shows the ending**; a trailer never does. The first length is chosen at the start, so Return plays it, and next time the list starts on the length you chose last. The window's title names the length that's playing, for example "Plan 9 from Outer Space · Summary". A reel with one length plays at once, as before (D-0046).
- **Plan 9 from Outer Space comes with Staged**, in four lengths: a trailer, a summary, an abridged cut and the full reel, framed by HouseStyle's cameras. It is read from inside the app and can't be removed. The seven house productions are no longer on the shelf or in the reel list; their drawings are still in the Catalogue window, and Help ▸ Credits still credits them. **House stock** stays on the shelf as a sampler of the drawings any reel can use. Staged's own three reels stay. `scripts/bundle-packs.py` copies the packs the app ships with from HouseStyle and refuses any pack that has a licence or doesn't match its manifest (D-0048).
- The Plan 9 that comes with Staged speaks: its characters' lines show in balloons, with title cards and captions, in cleaned wording. Lines that can't be read in the source scan are left out. With the lines, the trailer runs 2 min 38 s and the full reel 58 min 23 s (HouseStyle's pack, version 5).
- In the Plan 9 that comes with Staged, the trailer's gravedigger scene is now framed by a camera, so the speaker and the balloon stay in the picture (HouseStyle's pack, version 6).

- **Text on screen in house reels.** People speak in balloons (`say`) and think in thought balloons (`think`), turning to face whoever they talk `to`. A voice can come from `offstage`, and a line can be said while walking. A scene can open with a title `card`, and a reel with an `opening` card. `captions` run along the bottom of the picture, and sounds show in square brackets, in italics. The lettering is Courier Prime, which comes with the app under its own licence (SIL Open Font License 1.1). A reel can also keep `notes` that are never shown. `StageRender --check` reports empty text, a `to` naming someone who isn't there, a card with no title and a caption that runs past its scene. Reels without text look exactly as before (D-0049).
- **Write a house reel**, a new part of Help ▸ Make your own reel (and `docs/MAKING-A-REEL.md`): how to find drawings in the Catalogue, set up places, pieces, actors and the camera, put words on screen, check a reel and open it, with a worked example, `Examples/house/the-heron-on-the-high-road.reel`. It also covers having a language model write a reel, with a prompt ready to paste (`docs/LLM-REEL-PROMPT.md`) and the write, check and fix loop, and how to make a reel file (`.stagedreel`) of your own and check it. (D-0051).
- House stock has two people, Robin the grown-up and Kit the child, invented for the house style, so a reel of your own can have people in it: `stock/cast/robin-the-grown-up` and `stock/cast/kit-the-child`. The **House stock** reel has a fourth scene with the two of them, and the Catalogue window lists them under **House stock**, in a new **Cast** group. Copied from HouseStyle's export (its HS8, D-0125; D-0052).
- The Catalogue window has HouseStyle's first drawings for **Street Scene**, from the play by Elmer Rice: a brownstone front and four people. Help ▸ Credits credits it. It isn't on the shelf. House stock's credit now says it is story-free drawings that any reel may use (HouseStyle's chunk 5 round 1 and D-0129).
- House reels walk as HouseStyle's accepted motion clips do: the foot on the ground stays where it landed, the other leg lifts its knee as it swings through, boots and trousers bend with the knee, and a torch held up stays up while its bearer walks (D-0054).
- **Vehicles move in house reels.** A car listed as an actor can `drive` along its lane with its wheels turning, `park` at the kerb and `stop`. A `driver` starts inside it. People `board` and `alight`; inside, they show only as a head in a window, and their balloons point there. A drawing shows heads only if it marks its windows (HouseStyle is adding that to its stock cars), and otherwise people inside are hidden until they get out. `StageRender --check` reports a drive with no road, a board into something that isn't a vehicle, an alight with no `to`, a vehicle that is moving while someone gets in or out, and the like. A car can still talk and wait, but a car listed as an actor no longer slides along with `walk`; a saucer, a sleigh or a walking machine acts as before. A car that never moves looks exactly as before, and so does every existing picture. Flying, for Plan 9's saucers, comes later (D-0055).
- House reels have a **`dawn`** time: a rose sky with a band of first light behind the buildings, and scenery and people cooled a little, as HouseStyle draws it (its D-0131). House stock gains seven street things for the 1920s: a lamp post (lit or not), a fire hydrant, an ash can, a garbage can, milk bottles, a pram and a 1920s taxi that can drive. The stock saloon car, sports car and taxi mark their windows, so people inside show as heads. The saloon and sports car now draw their far wheels behind the body, so House stock's road scene looks a little different. The Catalogue window has Street Scene's second round of drawings: a brick tenement, a warehouse corner and seven more people. Copied from HouseStyle's export.
- `StageRender --check` prints a note, not a problem, when a house reel's `walk` or `enter` (an exit is a walk off the picture) is timed far from the house pace of about 80 units a second: below half or above double it. The note names the action, its pace, and the seconds that would match. The walk still plays as written. Help ▸ Make your own reel, `--reference` and the language-model prompt say to walk at about 80 units a second, so a walk's `seconds` is its distance divided by 80.

### Fixed
- In house reels, a walking person's foot on the ground no longer creeps forward (D-0054).
- In Help, examples show as code boxes, and each "You should see" line stays with its numbered step. Before, an example ran together on one line that started with the word "json", and a step's numbering started again after its result line.
- A speech balloon from offstage no longer runs into the edge of the picture: its arrow stops just inside, and every part of a balloon stays in the picture. In a very short picture, a balloon's text gets smaller, down to 0.6 of its size, rather than leave the picture (D-0050).
- The player shows a house reel's scenes in their own shape and sharp. Before, every scene was squeezed into a 4:3 box and drawn 1280 pixels wide, so a house reel looked squashed and soft on a Retina screen. Staged's own 4:3 reels look exactly as before (D-0047).
- In house reels, a person's near arm is drawn over their body, coat and cape, so a raised or bent arm no longer goes under the coat. This changes how many house-reel people look, standing and moving, and the Plan 9 that comes with Staged is now HouseStyle's pack version 7 (HouseStyle D-0126; D-0053).
- Walking people move their legs. Before, the legs stayed still and the whole figure slid along the ground. Now the stride matches the distance walked, so the foot that is down stays planted instead of sliding back. This changes how walking looks in every reel (D-0026).

### Changed
- The Plan 9 that comes with Staged is HouseStyle's pack version 8, timed from what happens in each scene instead of 3 seconds an action: people walk at about 80 units a second and wait only when they must (HouseStyle D-0135). The summary now runs 29 min 45 s, the abridged cut 38 min 4 s and the full reel 54 min 10 s. The trailer runs 2 min 27 s, still longer than a trailer should be; HouseStyle is looking at its lines.
- The furniture, props, scenery and the built house are drawn from recipe files bundled with the app (format `recipe/1`), in place of code. Every reel draws exactly as before.
- **Make your own reel**: the reference lists the named spots by kind of place, with the feature each one needs, and says how `[x, y]` points are measured. It adds the spots `stool`, `stool-2`, `plot` and `path-0` to `path-4`, which were missing. It lists every action field (`at`, `into`, `what`, `parts`, `on`), gives a JSON example for each gag and for the `built` key, and says that a prop-puppet bobs until the end of the scene.
- **Make your own reel** says which language models wrote and reviewed reels well in our tests (December 2026), and lists the slips `StageRender --check` catches most. The check can't tell whether a trailer gives the ending away, so the guide says to read every trailer or have a second model review it. The prompt in `docs/LLM-REEL-PROMPT.md` warns about those slips, and now lists `what` among the action fields.
- **Make your own reel**: the first example makes its person from a cast block, and the guide explains cast blocks before preset looks. The reference describes what each preset look is drawn as, says how a child's size and a moustache are limited, and explains how to draw the cast sheets with `StageRender --cast-sheet`.

## [0.1.0] - 2026-11-29

Not published. The first public release will be 1.0.0 (D-0013).

### Added
- **Make your own reel**: a guide in Help and in `docs/MAKING-A-REEL.md`, with one example reel that checks clean. Its reference is generated from the engine, so it matches what the app reads.
- An **Examples** section in the reel list, with *The Last Roll*, an original three-scene reel, and *The Window*, an original seven-scene reel of 142 seconds, both by Big Shame Software.
- `StageRender --check <reel>` reports the problems and the words the app replaces in a reel, and exits non-zero on problems. `StageRender --reference` prints the reference.
- Night outdoors: an indigo sky, a darker horizon band and darker grass; an exterior house's windows lit; interior windows show the night sky with stars.
- A reel can have a **sky**: a moon drawn behind its outdoor scenes, moving across the whole reel, on the reel clock.
- Cast blocks: a person's build, skin, hair, facial hair, clothes, hat and scale, in place of a look name (`staging/1`). A cast person has a pose for eating, taking and giving, fighting, and using or building.
- Builds: a house built stroke by stroke from named parts (base, walls, roof, door, window, chimney, step, fence), with the `build` verb. The builder walks between the parts; walls take the place's material.
- Animals and extras: a dog actor (walk, stand, wag); a flock of birds on the reel clock; smoke from a built chimney; snow that falls on the reel clock in a `staging/1` reel.
- Going indoors: an enter with `into` takes the actor through the house door; the next interior starts them at its door; a silhouette shows in the lit window at night.
- A reel's `--check` reports unknown words, bad counts and intervals, and things a scene cannot do, and the typos it reads.
- Unit tests in `StageCore` (`swift test`).
- Plays the bundled first reel, an original based on Chaplin's *The Gold Rush* (1925 cut). It has its own names and title, and no frames from the film.
- A reel list with each reel's title and credit, and a scene list with each scene's title.
- Play and pause (Space), previous and next scene (arrow keys), a scrub bar with scene ticks, speeds from 0.5× to 4×, and a shot (wide, middle, close, or the scene's own).
- File ▸ Open… (⌘O), File ▸ Open Recent, and File ▸ Clear Opened List. Opening a `.reel` or a `.json` reel, by the menu, by dragging it onto the window, or from the Dock or Finder.
- Opened files listed under **Opened**, found again after a move. A file that cannot be found is greyed and can be removed.
- A message that names the file and the problem when a file cannot be opened. The current reel stays.
- Remembered state: the last reel, its time and shot, and the window's frame and sidebar width. Relaunch returns paused. The speed is remembered only with the setting below.
- Settings (⌘,): Keep playback speed when switching reels (off by default).
- Staged Help (⌘?), with pages on the basics, your own reels, settings and limitations; Help ▸ Credits; About Staged.
- Feedback items from the Gadgets package: Report a Problem…, and Suggest an Idea… (Note to StatusQué… in Debug builds).
- An app icon (an Icon Composer file, light and dark).
- Accessibility labels and identifiers on every control.

### Changed
- The minimum macOS version is 27.0.

### Known issues
- The 16 pt icon is only a blob; the curtain and spotlight do not read at that size.
- Accessibility checks (the VoiceOver labels, read back from outside the app) are deferred to 2.0.
- The app is ad hoc signed and not notarized.
