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

The video has a quiet background sound that suits each scene's place: wind and birds in open country, cars on a street, a low room tone indoors. Staged makes it on your Mac from noise and tones. It isn't a recording, and there's no speech or music. The words are drawn into the picture as the player draws them, at the Standard reading speed, whatever speed you chose in Staged.

## Save a reel as a video

1. Play the reel, or in the library move the outline to its cover with the arrow keys.
2. Choose **File ▸ Export Video…**.

    You should see: a save panel. The name is the reel's title and the length, such as `Plan 9 from Outer Space (trailer).mp4`.

3. For a reel with more than one length, choose one under **Length**. It starts on the length you're watching, or on the trailer. A video holds one length.
4. Under **Size**, choose **1080p (1920 × 1080)** or **720p (1280 × 720)**. 1080p is the default.
5. **Sound** is on. Turn it off for a silent video.
6. Choose where to save it, and click **Save**.

    You should see: a small window, **Export Video**, with a progress bar and **Cancel**. Plan 9's trailer took about 15 seconds at 1080p. Plan 9 in full, 67 minutes of video with sound, took about 9 minutes on our Mac and made a 334 MB file (254 MB without sound). You can keep using Staged while it works. **Cancel** stops it and leaves no file behind.

7. When it's done, the window says **Saved**, with the video's length and size.
    - **Show in Finder** shows the file.
    - **Done** closes the window.

## What's in the file

- One H.264 video track, 30 frames a second, at the size you chose. 1080p is about 4 MB a minute.
- With **Sound** on, one AAC sound track, 48 kHz stereo, as long as the video. It adds about 1.2 MB a minute. With **Sound** off there's no sound track at all.
- The house frame fills the height. Its sides are plain black bars, because the frame is narrower than a widescreen video. Nothing is cropped or stretched.
- Every scene with its balloons, captions and title cards, and the reel's opening card and rights notice.
- No subtitles track. No name, file path or anything about your Mac goes in; like any video file, it records the date and time it was made.

## The background sound

- Each scene's sound comes from its place: whether it's open country, a street or a room, the time of day, and any rain or snow. Open country has wind, with birds by day and crickets at night. A street has passing cars. A room has a low room tone, and a lamp hum when it's lit. Rain, thunder and falling snow add their own sound.
- It's kept quiet on purpose, about 30 dB under the loudest a video can be, and every scene is levelled to about the same loudness, indoors and out. It never gets loud enough to distort.
- At each cut the sound crossfades over a second and a half. It fades in over the first 2 seconds and out over the last 2.
- The same reel always makes the same sound.
- Staged only knows a place's kind, not what it is. A plane's cockpit sounds like any dim room, and a snowy village street gets passing cars. See Limitations.

## Before you share

- Some reels have a rights notice. Read it first. Street Scene is in the public domain in the United States only; elsewhere it may still be under copyright until the end of 2037.
- A reel whose drawings carry a licence of their own can't be exported. Staged shows the licence's words and saves nothing.

## From the command line

`StageRender --export-video <reel or pack> [--length L] [--height 720|1080] [--no-sound] [-o file]` makes the same kind of video. `--no-sound` makes it silent. A reel file with no `--length` starts on its trailer.

## If this didn't work

- **Export Video… is greyed, with "This older kind of reel can't be saved as a video yet."** The Cabin on the Cliff, The Last Roll and The Window use the older reel format. Only house-style reels export in this version.
- **"This reel can't be exported as a video: its drawings carry a licence, …"** See "Before you share" above.
- **"Staged stopped: the video writer stopped taking frames for 60 s"**: the Mac's video encoder stopped answering. Nothing is left behind; try again.
- **The save failed**: Staged couldn't write in that folder. Try your Documents folder. Nothing half-written is left behind.
