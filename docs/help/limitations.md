---
title: Limitations
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Limitations

Written for the next version of Staged (unreleased) on macOS 27.0.1. These limits apply to that version.

- **macOS:** Staged needs macOS 27 or later. It was checked on macOS 27.0.1.
- **How it ships:** there is no prebuilt download, so you build the app from its source. It is not signed with a developer ID and is not notarized.
- **Your files:** Staged reads the reel files you open. It does not change them. Adding a reel file copies it into Staged's own library, and removing it deletes only that copy. A house stock drawing stays if a reel uses it that the maker opened or saved (up to the last 100), that is in **Open Recent**, that was opened in the player, or that is open in a maker window. Staged can't see a reel it never opened, such as one written in a text editor, or one moved or renamed since; a drawing only such a reel uses goes with the removed reel file.
- **A small reel maker:** the app has a reel maker, but some things are still written as text, by hand or with a language model. The reel maker line below lists them.
- **The download list (unreleased):** **File ▸ Get More Reels…** shows only Big Shame Software's own list. You can't add another list. The list isn't on GitHub yet, so the window says there's no list. Staged fetches the list only while that window is open, never at launch or in the background. The list isn't signed: Staged trusts GitHub's HTTPS for it, then checks each download against the list's size and checksum, and against the usual reel file checks. The rows show no cover pictures.
- **Street Scene's rights:** the play is in the public domain in the United States only. Elsewhere, including the UK and the EU, it may be under copyright until the end of 2037. Check its status where you live before you share or show it.
- **Marked lines from off the picture:** the horns that mark a bigoted line go on the speaker's head, so a line spoken by someone off the picture can't be marked. A reel brings the speaker on screen instead, as Street Scene does.
- **Climbing and flying in your own reels:** house stock has no ladder and nothing that flies. The ladder and the flying saucer in the Catalogue window belong to house productions.
- **People in house stock:** eight, Robin and Kit and a household of six. Only Robin and Kit have variants, so two actors using the same household drawing look alike. The rest of a story's people can speak from off the picture.
- **Sound:** there is none.
- **The older reel format (`staging/1`):** no figure sits (a sit is drawn standing), the only sky object is a moon, the only thing to build is a house, and there is one dog look. Nothing brings a person out of a house again: in later night scenes outside that house, they still show in its lit window.
- **Web pages (unreleased):** **File ▸ Export as Web Page…** saves a reel to play, not to edit; nothing in the browser changes the reel. Only house-style reels export: The Cabin on the Cliff, The Last Roll and The Window use the older format and can't be saved as web pages yet (the menu item is greyed for them). A reel whose drawings carry a licence is refused, because Staged can't tell from a licence's words whether it allows sharing. The page needs Safari 16.4, Chrome 80, Firefox 113 or later, and shows one line saying so in an older browser. It was checked in Safari 27.0.1, Firefox 161.0.1 and Chromium on macOS 27.0.1. A long reel makes a big file: Street Scene in full is about 12 MB and took 8 to 10 minutes to save on our Mac.
- **The reel maker (unreleased):** **File ▸ New Reel** and **File ▸ Open in Reel Maker…** change the title, the scenes and their order, and a scene's place, time of day and name. They also put settings and interiors on the stage, and people, animals and vehicles with where they start and go. Timing is set on the timeline. They also set cards, the opening card, the credit and the rights notice, captions, horns, and a scene's camera and camera moves. A sled can coast down a slope with riders on it, but the maker draws no slope: the piece's drawing must have one, and house stock has none. Renaming a piece updates a coast's slope but not yet a sit's or climb's `on`, a take's `what` or a start's `on`; the **Check** list reports those. Still left to the reel's text: a camera's `fit` list and `pad`, cuts between shots, and any mark other than horns. **Use Numbers** replaces a fit camera with numbers, and house reels play only camera moves. A key the maker doesn't show is kept as written. The timeline has no pause for someone seated: lengthen their sit instead. There are no window targets, because house drawings have no window spots. A flying vehicle has no **Go to** target. Only house-style reels (`staging/2`) open in it. A reel inside a reel file or inside Staged is saved as a copy. A new reel draws from this Mac's drawings, so `StageRender --check` on the command line doesn't find its house stock unless the reel names a `catalogue` folder.
- **Keyboard:** the keys work only when the Staged window is active.
- **Small icon:** at 16 points the icon is only a blob. The curtain and spotlight cannot be made out.
- **Accessibility:** accessibility checks, such as reading the VoiceOver labels from outside the app, are deferred to version 2.0.
