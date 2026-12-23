import XCTest
import CoreGraphics
@testable import StageCore

/// The `horns` mark and the `rights` notice in house reels (chunk 7b, D-0058; FORMAT-2 §3.6, §6). The reels are
/// `c7-marks`, `c7-window`, `c7-rights`, `c7-rights-plain` and `c7-problems` in Tests/house/reels/; their lines are
/// invented. The horns are the owner's pick, "swept" (deck horns-designs-2026-12-22).
final class HouseMarkTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.reels.appendingPathComponent(n + ".reel").path) }
    func scene(_ r: HouseReel, _ id: String) -> Int { r.sceneIDs.firstIndex(of: id)! }
    func frame(_ r: HouseReel, _ s: String, _ t: Double) throws -> HouseFrame { try HouseReel.render(r.plans[scene(r, s)], t: t, recipes: r.recipes) }
    func boxes(_ f: HouseFrame, _ part: String) -> [CGRect] { f.marks.filter { $0.part == part }.map { $0.path.boundingBoxOfPath } }
    func union(_ b: [CGRect]) -> CGRect { b.reduce(CGRect.null) { $0.union($1) } }
    /// The horns' box and the box of the head they sit on (the head marks under them).
    func hornsAndHead(_ f: HouseFrame, part: String = "head") -> (horns: CGRect, head: CGRect) {
        let h = union(boxes(f, "horns"))
        let head = union(boxes(f, part).filter { $0.maxX > h.minX - 5 && $0.minX < h.maxX + 5 })
        return (h, head)
    }
    /// The horns sit on the head: centred over it, their feet inside it, their tips above its top.
    func assertOnTheHead(_ f: HouseFrame, part: String = "head", _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        let (h, head) = hornsAndHead(f, part: part)
        XCTAssertFalse(h.isNull, "\(what): no horns", file: file, line: line)
        XCTAssertEqual(h.midX, head.midX, accuracy: head.width * 0.2, "\(what): centred over the head", file: file, line: line)
        XCTAssertLessThan(h.minY, head.minY + 1, "\(what): the tips stand above the head's top", file: file, line: line)
        XCTAssertGreaterThan(h.maxY, head.minY, "\(what): the feet are on the head", file: file, line: line)
        XCTAssertLessThan(h.maxY, head.midY, "\(what): the feet stay on the upper half", file: file, line: line)
    }

    // MARK: 1. the mark follows the head

    func testTheHornsSitOnAStandingHeadAndALeaningOne() throws {
        let r = try reel("c7-marks")
        assertOnTheHead(try frame(r, "stand", 2.5), "standing")
        // lean: vincent threatens (lean 8) with devil-ears; willie, a child, wears anti-halo from 1 to 3
        let f = try frame(r, "lean", 0.5)
        assertOnTheHead(f, "leaning")
        XCTAssertEqual(boxes(f, "horns").count, 2, "one pair: vincent's")
        XCTAssertEqual(boxes(try frame(r, "lean", 2), "horns").count, 4, "two pairs: vincent's and willie's")
    }

    func testTheHornsTurnWithALeaningHead() throws {
        // the same horns, leaning and standing: the lean turns them (their box changes shape, not just place)
        let r = try reel("c7-marks")
        let p = r.plans[scene(r, "lean")]
        var straight = p, leaning = p
        let vi = p.actors.firstIndex { $0.name == "vincent" }!
        straight.actors[vi].segs = straight.actors[vi].segs.map { var s = $0; s.pose = nil; s.poseFrom = nil; return s }
        leaning.marks = [HouseReel.Mark(actor: vi, t0: 0, t1: 4)]; straight.marks = leaning.marks
        let a = union(boxes(try HouseReel.render(leaning, t: 2, recipes: r.recipes), "horns"))
        let b = union(boxes(try HouseReel.render(straight, t: 2, recipes: r.recipes), "horns"))
        XCTAssertGreaterThan(abs(a.width - b.width) + abs(a.height - b.height), 0.5, "leaning \(a) straight \(b)")
    }

    func testTheHornsFollowASeatedHeadDown() throws {
        let r = try reel("c7-marks")
        let seated = try frame(r, "seated", 3.5), standing = try frame(r, "stand", 2.5)
        assertOnTheHead(seated, "seated")
        // the same person, so the horns stand the same way on her head, seated or not
        let s = hornsAndHead(seated), t = hornsAndHead(standing)
        XCTAssertEqual(s.horns.minY - s.head.minY, t.horns.minY - t.head.minY, accuracy: 0.5)
        XCTAssertEqual(s.horns.width, t.horns.width, accuracy: 0.5)
    }

    func testTheHornsShowOnAHeadInACarWindow() throws {
        let r = try reel("c7-window")
        let f = try frame(r, "window", 2)
        assertOnTheHead(f, part: "rider", "in the window")
        // they stand out of the window (clipped only at its sides and foot), and each horn mark is clipped
        XCTAssertTrue(f.marks.filter { $0.part == "horns" }.allSatisfy { $0.clip != nil })
        XCTAssertTrue(boxes(try frame(r, "window", 4.5), "horns").isEmpty, "gone after the line (0 to 4 s)")
    }

    func testAChildsHeadWearsThemToo() throws {
        // willie, a child (whose house head is 1.25 times bigger, growing up from the neck), right of vincent
        let r = try reel("c7-marks")
        let f = try frame(r, "lean", 2)
        let pairs = boxes(f, "horns").sorted { $0.midX < $1.midX }
        XCTAssertEqual(pairs.count, 4)
        let w = union(Array(pairs.suffix(2)))
        let head = union(boxes(f, "head").filter { $0.maxX > w.minX && $0.minX < w.maxX })
        XCTAssertEqual(w.midX, head.midX, accuracy: head.width * 0.2)
        XCTAssertLessThan(w.minY, head.minY)
        XCTAssertGreaterThan(w.maxY, head.minY)
    }

    func testAMarkedSpeakersBalloonWearsTheMarkToo() throws {
        // the owner's picks: Corners horns on the balloon's top edge, and a red ring outside its plum outline
        let r = try reel("c7-marks")
        let p = r.plans[scene(r, "stand")]
        let view = CGRect(x: 0, y: 0, width: 1600, height: 900)
        let on = HouseReel.textLayout(p, at: 2.5, view: view), off = HouseReel.textLayout(p, at: 6.5, view: view)
        XCTAssertEqual(on.balloons.map(\.spec.horns), [true], "emma's marked say")
        XCTAssertTrue(off.balloons.allSatisfy { !$0.spec.horns })
        // the horns: one at each end of the top edge, standing above it, their feet across it
        let b = try XCTUnwrap(on.balloons.first).rect, L = 0.024 * view.width
        let h = HouseHorns.balloonHorns(b, letter: L).map(\.boundingBoxOfPath)
        XCTAssertEqual(h.count, 2)
        XCTAssertLessThan(h[0].midX, b.midX); XCTAssertGreaterThan(h[1].midX, b.midX)
        XCTAssertEqual(h[0].midX - b.minX, b.maxX - h[1].midX, accuracy: 0.01, "mirrored")
        XCTAssertEqual(h[0].midX, b.minX + 1.8 * L, accuracy: 0.6 * L)
        for x in h { XCTAssertLessThan(x.minY, b.minY - 0.5 * L); XCTAssertGreaterThan(x.maxY, b.minY) }
        // drawn: with the balloon's horns and ring the picture has more of the red than the head's horns alone give
        let marked = try XCTUnwrap(r.image(scene: 0, t: 2.5, width: 800))
        var headOnly = p
        headOnly.balloons = []
        let f = try HouseReel.render(headOnly, t: 2.5, recipes: r.recipes)
        let bare = try XCTUnwrap(Self.drawn(f, width: 800))
        XCTAssertGreaterThan(redPixels(marked), redPixels(bare) + 50)
    }

    /// A frame drawn as the player draws it, with no text over it.
    static func drawn(_ f: HouseFrame, width: CGFloat) -> CGImage? {
        let W = width.rounded(), H = (width * f.size.height / f.size.width).rounded()
        guard let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        var out = f
        let hsK = min(f.size.width / f.viewBox.width, f.size.height / f.viewBox.height)
        let k = min(W / f.viewBox.width, H / f.viewBox.height)
        out.size = CGSize(width: W, height: H)
        out.draw(in: ctx, pixelScale: k / hsK)
        return ctx.makeImage()
    }

    /// Pixels of the horns' red (within a small tolerance), in an RGBA image.
    func redPixels(_ img: CGImage) -> Int {
        let d = img.pixelData, n = d.count / 4
        var c = 0
        for i in 0..<n where abs(Int(d[4 * i]) - 0xc8) < 6 && abs(Int(d[4 * i + 1]) - 0x40) < 6 && abs(Int(d[4 * i + 2]) - 0x2f) < 6 { c += 1 }
        return c
    }

    // MARK: 2. timing

    func testAnActionsMarkLastsTheActionsLength() throws {
        let r = try reel("c7-marks")
        let p = r.plans[scene(r, "stand")]
        let emma = p.actors.firstIndex { $0.name == "emma" }!
        XCTAssertEqual(p.marks, [HouseReel.Mark(actor: emma, t0: 1, t1: 5)], "the say: from 1 s for its 4 s")
        for (t, on) in [(0.5, false), (1.0, true), (4.9, true), (5.0, false), (6.5, false)] {
            XCTAssertEqual(!boxes(try frame(r, "stand", t), "horns").isEmpty, on, "t \(t)")
        }
    }

    func testASceneMarkRunsFromItsFromToItsTo() throws {
        let r = try reel("c7-marks")
        let p = r.plans[scene(r, "lean")]
        let w = p.actors.firstIndex { $0.name == "willie" }!
        XCTAssertTrue(p.marks.contains(HouseReel.Mark(actor: w, t0: 1, t1: 3)))
        XCTAssertFalse(HouseReel.marked(p, w, 0.99)); XCTAssertTrue(HouseReel.marked(p, w, 1)); XCTAssertFalse(HouseReel.marked(p, w, 3))
    }

    func testTheCardTimeIsNotMarkTime() throws {
        // a mark runs on the scene's own clock: after the opening card, never during it
        let r = try reel("c7-rights")
        XCTAssertGreaterThan(r.lead(scene: 0), 0)
        XCTAssertTrue(r.plans[0].marks.isEmpty)
    }

    // MARK: 3. the names

    func testTheAliasesAreReadAsHorns() {
        for n in ["horns", "devil-ears", "anti-halo", "Horns", " Devil-Ears "] { XCTAssertEqual(HouseHorns.resolve(n), "horns", n) }
        for n in ["halo", "zzz", "?", "horn", "devil ears", ""] { XCTAssertNil(HouseHorns.resolve(n), n) }
    }

    func testTheHornsAreTheAccentRed() throws {
        let r = try reel("c7-marks")
        let f = try frame(r, "stand", 2.5)
        for m in f.marks where m.part == "horns" {
            guard case .pen(let fill, _, _, _) = m.paint else { return XCTFail("a pen mark") }
            XCTAssertEqual(fill, HouseRGB(hex: "#c8402f"), "by day, the red as it is")
        }
    }

    // MARK: 4. rights: the opening card and Credits

    static let notice = "Adapted from an invented play of 1929, which is in the public domain in the United States. It may still be protected elsewhere until the end of 2037. Check its status where you live before you share or show this reel."

    func testTheNoticeGoesOnTheOpeningCard() throws {
        let r = try reel("c7-rights")
        XCTAssertEqual(r.rightsNotice, Self.notice)
        let c = try XCTUnwrap(r.plans[0].opening)
        XCTAssertEqual(c.title, "A Made-Up Street")
        XCTAssertEqual(c.lines, ["From an invented play"])
        XCTAssertEqual(c.notice, Self.notice)
        // it stays up for its reading time (D1's formula over everything on it), as that is more than its own 4 s
        let read = HouseText.readingSeconds("A Made-Up Street From an invented play " + Self.notice)
        XCTAssertEqual(c.seconds, read, accuracy: 1e-9)
        XCTAssertGreaterThan(read, 4)
        XCTAssertEqual(r.lead(scene: 0), read, accuracy: 1e-9)
    }

    func testAReelWithNoOpeningGetsAPlainCardWithItsTitle() throws {
        let r = try reel("c7-rights-plain")
        let c = try XCTUnwrap(r.plans[0].opening)
        XCTAssertEqual(c.title, "A Made-Up Street")
        XCTAssertEqual(c.lines, [])
        XCTAssertEqual(c.notice, Self.notice)
        XCTAssertEqual(c.seconds, HouseText.readingSeconds("A Made-Up Street " + Self.notice), accuracy: 1e-9)
    }

    func testTheNoticeFitsInsideTheCardsBorder() throws {
        // at 16:9, and in a frame far wider than tall, where the card's letters scale down to fit
        let card = HouseCard(title: "A Made-Up Street", lines: ["From an invented play"], notice: Self.notice)
        for view in [CGRect(x: 0, y: 0, width: 1600, height: 900), CGRect(x: 0, y: 0, width: 3200, height: 620)] {
            let lay = HouseText.cardLayout(view: view, card: card)
            let text = lay.lines.map(\.rect).reduce(CGRect.null) { $0.union($1) }
            XCTAssertGreaterThanOrEqual(text.minY, lay.border.minY, "\(view)")
            XCTAssertLessThanOrEqual(text.maxY, lay.border.maxY, "\(view)")
            // every word of the notice is on the card
            let words = lay.lines.map(\.text).joined(separator: " ")
            XCTAssertTrue(words.hasSuffix("show this reel."), words)
        }
        // the real Street Scene notice (D-0022's wording) fits too, at 16:9 and its own letter size
        let d22 = "Adapted from Street Scene (1929) by Elmer Rice, which is in the public domain in the United States. It may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show this reel."
        let v = CGRect(x: 0, y: 0, width: 1600, height: 900)
        let lay = HouseText.cardLayout(view: v, card: HouseCard(title: "Street Scene", lines: ["By Elmer Rice", "An abridged reel"], notice: d22))
        XCTAssertLessThanOrEqual(lay.lines.map(\.rect).reduce(CGRect.null) { $0.union($1) }.maxY, lay.border.maxY)
        XCTAssertEqual(lay.lines.last?.size, 0.024 * v.width, "no scaling needed at 16:9")
    }

    func testACardWithoutANoticeIsLaidOutAsBefore() {
        let card = HouseCard(title: "Act One", lines: ["A June evening"])
        let v = CGRect(x: 0, y: 0, width: 3200, height: 620)
        let a = HouseText.cardLayout(view: v, card: card), b = HouseText.cardLayout(view: v, card: card, scale: 1).layout
        XCTAssertEqual(a.lines.map(\.rect), b.lines.map(\.rect))
        XCTAssertEqual(a.lines.map(\.text), b.lines.map(\.text))
    }

    func testCreditsShowTheNoticeBesideTheCredit() throws {
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: Self.reels.appendingPathComponent("c7-rights.reel"))) as? [String: Any])
        XCTAssertEqual(ReelCredits.notice(top: top), Self.notice)
        XCTAssertNil(ReelCredits.notice(top: ["title": "x"]))
        XCTAssertNil(ReelCredits.notice(top: ["rights": ["notice": "   "]]))
        let html = ReelCredits.html([ReelCredits.Entry(title: "A Made-Up Street", credit: "A test reel.", notice: Self.notice),
                                     ReelCredits.Entry(title: "Plan <9>", credit: "From the film.", film: "")])
        XCTAssertTrue(html.contains("<h2>A Made-Up Street</h2>\n<p>A test reel.</p>\n<p class=\"notice\">\(Self.notice)</p>"), html)
        XCTAssertTrue(html.contains("<h2>Plan &lt;9&gt;</h2>\n<p>From the film.</p>\n<h2>"), "no notice, no notice line")
    }

    func testAPackSharingAProductionsCreditGivesItItsNotice() {
        // Street Scene's house production reel and its pack have the same title and credit: one entry, with the notice
        var entries = [ReelCredits.Entry(title: "Street Scene", credit: "From the play."), ReelCredits.Entry(title: "Other", credit: "x")]
        ReelCredits.add(ReelCredits.Entry(title: "Street Scene", credit: "From the play.", notice: Self.notice), to: &entries)
        XCTAssertEqual(entries.map(\.title), ["Street Scene", "Other"])
        XCTAssertEqual(entries[0].notice, Self.notice)
        ReelCredits.add(ReelCredits.Entry(title: "New", credit: "y"), to: &entries)
        XCTAssertEqual(entries.map(\.title), ["Street Scene", "Other", "New"])
        // an entry's own notice is kept
        ReelCredits.add(ReelCredits.Entry(title: "Street Scene", credit: "From the play.", notice: "another"), to: &entries)
        XCTAssertEqual(entries[0].notice, Self.notice)
    }

    func testCreditsReadAPacksNoticeFromItsReels() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("c7-credits-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmp) }
        try FileManager.default.createDirectory(at: tmp.appendingPathComponent("reels"), withIntermediateDirectories: true)
        let pack: [String: Any] = ["title": "A Made-Up Street", "credit": "A test pack.",
                                   "lengths": [["length": "trailer", "reel": "reels/trailer.reel"], ["length": "full", "reel": "reels/full.reel"]]]
        try JSONSerialization.data(withJSONObject: pack).write(to: tmp.appendingPathComponent("pack.json"))
        try JSONSerialization.data(withJSONObject: ["title": "t"]).write(to: tmp.appendingPathComponent("reels/trailer.reel"))
        try JSONSerialization.data(withJSONObject: ["rights": ["notice": Self.notice]]).write(to: tmp.appendingPathComponent("reels/full.reel"))
        XCTAssertEqual(ReelCredits.entry(pack: tmp), ReelCredits.Entry(title: "A Made-Up Street", credit: "A test pack.", notice: Self.notice))
        // Plan 9, bundled, has no notice
        let plan9 = HouseGoldenTests.house.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/Packs/Plan 9 from Outer Space.stagedreel")
        let e = try XCTUnwrap(ReelCredits.entry(pack: plan9))
        XCTAssertEqual(e.title, "Plan 9 from Outer Space")
        XCTAssertNil(e.notice)
    }

    // MARK: 5. --check

    func testEveryCheckCase() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("c7-problems.reel").path)
        let want = [
            "scene marks actor emma action 1: mark \"halo\" is not a mark (only horns, also read as devil-ears or anti-halo); it is ignored",
            "scene marks actor crowd action 1: crowd is not in the scene, so the mark has no head to go on; it is ignored",
            "scene marks actor dog action 1: dog has no house head for the mark; it is ignored",
            "scene marks mark 1: mark \"zzz\" is not a mark (only horns, also read as devil-ears or anti-halo); it is left out",
            "scene marks mark 2: actor nobody is not an actor in this scene; it is left out",
            "scene marks mark 3: from -2 to 99 runs outside the scene (0 to 6 seconds); it is cut to the scene",
            "scene marks mark 4: to must be after from, inside the scene; it is left out",
            "scene marks mark 5: dog has no house head for the mark; it is left out",
            "scene marks mark 6: \"colour\" is not used here; it is ignored",
            "rights \"note\" is not used here; it is ignored",
            "rights needs a notice (text that is not empty); there is no notice",
        ]
        XCTAssertEqual(c.problems, want)
        // what is left plays: emma's second action (Devil-Ears, read as horns), mark 3 cut to the scene, mark 6
        let r = try reel("c7-problems")
        let emma = r.plans[0].actors.firstIndex { $0.name == "emma" }!
        XCTAssertEqual(r.plans[0].marks, [HouseReel.Mark(actor: emma, t0: 4, t1: 6), HouseReel.Mark(actor: emma, t0: 0, t1: 6),
                                          HouseReel.Mark(actor: emma, t0: 1, t1: 2)])
        XCTAssertNil(r.rightsNotice)
        XCTAssertNil(r.plans[0].opening, "no notice, no card")
        // the fixtures that are right have no problems
        for n in ["c7-marks", "c7-window", "c7-rights", "c7-rights-plain"] {
            XCTAssertEqual(HouseReel.check(Self.reels.appendingPathComponent(n + ".reel").path).problems, [], n)
        }
    }

    func testANoticePastItsLimitIsCut() throws {
        var top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: Self.reels.appendingPathComponent("c7-rights-plain.reel"))) as? [String: Any])
        top["rights"] = ["notice": String(repeating: "word ", count: 100)]
        top["catalogue"] = Self.reels.appendingPathComponent("../catalogue").standardizedFileURL.path
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("c7-long-\(UUID().uuidString).reel")
        defer { try? FileManager.default.removeItem(at: url) }
        try JSONSerialization.data(withJSONObject: top).write(to: url)
        let r = try HouseReel(path: url.path)
        XCTAssertEqual(r.rightsNotice?.count, HouseReel.maxNoticeChars)
        XCTAssertTrue(r.problems.contains("the rights notice is longer than 400 characters; the rest is left out"), "\(r.problems)")
    }

    // MARK: 6. reels without a mark or rights draw as before

    func testAReelWithItsMarksTakenOutDrawsExactlyAsWithMarksOff() throws {
        // the marked reel with every mark taken out, against the marked reel at times no mark shows: the same pixels
        var top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: Self.reels.appendingPathComponent("c7-marks.reel"))) as? [String: Any])
        var scenes = top["scenes"] as! [[String: Any]]
        for i in scenes.indices {
            scenes[i]["marks"] = nil
            scenes[i]["actions"] = (scenes[i]["actions"] as! [[String: Any]]).map { var a = $0; a["mark"] = nil; return a }
        }
        top["scenes"] = scenes
        top["catalogue"] = Self.reels.appendingPathComponent("../catalogue").standardizedFileURL.path
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("c7-plain-\(UUID().uuidString).reel")
        defer { try? FileManager.default.removeItem(at: url) }
        try JSONSerialization.data(withJSONObject: top).write(to: url)
        let plain = try HouseReel(path: url.path), marked = try reel("c7-marks")
        for (s, t) in [("stand", 0.5), ("stand", 6.0), ("seated", 1.0), ("lean", 4.5)] {
            let i = scene(marked, s)
            XCTAssertEqual(try XCTUnwrap(plain.image(scene: i, t: t, width: 640)).pixelData,
                           try XCTUnwrap(marked.image(scene: i, t: t, width: 640)).pixelData, "\(s) at \(t)")
        }
        // and while a mark shows, the pictures differ
        XCTAssertNotEqual(try XCTUnwrap(plain.image(scene: 0, t: 2.5, width: 640)).pixelData,
                          try XCTUnwrap(marked.image(scene: 0, t: 2.5, width: 640)).pixelData)
        XCTAssertTrue(plain.plans.allSatisfy { $0.marks.isEmpty })
        XCTAssertNil(plain.rightsNotice)
    }
}
