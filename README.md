# Staged: play a reel, one scene at a time

![Big Shame Software](Resources/brand/mark.png)

Filed under: Graphics, Generative and Fractal

Staged plays reels, one scene at a time: drawn productions with people who walk, sit, drive, climb and talk in speech balloons. A reel can be built from any source: a silent film, a comic, a book, a play, or something you made up. Version 1.0, "City Street", comes with two reels in the house style: *Plan 9 from Outer Space*, and Elmer Rice's 1929 play *Street Scene*. The source since then adds **File ▸ Get More Reels…**, whose first download is Edith Wharton's 1911 novel *Ethan Frome*; its opening card warns that the story includes a suicide attempt. It is source only: there is no prebuilt download, so build it yourself before you invest any time. It needs macOS 27.0 or later and Xcode 27.2 (the version it was built and tested with; earlier Xcode 27 releases may work but weren't tried).

*Street Scene* is in the public domain in the United States, and may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show it.

## What it does

- Opens on a library of reels, each with a cover, and plays the one you choose. A reel can come in up to four lengths (trailer, summary, abridged and full), and says which ones give the ending away.
- Comes with *Plan 9 from Outer Space* and *Street Scene*, each in four lengths, a **House stock** sampler, and Staged's own three reels in their older look. In the source since 1.0, *Ethan Frome* (content warning: a suicide attempt), also in four lengths, is a download from **File ▸ Get More Reels…**.
- Plays house reels with motion: people walk, sit, take and give things, and climb ladders; cars drive, park and pick people up; a saucer flies and lands; the camera pans. Lines show in speech and thought balloons, with title cards and captions.
- Marks a bigoted line with red horns on the speaker, and shows a reel's rights notice on its opening card.
- Shows every drawing that comes with it in **Window ▸ Catalogue**, with the ID to use in a reel of your own.
- Adds reel files (`.stagedreel`) to the library, after checking them, and removes them again.
- Opens your own reel files (`.reel` and plain `.json` reels) from the File menu, by dragging them onto the window, or from the Dock or Finder.
- Plays and pauses, moves between scenes, scrubs, and changes the speed (0.5× to 4×) and the shot. It remembers where you were.
- Saves a house-style reel as one web page (**File ▸ Export as Web Page…**) that plays offline in a browser, with chapters and speeds. The file is made on your Mac and nothing is uploaded; you send it however you like.
- Includes a **Make your own reel** guide, in the app's Help and in [docs/MAKING-A-REEL.md](docs/MAKING-A-REEL.md). It comes with a prompt for having a language model write a reel ([docs/LLM-REEL-PROMPT.md](docs/LLM-REEL-PROMPT.md)). Help also has a page on how *Street Scene* was made.

## Tests

The unit tests live in the reel engine. From the Staged folder, run:

```bash
cd StageCore && swift test
```

## What it doesn't do yet

- There is no reel maker: you write a reel as a text file, by hand or with a language model, and check it with `StageRender --check`.
- Version 1.0 has no list of reels to download: reels come with the app, or you add a reel file you have. The source since then has **File ▸ Get More Reels…**, with one reel so far, *Ethan Frome*.
- It does not change your files. It reads the reel files you open, and keeps its own copy of a reel file you add.
- House stock has eight people, but no ladder or flying drawing for reels of your own.
- It has no sound.
- The web page export plays the reel only: you can't edit it in the browser. Only house-style reels export, and a reel whose drawings carry a licence is refused.
- It is not signed with a developer ID and is not notarized.
- The 16 pt icon is only a blob: the curtain and spotlight don't read at that size.
- Accessibility checks, such as the VoiceOver labels, are deferred to 2.0.
- The keys work only when the Staged window is active.

## Use

1. Open Staged.
   - You should see: the library, a shelf of reel covers.
2. Click the cover of **Plan 9 from Outer Space**.
   - You should see: its four lengths, with their running times. The trailer is chosen.
3. Press **Return**.
   - You should see: the trailer plays in the player. Press **Space** to pause it, and click **Library** to go back.

Staged's own Help is under **Help ▸ Staged Help**.

![The Staged library: a shelf of six reel covers, House stock, Plan 9 from Outer Space, Street Scene, The Cabin on the Cliff, The Last Roll and The Window, each with the lengths it has. The sidebar has All Reels, Added and Comes with Staged.](docs/screenshots/library.png)

![Choosing a length of Street Scene: Trailer, 1 min 59 s, No spoilers; Summary, Abridged and Full, each marked Shows the ending, with Cancel and Play Trailer buttons.](docs/screenshots/lengths.png)

![Street Scene's abridged length playing a marked line. A woman on a tenement sidewalk says a bigoted line about Jews in a speech balloon; two small red horns sit on her head and on her balloon, which has a red ring. The player shows the scene list and playback controls.](docs/screenshots/street-scene-marked.png)

![The Catalogue window, showing House stock's settings: an ash can, a fire hydrant, a lamp post, old cars and vans and more. The old taxi is chosen, shown larger with its ID, stock/settings/old-taxi, a Copy ID button, its kind and its size.](docs/screenshots/catalogue.png)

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

Giving money is optional and unlocks nothing. If you'd like to anyway, the Bitcoin address is under **Support** on the [Big Shame Software profile](https://github.com/Big-Shame-Software).

## Credits and thanks

- *Street Scene* is adapted from the 1929 play by Elmer Rice (Samuel French, New York, 1929), which is in the public domain in the United States. Its notice: "Adapted from *Street Scene* (1929) by Elmer Rice, which is in the public domain in the United States. It may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show this reel." How the reel was made, with every cut, respelling and marked line, is in Help ▸ How we made Street Scene.
- The play's text comes from English Wikisource's transcription, "Street Scene (1929)", proofread and validated by Wikisource's volunteers. Wikisource's site text is under CC BY-SA 4.0.
- *Plan 9 from Outer Space* is drawn in the house style from the public-domain film, with drawings of its own.
- *Ethan Frome* is adapted from Edith Wharton's 1911 novel, which is in the public domain. Its text comes from Project Gutenberg (ebook #4517), checked against the 1911 Scribner first printing. It has drawings of its own.
- The lettering in balloons, cards and captions is Courier Prime, which comes with the app under the SIL Open Font License 1.1 (`StageCore/Sources/StageCore/Fonts/OFL.txt`).
- The drawings are in Big Shame Software's house style, made for these reels.
- The bundled reel, *The Cabin on the Cliff*, is after Charles Chaplin's *The Gold Rush* (1925). It uses its own drawings and characters, and no frames, music or likenesses from the film.
- The feedback menus come from the Big Shame Software Gadgets package, vendored under `Packages/Gadgets`.
- AI disclosure: written with Claude (Claude Code). No other AI models were used, and never Grok.

## Licence

Public domain, via the [Unlicense](LICENSE).

---

N©! Big Shame Software 2026. Public domain, via the [Unlicense](LICENSE).

a Big Shame Software app
