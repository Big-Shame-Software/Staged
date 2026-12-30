# Staged backlog

## [x] rel-identity: Identity settings are the BSS ones {area: Release, tags: release, status: done, closed: 2026-11-25}
1.1.1 (2026-12-28): bss-check --push --app clean on a clean clone of the release tree (17 of 17 ok).
1.1.0 (2026-12-26): bss-check --push --app clean on a clean clone of the release tree (identity patterns, home paths, bundle IDs, N©! line, Unlicense).
1.0.0 (2026-12-23): bss-check --push --app clean on a clean clone of the release tree (identity patterns, home paths, bundle IDs, N©! line, Unlicense).
Closed: bss-check.sh . clean (identity patterns, home paths, bundle IDs, N©! line, Unlicense).
Bundle IDs io.github.big-shame-software.<App>, empty DEVELOPMENT_TEAM, ad hoc signing, N©! copyright line, Unlicense LICENSE. Not copied from a private project.
Source: bss-release SKILL.md §A

## [task] rel-repo: Repo uses the bot identity and pre-push hook {area: Release, tags: release, status: done, closed: 2026-11-24}
Repo-local user.name, user.email, commit.gpgsign=false; bss-check.sh --install-hook done.
Closed: local git config shows the big-shame-bot noreply email, user.name Big Shame Software and commit.gpgsign=false; .git/hooks/pre-push exists. Sync 2026-11-24.
Source: bss-release SKILL.md §A

## [x] rel-sanitize: Source, fixtures, comments and sample data sanitized {area: Release, tags: release, status: done, closed: 2026-11-25}
1.1.1 (2026-12-28): bss-check clean on the release tree; no new art.
1.1.0 (2026-12-26): bss-check clean on the release tree; the new screenshots carry only IHDR, sRGB, pHYs, IDAT and IEND, and the save panel's folder name was kept out of them.
1.0.0 (2026-12-23): bss-check clean on the release tree: no identity strings or home paths in contents, names or binaries.
Closed: bss-check.sh . clean: no identity strings or home paths in contents, names or binaries.
No personal names, paths, real data or private notes (Spikes/, notes, PROJECT_STATUS). Sample data only.
Source: bss-release SKILL.md §B.2

## [x] rel-backlog: Backlog is clear for release {area: Release, tags: release, status: done, closed: 2026-11-28}
1.1.1 (2026-12-28): no blocker or major bug open; the same six minor bugs as 1.1.0 stay open.
1.1.0 (2026-12-26): no blocker or major bug open; bug-fallback-log-grows, bug-render-id-path, bug-birds-night, rm2-problem-piece-number, rm3-vehicle-start-check and sth-graze-turnover are minor and stay open.
1.0.0 (2026-12-23): no blocker or major bug open; bug-fallback-log-grows, bug-render-id-path and bug-birds-night are minor and stay open.
Closed: no blocker or major bug open (2026-11-28); bug-fallback-log-grows and bug-render-id-path are minor and stay open.
No open blocker or major bug; every UNVERIFIED item verified, failed, or open with a reason; no untracked or stale code markers; private backlog and .statusque are not in the repo.
Source: StatusQué docs/BACKLOG-FORMAT.md

## [x] rel-brand: Brand checklist passed {area: Release, tags: release, status: done, closed: 2026-11-25}
Closed: Owner checked the dark and tinted icon and the 16 pt icon (passed 2026-11-25).
Shelf confirmed and registered, icon, About window with the N©! line, empty states, bss-brand §12.
Source: bss-brand

## [x] rel-version: Version bumped and changelog written {area: Release, tags: release, status: done, closed: 2026-11-25}
1.1.1 (2026-12-28): CFBundleShortVersionString 1.1.1, CFBundleVersion 5 (project.yml and Info.plist); CHANGELOG [1.1.1] - 2026-12-28, no [Unreleased] left; barker lint finds nothing in the new lines (the 4 long-sentence nits are 1.1.0's).
1.1.0 (2026-12-26): CFBundleShortVersionString 1.1.0, CFBundleVersion 4 (project.yml and Info.plist); the web page's "Made with Staged" line follows (1.1); CHANGELOG [1.1.0] - 2026-12-26 "Home and Main Street", no [Unreleased] left; barker lint 4 long-sentence nits, all item lists.
1.0.0 (2026-12-23): CFBundleShortVersionString 1.0.0, CFBundleVersion 3 (project.yml and Info.plist); CHANGELOG [1.0.0] - 2026-12-23, no [Unreleased] left; barker-check 0 findings.
Closed: MARKETING_VERSION 1.0.0 in project.yml; CHANGELOG [1.0.0] dated; [Unreleased] empty.
MARKETING_VERSION and build number, CHANGELOG.md entry, no Unreleased section left behind.
Source: bss-version

## [x] rel-tests: Tests pass in Debug {area: Release, tags: release, status: done, closed: 2026-11-25}
1.1.1 (2026-12-28): scripts/gate.sh PASS: 786 passed, 0 failed; parity 744 of 744; examples; Debug build; web export; Help current.
1.1.0 (2026-12-26): scripts/gate.sh PASS: 693 passed, 0 failed; parity 744 of 744; examples; Debug build; web export; Help current. The gate now fails when no tests ran.
1.0.0 (2026-12-23): scripts/gate.sh PASS: 350 tests passed, 0 failed; parity 744 of 744; examples; Debug build succeeded.
Closed: 58 StageCore tests pass (swift test); Debug and Release builds succeed.
All unit tests green, no new warnings.
Source: bss-release SKILL.md §B.5

## [x] rel-build: Release build from a neutral path {area: Release, tags: release, status: done, closed: 2026-11-25}
1.1.1 (2026-12-28): scripts/release-build.sh --clean: BUILD SUCCEEDED, 1.1.1 (5), check-product PASS; its closing bss-check failed only on the worktree artifacts, and bss-check --push --app on a clean clone is clean.
1.1.0 (2026-12-26): scripts/release-build.sh --clean: BUILD SUCCEEDED, 1.1.0 (4), every built-app check passed; its closing bss-check failed only on the worktree artifacts, and bss-check --push --app on a clean clone is clean.
1.0.0 (2026-12-23): scripts/release-build.sh --clean: BUILD SUCCEEDED and every built-app check passed. Its closing bss-check failed only on worktree artifacts (the .git pointer file, an ignored .claude/.DS_Store); bss-check --push --app on a clean clone of the same tree is clean.
Closed: scripts/release-build.sh --clean exit 0 on 2026-11-25 (Release, Staged.app bundle check passed).
Built under /Users/Shared/bss-release, ad hoc signed, coverage off; bss-check.sh --app on the .app is clean (no username in the binary).
Source: bss-release SKILL.md §B.5

## [x] rel-screens: Screenshots taken with shot.sh {area: Release, tags: release, status: done, closed: 2026-11-28}
1.1.0 (2026-12-26): library.png retaken; reel-maker.png, export-video.png and export-video-options.png added. Window only, from the Debug build's launch arguments with an empty test library, converted to sRGB, metadata chunks removed; Staged's settings were exported before and imported after, and compare identical.
1.0.0 (2026-12-23): docs/screenshots/library.png, lengths.png, street-scene-marked.png and catalogue.png: window only, from the Debug build with its screenshot launch arguments and an empty test library, converted to sRGB, metadata chunks removed. shot.sh itself can't drive Staged (it builds Release, where those arguments are off); its window-id and screencapture steps were used. main-window.png (0.1.0) removed.
Closed: docs/screenshots/main-window.png retaken with shot.sh: window only, bundled reels, colour profile stripped.
Window only, sample data, ICC profile stripped from all art.
Source: bss-release SKILL.md §B.6

## [x] rel-readme: README written in the standard order {area: Release, tags: release, status: done, closed: 2026-11-25}
1.1.0 (2026-12-26): README describes 1.1 (reel maker, reading speed, video, Get More Reels) with the new screenshots; barker lint 0 findings. Help restamped for 1.1.0.
1.0.0 (2026-12-23): README describes 1.0 (chunk 8) with the four new screenshots; barker-check 0 findings.
Closed: barker-check on README.md: 0 findings (2026-11-25).
Source only, requirements, what it doesn't do yet, how to help (issues only), credits and AI disclosure, versioning line, N©! footer. No invented facts; no [TODO: confirm] left.
Source: bss-release SKILL.md §B.7

## [x] rel-commit: One bot commit in UTC {area: Release, tags: release, status: done, closed: 2026-11-29}
1.1.1 (2026-12-29): one commit, "Release 1.1.1", by the bot, +0000.
1.1.0 (2026-12-27): one commit, "Release 1.1.0", by the bot, +0000.
1.0.0 (2026-12-23): one commit, "Release 1.0.0", by the bot, +0000.
Closed: one commit, "Staged 1.0.0", by the bot, +0000 (2026-11-29).
TZ=UTC git commit. Lightweight tag vX.Y.Z only.
Source: bss-release SKILL.md §B.8

## [x] rel-gate: bss-check.sh --push is clean {area: Release, tags: release, status: done, closed: 2026-11-25}
1.1.1 (2026-12-28): bss-check --push --app clean on a clean clone of the release tree (17 of 17 ok); in the worktree it fails only on worktree artifacts.
1.1.0 (2026-12-26): bss-check --push --app clean on a clean clone of the release tree (17 of 17 ok); in the worktree it fails only on worktree artifacts.
1.0.0 (2026-12-23): bss-check --push --app clean on a clean clone of the release tree; in the worktree it fails only on worktree artifacts.
Closed: bss-check.sh . --push clean; only warning: no origin remote yet (2026-11-25).
The identity gate passes with no findings (source, settings, git, built app).
Source: bss-release SKILL.md §B.9

## [x] rel-push: Owner approved the push; gh user is big-shame-bot {area: Release, tags: release, lane: then, status: done, closed: 2026-12-23}
1.1.1 (2026-12-29): pushed with the owner's yes ("Yes, all four steps"), tag v1.1.1, after the owner passed the five walkthrough checks ("All five pass"). The push also carries GL1 (bc7aa0d), on the owner's same yes.
1.1.0 (2026-12-27): pushed with the owner's yes ("commit, push, tag v1.1.0, make the GitHub release…"), tag v1.1.0. The owner chose to release with the manual checks of sections 5 and 6 unticked; the gate, the 16 release checks and the clean-clone bss-check had passed.
Closed: 1.0.0 was pushed with the owner's yes in chunk 9 (7cd379a, tag v1.0.0); closed in HT1's first commit as its brief asks.
Public action: ask first.
Source: bss-release SKILL.md §B.10

## [task] rel-a11y-inspector: Accessibility Inspector pass (owner, once) {area: Release, tags: 2.0, lane: next}
Moved to 2.0 as accessibility-2.0 (owner, 2026-11-25). Not a 1.0 release item.
Owner checks with Accessibility Inspector: sidebar rows ("Scene 3, The boot dinner"), Play/Pause, Previous/Next scene, Speed 0.5×/1×/2×/4×, Scrub with its value, the picture's scene name, Shot. In-process accessibility queries cannot see SwiftUI's controls, so this is the check.
Source: owner's answer

## [x] rel-drag-check: Owner drags a file onto the window and onto the Dock icon, once {area: Release, tags: release, status: done, closed: 2026-11-25}
Closed: Owner: drag onto the window and the Dock icon passed (2026-11-25).
Drop onto the window opens the file in the Opened list; drop onto the Dock icon does the same. The self-test covers the window's drop handler; the real pointer drag is for the owner.
Source: owner's review

## [x] rel-org: Org profile updated if the app list changed {area: Release, tags: release, lane: then, status: done, closed: 2026-12-23}
1.1.0 (2026-12-27): Staged's row updated for the reel maker and *Ethan Frome* to download, with the owner's yes.
Closed: the org profile was updated in chunk 9 for 1.0.0; closed in HT1's first commit as its brief asks.
BigShame/org-profile, gated too.
Source: bss-release SKILL.md §B.11

## [x] rel-signing: Release signing: none (closed: won't do, owner) {area: Release, tags: release}
The app is not sandboxed and is ad hoc signed today. Closed by the owner (2026-11-23): the app is released as code people compile. No hardened runtime, no notarization, no Developer ID. Builders choose the option that signs for their own Mac.
Source: owner's review

## [x] rel-temp-dep: Replace the temporary engine dependency with StageCore {area: Release, tags: release} (closed 2026-11-17)
Phase 1 depended on an engine package outside this repo, by a local path. That was temporary.
Closed: the app depends on the StageCore package in this repo, and nothing outside it.

## [x] rel-release-script: Only scripts/release-build.sh makes shippable builds {area: Release, tags: release, status: done, closed: 2026-11-25}
Closed: Every shippable build made by scripts/release-build.sh (2026-11-25).
A shippable build comes only from `scripts/release-build.sh` (Release, under /Users/Shared/bss-release, the prefix maps for the home folder and the repo, coverage off, ends with bss-check --app). Debug builds keep source paths and must never be shipped. Run the script from clean before each release.
Source: bss-release SKILL.md §B.5

## [task] rel-minimum-27: Minimum macOS is 27.0 {area: Release, tags: release, status: done, closed: 2026-11-24}
Raised from 13.0 on the owner's answer. Set in project.yml (deploymentTarget and LSMinimumSystemVersion) and StageCore's Package.swift. Needed because the Gadgets feedback package requires macOS 27. Before any release, check the Help limitations page says 27.
Closed: project.yml (deploymentTarget, LSMinimumSystemVersion) and StageCore/Package.swift say 27.0, and docs/help/limitations.md says macOS 27 or later. Sync 2026-11-24.
Source: owner's review

## [x] rel-icon-appearances: Dark and tinted icon variants are not assigned {area: Release, tags: release, status: done, closed: 2026-11-25}
Closed: Owner: dark and tinted icon passed (2026-11-25).
The AppIcon catalogue has dark and tinted images, but Xcode reports them as unassigned (20 children) and uses only the light set. Fix with the macOS icon workflow (Icon Composer) or the current catalogue rules, then check light, dark and tinted in Finder and the Dock.
Source: icon work, phase 6b

## [x] rel-icon-16: The 16 pt icon is only a blob {area: Release, tags: release, status: done, closed: 2026-11-25}
Closed: Owner: 16 pt icon check passed (2026-11-25); the known limit stays in the CHANGELOG.
The curtain, valance and spotlight are lost at 16 pt. Accepted for now; simplify the 16 pt art if the owner asks.
Source: icon work, phase 6b

## [task] rel-vendor-gadgets: Vendor Gadgets into Packages/Gadgets before the repo goes public {area: Release, tags: release, status: done, closed: 2026-11-23}
The app links Gadgets by path (`../Gadgets`) while it is private. A public repo cannot point outside itself, so vendor the package into `Packages/Gadgets` with a `GADGETS-VERSION` fingerprint, as the feedback-menus skill describes, before the repo goes public.
Closed: commit 4d14fbb vendored it; project.yml points at Packages/Gadgets, which has a GADGETS-VERSION file (fingerprint ee6103c42ed1). Sync 2026-11-24.
Source: owner's review

## [x] rel-owner-checks: Accessibility, drag and icon owner checks done (Manual Checks) {area: Release, tags: release, status: done, closed: 2026-11-25}
Closed: Owner checks passed (docs/manual-checks.md); accessibility moved to 2.0.
The owner works through the Manual Checks list (`docs/manual-checks.md`): the spoken labels, drag onto the window and the Dock, and the About and Help read-through. Also check the icon's dark and tinted appearance in Finder and the Dock, which could not be switched from here.
Source: owner's review

## [task] cast-hijab: A hijab as a headwear value {area: Cast, tags: cast, later, lane: parked}
Owner idea (2026-11-24, round 7): a hijab as a headwear value, based on the round-7 bib in the hair ink. Not for 1.0. The owner decides later whether it becomes a trait.
Source: owner's note on the full-beard study, 2026-11-24

## [x] rel-owner-check-guide: Owner follows "Make your own reel" from scratch, once {area: Release, tags: release, opened: 2026-11-23, status: done, closed: 2026-11-25}
Closed: Owner: Make your own reel from scratch passed (2026-11-25).
Manual Checks section 4: make a one-scene reel from the guide alone, run `StageRender --check`, open it in Staged. Note every unclear or wrong step. Record the result in Help ▸ Manual Checks.
Source: docs/manual-checks.md § 4

## [x] rel-owner-check-cast: Owner checks that a cast block draws the person it describes, once {area: Release, tags: release, opened: 2026-11-24, status: done, closed: 2026-11-25}
Closed: Owner: cast block draws the person it describes, passed (2026-11-25).
Manual Checks section 4: a `cast` block with a build, skin tone, hair style and clothing, in a reel with `"format": "staging/1.1"`. The check ends `ok:` and the person on screen has those traits.
Source: docs/manual-checks.md § 4

## [x] warn-printshop: Compiler warning in StageCore Printshop.swift {area: Engine, effort: S, opened: 2026-11-24, status: done, closed: 2026-11-28}
Closed: a clean Release build shows no warning in Printshop.swift (2026-11-28).
`variable 'pattern' was never mutated; consider changing to 'let'` at StageCore/Sources/StageCore/Printshop.swift:180. The Debug build also shows two warnings in the vendored Gadgets package (ManualChecksWindow.swift:137 and :239), which belong to Gadgets, not here. The release item rel-tests asks for no new warnings.
Source: xcodebuild -scheme Staged build, 2026-11-24

## [x] test-scheme: The Staged scheme has no test action {area: Engine, effort: S, opened: 2026-11-24, status: done, closed: 2026-11-28}
Closed: `swift test` in StageCore/ is the documented command (README, Tests).
`xcodebuild -scheme Staged test` stops with "Scheme Staged is not currently configured for the test action". The 8 unit tests live in StageCore and run with `swift test` in StageCore/. The app target has no tests of its own; the self-test is a launch flag. Decide whether the scheme should run StageCore's tests, so rel-tests has one command.
Open: add StageCore's tests to the Staged scheme, or document `swift test` as the command.
Source: xcodebuild output, 2026-11-24; project.yml

## [x] readme-current: README does not mention the second reel or the guide {area: Docs, effort: S, opened: 2026-11-24, status: done, closed: 2026-11-28}
Closed: README lists the three reels, the Make your own reel guide and cast blocks.
README says "It has one bundled reel", but Resources and Examples now hold The Last Roll too, and the guide "Make your own reel" and cast blocks (format staging/1.1) are not mentioned. Update when 1.1 is cut, and recheck with barker-check.
Source: README.md § What it doesn't do yet; CHANGELOG.md [Unreleased]

## [idea] export-ios-live-wallpaper: Export a scene as an animated iOS lock-screen wallpaper {area: Export, tags: later, opened: 2026-11-25}
Likely route: export a Live Photo pair (a still HEIC and a short MOV sharing one asset identifier). The owner AirDrops it or adds it to Photos, then sets it as the wallpaper on the iPhone. A Mac app can't set an iPhone's wallpaper.
Unverified: the clip length, the size and the metadata iOS 27 needs for the motion to play on the lock screen. Third-party converters say a plain Live Photo doesn't always work as a wallpaper. Needs a test on a real iPhone before any work is planned.
Needs a movie export first (Staged has none yet). Also consider a Mac screen saver from the same export.
Public copy: do not promise this feature.
Source: owner idea, 2026-11-25

## [idea] phase5-come-out: Let an actor come out of a house, and end the window silhouette {area: Engine, tags: later, opened: 2026-11-25}
Phase 5 lets actors go in (enter with into) and keeps them inside for the rest of the reel, so their silhouettes stay in the lit window. Coming out needs an exit action (enter with out, or a walk from the door), and a rule that removes the silhouette when they come out.
Source: the 1.0 features plan, Phase 5 (coming out is in scope only if small; it is not, so it is here).

## [task] accessibility-2.0: Check the spoken labels in Accessibility Inspector {area: Accessibility, tags: 2.0, opened: 2026-11-25}
The 1.0 manual check (Accessibility Inspector reads each control: the scene rows, Play and Pause, Speed, the scrub bar, the scene name, Shot) is deferred to 2.0 by the owner. Source: docs/manual-checks.md, removed 2026-11-25.

## [task] warn-person-dead: Compiler warning for dead seated code in Person.swift {area: Engine, effort: S, opened: 2026-11-28}
`will never be executed` at StageCore/Sources/StageCore/Person.swift:64, left from when sitting was dropped (`seated` is always false).
Source: scripts/release-build.sh --clean log, 2026-11-28

## [x] bug-space-typing: Space is taken from text fields in the app's other windows {area: App, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: fixed in code; the owner's check in docs/manual-checks.md passed (2026-11-28).
The local key monitor consumes an unmodified Space in every Staged window and toggles playback, so a space typed in Report a Problem or Suggest an Idea is likely lost. Read in code; not yet tried in the app.
Source: Sources/StagedApp.swift (StagedApp.init)

## [x] bug-listed-file-silent: A listed reel that no longer reads fails with no message {area: App, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: fixed in code; the owner's check in docs/manual-checks.md passed (2026-11-28).
Opening a file already in the list, or choosing it, sets an error that is only shown when there is no frame. The list also keeps the old title after an edit. Read in code.
Source: Sources/StagedApp.swift (openFile, open)

## [x] bug-relaunch-example: Relaunch reopens the wrong example {area: App, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: fixed in code; the owner's check in docs/manual-checks.md passed (2026-11-28).
Any example is saved as "example" and the first by title is restored, so quitting on The Window reopens The Last Roll at The Window's time. Read in code.
Source: Sources/StagedApp.swift (persistPosition, init)

## [x] bug-crash-bad-reel: Some badly formed reels crash the app {area: Engine, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: the loader refuses a place that is not a block of fields and reports a short pivot; an enormous flock or tiny interval is limited. BadReelTests.
A `places` entry that is a string raises an uncaught exception, a gag `pivot` with one number traps, and an enormous bird `count` stalls the check. Reproduced with StageRender --check (exit 134 and 133).
Source: StageCore/Sources/StageCore/StagePlay.swift (load)

## [x] bug-cast-poses: Cast people have no action poses {area: Cast, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: poses chosen and the changed pictures approved by the owner (2026-11-28). CastPoseTests.
A person made from a cast block draws eat, use and stand identically (reproduced: identical pictures). Only walk and run move the legs. The Last Roll and The Window use cast people.
Source: StageCore/Sources/StageCore/Cast.swift (CastDraw.marks)

## [x] bug-plot-places: The plot feature works only in pass and claim places {area: Engine, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: --check reports a plot outside a pass or claim place, and the guide and reference say which places take a house. BadReelTests.
An outdoor cabin or hall place with `plot` gets no house, and --check says ok with a fallback. The guide and reference say any outdoor place. Reproduced with StageRender.
Source: StageCore/Sources/StageCore/StageKit.swift (outdoors, exterior)

## [x] bug-arrival-next-only: An actor starts at the door only in the very next scene {area: Engine, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: the guide and reference now say the very next scene.
The guide and reference say the next scene at that interior; the code looks only at the scene immediately after. Read in code.
Source: StageCore/Sources/StageCore/StageSeat.swift (arrivals)

## [x] bug-help-title: Staged Help keeps the Credits title {area: App, opened: 2026-11-28, status: done, closed: 2026-11-28}
Closed: fixed in code; the owner's check in docs/manual-checks.md passed (2026-11-28).
After Help ▸ Credits, Staged Help may keep the title "Staged Credits". Reported from a code read; not checked.
Source: Sources/AboutAndHelp.swift

## [bug] bug-fallback-log-grows: The fallback log grows during playback {area: Engine, opened: 2026-11-28}
Some fallbacks are logged on every drawn frame, and the log is cleared only when a reel is opened, so a long play of a reel with a bad anchor or an interior keeps using more memory. Read in code.
Source: StageCore/Sources/StageCore/StageKit.swift, StagePlay.swift (point)

## [bug] bug-render-id-path: StageRender writes outside its output folder for an odd scene id {area: Tool, opened: 2026-11-28}
The still's file name is the scene id, so an id containing "../" writes elsewhere. The app is not affected. Read in code.
Source: StageCore/Sources/StageRender/main.swift

## [bug] bug-birds-night: Gulls are hard to see in a night sky {area: Art, opened: 2026-11-28}
The flock is drawn in a dark ink, so on the night sky it nearly disappears. The guide says so for now. Seen in rendered night scenes.
Source: StageCore/Sources/StageCore/StageExtras.swift


## [idea] recipe-depth-shorthand: A depth word (back, body, front) as shorthand for a recipe shape's layer and sort {area: Engine, tags: recipes, opened: 2026-12-05}
Recipe shapes give their draw order with exact `layer` and `sort` numbers (D-0025). A friendlier `depth` word could stand for common settings. The owner asked for it to be decided by chunk 8 (docs), not in chunk 3.
Source: owner's answer on D-0025, 2026-12-05

## [task] check-recipe-problems: `--check` does not report recipe problems {area: Tool, tags: recipes, opened: 2026-12-20}
`StageRender --check` lists a reel's problems and fallbacks, but not problems in starter recipes (D-0025), so a reel that carries its own recipes would pass with a bad one. Carried from chunk 2's review; chunk 3, which was to settle it, is superseded. Not settled by the house-style work: house reels draw with HouseRecipe, while the starter recipe engine (`Recipe.swift`, `Recipes/starter/`) still draws the 0.1.0 pieces.
Source: HouseStyle staged/TRACKER.md, "Carried into later chunks" (chunk 2 review)

## [task] recipe-review-suspicions: Unconfirmed reviewer suspicions in the starter recipe engine {area: Engine, tags: recipes, opened: 2026-12-20}
From chunk 2's review, none confirmed: horizon numbers baked into `stove` and `room-window` (fine while `horizon` is a constant); the ink-name table needs a test that it covers every ink; `when: {open: true}` may never match; a recipe trait named `time` or `open` may override the scene's; trait defaults are not validated; `Recipe.size` is read at the default height; recipes are parsed per frame. Each needs a test or a reading before it is fixed or closed. Not settled by the house-style work (house reels use HouseRecipe).
Source: HouseStyle staged/TRACKER.md, "Carried into later chunks" (chunk 2 review)

## [task] house-carry-put: House reels play `carry` and `put` (FORMAT-2 §4.4) {area: Engine, tags: house, motion, opened: 2026-12-20}
M1 plays take and give (D-0040). `carry` (walk to `to` holding the prop; a large prop in both arms) and `put` (set it down at `to`, where it stays) are not played yet; `--check` should also report a carry with nothing in the hand.
Source: M1-BRIEF.md (out of scope, "write them in BACKLOG.md")

## [task] house-seat-point: Seats from a `seat` point in the recipe {area: Engine, tags: house, motion, opened: 2026-12-20}
A sitter goes on the seat piece's ground line, and any interiors drawing (or a prop that isn't cast, settings or animals) counts as a seat (D-0040). That is a stand-in. When HouseStyle adds a `seat` point to `house-recipe/1` (asked for in M1's hand-back), seat height and "is this a seat" should come from it.
Source: M1, PM's ruling on seats (2026-12-20)

## [idea] house-ground-sit: A seated-on-the-ground pose {area: Engine, tags: house, motion, opened: 2026-12-20}
A sit with no `on`, or `on: "ground"`, uses the chair `sit` pose where the actor stands, so it sits on thin air. The owner accepted that for now (deck `m1-motion-2026-12-20`). FORMAT-2 §4.1 plans drawn poses for seated on the ground, side and front, each approved in Lightbox.
Source: M1 clips deck, question sit-nothing

## [task] house-held-prop-scale: A held prop is drawn at the actor's scale {area: Engine, tags: house, motion, opened: 2026-12-20}
HouseScene draws `holds` at the actor's scale, so a piece placed at another scale changes size when picked up. `--check` notes it (D-0040). A `scale` in `holds` (HouseScene and HouseRig) would keep its size.
Source: M1 clips deck, question take (owner: "changes size")

## [task] house-taken-piece-reuse: A picked-up piece still counts as a seat, and as furniture to walk through {area: Engine, tags: house, motion, opened: 2026-12-20}
A piece hidden by a take can still be named by a later sit `on`, and a later walk through its old place is still noted as a crossing. A piece someone is sitting on can be taken. Edge cases, no crash (M1 review).
Source: M1 independent review (LOW-5), implementer's note

## [x] walk-foot-creep: The planted foot creeps forward in the matched walk {area: Engine, tags: house, motion, status: done, opened: 2026-12-20, closed: 2026-12-22}
Measured in M1: during a stance the lower foot never slides back but moves forward by up to twice the body's step, stopping dead once per stride (D-0026's matched law). The owner accepted the walk clip as it is (deck `m1-motion-2026-12-20`). For M2, which takes on the accepted motion clips.
Source: M1, HouseMotionTests feet test
Closed: M2 (D-0054): the planted foot holds within 1.24 world units over a stance (HouseWalkTests).

## [x] house-climb-pan: Climbing and camera moves in house reels {area: Format, tags: house, motion, status: done, opened: 2026-12-22, closed: 2026-12-22}
HouseStyle's accepted clips climb a ladder and pan the camera (D-0071). FORMAT-2 has no climb verb and says shots are hard cuts with no pans, so M2 didn't build them. The owner approved M2's proposal (a `climb` verb with `on` and `to`, the climber staying on the ladder at the top; a `pan` shot with `at` and `seconds`): FORMAT-2 §14, built in chunk M5.
Closed: built in M5 (D-0056): `climb` and `shots` pans in house reels, matching motion.py frame for frame (HouseClimbTests); `--check` problems and notes.
Source: M2 brief, deliverable 3; the PM, 2026-12-22 (owner's approval)

## [idea] house-shot-control: The Shot control has no house meaning beyond holding pans {area: Player, tags: house, camera, opened: 2026-12-22}
In a house reel, Wide, Middle and Close all draw the scene's own camera; since M5 any of them also holds the camera still through a scene's pans (D-0056), which is what "the Shot control still overrides a pan" (FORMAT-2 §14.2) could mean without a new look. Giving the three shots their own framing in house reels (for example Wide as the whole scene with no camera, Close as a tighter `fit`) is a look decision for the owner.
Source: M5, D-0056

## [idea] house-ladder-mark: A ladder is any drawing with three crossbars {area: Format, tags: house, motion, opened: 2026-12-22}
FORMAT-2 §14.1 finds rungs as motion.py's `ladder_rungs` does: crossbars wider than twice their height and than half the drawing. Many drawings pass that: Street Scene's brick tenement has 11, the stock ash can 7, a fireplace or a rough table 3. So a `climb` on a building, a can or a table plays without a problem. A `ladder` kind or a `rung` part in house-recipe/1 (HouseStyle) would let `--check` tell a ladder from a building.
Source: M5 (a count over every drawing in `Tests/house/catalogue`)

## [task] house-head-strip-aa: Find why large house heads miss their strips by edge pixels {area: Engine, tags: house, tests, opened: 2026-12-22}
HouseGoldenTests allows four strips past D-0029's 0.5% by name (D-0055): Street Scene's Willie Maurrant (measured 0.81%, allowed 0.85%), Abraham Kaplan (0.61%, allowed 0.65%), house stock's Pip, a small child at rig ×0.66 (0.67%, allowed 0.70%; added in St-G on the PM's ruling, 2026-12-23), and its Ray the shopkeeper (0.50%, allowed 0.55%; added in St-H on the PM's ruling, 2026-12-24). The differing pixels are anti-aliasing along the house head's outline and brows, where the head is drawn large in its panel; the heads match by eye. The next worst are Vincent Jones (0.41%) and Plan 9's Officer Kelton (0.38%). Find the sub-pixel cause in the house head's pen strokes against HouseStyle's `front_head.py`, then remove the allowances.
Source: M3 (St-D re-copy), the PM's decision, 2026-12-22

## [x] house-fly: Flying vehicles in house reels (Plan 9's saucers) {area: Format, tags: house, motion, vehicles, status: done, opened: 2026-12-22, closed: 2026-12-22}
FORMAT-2 had no flying word, so M3 didn't build one. The owner approved M3's proposal as FORMAT-2 §15.2: `fly` with `to` anywhere in the picture (or off-left, off-right, off-top), eased, tilting into its travel and hovering while it waits; `land` ends on the ground with the drawing's `LANDED` variant. Only for `moves_by: "fly"`. Chunk M6.
Closed: built in M6 (D-0057): `fly` and `land` in house reels, riders only when landed, `--check` problems and a note (HouseFlyTests); the owner accepted the deck `m6-fly-2026-12-22`.
Source: M3 brief, deliverable 2; the PM, 2026-12-22 (owner: "Later chunk")

## [idea] house-fly-spots: A fly's `to` naming a spot {area: Format, tags: house, vehicles, opened: 2026-12-22}
FORMAT-2 §15.2 lets a fly's `to` be a spot (`field.landing`), but no house-recipe/1 drawing has spots and house reels resolve none, so M6 reports one and leaves the action out (D-0057). Needs spots in house recipes (HouseStyle) first, then the same resolution for walks and flies.
Source: M6 (D-0057)

## [idea] house-fly-variant: A landed flier keeps its own variant too {area: Engine, tags: house, vehicles, opened: 2026-12-22}
A scene item draws one variant, so a landed saucer shows `LANDED` in place of any variant the scene gave it (a glowing saucer stops glowing when it lands; D-0057). Letting an item draw two variants would keep both.
Source: M6 (D-0057, Consequences)

## [question] house-fly-sleigh: Should the Snow Queen's white sleigh fly? {area: Catalogue, tags: house, vehicles, opened: 2026-12-22}
Only Plan 9's saucer has `moves_by: "fly"`. The Snow Queen's white sleigh (`snow-queen/settings/white-sleigh`, `moves_by: still`) flies in the story. HouseStyle sets `moves_by`; Staged changes nothing.
Source: M6 brief, deliverable 4

## [idea] house-vehicle-door: A vehicle's door opens as people get in and out {area: Engine, tags: house, vehicles, opened: 2026-12-22}
FORMAT-2 §4.5 says a door on the near side opens. M3 doesn't draw one: people appear and go at the door point, just behind the vehicle (D-0055). A drawing could carry an `OPEN` variant step (the variant machinery already draws one), shown for the door seconds of a board or an alight.
Source: M3 (D-0055, Consequences)

## [idea] house-vehicle-aliases: Other words for the vehicle verbs {area: Format, tags: house, vehicles, opened: 2026-12-22}
FORMAT-2 §4.7 gives each 1.0 verb a short list of words that mean it. M3 reads `drive`, `stop`, `park`, `board` and `alight` only as written, because by typo `park` reads as `walk` and `drive` as `give`. Aliases such as `get in`, `get out` and `pull up` need the owner's word list, and the verbs must stay out of the typo search.
Source: M3 (D-0055)

## [x] house-vehicle-stock-blocks: Re-copy HouseStyle's export once its stock cars have the vehicle block {area: Engine, tags: house, vehicles, opened: 2026-12-22, status: done, closed: 2026-12-22}
HouseStyle's chunk 5 round 2 adds the §15.1 `vehicle` block to the stock vehicles and the 1920s taxi. Until Staged re-copies its export, people inside a stock car are hidden (with a note), and the guide and the LLM prompt say so. After the re-copy: drop those two sentences, and point M3's window tests at a real car if one fits, keeping `Tests/house/m3-catalogue/` only if it still tests something the export doesn't.
Source: M3 (the PM's answer, 2026-12-22)
Closed in M3 (St-D folded in): the re-copy brings the blocks on the saloon, the sports car and the taxi; the guide and the LLM prompt now say heads show. The window tests keep their fixture, which also covers a car drawn facing left.

## [task] rig-arm-under-coat: A near arm drawn under the body garment {area: Engine, tags: house, rig, opened: 2026-12-20}
In drawings whose `arm-near` comes in an earlier step than `garment-body` (Tai, Jim Hawkins and others), a raised arm passes under the coat. The rig keeps HouseStyle's draw order (BACK_FIRST, D-0086), so existing frames have it too. The owner saw it in M1's ease clip; the PM made it chunk R1, for HouseStyle and Staged together, with re-baselined frames.
Source: M1 clips deck, question ease (owner: "the arm moves under the cloak not over"); TRACKER chunk R1

## [idea] house-animal-pose-ease: Animal poses ease too {area: Engine, tags: house, motion, opened: 2026-12-20}
People's poses ease over 0.4 s (D-0040); animals change at once, since `HouseAnimalPose` has no blend.
Source: M1 design

## [x] pack-saved-reel-uses: Tell the pack store which stock drawings saved reels use {area: Engine, tags: packs, status: done, closed: 2026-12-24}
`PackStore.remove` keeps a stock drawing a saved reel uses only if its caller passes it in `savedReelUses`. The CLI passes none, as there is no reel maker yet. When the reel maker (chunk 6) saves reels, the app must collect their uses and pass them, or removing a pack could drop a drawing a saved reel needs.
Source: P2 (D-0043)
Closed: built in RM5b (D-0070): the Library passes the uses of the reels the maker opened or saved (last 100), Open Recent, the player's opened reels and open maker drafts; a reel Staged never opened isn't seen.

## [task] pack-needs-version: Compare a pack's `needs` with Staged's version {area: Engine, tags: packs, opened: 2026-12-20}
`ReelPack.check` reads `needs` for its form only. The app should refuse, or mark, a pack that needs a newer Staged (G1). G1 doesn't yet: the shelf lists such a pack like any other.
Source: P2 (D-0043)

## [task] pack-player-resolve: The player resolves a pack reel's drawings through the store {area: Engine, tags: packs, opened: 2026-12-20}
`PackStore.resolve` follows §13.3 (the pack's own catalogue, then `Catalogue/`), but the player still reads a reel's `catalogue` folder alone. Checked packs hold every drawing, so nothing differs today; wire the player to the store when G1 plays installed packs, and when owner-made reels use `Catalogue/`. G1 plays installed packs through each reel's own `catalogue/` (every drawing is in the pack), so this is still open.
Source: P2 (D-0043)

## [idea] catalogue-house-examples: The house examples in the Catalogue {area: App, tags: catalogue, opened: 2026-12-20}
The bundled catalogue has 15 house examples (`recipes/examples/`: 3 vehicles, 3 buildings, 2 people, 7 animals). G3 leaves them out of the Catalogue: two are people, and D-0105 rules out stock figures of people, so they aren't things to make with as they stand. The vehicles, buildings and animals among them could join House stock later, on the owner's say.
Source: G3 (D-0044), PM ruling 2026-12-20

## [task] catalogue-bundled-pack-titles: Bundled packs' titles in the Catalogue {area: App, tags: catalogue, packs, opened: 2026-12-20}
`PackStore.stockByPack(root:)` takes a pack's title from `Packs/<id>/pack.json`; a bundled pack (P3) is read in place, so its From reels group would show its id. Give the window the bundled packs' titles when P3 bundles Plan 9.
Source: G3 (D-0044)

## [task] catalogue-ui-tests: The Catalogue window's own behaviour has no UI test {area: App, tags: catalogue, tests, opened: 2026-12-20}
The data source is tested; the window's selection across search, the thumbnail cancellation and the inspector's late results were fixed from review and looked at in screenshots only.
Source: G3 review (D-0044)


## [task] library-ui-tests: The library's app-side behaviour has no automated test {area: App, tags: library, tests, opened: 2026-12-20}
`ReelShelf` is tested in StageCore. The app side is checked by hand and by a scripted Debug run only: `Player.setAdded` ordering, `play(item)`, `openAnyFile` routing, removing the reel that is open, and the cover queue's cancellation.
Source: G1 review (D-0045)

## [task] library-cover-cache-prune: Prune the library's cover cache {area: App, tags: library, memory, opened: 2026-12-20}
Bundled covers are kept in Caches under the reel's SHA-256 and the app's build number, and old files are never removed (macOS may purge Caches). A dev build that changes drawing code without a new build number shows old covers. Key on an engine version stamp and prune files no reel uses.
Source: G1 review (D-0045)

## [task] library-first-add-slow: The first reel added after a new build took 8 to 10 seconds {area: App, tags: library, packs, opened: 2026-12-20}
In the Debug app, the first `PackStore.install` of Plan 9's fixture after a fresh build took 8.2 s (once longer than 10 s); later adds took 0.1 s. The window shows "Adding…" meanwhile. Not explained; measure where the time goes (copy, check, the reel checks' first draw).
Source: G1 (D-0045)

## [idea] library-coverless-pack: An added pack with no cover is drawn on the main thread {area: App, tags: library, opened: 2026-12-20}
A pack's `cover.png` is checked at install, so every added pack has one today. If a pack ever lacks it, its first scene is drawn on the main thread like a bundled reel's (cached afterwards).
Source: G1 review (D-0045)

## [task] lengths-ui-tests: The length choice's app side has no automated test {area: App, tags: library, tests, opened: 2026-12-21}
`ReelShelf` and `LengthMemory` are tested in StageCore. The sheet (Return, Escape, double-click, the arrow keys), `Player.play(item, length)`, the restore of a non-first length at launch, and `setAdded` while a non-first length is open were checked by a scripted Debug run and by reading only. Belongs with `library-ui-tests`.
Source: G2 (D-0046)

## [task] lengths-player-list: The player's reel list shows only an added reel's first length {area: App, tags: library, opened: 2026-12-21}
A pack's other lengths open from the shelf but have no row in the player's own list, so no row is selected while one plays. Decide whether the list should show each length, or only the reel.
Source: G2 (D-0046)

## [task] player-render-queue: Draw house frames off the main thread, to lift the player's 2560 px cap {area: App, tags: player, performance, opened: 2026-12-21}
The player draws each frame on the main thread at 12 frames a second, and `StageRunner`'s state isn't thread-safe, so D-0047 caps house frames at 2560 px. Measured with StageRender on Plan 9, including PNG encoding: about 13 ms a frame at 1280 px, 35 ms at 2600, 60 ms at 3600; the budget is 83 ms. A serial render queue that owns the engine (opening, titles and frames all through it) could draw ahead of the clock and lift the cap on large Retina windows. Needs its own review: it changes the player's drawing path.
Source: G2 (D-0047), the PM's choice of B

## [idea] starter-hidden-older-copy: An older added copy of a bundled pack stays in the store unseen {area: App, tags: library, opened: 2026-12-21}
If someone added Plan 9 version 1 from a file before the app bundled version 2, the shelf shows the bundled copy and the store's older copy is never listed, so it can't be removed from the window. It costs disk space only. The store could drop an installed pack that a bundled one covers.
Source: P3 (D-0048)

## [idea] starter-house-saved-reel: A saved last reel that was a house reel opens the bundled reel instead {area: App, tags: library, opened: 2026-12-21}
The house reels left the reel list in P3, so a last reel saved as `house:<file>` is no longer found at launch. Staged opens The Cabin on the Cliff, with no message, as for any missing last reel. No release ever listed the house reels; a `house:plan-9.reel` key could be mapped to `pack:plan-9` if it ever matters.
Source: P3 (D-0048)

## [idea] catalogue-bundled-pack-stock: The Catalogue window lists a bundled pack's stock again under From reels {area: App, tags: catalogue, library, opened: 2026-12-21}
Once an add or remove has made a pack store, `PackStore(root:bundled:)` merges the bundled Plan 9's stock (the crash barrier) into the store's catalogue under `plan-9`. `PackStore.stockByPack` gives a bundled pack no title, so the Catalogue window shows a From reels group titled "plan-9" holding a drawing that House stock already lists. A bundled pack's stock is already the house's own (byte for byte, `StarterSetTests`), so From reels should leave bundled packs out, or at least title them.
Source: P3 (D-0048), PM's question

## [idea] house-script-order: House reels play a scene in script order {area: Engine, tags: house, text, opened: 2026-12-21}
FORMAT-2 §3.1 (the owner's answer 2) lets a scene say `"order": "script"`, so actions play one after another whoever does them, with `with` and `after` for overlaps. House reels still run each actor on their own clock, so a dialogue scene needs each speaker's waits written out. Not small: it retimes every verb's segments and the reach and give overlays, so it was left out of D1.
Source: D1 (D-0049)

## [idea] house-horns-caption: A marked bigoted line gets a short caption the first time in a reel {area: Engine, tags: house, text, opened: 2026-12-21}
FORMAT-2 §11 answer 4: the `horns` mark (aliases `devil-ears`, `anti-halo`) on an actor, and a short caption the first time a marked line plays in a reel, pointing to the note in the credits. It needs the mark drawn on the actor, a reel-wide first-time rule and the credits note, so it waits for Street Scene's reel (chunk 7).
Source: D1 (D-0049)

## [idea] house-rights-notice: The opening card shows a reel's `rights` notice {area: Engine, tags: house, text, opened: 2026-12-21}
FORMAT-2 §6 says `rights: { "notice": … }` shows on the opening card and in Help ▸ Credits (D-0022, for Street Scene). House reels play `opening` since D1 but still refuse `rights`.
Source: D1 (D-0049)

## [idea] house-window-balloon: A balloon for someone at a window points to the window {area: Engine, tags: house, text, opened: 2026-12-21}
FORMAT-2 §3.3. House reels have no `window` verb yet, so D1 points every balloon at the speaker's head (or the picture's edge for `offstage`).
Source: D1 (D-0049)

## [idea] house-text-no-camera: Warn when a scene with text has no camera {area: Engine, tags: house, text, opened: 2026-12-21}
Text in a house reel is sized to the picture's width (a letter is 2.4% of it). A scene with no `camera` shows the whole place as a strip about five times wider than tall, so balloons crowd and stack over the people. HouseStyle's cut reels have cameras since HS5 (one Plan 9 scene, u5, has none and no one to speak). `--check` could note a scene that has text and no camera.
Source: D1 (D-0049), the engine's report

## [idea] house-opened-catalogue: A house reel opened from a file finds its drawings in the on-device catalogue {area: Engine, tags: house, catalogue, opened: 2026-12-21}
FORMAT-2 §13.3 says a reel the owner made looks in `Catalogue/`, but `HouseReel.catalogues` is never set, so a house reel opened with File ▸ Open finds drawings only through its own `"catalogue"` path. The guide tells people to keep a copy of the catalogue beside their reels. Setting the search folders (the app's bundled stock, then `Catalogue/`) would let a reel leave `catalogue` out, and would let it use the stock that added reels bring without copying files.
Source: DOC1, found while writing the guide

## [idea] house-place-words-unchecked: `--check` reports an unknown wall, floor or env word {area: Engine, tags: house, check, opened: 2026-12-21}
A room's `wall` and `floor` words, and the fields inside `env`, `rain` and `snowfall`, are not checked: `"wall": "papr"` draws plaster and `--check` says nothing. The guide and the prompt list the words. A fallback line for each unknown word would catch a typo or a model's guess.
Source: DOC1

## [idea] house-stock-only-note: `--check` notes a reel of your own that names a production's drawing {area: Engine, tags: house, check, catalogue, opened: 2026-12-21}
A reel you make should use stock only (FORMAT-2 §13.3, D-0044), but a reel whose `catalogue` points at the bundled catalogue can name any production's drawing (`plan-9/...`), and `--check` passes it. The guide says so. A note for a loose reel that uses a non-stock drawing would make the rule visible.
Source: DOC1

## [x] house-stock-people: House stock has people {area: Catalogue, tags: house, catalogue, stock, status: done, opened: 2026-12-21, closed: 2026-12-21}
Closed: the owner chose to add two invented people; HouseStyle's HS8 re-filed Robin and Kit as `stock/cast/...` (D-0125), and DOC1 copied them into `Tests/house/`.
House stock has no people, so a reel made from stock has animals, things and offstage voices but no one on screen. The guide and the LLM prompt say so. Proposed: HouseStyle exports its two invented, story-free house examples (Robin the grown-up, Kit the child) as stock under `house/`, which FORMAT-2 §13.2 already allows; the owner decides. HouseStyle's export, then a Staged re-copy.
Source: DOC1, question to the PM (2026-12-21)

## [idea] pack-manifest-tool: A command that writes a hand-made reel file's MANIFEST.json {area: Engine, tags: pack, opened: 2026-12-21}
Someone making a `.stagedreel` by hand must write the SHA-256 of every file. The guide gives a one-line `python3` command. A `StageRender --pack-manifest <pack>` would be friendlier, and would sit beside `--check <pack>`.
Source: DOC1

## [idea] examples-house-checked: The gate checks the house worked example {area: Release, tags: examples, house, opened: 2026-12-21}
`check-examples.sh` only looks at `Examples/*.reel`, which must match a bundled reel in `Resources/`, so the guide's house example (`Examples/house/`) is not bundled and not checked by the gate. A line running `StageRender --check` on `Examples/house/*.reel` would keep the example passing as the engine changes (D-0051).
Source: DOC1

## [idea] pace-note-other-walks: The pace note covers walks inside sit, take, board and alight {area: Engine, tags: house, check, opened: 2026-12-22}
`--check`'s pace note looks only at `walk` and `enter` actions (and the verbs read as them). A `sit`, `take`, `board` or `alight` that walks part of its time is not looked at, and a run verb such as `hurry` or `run` is read as a walk, so a deliberately fast run gets a "fast" note. The note measures the straight-line distance, depth included, while HouseStyle's converter times a walk by its x distance only; Plan 9 v8 gives no note either way.
Source: M4 part b

## [task] llm-prompt-period-stock: The language-model prompt's stock list lacks the eleven period drawings {area: Docs, tags: house, docs, llm, opened: 2026-12-22}
St-E re-copied HouseStyle's export with eleven new stock drawings: `stock/settings/old-car` (variant `POLICE`), `old-van`, `moving-van`, `old-bicycle`, and `stock/interiors/kitchen-chair`, `rocking-chair`, `kitchen-table`, `chest-of-drawers`, `iron-bedstead`, `steamer-trunk`, `rolled-mattress`. The Catalogue window shows them, but the stock list in `docs/LLM-REEL-PROMPT.md` (written by hand) doesn't, so a model told to use only that list won't pick them. Add them with their kind and size from `Tests/house/catalogue/catalogue.json`, and check that the guide's stock examples still hold.
Source: St-E (the brief kept docs out of the chunk)

## [task] ht1-staging1: Export the older staging/1 reels as web pages {area: Export, tags: export, engine, opened: 2026-12-23}
The Cabin on the Cliff, The Last Roll and The Window can't be exported in HT1: File ▸ Export as Web Page… is greyed for them, with "This older kind of reel can't be saved as a web page yet." To export them, split `StagePlay.image` into "the marks for this frame" and "paint them" (Printshop marks, trims, detail filters, the host's drawFrame hook), prove the split by parity (744 of 744), bake those marks as the house reels' are, and give it its own match test.
Source: HT1, the PM's ruling (2026-12-23)

## [x] ht1-catalogues-unset: The app never sets HouseReel.catalogues {area: Engine, tags: house, opened: 2026-12-23, status: done, closed: 2026-12-23}
A reel with no `catalogue` key resolves its drawings through `HouseReel.catalogues`, but nothing in the app sets it, so such a reel finds no drawings. The export's licence rule covers whatever a reel resolves to (tested by setting it), but the app should say which catalogues a reel opened from a file can use.
Source: HT1 (found while testing the licence rule)
Closed: RM1 (D-0061). The app sets `HouseReel.catalogues` once, at launch, to `HouseReel.macCatalogues`: the bundled house stock, then the pack store's `Catalogue/`. Tested in `ReelMakerTests` (the stock is found only with them set; the app sets them in one place). The licence rule already covers whatever a reel resolves to (`ReelExportTests.testALicensedDrawingFromTheMacsCataloguesRefusesTheExport`, still passing).

## [idea] rm1-render-catalogues: StageRender --check doesn't know the Mac's catalogues {area: Engine, tags: house, cli, opened: 2026-12-23}
A reel with no `catalogue` key, such as one the reel maker makes, finds its house stock in the app but not with `StageRender --check` on the command line, which sets no catalogues. A `--catalogue <folder>` option (or the bundled catalogue beside StageRender) would make the two agree.
Source: RM1

## [task] stg-house-spots: The house front's door and window places, for 1.1's door action {area: Format, tags: house, format, opened: 2026-12-23}
HouseStyle D-0141 names the house front's places only in words (`staged/HOUSE-STYLE-FOR-STAGED.md`): the `door` sill at [355, 980] in its canvas, a doorway 70 × 140 from x 320; windows `w-1-1`, `w-2-1`, `w-2-2`; the garden fence's gate 150 from its left edge. house-recipe/1 has no building block, so today a reel reaches them only by position, like any piece: `front-door` or `front-door-open` at the house's `x` + 50 on the same `y`, and an actor walked to a point in front of the doorway. Opening the door means swapping the two drawings between scenes. 1.1's door action needs the places in the recipe (a format change, with HouseStyle's `hs9-house-spots`) or a rule in Staged that finds them; decide which with the PM. HS10 (HouseStyle D-0142) adds five more fronts placed the same way: the grocer's shop, bakery and cafe front with the shared `shop-door`, the church and the barn, each door at an offset from its front's `x` (Help ▸ The Catalogue lists them).
Source: St-G (STG-BRIEF step 3), HouseStyle D-0141; St-H, HouseStyle D-0142

## [x] docs-home-stock: Help pages beyond the Catalogue still say house stock has two people {area: Docs, tags: house, docs, llm, opened: 2026-12-23, status: done, closed: 2026-12-23}
St-G added the Home stock (six people, a cat, twenty room pieces, the house front, its two doors and a garden fence) and updated only Help ▸ The Catalogue. These still say house stock has two people, Robin and Kit, or list stock without the new pieces: `docs/help/limitations.md` ("People in house stock: two"), `docs/help/make-your-own-reel.md` and `docs/MAKING-A-REEL.md` (the House stock line and "People: Robin and Kit"), and `docs/LLM-REEL-PROMPT.md` (its hand-written stock list). Update them, with sizes from `Tests/house/catalogue/catalogue.json`, before the next release.
Source: St-G (the brief named only the Catalogue page)
Closed: DOC3 updated the guide (eight people, the cat, "A home" and "The house front" sections, both examples pass `StageRender --check` and draw), Limitations, the README and `LLM-REEL-PROMPT.md`; `MAKING-A-REEL.md` and Help regenerated. `StageRender --reference` lists no house stock, so it needed no change.


## [idea] rm2-drag-picture: Show the drawing itself moving while it is dragged on the stage {area: App, tags: reel-maker, opened: 2026-12-23}
While a piece is dragged, only its selection outline follows the pointer; the drawing jumps to its new place when the drag ends and the check has run (a fraction of a second; about half a second on the longest reel). Moving a picture of the piece with the outline would read better.
Source: RM2

## [idea] rm2-nudge-undo: Group arrow-key nudges into one undo {area: App, tags: reel-maker, opened: 2026-12-23}
Each arrow-key press is its own edit, so ten nudges take ten Undos. Keynote and Pages group a run of nudges into one; the document's undo manager could do the same.
Source: RM2

## [x] rm2-library-actors: People and animals in the library {area: App, tags: reel-maker, opened: 2026-12-23, status: done, closed: 2026-12-23}
RM2's library shows settings and interiors only. RM3 adds the cast and animals as actors; until then they are written in the reel's text. Done in RM3 (D-0063): the library lists people, animals and vehicles, and a drop adds an actor.
Source: RM2, REEL-MAKER-PLAN (RM3)

## [idea] rm2-camera-reframes: A scene with no camera reframes as pieces are added {area: App, tags: reel-maker, opened: 2026-12-23}
A scene with no `camera` frames everything in it (HouseScene), so each piece dropped on the stage can change the picture's shape and scale. A new reel's room is a thin strip until things fill it. Cameras come in the reel maker with RM5 (`shots`); until then Help says to give the scene a camera in its text. A new scene could start with a camera for its frame.
Source: RM2

## [idea] rm2-layout-cost: The stage's layout is worked out on the main thread {area: App, tags: reel-maker, perf, opened: 2026-12-23}
`HouseReel.layout` makes every piece's marks to find the outline and to hit-test. It runs on the main thread once per scene, play head and check; with a piece chosen, scrubbing the play head works it out again at each step. Fine on the house reels tried, but a scene of hundreds of pieces would feel it. Bounds alone for the outline, or the work off the main thread, would fix it. Found by RM2's independent review (F6).
Source: RM2 review

## [bug] rm2-problem-piece-number: A check line's piece number counts after left-out pieces {area: Engine, tags: reel-maker, check, opened: 2026-12-23}
`HouseReel`'s `on` problems name an unnamed piece by its number among the kept pieces, while other piece problems use its number in the file. After an earlier piece is left out, clicking such an `on` problem in the reel maker can choose the wrong piece; a repeated id chooses the first. Numbering every piece line by the file (a change to the check's words) would make them agree. Found by RM2's independent review (F9).
Source: RM2 review

## [idea] rm2-rename-references: Renaming a piece leaves references to its old name {area: App, tags: reel-maker, opened: 2026-12-23}
Changing a piece's Name in the Inspector doesn't change an `on`, a camera `fit` or an action that names it; the check then reports each one. The maker could offer to change them too. Found by RM2's independent review (F13).
Source: RM2 review

## [idea] rm3-window-target: A window to stand at, for the reel maker's Go to {area: Format, tags: reel-maker, format, opened: 2026-12-23}
FORMAT-2 §4.3's `window` (`at: "no-346.w-2-1"`) needs window spots in the drawings, and house drawings have no spots: house reels have no `window` verb, and `--check` refuses a spot name. So the reel maker's Go to has no window target. A `window` verb for house reels and window boxes in house drawings (as a vehicle's `windows` block, FORMAT-2 §15.1) would make one. A format change, for the owner. The PM's word, 2026-12-23.
Source: RM3

## [idea] rm3-cast-traits: FORMAT-2 §5's cast traits for house reels {area: Format, tags: reel-maker, format, opened: 2026-12-23}
House actors are drawings: a stock person's clothes are its variants and its face is its `head`. FORMAT-2 §5's `preset`, `topStyle`, `hat` and `carrying`, and a vehicle's `vehicle`, `age`, `body` and `livery`, aren't read by house reels, so the cast inspector shows the house fields only (D-0063). If house stock should take traits like §5's, that is a format change, for the owner.
Source: RM3

## [bug] rm3-vehicle-start-check: A vehicle's start off the road isn't reported {area: Engine, tags: check, opened: 2026-12-23}
`--check` moves a `drive` or `park` target that is off the road onto the nearest lane, with a note, but says nothing of a vehicle whose `start` is on the sidewalk. The reel maker puts its own drops on a lane (D-0063); a hand-written reel isn't checked. A note, as for a drive, would match FORMAT-2 §4.5.
Source: RM3

## [idea] rm3-actor-moves-targets: Moving an actor leaves its walk targets where they were {area: App, tags: reel-maker, opened: 2026-12-23}
A drag moves an actor's start only; its walks still end where they did. Moving the whole path, or offering to, might be what people expect when a scene is rearranged.
Source: RM3

## [idea] rm3-stoop-seat: The house front's doorstep as a seat {area: Stock, tags: reel-maker, stock, opened: 2026-12-23}
`sit on` takes a seat piece, and the house front is a setting, so sitting on its step is a walk to it and a sit on the ground. A seat point on the house front (the carried `seat` point idea for house-recipe/1) would let someone sit on the step itself, at the right height.
Source: RM3

## [idea] rm3-start-layout: A start changed from [x, y] to { "on": … } is written in the default layout {area: App, tags: reel-maker, opened: 2026-12-23}
When the inspector switches a start between its two shapes, the new value has no neighbour of the same shape to copy, so a compact hand-written reel gets a multi-line object there. Cosmetic: the reel reads the same. Found by RM3's independent review (F9).
Source: RM3 review

## [idea] rm3-colour-field: The hair colour field ignores what isn't #rrggbb without saying so {area: App, tags: reel-maker, opened: 2026-12-23}
Text that isn't a `#rrggbb` colour is left unwritten with no beep or line. A beep, or a colour well, would say so. Found by RM3's independent review (F10).
Source: RM3 review

## [task] test-plan9-skeleton-live: Plan 9's skeleton test still reads HouseStyle's live draft {area: Tests, tags: tests, opened: 2026-12-23}
`HouseMotionTests.testPlan9Skeleton` reads `HouseStyle/productions/plan-9/script-draft-ocr-0.2/skeleton.reel` beside the repository and skips when it isn't there. HS11 left that draft unchanged, so it passes, but a change to it would break Staged's gate, as the Plan 9 pack did before D-0067. Bundling a copy under `Tests/` (or skipping on a difference, as the pack's live check does) would end that.
Source: St-I

## [x] export-card-text-colour: A web page draws a card's text in plum; the player draws it black {area: Export, tags: export, status: done, opened: 2026-12-23, closed: 2026-12-24}
`scripts/check-export.sh` fails on Plan 9 v10's trailer, the first trailer to open a scene on a bridge card (u6). At `u6@0` the page's card text is the frame's dark plum, where StageRender's is black; the layout and line breaks are the same. It comes to mean 1.52 (limit 1.0) and 3.777% of pixels over 32 (limit 2%); every other still is within the limits, and v9's trailer (no card) passed with worst mean 0.51. An HT1 fix in the exporter, briefed by the PM after CT1, which changes how cards are drawn.
St-J: Plan 9 v11's trailer, whose u6 card is now one whole title (HS12), still fails, and by more: worst mean 1.99, 4.948% over 32, at `u6@0`.
Closed (HT2, D-0071): the page's stylesheet gave every word in the frame `fill:#2a1633` (`Export/player.css`, `#stage text`). The player draws words with CoreText, which uses the line's own colour, black; `HouseText.drawLine` sets a plum fill on the context, but CoreText doesn't use it. The page now draws them `#000`. Plan 9 v11's trailer: worst mean 0.03, 0.013% over 32. Card, caption and balloon words all change on the page; the player and stills are unchanged.
Source: St-I, St-J

## [idea] hh2-inspector-grey-scar: The cast inspector doesn't show grey hair or the scar {area: App, tags: reel-maker, house, opened: 2026-12-23}
HH2 (D-0066) added `hair: "grey"` and `scar: true` to the house head. The reel maker's cast inspector shows `skin`, `top`, `moustache`, `child` and `colour` (`ReelDraft.shownHeadKeys`) and keeps the two new fields as written without showing them. A checkbox for each would let the maker set them.
Source: HH2

## [idea] hds-inspector-own-beard: The cast inspector doesn't show an own head or a beard {area: App, tags: reel-maker, house, opened: 2026-12-26}
HD-S (D-0083) added `top: "own"`, `own` and `beard` to the house head. The reel maker's cast inspector offers only the named tops, so an actor whose `head` has `"top": "own"` shows a blank Hair picker, and there is no beard field. Both are kept as written (`head.own` and `head.beard` are kept keys). A Beard picker (none, short, full) and an "Own head" entry in the Hair picker would let the maker see them.
Source: HD-S

## [idea] ct1-wide-frame-cards: A long card title in a frame far wider than tall runs past the border {area: Engine, tags: cards, opened: 2026-12-23}
A scene with no camera can have a frame much wider than tall (1800 by 352 in a test). There, a long title (over 60 characters) can't fit even at its smallest size, the lines' size, and runs past the border; `--check` gives a note (D-0064). House reels give every scene a camera, which is 16:9, so none of them reach this. Scaling the lines too, as a rights notice's card does, or letting the card use the player's 16:9 rather than the frame's own shape, would fit it.
Source: CT1

## [idea] ct1-short-title-overflow: A card with a short title and three long lines isn't checked for fit {area: Engine, tags: cards, opened: 2026-12-23}
A title of 60 characters or fewer keeps its old layout and is never fitted (D-0064), so nothing changes in an older reel. At 16:9 a 60-character title with three 80-character lines fits. In a frame without a camera it can run past the border, with no note. Unchanged by CT1.
Source: CT1

## [x] house-coast: A sled coasting down a slope in house reels (Ethan Frome's sled run) {area: Format, tags: house, motion, vehicles, status: done, opened: 2026-12-23, closed: 2026-12-23}
No house verb moved riders down a slope. The owner chose "a new Staged move" for Ethan Frome's u39; the PM approved SL1's proposal: `coast` with `down` (a piece's `slope` block or a written line), `riders`, `to` and `ends` (`rest` or `cut`).
Closed: built in SL1 (D-0068): `coast` in house reels, the `slope` block read from drawings, `--check` problems and notes (HouseCoastTests). FORMAT-2's text waits for HouseStyle after the owner's yes.
Source: SL1 brief; the PM, 2026-12-23

## [x] rm-coast-riders: The reel maker doesn't rename an actor inside a coast's riders {area: App, tags: reel-maker, house, status: done, closed: 2026-12-24}
RM3's rename updates an actor's actions, a say's or give's `to`, `into`, `from`, `driver`, marks and the camera's `fit`, but not the names in a `coast`'s `riders` list (SL1), or a piece id in its `down`. After a rename, `--check` reports the old name. The maker keeps and lists a coast as written; it adds no coast itself. Left for the reel maker's next chunk, since RM4 owns those files now.
Source: SL1
Closed: built in RM5b (D-0070): a rename reaches `riders`, a piece rename reaches `down`, and a vehicle's + menu adds a coast.

## [idea] house-coast-legs: Riders on a sled sit as on a chair, legs hanging {area: Format, tags: house, motion, look, opened: 2026-12-23}
`coast` seats riders in the house sit pose (D-0068), so their shins hang down past the sled's front edge and runners. A sled pose with the legs forward along the sled would be a new look for the owner; it needs no rig change, only joint values.
Source: SL1

## [x] player-runs-past-end: The player seems to keep running after a reel ends {area: Player, tags: player, status: done, opened: 2026-12-23, closed: 2026-12-24}
The owner, on SL1's deck (`sl1-coast-2026-12-23`, the cut run): "seems fine but our player keeps running after the reel is done playing". `StagedApp.now(_:)` stops the clock only when it is asked for the time past the end, so what the window shows after the last frame (the Play button, the time, the picture) depends on when it next asks. Not changed in SL1 (the player's controls were out of its scope); not yet reproduced. It matters for a `coast` that ends with `cut` as the reel's last scene: the picture there must hold, not run on.
Closed (HT2, D-0071): reproduced in the Debug app with `--reel sl1-coast.reel --reel-at 10.5 --reel-play --end-probe`. With nothing drawing a frame, the player still said `playing=true` 5 s after the 13.5 s reel ended, and the clock never stopped. The player's clock is now `PlayClock` (StageCore), and asking it the time changes nothing. A `PlayEndTimer` stops it when the end is due, whether or not anything asks: it holds the last frame, the time reads the reel's length, and the button says Play. Play at the end starts from 0, as before. The same probe after the fix: `clock reached the end at 13.50 s; stopped`, about 3 s after Play.
Source: SL1 deck, the owner's note

## [x] rm4-after-waits: FORMAT-2 §3.1's `after` in house reels {area: Format, tags: reel-maker, format, status: done, closed: 2026-12-23}
Closed by the owner, 2026-12-23: no `after` waits in house reels ("i feel like not allowing wait times keeps things moving"). The timeline's gaps are waits (`stand`, a vehicle's `stop`), and a wait before a seated actor's next action is refused (D-0065).
Source: RM4

## [x] rm4-timeline-text: Captions, cards and camera moves on the timeline {area: App, tags: reel-maker, status: done, opened: 2026-12-23, closed: 2026-12-24}
Done in RM5a (D-0069): the timeline has rows for Cards, Captions, Marks and Camera under the actors, read from the player's plan, dragged and resized as bars are.
Source: RM4

## [idea] rm4-voice-add: Adding a line for an offstage voice {area: App, tags: reel-maker, opened: 2026-12-23}
Offstage voices get a row of their own, and their bars can be dragged, but the row has no + menu: a new voice is a name that isn't an actor, which the maker has no field for yet.
Source: RM4

## [idea] rm4-timeline-cost: The timeline's cost on long scenes {area: App, tags: reel-maker, performance, opened: 2026-12-23}
The timeline is made again for each new draft and check (kept while the text and the check are the same). Street Scene's longest scenes (about 150 actions) draw without a pause on this Mac; a scene with thousands of actions hasn't been tried. With `rm2-layout-cost`.
Source: RM4

## [idea] rm4-pack-reopen: Opening a pack's reel in the reel maker a second time {area: App, tags: reel-maker, bug, opened: 2026-12-23}
In RM4's runtime checks, a Debug launch with `--maker-open` on a reel inside a `.stagedreel` opened it once, but later launches with the same file didn't open a maker window (no log line, no error), while a copy of the pack under another folder name opened each time. Not looked into; may be the launch arguments meeting the window restored from the first time. RM5b tried to reproduce it: eleven Debug launches opening a reel inside a copy of Plan 9's `.stagedreel` (two folder names, quit by SIGTERM, SIGKILL, AppleScript and `open -n`) each opened a maker window, so no cause was found and nothing changed. The window is never restorable for such a reel (`protectedName` is set before the window is made). Untested guesses: an earlier instance still running (a plain `open -a` then reuses it and drops the arguments), or an older build. Next time, note `pgrep -x Staged` before the launch.
Source: RM4

## [idea] rm4-a11y-drag: Moving and resizing a bar without a mouse {area: App, tags: reel-maker, accessibility, opened: 2026-12-23}
A bar can be chosen with VoiceOver and its length typed in the inspector's **Seconds**, but there is no keyboard or accessibility action to move a bar (change the wait before it). An "Earlier" / "Later" action on a chosen bar, a tenth or a second at a time, would close it. From RM4's review.
Source: RM4

## [bug] sth-graze-turnover: Staged's plain `graze` turns the horse's and cow's heads over {area: Engine, tags: house, animals, opened: 2026-12-23}
The house animal rig's `graze` lowers the neck until the mouth reaches the ground (`"neck": "reach"`). For the short-necked horse and cow that turns the head over, snout pointing back under the chest. HouseStyle's note for HS10 asks that Staged's own graze not lower the neck past where the head turns over. House stock's reel gives them named keys (`{"name": "graze", "neck": 100, "head": -45}`, cow 110 and -55), which draw right, and the sheep's plain graze is fine. Until it's fixed, Help ▸ The Catalogue tells reel makers to use the keys. A fix changes drawing code, so it needs its own chunk and its own parity check.
Source: St-H (STH-BRIEF step 2), HouseStyle `HOUSE-STYLE-FOR-STAGED.md` (HS10's grazing row)

## [task] sth-cart-hitch: A horse between the farm cart's shafts doesn't go with the cart {area: Format, tags: house, vehicles, opened: 2026-12-23}
A reel stands a horse between `farm-cart`'s shafts by position (the horse at the cart's `x` + 146, `farm-cart-near-shaft` at + 165 with `layer: 1`). When the cart drives, the horse and the shaft drawing stay where they were. HouseStyle's note says a later hitching action must move the shaft with the cart; the horse needs to go with it too. Who boards the cart is hidden while aboard (its vehicle block has no windows), which `--check` notes.
Source: St-H (STH-BRIEF step 2), HouseStyle D-0142

## [x] sth-sign-words: The HS10 shop fronts' sign boards are blank {area: Format, tags: house, format, status: done, opened: 2026-12-23, closed: 2026-12-24}
The grocer's shop, bakery and cafe front have blank sign boards: house drawings carry no text (FORMAT-2 §3.3). The owner wants shop names; board chunk SG1 (a reel gives a sign board its words, lettered into the board's box) does this. The boxes are in HouseStyle's `HOUSE-STYLE-FOR-STAGED.md` (HS10). Close this when SG1 lands.
Closed (SG1, D-0072): a piece's `sign` letters a drawing's `sign` boards (FORMAT-2 §17). Staged's half is done on its own fixtures (`Tests/signs/`); round 2 re-copied HouseStyle's export with the boards (and the Ethan Frome pack as v2), and `Tests/house/reels/sg1-names.reel` names the three fronts.
Source: St-H; HouseStyle BACKLOG `hs10-sign-text`; board SG1

## [x] export-check-street-scene-trailer: Street Scene's trailer fails the export check at u5 {area: Export, tags: export, status: done, opened: 2026-12-24, closed: 2026-12-24}
`scripts/check-export.sh` checks only Plan 9. Run on Street Scene's trailer (a copy of the script with the pack swapped), it fails: `stills: 9; worst mean 4.42 (u5@0.png), worst over32 6.133%, worst over96 1.718%` / `export-stills: FAIL: u5@0.png, u5@1.png, u5@3.png`. The trailer is byte-identical in v2 and v3, and v2 gives the same numbers, so St-J didn't cause it. Not looked into: the stills weren't kept. Letting the script take a pack, and finding what differs at u5, are the next steps.
Closed (HT2): u5 is the opening card (title, content note, rights notice), so the plum text (`export-card-text-colour`) failed it. And `export-stills.swift` stretched WebKit's picture to StageRender's height: Street Scene's frame comes back 1280×762 against 1280×763, so every row slid by up to a pixel, with the worst damage at the bottom border. The check now compares the two top-left aligned over the pixels both have (more than a pixel apart still fails). No tolerance changed. `check-export.sh "Street Scene"`: worst mean 0.06, 0.046% over 32. `check-export.sh` now takes a pack, a length and `--keep`, and `--all` is in the gate.
Source: St-J

## [idea] rm5-camera-frame: Framing a camera or a camera move on the stage {area: App, tags: reel-maker, opened: 2026-12-24}
A scene's camera and where a camera move ends are set by numbers in the inspector, with the camera at the play head shown beside them. A frame drawn on the stage that can be dragged and resized would be quicker. A camera's `fit` list and `pad` aren't edited; **Use Numbers** replaces a fit.
Source: RM5a

## [idea] rm5-text-limits-shared: One home for the card and caption limits {area: App, tags: reel-maker, opened: 2026-12-24}
The app's inspector repeats HouseText's limits (160-character titles, three lines of 80, 200-character captions, 0.5 to 60 s cards), because HouseText is internal to StageCore. Making them public in StageCore would keep the two from drifting apart.
Source: RM5a

## [x] stk-bundle-ethan-frome: Ethan Frome ships with Staged {area: Release, tags: packs, house, status: done, opened: 2026-12-24, closed: 2026-12-24}
The owner chose to bundle Ethan Frome free (2026-12-24). St-K re-copied HouseStyle's export with it into `Tests/house/`, added it to `bundle-packs.py`'s `STARTER` and bundled `Ethan Frome.stagedreel` v1 (89 files) byte for byte. Its opening card carries the content warning; no reel has a rights notice.
Closed: `bundle-packs.py --verify` ok for 3 packs; `diff -rq` against HouseStyle's pack empty; `StarterSetTests.testEthanFromeIsBundledUnlicensedWithItsContentWarning` passes.
Source: board St-K; HouseStyle AD3, HS13 (D-0152)

## [task] stk-library-screenshot: The README's library screenshot shows six covers {area: Docs, tags: docs, screenshots, opened: 2026-12-24}
`docs/screenshots/library.png` and its alt text show the shelf before Ethan Frome: House stock, Plan 9, Street Scene and Staged's three reels. Retake it from the app with Ethan Frome's cover, and update the alt text.
Source: St-K

## [x] export-check-ethan-frome-trailer: Ethan Frome's trailer fails the export check on every still {area: Export, tags: export, status: done, opened: 2026-12-24, closed: 2026-12-24}
`scripts/check-export.sh` with the pack swapped for Ethan Frome (a scratch copy): `stills: 27; worst mean 4.00 (u9@0.png), worst over32 7.308% (u9@0.png), worst over96 1.358% (u2@6.png)` / `export-stills: FAIL` on all 27. Two causes seen: the bridge cards' text is plum in the page and black in StageRender (`export-card-text-colour`); and in u2 and u9 WebKit's stills are 1 px shorter than StageRender's (1280×736 against 1280×737, 1280×752 against 753), so every still of those scenes fails on size. u14 is the same size. The app's byte-for-byte export comparison wasn't reached.
Closed (HT2): the same two causes, both fixed: the page's plum words, and the check stretching WebKit's one-pixel-shorter stills. Ethan Frome's trailer: 27 stills, worst mean 0.04, 0.035% over 32; the app's export is byte-identical to StageRender's.
Source: St-K

## [x] rm-piece-rename-refs: Renaming a piece leaves a sit's, climb's, take's and start's references stale {area: App, tags: reel-maker, opened: 2026-12-24, status: done, closed: 2026-12-24}
The reel maker's piece rename (RM2) changes only the piece's `id`; RM5b's `renamePiece` also updates coasts' `down`. A sit's or climb's `on`, a take's `what` and a start's `on` still name the old id, and `--check` reports them. Updating them is a change to RM2's behaviour, so it was left (a test locks in the sit `on` case today).
Source: RM5b
Closed: built in RM7 (D-0076): a piece rename also reaches a sit's and a climb's `on`, a take's `what`, a start's `on`, another piece's `on` and the camera's `fit`, in the same edit; an actor's name, a give's `to`, a sit on `ground` and the same text in other keys are left as written.

## [x] rm-still-vehicle-row: A vehicle that doesn't roll gets a person's timeline row {area: App, tags: reel-maker, vehicles, opened: 2026-12-24, status: done, closed: 2026-12-24}
`ReelTimeline` gives a row the vehicle kind only when the drawing rolls, so a `moves_by: "still"` vehicle (a sled) has a person's row: its + menu offers walk, sit and the rest, and its waits are `stand`. RM5b adds **Coast Down…** to such a row in the app without changing the kind. Giving still vehicles their own row kind (coast, say, think, wait) would change RM4's wait verb for them.
Source: RM5b
Closed: built in RM7 (D-0076): a `moves_by: "still"` vehicle has the `still` row kind (coast, say, think and a wait); its waits are `stand` with no pose (`wait` would be listed as a replaced word), and one already written still reads as its wait. A vehicle that walks keeps a person's row.

## [idea] rm-stock-slope: No house stock drawing to coast on {area: Format, tags: house, reel-maker, opened: 2026-12-24}
A new reel can't coast in the maker: no house stock drawing has a `slope`, and Ethan Frome's snowy slope and long sled are that reel's own drawings, which the maker's Library doesn't list. A stock hill with a slope and a stock sled (HouseStyle) would let anyone make a sled scene from **File ▸ New Reel**.
Source: RM5b deck

## [question] house-words-plum-or-black: House words are drawn black, though the code and D-0024 say plum {area: Look, tags: house, export, opened: 2026-12-24}
Found in HT2. `HouseText.drawLine` sets the context's fill to plum (`#2a1633`, D-0024's ink) before `CTLineDraw`, but CoreText draws a line in its own colour, and the line has none, so cards, captions and balloons have always been drawn black in the player and the stills. HT2 made the web page match (black). Making them plum everywhere would change every still with words (parity) and HouseStyle's own drawing would need checking too; it's a look for the owner to choose, not a fix. Until then, `HouseText.drawLine`'s plum fill does nothing.
Source: HT2

## [task] sign-follow-ups: Small things left by SG1's words on signs {area: Format, tags: house, format, reel-maker, opened: 2026-12-24}
From SG1's review (D-0072): a piece's `sign` that isn't words (`"sign": 7`) can be replaced from the reel maker's inspector but not cleared; the sign's glyph outlines are rebuilt every frame (a cache by words and size would be cheap); words on a drawing of `kind: "animal"` pass `--check` silently and aren't drawn (a note would be kinder); a vehicle that drives is an actor, so it can't carry a sign (FORMAT-2 §17.2 allows pieces only).
Source: SG1 independent review; board SG1

## [x] packs-publish: Publish the download list and move Ethan Frome out of the bundle {area: Release, tags: packs, release, opened: 2026-12-24, status: done, closed: 2026-12-26}
P4 built the list, the window and the script, and published nothing (owner: "leave publishing out"). Each step below needs the owner's yes in that session, in this order, so nobody loses Ethan Frome:
1. Make the files: `python3 scripts/make-pack-list.py "Ethan Frome" --out <scratch>`. That gives `ethan-frome-<version>.stagedreel.zip` and `packs.json`, with the official URL `https://github.com/Big-Shame-Software/Staged/releases/download/packs/<file>`. Unzip a copy with `ditto -x -k` and run `StageRender --check` on it: it must say `ok`.
2. Run the identity check (`bss-check.sh`) on the two files: no home paths and no names.
3. Make the release, as a pre-release so it never becomes the app's Latest: `gh release create packs --repo Big-Shame-Software/Staged --prerelease --title "Reel packs" --notes-file <notes> <scratch>/packs.json <scratch>/ethan-frome-<version>.stagedreel.zip`. Write the notes in Mr. Barker's voice and run them through barker-check. The tag `packs` points at `main`'s commit; it isn't a version tag.
4. Check it from outside: `curl -L` the list and the file; the file's `shasum -a 256` and size match the list. A Release build's **File ▸ Get More Reels…**, on a scratch store with `--hide-bundled ethan-frome` (Debug only, so use a Debug build with no `--pack-list` and the official URL) downloads it and installs it.
5. Then, in a later chunk, take Ethan Frome out of the bundle: drop it from `STARTER` in `scripts/bundle-packs.py`, run the script and `check-bundled.sh`, and update the tests that count bundled packs (`StarterSetTests`). Also update `check-export.sh` and the gate's export step (they draw every bundled pack's trailer), the parity notes, Help ("What comes with Staged"), the README and the CHANGELOG. Its row then reads **Download**, or **Installed** for anyone who downloaded it. Saved reels that use its stock keep it while the pack is installed (D-0070).
6. Later changes to the list: `gh release upload packs --clobber` with the new `packs.json` and file. Raise the pack's `version` on every change. Never replace a file under the same version.
Source: P4 (D-0073)
Closed: done in P5 (D-0079). The `packs` pre-release holds `packs.json` (864 bytes) and `ethan-frome-3.stagedreel.zip` (263,453 bytes, sha256 `7c166ba5…7978`), with `needs` 1.1.0 (`make-pack-list.py --needs`). `curl -L` gave the same bytes through GitHub's redirect to `release-assets.githubusercontent.com`; a Debug build with its version set to 1.1.0 downloaded, installed and played it from the official URL, and the unchanged 1.0.0 build showed **Needs Staged 1.1.0**. Ethan Frome left `STARTER` and `Resources/Packs`; `check-export.sh --all` still draws its trailer from HouseStyle's copy when that's beside the checkout.

## [idea] pack-list-sources: Lists from other sources, added by URL {area: App, tags: packs, opened: 2026-12-24}
FORMAT-2 §13.6 allows other list sources ("theoretically there could be another list source"). P4 left them out, so the app knows only the official list. When they come:
- a source is added by an https URL and can be removed;
- its list, and every pack from it, shows as "not from Big Shame Software";
- the same checks apply: size, SHA-256, the archive, and the pack store's;
- nothing is fetched until the window opens.
A source's own signature (§13.6's old fingerprint idea) was dropped with the official signature.
Source: P4 (D-0073)

## [task] pack-download-follow-ups: Small things P4's download list leaves {area: App, tags: packs, opened: 2026-12-24}
- The list shows no covers, because fetching more than the list wasn't wanted.
- The unpack watchdog samples every 0.1 s, so a zip that lies about its sizes can write a little past 200 MB before ditto is killed. It is never installed.
- `needs` is compared with Staged's version in the window only (`pack-needs-version` is still open for files added by hand).
- The real https path to GitHub and its redirect were tested in P5: the list and the file came through `release-assets.githubusercontent.com` and installed.
Source: P4

## [x] check-reading-speed: `--check` doesn't warn when a line's own seconds are too short to read {area: Format, tags: house, format, reel-maker, opened: 2026-12-24, status: done, closed: 2026-12-24}
A `say`, `think`, caption or card may carry its own `seconds`, and nothing says when that gives the words too little time: today a 140-character balloon given 2 s passes silently. Subtitle quality checks warn above 20 characters a second and flag above 25 (Netflix's English limit for adults is 20). A note in `--check` and the reel maker's problems list for a line faster than 20 characters a second (by the balloons it splits into) would catch it without changing any timing. The bundled packs never go above 12.7 (they're timed by the reading formula), so no bundled reel would be flagged.
Source: RT1, the owner's subtitle-timing comparison (owner, 2026-12-24: "Yes, backlog it")
Closed: built in RM7 (D-0076): a note above 20 characters a second, by balloon, for a say or think with `seconds`, a caption with `seconds` and a card with `seconds`. No bundled reel is noted: the highest over the 22 bundled house reels and pack lengths is 12.2 a second.

## [idea] reading-speed-elsewhere: The web page and the reel maker play only at Standard {area: App, tags: export, reel-maker, opened: 2026-12-24}
The player's reading speed (D-0074) warps the scene's clock while words are up. The web export bakes the written times, so its page always plays at Standard, and the reel maker's stage and timeline show the written times. A page could carry the word spans and warp in `player.js` (a choice in the page, not baked); the maker could preview at the player's speed. Neither is needed for SP1.
Source: RT1 (D-0074)

## [idea] step-through-web: The web page plays straight through, with no step-through {area: App, tags: export, words, opened: 2026-12-24}
The player's step-through mode (D-0075) holds each card, balloon and caption until Space. The web export bakes frames at the written times and never holds. A page could carry each item's hold times and wait for a key or tap in `player.js` (a choice in the page, the frames unchanged). Not needed for SP1.
Source: SP1 (D-0075)

## [idea] step-through-menu-title: Playback's first item can name what Space will do a beat late {area: App, tags: words, accessibility, opened: 2026-12-24}
With step-through on, the item reads **Next Words** at a wait and **Play** or **Pause** otherwise. It doesn't say "Next Words" while a line is still up, although Space then goes to that line's end. Read over accessibility, the title also showed the last state until the menu was next built. A published "words up" flag (set when a line starts and ends) would keep it exact.
Source: SP1 (D-0075)

## [idea] reading-test-release: The reading test is Debug only {area: App, tags: words, opened: 2026-12-24}
Help ▸ Reading Test… (RT1) exists only in Debug builds. Shipping it would let anyone find their own speed (and could suggest Slower or Faster from the result). It needs Help, a release-build check, and a decision on whether the result file stays.
Source: RT1

## [x] stl-bundle-walks: Staged bundles the packs where nobody walks onto anyone {area: Release, tags: packs, house, status: done, opened: 2026-12-25, closed: 2026-12-25}
HouseStyle's HS15 (its D-0157) makes a walk stop 100 short of anyone standing where it would end, and a walker with less than 50 left stands instead. It rebuilt Plan 9 as version 12, Street Scene as version 4 and Ethan Frome as version 3. St-L bundled all three byte for byte; only `MANIFEST.json`, `pack.json` (the version and the lengths' seconds) and the changed reels differ. The bundled-pack tests follow the new versions, seconds and choice times.
Closed: `bundle-packs.py --verify` ok for 3 packs; `diff -rq` against HouseStyle's packs empty; `StageRender --check` ok on each. Stills at `--samples 10`, old against new: every changed scene is one of HS15's (Plan 9 16, Street Scene 14, Ethan Frome 8).
Source: board St-L; HouseStyle HS15 (`hs15-staged-bundle-walks`, D-0157)

## [task] vx1b-soundscape: Export Video has no sound yet {area: Export, tags: export, video, status: done, opened: 2026-12-25, closed: 2026-12-25}
Closed: VX1b (D-0078) adds the soundscape, levelled per scene and family, on by default, with a Sound checkbox and `StageRender --no-sound`. The place sound hint was left out (no format change): `place-sound-hint`.
VX1a (D-0077) writes video with no audio track. VX1b adds the soundscape made in code that VX1's trial built and the owner accepted (deck `vx1-video-trial-2026-12-25`, question 2): the air bed, wind, rain, thunder, snow hush, traffic, birds, crickets and lamp hum, seeded per scene. It still needs levelling to a target per scene and family (Street Scene's traffic about 10 dB down), tests for determinism, NaN and clipping and the crossfade's equal power, and perhaps a place sound hint (a format change, with a D-number and a line in HANDOVER). The writer takes an audio input on its own pull queue beside the video's (the rule VX1's deadlocks taught). The trial's code is in the PM's shared notes, `vx1/vx1-trial.diff`.
Source: board VX1b; VX1 hand-back

## [idea] place-sound-hint: The soundscape can't tell a cockpit from a room, or winter from summer {area: Export, tags: export, video, sound, format, opened: 2026-12-25}
The soundscape (D-0078) knows only a place's frame (open, street, room), its time, and its rain and snowfall. So, in the bundled packs:
- **Plan 9:** the airliner cockpit (u4, u6, u25, instrument panel) and the saucer's rooms (u23, u35 the Ruler's seat; u31, u43, u47, u49, u51 the control desk) get a plain room tone, with no engine or machine hum. The three "street" scenes at the cemetery (u12, u41, u48) get passing cars.
- **Ethan Frome** (a snowbound village around 1900, with snow drawn on the ground but no snowfall in most places): its open places get birds by day (u14, u29, u35) and crickets at night (u9, u11), in deep winter. Every street place gets motor traffic, with an engine tone: the village (u1, u2, u4, u18), the sleigh road (u5, u7, u16, u31, u36), the farm and its graves (u6, u12, u19) and the sledding slope (u37 to u40). Only u7 and u22 have snowfall, and get the snow hush.
- **Street Scene** (one New York street, 1920s): nothing clearly wrong; the cars suit it.
A hint would be an optional `sound` block on a place in the reel format, such as `"sound": {"traffic": "none", "season": "winter", "drone": "engine"}`, each word from a short fixed list: `traffic` none, light or busy (overriding the frame's guess); `season` winter (no birds or crickets, a colder wind); and `drone` engine or machine (a low hum in a room). Places without one sound as now, so no reel changes meaning. It is a format change: a Staged D-number, FORMAT-2 and HANDOVER lines, HouseStyle's converter writing it, and new families for the drones (outside the nine the owner accepted), so the owner decides.
Source: board VX1b (VX1b-BRIEF.md, "Not in this chunk")

## [idea] sound-storm-unheard: Nobody has heard the soundscape's storm {area: Export, tags: export, video, sound, opened: 2026-12-25}
No bundled reel has a storm, so the thunder (VX1's family, kept at VX1's balance against the bed) has only been measured. Its rare, loud claps sit near the soft limit, and a short storm scene comes out up to about 5 dB under its target. Listen to one before a reel uses `storm`.
Source: VX1b (D-0078), SoundscapeTests

## [idea] video-draw-once: Export Video draws every frame, even when nothing moves {area: Export, tags: export, video, performance, opened: 2026-12-25}
In talking scenes most frames are the same picture (VX1's trial: 18 different pictures in Plan 9's 2,331-frame trailer). Drawing each distinct moment once (knowing when nothing moves, from the scene's tracks or the web export's keyframes) could cut a long export's time several times over. The encoder still gets every frame. Needs a test that the frames stay identical.
Source: VX1a (D-0077); VX1 hand-back, optional

## [idea] video-hevc: Export Video makes only H.264 {area: Export, tags: export, video, opened: 2026-12-25}
HEVC (H.265) would make smaller files at the same quality, and YouTube takes it. H.264 was chosen because every player and site plays it. Only if someone asks.
Source: VX1a (D-0077); VX1 hand-back, optional

## [task] video-writer-receivers: Export Video uses AVAssetWriter calls macOS 27 marks deprecated {area: Export, tags: export, video, opened: 2026-12-25}
`requestMediaDataWhenReady`, `isReadyForMoreMediaData`, `startWriting`, `add` and `AVAssetWriterInputPixelBufferAdaptor` build with deprecation warnings on the macOS 27 SDK, which offers input receivers with an async `append` instead. They still work, and the brief settled on the pull queue. When they move, the rules stay: one task per input (never one loop over two inputs), the 60 s watchdog, a batch of frames at most. VX1b's audio input should use whichever the video uses.
Source: VX1a (D-0077), the Debug build's warnings

## [idea] video-older-reels: Export Video refuses staging/1 reels {area: Export, tags: export, video, opened: 2026-12-25}
The Cabin on the Cliff, The Last Roll and The Window draw through the static StageRunner, whose staging/1 road has unsynchronised caches (`Printshop.cache`, `wallCache`, `groundCache`, `Recipe.cache`), so the menu is greyed for them, as for the web page (`ht1-staging1`). A video of one would draw with one worker on its own copy of the scenes, or after those caches are made safe.
Source: VX1a (D-0077); VX1 hand-back

## [task] export-window-close: The web page's export window keeps exporting after its close box {area: App, tags: export, opened: 2026-12-25}
`WebExport.showWindow` sets no window delegate, so closing the Export as Web Page window while it runs leaves the export going with no window, and the menu stays greyed until it ends. The comment on `close()` says the close box cancels. Export Video's window does (D-0077, `CloseWatcher`); the web page's could use the same.
Source: VX1a independent review

## [task] making-a-reel-reference-stale: `build-help.py` rewrites the reference part of MAKING-A-REEL.md {area: Docs, tags: docs, opened: 2026-12-25, status: done, closed: 2026-12-26}
At `7312279`, running `scripts/build-help.py` changes `docs/MAKING-A-REEL.md` (+59/−14) and `Help/make-your-own-reel.html`: the generated reference (`StageRender --reference`) gained `rights`, `marks`, `sign`, `head` and the coast keys since it was last regenerated. VX1a left both files as they were, to stay in scope. Regenerating them, and a check that they are current, would keep the guide in step.
Closed (HP1): the page and `Help/make-your-own-reel.html` are rebuilt, and `scripts/check-help.sh`, a step of `scripts/gate.sh`, fails when `build-help.py` would change either.
Source: VX1a, running build-help.py

## [idea] reading-test-downloads: The Debug reading test draws only on bundled packs {area: App, tags: words, debug, opened: 2026-12-26}
RT1's reading test takes its lines from `Library.bundledPacks`. Since Ethan Frome left the bundle (P5), that's Plan 9 and Street Scene, and only Street Scene has captions, so the test gets captions in four bands, not six. Taking lines from installed packs too would bring Ethan Frome's back where it's installed.
Source: P5

## [x] house-water: A ship going under and a person swimming in house reels (Caspak) {area: Format, tags: house, motion, vehicles, status: done, opened: 2026-12-26, closed: 2026-12-26}
The adaptation engine's first live story, Caspak, stopped at a liner sinking and a U-boat diving (u3, u40) and at people swimming (u3, u12, u91, u190): no house verb played them. The owner: "always ask for a new move". The PM approved SW1's proposal as proposed (the owner, "Approve as proposed").
Closed: built in SW1 (D-0080): `sink` (`how` plunge or dive, `depth`, `to`) and `swim` (`to`, `start` in, jump or wade; also read `bathe`, `tread-water`), the surface from the place's water band or a written `surface`, the actor clipped above it with a wave line, and `--check` problems and notes (HouseWaterTests). FORMAT-2 §18's text is in SW1's hand-back for HouseStyle.
Source: SW1 brief; the PM, 2026-12-26

## [idea] house-surface: A submarine coming back up {area: Format, tags: house, motion, vehicles, opened: 2026-12-26}
`sink` takes a vessel down and holds it or loses it; nothing brings it back up. A second `sink` by the same vessel in a scene is a problem. Surfacing (the U-33 in Caspak comes up again) would be its own new move: a proposal, the owner's yes, then FORMAT-2 text, as SW1 did.
Source: SW1, the PM's answer to question 1

## [idea] house-water-show-through: What is behind a swimmer shows where the swimmer is hidden {area: Format, tags: house, look, opened: 2026-12-26}
`sink` and `swim` hide the actor below the surface by clipping its own drawing (D-0080), so whatever is drawn behind it there (a dock post, a ladder's foot, a far ship's hull) shows through, as if the water were clear. Nothing is drawn in front. Rare in the stock; a water piece drawn in front, or clipping the pieces behind too, would fix it. Written into FORMAT-2 §18.1 as a known limit.
Source: SW1 proposal; the PM

## [idea] web-swim-size: A swimming reel's web page is about twice the size {area: Export, tags: web, house, opened: 2026-12-26}
In the web export each frame of a swimmer's limb that crosses the surface is a new clipped shape: `sw1-swim` makes a 894 KB page with 12447 shapes, where a reel of that length without water makes about 400 KB. Snapping the wave line and the clip rect to a grid saved only 4%. A clip drawn once per actor per frame in the web player, rather than baked into each shape, would remove it. Not urgent: Caspak's swims are short.
Source: SW1 review (medium finding)

## [idea] house-board-from-water: Climbing into a boat from the water shows a moment waist-deep {area: Format, tags: house, look, opened: 2026-12-26}
A `board` from a swim walks the swimmer to the boat's door at the boat's own ground line, still clipped at the surface, so for the board's time they show waist-deep beside the boat, then vanish inside (`sw1-look`, scene 1, about 1 s). A short lift into the boat would read better. Left for the owner's look.
Source: SW1, the lead's look at the deck clip

## [task] ac2-pure-checks: Release checks as StageCore tests in the gate (AC2) {area: Release, tags: release, checks, opened: 2026-12-26, status: done, closed: 2026-12-26}
Checks 1 (every balloon inside the frame, every scene, every length), 2 (the marked lines' horns and ring from the planner), 3 (the opening card's notice, the "until the end of 2037" wording and the red-horns sentence; its dwell at least words ÷ the reading rate), 4 (credits: Street Scene with Elmer Rice and its notice, Plan 9, one entry per house production), 8 (reading-speed maths: Slower longer by the expected factor, the same fraction kept, Standard unchanged) and 14 (the manifest's named Home and Main Street drawings). Ordinary tests, no window; they run in every gate.
Closed (AC2): `StageCore/Tests/StageCoreTests/ReleaseCheckTests.swift`, one class per check (`ReleaseCheck1…`, `ReleaseCheck2…`, `ReleaseCheck3…`, `ReleaseCheck4…`, `ReleaseCheck8…`, `ReleaseCheck14…`), 10 tests in the gate's `swift test`; each was shown to fail with its fact broken on a scratch copy. Check 15 was already proved by SW1's `HouseWaterTests.testEveryMarkIsClippedToAboveTheSurface`. Check 2 is not covered by the parity gate (it draws no pack reels).
Source: AUTOCHECK-RESEARCH.md "Recommended plan" (AC2); AC1, D-0081

## [task] credits-entries-in-stagecore: Gather Help ▸ Credits' entries in StageCore, so the release check tests the app's own list {area: Release, tags: release, checks, credits, opened: 2026-12-26}
`showCredits` (`Sources/AboutAndHelp.swift`) gathers the entries in the app: the top-level reels, the house productions, then each starter pack once through `ReelCredits.add`. AC2's `ReleaseCheck4CreditsTests` gathers them the same way in the test, because AC2 could not change app code, so a change to the app's loop alone would not be caught. A `ReelCredits.entries(resources:productions:packs:)` in StageCore, called by the app and the test, would close that gap.
Source: AC2, writing check 4

## [task] release-check-8-wording: Check 8's "same fraction" is the same moment {area: Docs, tags: docs, checks, opened: 2026-12-26}
AUTOCHECK-RESEARCH.md's row 8 says a scrub position "stays at the same fraction" when the reading speed changes. The player keeps the same moment instead (D-0074; `StageRunner.reelTime`): the same scene at the same scene time, so the picture does not jump, while the fraction of the reel changes because only word time stretches. AC2's test checks the moment. When the docs follow AC6, word the check by the moment.
Source: AC2, writing check 8; D-0074

## [x] ac3-player-drivers: Release checks through the player, library and Catalogue (AC3) {area: Release, tags: release, checks, debug, opened: 2026-12-26, status: done, closed: 2026-12-26}
Closed: `release-checks.sh` runs 1, 2, 5, 6, 9, 14 and 15 on the isolated Debug copy through the Debug driver `--release-check-drive` (D-0082), which reads the windows' models (the accessibility tree is empty in a shell-started app) and posts a real Space; the click calls the picture's handler. Full run 8 of 8 with AC1's 7; each check shown to fail with `RELEASE_CHECKS_BREAK`.
Checks 1, 2, 6, 9 and 15 through `--end-probe`, the library hooks and `--window-shot`; 5 and 14's Catalogue part through `--ax-dump`; a Debug step-through driver built like `SelfTest` (presses Space and clicks the picture). Each runs in `release-checks.sh` on the isolated Debug copy with `--store <scratch>`. Window shots compare only the stage region, against StageRender, with a tolerance.
Source: AUTOCHECK-RESEARCH.md (AC3); AC1, D-0081

## [x] ac4-export-checks: Release checks for Export Video and Export as Web Page (AC4) {area: Release, tags: release, checks, export, opened: 2026-12-26, status: done, closed: 2026-12-26}
Closed (D-0084): `release-checks.sh` runs 10 and 11 on the isolated Debug copy through `ReleaseCheck video` (AVFoundation) and `ReleaseCheck web` (WebKit). The sound band is −36 to −24 dBFS (Plan 9's trailer −30.2), the time limit 60 s on the release StageRender (10 s measured), the bars black within 2 of 255. Full run 10 of 10; each assertion group shown to fail with `RELEASE_CHECKS_BREAK`.
Check 10: an AVFoundation checker (H.264, 1920×1080, 30 fps, duration within 0.1 s, one audio track, a sound-level band, black side bars, a balloon frame against StageRender's still, Cancel leaves no file and no temporary folder; timing on the release StageRender, never the Debug app). Check 11: DOM assertions in a headless WKWebView (card text and notice, one chapter per scene, Speed, "About this reel"). The numbers for timing and the sound band come from the first good run, with a margin, written in the check.
Source: AUTOCHECK-RESEARCH.md (AC4); AC1, D-0081

## [x] ac5-maker-get-more: Release checks for the reel maker and Get More Reels (AC5) {area: Release, tags: release, checks, opened: 2026-12-26, status: done, closed: 2026-12-26}
Closed: `release-checks.sh --only 12` and `--only 13` (D-0085). Check 12 downloads Ethan Frome through Get More Reels into the scratch store from a local list made from HouseStyle's copy, or from the real list with `--network`; check 13 makes, saves, checks and plays a maker reel with Robin saying "Good morning.". Each shown to fail with `RELEASE_CHECKS_BREAK`. Found: `get-more-download-flash`, `release-checks-pgrep-self`.
Check 13 from RM7's recipe (`--maker-new`, `--maker-add`, `--maker-save-as`, "No problems.", `StageRender --check`, reopened in the player); check 12 from P5's (`--get-more-download ethan-frome --hide-bundled ethan-frome --store <scratch>`, installed folder byte-identical to HouseStyle's). Against a local `--pack-list` in routine runs; against the real list only with `--network`, once per release.
Source: AUTOCHECK-RESEARCH.md (AC5); AC1, D-0081

## [x] ac6-release-layer-deck: The Release build's menus by Accessibility, and one deck for the owner (AC6) {area: Release, tags: release, checks, opened: 2026-12-26, status: done, closed: 2026-12-27}
Closed: `release-checks.sh --release-ui` (check R, D-0087) drives the Release check copy's real menus through Accessibility (`ReleaseCheck release-ui`, a Swift AX driver, not System Events: no Automation prompt): About's version, File ▸ Export Video…'s save panel and its defaults, then Cancel; Playback ▸ Reading Speed's tick; Step Through Words stopping at the first words. Without the Accessibility grant it is "not run" and asks nothing. `--deck` writes one Lightbox deck of every still and window shot into HouseStyle's `lightbox-decks/release-checks-<date>/`. The last line counts machine done, owner glance pending and not run. Checks 3, 4 and 8 (AC2's tests) now run in the runner too. Found: `open-reel-at-launch-no-window` (fix chunk OR1), `step-cue-hidden-from-accessibility`. Still to do, after the code is accepted (R11): `docs/manual-checks.md` and Help say which parts the machine does.
Source: AUTOCHECK-RESEARCH.md (AC6); AC1, D-0081

## [idea] isolated-appkit-keys: `--isolated` can't stop AppKit's own keys from the open and save panels {area: App, tags: debug, release, checks, opened: 2026-12-26}
The open and save panels (Add Reel…, Export Video…'s panel) and a few other AppKit parts write their own keys into the app's defaults domain (for example the last folder). `--isolated` can't route them; only the check copy's own bundle id keeps them out of the owner's file. The checks that open a real panel (AC4 to AC6) must run on the check copy, never on a copy with the real id.
AC3 saw the Catalogue window's split view write `NSSplitView Subview Frames main` and `SidebarNavigationSplitView…` into the check copy's own domain (removed at cleanup; the owner's domain unchanged). Window frames AppKit saves for a split view are another key `--isolated` doesn't route.
Source: AC1 audit, D-0081; AC3's report

## [idea] release-build-shared-folder: `release-build.sh` has one product folder for every worktree {area: Release, tags: release, opened: 2026-12-26}
`release-build.sh` always builds into `/Users/Shared/bss-release/derived`, so a release build in one worktree removes another's product (R11's 1.1.0 candidate sits there now). AC1 tested its `release-build.sh` change on a copy pointed at scratch for that reason. An `--out <folder>` option would let a chunk test without touching the candidate.
Source: AC1

## [x] library-remove-answered-unasked: Once, a launch-time Remove confirmation came back "Remove" with no click {area: App, tags: library, debug, checks, opened: 2026-12-26, status: done, closed: 2026-12-26}
Closed (LR1): the confirmation can't answer itself, in normal use or under the hooks; something outside the app pressed Remove in that one run. Evidence: an AppKit probe built like `askToRemove` (both `runModal` and the sheet, in an inactive shell-started app) waited every time until stopped; Cancel has the first focus, Space presses Cancel, Return does nothing, and only Tab to Remove then Space (keyboard navigation is on on this Mac), a click or an accessibility press chooses Remove. Nothing in Staged sends those before the driver's logged `check: click Remove`. Staged's own launch-time sheet, left alone 15 s on a scratch store, never answered (LR1 hand-back). A check window can become the active app when the one before it quits, so a person's typing or click on the Mac at that moment can reach it: see `release-checks-take-input`. No code changed. The comment in `askToRemove` ("only a click (or VoiceOver's press) removes") leaves out Tab and Space, which is the right Mac behaviour.
In one AC3 run (`RELEASE_CHECKS_BREAK=6`, the third step: `--library-ask-remove pack:house-stock` at launch), the log says `library: remove asked for pack:house-stock; Remove` about 2 s after launch, before the release checks' driver had looked or clicked anything, and the pack was removed. `Library.askToRemove` shows a sheet when `player.window` is set and otherwise calls `alert.runModal()`; at launch the window may not be set yet. Not reproduced: four more runs each showed the sheet and waited. Either the `runModal` path returned the second button by itself, or something outside clicked the sheet while windows were opening. Worth a look: whether `runModal` can be reached in normal use (Remove from Library… with no player window) and what it returns for an app that isn't active. Not fixed (a fix chunk, if real).
Source: AC3, logs of the break-6 run

## [idea] release-checks-take-input: A check window can take a person's typing or click while the checks run {area: Release, tags: release, checks, opened: 2026-12-26}
A shell-started check copy is usually not the active app, but it can become active when the app before it quits (seen in LR1's probe). A Tab then Space, or a click, from someone using the Mac then reaches its window; in one AC3 run that pressed the launch-time Remove sheet's Remove. `release-checks.sh` already says to run on a quiet Mac. Worth having: a line in its report when a check copy was ever the active app, or the driver logging `NSApp.isActive` with each step, so such a run is flagged rather than guessed at.
Source: LR1 (BACKLOG `library-remove-answered-unasked`)

## [idea] release-checks-click-picture: The step-through check clicks through the handler, not the mouse {area: Release, tags: release, checks, debug, opened: 2026-12-26}
A made-up mouse click never reaches SwiftUI's tap gesture in an app started from a shell, because that app is never the active one (D-0082), so check 9 calls the picture's click handler. AC6's System Events layer (with the owner's Accessibility grant) could click the picture for real.
Source: AC3, D-0082

## [idea] release-checks-catalogue-shot: The Catalogue window's shot draws the selection black and the inspector blank {area: Release, tags: release, checks, opened: 2026-12-26}
`cacheDisplay` doesn't draw the sidebar's selection material or, at the window's default size, show the inspector, so check 5's still is a weak glance. AC6's deck could use `screencapture -l <window>` (it needs Screen Recording for whatever runs it) or a wider window.
Source: AC3's report


## [x] release-checks-pgrep-self: The runner's refusal matched any command line that mentions a gate or Staged {area: Release, tags: release, checks, opened: 2026-12-26, status: done, closed: 2026-12-27}
Closed in AC6: the gate is matched as its own shell's first argument (`pgrep -f '^[^ ]*/?(ba|z)?sh [^ ]*scripts/gate\.sh( |$)'`) and the app by its process name (`pgrep -x Staged`). Tried against sample command lines: `/bin/bash scripts/gate.sh`, `bash ./scripts/gate.sh` and a gate with arguments match; a `zsh -c "while pgrep -f scripts/gate.sh …"` wait loop, `grep scripts/gate.sh` and `gate.sh.bak` don't. Left: a gate started from a folder whose path has a space, or with shell flags (`bash -x scripts/gate.sh`), isn't seen (the owner's checksums still guard the run).
`release-checks.sh` refused with `pgrep -f "scripts/gate.sh"` and `pgrep -f "Staged.app/Contents/MacOS/Staged"`, which match any process whose arguments hold that text: another session's shell that waits for the gate to end made the runner refuse with "a gate is running" while no gate ran. It only ever refused (the safe side), but it could hold the checks up for as long as such a loop ran.
Source: AC5's runs

## [x] get-more-download-flash: After a download installs, its row offers Download again for a moment {area: App, tags: packs, get-more, opened: 2026-12-26, status: done, closed: 2026-12-26}
Closed: GM1. `PackListModel.download` keeps the row at installing, and the download as the running one, until `recomputeOffers()` is in, so the row goes from "Checking…" straight to Installed and a second download can't start meanwhile. `testInstalledRowNeverOffersDownloadAgain` fails on the old code (the row drew Download, and a second download started) and passes now. `release-checks.sh --only 12`: pass, path downloading → installing → Installed, with no note of the flash.
`PackListModel.download` sets the row to `.idle` and then awaits `recomputeOffers()`, which reads the pack store on another task; until it returns, `offers[id]` is still `.download`, so the row shows **Download** again between "Checking…" and **Installed**. Release check 12 logged it for about 1.7 s on a busy Mac (`state … installing`, then `idle offer=download`, then `idle offer=installed-3`). A click in that moment would start a second download of a pack that is already installed (the store would then answer "already installed"). Fix: recompute the offers before the row goes idle, or keep the row at installing until they are in. Not fixed in AC5 (a fix chunk).
Source: AC5's check 12

## [idea] video-colour-tag: The exported video decodes as HDTV-tagged, a few steps from the player's colours under colour management {area: Export, tags: export, video, opened: 2026-12-26}
Found in AC4. `AVAssetImageGenerator` hands back Export Video's frames tagged HDTV (Rec. 709). Their numbers equal StageCore's still to a step or two, but drawn into sRGB under that tag every value moves by several steps (mean 9.5 of 255 against the still, no pixel more than 32 apart, Plan 9's trailer at 1080p). A colour-managed player may show the video slightly off the player's picture. Not looked into: whether `AssetSink` writes colour properties (primaries, transfer, matrix) at all, and what QuickTime and YouTube show. Check 10 compares the encoded numbers (`ExportCheck.frame`).
Source: AC4 hand-back, D-0084

## [idea] release-checks-refuse-before-folder: release-checks.sh makes its scratch folder before it refuses for a running app or the lock {area: Release, tags: release, checks, opened: 2026-12-26}
Found in AC4, while AC5 and LR1 ran their own copies: a refused run (a Staged app running, or another run's lock) has already made `--out` with its empty subfolders, so the same `--out` can't be used again ("the scratch folder is not empty"). Move the refusals before `mkdir`, or remove the empty folder on refusal.
Source: AC4 hand-back

## [idea] release-checks-shared-lock-wait: Parallel sessions' release-checks runs collide on the one lock and the one-Staged rule {area: Release, tags: release, checks, opened: 2026-12-26}
AC4, AC5 and LR1 each drive the check copy, and the runner (rightly) refuses while any Staged runs or another run holds the lock. Sessions wait by polling. A `--wait` flag that waits for the lock and a quiet minute would save each session its own loop; never a flag that skips the refusal.
Source: AC4 hand-back

## [x] rb3s-stagerender-moves: StageRender lists the moves it knows {area: Engine, tags: cli, house, opened: 2026-12-27, status: done, closed: 2026-12-27}
`StageKit.allMoves` is the one list of moves the check reads as written (25), and `StageRender --moves` prints it as `stagerender-moves/1` for HouseStyle's adaptation engine and ReelBacklot. HouseStyle's fallback has six more words that aren't moves Staged reads: leave, window, carry, put (not played yet; `house-carry-put`), pan (a shot) and land (a fly field).
Closed: RB3-S, D-0086; pending the PM's review.
Source: RB3-S brief, RB3A hand-back (HouseStyle D-0169)

## [idea] house-leave-window: House reels play `leave` and `window` (FORMAT-2 §4.2, §4.3) {area: Engine, tags: house, motion, opened: 2026-12-27}
FORMAT-2 §4 describes `leave` (out of a door) and `window` (at a window), but a house reel's check walks them or reads them as typos, so they aren't in `StageKit.allMoves`. When one is built it goes in the list first, and `StageRender --moves` tells HouseStyle. Related: `stg-house-spots` (the door and window places).
Source: RB3-S (D-0086)

## [x] open-reel-at-launch-no-window: Opening a reel while Staged isn't running shows no window {area: App, tags: player, launch, opened: 2026-12-27, status: done, closed: 2026-12-27}
Closed (OR1, D-0088): the cause was RM1's `ReelDocumentController` (`6a82132`): once it is the shared document controller, a file given at launch reaches its `openDocument(withContentsOf:)`, and SwiftUI opens no window. `openAnyFile` now opens the window when it isn't up, with SwiftUI's own `openWindow`. Check R now fails if a cold open shows no player window in 15 s.
Double-clicking a reel in Finder (or `open -a Staged x.reel`) with Staged not running starts the app, makes it frontmost with its menu bar, loads the reel into the player, and shows **no window**: Accessibility lists 0 windows and the window server 4 unnamed ones, none on screen. Nothing is logged after the reel loads (a Debug log ends at `open: open "Plan 9 from Outer Space · Trailer" with 2 scenes, 77.70 s; …`, and no `picture: draw` line follows). Launched with no file it shows All Reels; with the app already running, the same reel opens in the player at once. Seen on check copies of the Release and Debug builds and of the installed build, each on a fresh check domain (a new person's first double-click). Found by AC6's check R, which names it and then opens the reel into a running copy instead. Not fixed: the PM's fix chunk OR1, before 1.1.0.
Likely cause (read, not tested): one `Window("Staged", id: "main")` scene, `applicationShouldOpenUntitledFile` false, and `AppDelegate.application(_:open:)` handing the file to `openAnyFile`, which sets the player's reel and `onShelf = false` but never opens the scene's window; SwiftUI doesn't open a `Window` scene at launch when the launch brings files to open.
Source: AC6, check R; hand-back 2026-12-27-AC6

## [idea] step-cue-hidden-from-accessibility: The "Space ▸" cue is hidden from Accessibility {area: App, tags: player, accessibility, opened: 2026-12-27}
The step-through cue has `.accessibilityHidden(true)` (and an identifier, `stepThrough.cue`, that nothing can then find), so VoiceOver never says that the player is waiting for Space. AC6's check R reads the sign that goes with it instead: the Playback menu's first item reads "Next Words" exactly while the player holds. Worth deciding whether a VoiceOver user should hear the hold (an accessibility label, or an announcement when it holds).
Source: AC6, check R


## [idea] release-checks-display-sleep: A run on an idle Mac fails when the display sleeps {area: Release, tags: release, checks, opened: 2026-12-27}
In AC6's third full run the display turned off (25-minute display sleep, nobody at the Mac) during check 11. The Plan 9 page "painted no frames" and timed out, and Street Scene's page export didn't finish in 300 s (22 s in the run before). Rerun under `caffeinate -du`, check 11 passed. Worth having: the runner holds the display awake for its own run (`caffeinate -d -w $$`) and says so, or refuses to start when the display is asleep or the screen is locked.
Source: AC6's full runs

## [x] release-checks-video-temp-watcher: Check 10's temporary-folder watcher can miss a short cancelled export {area: Release, tags: release, checks, opened: 2026-12-28, status: done, closed: 2026-12-30}
In R12 (1.1.1), check 10 failed on a quiet Mac only with "no temporary folder was seen during the export, so its removal proves nothing": the cancelled full-length run lasted about 2.6 s (closed at 57%), and the watcher, which lists `NSIRD_Staged_*` every 0.2 s (`release-checks.sh`, check 10 part 3), logged nothing. Everything else in the check passed. On a loaded Mac the same watcher saw the folders, but the export's own 60 s stall guard stopped the first export. Worth having: poll faster (or watch the folder with an event stream), or make the cancel run long enough to be seen (a longer `--export-video-limit`, or close at a later point), so one run proves both that the folder exists and that it goes.
Closed: VT1b (D-0096). Check 10 now watches the working folder the Debug app logs (made, removed, fallback), and passes only if that folder was seen during the cancelled export and is gone after Cancel. 3 of 3 runs pass; the 10-cancel and 10-leave breaks each fail.
Source: R12 release checks, 2026-12-28; the PM's ruling

## [bug] bug-debuglog-write-race: The Debug log can lose a line written from two threads at once {area: Tool, tags: checks, opened: 2026-12-29}
`debugLog` (Debug builds only) seeks to the end of the `--log` file and writes, with no lock and without O_APPEND. Since VT1b, the export's worker thread logs its working folder through it while the main thread may log too, so two lines at the same moment can overwrite each other. If check 10's "working folder made" line were lost, the check would fail with "the log names no working folder": a false fail, never a false pass. Release builds don't log. Fix: open the log with O_APPEND, or a lock in `debugLog`. Read in code (VT1b's independent review); not seen happen.
Source: Sources/StagedApp.swift (debugLog); VT1b review, the PM's ruling 2026-12-29
