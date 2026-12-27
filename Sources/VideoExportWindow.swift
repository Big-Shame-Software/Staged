import SwiftUI
import AppKit
import UniformTypeIdentifiers
import StageCore

// File ▸ Export Video… (VX1a, D-0077): one length of a house reel saved as an .mp4 on this Mac, 1080p or 720p at
// 30 fps, for YouTube or any player, with its background sound unless the Sound box is off (VX1b, D-0078). Staged
// uploads nothing. The export runs off the main thread in a small window with its progress and Cancel, as the web
// page's does (HT1), so the app stays usable; the file appears only when finished.

let videoExport = VideoExporter()

final class VideoExporter: ObservableObject {
    enum State: Equatable {
        case idle
        case running(title: String, fraction: Double)
        case done(file: URL, bytes: Int, seconds: Double, sound: Bool)
    }

    @Published private(set) var state: State = .idle
    /// True from the start of a run until its worker has finished, even after Cancel or closing the window.
    @Published private(set) var working = false
    private var cancelFlag = WebExport.Flag()
    private var generation = 0
    private(set) var window: NSPanel?
    /// The window's close box cancels a running export, as Done and Cancel do.
    private lazy var closeWatcher = CloseWatcher { [weak self] in
        guard let self else { return }
        if self.working { self.cancel() }
        self.state = .idle
    }
    /// The save panel's name keeper, held while the panel is open.
    private var follower: PanelNameFollower?

    var busy: Bool { working }

    /// Nil when the menu item can be chosen; otherwise why not (an older staging/1 reel), for its tooltip.
    static func whyNot(_ url: URL?) -> String? {
        guard let url else { return "Choose a reel first." }
        return VideoExport.notExportable(url)
    }

    /// "Plan 9 from Outer Space (full).mp4": the title and the length, without characters a file name can't hold.
    static func fileName(_ title: String, length: String) -> String {
        let bad = CharacterSet(charactersIn: "/:\\").union(.controlCharacters)
        let clean = title.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let base = clean.isEmpty ? "Reel" : String(clean.prefix(180))
        return (length == "reel" ? base : "\(base) (\(length))") + ".mp4"
    }

    /// The save panel, with the length and the size, then the export. A refusal (an older reel, a licence) is shown
    /// before the panel, never passed over.
    func begin(_ url: URL, title: String) {
        guard !busy else { alert("Staged is still saving a video", "Export this reel when it has finished."); return }
        let names = ReelExport.lengthNames(url)
        let start = VideoExport.defaultLength(names, watching: WebExport.watchingLength(in: url))
        let first: ReelExport.Source
        do { first = try VideoExport.source(url, length: start) } catch let r as ReelExport.Refused {
            alert("Staged can't export “\(title)”", r.message); return
        } catch { alert("Staged can't export “\(title)”", "The reel couldn't be read."); return }
        let shownTitle = first.title.isEmpty ? title : first.title

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.nameFieldStringValue = Self.fileName(shownTitle, length: first.lengths[0].name)
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.message = "Saves one length of the reel as a video, on this Mac. Nothing is uploaded."

        var rows: [NSView] = []
        var lengthPopup: NSPopUpButton? = nil
        if names.count > 1 {
            let p = NSPopUpButton(frame: .zero, pullsDown: false)
            p.addItems(withTitles: names)
            p.selectItem(withTitle: first.lengths[0].name)
            p.setAccessibilityIdentifier("video.length")
            p.setAccessibilityLabel("Length")
            rows += [NSTextField(labelWithString: "Length:"), p]
            lengthPopup = p
        }
        let sizePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        let sizes = VideoExport.Size.allCases
        sizePopup.addItems(withTitles: sizes.map(\.label))
        sizePopup.selectItem(at: 0)
        sizePopup.setAccessibilityIdentifier("video.size")
        sizePopup.setAccessibilityLabel("Size")
        rows += [NSTextField(labelWithString: "Size:"), sizePopup]
        // the background sound made from noise and tones (VX1b): on unless turned off
        let soundBox = NSButton(checkboxWithTitle: "Sound", target: nil, action: nil)
        soundBox.state = .on
        soundBox.setAccessibilityIdentifier("video.sound")
        soundBox.toolTip = "A background sound made on this Mac from noise and tones, to suit each scene's place. Off saves a silent video."
        rows.append(soundBox)
        let row = NSStackView(views: rows)
        row.edgeInsets = NSEdgeInsets(top: 10, left: 20, bottom: 10, right: 20)
        panel.accessoryView = row
        if let p = lengthPopup {
            // the file's name follows the length chosen, unless the person has typed their own
            let follow = PanelNameFollower(panel: panel, title: shownTitle, popup: p)
            p.target = follow; p.action = #selector(PanelNameFollower.changed)
            follower = follow
        }
        #if DEBUG
        Self.panelShown?(panel, lengthPopup, sizePopup, soundBox)
        #endif

        let done: (NSApplication.ModalResponse) -> Void = { [weak self] r in
            self?.follower = nil
            guard r == .OK, let dest = panel.url, let self else { return }
            var options = VideoExport.Options()
            options.size = sizes.indices.contains(sizePopup.indexOfSelectedItem) ? sizes[sizePopup.indexOfSelectedItem] : .hd1080
            options.sound = soundBox.state == .on
            let length = lengthPopup?.titleOfSelectedItem ?? first.lengths[0].name
            do {
                let s = names.count > 1 ? try VideoExport.source(url, length: length) : first
                self.run(s, options: options, to: dest)
            } catch {
                self.alert("Staged can't export “\(shownTitle)”", (error as? ReelExport.Refused)?.message ?? "The reel couldn't be read.")
            }
        }
        if let w = player.window { panel.beginSheetModal(for: w, completionHandler: done) } else { done(panel.runModal()) }
    }

    /// The export itself, on a background queue.
    func run(_ source: ReelExport.Source, options: VideoExport.Options, to dest: URL) {
        guard !working else { return }
        cancelFlag = WebExport.Flag()
        generation += 1
        let mine = generation
        working = true
        let label = source.lengths.count == 1 && source.lengths[0].name != "reel" ? "\(source.title) (\(source.lengths[0].name))" : source.title
        state = .running(title: label, fraction: 0)
        showWindow()
        debugLog("video: \(source.lengths.map(\.name).joined(separator: ", ")) at \(options.size.rawValue)p, \(options.sound ? "with sound" : "no sound"), to \(dest.lastPathComponent)")
        let flag = cancelFlag
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result {
                try VideoExport.write(source, to: dest, options: options, progress: { f in
                    DispatchQueue.main.async {
                        guard mine == videoExport.generation, case .running(let t, _) = videoExport.state else { return }
                        videoExport.state = .running(title: t, fraction: f)
                    }
                }, cancelled: { flag.get() })
            }
            DispatchQueue.main.async {
                self.working = false
                guard mine == self.generation, case .running = self.state else { return }    // closed meanwhile
                switch result {
                case .success(let s):
                    debugLog("video: wrote \(s.bytes) bytes, \(s.frames) frames")
                    self.state = .done(file: dest, bytes: s.bytes, seconds: s.seconds, sound: s.sound)
                case .failure(let e):
                    self.state = .idle
                    self.window?.close()
                    if e is CancellationError { debugLog("video: cancelled"); return }
                    let msg = (e as? ReelExport.Refused)?.message ?? (e as? StageError).map { "Staged stopped: \($0.message)." } ?? "The video couldn't be saved there."
                    debugLog("video: failed: \(msg)")
                    self.alert("Staged didn't save the video", msg)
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

    private func showWindow() {
        if window == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 150), styleMask: [.titled, .closable, .utilityWindow],
                            backing: .buffered, defer: false)
            p.isReleasedWhenClosed = false
            p.hidesOnDeactivate = false
            p.contentView = NSHostingView(rootView: VideoExportView(export: self))
            p.setAccessibilityIdentifier("video.window")
            p.delegate = closeWatcher
            window = p
        }
        window?.title = "Export Video"
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    private func alert(_ title: String, _ body: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = body
        if let w = player.window { a.beginSheetModal(for: w) } else { a.runModal() }
    }

    #if DEBUG
    /// The window as it draws itself, for the owner's deck.
    func shootWindow(to path: String) {
        guard let view = window?.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
        debugLog("video: window shot \(rep.pixelsWide)x\(rep.pixelsHigh) to \(URL(fileURLWithPath: path).lastPathComponent)")
    }
    #endif
}

/// Calls back when a window is about to close.
final class CloseWatcher: NSObject, NSWindowDelegate {
    let onClose: () -> Void
    init(_ onClose: @escaping () -> Void) { self.onClose = onClose }
    func windowWillClose(_ notification: Notification) { onClose() }
}

/// Keeps the save panel's file name on the length chosen, until the person types a name of their own.
final class PanelNameFollower: NSObject {
    weak var panel: NSSavePanel?
    let title: String
    let popup: NSPopUpButton
    private var last: String

    init(panel: NSSavePanel, title: String, popup: NSPopUpButton) {
        self.panel = panel; self.title = title; self.popup = popup
        last = panel.nameFieldStringValue
    }

    @objc func changed() {
        guard let panel, panel.nameFieldStringValue == last, let l = popup.titleOfSelectedItem else { return }
        last = VideoExporter.fileName(title, length: l)
        panel.nameFieldStringValue = last
    }
}

/// The export's window: progress and Cancel while it runs; then the file and Show in Finder.
struct VideoExportView: View {
    @ObservedObject var export: VideoExporter

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch export.state {
            case .running(let title, let fraction):
                Text("Saving “\(title)” as a video…").font(.headline)
                ProgressView(value: fraction)
                    .accessibilityLabel("Progress")
                    .accessibilityValue("\(Int((fraction * 100).rounded())) percent")
                    .accessibilityIdentifier("video.progress")
                HStack {
                    Text("A full-length reel takes several minutes. You can keep using Staged.").font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel") { export.cancel() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("video.cancel")
                }
            case .done(let file, let bytes, let seconds, let sound):
                Text("Saved “\(file.lastPathComponent)”").font(.headline)
                Text("\(Self.minutes(seconds)) of video \(sound ? "with its background sound" : "with no sound"), \(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)), on this Mac. Nothing has been sent anywhere.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                        .accessibilityIdentifier("video.showInFinder")
                    Spacer()
                    Button("Done") { export.close() }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("video.done")
                }
            case .idle:
                EmptyView()
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    /// "1 min 18 s", "76 min".
    static func minutes(_ s: Double) -> String {
        let t = Int(s.rounded())
        if t < 60 { return "\(t) s" }
        return t % 60 == 0 || t >= 600 ? "\(Int((s / 60).rounded())) min" : "\(t / 60) min \(t % 60) s"
    }
}

#if DEBUG
extension VideoExporter {
    /// Debug only, for the scripted check and the deck: `--export-video <reel or pack> --export-video-to <file>
    /// [--export-video-length L] [--export-video-height 720|1080] [--export-video-from S] [--export-video-limit S]
    /// [--export-video-no-sound]` runs the same export as the
    /// menu, without the save panel, and quits with 0 when the file is written (`--export-stay` keeps the window open).
    /// `--export-video-shot <png>` saves the window while it runs (a third of the way) and when done (`-done.png`).
    /// `--export-video-close-at F` presses the window's close box at fraction F (it should cancel and leave no file).
    /// `--export-video-panel <reel or pack>` opens the save panel; with `--export-video-panel-read` it logs the panel's
    /// choices and quits.
    /// Called with the save panel and its own controls once they are set up (`--export-video-panel-read`).
    static var panelShown: ((NSSavePanel, NSPopUpButton?, NSPopUpButton, NSButton) -> Void)?

    static func applyLaunchArguments() {
        let a = CommandLine.arguments
        func value(_ k: String) -> String? { a.firstIndex(of: k).flatMap { a.count > $0 + 1 ? a[$0 + 1] : nil } }
        if let p = value("--export-video-panel") {
            // `--export-video-panel-read` (release check 10, AC4): a second after the panel is up, log what its own
            // controls say (the file name, the length, the size, the Sound box), then cancel it and quit with 0
            if a.contains("--export-video-panel-read") {
                panelShown = { panel, length, size, sound in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        debugLog("video: panel shown=\(panel.isVisible) name=\(panel.nameFieldStringValue) length=\(length?.titleOfSelectedItem ?? "-") size=\(size.titleOfSelectedItem ?? "-") sound=\(sound.state == .on ? "on" : "off")")
                        panel.cancel(nil)
                        exit(0)
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                let u = URL(fileURLWithPath: p)
                videoExport.begin(u, title: (try? VideoExport.source(u).title) ?? u.lastPathComponent)
            }
            return
        }
        guard let src = value("--export-video"), let to = value("--export-video-to") else { return }
        let stay = a.contains("--export-stay"), shot = value("--export-video-shot")
        let closeAt = value("--export-video-close-at").flatMap(Double.init)   // a fraction: the close box, part way
        var o = VideoExport.Options()
        if let h = value("--export-video-height").flatMap(Int.init), let s = VideoExport.Size(rawValue: h) { o.size = s }
        o.limit = value("--export-video-limit").flatMap(Double.init)
        o.from = value("--export-video-from").flatMap(Double.init) ?? 0
        o.sound = !a.contains("--export-video-no-sound")
        let length = value("--export-video-length")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            do {
                let s = try VideoExport.source(URL(fileURLWithPath: src), length: length)
                videoExport.run(s, options: o, to: URL(fileURLWithPath: to))
                var shotRunning = false
                func wait() {
                    switch videoExport.state {
                    case .done:
                        if let p = shot { videoExport.shootWindow(to: p.replacingOccurrences(of: ".png", with: "-done.png")) }
                        if !stay { exit(0) }
                    case .idle:
                        // closed or failed: wait for the worker to stop (Cancel cleans up), then quit with 1
                        if videoExport.working { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: wait) }
                        else { debugLog("video: stopped, no export running"); exit(1) }
                    case .running(_, let f):
                        if let p = shot, !shotRunning, f >= 0.33 { shotRunning = true; videoExport.shootWindow(to: p) }
                        if closeAt.map({ f >= $0 }) == true { debugLog("video: closing the window at \(Int(f * 100))%"); videoExport.window?.performClose(nil) }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: wait)
                    }
                }
                wait()
            } catch { debugLog("video: refused: \((error as? ReelExport.Refused)?.message ?? "\(error)")"); exit(1) }
        }
    }
}
#endif
