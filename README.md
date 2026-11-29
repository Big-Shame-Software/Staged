# Staged: play a reel, one scene at a time

![Big Shame Software](Resources/brand/mark.png)

Filed under: Graphics, Generative and Fractal

Staged plays reels, one scene at a time, and it can open reel files of your own. A reel can be built from any source: a silent film, a comic, a book, or something you made up. It is source only: there is no prebuilt download, so build it yourself before you invest any time. It needs macOS 27.0 or later and Xcode 27.2 (the version it was built and tested with; earlier Xcode 27 releases may work but weren't tried).

The first reel is an original based on Chaplin's *The Gold Rush* (1925 cut). It has its own names and title, and it uses no frames from the film.

## What it does

- Plays the bundled reel scene by scene, with a reel list and a scene list, each with its title.
- Plays and pauses, moves between scenes, scrubs through the film, and changes the speed (0.5× to 4×) and the shot.
- Opens your own reel files (`.reel` and plain `.json` reels) from the File menu, by dragging them onto the window, or from the Dock or Finder.
- Remembers the reel you were on, the time and the shot, and the window's size. It returns to that point paused.
- Plays night skies with a moon that crosses the reel, houses built stroke by stroke, a dog, birds, smoke, and going indoors.
- Includes a **Make your own reel** guide, in the app's Help and in [docs/MAKING-A-REEL.md](docs/MAKING-A-REEL.md). It covers cast blocks, which set what each person looks like.

## Tests

The unit tests live in the reel engine. From the Staged folder, run:

```bash
cd StageCore && swift test
```

## What it doesn't do yet

- It does not change your files. It reads the reel files you open.
- It has three bundled reels: *The Cabin on the Cliff*, and two examples under **Examples**, *The Last Roll* and *The Window*. There is no reel editor.
- It has no sound.
- It is not signed with a developer ID and is not notarized.
- The 16 pt icon is only a blob: the curtain and spotlight don't read at that size.
- Accessibility checks, such as the VoiceOver labels, are deferred to 2.0.
- The keys work only when the Staged window is active.

## Use

1. Open Staged.
   - You should see: the first reel, *The Cabin on the Cliff*, in the list on the left, and its first scene in the window.
2. Press **Space**.
   - You should see: the scene plays, and the button reads **Pause**.
3. Choose **File ▸ Open…**, then choose a `.reel` or `.json` file.
   - You should see: the file appears under **Opened**, with its first scene shown, paused.

Staged's own Help is under **Help ▸ Staged Help**.

![The Staged window playing The Window: a night sky with a crescent moon over a house with a smoking chimney, a dog, and someone at the door. The reel list shows the bundled reel and two examples, above the scene list and playback controls.](docs/screenshots/main-window.png)

## Requirements

- macOS 27.0 or later.
- Xcode 27.2 (the version it was built and tested with; earlier Xcode 27 releases may work but weren't tried).
- [XcodeGen](https://github.com/yonaskolb/XcodeGen), to regenerate the Xcode project from `project.yml`.

## Build

```
xcodegen generate
open Staged.xcodeproj
```

Build the **Staged** scheme in Xcode. There's nothing to set up for signing: the project uses an ad hoc signature, the kind every Mac app needs just to run, with no developer account. Staged is never signed with a developer ID or notarized. No prebuilt binaries are published.

Versioning follows Semantic Versioning, adapted for Mac apps; see [CHANGELOG.md](CHANGELOG.md).

## How to help

Please open an issue. The most useful report says what you opened, what you expected, and what happened, with the message the app showed if there was one.

This repository does not take pull requests. Outside commits would break its bot-only, UTC commit rule, and they would need public-domain dedications.

## Credits and thanks

- The bundled reel, *The Cabin on the Cliff*, is after Charles Chaplin's *The Gold Rush* (1925). It uses its own drawings and characters, and no frames, music or likenesses from the film.
- The feedback menus come from the Big Shame Software Gadgets package, vendored under `Packages/Gadgets`.
- AI disclosure: written with Claude (Claude Code). No other AI models were used, and never Grok.

## Licence

Public domain, via the [Unlicense](LICENSE).

---

N©! Big Shame Software 2026. Public domain, via the [Unlicense](LICENSE).

a Big Shame Software app
