---
title: Export a video
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Export a video

Written for the next version of Staged (unreleased) on macOS 27.0.1.

Staged can save one length of a reel as a video: an `.mp4` file that plays in QuickTime Player, in a browser, or on YouTube after you upload it yourself. The file is made on your Mac. Staged uploads nothing.

The video has no sound yet. The words are drawn into the picture as the player draws them, at the Standard reading speed, whatever speed you chose in Staged.

## Save a reel as a video

1. Play the reel, or in the library move the outline to its cover with the arrow keys.
2. Choose **File ▸ Export Video…**.

    You should see: a save panel. The name is the reel's title and the length, such as `Plan 9 from Outer Space (trailer).mp4`.

3. For a reel with more than one length, choose one under **Length**. It starts on the length you're watching, or on the trailer. A video holds one length.
4. Under **Size**, choose **1080p (1920 × 1080)** or **720p (1280 × 720)**. 1080p is the default.
5. Choose where to save it, and click **Save**.

    You should see: a small window, **Export Video**, with a progress bar and **Cancel**. Plan 9's trailer took about 15 seconds at 1080p. Plan 9 in full, 67 minutes of video, took about 9 minutes on our Mac and made a 254 MB file. You can keep using Staged while it works. **Cancel** stops it and leaves no file behind.

6. When it's done, the window says **Saved**, with the video's length and size.
    - **Show in Finder** shows the file.
    - **Done** closes the window.

## What's in the file

- One H.264 video track, 30 frames a second, at the size you chose. 1080p is about 4 MB a minute.
- The house frame fills the height. Its sides are plain black bars, because the frame is narrower than a widescreen video. Nothing is cropped or stretched.
- Every scene with its balloons, captions and title cards, and the reel's opening card and rights notice.
- No sound and no subtitles track. No name, file path or anything about your Mac goes in; like any video file, it records the date and time it was made.

## Before you share

- Some reels have a rights notice. Read it first. Street Scene is in the public domain in the United States only; elsewhere it may still be under copyright until the end of 2037.
- A reel whose drawings carry a licence of their own can't be exported. Staged shows the licence's words and saves nothing.

## From the command line

`StageRender --export-video <reel or pack> [--length L] [--height 720|1080] [-o file]` makes the same kind of video. A reel file with no `--length` starts on its trailer.

## If this didn't work

- **Export Video… is greyed, with "This older kind of reel can't be saved as a video yet."** The Cabin on the Cliff, The Last Roll and The Window use the older reel format. Only house-style reels export in this version.
- **"This reel can't be exported as a video: its drawings carry a licence, …"** See "Before you share" above.
- **"Staged stopped: the video writer stopped taking frames for 60 s"**: the Mac's video encoder stopped answering. Nothing is left behind; try again.
- **The save failed**: Staged couldn't write in that folder. Try your Documents folder. Nothing half-written is left behind.
