import XCTest
import Compression
@testable import StageCore

/// Export as a web page (HT1, D-0060). The page's data is read back here on its own terms (gunzip, JSON, the
/// keyframes' whole-number deltas, the shapes' path data), not with the exporter's code, and compared with StageCore.
final class ReelExportTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let plan9 = root.appendingPathComponent("Resources/Packs/Plan 9 from Outer Space.stagedreel")
    static let houseReels = root.appendingPathComponent("Tests/house/reels")

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func temp(_ name: String) -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("reelexport-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        temps.append(d)
        return d.appendingPathComponent(name)
    }

    func export(_ url: URL, length: String? = nil, fps: Double = 24, exactSteps: Bool = true, pieceSeconds: Double = 120, to out: URL? = nil) throws -> (page: String, data: [String: Any], stats: ReelExport.Stats) {
        var o = ReelExport.Options()
        o.fps = fps
        o.exactSteps = exactSteps
        o.pieceSeconds = pieceSeconds
        let dest = out ?? temp("page.html")
        let s = try ReelExport.write(try ReelExport.source(url, length: length), to: dest, options: o)
        let page = try String(contentsOf: dest, encoding: .utf8)
        return (page, try Self.data(page), s)
    }

    /// The page's data: base64, then gzip (RFC 1952), then JSON.
    static func data(_ page: String) throws -> [String: Any] {
        let open = "<script id=\"reel-data\" type=\"application/octet-stream\">"
        guard let a = page.range(of: open), let b = page.range(of: "</script>", range: a.upperBound..<page.endIndex),
              let gz = Data(base64Encoded: String(page[a.upperBound..<b.lowerBound])) else { throw StageError("no data in the page") }
        let bytes = [UInt8](gz)
        XCTAssertEqual(Array(bytes.prefix(4)), [0x1f, 0x8b, 8, 0], "a gzip header with no extra fields")
        let deflated = Data(bytes[10..<(bytes.count - 8)])
        guard let raw = try? (deflated as NSData).decompressed(using: .zlib) as Data else { throw StageError("not deflate") }
        let n = bytes.suffix(4).enumerated().reduce(0) { $0 | Int($1.element) << (8 * $1.offset) }
        XCTAssertEqual(n, raw.count % (1 << 32), "gzip's size field")
        return try JSONSerialization.jsonObject(with: raw) as! [String: Any]
    }

    // MARK: reading the data back

    /// A track's keyframes as absolute values: [t, a, b, c, d, e, f] per row.
    static func rows(_ k: [Int]) -> [[Double]] {
        var r = [Int](repeating: 0, count: 7), out: [[Double]] = []
        for i in stride(from: 0, to: k.count, by: 7) {
            for q in 0..<7 { r[q] += k[i + q] }
            out.append([Double(r[0]), Double(r[1]) / 1e5, Double(r[2]) / 1e5, Double(r[3]) / 1e5, Double(r[4]) / 1e5, Double(r[5]) / 100, Double(r[6]) / 100])
        }
        return out
    }

    static func at(_ rows: [[Double]], _ ms: Double) -> [Double] {
        guard let first = rows.first else { return [] }
        if ms <= first[0] { return Array(first.dropFirst()) }
        for j in 1..<max(1, rows.count) where rows[j][0] >= ms {
            let a = rows[j - 1], b = rows[j], u = (ms - a[0]) / max(1e-9, b[0] - a[0])
            return (1..<a.count).map { a[$0] + (b[$0] - a[$0]) * u }
        }
        return Array(rows[rows.count - 1].dropFirst())
    }

    static func run(_ r: [Int], _ ms: Double) -> Int {
        var v = r.count > 1 ? r[1] : -1
        for i in stride(from: 0, to: r.count, by: 2) { if Double(r[i]) <= ms { v = r[i + 1] } else { break } }
        return v
    }

    /// Every point of an absolute SVG path (M, L, Q, C and Z, as the exporter writes them).
    static func points(_ d: String) -> [Double] {
        var out: [Double] = [], num = ""
        func flush() { if !num.isEmpty { out.append(Double(num)!); num = "" } }
        for ch in d {
            if ch.isLetter { flush() } else if ch == " " { flush() } else if ch == "-" { flush(); num = "-" } else { num.append(ch) }
        }
        flush()
        return out
    }

    // MARK: the tests

    /// At the parity sample times (9 a scene), every mark StageCore draws is where the page puts it, within 0.6 pixel
    /// at 1280 wide; the camera, the number of marks and the words agree. Baked in 5-second pieces, so the samples
    /// fall in many pieces and across their boundaries.
    func testTimelineMatchesStageCoreAtTheSampleTimes() throws {
        let r = try export(Self.plan9, length: "trailer", pieceSeconds: 5)
        let reel = try HouseReel(path: Self.plan9.appendingPathComponent("reels/trailer.reel").path)
        let shapes = (r.data["shapes"] as! [String]).map(Self.points)
        let scenes = ((r.data["lengths"] as! [[String: Any]])[0]["scenes"] as! [[String: Any]])
        XCTAssertEqual(scenes.count, reel.sceneCount)
        var checked = 0
        for (i, sc) in scenes.enumerated() {
            let d = reel.duration(scene: i)
            let tracks = sc["tracks"] as! [[String: Any]]
            let kf = tracks.map { Self.rows($0["k"] as! [Int]) }
            let orders = sc["orders"] as! [[Int]]
            let cam = sc["cam"] as! [Double]
            for k in 0..<9 {
                let t = k == 8 ? max(0, d - 0.01) : d * Double(k) / 8
                let ms = t * 1000
                guard t >= reel.lead(scene: i) else { continue }
                let f = try reel.houseFrame(scene: i, t: t)
                var camRows: [[Double]] = []
                for j in stride(from: 0, to: cam.count, by: 6) { camRows.append(Array(cam[j..<(j + 6)])) }
                let c = Self.at(camRows, ms)
                let px = 1280 / Double(f.viewBox.width)
                XCTAssertEqual(c[0], Double(f.viewBox.minX), accuracy: 0.5 / px)
                XCTAssertEqual(c[2], Double(f.viewBox.width), accuracy: 0.5 / px)
                let order = orders[Self.run(sc["or"] as! [Int], ms)]
                XCTAssertEqual(order.count, f.marks.count, "scene \(i) at \(t)")
                for (n, m) in zip(order, f.marks) {
                    let a = Self.at(kf[n], ms)
                    let base = shapes[tracks[n]["s"] as! Int]
                    let want = ReelExport.PathData(m.path).xy
                    XCTAssertEqual(base.count, want.count, "scene \(i) at \(t): mark shape")
                    guard base.count == want.count else { continue }
                    var worst = 0.0
                    for p in stride(from: 0, to: base.count, by: 2) {
                        let x = a[0] * base[p] + a[2] * base[p + 1] + a[4], y = a[1] * base[p] + a[3] * base[p + 1] + a[5]
                        worst = max(worst, abs(x - want[p]), abs(y - want[p + 1]))
                    }
                    XCTAssertLessThan(worst * px, 0.6, "scene \(i) at \(t): a mark is off by \(worst * px) px")
                    checked += 1
                }
            }
        }
        XCTAssertGreaterThan(checked, 1000)
    }

    /// The chapters are the scenes, in order, with their titles and lengths, for every length of the pack.
    func testChaptersMatchSceneStartsForEveryLength() throws {
        let r = try export(Self.plan9, fps: 1, exactSteps: false)
        let info = ReelPack.readInfo(Self.plan9)!
        let lengths = r.data["lengths"] as! [[String: Any]]
        XCTAssertEqual(lengths.map { $0["name"] as! String }, info.lengths.map(\.length))
        for (l, L) in zip(info.lengths, lengths) {
            let reel = try HouseReel(path: Self.plan9.appendingPathComponent(l.reel).path)
            let scenes = L["scenes"] as! [[String: Any]]
            XCTAssertEqual(scenes.map { $0["id"] as! String }, reel.sceneIDs)
            XCTAssertEqual(scenes.map { $0["title"] as! String }, reel.sceneTitles)
            for (i, s) in scenes.enumerated() {
                XCTAssertEqual(s["dur"] as! Double, max(1, reel.duration(scene: i)), accuracy: 0.001)
            }
        }
    }

    /// The opening card and its rights notice come first, and the notice is in About this reel.
    func testCarriesTheNoticeAndTheOpeningCard() throws {
        let url = Self.houseReels.appendingPathComponent("c7-rights.reel")
        let reel = try HouseReel(path: url.path)
        let notice = try XCTUnwrap(reel.rightsNotice)
        let r = try export(url, fps: 4)
        XCTAssertEqual(r.data["notice"] as? String, notice)
        let first = ((r.data["lengths"] as! [[String: Any]])[0]["scenes"] as! [[String: Any]])[0]
        let tx = first["tx"] as! [Int]
        XCTAssertEqual(tx[0], 0, "the card shows from the start")
        let card = (r.data["texts"] as! [String])[tx[1]]
        XCTAssertTrue(card.contains("tborder"), "a card")
        XCTAssertTrue(card.contains(ReelExport.J.xml(String(notice.prefix(20)))), "the notice's first words on the card")
    }

    /// A marked line keeps its horns: the red on the head, and the red ring and horns on the balloon.
    func testCarriesTheHornsMarks() throws {
        let r = try export(Self.houseReels.appendingPathComponent("c7-marks.reel"), fps: 6)
        let paints = String(data: try JSONSerialization.data(withJSONObject: r.data["paints"]!), encoding: .utf8)!
        XCTAssertTrue(paints.contains("#c8402f"), "the horns' red on a head")
        let texts = (r.data["texts"] as! [String]).joined()
        XCTAssertTrue(texts.contains("class=\"tring\""), "the red ring round a marked balloon")
        XCTAssertTrue(texts.contains("class=\"thorn\""), "the horns on a marked balloon")
    }

    /// The page loads nothing: a policy that forbids it, no external references, and URLs only in licence text.
    func testMakesNoNetworkRequests() throws {
        let r = try export(Self.plan9, length: "trailer")
        XCTAssertTrue(r.page.contains("content=\"default-src 'none'"))
        for bad in ["<link", "<iframe", "<img", "<object", "<embed", "@import", "fetch(", "XMLHttpRequest", "WebSocket", "sendBeacon", "src=\"http", "href=\"http", "url(http"] {
            XCTAssertFalse(r.page.contains(bad), bad)
        }
        let urls = try NSRegularExpression(pattern: "https?://[^\\s\"'<>)]+").matches(in: r.page, range: NSRange(r.page.startIndex..., in: r.page))
            .map { String(r.page[Range($0.range, in: r.page)!]) }
        let allowed = ["http://www.w3.org/2000/svg", "http://scripts.sil.org/OFL", "https://github.com/quoteunquoteapps/CourierPrime"]
        for u in urls { XCTAssertTrue(allowed.contains { u.hasPrefix($0) }, "unexpected URL \(u)") }
    }

    /// A reel with no marks and no rights exports cleanly.
    func testAPlainReelExports() throws {
        let r = try export(Self.houseReels.appendingPathComponent("m1-walk.reel"), fps: 6)
        XCTAssertTrue(r.data["notice"] is NSNull)
        XCTAssertGreaterThan(r.stats.scenes, 0)
        XCTAssertFalse((r.data["shapes"] as! [String]).isEmpty)
    }

    /// Made from a folder under the home folder: no path, user, Mac name or date in the page or in its data.
    func testThePageHoldsNothingAboutThePersonOrTheMac() throws {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folder = home.appendingPathComponent("Library/Caches/StagedExportTest-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        temps.append(folder)
        let pack = folder.appendingPathComponent("My Copy.stagedreel")
        try FileManager.default.copyItem(at: Self.plan9, to: pack)
        let r = try export(pack, length: "trailer", fps: 6, to: folder.appendingPathComponent("out.html"))
        let json = String(data: try JSONSerialization.data(withJSONObject: r.data), encoding: .utf8)!
        // paths and markers, and the dates below, match anywhere; names match as whole words, so a host
        // called "mac" is not found inside "mackerel" in the reel's own text
        var needles = [home.path, folder.lastPathComponent, "My Copy", "/Users/", "/private/", "file:"].map { Needle($0, asWord: false) }
        var names = [NSUserName()]
        names += NSFullUserName().split(separator: " ").map(String.init).filter { $0.count > 2 }
        if let host = Host.current().localizedName, host.count > 2 { names.append(host) }
        names.append(ProcessInfo.processInfo.hostName.split(separator: ".").first.map(String.init) ?? "")
        needles += names.map { Needle($0, asWord: true) }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for fmt in ["yyyy-MM-dd", "yyyy/MM/dd", "dd/MM/yyyy", "MM/dd/yyyy", "MMMM d", "d MMMM", "yyyyMMdd"] {
            f.dateFormat = fmt; needles.append(Needle(f.string(from: Date()), asWord: false))
        }
        for n in needles where n.text.count > 2 {
            XCTAssertFalse(n.found(in: r.page), "the page holds \(n.text)")
            XCTAssertFalse(n.found(in: json), "the data holds \(n.text)")
        }
    }

    /// One thing the privacy test looks for: a path, marker or date is found anywhere; a name is found unless a letter
    /// touches it on either side (digits, "_", punctuation and the ends of the text don't count). Case counts, as it always has.
    struct Needle {
        let text: String
        let asWord: Bool
        init(_ text: String, asWord: Bool) { self.text = text; self.asWord = asWord }

        func found(in page: String) -> Bool {
            guard !text.isEmpty else { return false }
            guard asWord else { return page.contains(text) }
            var from = page.startIndex
            while from < page.endIndex, let r = page.range(of: text, options: .literal, range: from..<page.endIndex) {
                let before = r.lowerBound == page.startIndex || !page[page.index(before: r.lowerBound)].isLetter
                let after = r.upperBound == page.endIndex || !page[r.upperBound].isLetter
                if before && after { return true }
                from = page.index(after: r.lowerBound)
            }
            return false
        }
    }

    /// A name is not found where a letter touches it, so "mac" is not in "mackerel".
    func testANameNeedleIsNotFoundInsideALongerWord() {
        let mac = Needle("mac", asWord: true)
        XCTAssertFalse(mac.found(in: "mackerel"), "mackerel")
        XCTAssertFalse(mac.found(in: "a tin of mackerel"), "a tin of mackerel")
        XCTAssertFalse(mac.found(in: "imac"), "imac")
        XCTAssertFalse(mac.found(in: "Tarmac"), "Tarmac")
        XCTAssertFalse(Needle("Mac", asWord: true).found(in: "built on mac today"), "case counts")
    }

    /// Every way a name can sit in text without a letter touching it is still caught.
    func testANameNeedleCatchesEveryPlantedLeak() {
        let mac = Needle("mac", asWord: true)
        XCTAssertTrue(mac.found(in: "built on mac today"), "built on mac today")
        XCTAssertTrue(mac.found(in: "mac"), "mac alone")
        XCTAssertTrue(mac.found(in: "mac."), "mac.")
        XCTAssertTrue(mac.found(in: "(mac)"), "(mac)")
        XCTAssertTrue(mac.found(in: "mac's"), "mac's")
        XCTAssertTrue(mac.found(in: "/x/mac/y"), "/x/mac/y")
        XCTAssertTrue(mac.found(in: "mac@host"), "mac@host")
        XCTAssertTrue(mac.found(in: "mac_2"), "mac_2")
        XCTAssertTrue(mac.found(in: "mac2"), "mac2")
        XCTAssertTrue(mac.found(in: "2mac"), "2mac")
        XCTAssertTrue(mac.found(in: "mackerel, then mac"), "a later mac after mackerel")
        XCTAssertTrue(Needle("Mac", asWord: true).found(in: "Mac-mini"), "Mac-mini")
    }

    /// Paths, markers and dates stay substring matches.
    func testPathAndDateNeedlesMatchAnywhere() {
        XCTAssertTrue(Needle("/Users/", asWord: false).found(in: "/Users/someone/y"), "/Users/someone/y")
        XCTAssertTrue(Needle("20270101", asWord: false).found(in: "20270101x"), "a date inside a longer run")
        XCTAssertTrue(Needle("mac", asWord: false).found(in: "mackerel"), "a substring needle matches anywhere")
    }

    /// The host-name needle, planted in a page, is reported: whole-word matching still catches a real leak.
    func testAPlantedHostNameIsFound() throws {
        let r = try export(Self.plan9, length: "trailer")
        let host = ProcessInfo.processInfo.hostName.split(separator: ".").first.map(String.init) ?? ""
        let needle = Needle(host.count > 2 ? host : "planted-host", asWord: true)
        XCTAssertFalse(needle.found(in: r.page), "the page holds the host name before planting")
        let planted = r.page.replacingOccurrences(of: "</body>", with: "<p>made on \(needle.text)</p></body>")
        XCTAssertNotEqual(planted, r.page, "the plant went in")
        XCTAssertTrue(needle.found(in: planted), "a planted host name is found")
    }

    /// A pack or a drawing with a licence is refused, quoting it; nothing is written.
    func testALicenceRefusesTheExport() throws {
        let copy = temp("Licensed.stagedreel")
        try FileManager.default.copyItem(at: Self.plan9, to: copy)
        let pj = copy.appendingPathComponent("pack.json")
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: pj)) as! [String: Any]
        top["licence"] = "Drawn for a story; all rights reserved."
        try JSONSerialization.data(withJSONObject: top).write(to: pj)
        XCTAssertThrowsError(try ReelExport.source(copy)) { e in
            XCTAssertTrue((e as? ReelExport.Refused)?.message.contains("all rights reserved") ?? false)
        }
        let out = temp("drawing.html")
        XCTAssertThrowsError(try ReelExport.write(try ReelExport.source(Self.houseReels.appendingPathComponent("licence.reel")), to: out)) { e in
            XCTAssertNotNil(e as? ReelExport.Refused)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
    }

    /// A person's reel with no catalogue of its own resolves its drawings through the catalogues on the Mac; a licensed
    /// drawing found there refuses the export too, naming that drawing's licence.
    func testALicensedDrawingFromTheMacsCataloguesRefusesTheExport() throws {
        let saved = HouseReel.catalogues
        defer { HouseReel.catalogues = saved }
        HouseReel.catalogues = [Self.houseReels.appendingPathComponent("licensed")]
        let top: [String: Any] = ["format": "staging/2", "title": "Mine", "places": ["p": ["frame": "open"]],
            "scenes": [["id": "s", "place": "p", "pieces": [["use": "test/settings/licensed-stone", "x": 400, "y": 1700]]]]]
        let reel = temp("mine.reel")
        try JSONSerialization.data(withJSONObject: top).write(to: reel)
        let licence = try XCTUnwrap(try HouseReel(path: reel.path).licences.first)
        let out = temp("mine.html")
        XCTAssertThrowsError(try ReelExport.write(try ReelExport.source(reel), to: out)) { e in
            XCTAssertTrue((e as? ReelExport.Refused)?.message.contains(licence) ?? false, "the line names the drawing's licence")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
    }

    /// A licensed pack's reel, reached through its own reel file (the app's menu while it plays), is refused too, for
    /// both the web page and Share Reel File.
    func testAPackLicenceCoversItsReelFiles() throws {
        let copy = temp("Licensed.stagedreel")
        try FileManager.default.copyItem(at: Self.plan9, to: copy)
        let pj = copy.appendingPathComponent("pack.json")
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: pj)) as! [String: Any]
        top["licence"] = "Drawn for a story; all rights reserved."
        try JSONSerialization.data(withJSONObject: top).write(to: pj)
        let reel = copy.appendingPathComponent("reels/trailer.reel")
        XCTAssertEqual(ReelExport.enclosingPack(reel)?.standardizedFileURL, copy.standardizedFileURL)
        XCTAssertThrowsError(try ReelExport.source(reel)) { e in
            XCTAssertTrue((e as? ReelExport.Refused)?.message.contains("all rights reserved") ?? false)
        }
        XCTAssertThrowsError(try ReelExport.shareFile(reel)) { e in
            XCTAssertTrue((e as? ReelExport.Refused)?.message.contains("all rights reserved") ?? false)
        }
        // the unlicensed pack's reel file exports as itself
        XCTAssertNoThrow(try ReelExport.source(Self.plan9.appendingPathComponent("reels/trailer.reel")))
    }

    /// Text from the reel can't break out of where it goes: the title in the page's HTML, the data's script element,
    /// and the words over the frame.
    func testReelTextIsEscaped() throws {
        let nasty = "A <b>&amp;</b> \"quote\" </script><script>alert(1)</script> {{DATA}} \u{0}end"
        let top: [String: Any] = ["format": "staging/2", "title": nasty, "credit": nasty,
            "catalogue": Self.houseReels.appendingPathComponent("../catalogue").standardizedFileURL.path,
            "places": ["p": ["frame": "open"]],
            "scenes": [["id": "s", "title": nasty, "place": "p", "card": ["title": "</script> & <", "seconds": 1],
                        "actors": ["tai": ["use": "turk-street/cast/tai"]], "start": ["tai": [300, 1780]],
                        "actions": [["actor": "tai", "verb": "say", "text": nasty, "seconds": 3]]]]]
        let reel = temp("nasty.reel")
        try JSONSerialization.data(withJSONObject: top).write(to: reel)
        let r = try export(reel, fps: 4)
        XCTAssertEqual(r.page.components(separatedBy: "</script>").count - 1, 2, "only the page's own two script elements end")
        XCTAssertFalse(r.page.contains("<b>"))
        XCTAssertFalse(r.page.contains("alert(1)</script>"))
        XCTAssertEqual(r.data["title"] as? String, nasty)
        let texts = (r.data["texts"] as! [String]).joined()
        XCTAssertTrue(texts.contains("&lt;/script&gt; &amp; &lt;"), "the card's words are escaped")
    }

    /// Cancel part way through: the running workers stop, nothing is left, and the error is CancellationError.
    func testCancelPartWayLeavesNothing() throws {
        let out = temp("halfway.html")
        var seen = 0.0
        let lock = NSLock()
        XCTAssertThrowsError(try ReelExport.write(try ReelExport.source(Self.plan9, length: "trailer"), to: out, progress: { f in
            lock.lock(); seen = f; lock.unlock()
        }, cancelled: { lock.lock(); defer { lock.unlock() }; return seen > 0.05 })) { e in
            XCTAssertTrue(e is CancellationError)
        }
        XCTAssertGreaterThan(seen, 0.05, "it had started")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.deletingLastPathComponent().path), [])
    }

    /// An older staging/1 reel is refused with a plain line.
    func testAnOlderReelIsRefused() {
        for name in ["the-cabin-on-the-cliff", "the-last-roll", "the-window"] {
            let url = Self.root.appendingPathComponent("Resources/\(name).reel")
            XCTAssertEqual(ReelExport.notExportable(url), ReelExport.olderReel)
            XCTAssertThrowsError(try ReelExport.source(url)) { e in
                XCTAssertEqual((e as? ReelExport.Refused)?.message, "This older kind of reel can't be saved as a web page yet.")
            }
        }
    }

    /// Cancelling leaves no file, not even the part written.
    func testCancelLeavesNothing() throws {
        let out = temp("cancelled.html")
        XCTAssertThrowsError(try ReelExport.write(try ReelExport.source(Self.plan9, length: "trailer"), to: out, cancelled: { true })) { e in
            XCTAssertTrue(e is CancellationError)
        }
        let left = try FileManager.default.contentsOfDirectory(atPath: out.deletingLastPathComponent().path)
        XCTAssertEqual(left, [])
    }

    /// The same reel gives the same bytes, however many scenes are baked at once.
    func testWorkersDontChangeTheBytes() throws {
        var o = ReelExport.Options()
        let src = try ReelExport.source(Self.plan9, length: "trailer")
        let a = temp("a.html"), b = temp("b.html")
        o.pieceSeconds = 5
        o.workers = 1; _ = try ReelExport.write(src, to: a, options: o)
        o.workers = 4; _ = try ReelExport.write(src, to: b, options: o)
        XCTAssertEqual(try Data(contentsOf: a), try Data(contentsOf: b))
    }

    /// The save panel starts on the trailer, plus the length being watched; the first length without a trailer.
    func testDefaultLengths() {
        let all = ["trailer", "summary", "abridged", "full"]
        XCTAssertEqual(ReelExport.defaultLengths(all, watching: nil), ["trailer"])
        XCTAssertEqual(ReelExport.defaultLengths(all, watching: "trailer"), ["trailer"])
        XCTAssertEqual(ReelExport.defaultLengths(all, watching: "full"), ["trailer", "full"])
        XCTAssertEqual(ReelExport.defaultLengths(["summary", "full"], watching: nil), ["summary"])
        XCTAssertEqual(ReelExport.defaultLengths(["summary", "full"], watching: "full"), ["summary", "full"])
        XCTAssertEqual(ReelExport.defaultLengths(["full"], watching: "full"), ["full"])
    }

    /// Share Reel File… hands over the stored pack itself: the same file, every byte as stored. A licence refuses it.
    func testSharingGivesTheStoredBytes() throws {
        func tree(_ u: URL) throws -> [String: Data] {
            var out: [String: Data] = [:]
            let e = FileManager.default.enumerator(at: u, includingPropertiesForKeys: [.isRegularFileKey])!
            for case let f as URL in e where (try f.resourceValues(forKeys: [.isRegularFileKey])).isRegularFile == true {
                out[String(f.path.dropFirst(u.path.count))] = try Data(contentsOf: f)
            }
            return out
        }
        let shared = try ReelExport.shareFile(Self.plan9)
        XCTAssertEqual(shared.standardizedFileURL, Self.plan9.standardizedFileURL)
        XCTAssertEqual(try tree(shared), try tree(Self.plan9))
        let reel = Self.houseReels.appendingPathComponent("m1-walk.reel")
        XCTAssertEqual(try Data(contentsOf: try ReelExport.shareFile(reel)), try Data(contentsOf: reel))
        XCTAssertEqual(try ReelExport.shareFile(Self.root.appendingPathComponent("Resources/the-window.reel")).lastPathComponent, "the-window.reel")
        let copy = temp("Licensed.stagedreel")
        try FileManager.default.copyItem(at: Self.plan9, to: copy)
        let pj = copy.appendingPathComponent("pack.json")
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: pj)) as! [String: Any]
        top["licence"] = "Drawn for a story; all rights reserved."
        try JSONSerialization.data(withJSONObject: top).write(to: pj)
        XCTAssertThrowsError(try ReelExport.shareFile(copy)) { e in
            XCTAssertEqual((e as? ReelExport.Refused)?.message, "This reel can't be shared: its drawings carry a licence, \u{201C}Drawn for a story; all rights reserved.\u{201D}, and Staged can't tell whether that allows sharing.")
        }
        XCTAssertThrowsError(try ReelExport.shareFile(Self.houseReels.appendingPathComponent("licence.reel")))
    }

    /// "Made with Staged 1.1" keeps step with the app's version (major and minor only).
    func testMadeWithMatchesTheAppVersion() throws {
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: Self.root.appendingPathComponent("Info.plist")), format: nil) as! [String: Any]
        let v = (plist["CFBundleShortVersionString"] as! String).split(separator: ".").prefix(2).joined(separator: ".")
        XCTAssertEqual(ReelExport.appVersion, v)
        XCTAssertEqual(ReelExport.madeWith, "Made with Staged \(v)")
    }
}
