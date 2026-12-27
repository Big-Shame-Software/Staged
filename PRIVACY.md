# Staged privacy policy

Written for Staged 1.1.0. Staged collects nothing about you. There is no account, no analytics, no crash reporting, no ads and no update check. We wouldn't know what to do with the data anyway.

## What goes over the network

Only **File ▸ Get More Reels…** uses the network.

- When that window opens, Staged asks GitHub for Big Shame Software's reel list. Refresh and Try Again ask again.
- When you click to download a reel, Staged fetches that reel file from GitHub.
- It asks only while the window is open: never at launch and never in the background. Closing the window stops what it started.
- It talks only to `github.com` and `githubusercontent.com` over HTTPS, and refuses any other address, redirects included.
- Each request sends no cookies, stores none and keeps no cache. It names the app as "Staged", with no version. GitHub sees the request and your IP address, as with any download.

Nothing else in Staged opens a connection. Exported web pages and videos are made on your Mac and are not uploaded. **Share…** and **Share Reel File…** hand a file to the Mac's share menu, and only a target you pick sends it.

## What stays on your Mac

- **The library:** reels you add and reels you download go in `~/Library/Application Support/Staged`. Removing one deletes only that copy.
- **Covers:** drawn covers are kept in `~/Library/Caches`, under Staged's bundle ID.
- **Settings and memory:** Staged's preferences hold the reel you had open, the time and shot, the speeds, the window's size and the length you chose for each reel. They also hold the paths of reel files you opened in the player or the reel maker (the last 100 for the reel maker). Open Recent is macOS's own list.
- **Work in progress:** a download or a video export works in a temporary folder, and a web page export in a hidden `.part` file beside the file you chose. Each is deleted or moved into place when it finishes or fails.

## Your own files

Staged reads the reel files you open and does not change them, with these exceptions, each one something you asked for:

- **Save in the reel maker** writes over the reel you opened in it. A reel inside a reel file or inside Staged is only ever saved as a copy. There is no autosave.
- **Export as Web Page…** and **Export Video…** write a new file where you choose.
- **Help ▸ Report a Problem…** and **Suggest an Idea…** don't send anything. They save your note, with the app's version and macOS version, into a `.statusque` folder inside a folder you choose, which must hold Staged's source (`project.yml` or `Staged.xcodeproj`). A screenshot of the window behind is added only if you tick the box. If that folder is a git repository, Staged also adds `.statusque/` to its `.git/info/exclude` file so the notes stay out of commits.

## Contact

Questions go to [GitHub issues](https://github.com/Big-Shame-Software/Staged/issues). There's no email, and no one to call.

---

N©! Big Shame Software 2026. Public domain, via the [Unlicense](LICENSE).
