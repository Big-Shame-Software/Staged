// ReleaseCheck release-ui: the Release build's real menus, driven from outside through the system's Accessibility (AC6).
// The Release product has no launch hooks (they are all `#if DEBUG`), so this is the one way to choose its real menu
// items: it opens the check copy with a reel and presses the items the way VoiceOver would.
//   ReleaseCheck release-ui <Staged.app> <reel> --home <dir> --shots <dir> [--app-log <file>] [--break about|panel|speed|step|grant]
// It needs the Accessibility permission for the app that runs it (Terminal, or the Claude app). It never asks for it:
// `AXIsProcessTrustedWithOptions` is called with the prompt off, and without the grant it opens nothing and exits 3
// ("not run"). Window shots need Screen Recording too; without that they are left out and the verdict says so.
// It opens the copy with `open` (LaunchServices), as Finder does. The copy runs with CFFIXED_USER_HOME set to <home>, so its Application Support (the pack store, which has no
// bundle id in its path and no --store in Release), caches and saved state go there, never into the owner's.
// Exit 0 pass, 1 fail, 2 usage, 3 not run.
import AppKit
import ApplicationServices
import CoreGraphics

private func ax(_ e: AXUIElement, _ a: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
private func axString(_ e: AXUIElement, _ a: String) -> String? { ax(e, a) as? String }
private func axKids(_ e: AXUIElement) -> [AXUIElement] { (ax(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }
private func axRole(_ e: AXUIElement) -> String { axString(e, kAXRoleAttribute) ?? "" }
private func axTitle(_ e: AXUIElement) -> String { axString(e, kAXTitleAttribute) ?? "" }
private func axEnabled(_ e: AXUIElement) -> Bool { (ax(e, kAXEnabledAttribute) as? Bool) ?? false }
/// Every element under `root`, breadth first, at most `limit` of them.
private func axAll(_ root: AXUIElement, limit: Int = 4000) -> [AXUIElement] {
    var out: [AXUIElement] = [], queue = [root]
    while !queue.isEmpty && out.count < limit {
        let e = queue.removeFirst()
        out.append(e)
        queue += axKids(e)
    }
    return out
}
private func axFind(_ root: AXUIElement, _ test: (AXUIElement) -> Bool) -> AXUIElement? { axAll(root).first(where: test) }
private func axPress(_ e: AXUIElement) -> Bool { AXUIElementPerformAction(e, kAXPressAction as CFString) == .success }
/// Polls `f` every 0.2 s for at most `seconds`.
private func waitFor<T>(_ seconds: Double, _ f: () -> T?) -> T? {
    let end = Date().addingTimeInterval(seconds)
    repeat {
        if let v = f() { return v }
        Thread.sleep(forTimeInterval: 0.2)
    } while Date() < end
    return nil
}

private struct Menus {
    let app: AXUIElement
    var bar: AXUIElement? { ax(app, kAXMenuBarAttribute).map { $0 as! AXUIElement } }
    /// The menu items under a menu bar title, following submenus: ["Playback", "Reading Speed"].
    func items(_ path: [String]) -> [AXUIElement] {
        guard let bar, var holder = axKids(bar).first(where: { axTitle($0) == path[0] }) else { return [] }
        for name in path.dropFirst() {
            guard let menu = axKids(holder).first(where: { axRole($0) == kAXMenuRole }),
                  let next = axKids(menu).first(where: { axTitle($0) == name }) else { return [] }
            holder = next
        }
        guard let menu = axKids(holder).first(where: { axRole($0) == kAXMenuRole }) else { return [] }
        return axKids(menu).filter { axRole($0) == kAXMenuItemRole }
    }
    func item(_ path: [String]) -> AXUIElement? { items(Array(path.dropLast())).first(where: { axTitle($0) == path.last! }) }
    /// The app menu is the first menu bar item after the Apple menu; its title is the app's name.
    func appMenuItem(_ title: String) -> AXUIElement? {
        guard let bar, axKids(bar).count > 1 else { return nil }
        let appTitle = axTitle(axKids(bar)[1])
        return item([appTitle, title])
    }
    static func ticked(_ e: AXUIElement) -> Bool { !(axString(e, kAXMenuItemMarkCharAttribute) ?? "").isEmpty }
}

func runReleaseUI(_ args: [String]) -> Never {
    var rest = args
    guard let home = take("--home", &rest), let shots = take("--shots", &rest) else { usage() }
    let spoil = take("--break", &rest)
    let logPath = take("--app-log", &rest) ?? (shots + "/release-ui-app.log")
    guard rest.count == 2 else { usage() }
    let appPath = rest[0], reel = rest[1]

    // 1. the grant: asked about without the system's prompt, so nothing ever pops up for the owner
    let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
    // --break grant takes this path as if the grant were missing (the "not run" report, shown without revoking anything)
    guard AXIsProcessTrustedWithOptions([promptKey: false] as CFDictionary), spoil != "grant" else {
        print("release-ui: NOT RUN: needs the one-time Accessibility grant: System Settings ▸ Privacy & Security ▸ Accessibility ▸ \(responsibleApp())")
        exit(3)
    }
    let canShoot = CGPreflightScreenCaptureAccess()   // never CGRequestScreenCaptureAccess: that would prompt

    guard let info = NSDictionary(contentsOfFile: appPath + "/Contents/Info.plist"),
          let version = info["CFBundleShortVersionString"] as? String, let build = info["CFBundleVersion"] as? String
    else { verdict("release-ui", ["cannot read \(appPath)/Contents/Info.plist"], pass: "") }

    // 2. the check copy, opened as Finder opens it (LaunchServices, `open`), with no Debug hooks. First as a person's
    // double-click on a reel does with Staged not running: the player's window must show that reel in 15 s, or R fails
    // (OR1; before its fix no window showed at all). Then launched with no file, and the reel opened into it.
    FileManager.default.createFile(atPath: logPath, contents: nil)
    let appURL = URL(fileURLWithPath: appPath).standardizedFileURL
    let bundleID = info["CFBundleIdentifier"] as? String ?? ""
    func running() -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .first(where: { $0.bundleURL?.standardizedFileURL.path == appURL.path })
    }
    func launch(_ files: [String], fresh: Bool) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = (fresh ? ["-n", "--env", "CFFIXED_USER_HOME=\(home)", "--stdout", logPath, "--stderr", logPath] : [])
            + ["-a", appPath] + files + (fresh ? ["--args", "-ApplePersistenceIgnoreState", "YES"] : [])
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }
    func quit(_ a: NSRunningApplication) {
        let m = Menus(app: AXUIElementCreateApplication(a.processIdentifier))
        if let q = m.appMenuItem("Quit Staged") { _ = axPress(q) }
        if waitFor(10, { a.isTerminated ? true : nil }) == nil { a.forceTerminate(); _ = waitFor(5, { a.isTerminated ? true : nil }) }
    }
    func axWindows(_ pid: pid_t) -> [AXUIElement] { (ax(AXUIElementCreateApplication(pid), kAXWindowsAttribute) as? [AXUIElement]) ?? [] }
    var problems: [String] = [], said: [String] = []
    if running() != nil { verdict("release-ui", ["a copy at \(appPath) is already running"], pass: "") }

    // 2a. the cold open: the reel given at launch
    if !launch([reel], fresh: true) { verdict("release-ui", ["open could not start the Release copy with the reel"], pass: "") }
    if let a = waitFor(20, running) {
        // the player's window is titled with the reel's title (Plan 9's trailer: "Plan 9 from Outer Space · Trailer");
        // the library's is "All Reels", and a window with no reel is "Staged"
        let shown = waitFor(15, { axWindows(a.processIdentifier).map(axTitle).first(where: { !["", "Staged", "All Reels"].contains($0) }) })
        if let shown { said.append("opened cold with the reel, it showed \"\(shown)\"") }
        else { problems.append("opened cold with the reel, the copy showed no player window in 15 s (windows: \(axWindows(a.processIdentifier).map(axTitle)))") }
        quit(a)
    } else { problems.append("the copy didn't start when opened with the reel") }

    // 2b. launched with no file, then the reel opened into it, as a second double-click would
    guard launch([], fresh: true), let runningApp = waitFor(20, running) else {
        problems.append("the Release copy didn't start with no file"); verdict("release-ui", problems, pass: "")
    }
    let pid = runningApp.processIdentifier
    func finish() -> Never {
        quit(runningApp)
        if !canShoot { said.append("no window shots (Screen Recording isn't granted; nothing was asked)") }
        verdict("release-ui", problems, pass: said.joined(separator: "; "))
    }

    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 5)
    let menus = Menus(app: app)
    func windows() -> [AXUIElement] { (ax(app, kAXWindowsAttribute) as? [AXUIElement]) ?? [] }
    func window(_ test: (String) -> Bool) -> AXUIElement? { windows().first(where: { test(axTitle($0)) }) }
    /// A shot of the app's window with this title, by its window number (needs Screen Recording; never prompts).
    func shoot(_ title: String, _ name: String) {
        guard canShoot else { return }
        let list = (CGWindowListCopyWindowInfo([.optionAll], kCGNullWindowID) as? [[String: Any]]) ?? []
        guard let w = list.first(where: { ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowName as String] as? String) == title
                                         && ($0[kCGWindowLayer as String] as? Int) == 0 }),
              let n = w[kCGWindowNumber as String] as? Int else { said.append("no window numbered for \"\(title)\", so no shot"); return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = ["-x", "-o", "-l", String(n), shots + "/" + name]
        try? p.run(); p.waitUntilExit()
    }

    guard let shelf = waitFor(20, { windows().first }) else { problems.append("launched with no file, the copy showed no window"); finish() }
    let shelfTitle = axTitle(shelf)
    if !launch([reel], fresh: false) { problems.append("open could not hand the reel to the running copy") }
    // the reel's window: the player shows the reel's title, "<title> · <length>"
    guard let player = waitFor(20, { window { $0.contains(" · ") } }) else {
        problems.append("the reel opened into the running copy showed no player window in 20 s (windows: \(windows().map(axTitle)))")
        finish()
    }
    let playerTitle = axTitle(player)
    said.append("launched with no file it showed \"\(shelfTitle)\"; the reel opened into it showed \"\(playerTitle)\"")
    // bring it forward (as a click on its Dock icon would), so the player's window is the key window
    runningApp.activate()
    AXUIElementSetAttributeValue(app, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    _ = waitFor(5, { (ax(app, kAXFrontmostAttribute) as? Bool) == true ? true : nil })

    // 3. Staged ▸ About Staged: the version and build it says
    if let about = menus.appMenuItem("About Staged") {
        _ = axPress(about)
        if let w = waitFor(10, { window { $0 == "About Staged" } }) {
            Thread.sleep(forTimeInterval: 0.5)
            let texts = axAll(w).filter { axRole($0) == kAXStaticTextRole }.compactMap { axString($0, kAXValueAttribute) }
            var want = "Version \(version) (\(build))"
            if spoil == "about" { want = "Version 9.9.9 (\(build))" }
            if texts.contains(want) { said.append("About says \"\(want)\"") }
            else { problems.append("About doesn't say \"\(want)\" (it says: \(texts.joined(separator: " | ")))") }
            shoot("About Staged", "release-about.png")
            if let close = ax(w, kAXCloseButtonAttribute) { _ = axPress(close as! AXUIElement) }
            if waitFor(5, { window { $0 == "About Staged" } == nil ? true : nil }) == nil { problems.append("the About window didn't close") }
        } else { problems.append("Staged ▸ About Staged opened no \"About Staged\" window") }
    } else { problems.append("no Staged ▸ About Staged menu item") }

    // 4. File ▸ Export Video…: the save panel appears with its defaults, and Cancel closes it with nothing saved
    let before = Set(windows().map(axTitle))
    if let export = menus.item(["File", "Export Video…"]) {
        if !axEnabled(export) { problems.append("File ▸ Export Video… is dimmed with the reel open") }
        else {
            _ = axPress(export)
            // the panel is a sheet on the player's window (or its own window when the player has none)
            func panel() -> AXUIElement? {
                for w in windows() { if let s = axFind(w, { axString($0, kAXIdentifierAttribute) == "video.size" }) { _ = s; return w } }
                return nil
            }
            if let w = waitFor(10, panel) {
                let all = axAll(w)
                func byID(_ id: String) -> AXUIElement? { all.first(where: { axString($0, kAXIdentifierAttribute) == id }) }
                let name = all.first(where: { axRole($0) == kAXTextFieldRole && (axString($0, kAXValueAttribute) ?? "").hasSuffix(".mp4") })
                    .flatMap { axString($0, kAXValueAttribute) } ?? "no name"
                let length = byID("video.length").flatMap { axString($0, kAXValueAttribute) } ?? "no length"
                let size = byID("video.size").flatMap { axString($0, kAXValueAttribute) } ?? "no size"
                let sound = byID("video.sound").flatMap { ax($0, kAXValueAttribute) as? Int }.map { $0 == 1 ? "on" : "off" } ?? "no sound box"
                var wantSize = "1080p (1920 × 1080)"
                if spoil == "panel" { wantSize = "720p (1280 × 720)" }
                let got = "name=\(name) length=\(length) size=\(size) sound=\(sound)"
                let want = "name=Plan 9 from Outer Space (trailer).mp4 length=trailer size=\(wantSize) sound=on"
                if got == want { said.append("Export Video… showed its save panel: \(name), trailer, \(size), Sound on") }
                else { problems.append("the save panel says \"\(got)\", not \"\(want)\"") }
                shoot(playerTitle, "release-export-panel.png")
                if let cancel = all.first(where: { axRole($0) == kAXButtonRole && axTitle($0) == "Cancel" }) {
                    _ = axPress(cancel)
                    if waitFor(10, { panel() == nil ? true : nil }) == nil { problems.append("Cancel didn't close the save panel") }
                    else {
                        Thread.sleep(forTimeInterval: 1)
                        let added = Set(windows().map(axTitle)).subtracting(before)
                        if added.isEmpty { said.append("Cancel closed it and no export window opened") }
                        else { problems.append("after Cancel a window opened: \(added.sorted())") }
                    }
                } else { problems.append("the save panel has no Cancel button") }
            } else { problems.append("File ▸ Export Video… showed no save panel in 10 s") }
        }
    } else { problems.append("no File ▸ Export Video… menu item") }

    // 5. Playback ▸ Reading Speed: the tick moves to the speed chosen (and back to Standard after)
    func tickedSpeed() -> [String] { menus.items(["Playback", "Reading Speed"]).filter(Menus.ticked).map(axTitle) }
    let speeds = menus.items(["Playback", "Reading Speed"]).map(axTitle)
    let first = tickedSpeed()
    if speeds.count < 2 { problems.append("Playback ▸ Reading Speed has \(speeds.count) item(s)") }
    else if first != ["Standard"] { problems.append("Reading Speed starts ticked at \(first), not Standard (the check copy's own fresh settings)") }
    else if let slower = menus.item(["Playback", "Reading Speed", "Slower"]) {
        _ = axPress(slower)
        let want = spoil == "speed" ? ["Faster"] : ["Slower"]
        if let moved = waitFor(5, { tickedSpeed() == want ? tickedSpeed() : nil }) {
            said.append("Reading Speed's tick moved from Standard to \(moved[0]) (items: \(speeds.joined(separator: ", ")))")
        } else { problems.append("after choosing Slower the tick is on \(tickedSpeed()), not \(want)") }
        if let standard = menus.item(["Playback", "Reading Speed", "Standard"]) { _ = axPress(standard) }
        if waitFor(5, { tickedSpeed() == ["Standard"] ? true : nil }) == nil { problems.append("Standard couldn't be chosen again (tick on \(tickedSpeed()))") }
    } else { problems.append("no Playback ▸ Reading Speed ▸ Slower") }

    // 6. Playback ▸ Step Through Words: ticked, then Play stops at the first words with the "Space ▸" cue. The cue is
    // hidden from Accessibility (it is drawn over the picture only), so the layer reads the sign that goes with it: the
    // Playback menu's first item reads "Next Words" exactly while the player holds at words (`player.held`, which also
    // draws the cue), and the window shot shows the cue itself.
    if let step = menus.item(["Playback", "Step Through Words"]) {
        let was = Menus.ticked(step)
        _ = axPress(step)
        if was { problems.append("Step Through Words was already on in the fresh check copy") }
        else if waitFor(5, { menus.item(["Playback", "Step Through Words"]).map(Menus.ticked) == true ? true : nil }) == nil {
            problems.append("Step Through Words didn't take its tick")
        } else if let play = axFind(player, { axString($0, kAXIdentifierAttribute) == "transport.play" }) {
            _ = axPress(play)
            let want = spoil == "step" ? "Never Words" : "Next Words"
            let start = Date()
            if waitFor(20, { menus.items(["Playback"]).first.map(axTitle) == want ? true : nil }) != nil {
                Thread.sleep(forTimeInterval: 0.6)   // the cue's material fades in
                said.append(String(format: "Step Through Words ticked; Play stopped at the first words after %.1f s, the Playback menu reading \"Next Words\" (the cue's state)", Date().timeIntervalSince(start)))
                shoot(playerTitle, "release-step-cue.png")
            } else { problems.append("with Step Through Words on, Play never stopped at words (Playback's first item: \"\(menus.items(["Playback"]).first.map(axTitle) ?? "none")\")") }
        } else { problems.append("no transport.play button in the player's window") }
    } else { problems.append("no Playback ▸ Step Through Words") }

    finish()
}

/// The app that macOS asks about for this process's Accessibility: the first `.app` up the parent chain.
private func responsibleApp() -> String {
    var pid = getpid()
    for _ in 0..<20 {
        if let app = NSRunningApplication(processIdentifier: pid), let u = app.bundleURL, u.pathExtension == "app" {
            return app.localizedName ?? u.deletingPathExtension().lastPathComponent
        }
        let p = Process(); let pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: "/bin/ps"); p.arguments = ["-o", "ppid=", "-p", String(pid)]; p.standardOutput = pipe
        guard (try? p.run()) != nil else { break }
        p.waitUntilExit()
        guard let s = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8),
              let next = Int32(s.trimmingCharacters(in: .whitespacesAndNewlines)), next > 1 else { break }
        pid = next
    }
    return "the app that runs this script (Terminal, or the Claude app)"
}
