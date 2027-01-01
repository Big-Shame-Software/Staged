# Changelog

All notable changes to Staged are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the version numbers follow the Big Shame Software rules in `bss-version`.

## [Unreleased]

### Added

- A `hold` move for house reels: `{ "actor": "len", "verb": "hold", "seconds": 6 }` waits in the pose the actor is in, so someone who sits stays seated on the same seat instead of standing up, as a `stand` would. It never moves anyone, and `--check` reports a `to` or a `pose` on it. `stand` and every reel written before it play exactly as they did (D-0094).

### Changed

- A reel pack whose stock drawing differs from the one already in Staged only by its seat positions now installs. An older pack, such as Ethan Frome version 3, whose chair lacks seats, installs again and keeps the seated chair. A pack that adds seats to a drawing gives every pack the seated copy. Any other change to a shared drawing is still refused (D-0102).
- Plan 9 from Outer Space is version 15, which needs Staged 1.2. People now stand or sit where the earlier cuts left them sitting on nothing (the Colonel's seat, the sled), and the Ruler, when he stands, stays on his throne's step instead of dropping to the floor (D-0098).
- Stepping through the words has a reading bar. Turn it on with **Step Through** in the player's toolbar (still also in **Playback** and Settings). While it's on, the scrub bar gives way to **‹ Last Words**, a count such as **Words 7 of 41** with what **Space** does next, and **Next Words ›**. **Shift-Space** plays the last words again, even back into the scene before. The small **Space ▸** in the picture's corner is gone, and VoiceOver now finds the two buttons and the count (D-0095).

## [1.1.1] - 2026-12-28

1.1.0 shipped with two Help items we had built for ourselves, which wrote notes into your source folder instead of telling us anything. This release swaps them for one that opens a GitHub issue, and adds the privacy page we should have written first.

### Added

- `PRIVACY.md`: what Staged sends (only the Get More Reels list and downloads, to GitHub), what it keeps on your Mac, and the few times it writes to your files, each one at your request. The README and Help ▸ Limitations point to it.

### Fixed

- **Help ▸ Report an Issue…** replaces **Report a Problem…** and **Suggest an Idea…**. It opens a new issue on Staged's GitHub page in your browser, with Staged's version and your macOS version filled in, and nothing is sent unless you submit it. The old items saved notes into a `.statusque` folder in a source folder you picked, and edited its git exclude file; they were meant for our own use, not yours (D-0091).

### Known issues

- The known issues listed under 1.1.0 still apply.

## [1.1.0] - 2026-12-26

"Home and Main Street". Three days after 1.0.0 said there was no reel maker and no list of reels to download, we made both, which is either diligence or a poor reading of our own release notes. Staged now has a reel maker, a reading speed, video and web page export, and a first reel to download. House stock gains a home, a main street and a farm. It is still source only: build it yourself.

### Added

**Watching**
- A reading speed: **Slower**, **Standard** or **Faster**, in Settings and in **Playback ▸ Reading Speed**. It sets how long balloons, captions and title cards stay: Slower gives them 1.25 times their time, Faster 0.75. While words are on screen the scene runs slower or faster to match; with no words up, the reel plays as written. The time and scrub bar show the length at the chosen speed. Standard is the reel exactly as before (D-0074).
- Step through the words: **Playback ▸ Step Through Words**, also in Settings. When a title card, balloon or caption has had its time, the picture stops on it with a small **Space ▸** in the corner until you press **Space** or click the picture. Anything that moves between the words plays on its own. While nothing is written on screen, Space pauses and plays as before. The waits follow the reading speed, and VoiceOver reads the words at each one. Off, the player is exactly as before (D-0075).

**Sharing**
- **File ▸ Export Video…** saves one length of a house-style reel as an `.mp4` for YouTube or any player: H.264 at 30 frames a second, 1080p (the default) or 720p, with black bars at the sides and the words drawn into the picture at the Standard reading speed. It shows progress with **Cancel**, leaves no file when cancelled, and doesn't stop you using Staged. Plan 9 in full (67 minutes) took about 9 minutes and made a 334 MB file with sound (D-0077).
- Exported videos have a background sound, made on your Mac from noise and tones, with no recordings, speech or music. Each scene's sound follows its place, time of day and weather: wind in open country, with birds by day and crickets at night; passing cars in a street; a room tone indoors; and rain, thunder and snow. Every scene is levelled to about −30 dBFS and crossfades at the cuts. The same reel always makes the same sound. **Sound** in the save panel is on; turn it off for a silent video (D-0078).
- **File ▸ Export as Web Page…** (⇧⌘E), also on a cover's right-click menu, saves a house-style reel as one web page that plays offline in a browser. It has chapters for each scene, speeds from 0.5× to 2× and an **About this reel** panel. The page carries the reel's opening card, rights notice, horns marks and credit. You choose which lengths go in it. Nothing is uploaded: **Share…** opens the Mac's share menu, and only a target you choose sends it. Street Scene in full makes a 12 MB page (D-0060).
- **File ▸ Share Reel File…**, also on a cover's right-click menu, shares the reel's own `.stagedreel` exactly as stored, for someone who has Staged.
- `StageRender --export-video <reel or pack> [--length L] [--height 720|1080] [--no-sound] [-o file]` and `StageRender --export-html <reel or pack> [--length L] -o <file>` make the same files from the command line.

**Getting reels**
- **File ▸ Get More Reels…** lists reels to download from Big Shame Software's list on GitHub. Each row shows the reel's credit, size and lengths, and a **Download** or **Update** button, or says it's installed or comes with Staged. A download shows its progress and can be cancelled. Before anything is installed, Staged checks its size and checksum against the list and looks inside it for links or paths that leave the reel, then runs the same checks as **File ▸ Add Reel…**. Staged asks GitHub for the list only while that window is open, never at launch or in the background, and sends no cookies, no account and nothing about what you watch (D-0073, D-0079).
- *Ethan Frome*, by Edith Wharton, is the first reel on that list, a 265 KB download that doesn't come with the app: the 1911 novel in the house style, in four lengths (a trailer of 1 min 45 s, a summary of 10 min 12 s, an abridged version of 54 min 47 s and the full reel of 1 h 8 min 14 s). Its opening card carries a content warning, because the story includes a suicide attempt. Its summary opens with the narrator's frame. An installed earlier version offers **Update** (D-0090).

**Making reels**
- The reel maker opens a house-style reel in its own window. Use **File ▸ New Reel** (⌘N), **File ▸ Open in Reel Maker…** (⌥⌘O), or **File ▸ Edit in Reel Maker** for the reel the player is showing (D-0061 to D-0063, D-0065, D-0069, D-0070).
  - A scene list, the stage at a play head with **Edit** and **Play**, and an **Inspector**. Add, duplicate, remove and reorder scenes, and set each scene's place, time of day and name.
  - A **Library** of drawings, people, animals and vehicles, with a search field. Drag one onto the stage, or double-click it; it lands with its feet where you drop it, and a vehicle goes to the nearest lane. Click a piece or an actor to choose it, then drag it, nudge it with the arrow keys or delete it.
  - **Go to** turns a click on the stage into a walk, a sit, boarding a vehicle or a drive. **Coast Down…** sends a sled down a slope.
  - A timeline under the stage, with a row of bars for each actor and rows for **Cards**, **Captions**, **Marks** and **Camera**. Drag a bar to move it, or its end to change how long it lasts. The **+** on a row adds an item at the play head.
  - The Inspector's **Scene** and **Reel** tabs set cards, captions, horns marks, the camera, the credit, the opening card and the rights notice. Renaming a piece updates every place the scene names it.
  - The check runs again under the stage after every change, and a problem that names a piece, actor or action chooses it when clicked. Each change can be undone. Save, Save As…, Revert to Saved and Open Recent work as in other Mac apps. A reel saved without a change keeps its exact bytes, a change rewrites only what it changes, and a reel inside a reel file or inside Staged saves as a copy.
- House reels can send a sled down a hill: `coast` runs a vehicle and its seated riders down a slope, speeding up, then coming to rest at the foot or still going when the scene cuts away (D-0068).
- House reels seat people where a drawing says they sit. A drawing can carry seat points: `sit on` puts the hips on the point and the feet on the seat's foot line. A sofa with two seats takes two people and a boat with three takes three, each taking the next free seat, and a `seat` key asks for one by number. People in a boat are drawn inside it, its side hiding their legs. Drawings with no seat points play exactly as before (D-0089).
- Two moves for the water (D-0080). `sink` takes a ship or a submarine under: a `plunge` goes down bow first and tips as it settles, a `dive` goes down level and can stop with its top still showing. `swim` puts a person in the water to the shoulders, crawling across with `to` or treading water on the spot. They get in with a `jump` off a deck or a `wade` from the edge, and out with their next walk, a `climb` up a ladder or a `board` into a boat. Below the surface nothing is drawn, and a wave line crosses the actor there. A ship can't go down with anyone inside: `StageRender --check` reports it. Neither move shows anyone hurt.
- Shop signs can carry words: `"sign": "Hartley's Grocer"` on a piece letters them on its board in Courier Prime, sized to fit, light or dark to suit the board. The grocer's shop, the bakery and the café front in house stock have boards (D-0072).
- A card's title can be up to 160 characters (it was 60). A long title wraps, and gets smaller only if the card is full. Titles of 60 characters or fewer look exactly as before (D-0064).
- The house head can have grey hair and a scar, for older people: `"hair": "grey"` and `"scar": true` (D-0066). It can also be a principal's own head, drawn from shapes made in HouseStyle, and any head can have a short or full beard (D-0083).
- A reel with no `catalogue` field draws from the drawings on this Mac: the house stock that comes with Staged, then the stock of reel files you've added.
- `StageRender --check` and the reel maker's check give a note when a line's own `seconds` would ask for more than 20 characters a second, faster than most people read. No reel that comes with Staged gets one (D-0076).
- `StageRender --moves` prints, as JSON, every move a reel's action can name: each move's word, the kinds of actor it is for and where the format describes it (D-0086).

**House stock**
- A home: six more people (Alex and Jo, Sam, Pip, Ada and Len), a cat, twenty pieces for a living room, kitchen, bedroom, bathroom and basement, and a house front with a garden fence and a door that is shut or open.
- Main Street and a farm: three more people (Ray, a shopkeeper; Meg, a farmer; and Ned, a cook), a horse, a cow, a sheep and a hen. There are a grocer's shop and a cafe, three shop fronts, a church and a barn with doors shut and open, a farm fence, a crop field, a haystack, a water trough and a farm cart whose shafts a horse can stand between.
- The Catalogue window lists them, Help ▸ The Catalogue pictures them, and house stock's reel gains fourteen scenes of them.

**Help**
- New pages on getting more reels, exporting a video, sharing a reel as a web page, and making a reel in Staged. Quick Start and Settings explain the reading speed and stepping through the words.

### Changed
- Plan 9 now speaks the film's own lines, in place of a script read by OCR.
- Nobody walks onto anyone in Plan 9, Street Scene and Ethan Frome: a walk now stops short of anyone standing where it would end.
- People sit on the seats in Plan 9 and Street Scene. *Plan 9 from Outer Space* (version 13): every length opens with Criswell's introduction at his desk, the Ruler sits on his seat, and Paula and Tanna speak their own lines. It runs 2 min 26 s, 10 min 7 s, 40 min 51 s and 1 h 7 min 30 s. *Street Scene* (version 5): Mrs. Jones, Rose, Sam and Kaplan sit on kitchen chairs on the sidewalk, and Maurrant speaks his own line. Its abridged cut runs 55 min 16 s and its full reel 2 h 44 min 43 s (D-0090).
- Bridge cards between scenes in Plan 9 and Street Scene are one title at one size. The words, timings and lengths are the same.
- Removing a reel file from the Library keeps any house stock drawing that a reel you've worked on still uses: one the reel maker opened or saved (the last 100), one in Open Recent or opened in the player, or one open in a maker window.
- Help ▸ Make your own reel (and `docs/MAKING-A-REEL.md`) lists all eight stock people, the cat and the fields of a person's `head`, shows a living room and the house front, and points to the reel maker as the way to start.

### Fixed
- The player stops at the end of a reel. It holds the last frame, the time reads the reel's length and the button says Play. Before, it could go on saying it was playing after the reel was done (D-0071).
- A reel saved as a web page draws its words black, as the player does. They were dark plum.
- Help ▸ Making a reel describes `rights`, `marks`, `sign`, `head`, `coast` and `fly`, which its reference had been missing. A check now keeps it from going out of date again.
- Opening a reel by double-clicking it in Finder while Staged isn't running shows its window again. Since the reel maker, Staged started but showed no window (D-0088).
- In **File ▸ Get More Reels…**, a reel that has just downloaded goes from **Checking…** straight to **Installed**. Its row briefly offered **Download** again, and a click then started a second download.

### Known issues
- Only house-style reels export. The Cabin on the Cliff, The Last Roll and The Window use the older format, and the menu items are greyed for them. A reel whose drawings carry a licence can't be exported or shared, and Staged quotes the licence.
- An exported web page needs Safari 16.4, Chrome 80, Firefox 113 or later.
- In the reel maker, a camera's `fit` list and `pad`, and cuts between shots, are still written in the reel's text. There is no way to pause someone who is sitting, so lengthen the sit instead. Older staging/1 reels don't open in it, though they still play.
- `StageRender --check` on the command line doesn't find house stock for a reel with no `catalogue` field, and it can't tell whether a trailer gives the ending away.
- The player has no sound; only exported videos do.
- House stock has no ladder, nothing that flies and no ship, for reels of your own. A seat facing the camera isn't supported, and something drawn behind a swimmer shows through the water.
- The *Get More Reels* list isn't signed: it trusts HTTPS and GitHub.
- The 16 pt icon is only a blob, accessibility checks are deferred to 2.0, and the app is ad hoc signed and not notarized.

## [1.0.0] - 2026-12-23

The first published version, "City Street". Version 0.1.0 was never released, so everything below is new to anyone who isn't us. It comes with two reels in the house style, *Plan 9 from Outer Space* and Elmer Rice's 1929 play *Street Scene*, and as before it is source only: build it yourself.

### Added

**The library and lengths**
- Staged opens on a library: a shelf of reels, each with a cover, a title and the lengths it has. Choose a cover to play it, and choose **Library** to go back (D-0045).
- A reel can come in up to four lengths: a trailer, a summary, an abridged cut and the full reel. Staged lists them, with their running times, before it plays. A length that gives the ending away says **Shows the ending**; a trailer never does. Return plays the first length, and next time the list starts on the length you chose last. The window's title names the length that is playing (D-0046).
- Reel files (`.stagedreel`): **File ▸ Add Reel…**, dropping one on the window, or opening one from Finder adds it to the library, after checking it. A reel file that fails its checks is not added, and Staged says why. An added reel has **Remove from Library…**, which asks first. The reels that come with Staged can't be removed (D-0042, D-0043, D-0045).

**The reels that come with Staged**
- *Plan 9 from Outer Space*, in four lengths, drawn in the house style from the public-domain film, with its lines in balloons, title cards and captions (D-0048).
- *Street Scene*, from the 1929 play by Elmer Rice, in four lengths: a trailer of 1 min 59 s, a summary of 9 min 44 s, an abridged cut of 55 min 36 s and the full reel of 2 h 45 min 33 s. It opens on a card with its rights notice: the play is in the public domain in the United States, and may still be under copyright elsewhere until the end of 2037. The card also says that the play has bigoted remarks of its time, each marked with red horns on the speaker.
- **House stock**, a sampler of ordinary drawings that any reel can use: a road, a waterside, rooms, two people (Robin the grown-up and Kit the child), cars, vans, a bicycle, 1920s street things and furniture (D-0041, D-0052).
- The seven house productions are no longer on the shelf. Their drawings are in the Catalogue window, and Help ▸ Credits still credits them. Staged's own three reels stay.

**House reels move and talk**
- People walk with their legs, keep their pose between actions, and ease from one pose to the next. They `sit` on a chair, a bench or a settee, `take` a prop and hold it, and `give` it to someone else (D-0040, D-0054).
- People `climb` ladders a limb at a time, and a scene's `shots` can pan the camera (D-0056).
- Vehicles `drive` along a lane with their wheels turning, `park` and `stop`. People `board` and `alight`, and show as a head in a window while inside (D-0055).
- A drawing that flies, such as Plan 9's saucer, can `fly` to a point or off the picture, hover, and `land` (D-0057).
- Lines show in speech balloons (`say`) and thought balloons (`think`), with a voice from `offstage`, title `card`s, an `opening` card and `captions`. Sounds show in square brackets, in italics. The lettering is Courier Prime, which comes with the app under the SIL Open Font License 1.1 (D-0049, D-0050).
- `"mark": "horns"` puts two small red horns on a speaker's head, and on their balloon, to call out a bigoted line. A reel's `rights` notice shows on its opening card and in Help ▸ Credits (D-0058).
- A **`dawn`** time of day, with a rose sky and a band of first light.

**The Catalogue and the guide**
- **Window ▸ Catalogue** (⇧⌘C) shows every drawing that comes with Staged, by kind and by where it came from, with its ID, kind and size. Search by name, and copy a stock drawing's ID for a reel of your own. It only reads; it adds and removes nothing (D-0044).
- Help ▸ Make your own reel (and `docs/MAKING-A-REEL.md`) has a new part, **Write a house reel**, with a worked example and a picture of the parts a reel can name. It has a prompt for having a language model write a reel (`docs/LLM-REEL-PROMPT.md`). The guide says which models wrote and reviewed reels well in our tests (December 2026), and the slips `StageRender --check` catches most (D-0051).
- Help ▸ The Catalogue has pictures of all house stock, by kind.
- A new Help page, **How we made Street Scene**: the source and its notice, the content note, what each length keeps, every respelled word, and every line marked with horns.

**StageRender**
- `StageRender --check` checks house reels and reel files. It reports bad seats, props and gives, drives with no road and climbs with no rungs. It also reports flying by something that doesn't fly, getting in or out of a moving vehicle, empty text and unknown marks. It prints notes, which are not problems, for things such as a walk far from the house pace of about 80 units a second.
- `--pack-install`, `--pack-remove` and `--pack-list` work on a pack store folder named with `--root`.
- `--samples N` draws N stills of every scene, and `--width W --t S` draws a house reel's stills W pixels wide at scene time S. Without them, StageRender draws as before (D-0039).

### Changed
- The furniture, props, scenery and the built house are drawn from recipe files bundled with the app (format `recipe/1`), in place of code. Every reel draws as before.
- Help ▸ Make your own reel lists the named spots by kind of place, every action field, and a JSON example for each gag. Its first example makes its person from a cast block.
- Help's index, Quick Start, Limitations and the README describe 1.0. Every Help page is stamped for 1.0.0.

### Fixed
- Walking people move their legs. Before, the whole figure slid along the ground. This changes how walking looks in Staged's own reels too (D-0026).
- In Help, examples show as code boxes, and each "You should see" line stays with its numbered step.

### Known issues
- There is no reel maker: you write a reel as a text file, by hand or with a language model, and check it with `StageRender --check`.
- There is no list of reels to download. Reels come with the app, or you add a reel file you have.
- `StageRender --check` can't tell whether a trailer gives the ending away. Read every trailer, or have a second model review it.
- House stock has no ladder and nothing that flies, for reels of your own.
- It has no sound.
- The 16 pt icon is only a blob: the curtain and spotlight don't read at that size.
- Accessibility checks, such as the VoiceOver labels, are deferred to 2.0.
- The app is ad hoc signed and not notarized.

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
