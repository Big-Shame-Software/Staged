import SwiftUI
import AppKit
import StageCore

// File ▸ Get More Reels… (P4, D-0073, FORMAT-2 §13.6): the reels on offer from the official list, the org's GitHub
// releases. This is Staged's only network code. Nothing is fetched at launch or in the background: the model is made
// the first time the window is shown, and the list is fetched when the window opens. Each download is checked against
// the list's size and SHA-256, its archive is checked before and after unpacking, and it is installed through the
// pack store's usual checks (PackDownload). Closing the window cancels the fetch and every download.

@MainActor enum GetMoreReelsWindow {
    private static var window: NSWindow?
    private(set) static var model: PackListModel?   // read by the release checks' driver (AC5)
    private static let closer = Closer()

    /// The official list; in Debug builds `--pack-list <url or path>` points at another one (a local test list).
    nonisolated static var listURL: (url: URL, local: Bool) {
        #if DEBUG
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--pack-list"), a.count > i + 1 {
            let v = a[i + 1]
            if v.hasPrefix("/") { return (URL(fileURLWithPath: v), true) }
            if let u = URL(string: v) { return (u, true) }
        }
        #endif
        return (PackList.officialURL, false)
    }

    nonisolated static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    static func show() {
        let m = model ?? makeModel()
        model = m
        if window == nil {
            let host = NSHostingController(rootView: GetMoreReelsView(model: m))
            host.sceneBridgingOptions = [.toolbars, .title]
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .resizable, .miniaturizable]
            w.title = "Get More Reels"
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 640, height: 480))
            if !Remembered.isolated { w.setFrameAutosaveName("GetMoreReels") }   // AC1: no saved frame in an isolated run
            w.identifier = NSUserInterfaceItemIdentifier("get-more-reels")
            w.delegate = closer
            if w.frame.origin == .zero { w.center() }
            window = w
        }
        let wasVisible = (window?.isVisible ?? false) || (window?.isMiniaturized ?? false)   // restoring from the Dock doesn't fetch again
        window?.makeKeyAndOrderFront(nil)
        if !wasVisible {
            debugLog("packs: window opened, fetching \(listURL.url.absoluteString)")
            m.windowOpened()
        }
    }

    private static func makeModel() -> PackListModel {
        let (url, local) = listURL
        let root = Library.storeRoot, bundled = Library.bundledPacks
        return PackListModel(
            listURL: url, transport: URLSessionTransport(allowLocal: local), appVersion: appVersion, allowLocal: local,
            makeStore: {
                guard let root else { throw NoLibraryFolder() }
                return try PackStore(root: root, bundled: bundled)
            },
            onInstalled: { result in
                switch result {
                case .installed(let e): debugLog("packs: installed \(e.id) version \(e.version)")
                case .updated(let e, let from): debugLog("packs: updated \(e.id) from \(from) to \(e.version)")
                case .alreadyInstalled(let e): debugLog("packs: already installed \(e.id) version \(e.version)")
                }
                library.load()
            })
    }

    private struct NoLibraryFolder: Error {}

    /// Closing the window stops everything it started.
    private final class Closer: NSObject, NSWindowDelegate {
        func windowWillClose(_ notification: Notification) {
            debugLog("packs: window closed")
            GetMoreReelsWindow.model?.windowClosed()
        }
    }

    #if DEBUG
    /// Debug only, for the owner's deck: `--get-more-reels` opens this window at launch; with
    /// `--get-more-download <id>` it starts that download once the list is in.
    static func launchIfAsked() {
        let a = CommandLine.arguments
        guard a.contains("--get-more-reels") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { MainActor.assumeIsolated {
            NSApp.activate(); show()
            guard let i = a.firstIndex(of: "--get-more-download"), a.count > i + 1, let m = model else { return }
            let id = a[i + 1]
            @MainActor func tryStart(_ left: Int) {
                if m.state == .loaded { m.download(id); return }
                guard left > 0 else { debugLog("packs: --get-more-download \(id): the list never loaded"); return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { MainActor.assumeIsolated { tryStart(left - 1) } }
            }
            tryStart(40)
        } }
    }

    /// Debug only: `--hide-bundled <id>` leaves that bundled pack out of the app's starter set, so a scratch store can
    /// show it as a download (the owner's deck). The app's Resources are unchanged.
    nonisolated static func hiddenBundled(_ packs: [URL]) -> [URL] {
        let a = CommandLine.arguments
        guard let i = a.firstIndex(of: "--hide-bundled"), a.count > i + 1 else { return packs }
        let hide = a[i + 1]
        return packs.filter { url in
            guard let data = FileManager.default.contents(atPath: url.appendingPathComponent("pack.json").path),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return true }
            return obj["id"] as? String != hide
        }
    }
    #endif
}

struct GetMoreReelsView: View {
    @ObservedObject var model: PackListModel

    var body: some View {
        VStack(spacing: 0) {
            content
            Divider()
            Text("Staged asks GitHub for this list only while this window is open. It sends no cookies, no account and nothing about what you watch.")
                .font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 8)
        }
        .frame(minWidth: 520, minHeight: 360)
        .toolbar {
            ToolbarItem {
                Button { model.refresh() } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                    .help("Fetch the list again")
                    .disabled(model.state == .fetching)
                    .accessibilityIdentifier("get-more-refresh")
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .notFetched, .fetching:
            ProgressView("Fetching the list from GitHub…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("get-more-fetching")
        case .failed(let message):
            ContentUnavailableView {
                Label("No list", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") { model.refresh() }.accessibilityIdentifier("get-more-retry-list")
            }
        case .loaded where model.entries.isEmpty:
            ContentUnavailableView("Nothing to download yet", systemImage: "film.stack",
                                   description: Text("The list is empty for now. Every reel Staged comes with is already in your library."))
        case .loaded:
            List(model.entries) { entry in
                PackRow(entry: entry, offer: model.offers[entry.id], row: model.rows[entry.id] ?? .idle,
                        download: { model.download(entry.id) }, cancel: { model.cancel(entry.id) })
            }
            .accessibilityIdentifier("get-more-list")
        }
    }
}

struct PackRow: View {
    let entry: PackList.Entry
    let offer: PackOffer?
    let row: PackListModel.RowState
    let download: () -> Void
    let cancel: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.title).font(.headline)
                if let c = entry.credit { Text(c).font(.callout).foregroundStyle(.secondary).lineLimit(2) }
                Text(details).font(.callout).foregroundStyle(.secondary)
                if let n = entry.note { Text(n).font(.callout) }
                if case .failed(let message) = row {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .accessibilityIdentifier("get-more-failed-\(entry.id)")
                }
            }
            Spacer(minLength: 12)
            action.frame(minWidth: 150, alignment: .trailing)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("get-more-row-\(entry.id)")
    }

    private var details: String { Self.details(entry) }

    /// The row's second line: the download's size, then each length and its minutes (the release checks read it, AC5).
    static func details(_ entry: PackList.Entry) -> String {
        let size = ByteCountFormatter.string(fromByteCount: Int64(entry.size), countStyle: .file)
        let lengths = entry.lengths.map { "\($0.length.capitalized) \(minutes($0.seconds))" }
        return ([size] + lengths).joined(separator: " · ")
    }

    /// The words beside the tick once a pack is in the library.
    static func installedLabel(bundled: Bool) -> String { bundled ? "Comes with Staged" : "Installed" }

    static func minutes(_ s: Double) -> String { s < 60 ? "\(Int(s.rounded())) s" : "\(Int((s / 60).rounded())) min" }

    @ViewBuilder private var action: some View {
        switch row {
        case .downloading(let received, let total):
            VStack(alignment: .trailing, spacing: 4) {
                ProgressView(value: Double(received), total: Double(max(total, 1)))
                    .frame(width: 140)
                    .accessibilityLabel("Downloading \(entry.title)")
                Button("Cancel", action: cancel).accessibilityIdentifier("get-more-cancel-\(entry.id)")
            }
        case .installing:
            HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Checking…").foregroundStyle(.secondary) }
        case .failed:
            Button("Try Again", action: download).accessibilityIdentifier("get-more-download-\(entry.id)")
        case .idle:
            switch offer {
            case .download?:
                Button("Download", action: download).accessibilityIdentifier("get-more-download-\(entry.id)")
            case .update(_)?:
                Button("Update to Version \(entry.version)", action: download).accessibilityIdentifier("get-more-download-\(entry.id)")
            case .installed(_, let bundled)?:
                Label(Self.installedLabel(bundled: bundled), systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("get-more-installed-\(entry.id)")
            case .needsNewer(let v)?:
                Text("Needs Staged \(v)").foregroundStyle(.secondary)
            case nil:
                ProgressView().controlSize(.small)
            }
        }
    }
}
