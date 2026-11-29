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
Status: Implemented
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
Status: Implemented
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
Status: Implemented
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
