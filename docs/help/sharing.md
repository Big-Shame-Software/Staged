---
title: Sharing a reel as a web page
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Sharing a reel as a web page

Written for the next version of Staged (unreleased) on macOS 27.0.1.

Staged can save a reel as one web page: a single `.html` file that plays the reel in a browser, with no Staged needed. The file is made on your Mac. Staged uploads nothing and keeps no copy anywhere else. You send the file however you like, or not at all.

## Save a reel as a web page

1. Play the reel, or in the library move the outline to its cover with the arrow keys.
2. Choose **File ▸ Export as Web Page…** or press **⇧⌘E**. In the library you can also right-click a cover and choose **Export as Web Page…**.

    You should see: a save panel. The name is the reel's title with `.html` on the end.

3. For a reel with more than one length, choose under **Lengths**. It starts on the trailer, and on the length you're watching too if that's another one, such as **The trailer and the summary**. A reel with no trailer starts on its first length.
    - **All 4 lengths, with a chooser in the page** puts every length in the one file. The page has a **Length** menu.
    - **Only the trailer** (or another length) puts just that length in the file, which makes it smaller.
4. Choose where to save it, and click **Save**.

    You should see: a small window, **Export as Web Page**, with a progress bar and **Cancel**. A short reel takes a few seconds. Street Scene in full, nearly three hours, took 8 to 10 minutes on our Mac. You can keep using Staged while it works. **Cancel** stops it and leaves no file behind.

5. When it's done, the window says **Saved** and the file's name and size.
    - **Show in Finder** shows the file.
    - **Share…** opens the Mac's own share menu (AirDrop, Messages, Mail and so on). Nothing is sent unless you pick one of those.
    - **Done** closes the window.

## What's in the file

- The reel's drawings and every scene, with its balloons, captions and title cards.
- The reel's opening card and its rights notice, shown first, as in the app. Street Scene's notice and content note always come with it.
- The red horns that mark a bigoted line, on the speaker's head and on their balloon.
- **About this reel**: the reel's title, its credit and its rights notice.
- The lettering's typeface, Courier Prime, and its licence, the SIL Open Font License 1.1.
- One line about the app: "Made with Staged 1.0".

Nothing else goes in. There is no file path, user name, Mac name, date or tracking in the file. The page makes no network requests: it doesn't ask for anything from the internet, and it plays with Wi-Fi off.

Sizes we measured: Plan 9's trailer is about 0.3 MB. Street Scene in full is about 12 MB.

## Play the page

Open the file in a browser: double-click it, or drag it onto a browser window.

- **Play** and **Pause**: the button, or **Space**.
- The bar under the picture moves through the reel. Its red ticks are the chapters, one for each scene.
- **Chapter** lists every scene by name, with the time it starts. The two buttons beside **Play** go to the previous and next chapter. **[** and **]** do the same, and **←** and **→** move 5 seconds.
- **Speed**: 0.5×, 0.75×, 1×, 1.5× or 2×. The page plays the words at Staged's Standard reading speed, whatever you chose in Staged.
- **Length**: shown only when the file has more than one length.
- **About this reel**: the credit, the notice and the typeface's licence.

The page needs a browser from 2023 or later: Safari 16.4, Chrome 80, Firefox 113 or later. An older browser shows one line saying so instead of the reel.

## Share the reel file itself

For someone who has Staged, you can send the reel file instead: the `.stagedreel` they can add to their library.

1. Play the reel, or in the library move the outline to its cover with the arrow keys.
2. Choose **File ▸ Share Reel File…**, or right-click the cover and choose **Share Reel File…**.

    You should see: a window that names the reel file, with **Show in Finder**, **Share…** and **Done**.

The file goes exactly as it is stored: Staged doesn't rewrite it or send it anywhere, and only a share target you choose sends it. For a reel you added, that's the copy in your library; for a reel that comes with Staged, its own file in the app; for a reel you opened from a file, that file. A reel whose drawings carry a licence can't be shared this way either.

## Before you share

- Some reels have a rights notice. Read it first. Street Scene is in the public domain in the United States only; elsewhere it may still be under copyright until the end of 2037.
- A reel whose drawings carry a licence of their own can't be exported. Staged shows the licence's words and saves nothing, because it can't tell from those words whether sharing is allowed.

## If this didn't work

- **Export as Web Page… is greyed, with "This older kind of reel can't be saved as a web page yet."** The Cabin on the Cliff, The Last Roll and The Window use the older reel format. Only house-style reels export in this version, but **Share Reel File…** still works for them.
- **"This reel can't be exported as a web page: its drawings carry a licence, …"** See "Before you share" above.
- **The page shows "This page needs a newer browser to play"**: open it in a current Safari, Chrome or Firefox.
- **The save failed**: Staged couldn't write in that folder. Try your Documents folder. Nothing half-written is left behind.
