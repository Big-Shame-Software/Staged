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
