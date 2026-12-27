---
title: Getting more reels
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# Getting more reels

Written for the next version of Staged (unreleased) on macOS 27.0.1.

Staged can download reels that don't come with the app from a list that Big Shame Software keeps on GitHub. Staged doesn't fetch the list on its own. It asks for it only when you open the window below, and only while that window is open.

The list has one reel so far: *Ethan Frome*, from Edith Wharton's 1911 novel, drawn in the house style. It's a 265 KB download in four lengths: **Trailer** (1 min 45 s), **Summary** (10 min 12 s), **Abridged** (54 min 47 s) and **Full** (1 h 8 min 14 s). The characters speak lines from the book, and the narrator's telling shows as captions. Its opening card carries a content warning: "Content warning: this story includes a suicide attempt." The scene cuts away before the sled reaches the tree, and nothing shows the crash.

## Download a reel

1. Choose **File ▸ Get More Reels…**.

    You should see: a window, **Get More Reels**, that says **Fetching the list from GitHub…**, then one row for each reel on the list. A row gives the reel's title and credit, the download's size, and its lengths with their running times.

2. Click **Download** on a reel's row.

    You should see: a progress bar and **Cancel** on that row, then **Checking…** while Staged checks the file, then **Installed**. The reel is now on your shelf under **Added**, the same as a reel file added with **File ▸ Add Reel…**.

3. Close the window when you're done. Closing it stops any download that's still running.

## Remove a downloaded reel

A downloaded reel is removed like any reel under **Added**: right-click its cover and choose **Remove from Library…** (see [Your library](library.html)). To have it back, download it again.

A reel of your own keeps working without *Ethan Frome*. The house stock drawings it uses come with Staged. The reel maker doesn't offer *Ethan Frome*'s own drawings, such as its people, its farmhouse and its slope. If you wrote one of those into a reel by hand, the scene that uses it can't be drawn until you download *Ethan Frome* again.

## What the button on a row means

- **Download:** the reel isn't in your library.
- **Update to Version N:** you have an older version. The new one replaces it, as adding a newer reel file does.
- **Installed:** you have this version, or a newer one.
- **Comes with Staged:** the app already has this version, or a newer one.
- **Needs Staged N:** the reel needs a newer Staged than yours.

## When a download fails

The row says what went wrong, with **Try Again**. Nothing is installed from a download that fails a check, and your library stays as it was.

- **The download didn't match the list.** Its size or its checksum differs from what the list says. The file may have been damaged on the way, or changed since the list was made. Try again later.
- **The reel file is unsafe or damaged.** Staged looks inside the download before and after unpacking it. It refuses a file that holds links, that would write outside its own folder, or that is too big (over 200 MB or 5,000 files).
- **Staged didn't add the reel.** The reel file failed the same checks as a reel file you add yourself (**File ▸ Add Reel…**). The row lists the reasons.
- **Staged couldn't get the list.** The Mac is offline, or GitHub didn't answer. Click **Try Again**, or **Refresh** in the toolbar.

## What Staged sends

- Nothing at launch, and nothing in the background.
- When the window opens, one request for the list, to GitHub.
- When you click **Download**, one request for that file.
- No cookies, no account, and nothing about you or what you watch. GitHub sees the requests, as with any download.
- Everything goes over HTTPS.

The list isn't signed. Staged trusts GitHub's HTTPS for the list, then checks each download against the list's size and checksum, and against the reel file checks.
