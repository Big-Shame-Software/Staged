import SwiftUI
import AppKit
import UniformTypeIdentifiers
import StageCore

// File ▸ Export as Web Page… (HT1, D-0060): a reel saved as one HTML file on this Mac, to send however the person
// likes. Staged uploads nothing: after saving, Share… opens the system's share sheet and only a target the person picks
// sends anything. The export runs off the main thread in a small window with its progress and Cancel, so the app stays
// usable; the file appears only when it is finished.

let webExport = WebExport()

final class WebExport: ObservableObject {
    enum State: Equatable {
        case idle
        case running(title: String, fraction: Double)
        case done(file: URL, bytes: Int)
        case share(file: URL, title: String)
    }

    @Published private(set) var state: State = .idle
    /// The running export's own cancel flag, and a number for each run, so a stopped run can't touch a newer one.
    private var cancelFlag = Flag()
    private var generation = 0
    /// True from the start of a run until its worker has finished, even after Cancel or closing the window.
    @Published private(set) var working = false
    private var window: NSPanel?

    var busy: Bool { working }

    /// A thread-safe yes or no, polled by the export.
    final class Flag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        func set(_ v: Bool) { lock.lock(); value = v; lock.unlock() }
        func get() -> Bool { lock.lock(); defer { lock.unlock() }; return value }
    }

    /// What File ▸ Export as Web Page… exports: the reel that is playing, or the cover chosen on the shelf.
    static func currentSource() -> (url: URL, title: String)? {
        if player.onShelf {
            guard let item = library.shown.first(where: { $0.id == library.focusedID }) else { return nil }
            return source(for: item)
        }
        guard let c = player.current, !c.missing else { return nil }
        return source(forReelPath: c.path, title: c.heading?.title ?? c.title)
    }

    static func source(for item: ShelfItem) -> (url: URL, title: String) {
        (item.packFolder ?? item.reel, item.title)
    }

    /// A reel inside a pack (`<pack>/reels/<length>.reel`) exports its pack, so every length can go in the file, and so
    /// the pack's own licence is checked (a refusal is shown, never passed over).
    static func source(forReelPath path: String, title: String) -> (url: URL, title: String) {
        let reel = URL(fileURLWithPath: path)
        if let pack = ReelExport.enclosingPack(reel) {
            return (pack, (try? ReelExport.source(pack).title) ?? title)
        }
        return (reel, title)
    }

    /// The save panel, then the export. A pack with several lengths offers all of them (the default) or one.
    func begin(_ url: URL, title: String) {
        guard !busy else {
            alert("Staged is still saving a web page", "Export this reel when it has finished.")
            return
        }
        let source: ReelExport.Source
        do { source = try ReelExport.source(url) } catch let r as ReelExport.Refused {
            alert("Staged can't export “\(title)”", r.message); return
        } catch { alert("Staged can't export “\(title)”", "The reel couldn't be read."); return }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.html]
        panel.nameFieldStringValue = Self.fileName(source.title.isEmpty ? title : source.title)
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.message = "Saves the reel as one web page that plays in a browser, offline. Nothing is uploaded."
        // the choices: the trailer and the length being watched (the default), all lengths, or one
        let names = source.lengths.map(\.name)
        let start = ReelExport.defaultLengths(names, watching: Self.watchingLength(in: url))
        var choices: [(label: String, lengths: [String])] = []
        var popup: NSPopUpButton? = nil
        if names.count > 1 {
            choices.append((start.count == 1 ? "Only the \(start[0])" : "The \(start[0]) and the \(start[1])", start))
            choices.append(("All \(names.count) lengths, with a chooser in the page", names))
            for n in names where [n] != start { choices.append(("Only the \(n)", [n])) }
            let p = NSPopUpButton(frame: .zero, pullsDown: false)
            for c in choices { p.addItem(withTitle: c.label) }
            p.selectItem(at: 0)
            p.setAccessibilityIdentifier("export.lengths")
            let label = NSTextField(labelWithString: "Lengths:")
            let row = NSStackView(views: [label, p])
            row.edgeInsets = NSEdgeInsets(top: 10, left: 20, bottom: 10, right: 20)
            panel.accessoryView = row
            popup = p
        }
        let done: (NSApplication.ModalResponse) -> Void = { [weak self] r in
            guard r == .OK, let dest = panel.url, let self else { return }
            var chosen = source
            if let p = popup, choices.indices.contains(p.indexOfSelectedItem) {
                let pick = choices[p.indexOfSelectedItem].lengths
                chosen.lengths = source.lengths.filter { pick.contains($0.name) }
            }
            self.run(chosen, to: dest)
        }
        if let w = player.window { panel.beginSheetModal(for: w, completionHandler: done) } else { done(panel.runModal()) }
    }

    /// The length playing now, when it is one of the pack at `pack`; nil on the shelf.
    static func watchingLength(in pack: URL) -> String? {
        guard !player.onShelf, let c = player.current else { return nil }
        return ReelExport.length(ofReel: c.path, inPack: pack)
    }

    /// Nil when the menu item can be chosen; otherwise why not (an older staging/1 reel), for its tooltip.
    static func whyNot(_ url: URL?) -> String? {
        guard let url else { return "Choose a reel first." }
        return ReelExport.notExportable(url)
    }

    /// File ▸ Share Reel File…: the reel's own file, as stored, to the share sheet or Finder. Nothing is rewritten or sent
    /// unless the person picks a share target.
    func share(_ url: URL, title: String) {
        guard !busy else { alert("Staged is still saving a web page", "Share this reel when it has finished."); return }
        do {
            let file = try ReelExport.shareFile(url)
            debugLog("share: \(file.lastPathComponent)")
            state = .share(file: file, title: title)
            showWindow(title: "Share Reel File")
        } catch {
            alert("Staged can't share “\(title)”", (error as? ReelExport.Refused)?.message ?? "The reel file couldn't be read.")
        }
    }

    /// "Plan 9 from Outer Space.html": the title, without characters a file name can't hold.
    static func fileName(_ title: String) -> String {
        let bad = CharacterSet(charactersIn: "/:\\").union(.controlCharacters)
        let clean = title.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        return (clean.isEmpty ? "Reel" : String(clean.prefix(200))) + ".html"
    }

    /// The export itself, on a background queue.
    func run(_ source: ReelExport.Source, to dest: URL) {
        guard !working else { return }
        cancelFlag = Flag()
        generation += 1
        let mine = generation
        working = true
        state = .running(title: source.title, fraction: 0)
        showWindow(title: "Export as Web Page")
        debugLog("export: \(source.lengths.map(\.name).joined(separator: ", ")) to \(dest.lastPathComponent)")
        let flag = cancelFlag
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result {
                try ReelExport.write(source, to: dest, progress: { f in
                    DispatchQueue.main.async {
                        guard mine == webExport.generation, case .running(let t, _) = webExport.state else { return }
                        webExport.state = .running(title: t, fraction: f)
                    }
                }, cancelled: { flag.get() })
            }
            DispatchQueue.main.async {
                self.working = false
                guard mine == self.generation, case .running = self.state else { return }    // closed meanwhile
                switch result {
                case .success(let s):
                    debugLog("export: wrote \(s.pageBytes) bytes")
                    self.state = .done(file: dest, bytes: s.pageBytes)
                case .failure(let e):
                    self.state = .idle
                    self.window?.close()
                    if e is CancellationError { debugLog("export: cancelled"); return }
                    let msg = (e as? ReelExport.Refused)?.message ?? (e as? StageError)?.message ?? "The page couldn't be saved there."
                    debugLog("export: failed: \(msg)")
                    self.alert("Staged didn't save the web page", msg)
                }
            }
        }
    }

    func cancel() { cancelFlag.set(true) }

    /// Done, or the window's close box: a running export is cancelled; the menu waits until it has stopped.
    func close() {
        if working { cancel() }
        state = .idle
        window?.close()
    }

    private func showWindow(title: String) {
        if window == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 150), styleMask: [.titled, .closable, .utilityWindow],
                            backing: .buffered, defer: false)
            p.isReleasedWhenClosed = false
            p.hidesOnDeactivate = false
            p.contentView = NSHostingView(rootView: ExportView(export: self))
            p.setAccessibilityIdentifier("export.window")
            window = p
        }
        window?.title = title
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    private func alert(_ title: String, _ body: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = body
        if let w = player.window { a.beginSheetModal(for: w) } else { a.runModal() }
    }
}

/// The export's window: progress and Cancel while it runs; then the file, Share… and Show in Finder.
struct ExportView: View {
    @ObservedObject var export: WebExport

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch export.state {
            case .running(let title, let fraction):
                Text("Saving “\(title)” as a web page…").font(.headline)
                ProgressView(value: fraction)
                    .accessibilityLabel("Progress")
                    .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
                    .accessibilityIdentifier("export.progress")
                HStack {
                    Text("A long reel takes a few minutes. You can keep using Staged.").font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel") { export.cancel() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("export.cancel")
                }
            case .done(let file, let bytes):
                Text("Saved “\(file.lastPathComponent)”").font(.headline)
                Text("\(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)) on this Mac. Nothing has been sent anywhere. To share it, choose Share… or send the file however you like.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                        .accessibilityIdentifier("export.showInFinder")
                    ShareLink(item: file) { Text("Share…") }
                        .accessibilityIdentifier("export.share")
                    Spacer()
                    Button("Done") { export.close() }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("export.done")
                }
            case .share(let file, let title):
                Text("Share “\(title)”").font(.headline)
                Text("The reel file \(file.lastPathComponent) goes exactly as it is stored. Staged doesn't change it or send it anywhere: only a share target you choose sends it. Someone with Staged can add it to their library.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                        .accessibilityIdentifier("share.showInFinder")
                    ShareLink(item: file) { Text("Share…") }
                        .accessibilityIdentifier("share.share")
                    Spacer()
                    Button("Done") { export.close() }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("share.done")
                }
            case .idle:
                EmptyView()
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

/// File ▸ Export as Web Page… (⇧⌘E), Export Video… and Share Reel File….
struct ExportCommands: Commands {
    @ObservedObject var player: Player
    @ObservedObject var library: Library
    @ObservedObject var export: WebExport
    @ObservedObject var video: VideoExporter

    var body: some Commands {
        CommandGroup(after: .saveItem) {
            let current = WebExport.currentSource()
            let why = WebExport.whyNot(current?.url)
            Button("Export as Web Page…") {
                if let s = current { export.begin(s.url, title: s.title) }
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])
            .disabled(export.busy || why != nil)
            .help(why ?? "Save the reel as one web page that plays in a browser, offline.")
            // File ▸ Export Video… (VX1a, D-0077): one length as an .mp4, with the soundscape unless turned off (VX1b, D-0078)
            let whyVideo = VideoExporter.whyNot(current?.url)
            Button("Export Video…") {
                if let s = current { video.begin(s.url, title: s.title) }
            }
            .disabled(video.busy || whyVideo != nil)
            .help(whyVideo ?? "Save one length of the reel as a video, 1080p or 720p, with a background sound made from noise and tones.")
            Button("Share Reel File…") {
                if let s = current { export.share(s.url, title: s.title) }
            }
            .disabled(export.busy || current == nil)
            .help("Share the reel's own file with someone who has Staged.")
        }
    }
}

#if DEBUG
extension WebExport {
    /// Debug only, for the scripted check: `--export-web <reel or pack> --export-to <file>` runs the same export as
    /// the menu, without the save panel, then quits with 0 when the file is written (`--export-stay` keeps the window
    /// open instead). For the screenshots: `--export-panel <reel or pack>` opens the save panel, and `--share-file
    /// <reel or pack>` the Share Reel File window.
    static func applyLaunchArguments() {
        let a = CommandLine.arguments
        func value(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.count > $0 + 1 ? a[$0 + 1] : nil } }
        if let p = value("--export-panel") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                let u = URL(fileURLWithPath: p)
                webExport.begin(u, title: (try? ReelExport.source(u).title) ?? u.lastPathComponent)
            }
            return
        }
        if let p = value("--share-file") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                let u = URL(fileURLWithPath: p)
                webExport.share(u, title: (try? ReelExport.source(u).title) ?? u.lastPathComponent)
            }
            return
        }
        let stay = a.contains("--export-stay")
        guard let src = value("--export-web"), let to = value("--export-to") else { return }
        let length = value("--export-length")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            do {
                let s = try ReelExport.source(URL(fileURLWithPath: src), length: length)
                webExport.run(s, to: URL(fileURLWithPath: to))
                func wait() {
                    switch webExport.state {
                    case .done: if !stay { exit(0) }
                    case .idle, .share: exit(1)
                    case .running: DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: wait)
                    }
                }
                wait()
            } catch { debugLog("export: refused: \((error as? ReelExport.Refused)?.message ?? "\(error)")"); exit(1) }
        }
    }
}
#endif
