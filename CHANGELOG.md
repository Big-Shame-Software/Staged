# Changelog

All notable changes to Staged are recorded here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the version numbers follow the Big Shame Software rules in `bss-version`.

## [Unreleased]

### Added
- House reels seat people where a drawing says they sit. A drawing can carry seat points (FORMAT-2 §20): `sit on` puts the hips on the point and the feet on the seat's foot line, so the Ruler's feet rest on his throne's step and someone on an upper bunk has their feet in the air. A sofa with two seats takes two people and a boat with three takes three, each taking the next free seat; a new `seat` key asks for one by number. People in a boat are drawn inside it, its side hiding their legs, and nobody seated on a raised seat goes behind it. `StageRender --check` reports a seat block it can't use, a `seat` that names no seat, and a sit on something that drives; it notes a seat that sits well off the sit pose. A seat facing the camera isn't supported yet. Drawings with no seat points, and the reels that come with Staged, play exactly as before (D-0089).
- `StageRender --moves` prints every move a reel's action can name and `StageRender --check` reads as written, as JSON (`stagerender-moves/1`): each move's word, the kinds of actor it is for and where the format describes it. Staged keeps the moves in one list, so a new move lands in one place (D-0086).
- House reels have two new moves for things in the water (D-0080). `sink` takes a ship or a submarine under: a `plunge` goes down bow first and tips as it settles, a `dive` goes down level and can stop with its top still showing. `swim` puts a person in the water to the shoulders, bobbing, crawling across with `to` or treading water on the spot. They can get in with a `jump` off a deck or a `wade` from the edge, and get out with their next walk, a `climb` up a ladder or a `board` into a boat. `bathe` and `tread-water` also mean swim. The water is the place's water band, or a `surface` the action writes. Whatever is below it isn't drawn, and a wave line crosses the actor at the surface. A ship can't go down with anyone inside: `StageRender --check` reports it. Neither move shows anyone hurt.
- **File ▸ Get More Reels…** lists reels to download from Big Shame Software's list on GitHub. Each row shows the reel's credit, size and lengths, and a **Download** or **Update** button, or says it's installed or comes with Staged. A download shows its progress and can be cancelled. Before anything is installed, Staged checks the download's size and checksum against the list and looks inside it for links or paths that leave the reel. Then it runs the same checks as **File ▸ Add Reel…**. Staged asks GitHub for the list only while that window is open, never at launch or in the background. It sends no cookies, no account and nothing about what you watch. The list isn't on GitHub yet, so for now the window says there's no list (D-0073).
- Help: a page on getting more reels.
- **File ▸ Export Video…** saves one length of a house-style reel as an `.mp4` video for YouTube or any player: H.264 at 30 frames a second, 1080p (the default) or 720p. The house frame fills the height with plain black bars at the sides, and the words are drawn into the picture at the Standard reading speed. It shows progress with **Cancel**, leaves no file when cancelled, and doesn't stop you using Staged; Plan 9 in full (67 minutes) took about 9 minutes and made a 254 MB file. A reel whose drawings carry a licence is refused, as for web pages. Nothing is uploaded (D-0077).
- `StageRender --export-video <reel or pack> [--length L] [--height 720|1080] [-o file]` makes the same video from the command line.
- Exported videos have a background sound: a quiet soundscape made on your Mac from noise and tones, with no recordings, speech or music. Each scene's sound follows its place, its time of day and its weather. Open country has wind, with birds by day and crickets at night. A street has passing cars, a room a low room tone and a lamp hum when lit, and rain, thunder and falling snow add their own. Every scene is levelled to about −30 dBFS, crossfades at the cuts, and never reaches the −6 dBFS ceiling. The same reel always makes the same sound. It's an AAC track, 48 kHz stereo, as long as the video; Plan 9 in full with sound took about the same 9 minutes and made a 334 MB file. **Sound** in the save panel is on; turn it off, or use `StageRender --export-video --no-sound`, for a silent video exactly as before (D-0078).
- Help: a page on exporting a video.
- A reading speed: **Slower**, **Standard** or **Faster**, in Settings and in **Playback ▸ Reading Speed**. It sets how long balloons, captions and title cards stay: Slower gives them 1.25 times their time, Faster 0.75. While words are on screen the scene runs slower or faster to match, so anything moving under them slows or quickens too; with no words up, the reel plays as written. The time and scrub bar show the reel's length at the chosen speed, and changing it keeps the picture where it was. Standard is the reel exactly as before. Web pages and the reel maker play at Standard (D-0074).
- Help: **Give the words more or less time** in Quick Start, and **Reading speed** in Settings.
- `StageRender --check` and the reel maker's **Check** list give a note when a say, a think, a caption or a card has its own `seconds` and they give a balloon more than 20 characters a second, faster than most people read. The note names the seconds that would do. It is a note, not a problem, and the reel plays as written. No reel that comes with Staged gets one (D-0076).
- Step through the words: **Playback ▸ Step Through Words**, also in Settings. When a title card, balloon or caption has had its time, the picture stops on it with a small **Space ▸** in the corner, until you press **Space** or click the picture. Anything that moves between the words plays on its own. Pressing **Space** while a line is still up goes to the end of that line. While nothing is written on screen, Space pauses and plays as before. The waits add no time to the reel, they follow the reading speed, and VoiceOver reads the words at each one. Off, the player is exactly as before. Web pages and the reel maker play straight through (D-0075).
- Help: **Step through the words** in Quick Start and in Settings.
- Shop signs can carry words. A house reel gives a sign board its words with `"sign": "Hartley's Grocer"` on a piece, and Staged letters them on the board in Courier Prime, on one line, sized to fit. The letters are dark on a light board and light on a dark one, and darken at night with the board. A flipped front still reads left to right. The drawing itself stays blank, so one shop front serves every story. In house stock, the grocer's shop, the bakery and the café front have boards, and so does *Ethan Frome*'s brick store (its reel file is now version 2; its reels are unchanged). The reel maker's Inspector has a **Sign** field for them, and `StageRender --check` reports words that are too long or use a character a sign can't (D-0072).
- *Ethan Frome*, by Edith Wharton, is the first reel in **File ▸ Get More Reels…**, a 263 KB download that doesn't come with the app: the 1911 novel in the house style, in four lengths (a trailer of 1 min 44 s, a summary of 8 min 18 s, an abridged version of 54 min 50 s and the full reel of 1 h 8 min 17 s). Its opening card carries a content warning, because the story includes a suicide attempt. The sled runs use `coast`, and the second one cuts away before the sled reaches the elm. Its drawings show in the Catalogue window under **The house productions**.
- **File ▸ Export as Web Page…** (⇧⌘E), also on a cover's right-click menu, saves a house-style reel as one web page that plays in a browser, offline. It has chapters (one for each scene), speeds from 0.5× to 2× and an **About this reel** panel. The page carries the reel's opening card and rights notice, its horns marks and its credit. Lengths start on the trailer and the length you're watching; all lengths or any one can go in the file instead. The file is made on your Mac and nothing is uploaded: **Share…** opens the Mac's share menu, and only a target you choose sends it. A long reel shows progress with **Cancel** and doesn't stop you using Staged; Street Scene in full makes a 12 MB page (D-0060).
- **File ▸ Share Reel File…**, also on a cover's right-click menu, shares the reel's own `.stagedreel` (or reel file) exactly as stored, for someone who has Staged.
- `StageRender --export-html <reel or pack> [--length L] -o <file>` makes the same page from the command line, byte for byte.
- Help: a page on sharing a reel as a web page.
- The reel maker, first steps (D-0061): **File ▸ New Reel** (⌘N) and **File ▸ Open in Reel Maker…** (⌥⌘O) open a house-style reel in its own window. It has the scene list, the chosen scene drawn on the stage at a play head, **Edit** and **Play**, and the check under the stage, which runs again after every change. It changes whole scenes only: the reel's title; adding, duplicating, removing and reordering scenes; a scene's place, time of day and name. Each change can be undone. Save, Save As…, Revert to Saved and Open Recent work as in other Mac apps. A reel saved without a change keeps its exact bytes, and a change rewrites only what it changes, keeping fields Staged doesn't know. Older staging/1 reels don't open in it and still play. A reel inside a reel file or inside Staged saves as a copy. **File ▸ Edit in Reel Maker** opens the reel the player is showing. **File ▸ Open…**, Open Recent and Finder still play a reel in the player.
- The reel maker's stage (D-0062): the window has three columns, the scene list with a **Library** under it, the stage, and an **Inspector**. The Library lists the drawings pieces can use (settings and interiors; house stock, then the stock of added reel files), with a search field and a © mark on a licensed drawing. Drag a drawing onto the stage, or double-click it, to place it; the point you drop at is where its feet go, and the band there (street, room or open country) sets the height. The reel gets plain `x` and `y`, never a band. Click a piece to choose it, then drag it, nudge it with the arrow keys (5 units, ⇧ for 50) or press Delete; each change can be undone. The Inspector sets a piece's name, look, position, band, what it stands on, layer, size, lean, flip, glow and solid. Pieces already in a reel can be changed the same way, and everything else in the file stays as written. The check stays live, and a problem that names a piece chooses it when clicked.
- The reel maker's cast (D-0063): the **Library** now lists people, animals and vehicles too, first in each section. Drop one on the stage and it joins the scene as an actor, with its start written as plain `x` and `y`. A vehicle goes to the nearest lane of the road. Click an actor to choose it, then drag it, nudge it with the arrow keys (5 units, ⇧ for 50) or delete it; deleting asks first when actions or a driver's place go with it. The cast inspector sets the actor's name, drawing, look, a person's head, what it holds, a vehicle's driver, start, size, layer and glow. **Go to** turns a click on the stage into one action at the end of the actor's list: a walk, a sit on a seat, boarding a vehicle or driving along the road. **Sit Down Here** sits a person where they stand. Each change can be undone, and a check line that names an actor chooses it when clicked. No timing is written yet, and there is no window to stand at.
- The reel maker's timeline (D-0065): under the stage, each actor has a row of bars across the scene's time, one bar for each action, with a say's or think's words on it. The bars come from the player's own clock. Drag a bar to change when its action starts, or drag its end to change how long it lasts; the reel gets the wait before it and the action's `seconds`, and a wait after it gives up the time so later actions keep theirs. A drag that can't be done beeps and says why, for example a wait that would stand up someone who is sitting. The **+** on a row adds an action at the play head, and Delete removes a chosen bar. Click or drag the time ruler to move the play head, and the stage shows that moment. Each change can be undone, and an action the check names is marked on its bar.
- The reel maker's words and camera (D-0069): with nothing chosen, the **Inspector** has a **Scene** tab and a **Reel** tab. **Scene** sets the scene's card, its captions, horns marks and its camera with camera moves. **Reel** sets the credit, the opening card and the rights notice. A chosen action gets its own **Caption** and a **Horns** switch. The timeline gains rows for **Cards**, **Captions**, **Marks** and **Camera**, with a **+** on each. Drag an item to change when it starts, or its end to change how long it lasts. The stage shows the camera at the play head, part way through a move. Each change can be undone, and a mark written `devil-ears` or `anti-halo` is kept as written.
- The reel maker's finishing (D-0070): a vehicle's row has **Coast Down… (click the slope)**; click a piece whose drawing has a slope, and the sled runs down it. The **Inspector** sets who rides, whether it comes to rest or is still going when the scene cuts away, and where it stops. Renaming a person or the slope piece updates the coast.
- In the reel maker, a sled (a vehicle drawn to stay put) has its own timeline row. Its **+** menu has **Coast Down…**, **Say…**, **Think…** and **Wait (Stand)**, and its waits carry no pose. Before, its row was a person's, offering walks and sits it can't do (D-0076).
- Removing a reel file from the Library now keeps any house stock drawing that a reel you've worked on still uses: a reel the reel maker opened or saved (the last 100), one in Open Recent, one opened in the player, or one open in a maker window. Staged can't see a reel it has never opened.
- Help: **Making a reel in Staged** gains **Finishing** (the coast, saving and sharing, a check before you share), and **Make your own reel** points to the reel maker as the way to start.
- A card's title, on a scene's card or the reel's opening, can be up to 160 characters (it was 60). The whole title is drawn in its own size, wrapped and centred. If the card is full, the title gets smaller, only as far as it must and never smaller than the card's lines, and the lines keep their size. Titles of 60 characters or fewer look exactly as before. `StageRender --check` gives a note for a card that still doesn't fit, which happens only in a frame much wider than it is tall (D-0064).
- A reel with no `catalogue` field draws from the drawings on this Mac: the house stock that comes with Staged, then the stock of the reel files you've added. Before, such a reel found no drawings in the app.
- Help: a page on making a reel in Staged (first steps).
- House reels can send a sled down a hill: `coast` runs a vehicle and its seated riders down a slope's line, speeding up, then coming to rest at the foot or still going when the scene cuts away (`ends: "cut"`). A drawing can carry its slope as a `slope` line; a reel can also write the line itself. `StageRender --check` reports what's wrong with a coast (D-0068).
- House stock for a home: six more people (Alex and Jo, Sam, Pip, Ada and Len), a cat, twenty pieces for a living room, kitchen, bedroom, bathroom and basement, and a house front with a garden fence. The house front's door is two drawings, shut and open, placed in its doorway. The Catalogue window lists them, and Help ▸ The Catalogue pictures them. House stock's reel gains eight scenes of them.
- House stock for Main Street and a farm: three more people (Ray, a shopkeeper; Meg, a farmer; and Ned, a cook), a horse, a cow, a sheep and a hen, ten pieces for a grocer's shop and a cafe, three shop fronts with a shared door, a church and a barn with their doors shut and open, a farm fence, a crop field, a haystack, a water trough and a farm cart, with its near shaft as a drawing of its own so a horse can stand between the shafts. The Catalogue window lists them, and Help ▸ The Catalogue pictures them and says where each door goes. House stock's reel gains six scenes of them.
- The house head can have grey hair and a scar, for older people: `"hair": "grey"` and `"scar": true` in a drawing's `house_head` or a scene's `head`. Grey replaces the hair and moustache only; hats stay black. The scar is a short line from the hairline down across the temple, on the side away from where the head looks. They are drawn as HouseStyle draws them, and every other head is unchanged (D-0066).
- The house head can be a principal's own head, drawn from shapes made in HouseStyle (`"top": "own"` with an `own` block), and any head can have a short or full beard (`"beard": "short"` or `"full"`), in the hair's colour. They are drawn as HouseStyle draws them, and `StageRender --check` reports a head whose shapes break the format's rules. Every other head is unchanged (D-0083).

### Changed
- Renaming a piece in the reel maker now also renames it wherever the scene names it: a sit's, a climb's or a start's `on`, a take's `what`, another piece's **Stands on** and the camera's fit, as well as a coast's `down`. Before, those kept the old name and the check reported them. An actor with the same name, and the same word in a line, stay as written (D-0076).
- Plan 9 now speaks the film's own lines. *Plan 9 from Outer Space* (version 10) takes its dialogue from the film itself, in place of a script read by OCR, and its lengths are recut: the trailer runs 1 min 18 s, the summary 9 min 6 s in 8 scenes, the abridged version 40 min 7 s and the full reel 1 h 7 min 58 s.
- Bridge cards in Plan 9 and Street Scene are one size. Each card between scenes in *Plan 9 from Outer Space* (version 11) and *Street Scene* (version 3) is now one title, drawn whole at one size, where a long one was a short title over smaller lines. The words, timings and lengths are the same.
- People no longer walk onto each other in Plan 9, Street Scene and Ethan Frome. A walk now stops short of anyone standing where it would end, and where there's no room the walker stays put. *Plan 9 from Outer Space* is version 12, *Street Scene* version 4 and *Ethan Frome* version 3. The walks are shorter, so some lengths are a little shorter too: Plan 9's summary runs 8 min 59 s, its abridged version 39 min 43 s and its full reel 1 h 7 min 30 s; Street Scene's abridged version 55 min 16 s and its full reel 2 h 44 min 44 s; Ethan Frome's trailer 1 min 44 s, its summary 8 min 18 s, its abridged version 54 min 50 s and its full reel 1 h 8 min 17 s.
- Docs: the reference in Help ▸ Make your own reel (and `docs/MAKING-A-REEL.md`) lists the fields of a person's `head`, and the language-model prompt says how to give an older person grey hair and a scar.
- Docs: Help ▸ Make your own reel (and `docs/MAKING-A-REEL.md`) lists all eight stock people with their sizes and variants, and the cat. Two new sections show a living room with Len, Pip and the cat, and how to put the house front in a street with its door shut or open. Limitations, the README and the language-model prompt now say house stock has eight people, and the prompt lists the new drawings.

### Fixed
- Help: **Making a reel** now describes `rights`, `marks`, `sign`, `head`, `coast` and `fly`, which its reference had been missing. A check in the gate fails if Help is ever out of date again.
- The player stops at the end of a reel. It holds the last frame, the time reads the reel's length and the button says Play, even when the window isn't being drawn. Before, it could go on saying it was playing after the reel was done. Play at the end starts the reel again from the beginning, as before (D-0071).
- A reel saved as a web page draws its words black, as the player does. They were dark plum on the page.
- Opening a reel or a reel pack while Staged isn't running, by double-clicking it in Finder, shows Staged's window with that reel again. Since the reel maker, Staged started but showed no window at all (D-0088).
- In **File ▸ Get More Reels…**, a reel that has just downloaded goes from **Checking…** straight to **Installed**. Its row briefly offered **Download** again first, and a click then started a second download.

### Known issues
- In the reel maker, a camera's `fit` list and `pad`, and cuts between shots, are still written in the reel's text. House reels have no way to pause someone who is sitting, so the timeline won't put a wait before a seated person's next action; lengthen the sit instead. `StageRender --check` on the command line doesn't find house stock for a reel with no `catalogue` field.
- Only house-style reels export: The Cabin on the Cliff, The Last Roll and The Window use the older format, and the menu item is greyed for them. A reel whose drawings carry a licence can't be exported or shared, and Staged quotes the licence.
- The page needs Safari 16.4, Chrome 80, Firefox 113 or later.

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
