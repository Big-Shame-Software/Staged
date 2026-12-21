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
        var entries: [(title: String, credit: String, film: String)] = []
        let files = (Bundle.main.urls(forResourcesWithExtension: "reel", subdirectory: nil) ?? [])
            + (Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) ?? [])
            + Player.houseReels()
        for url in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard let data = try? Data(contentsOf: url),
                  let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  top["scenes"] != nil else { continue }                       // only staging files are reels
            let title = StageRunner.field("title", path: url.path)
            let credit = StageRunner.field("credit", path: url.path)
            let film = StageRunner.field("film", path: url.path)
            entries.append((title.isEmpty ? url.deletingPathExtension().lastPathComponent : title, credit, film))
        }
        // the starter set's packs (P3, D-0048): each pack's own title and credit, once
        for pack in Library.bundledPacks {
            guard let data = try? Data(contentsOf: pack.appendingPathComponent("pack.json")),
                  let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let title = top["title"] as? String, let credit = top["credit"] as? String,
                  !entries.contains(where: { $0.title == title && $0.credit == credit }) else { continue }
            entries.append((title, credit, ""))
        }
        var body = "<h1>Credits</h1>\n<p>Each reel credits the work it is based on.</p>\n"
        for e in entries {
            var credit = escape(e.credit)
            if !e.film.isEmpty { credit = credit.replacingOccurrences(of: escape(e.film), with: "<em>\(escape(e.film))</em>") }
            body += "<h2>\(escape(e.title))</h2>\n<p>\(credit.isEmpty ? "No credit given." : credit)</p>\n"
        }
        if entries.isEmpty { body += "<p>No reels are bundled with this copy.</p>\n" }
        // the lettering in reels (D-0049): its licence file is bundled beside the font
        body += "<h2>Lettering</h2>\n<p>Balloons, cards and captions use Courier Prime, by The Courier Prime Project Authors, under the SIL Open Font License 1.1.</p>\n"
        let html = "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><style>"
            + "body{font:15px/1.5 -apple-system,system-ui,sans-serif;margin:0;padding:28px 36px;background:Canvas;color:CanvasText}"
            + "h1{font-size:26px;margin:0 0 12px}h2{font-size:18px;margin-top:24px}</style></head><body>\n"
            + body + "</body></html>"
        openPage(title: "Credits") { $0.loadHTMLString(html, baseURL: nil) }
    }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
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
