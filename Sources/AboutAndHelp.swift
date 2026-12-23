import AppKit
import SwiftUI
import WebKit
import StageCore

/// Staged ▸ About Staged. Brand surface (bss-brand §9): the publisher mark unaltered, the rainbow stripe, the
/// version and build, one line about the app, the film credit, the licence and the N©! line.
struct AboutView: View {
    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
    private var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "" }

    var body: some View {
        VStack(spacing: 14) {
            if let url = Bundle.main.url(forResource: "mark", withExtension: "png"), let img = NSImage(contentsOf: url) {
                Image(nsImage: img)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 240)
                    .accessibilityLabel("Big Shame Software")
            }
            Text("Staged")
                .font(.title.bold())
            Text("Version \(version) (\(build))")
                .font(.callout)
                .foregroundStyle(.secondary)
            Text("A small stage for playing reels, one scene at a time.")
                .multilineTextAlignment(.center)
            Rectangle()
                .fill(LinearGradient(colors: [BSSBrand.hotMagenta, BSSBrand.sunsetOrange, BSSBrand.sunshineYellow, BSSBrand.aquaCyan],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 6)
                .padding(.horizontal, 40)
                .accessibilityHidden(true)
            VStack(spacing: 2) {
                Text("N©! Big Shame Software 2026")
                    .font(.caption)
                Text("a Big Shame Software app · public domain")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("Licence: the Unlicense")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(28)
        .frame(width: 420)
    }
}

/// Keeps the About window open once and shows it again when asked.
enum AboutWindow {
    private static var window: NSWindow?

    static func show() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 440),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "About Staged"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: AboutView())
            w.center()
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
    }
}

/// Help ▸ Staged Help. The pages are the HTML built from docs/help (scripts/build-help.py), shipped in the bundle.
enum HelpWindow {
    private static var window: NSWindow?

    static func show(page: String = "index") {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 620),
                             styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "Staged Help"
            w.isReleasedWhenClosed = false
            w.contentView = WKWebView(frame: .zero)
            w.center()
            window = w
        }
        window?.title = "Staged Help"                          // Credits uses this window too, under its own title
        if let web = window?.contentView as? WKWebView, let url = pageURL(page) {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        window?.makeKeyAndOrderFront(nil)
    }

    /// Help ▸ Credits: one entry for each bundled reel, read from its own file when the page opens. Nothing is typed in
    /// here, so a new reel credits itself. The film's name is set in italics when the reel gives it as "film".
    static func showCredits() {
        var entries: [ReelCredits.Entry] = []
        let files = (Bundle.main.urls(forResourcesWithExtension: "reel", subdirectory: nil) ?? [])
            + (Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
            + Player.houseReels()
        for url in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard let data = try? Data(contentsOf: url),
                  let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  top["scenes"] != nil else { continue }                       // only staging files are reels
            let title = StageRunner.field("title", path: url.path)
            entries.append(ReelCredits.Entry(title: title.isEmpty ? url.deletingPathExtension().lastPathComponent : title,
                                             credit: StageRunner.field("credit", path: url.path),
                                             film: StageRunner.field("film", path: url.path), notice: ReelCredits.notice(top: top)))
        }
        // the starter set's packs (P3, D-0048): each pack's own title and credit, once, with its reels' notice (D-0058)
        for pack in Library.bundledPacks {
            if let e = ReelCredits.entry(pack: pack) { ReelCredits.add(e, to: &entries) }
        }
        let html = ReelCredits.html(entries)
        openPage(title: "Credits") { $0.loadHTMLString(html, baseURL: nil) }
    }

    /// Shows the Help window with the given load, creating the window the first time.
    private static func openPage(title: String, _ load: (WKWebView) -> Void) {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 620),
                             styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.contentView = WKWebView(frame: .zero)
            w.center()
            window = w
        }
        window?.title = title == "Credits" ? "Staged Credits" : "Staged Help"
        if let web = window?.contentView as? WKWebView { load(web) }
        window?.makeKeyAndOrderFront(nil)
    }

    /// The page in the bundle, whether the build keeps the Help folder or flattens it.
    private static func pageURL(_ name: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: "html", subdirectory: "Help")
            ?? Bundle.main.url(forResource: name, withExtension: "html")
    }
}
