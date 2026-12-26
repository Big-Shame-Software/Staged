import XCTest
import CoreGraphics
@testable import StageCore

// The release checks that need no window (AC2; AUTOCHECK-RESEARCH.md, "The 15 checks"): one test class per manual
// check, named after its number, run by the gate's `swift test`. Each reads what it expects from the bundled files
// (Resources/Packs, Tests/house) or writes it once here with the file it came from; none copies a number from the
// code it checks.
//
// Not here: check 15 (sink and swim). SW1's tests already prove it on its test reels: see
// HouseWaterTests.testEveryMarkIsClippedToAboveTheSurface (sw1-sink's plunge and held dive, sw1-swim's jump and wade,
// at set times: every mark of the actor clipped to above the surface, one wave line while it is part under) and
// HouseWaterTests.testNothingIsDrawnBelowTheSurfaceInTheRenderedPicture (the pixels below the surface are the water's).

/// The bundled files the checks read.
enum ReleaseCheckFiles {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let resources = repo.appendingPathComponent("Resources")
    static let plan9 = resources.appendingPathComponent("Packs/Plan 9 from Outer Space.stagedreel")
    static let streetScene = resources.appendingPathComponent("Packs/Street Scene.stagedreel")
    /// The house folder the app bundles as Contents/Resources/catalogue and /productions (project.yml).
    static let house = repo.appendingPathComponent("Tests/house")
    static let productions = house.appendingPathComponent("productions")

    /// A pack's lengths, as its pack.json lists them: the length's name and its reel file.
    static func lengths(_ pack: URL) throws -> [(name: String, reel: URL)] {
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: pack.appendingPathComponent("pack.json"))) as? [String: Any])
        let ls = try XCTUnwrap(top["lengths"] as? [[String: Any]])
        return try ls.map { (try XCTUnwrap($0["length"] as? String), pack.appendingPathComponent(try XCTUnwrap($0["reel"] as? String))) }
    }

    /// Street Scene's rights notice, as Help ▸ How we made Street Scene quotes it (Help/how-we-made-street-scene.html,
    /// "How the reel was made").
    static let streetSceneNotice = "Adapted from Street Scene (1929) by Elmer Rice, which is in the public domain in the United States. It may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show this reel."
    /// Its content note, from the same page ("The content note"): the opening card's two lines.
    static let streetSceneContentNote = ["This 1929 play has bigoted remarks of its time.", "Each is marked with red horns on the speaker."]
}

// MARK: - Check 1: balloons inside the picture

/// Check 1 (Plan 9's trailer and summary play): every balloon in every scene of every length of Plan 9 and Street
/// Scene lies inside the frame, every drawn part of it (body, tail, thought rings), at its start, its middle and just
/// before its end, and at four points between, as the speaker and the camera move.
final class ReleaseCheck1BalloonsInsideTheFrameTests: XCTestCase {
    /// Whether every drawn part of the balloon is inside the picture, less the outline's width (so its stroke is too).
    /// The outline is 0.004 of the picture's width: HouseText's Metrics, D1.
    static func inside(_ b: HouseText.PlacedBalloon, view: CGRect, letter: CGFloat) -> Bool {
        let w = 0.004 * view.width
        let box = view.insetBy(dx: w, dy: w).insetBy(dx: -1e-6, dy: -1e-6)
        var ok = box.contains(b.rect) && box.contains(b.tip)
        if let tri = HouseText.tailTriangle(b, letter: letter) { ok = ok && tri.allSatisfy { box.contains($0) } }
        for r in b.rings { ok = ok && box.contains(r) }
        return ok
    }

    func assertEveryBalloonInside(_ pack: URL, file: StaticString = #filePath, line: UInt = #line) throws {
        let lengths = try ReleaseCheckFiles.lengths(pack)
        XCTAssertEqual(lengths.map(\.name), ["trailer", "summary", "abridged", "full"], file: file, line: line)
        for (length, url) in lengths {
            let r = try HouseReel(path: url.path)
            var seen = 0, written = 0, outside: [String] = []
            for (i, p) in r.plans.enumerated() {
                let said = p.balloons.filter { $0.t0 < p.duration }
                written += said.count
                var shown = Set<Int>()
                // start, four points between, and just before the end
                let times = Set(said.flatMap { b -> [Double] in
                    let end = max(b.t0, min(b.t1, p.duration) - 0.01)
                    return [0, 0.2, 0.4, 0.6, 0.8].map { b.t0 + $0 * (end - b.t0) } + [end]
                }).sorted()
                for t in times {
                    let vb = try HouseReel.render(p, t: t, recipes: r.recipes, layoutOnly: true).viewBox
                    let lay = HouseReel.textLayout(p, at: t, view: vb)
                    for b in lay.balloons {
                        if let k = said.firstIndex(where: { $0.text == b.spec.text && $0.t0 <= t && t < $0.t1 }) { shown.insert(k) }
                        if !Self.inside(b, view: vb, letter: lay.letter), outside.count < 10 {
                            outside.append("scene \(i) (\(p.id)) at \(String(format: "%.2f", t)) s: \(b.rect) tip \(b.tip) in \(vb)")
                        }
                    }
                }
                seen += shown.count
            }
            XCTAssertEqual(outside, [], "\(pack.lastPathComponent) \(length): balloons outside the frame", file: file, line: line)
            XCTAssertGreaterThan(written, 0, "\(length) has balloons", file: file, line: line)
            XCTAssertEqual(seen, written, "\(pack.lastPathComponent) \(length): every balloon was looked at", file: file, line: line)
        }
    }

    func testEveryPlan9BalloonIsInsideTheFrame() throws { try assertEveryBalloonInside(ReleaseCheckFiles.plan9) }
    func testEveryStreetSceneBalloonIsInsideTheFrame() throws { try assertEveryBalloonInside(ReleaseCheckFiles.streetScene) }
}

// MARK: - Check 2: Street Scene's marked lines

/// Check 2 (Street Scene's trailer and a marked line): at each marked line the planner puts the horns on the speaker
/// and a red ring on the balloon, and neither one line earlier. The parity gate does not cover this: check-parity.sh
/// draws only Resources/*.reel and Tests/reels/*.reel (staging/1), never a pack's reels.
final class ReleaseCheck2MarkedLinesTests: XCTestCase {
    /// The marked lines, once, from Help ▸ How we made Street Scene (Help/how-we-made-street-scene.html, "The marked
    /// lines"): scene number and speaker, in the play's order. The scene numbers are the reel's scene ids (u2 is scene 2)
    /// and the speakers its actor ids ("Mrs. Jones" is mrs-jones).
    static let fullLength: [String] = [
        "u2 mrs-jones", "u2 mrs-jones", "u2 mrs-jones",
        "u3 mrs-jones",
        "u7 miss-simpson",
        "u8 maurrant", "u8 mrs-jones", "u8 maurrant", "u8 jones", "u8 jones", "u8 maurrant", "u8 maurrant", "u8 maurrant",
        "u11 mrs-jones",
        "u15 vincent", "u15 vincent",
        "u17 mae",
        "u21 lippo", "u21 lippo",
        "u23 mrs-jones",
        "u29 vincent", "u29 vincent", "u29 vincent",
    ]
    /// The same page: "There are 23 marked lines, all in the full length. The abridged length keeps three of them (in
    /// scenes 3 and 15). The summary and the trailer have none."
    static let count = (full: 23, abridged: 3)
    static let abridgedScenes: Set<String> = ["u3", "u15"]

    /// The horns' red, `#c8402f` (FORMAT-2 §3.6, D-0058), within a small tolerance, in the pixels of `rect`.
    func redPixels(_ img: CGImage, in rect: CGRect) -> Int {
        let d = img.pixelData, w = img.width, h = img.height
        let x0 = max(0, Int(rect.minX.rounded(.down))), x1 = min(w, Int(rect.maxX.rounded(.up)))
        let y0 = max(0, Int(rect.minY.rounded(.down))), y1 = min(h, Int(rect.maxY.rounded(.up)))
        guard x0 < x1, y0 < y1 else { return 0 }
        var c = 0
        for y in y0..<y1 {
            for x in x0..<x1 {
                let i = 4 * (y * w + x)
                if abs(Int(d[i]) - 0xc8) < 6 && abs(Int(d[i + 1]) - 0x40) < 6 && abs(Int(d[i + 2]) - 0x2f) < 6 { c += 1 }
            }
        }
        return c
    }

    /// The ring's band around a balloon, in the image's pixels: the lower half of its body, widened by three outline
    /// widths (the ring is a stroke three outlines wide around it; the balloon's own horns sit on its top edge).
    func ringBand(_ b: HouseText.PlacedBalloon, view vb: CGRect, image: CGImage) -> CGRect {
        let W = CGFloat(image.width), H = CGFloat(image.height)
        let k = min(W / vb.width, H / vb.height)
        let ox = (W - vb.width * k) / 2, oy = (H - vb.height * k) / 2
        let o = 3 * 0.004 * vb.width
        let r = CGRect(x: b.rect.minX - o, y: b.rect.midY, width: b.rect.width + 2 * o, height: b.rect.height / 2 + o)
        return CGRect(x: ox + (r.minX - vb.minX) * k, y: oy + (r.minY - vb.minY) * k, width: r.width * k, height: r.height * k)
    }

    struct Seen { var lines: [String] = []; var checkedEarlier = 0 }

    /// Every marked line of one length: its scene and speaker, in order; each checked at its first balloon, with the
    /// line before it checked too when that line is not marked itself.
    func check(_ url: URL, file: StaticString = #filePath, line: UInt = #line) throws -> Seen {
        let r = try HouseReel(path: url.path)
        var seen = Seen()
        for (i, p) in r.plans.enumerated() {
            for m in p.marks.sorted(by: { $0.t0 < $1.t0 }) {
                let speaker = p.actors[m.actor].name
                let what = "\(url.lastPathComponent) \(p.id) \(speaker) at \(m.t0)"
                seen.lines.append("\(p.id) \(speaker)")
                // the marked line: the speaker's balloon that starts with the mark
                let b = try XCTUnwrap(p.balloons.first { $0.actor == m.actor && abs($0.t0 - m.t0) < 1e-6 }, "\(what): a balloon", file: file, line: line)
                let t = (b.t0 + b.t1) / 2
                let f = try HouseReel.render(p, t: t, recipes: r.recipes)
                let lay = HouseReel.textLayout(p, at: t, view: f.viewBox)
                let placed = try XCTUnwrap(lay.balloons.first { $0.spec.text == b.text }, "\(what): laid out", file: file, line: line)
                XCTAssertTrue(placed.spec.horns, "\(what): the balloon wears the mark", file: file, line: line)
                // horns on the speaker: a pair, one each side of the head the balloon points at, their tips where it
                // points (the balloon points at the top of the head, raised by the horns)
                let horns = f.marks.filter { $0.part == "horns" }.map { $0.path.boundingBoxOfPath }
                let head = try XCTUnwrap(placed.spec.head, file: file, line: line)
                let pair = horns.filter { abs($0.midX - head.x) < 40 }
                let u = pair.reduce(CGRect.null) { $0.union($1) }
                XCTAssertEqual(pair.count, 2, "\(what): a pair of horns at the speaker's head \(head); horns \(horns)", file: file, line: line)
                XCTAssertTrue(pair.contains { $0.midX < head.x } && pair.contains { $0.midX > head.x }, "\(what): one each side", file: file, line: line)
                XCTAssertEqual(u.minY, head.y, accuracy: 2, "\(what): their tips at the top the balloon points at", file: file, line: line)
                // the red ring, drawn: red in the band round the balloon's lower half
                let img = try XCTUnwrap(r.image(scene: i, t: p.lead + t, width: 960), file: file, line: line)
                XCTAssertGreaterThan(redPixels(img, in: ringBand(placed, view: f.viewBox, image: img)), 20, "\(what): a red ring", file: file, line: line)

                // one line earlier: the last balloon to end before the mark, if no mark is on at its middle
                guard let before = p.balloons.filter({ $0.t1 <= m.t0 + 1e-6 }).max(by: { $0.t1 < $1.t1 }) else { continue }
                let e = (before.t0 + before.t1) / 2
                if p.marks.contains(where: { $0.t0 <= e && e < $0.t1 }) { continue }      // a marked line just before
                let fe = try HouseReel.render(p, t: e, recipes: r.recipes)
                let le = HouseReel.textLayout(p, at: e, view: fe.viewBox)
                XCTAssertFalse(le.balloons.contains { $0.spec.horns }, "\(what): no marked balloon one line earlier", file: file, line: line)
                XCTAssertFalse(fe.marks.contains { $0.part == "horns" }, "\(what): no horns one line earlier", file: file, line: line)
                if let pe = le.balloons.first(where: { $0.spec.text == before.text }) {
                    let ie = try XCTUnwrap(r.image(scene: i, t: p.lead + e, width: 960), file: file, line: line)
                    XCTAssertEqual(redPixels(ie, in: ringBand(pe, view: fe.viewBox, image: ie)), 0, "\(what): no red ring one line earlier", file: file, line: line)
                }
                seen.checkedEarlier += 1
            }
        }
        return seen
    }

    func testTheFullLengthMarksTheLinesHelpLists() throws {
        let s = try check(ReleaseCheckFiles.streetScene.appendingPathComponent("reels/full.reel"))
        XCTAssertEqual(Self.fullLength.count, Self.count.full)
        XCTAssertEqual(s.lines, Self.fullLength)
        XCTAssertGreaterThanOrEqual(s.checkedEarlier, 8, "the line before the first of each run of marked lines")
    }

    func testTheAbridgedLengthKeepsThreeInScenes3And15() throws {
        let s = try check(ReleaseCheckFiles.streetScene.appendingPathComponent("reels/abridged.reel"))
        XCTAssertEqual(s.lines.count, Self.count.abridged)
        XCTAssertEqual(Set(s.lines.map { String($0.split(separator: " ")[0]) }), Self.abridgedScenes)
        for l in s.lines { XCTAssertTrue(Self.fullLength.contains(l), "\(l) is one of the full length's") }
        XCTAssertGreaterThan(s.checkedEarlier, 0)
    }

    func testTheSummaryAndTrailerHaveNone() throws {
        for n in ["summary", "trailer"] {
            let r = try HouseReel(path: ReleaseCheckFiles.streetScene.appendingPathComponent("reels/\(n).reel").path)
            XCTAssertTrue(r.plans.allSatisfy { $0.marks.isEmpty }, n)
            for p in r.plans {
                for b in p.balloons where b.t0 < p.duration {
                    let t = (b.t0 + b.t1) / 2
                    XCTAssertFalse(HouseReel.textLayout(p, at: t, view: CGRect(x: 0, y: 0, width: 1600, height: 900)).balloons.contains { $0.spec.horns }, "\(n) \(p.id) at \(t)")
                }
            }
        }
    }
}

// MARK: - Check 3: the opening card

/// Check 3 (the opening card's notice and content note): in every length of Street Scene, the opening card holds the
/// US public-domain notice, the "until the end of 2037" wording and the red-horns sentence, and stays up at least as
/// long as its words take to read at Standard.
final class ReleaseCheck3OpeningCardTests: XCTestCase {
    /// The reading rate at Standard: 14 characters a second (D-0074, "What the formula is"; the player's Standard is
    /// the reel as written).
    static let standardCharactersPerSecond = 14.0

    func testEveryLengthOpensOnTheNoticeAndTheContentNote() throws {
        let lengths = try ReleaseCheckFiles.lengths(ReleaseCheckFiles.streetScene)
        XCTAssertEqual(lengths.count, 4)
        for (name, url) in lengths {
            let r = try HouseReel(path: url.path)
            let card = try XCTUnwrap(r.plans.first?.opening, "\(name): an opening card")
            let notice = try XCTUnwrap(card.notice, "\(name): the notice is on the card")
            XCTAssertEqual(notice, ReleaseCheckFiles.streetSceneNotice, name)
            XCTAssertTrue(notice.contains("in the public domain in the United States"), name)
            XCTAssertTrue(notice.contains("until the end of 2037"), name)
            XCTAssertEqual(card.lines, ReleaseCheckFiles.streetSceneContentNote, name)
            XCTAssertTrue(card.lines.contains("Each is marked with red horns on the speaker."), name)
            XCTAssertEqual(r.rightsNotice, notice, "\(name): the reel's notice is the card's")

            // long enough to read: its seconds at least its text ÷ the Standard rate
            let text = ([card.title] + card.lines + [notice]).joined(separator: " ")
            let need = Double(text.count) / Self.standardCharactersPerSecond
            XCTAssertGreaterThanOrEqual(card.seconds, need, "\(name): \(card.seconds) s for \(text.count) characters")
            // and the player shows it for those seconds at Standard: the first word item is the card, from 0
            let clock = r.wordClock(scene: 0)
            let first = try XCTUnwrap(clock.items.first)
            XCTAssertEqual(first.lowerBound, 0)
            XCTAssertEqual(first.upperBound, card.seconds - WordClock.holdLead, accuracy: 1e-9)
            XCTAssertEqual(clock.shown(card.seconds, factor: ReadingSpeed.standard.factor), card.seconds)
        }
    }
}

// MARK: - Check 4: Credits

/// Check 4 (Credits): Help ▸ Credits has an entry for Street Scene naming Elmer Rice with its notice beside it, one for
/// Plan 9, and one for each house production in the bundled productions/ folder.
///
/// The page's entries are gathered in the app (AboutAndHelp.swift, `showCredits`), not in StageCore. This test gathers
/// them the same way from the same folders (the top-level reels and the house productions, then the starter packs,
/// each pack once through `ReelCredits.add`) and checks the HTML `ReelCredits.html` makes of them.
final class ReleaseCheck4CreditsTests: XCTestCase {
    func entries() throws -> [ReelCredits.Entry] {
        let fm = FileManager.default
        let top = try fm.contentsOfDirectory(atPath: ReleaseCheckFiles.resources.path).filter { $0.hasSuffix(".reel") || $0.hasSuffix(".json") }
            .map { ReleaseCheckFiles.resources.appendingPathComponent($0) }
        let houses = try fm.contentsOfDirectory(atPath: ReleaseCheckFiles.productions.path).filter { $0.hasSuffix(".reel") }
            .map { ReleaseCheckFiles.productions.appendingPathComponent($0) }
        var out: [ReelCredits.Entry] = []
        for url in (top + houses).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard let t = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], t["scenes"] != nil else { continue }
            let title = StageRunner.field("title", path: url.path)
            out.append(ReelCredits.Entry(title: title.isEmpty ? url.deletingPathExtension().lastPathComponent : title,
                                         credit: StageRunner.field("credit", path: url.path),
                                         film: StageRunner.field("film", path: url.path), notice: ReelCredits.notice(top: t)))
        }
        for pack in ReelShelf.starter(resources: ReleaseCheckFiles.resources).packs {
            if let e = ReelCredits.entry(pack: pack) { ReelCredits.add(e, to: &out) }
        }
        return out
    }

    /// The page's entries as written: each `<h2>` and the paragraphs after it, up to the next `<h2>`.
    func sections(_ html: String) -> [(title: String, body: String)] {
        html.components(separatedBy: "<h2>").dropFirst().map { part in
            let t = part.components(separatedBy: "</h2>")
            return (t[0], t.dropFirst().joined(separator: "</h2>"))
        }
    }

    func testStreetScenePlan9AndEveryHouseProductionHaveAnEntry() throws {
        let html = ReelCredits.html(try entries())
        let secs = sections(html)
        // Street Scene: Elmer Rice in its credit, and its notice beside it (Help's text, escaped as the page escapes it)
        let ss = try XCTUnwrap(secs.first { $0.title == "Street Scene" }, "an entry for Street Scene")
        XCTAssertTrue(ss.body.contains("Elmer Rice"))
        XCTAssertTrue(ss.body.contains("<p class=\"notice\">\(ReelCredits.escape(ReleaseCheckFiles.streetSceneNotice))</p>"), ss.body)
        XCTAssertEqual(secs.filter { $0.title == "Street Scene" }.count, 1, "once")
        // Plan 9, from its pack's own title
        let p9 = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: ReleaseCheckFiles.plan9.appendingPathComponent("pack.json"))) as? [String: Any])
        let p9Title = try XCTUnwrap(p9["title"] as? String)
        XCTAssertEqual(secs.filter { $0.title == ReelCredits.escape(p9Title) }.count, 1, "an entry for \(p9Title)")
        // one entry per house production, by the title in its own file
        let files = try FileManager.default.contentsOfDirectory(atPath: ReleaseCheckFiles.productions.path).filter { $0.hasSuffix(".reel") }
        XCTAssertGreaterThan(files.count, 0)
        for f in files {
            let title = StageRunner.field("title", path: ReleaseCheckFiles.productions.appendingPathComponent(f).path)
            XCTAssertFalse(title.isEmpty, f)
            XCTAssertEqual(secs.filter { $0.title == ReelCredits.escape(title) }.count, 1, "\(f): one entry, \(title)")
        }
    }
}

// MARK: - Check 8: the reading speed

/// Check 8 (a slower reading speed keeps a balloon up longer), the maths: Slower's total is Standard's plus a quarter of
/// the reel's word time; the first balloon lasts 1.25 times as long; changing the speed keeps the moment (the same scene
/// and scene time, so the picture does not jump; D-0074: "Changing the speed keeps the picture at the same moment");
/// Standard gives exactly the timeline the player has always had.
final class ReleaseCheck8ReadingSpeedTests: XCTestCase {
    /// Slower gives the words 1.25 times their time (D-0074).
    static let slower = 1.25

    override func tearDown() {
        _ = try? StageRunner.open(HouseTextTests.textPath)
        super.tearDown()
    }

    func testSlowerStretchesTheWordsOnlyAndStandardIsUnchanged() throws {
        for pack in [ReleaseCheckFiles.plan9, ReleaseCheckFiles.streetScene] {
            let url = pack.appendingPathComponent("reels/trailer.reel")
            let r = try HouseReel(path: url.path)
            _ = try StageRunner.open(url.path)
            let name = pack.lastPathComponent
            let plain = StageRunner.timeline(), standard = StageRunner.timeline(speed: .standard), slow = StageRunner.timeline(speed: .slower)
            // Standard: exactly the old total and scene lengths
            XCTAssertEqual(standard.durations, plain.durations, name)
            XCTAssertEqual(standard.total, plain.total, name)
            XCTAssertEqual(plain.durations, (0..<r.sceneCount).map { max(1, r.duration(scene: $0)) }, name)
            // Slower: longer, by a quarter of the time words are on screen
            let words = (0..<r.sceneCount).map { r.wordClock(scene: $0).wordSeconds }.reduce(0, +)
            XCTAssertGreaterThan(words, 0, name)
            XCTAssertGreaterThan(slow.total, standard.total, name)
            XCTAssertEqual(slow.total - standard.total, (Self.slower - 1) * words, accuracy: 1e-6, name)
            // the reel's first balloon stays up 1.25 times as long
            let k = try XCTUnwrap(r.plans.firstIndex { !$0.balloons.isEmpty }, name)
            let p = r.plans[k], b = try XCTUnwrap(p.balloons.min { $0.t0 < $1.t0 }, name)
            let clock = r.wordClock(scene: k)
            let at = (b.t0 + p.lead, b.t1 + p.lead)
            let std = clock.shown(at.1, factor: 1) - clock.shown(at.0, factor: 1)
            let slo = clock.shown(at.1, factor: ReadingSpeed.slower.factor) - clock.shown(at.0, factor: ReadingSpeed.slower.factor)
            XCTAssertEqual(std, b.t1 - b.t0, accuracy: 1e-9, name)
            XCTAssertGreaterThan(slo, std, name)
            XCTAssertEqual(slo, Self.slower * std, accuracy: 1e-9, name)
            // the speed changes and the picture stays: the same scene at the same scene time, there and back
            // forty even positions, and just either side of each scene's start
            let edges = (0..<standard.count).flatMap { [standard.start(of: $0) - 0.001, standard.start(of: $0) + 0.001] }
            for s in (Array(stride(from: 0.0, to: standard.total, by: standard.total / 40)) + edges) where s >= 0 && s < standard.total {
                let i = standard.index(at: s)
                let scene = StageRunner.sceneTime(sceneIndex: i, shown: standard.localTime(at: s), speed: .standard)
                let moved = StageRunner.reelTime(s, from: .standard, to: .slower)
                XCTAssertEqual(slow.index(at: moved), i, "\(name) at \(s)")
                XCTAssertEqual(StageRunner.sceneTime(sceneIndex: i, shown: slow.localTime(at: moved), speed: .slower), scene, accuracy: 1e-9, "\(name) at \(s)")
                XCTAssertEqual(StageRunner.reelTime(moved, from: .slower, to: .standard), s, accuracy: 1e-9, "\(name) at \(s)")
            }
        }
    }
}

// MARK: - Check 14: Home and Main Street drawings

/// Check 14 (Home and Main Street drawings in the Catalogue): each named drawing is in the bundled catalogue's manifest
/// (Tests/house/catalogue/catalogue.json, bundled as Contents/Resources/catalogue) under its kind in the stock, and in
/// the Catalogue's House stock group of that kind; searches for "house front" and "barn" find drawings.
final class ReleaseCheck14HomeAndMainStreetTests: XCTestCase {
    /// The names, from AUTOCHECK-RESEARCH.md's row 14 (the manual check's list), by kind. "Shops" there is Main
    /// Street's three shop fronts.
    static let named: [(kind: String, group: String, names: [String])] = [
        ("cast", "Cast", ["Alex the parent", "Jo the parent", "Sam the older child", "Pip the little child", "Ada the grandparent",
                          "Len the grandparent", "Ray the shopkeeper", "Meg the farmer", "Ned the cook"]),
        ("animals", "Animals", ["Cat", "Horse", "Cow", "Sheep", "Hen"]),
        ("interiors", "Interiors", ["Armchair", "Bath"]),
        ("settings", "Settings", ["Grocer's shop", "Bakery", "Cafe front", "Church", "Barn"]),
    ]

    func testEachNamedDrawingIsInTheManifestAndTheCatalogueUnderItsKind() throws {
        let url = ReleaseCheckFiles.house.appendingPathComponent("catalogue/catalogue.json")
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let stock = try XCTUnwrap((top["productions"] as? [[String: Any]])?.first { $0["id"] as? String == "stock" }, "the stock")
        let drawings = try XCTUnwrap(stock["drawings"] as? [[String: Any]])
        let browser = CatalogueBrowser.load(house: ReleaseCheckFiles.house, store: nil)
        for (kind, group, names) in Self.named {
            let g = try XCTUnwrap(browser.groups(in: .houseStock).first { $0.title == group }, group)
            for n in names {
                let d = drawings.filter { $0["name"] as? String == n }
                XCTAssertEqual(d.count, 1, "\(n): once in the manifest")
                XCTAssertEqual(d.first?["source"] as? String, kind, "\(n): a \(kind) drawing")
                XCTAssertEqual(g.drawings.filter { $0.name == n }.count, 1, "\(n): in House stock ▸ \(group)")
            }
        }
    }

    func testSearchesForHouseFrontAndBarnFindDrawings() {
        let browser = CatalogueBrowser.load(house: ReleaseCheckFiles.house, store: nil)
        for q in ["house front", "barn"] {
            let hits = browser.search(q).flatMap(\.drawings)
            XCTAssertGreaterThan(hits.count, 0, q)
            XCTAssertTrue(hits.contains { $0.name.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil }, "\(q): a drawing of that name")
            XCTAssertTrue(browser.search(q).contains { $0.section == .houseStock }, "\(q): in House stock")
        }
    }
}
