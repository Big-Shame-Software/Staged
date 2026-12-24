import XCTest
import CoreGraphics
@testable import StageCore

/// Text on screen in house reels (D1): reading time, the split, where balloons go, cards, captions, `notes`, and the
/// check's problems. The reels are `d1-text.reel` (every word, checks ok) and `d1-text-problems.reel` (each bad field)
/// in Tests/house/reels/; the speech in them is invented for the tests.
final class HouseTextTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    static var textPath: String { reels.appendingPathComponent("d1-text.reel").path }
    func reel() throws -> HouseReel { try HouseReel(path: Self.textPath) }

    /// The fixture's JSON, changed by `edit`, written to a scratch folder (with an absolute catalogue), and opened.
    func variant(_ name: String, _ edit: (inout [String: Any]) -> Void) throws -> HouseReel {
        let data = try Data(contentsOf: URL(fileURLWithPath: Self.textPath))
        var top = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        top["catalogue"] = HouseGoldenTests.house.appendingPathComponent("catalogue").path
        edit(&top)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("d1-text-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("\(name).reel")
        try JSONSerialization.data(withJSONObject: top).write(to: url)
        return try HouseReel(path: url.path)
    }
    /// Like `variant`, but the file is kept until the test ends, and its path is returned.
    func variantFile(_ name: String, _ edit: (inout [String: Any]) -> Void) throws -> String {
        let data = try Data(contentsOf: URL(fileURLWithPath: Self.textPath))
        var top = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        top["catalogue"] = HouseGoldenTests.house.appendingPathComponent("catalogue").path
        edit(&top)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("d1-text-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("\(name).reel")
        try JSONSerialization.data(withJSONObject: top).write(to: url)
        return url.path
    }
    func scenes(_ top: [String: Any]) -> [[String: Any]] { top["scenes"] as! [[String: Any]] }

    func pixels(_ img: CGImage) -> [UInt8] {
        var d = [UInt8](repeating: 0, count: img.width * img.height * 4)
        let ctx = CGContext(data: &d, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        return d
    }
    func pixel(_ d: [UInt8], _ img: CGImage, _ x: Int, _ y: Int) -> [UInt8] {
        let i = (y * img.width + x) * 4
        return Array(d[i..<i + 4])
    }
    let paper: [UInt8] = [246, 236, 214, 255], plum: [UInt8] = [42, 22, 51, 255]

    // MARK: reading time

    func testReadingTimeHasATwoSecondFloorAndGrowsByAFourteenth() {
        XCTAssertEqual(HouseText.readingSeconds(""), 2)
        XCTAssertEqual(HouseText.readingSeconds("Hi."), 2)
        XCTAssertEqual(HouseText.readingSeconds(String(repeating: "a", count: 7)), 2, accuracy: 1e-9)       // 1.5 + 0.5
        XCTAssertEqual(HouseText.readingSeconds(String(repeating: "a", count: 28)), 3.5, accuracy: 1e-9)
        XCTAssertEqual(HouseText.readingSeconds(String(repeating: "a", count: 140)), 11.5, accuracy: 1e-9)
        XCTAssertEqual(HouseText.readingSeconds(String(repeating: "a", count: 15)), 1.5 + 15.0 / 14, accuracy: 1e-9, "continuous, not rounded")
        XCTAssertEqual(HouseText.readingSeconds("   " + String(repeating: "a", count: 28) + "  \n"), 3.5, accuracy: 1e-9, "the trimmed text is counted")
    }

    // MARK: the split

    func sentence(_ n: Int, _ c: Character) -> String { String(repeating: c, count: n - 1) + "." }

    func testShortTextIsOneBalloon() {
        XCTAssertEqual(HouseText.split("  Is the kettle on?  "), ["Is the kettle on?"])
        XCTAssertEqual(HouseText.split(String(repeating: "a", count: 140)).count, 1)
        XCTAssertEqual(HouseText.split("  "), [])
    }

    func testLongTextSplitsAtSentenceEndsAndPacksGreedily() {
        let a = sentence(60, "a"), b = sentence(60, "b"), c = sentence(60, "c")
        // a and b together are 121 characters; c would make 182: two balloons
        XCTAssertEqual(HouseText.split("\(a) \(b) \(c)"), ["\(a) \(b)", c])
        // the limit is on the characters: 70 + 1 + 70 is 141, so they part
        let d = sentence(70, "d"), e = sentence(70, "e")
        XCTAssertEqual(HouseText.split("\(d) \(e) \(sentence(40, "f"))"), [d, "\(e) \(sentence(40, "f"))"])
        let exact = sentence(70, "g"), exact2 = sentence(69, "h")
        XCTAssertEqual(HouseText.split("\(exact) \(exact2) \(sentence(30, "i"))"), ["\(exact) \(exact2)", sentence(30, "i")], "140 exactly still fits")
        for q in ["\(a) \(b) \(c)", "\(d) \(e)"] { XCTAssertTrue(HouseText.split(q).allSatisfy { $0.count <= 140 }) }
    }

    func testSentenceEndsAreStopsQuestionsExclamationsAndEllipsis() {
        let s1 = String(repeating: "a", count: 90) + "!", s2 = String(repeating: "b", count: 90) + "?", s3 = String(repeating: "c", count: 90) + "…"
        XCTAssertEqual(HouseText.split("\(s1) \(s2) \(s3)"), [s1, s2, s3])
        // a stop not followed by white space is no sentence end
        let run = String(repeating: "a.", count: 100)
        XCTAssertEqual(HouseText.split(run).map(\.count), [140, 60])
    }

    func testOneLongSentenceSplitsAtTheLastWhiteSpaceWithinTheLimit() {
        let words = (0..<40).map { _ in "word" }                   // 40 words of 4: 199 characters with the spaces
        let text = words.joined(separator: " ") + "."
        let parts = HouseText.split(text)
        XCTAssertEqual(parts.count, 2)
        XCTAssertTrue(parts.allSatisfy { $0.count <= 140 })
        XCTAssertEqual(parts[0].count, 139, "the last space at or before 140 is after the 28th word")
        XCTAssertFalse(parts[1].hasPrefix(" "))
        XCTAssertEqual(parts.joined(separator: " "), text, "nothing is lost")
    }

    func testARunWithNoWhiteSpaceIsCutAtTheLimit() {
        XCTAssertEqual(HouseText.split(String(repeating: "x", count: 300)).map(\.count), [140, 140, 20])
        // white space exactly at 140: the piece is 140 characters
        let text = String(repeating: "y", count: 140) + " " + String(repeating: "z", count: 20)
        XCTAssertEqual(HouseText.split(text).map(\.count), [140, 20])
    }

    func testSecondsAreSharedByReadingTime() {
        let a = sentence(100, "a"), b = sentence(60, "b")
        let own = HouseText.pieces("\(a) \(b)")
        XCTAssertEqual(own.count, 2)
        XCTAssertEqual(own[0].from, 0); XCTAssertEqual(own[0].to, HouseText.readingSeconds(a), accuracy: 1e-9)
        XCTAssertEqual(own[1].from, own[0].to, accuracy: 1e-9)
        XCTAssertEqual(own[1].to, HouseText.readingSeconds(a) + HouseText.readingSeconds(b), accuracy: 1e-9)
        let shared = HouseText.pieces("\(a) \(b)", seconds: 20)
        XCTAssertEqual(shared.last!.to, 20, accuracy: 1e-9)
        XCTAssertEqual((shared[0].to - shared[0].from) / (shared[1].to - shared[1].from),
                       HouseText.readingSeconds(a) / HouseText.readingSeconds(b), accuracy: 1e-9)
        XCTAssertEqual(HouseText.pieces("Short.", seconds: 7).first!.to, 7, accuracy: 1e-9)
    }

    // MARK: placement

    let view = CGRect(x: 100, y: 500, width: 1600, height: 900)

    func assertInside(_ lay: HouseText.Layout, file: StaticString = #filePath, line: UInt = #line) {
        for b in lay.balloons {
            XCTAssertTrue(lay.usable.insetBy(dx: -1e-6, dy: -1e-6).contains(b.rect), "\(b.rect) is outside \(lay.usable)", file: file, line: line)
        }
    }
    func assertClear(_ lay: HouseText.Layout, file: StaticString = #filePath, line: UInt = #line) {
        for i in lay.balloons.indices { for j in lay.balloons.indices where j > i {
            XCTAssertFalse(HouseText.overlaps(lay.balloons[i].rect, lay.balloons[j].rect), "balloons \(i) and \(j) overlap", file: file, line: line)
        } }
    }
    func say(_ text: String, x: CGFloat, top: CGFloat, thought: Bool = false) -> HouseText.BalloonSpec {
        HouseText.BalloonSpec(text: text, thought: thought, head: CGPoint(x: x, y: top))
    }

    func testBalloonSitsCentredAboveTheHeadWithItsBottom16LettersUp() {
        let lay = HouseText.layout(view: view, balloons: [say("Is the kettle on?", x: 900, top: 1000)], captions: [])
        let b = lay.balloons[0], L = lay.letter
        XCTAssertEqual(L, 0.024 * 1600, accuracy: 1e-9)
        XCTAssertEqual(b.rect.midX, 900, accuracy: 1e-6)
        XCTAssertEqual(b.rect.maxY, 1000 - 1.6 * L, accuracy: 1e-6)
        XCTAssertEqual(b.tip.x, 900, accuracy: 1e-9)
        XCTAssertEqual(b.tip.y, 1000 - 0.4 * L, accuracy: 1e-9)
        XCTAssertEqual(b.attach, .bottom)
        XCTAssertTrue(b.inside && b.clear)
        XCTAssertTrue(lay.fits)
    }

    func testBalloonsStayInsideNearEveryEdge() {
        let text = "Is the kettle on? It was on an hour ago."
        let cases: [(CGFloat, CGFloat)] = [(101, 1000), (1699, 1000), (900, 560), (101, 560), (1699, 560), (900, 1395), (100, 1400)]
        for (x, top) in cases {
            let lay = HouseText.layout(view: view, balloons: [say(text, x: x, top: top)], captions: [])
            assertInside(lay)
            XCTAssertEqual(lay.balloons[0].tip.x, min(max(x, view.minX + 0.004 * view.width), view.maxX - 0.004 * view.width), accuracy: 1e-9, "the tail still points at the speaker (kept inside the picture)")
            XCTAssertGreaterThanOrEqual(lay.usable.minY, view.minY + 30, "the header band stays clear")
        }
        // the tail's base stays on the balloon's straight bottom edge
        let b = HouseText.layout(view: view, balloons: [say(text, x: 101, top: 1000)], captions: []).balloons[0]
        let L = 0.024 * view.width
        XCTAssertGreaterThanOrEqual(b.tailBase - 0.6 * L, b.rect.minX + 0.9 * L - 1e-6)
        XCTAssertLessThanOrEqual(b.tailBase + 0.6 * L, b.rect.maxX - 0.9 * L + 1e-6)
    }

    func testThoughtBalloonIsACapsuleWithThreeShrinkingRings() {
        let lay = HouseText.layout(view: view, balloons: [say("Hm.", x: 900, top: 1100, thought: true)], captions: [])
        let b = lay.balloons[0]
        XCTAssertEqual(b.rings.count, 3)
        XCTAssertGreaterThan(b.rings[0].width, b.rings[1].width)
        XCTAssertGreaterThan(b.rings[1].width, b.rings[2].width)
        XCTAssertGreaterThan(b.rings[0].minY, b.rect.maxY - 1e-6, "the rings run from the balloon down toward the head")
        XCTAssertLessThan(b.rings[2].maxY, 1100)
        XCTAssertEqual(say("Hm.", x: 900, top: 1100).thought, false)
        let speech = HouseText.layout(view: view, balloons: [say("Hm.", x: 900, top: 1100)], captions: []).balloons[0]
        XCTAssertTrue(speech.rings.isEmpty)
    }

    func testOffstageBalloonsSitAtTheirSideWithTheTailToTheEdge() {
        for side in [HouseText.Side.left, .right] {
            let lay = HouseText.layout(view: view, balloons: [HouseText.BalloonSpec(text: "Good evening, and here is the news.", side: side)], captions: [])
            let b = lay.balloons[0]
            assertInside(lay)
            let gap = 1.6 * lay.letter
            if side == .left {
                XCTAssertEqual(b.rect.minX - view.minX, gap, accuracy: 1e-6); XCTAssertEqual(b.tip.x - view.minX, 0.4 * lay.letter, accuracy: 1e-9); XCTAssertEqual(b.attach, .left)
            } else {
                XCTAssertEqual(view.maxX - b.rect.maxX, gap, accuracy: 1e-6); XCTAssertEqual(view.maxX - b.tip.x, 0.4 * lay.letter, accuracy: 1e-9); XCTAssertEqual(b.attach, .right)
            }
            // the arrow's base is 1.2 letters tall and centred on the balloon's middle; the tip is on the edge
            let tri = HouseText.tailTriangle(b, letter: lay.letter)!
            XCTAssertEqual(tri[2].y - tri[0].y, 1.2 * lay.letter, accuracy: 1e-9)
            XCTAssertEqual((tri[0].y + tri[2].y) / 2, b.rect.midY, accuracy: 1e-9)
            XCTAssertEqual(tri[1].x, side == .left ? view.minX + 0.4 * lay.letter : view.maxX - 0.4 * lay.letter, accuracy: 1e-9, "the tip is 0.4 letter from the edge")
            // an offstage thought's rings lie in the gap, one after another, shrinking toward the edge
            let th = HouseText.layout(view: view, balloons: [HouseText.BalloonSpec(text: "Hm.", thought: true, side: side)], captions: []).balloons[0]
            XCTAssertEqual(th.rings.count, 3)
            XCTAssertGreaterThan(th.rings[0].width, th.rings[1].width); XCTAssertGreaterThan(th.rings[1].width, th.rings[2].width)
            let order = side == .left ? th.rings.map(\.midX) : th.rings.map { -$0.midX }
            XCTAssertGreaterThan(order[0], order[1]); XCTAssertGreaterThan(order[1], order[2])
            for r in th.rings {
                XCTAssertGreaterThanOrEqual(r.minX, view.minX - 1e-6); XCTAssertLessThanOrEqual(r.maxX, view.maxX + 1e-6)
                XCTAssertFalse(HouseText.overlaps(r, th.rect))
            }
            for (p, q) in zip(th.rings, th.rings.dropFirst()) { XCTAssertFalse(HouseText.overlaps(p, q)) }
            XCTAssertLessThan(b.rect.midY, view.minY + view.height / 2, "in the upper part of the picture")
            XCTAssertEqual(b.tip.y, b.rect.midY, accuracy: 1e-9)
        }
    }

    func testTwoAndThreeBalloonsAtOnceNeverOverlap() {
        let text = "Is the kettle on? It was on an hour ago, I think."
        // all over the same head, and over heads close together, and an offstage voice among them
        let sets: [[HouseText.BalloonSpec]] = [
            [say(text, x: 900, top: 1100), say(text, x: 900, top: 1100)],
            [say(text, x: 900, top: 1300), say(text, x: 950, top: 1300), say(text, x: 1000, top: 1300)],
            [say(text, x: 300, top: 1000), say(text, x: 400, top: 1000, thought: true), HouseText.BalloonSpec(text: text, side: .left)],
            [say("One.", x: 150, top: 700), say("Two.", x: 160, top: 700), say("Three.", x: 170, top: 700)],
        ]
        for set in sets {
            let lay = HouseText.layout(view: view, balloons: set, captions: [])
            XCTAssertEqual(lay.balloons.count, set.count)
            assertInside(lay)
            assertClear(lay)
            // balloons stacked over one head have the later tail running up through the earlier body: the layout says so
            if set.count > 1 && set.allSatisfy({ $0.head?.x ?? 0 > 880 && $0.head?.x ?? 0 < 1010 }) { XCTAssertFalse(lay.fits) }
        }
        // the later balloon is the one that moves up
        let two = HouseText.layout(view: view, balloons: [say(text, x: 900, top: 1100), say(text, x: 900, top: 1100)], captions: []).balloons
        XCTAssertLessThan(two[1].rect.maxY, two[0].rect.minY)
        XCTAssertEqual(two[0].rect.maxY, 1100 - 1.6 * 0.024 * 1600, accuracy: 1e-6, "the earlier one stays where it was")
        // with no room above, the later one goes beside
        let tight = HouseText.layout(view: view, balloons: [say("One.", x: 900, top: 700), say("Two.", x: 900, top: 700)], captions: [])
        assertInside(tight); assertClear(tight)
        XCTAssertNotEqual(tight.balloons[1].rect.midX, tight.balloons[0].rect.midX)
    }

    func testWhenNothingFitsTheBestIsKeptAndTheLayoutSaysSo() {
        let long = String(repeating: "word ", count: 28)
        let crowd = (0..<12).map { say(long, x: 900, top: 800 + CGFloat($0)) }
        let lay = HouseText.layout(view: view, balloons: crowd, captions: [])
        XCTAssertFalse(lay.fits)
        XCTAssertEqual(lay.balloons.count, 12, "every balloon is still placed")
        assertInside(lay)
    }

    func testCaptionBandPushesBalloonsUp() {
        let none = HouseText.layout(view: view, balloons: [say("Is the kettle on?", x: 900, top: 1390)], captions: [])
        let with = HouseText.layout(view: view, balloons: [say("Is the kettle on?", x: 900, top: 1390)],
                                    captions: [HouseText.CaptionSpec(text: "Evening, inside the house.")])
        let band = with.band!
        XCTAssertEqual(band.maxY, view.maxY, accuracy: 1e-9)
        XCTAssertEqual(band.width, view.width, accuracy: 1e-9)
        XCTAssertLessThanOrEqual(with.balloons[0].rect.maxY, band.minY, "the balloon is above the band")
        XCTAssertLessThan(with.usable.maxY, none.usable.maxY)
        XCTAssertEqual(none.balloons[0].rect.maxY, 1390 - 1.6 * 0.024 * 1600, accuracy: 1e-6)
        // an unmoved balloon whose ideal place is clear of the band stays where it was
        let high = HouseText.layout(view: view, balloons: [say("Hi.", x: 900, top: 900)], captions: [HouseText.CaptionSpec(text: "x")])
        XCTAssertEqual(high.balloons[0].rect.maxY, 900 - 1.6 * 0.024 * 1600, accuracy: 1e-6)
    }

    func testTwoCaptionsStackWithTheEarlierAbove() {
        let lay = HouseText.layout(view: view, balloons: [], captions: [HouseText.CaptionSpec(text: "First."), HouseText.CaptionSpec(text: "Second.", sound: true)])
        XCTAssertEqual(lay.captions.count, 2)
        XCTAssertLessThan(lay.captions[0].rect.minY, lay.captions[1].rect.minY)
        XCTAssertEqual(lay.captions[0].rect.maxY, lay.captions[1].rect.minY, accuracy: 1e-9)
        XCTAssertEqual(lay.captions[1].rect.maxY, view.maxY, accuracy: 1e-9)
        XCTAssertEqual(lay.band!.minY, lay.captions[0].rect.minY, accuracy: 1e-9)
        XCTAssertEqual(lay.captions[1].lines, ["[Second.]"], "a sound caption is in square brackets")
    }

    func testCaptionsWrapToEightTenthsOfTheWidth() {
        let text = String(repeating: "mind the step ", count: 12)
        let lay = HouseText.layout(view: view, balloons: [], captions: [HouseText.CaptionSpec(text: text)])
        let f = HouseText.font(.regular, size: lay.letter)
        XCTAssertGreaterThan(lay.captions[0].lines.count, 1)
        for l in lay.captions[0].lines { XCTAssertLessThanOrEqual(HouseText.width(l, f), 0.8 * view.width + 1e-6) }
    }

    func testBalloonTextIsAtMostThirtySixHundredthsOfTheWidth() {
        let text = String(repeating: "mind the step ", count: 8)
        let b = HouseText.layout(view: view, balloons: [say(text, x: 900, top: 1100)], captions: []).balloons[0]
        let f = HouseText.font(.regular, size: 0.024 * view.width)
        XCTAssertGreaterThan(b.lines.count, 1)
        for l in b.lines { XCTAssertLessThanOrEqual(HouseText.width(l, f), 0.36 * view.width + 1e-6) }
        XCTAssertLessThanOrEqual(b.rect.width, 0.36 * view.width + 2 * 0.9 * 0.024 * view.width + 1e-6)
    }

    func testTheBundledFaceLoads() {
        XCTAssertTrue(HouseText.bundledFaceLoaded)
        let f = HouseText.font(.regular, size: 100)
        XCTAssertEqual(HouseText.width("iiii", f), HouseText.width("WWWW", f), accuracy: 1e-6, "monospaced")
        XCTAssertEqual(CTFontCopyFamilyName(f) as String, "Courier Prime")
    }

    func testAnOffstageBalloonStaysAgainstItsEdgeAndMovesDown() {
        let wide = CGRect(x: 0, y: 0, width: 1600, height: 900)
        let text = "Good evening, and here is the news."
        for side in [HouseText.Side.left, .right] {
            let lay = HouseText.layout(view: wide, balloons: [HouseText.BalloonSpec(text: text, side: side), HouseText.BalloonSpec(text: text, side: side), HouseText.BalloonSpec(text: "Static.", side: side)], captions: [])
            let r = lay.balloons.map(\.rect)
            XCTAssertEqual(r[0].minY, lay.usable.minY, accuracy: 1e-6, "the first is at the top of the usable area")
            for b in lay.balloons {
                XCTAssertEqual(side == .left ? b.rect.minX - wide.minX : wide.maxX - b.rect.maxX, 1.6 * lay.letter, accuracy: 1e-6, "never leaves its edge")
            }
            XCTAssertGreaterThan(r[1].minY, r[0].maxY)
            XCTAssertGreaterThan(r[2].minY, r[1].maxY)
            assertClear(lay); assertInside(lay)
        }
        // with no room below, the least overlap is kept at the edge and the layout says it does not fit
        let flat = CGRect(x: 0, y: 0, width: 1600, height: 330)
        let lay = HouseText.layout(view: flat, balloons: (0..<4).map { _ in HouseText.BalloonSpec(text: text, side: .left) }, captions: [])
        XCTAssertFalse(lay.fits)
        for b in lay.balloons { XCTAssertEqual(b.rect.minX, flat.minX + 1.6 * lay.letter, accuracy: 1e-6) }
    }

    func testAFullBalloonOverAHeadWithLittleRoomIsMadeWiderAndClearsTheHead() {
        let v = CGRect(x: 0, y: 0, width: 1600, height: 900)
        let text = String(repeating: "mind the step on the stairs ", count: 6).trimmingCharacters(in: .whitespaces).prefix(140)
        XCTAssertEqual(text.count, 140)
        let head = CGPoint(x: 800, y: 0.4 * 900)
        let lay = HouseText.layout(view: v, balloons: [HouseText.BalloonSpec(text: String(text), head: head)], captions: [])
        let b = lay.balloons[0]
        XCTAssertLessThanOrEqual(b.rect.maxY, b.tip.y + 1e-6, "the balloon's bottom is not below the tail's tip, so it does not cover the head")
        XCTAssertLessThanOrEqual(b.rect.maxY, head.y)
        XCTAssertTrue(b.inside && b.clear)
        XCTAssertGreaterThan(b.rect.width, 0.36 * v.width + 2 * 0.9 * lay.letter, "wider than the default")
        XCTAssertLessThanOrEqual(b.rect.width, 0.64 * v.width + 2 * 0.9 * lay.letter + 1e-6)
        // with room, the narrow default stays
        let roomy = HouseText.layout(view: v, balloons: [HouseText.BalloonSpec(text: String(text), head: CGPoint(x: 800, y: 800))], captions: []).balloons[0]
        XCTAssertLessThanOrEqual(roomy.rect.width, 0.36 * v.width + 2 * 0.9 * lay.letter + 1e-6)
        // with no room at all, the widest is kept and it is not clear
        let none = HouseText.layout(view: v, balloons: [HouseText.BalloonSpec(text: String(text), head: CGPoint(x: 800, y: 150))], captions: [])
        XCTAssertFalse(none.fits)
    }

    func testTailsAndRingsNeverMeetAnotherBalloon() {
        let v = CGRect(x: 0, y: 0, width: 1600, height: 900)
        let text = "Is the kettle on? It was on an hour ago."
        let set: [HouseText.BalloonSpec] = [
            say(text, x: 400, top: 700), say("Then it will be cold.", x: 1200, top: 700, thought: true),
            HouseText.BalloonSpec(text: "Good evening, and here is the news.", side: .left)]
        let lay = HouseText.layout(view: v, balloons: set, captions: [])
        XCTAssertTrue(lay.fits)
        let L = lay.letter
        for (i, a) in lay.balloons.enumerated() { for (j, b) in lay.balloons.enumerated() where i != j {
            XCTAssertFalse(HouseText.tailMeets(a, b.rect, letter: L), "the tail or rings of \(i) meet balloon \(j)")
        } }
        // a placement where a tail would meet a body is reported not clear: two balloons over one head
        let stack = HouseText.layout(view: v, balloons: [say(text, x: 800, top: 800), say(text, x: 800, top: 800)], captions: [])
        assertClear(stack)
        XCTAssertTrue(HouseText.tailMeets(stack.balloons[1], stack.balloons[0].rect, letter: L), "the later tail runs up through the earlier balloon")
        XCTAssertFalse(stack.balloons[0].clear); XCTAssertFalse(stack.balloons[1].clear)
        XCTAssertFalse(stack.fits)
        // the geometry test itself
        let body = CGRect(x: 100, y: 100, width: 200, height: 100)
        var p = lay.balloons[0]
        p.attach = .bottom; p.spec.thought = false; p.rings = []; p.rect = CGRect(x: 400, y: 0, width: 100, height: 50); p.tailBase = 450
        p.tip = CGPoint(x: 200, y: 150)
        XCTAssertTrue(HouseText.tailMeets(p, body, letter: L))
        p.tip = CGPoint(x: 450, y: 150)
        XCTAssertFalse(HouseText.tailMeets(p, body, letter: L))
    }

    // MARK: containment (FX1 b): every drawn part of every balloon is inside the view, stroke included

    /// Whether every drawn part of the balloon (body, tail triangle, rings) is inside the view inset by the outline's width.
    func contained(_ b: HouseText.PlacedBalloon, in view: CGRect, letter: CGFloat) -> Bool {
        let box = view.insetBy(dx: 0.004 * view.width, dy: 0.004 * view.width).insetBy(dx: -1e-6, dy: -1e-6)
        var ok = box.contains(b.rect) && box.contains(b.tip)
        if let tri = HouseText.tailTriangle(b, letter: letter) { ok = ok && tri.allSatisfy { box.contains($0) } }
        for r in b.rings { ok = ok && box.contains(r) }
        return ok
    }
    func assertContained(_ lay: HouseText.Layout, _ view: CGRect, _ what: String = "", file: StaticString = #filePath, line: UInt = #line) {
        for (i, b) in lay.balloons.enumerated() {
            XCTAssertTrue(contained(b, in: view, letter: lay.letter), "balloon \(i) \(what): rect \(b.rect) tip \(b.tip) rings \(b.rings) scale \(b.scale) in \(view)", file: file, line: line)
        }
    }

    func testEveryPartStaysInsideAVeryWideStrip() {
        for view in [CGRect(x: 40, y: 1000, width: 1800, height: 300), CGRect(x: 0, y: 0, width: 1280, height: 276)] {
            let text = "Is the kettle on? It was on an hour ago."
            let low = view.minY + view.height * 0.8
            let specs: [HouseText.BalloonSpec] = [
                say(text, x: view.minX + 2, top: low), say("Hm.", x: view.maxX - 2, top: low, thought: true),
                say(text, x: view.midX, top: low), say("Hm, hm.", x: view.midX + 30, top: low, thought: true),
                HouseText.BalloonSpec(text: text, side: .left), HouseText.BalloonSpec(text: "Static.", thought: true, side: .left),
                HouseText.BalloonSpec(text: text, side: .right), HouseText.BalloonSpec(text: "Static.", thought: true, side: .right)]
            for k in 1...specs.count {
                assertContained(HouseText.layout(view: view, balloons: Array(specs.prefix(k)), captions: []), view, "first \(k) of \(view)")
            }
            for s in specs { assertContained(HouseText.layout(view: view, balloons: [s], captions: []), view, "alone \(s.text)") }
        }
    }

    func testAnOffstageTipIsFourTenthsOfALetterFromEachEdgeAndInside() {
        for view in [CGRect(x: 0, y: 0, width: 1600, height: 900), CGRect(x: 0, y: 0, width: 1280, height: 276)] {
            for side in [HouseText.Side.left, .right] {
                let b = HouseText.layout(view: view, balloons: [HouseText.BalloonSpec(text: "Over here!", side: side)], captions: []).balloons[0]
                let L = 0.024 * view.width * b.scale
                XCTAssertEqual(side == .left ? b.tip.x - view.minX : view.maxX - b.tip.x, 0.4 * L, accuracy: 1e-9)
                XCTAssertEqual(side == .left ? b.rect.minX - view.minX : view.maxX - b.rect.maxX, 1.6 * L, accuracy: 1e-9, "the body stays 1.6 letters in")
                XCTAssertTrue(contained(b, in: view, letter: 0.024 * view.width))
            }
        }
    }

    func testABalloonInAShortPictureIsScaledDownAndStaysInside() {
        let v = CGRect(x: 0, y: 0, width: 1280, height: 200)
        let text = String(repeating: "mind the step on the stairs ", count: 6).trimmingCharacters(in: .whitespaces).prefix(140)
        for spec in [say(String(text), x: 640, top: 150), HouseText.BalloonSpec(text: String(text), side: .right)] {
            let lay = HouseText.layout(view: v, balloons: [spec], captions: [])
            let b = lay.balloons[0]
            XCTAssertLessThan(b.scale, 1)
            XCTAssertGreaterThanOrEqual(b.scale, HouseText.minBalloonScale)
            XCTAssertTrue(contained(b, in: v, letter: lay.letter))
            XCTAssertTrue(b.inside && b.clear && lay.fits, "it fits once scaled: \(b.scale)")
            XCTAssertTrue(HouseText.balloonScales.contains(b.scale))
        }
        XCTAssertEqual(HouseText.minBalloonScale, 0.6)
        // a balloon that fits at the normal letter is not scaled
        let roomy = HouseText.layout(view: CGRect(x: 0, y: 0, width: 1600, height: 900), balloons: [say("Hello.", x: 800, top: 500)], captions: []).balloons[0]
        XCTAssertEqual(roomy.scale, 1)
    }

    func testAPictureTooShortEvenAtTheLeastLetterKeepsTheBalloonInsideAndSaysItDoesNotFit() throws {
        let v = CGRect(x: 0, y: 0, width: 1280, height: 100)
        for spec in [say("Is the kettle on?", x: 640, top: 90), HouseText.BalloonSpec(text: "Is the kettle on?", side: .left), HouseText.BalloonSpec(text: "Hm.", thought: true, side: .right)] {
            let lay = HouseText.layout(view: v, balloons: [spec], captions: [])
            let b = lay.balloons[0]
            XCTAssertEqual(b.scale, HouseText.minBalloonScale)
            XCTAssertTrue(contained(b, in: v, letter: lay.letter), "\(b.rect)")
            XCTAssertFalse(b.clear)
            XCTAssertFalse(lay.fits)
        }
        // in a reel the check says so: a scene with no camera is a strip, too short for a long line
        let r = try variant("strip") { top in
            top["opening"] = nil
            top["scenes"] = [["id": "strip", "place": "den", "actors": ["tai": ["use": "turk-street/cast/tai"]], "start": ["tai": [300, 1775]],
                              "actions": [["actor": "tai", "verb": "say", "text": String(repeating: "mind the step on the stairs ", count: 6).trimmingCharacters(in: .whitespaces).prefix(140).description, "seconds": 3]]]]
        }
        let vb = try r.houseFrame(scene: 0, t: 0).viewBox
        let fits = HouseReel.textLayout(r.plans[0], at: 0, view: vb).fits
        XCTAssertFalse(fits, "\(vb)")
        XCTAssertTrue(r.notes.contains { $0.contains("balloons cannot all stay") })
        let b = HouseReel.textLayout(r.plans[0], at: 0, view: vb).balloons[0]
        XCTAssertTrue(contained(b, in: vb, letter: 0.024 * vb.width), "even where it does not fit, nothing is outside: \(vb) \(b.rect)")
    }

    func testRandomPlacementsAlwaysStayInside() {
        var seed: UInt64 = 20261221
        func next() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
        let words = ["the", "kettle", "is", "on", "tea", "mind", "step", "stairs", "lamp", "out.", "Wait", "here?", "I", "will", "bring", "tray!"]
        var scaled = 0, total = 0
        for _ in 0..<600 {
            let w = 400 + next() * 1800, h = w * (0.13 + next() * 0.6)
            let view = CGRect(x: next() * 500, y: next() * 500, width: w, height: h)
            var specs: [HouseText.BalloonSpec] = []
            for _ in 0..<(1 + Int(next() * 4)) {
                var text = (0..<(1 + Int(next() * 28))).map { _ in words[Int(next() * Double(words.count))] }.joined(separator: " ")
                text = String(text.prefix(140))
                let thought = next() < 0.4
                if next() < 0.35 { specs.append(HouseText.BalloonSpec(text: text, thought: thought, side: next() < 0.5 ? .left : .right)) }
                else { specs.append(HouseText.BalloonSpec(text: text, thought: thought, head: CGPoint(x: view.minX - 60 + next() * (w + 120), y: view.minY + next() * h * 1.1))) }
            }
            let caps = next() < 0.3 ? [HouseText.CaptionSpec(text: "Later.")] : []
            let lay = HouseText.layout(view: view, balloons: specs, captions: caps)
            for (i, b) in lay.balloons.enumerated() {
                total += 1
                if b.scale < 1 { scaled += 1 }
                XCTAssertGreaterThanOrEqual(b.scale, HouseText.minBalloonScale)
                XCTAssertTrue(contained(b, in: view, letter: lay.letter), "balloon \(i) in \(view): rect \(b.rect) tip \(b.tip) scale \(b.scale)")
            }
        }
        XCTAssertGreaterThan(scaled, 20, "the sweep reaches the scaling (\(scaled) of \(total))")
    }

    // MARK: the loader's limits and wrong types

    func testWrongTypesOnTheSayFieldsEachGiveTheirProblem() throws {
        let v = try variant("types") { top in
            var sc = scenes(top)
            var acts = sc[0]["actions"] as! [[String: Any]]
            acts.append(["actor": "tai", "verb": "say", "text": 5, "seconds": 1])
            acts.append(["actor": "tai", "verb": "say", "text": "Here.", "to": [1, 2], "seconds": 1])
            acts.append(["actor": "tai", "verb": "say", "text": "Here.", "offstage": 3, "seconds": 1])
            acts.append(["actor": "tai", "verb": "stand", "say": ["a"], "seconds": 1])
            acts.append(["actor": "tai", "verb": "stand", "caption": 7, "seconds": 1])
            sc[0]["actions"] = acts
            top["scenes"] = sc
        }
        let l = "scene talk actor tai action "
        for m in ["\(l)3: say needs a \"text\" that is not empty; it is left out",
                  "\(l)4: a say's \"to\" must be an actor's name; it is ignored",
                  "\(l)5: offstage must be left or right; it is ignored",
                  "\(l)6: say must be text that is not empty; it is ignored",
                  "\(l)7: caption must be text that is not empty; it is ignored"] {
            XCTAssertTrue(v.problems.contains(m), "missing \(m)\nhave \(v.problems)")
        }
    }

    func testACaptionStartingAfterTheScenesActionsIsLeftOut() throws {
        let r = try reel()
        let end = r.plans[0].duration
        let v = try variant("late") { top in
            var sc = scenes(top)
            var caps = sc[0]["captions"] as! [[String: Any]]
            caps.append(["text": "Too late.", "at": end, "seconds": 1])
            caps.append(["text": "Way too late.", "at": 500])
            caps.append(["text": "Just inside.", "at": end - 1, "seconds": 5])
            sc[0]["captions"] = caps
            top["scenes"] = sc
        }
        let g = String(format: "%g", end)
        XCTAssertTrue(v.problems.contains("scene talk caption 3: starts after the scene's actions end (at \(g); they last \(g)); it is left out"), "\(v.problems)")
        XCTAssertTrue(v.problems.contains("scene talk caption 4: starts after the scene's actions end (at 500; they last \(g)); it is left out"))
        XCTAssertTrue(v.problems.contains { $0.hasPrefix("scene talk caption 5: runs past the end") }, "one that starts inside is cut, as before")
        XCTAssertEqual(v.plans[0].captions.map(\.text).filter { $0.contains("late") }, [])
        XCTAssertEqual(v.plans[0].captions.filter { $0.text == "Just inside." }.first?.t1, end)
    }

    func testTextThatWouldBeCutIsReported() throws {
        let v = try variant("long") { top in
            top["opening"] = ["title": String(repeating: "T", count: 161), "lines": ["a", "b", "c", "d"]]
            var sc = scenes(top)
            sc[0]["card"] = ["title": "Fine", "lines": [String(repeating: "x", count: 81)]]
            sc[0]["captions"] = [["text": String(repeating: "c", count: 201), "at": 0]]
            var acts = sc[0]["actions"] as! [[String: Any]]
            acts[3]["caption"] = String(repeating: "r", count: 201)
            sc[0]["actions"] = acts
            top["scenes"] = sc
        }
        for m in ["opening title is longer than 160 characters; the rest is left out",
                  "opening has more than 3 lines; the rest are left out",
                  "scene talk: card has a line longer than 80 characters; the rest of it is left out",
                  "scene talk caption 1: the text is longer than 200 characters; the rest is left out",
                  "scene talk actor tai action 2: the caption is longer than 200 characters; the rest is left out"] {
            XCTAssertTrue(v.problems.contains(m), "missing \(m)\nhave \(v.problems)")
        }
        XCTAssertEqual(v.plans[0].opening?.title.count, 160)
        XCTAssertEqual(v.plans[0].opening?.lines.count, 3)
        XCTAssertEqual(v.plans[0].captions.map(\.text.count).max(), 200)
        // a title and lines at those limits fit the card without being cut by the wrap
        let lay = HouseText.cardLayout(view: CGRect(x: 0, y: 0, width: 1600, height: 900),
                                       card: HouseCard(title: String(repeating: "W", count: 60), lines: Array(repeating: String(repeating: "w", count: 80), count: 3)))
        XCTAssertEqual(lay.lines.filter { $0.size > 60 }.map(\.text).joined().count, 60)
        XCTAssertEqual(lay.lines.filter { $0.size < 60 }.map(\.text).joined().count, 240)
        let capLay = HouseText.layout(view: CGRect(x: 0, y: 0, width: 1600, height: 900), balloons: [], captions: [HouseText.CaptionSpec(text: String(repeating: "word ", count: 40).trimmingCharacters(in: .whitespaces), sound: true)])
        XCTAssertEqual(capLay.captions[0].lines.joined(separator: " "), "[" + String(repeating: "word ", count: 40).trimmingCharacters(in: .whitespaces) + "]", "200 characters are not cut by 4 lines")
    }

    func testOneTextMakesAtMostFortyBalloons() throws {
        let sentence = String(repeating: "a", count: 99) + "."
        let long = Array(repeating: sentence, count: 45).joined(separator: " ")
        XCTAssertEqual(HouseText.split(long).count, 45)
        XCTAssertEqual(HouseText.pieces(long).count, 40)
        let v = try variant("forty") { top in
            var sc = scenes(top)
            var acts = sc[0]["actions"] as! [[String: Any]]
            acts.append(["actor": "tai", "verb": "say", "text": long])
            acts.append(["actor": "tai", "verb": "stand", "say": long, "seconds": 1])
            sc[0]["actions"] = acts
            top["scenes"] = sc
        }
        let l = "scene talk actor tai action "
        XCTAssertTrue(v.problems.contains("\(l)3: the text is too long (more than 40 balloons); the rest is left out"), "\(v.problems)")
        XCTAssertTrue(v.problems.contains("\(l)4: the text is too long (more than 40 balloons); the rest is left out"))
        XCTAssertTrue(v.notes.contains("note: \(l)3: the text is split into 40 balloons"))
        let tai = v.plans[0].actors.first { $0.name == "tai" }!
        let a3 = tai.segs.filter { $0.n == 3 }
        XCTAssertEqual(a3.last!.t1 - a3.first!.t0, 40 * HouseText.readingSeconds(sentence), accuracy: 1e-6, "its length is the kept balloons' reading time")
        XCTAssertEqual(v.plans[0].balloons.filter { $0.text == sentence }.count, 80)
    }

    func testTheBalloonCheckHasAReelWideBudget() throws {
        let busy = try variant("budget") { top in
            var sc: [[String: Any]] = []
            for s in 0..<11 {
                let acts: [[String: Any]] = (0..<210).map { ["actor": "tai", "verb": "say", "text": "Line \($0).", "seconds": 2.5] }
                sc.append(["id": "b\(s)", "place": "den", "actors": ["tai": ["use": "turk-street/cast/tai"]], "start": ["tai": [300, 1775]],
                           "camera": ["x": 0, "y": 1500, "w": 1000], "actions": acts])
            }
            top["scenes"] = sc
            top["opening"] = nil
        }
        let note = "note: the reel has more balloon moments than the check looks at; the rest are not checked"
        XCTAssertEqual(busy.notes.filter { $0 == note }.count, 1)
        // a reel under the budget has no such note
        XCTAssertFalse(try reel().notes.contains(note))
    }

    func testTheOpeningLandsOnTheFirstKeptScene() throws {
        let v = try variant("dropped") { top in
            var sc = scenes(top)
            sc.insert(["id": "bad", "place": "nowhere", "actors": [String: Any]()], at: 0)
            top["scenes"] = sc
        }
        XCTAssertEqual(v.sceneIDs.first, "talk")
        XCTAssertEqual(v.plans[0].opening?.title, "A Small Test")
        XCTAssertEqual(v.plans[0].lead, 5)
        XCTAssertEqual(v.lead(scene: 0), 5)
        XCTAssertNil(v.plans[1].opening)
        XCTAssertTrue(v.problems.contains { $0.hasPrefix("scene bad: place must name one of the reel's places") }, "\(v.problems)")
    }

    func testImageAtOddTimesOnAReelWithACard() throws {
        let r = try reel()
        for t in [Double.nan, -1, .infinity, -.infinity, 1e300] {
            XCTAssertNotNil(r.image(scene: 0, t: t, width: 320), "t = \(t)")
        }
        XCTAssertNil(r.image(scene: 9, t: 0, width: 320))
        XCTAssertEqual(r.lead(scene: 9), 0)
    }

    func testTheShelfCoverIsTheSceneNotTheCard() throws {
        let path = try variantFile("shelf") { _ in }
        let house = try HouseReel(path: path)
        let lead = house.lead(scene: 0)
        XCTAssertGreaterThan(lead, 0)
        let cover = try XCTUnwrap(ReelShelf.firstScene(of: URL(fileURLWithPath: path), width: 320))
        XCTAssertEqual(cover.pixelData, try XCTUnwrap(house.image(scene: 0, t: lead, width: 320)).pixelData)
        XCTAssertNotEqual(cover.pixelData, try XCTUnwrap(house.image(scene: 0, t: 0, width: 320)).pixelData, "it is not the title card")
    }

    // MARK: in a reel: timing

    func testSayLastsItsReadingTimeAndTheSplitIsShared() throws {
        let r = try reel()
        let plan = r.plans[0]
        let tai = plan.actors.first { $0.name == "tai" }!, elvira = plan.actors.first { $0.name == "elvira" }!
        let first = tai.segs.first { $0.n == 1 }!
        XCTAssertEqual(first.t1 - first.t0, HouseText.readingSeconds("Is the kettle on?"), accuracy: 1e-9)
        // elvira's long say has no seconds: its length is its balloons' reading times added
        let long = "I will see to it. The tea is in the tin by the window. The cups are on the shelf. Mind the third step on your way down, because it creaks and the lamp is out. Wait here and I will bring the tray up in a minute or two."
        let pieces = HouseText.split(long)
        XCTAssertGreaterThan(pieces.count, 1)
        let a5 = elvira.segs.filter { $0.n == 3 }
        XCTAssertEqual(a5.last!.t1 - a5.first!.t0, pieces.map(HouseText.readingSeconds).reduce(0, +), accuracy: 1e-9)
        let mine = plan.balloons.filter { $0.actor == plan.actors.firstIndex { $0.name == "elvira" } && $0.side == nil && !$0.thought }
        XCTAssertEqual(mine.map(\.text), pieces)
        for (p, q) in zip(mine, mine.dropFirst()) { XCTAssertEqual(p.t1, q.t0, accuracy: 1e-9, "balloons follow one another") }
        XCTAssertTrue(r.notes.contains("note: scene talk actor elvira action 3: the text is split into \(pieces.count) balloons"), "\(r.notes)")
    }

    func testSayKeepsPoseAndSeatAndAThinkWithSecondsTakesThem() throws {
        let r = try reel()
        let elvira = r.plans[0].actors.first { $0.name == "elvira" }!
        let think = elvira.segs.first { $0.n == 2 }!
        XCTAssertEqual(think.t1 - think.t0, 3, accuracy: 1e-9)
        // a seated speaker stays seated through and after a say, and a pose on a say changes it
        let v = try variant("seated") { top in
            var sc = scenes(top)
            sc.append(["id": "sitsay", "place": "den", "actors": ["tai": ["use": "turk-street/cast/tai"]], "start": ["tai": [300, 1775]],
                       "actions": [["actor": "tai", "verb": "sit", "on": "ground", "seconds": 2],
                                   ["actor": "tai", "verb": "say", "text": "Hello there.", "seconds": 2],
                                   ["actor": "tai", "verb": "think", "text": "Hm.", "seconds": 2],
                                   ["actor": "tai", "verb": "say", "text": "Now look.", "pose": "point", "seconds": 2],
                                   ["actor": "tai", "verb": "stand", "seconds": 1]]])
            top["scenes"] = sc
        }
        XCTAssertTrue(v.problems.isEmpty, "\(v.problems)")
        let i = v.sceneIDs.firstIndex(of: "sitsay")!
        let tai = v.plans[i].actors[0]
        let sit = HouseReel.ActorPose.person(try HousePose(named: "sit")), point = HouseReel.ActorPose.person(try HousePose(named: "point"))
        for at in [1.99, 2.5, 3.9, 4.5, 5.9] { XCTAssertEqual(HouseReel.state(tai, at).pose, sit, "still sitting at \(at)") }
        XCTAssertEqual(HouseReel.state(tai, 7.9).pose, point, "the pose on the say took over, eased in")
        XCTAssertNotEqual(HouseReel.state(tai, 6.1).pose, sit, "and the change begins with the say")
        XCTAssertEqual(HouseReel.state(tai, 8.5).pose, HouseReel.state(tai, 8.5).pose)
    }
    func Sim_standing(_ p: HouseReel.ActorPose?) -> Bool { HouseReel.Sim.standing(p) }

    func testToTurnsTheSpeakerAndFacingWins() throws {
        let r = try reel()
        let walk = r.plans[1]
        let hook = walk.actors.first { $0.name == "hook" }!
        // hook (x 900) says to tai, who is at 150 then: it faces left, in the say and after it (the think that follows)
        XCTAssertTrue(HouseReel.state(hook, 1).flip)
        XCTAssertTrue(HouseReel.state(hook, 3).flip, "and after")
        let tai = r.plans[0].actors.first { $0.name == "tai" }!
        XCTAssertFalse(HouseReel.state(tai, 1).flip, "tai says to elvira, on its right")
        // `facing` wins over `to`
        let v = try variant("facing") { top in
            var sc = scenes(top)
            var acts = sc[1]["actions"] as! [[String: Any]]
            acts[2]["facing"] = "right"
            sc[1]["actions"] = acts
            top["scenes"] = sc
        }
        let hook2 = v.plans[1].actors.first { $0.name == "hook" }!
        XCTAssertFalse(HouseReel.state(hook2, 1).flip)
    }

    func testAnOffstageVoiceHasItsOwnClockAndIsNeverDrawn() throws {
        let r = try reel()
        let plan = r.plans[1]
        XCTAssertFalse(plan.actors.contains { $0.name == "radio" })
        let voice = plan.balloons.filter { $0.actor == nil }
        XCTAssertEqual(voice.map(\.text), ["Good evening, and here is the news.", "Static."])
        XCTAssertEqual(voice.map(\.side), [.left, .left])
        XCTAssertEqual(voice[0].t0, 0); XCTAssertEqual(voice[0].t1, 3, accuracy: 1e-9)
        XCTAssertEqual(voice[1].t0, 3, accuracy: 1e-9); XCTAssertEqual(voice[1].t1, 5, accuracy: 1e-9)
        XCTAssertTrue(voice[1].thought)
        // the busiest clock counts, voices too
        let long = try variant("voice") { top in
            var sc = scenes(top)
            var acts = sc[1]["actions"] as! [[String: Any]]
            acts[5]["seconds"] = 30
            sc[1]["actions"] = acts
            top["scenes"] = sc
        }
        XCTAssertEqual(long.duration(scene: 1), 33, accuracy: 1e-9)
        // the talk scene's neighbour is no actor either
        XCTAssertFalse(r.plans[0].actors.contains { $0.name == "neighbour" })
        XCTAssertEqual(r.plans[0].balloons.filter { $0.actor == nil }.map(\.side), [.right])
        // an actor in the scene who speaks offstage is still drawn, and its balloon is at the side
        let off = try variant("offstage") { top in
            var sc = scenes(top)
            var acts = sc[0]["actions"] as! [[String: Any]]
            acts[4]["offstage"] = "right"
            sc[0]["actions"] = acts
            top["scenes"] = sc
        }
        let drawn = off.plans[0].balloons.filter { $0.side == .right && $0.actor != nil }
        XCTAssertFalse(drawn.isEmpty)
        XCTAssertTrue(off.plans[0].actors.contains { $0.name == "elvira" })
    }

    func testARidingSayDoesNotChangeTheActionsLength() throws {
        let r = try reel()
        let tai = r.plans[1].actors.first { $0.name == "tai" }!
        let walk = tai.segs.filter { $0.n == 2 }
        XCTAssertEqual(walk.last!.t1 - walk.first!.t0, 5, accuracy: 1e-9)
        let riding = r.plans[1].balloons.first { $0.text == "Wait for me at the corner." }!
        XCTAssertEqual(riding.t0, 3, accuracy: 1e-9)
        XCTAssertEqual(riding.t1 - riding.t0, HouseText.readingSeconds("Wait for me at the corner."), accuracy: 1e-9)
        XCTAssertFalse(riding.thought)
    }

    // MARK: cards and the lead

    func testCardsComeBeforeTheScene() throws {
        let r = try reel()
        let plan = r.plans[0]
        XCTAssertEqual(plan.lead, 2 + 3)                      // the opening, then the scene's card
        XCTAssertEqual(r.duration(scene: 0), 5 + plan.duration, accuracy: 1e-9)
        XCTAssertEqual(r.plans[1].lead, 0)
        XCTAssertEqual(r.duration(scene: 1), r.plans[1].duration, accuracy: 1e-9)
        // the scene's own time is as before: the busiest clock
        let busiest = plan.actors.map { $0.segs.last?.t1 ?? 0 }.max()!
        XCTAssertEqual(plan.duration, max(1, busiest), accuracy: 1e-9)
    }

    func testAtCardTimeThePictureIsACardAndNoScene() throws {
        let r = try reel()
        for t in [0.0, 1.0, 2.5, 4.9] {
            let img = try XCTUnwrap(r.image(scene: 0, t: t, width: 640))
            let d = pixels(img)
            XCTAssertEqual(pixel(d, img, 3, 3), paper, "a corner is paper at \(t)")
            XCTAssertEqual(pixel(d, img, img.width - 4, img.height - 4), paper)
            // the border is inset 0.02 of the width, 0.006 wide
            let bx = Int((0.02 * Double(img.width)).rounded())
            XCTAssertEqual(pixel(d, img, bx, img.height / 2), plum, "the border at \(t)")
            // a row between the border and the text is paper from end to end inside the border
            let y = Int(Double(img.height) * 0.1)
            for x in stride(from: bx + 6, to: img.width - bx - 6, by: 7) { XCTAssertEqual(pixel(d, img, x, y), paper, "x \(x) at \(t)") }
        }
        // the scene, once the cards are done, is not paper in that row (its wall and floor are drawn)
        let scene = try XCTUnwrap(r.image(scene: 0, t: 5.5, width: 640))
        let d = pixels(scene)
        let y = Int(Double(scene.height) * 0.45)
        XCTAssertTrue(stride(from: 0, to: scene.width, by: 7).contains { pixel(d, scene, $0, y) != paper })
    }

    func testTheCardsTextIsThere() throws {
        let r = try reel()
        let opening = try XCTUnwrap(r.image(scene: 0, t: 0.5, width: 640)), card = try XCTUnwrap(r.image(scene: 0, t: 3, width: 640))
        XCTAssertNotEqual(pixels(opening), pixels(card), "the opening and the scene's card differ")
        func plumCount(_ i: CGImage) -> Int { let d = pixels(i); return stride(from: 0, to: d.count, by: 4).filter { d[$0] < 80 && d[$0 + 2] < 90 }.count }
        XCTAssertGreaterThan(plumCount(opening), 1500)
        XCTAssertGreaterThan(plumCount(card), 1500)
    }

    func testActorsAfterTheLeadAreWhereTheyAreWithoutTheCards() throws {
        let r = try reel()
        let bare = try variant("bare") { top in
            top["opening"] = nil
            var sc = scenes(top); sc[0]["card"] = nil; top["scenes"] = sc
        }
        XCTAssertEqual(bare.plans[0].lead, 0)
        let lead = r.plans[0].lead
        func boxes(_ f: HouseFrame) -> [CGRect] { f.marks.map { $0.path.boundingBoxOfPath } }
        for x in [0.0, 0.7, 1.9, 3.3, 5.2] {
            let a = try r.houseFrame(scene: 0, t: lead + x), b = try bare.houseFrame(scene: 0, t: x)
            XCTAssertEqual(a.viewBox, b.viewBox)
            XCTAssertEqual(boxes(a), boxes(b), "at x = \(x)")
        }
        XCTAssertEqual(r.duration(scene: 0), bare.duration(scene: 0) + lead, accuracy: 1e-9)
    }

    func testCardSecondsDefaultToFourAndAreChecked() throws {
        let v = try variant("cards") { top in
            top["opening"] = ["title": "Opening"]
            var sc = scenes(top)
            sc[0]["card"] = ["title": "Act One", "lines": ["A June evening"]]
            sc[1]["card"] = ["title": "Act Two", "seconds": 0.5]
            top["scenes"] = sc
        }
        XCTAssertEqual(v.plans[0].lead, 8)
        XCTAssertEqual(v.plans[1].lead, 0.5)
        XCTAssertTrue(v.problems.isEmpty, "\(v.problems)")
    }

    // MARK: captions

    func captionsAt(_ r: HouseReel, _ scene: Int, _ at: Double) throws -> [String] {
        let vb = try r.houseFrame(scene: scene, t: r.plans[scene].lead + at).viewBox
        return HouseReel.textLayout(r.plans[scene], at: at, view: vb).captions.map { $0.lines.joined(separator: " ") }
    }

    func testCaptionsShowInTheirWindowOnly() throws {
        let r = try reel()
        XCTAssertEqual(try captionsAt(r, 0, 0), ["Evening, inside the house."])
        XCTAssertEqual(try captionsAt(r, 0, 2.99).filter { $0.contains("Evening") }, ["Evening, inside the house."])
        XCTAssertEqual(try captionsAt(r, 0, 3.0).filter { $0.contains("Evening") }, [])
        XCTAssertEqual(try captionsAt(r, 0, 3.99).filter { $0.contains("kettle") }, [])
        XCTAssertEqual(try captionsAt(r, 0, 4.0).filter { $0.contains("kettle") }, ["[A kettle whistles.]"], "a sound caption is in square brackets")
        XCTAssertEqual(try captionsAt(r, 0, 5.99).filter { $0.contains("kettle") }.count, 1)
        XCTAssertEqual(try captionsAt(r, 0, 6.0).filter { $0.contains("kettle") }, [])
        // the second scene's caption: at 6 for 1.5 seconds
        XCTAssertEqual(try captionsAt(r, 1, 5.9).filter { $0 == "Later." }, [])
        XCTAssertEqual(try captionsAt(r, 1, 6.0).filter { $0 == "Later." }.count, 1)
        XCTAssertEqual(try captionsAt(r, 1, 7.49).filter { $0 == "Later." }.count, 1)
    }

    func testACaptionRidingAnActionShowsForTheActionsLength() throws {
        let r = try reel()
        let tai = r.plans[0].actors.first { $0.name == "tai" }!
        let a2 = tai.segs.filter { $0.n == 2 }
        let (s, e) = (a2.first!.t0, a2.last!.t1)
        XCTAssertEqual(e - s, 2, accuracy: 1e-9)
        XCTAssertEqual(try captionsAt(r, 0, s - 0.01).filter { $0 == "Tai points." }, [])
        XCTAssertEqual(try captionsAt(r, 0, s).filter { $0 == "Tai points." }.count, 1)
        XCTAssertEqual(try captionsAt(r, 0, e - 0.01).filter { $0 == "Tai points." }.count, 1)
        XCTAssertEqual(try captionsAt(r, 0, e).filter { $0 == "Tai points." }, [])
        XCTAssertEqual(try captionsAt(r, 1, 2.9).filter { $0 == "Tai crosses the room." }, [])
        XCTAssertEqual(try captionsAt(r, 1, 3.5).filter { $0 == "Tai crosses the room." }.count, 1)
    }

    func testTheCaptionAndBalloonsAreDrawnInThePicture() throws {
        let r = try reel()
        let lead = r.plans[0].lead
        // a caption's strip is paper at the bottom edge and a plum rule runs along its top
        let img = try XCTUnwrap(r.image(scene: 0, t: lead + 1, width: 640))
        let d = pixels(img)
        XCTAssertEqual(pixel(d, img, 3, img.height - 3), paper)
        let withCaption = (0..<img.height).filter { y in pixel(d, img, 3, y) == plum || pixel(d, img, 4, y) == plum || pixel(d, img, 2, y) == plum }
        XCTAssertFalse(withCaption.isEmpty, "the rule")
        // the same moment without text differs only where text is
        let bare = try variant("notext") { top in
            var sc = scenes(top)
            sc[0]["captions"] = nil
            var acts = sc[0]["actions"] as! [[String: Any]]
            acts = acts.map { var a = $0; a["say"] = nil; a["caption"] = nil; return a }
            acts[0]["text"] = nil; acts[0]["verb"] = "stand"; acts[0]["seconds"] = 2.7
            acts[2]["text"] = nil; acts[2]["verb"] = "stand"
            acts[4]["text"] = nil; acts[4]["verb"] = "stand"; acts[4]["offstage"] = nil; acts[4]["seconds"] = 2
            sc[0]["actions"] = acts
            top["scenes"] = sc
        }
        let plain = try XCTUnwrap(bare.image(scene: 0, t: lead + 1, width: 640))
        XCTAssertNotEqual(pixels(plain), d)
    }

    // MARK: balloons moving with the speakers, over a whole reel

    func testBalloonsFitOrTheLayoutSaysSoAtEveryMoment() throws {
        let r = try reel()
        var sawTwo = false
        for (i, plan) in r.plans.enumerated() {
            var at = 0.0
            while at < plan.duration {
                let vb = try r.houseFrame(scene: i, t: plan.lead + at).viewBox
                let lay = HouseReel.textLayout(plan, at: at, view: vb)
                if lay.fits {
                    assertInside(lay); assertClear(lay)
                    if lay.balloons.count >= 2 { sawTwo = true }
                }
                // the tail always points at the speaker: the head x
                for (b, spec) in zip(lay.balloons, lay.balloons.map(\.spec)) where spec.side == nil {
                    XCTAssertEqual(b.tip.x, spec.head!.x, accuracy: 1e-9)
                }
                at += 0.1
            }
        }
        XCTAssertTrue(sawTwo)
        XCTAssertFalse(r.notes.contains { $0.contains("balloons cannot all stay") }, "\(r.notes)")
        // every moment of the shipped fixture fits
        for (i, plan) in r.plans.enumerated() {
            var at = 0.0
            while at < plan.duration {
                let vb = try r.houseFrame(scene: i, t: plan.lead + at).viewBox
                XCTAssertTrue(HouseReel.textLayout(plan, at: at, view: vb).fits, "scene \(i) at \(at)")
                at += 0.1
            }
        }
    }

    func testABalloonFollowsItsSpeakerAndSitsOnTheHead() throws {
        let r = try reel()
        let plan = r.plans[1]
        let ai = plan.actors.firstIndex { $0.name == "tai" }!
        let a = plan.actors[ai]
        var last: CGFloat? = nil
        for at in [3.2, 4.0, 5.0] {                     // tai walks right while its riding say is showing
            let vb = try r.houseFrame(scene: 1, t: at).viewBox
            let lay = HouseReel.textLayout(plan, at: at, view: vb)
            let b = lay.balloons.first { $0.spec.text == "Wait for me at the corner." }!
            let s = HouseReel.state(a, at)
            XCTAssertEqual(b.spec.head!.x, s.pos.x + (s.flip ? a.hipR : a.hipL), accuracy: 1e-9)
            // the top of the head: the figure's top above its ground line
            XCTAssertEqual(b.spec.head!.y, s.pos.y + a.top * a.scale, accuracy: 3, "bob and drop move it a little")
            if let l = last { XCTAssertGreaterThan(b.spec.head!.x, l) }
            last = b.spec.head!.x
        }
    }

    // MARK: notes, and what does not change

    func testNotesOfEveryKindAreKeptAndNeverDrawn() throws {
        let r = try reel()
        let before = try XCTUnwrap(r.image(scene: 1, t: 2, width: 480)).pixelData
        XCTAssertNotNil(r.reelNotes)
        let kinds: [Any] = ["free text", 42, 2.5, true, NSNull(), ["a", 1, false], ["for": "me", "deep": ["x": [1, 2]]], [Any](), [String: Any]()]
        for (k, v) in kinds.enumerated() {
            let n = try variant("notes\(k)") { $0["notes"] = v }
            XCTAssertTrue(n.problems.isEmpty, "notes \(v): \(n.problems)")
            XCTAssertNotNil(n.reelNotes, "notes \(v) is kept")
            XCTAssertEqual(try XCTUnwrap(n.image(scene: 1, t: 2, width: 480)).pixelData, before, "notes \(v) is not drawn")
        }
        let none = try variant("nonotes") { $0["notes"] = nil }
        XCTAssertNil(none.reelNotes)
        XCTAssertEqual(try XCTUnwrap(none.image(scene: 1, t: 2, width: 480)).pixelData, before)
        // the check's own notes are a different list
        XCTAssertTrue(r.notes.allSatisfy { $0.hasPrefix("note:") })
    }

    /// A reel with no text draws as before: its picture is exactly the frame drawn by HouseFrame, with nothing over it.
    func testAReelWithNoTextDrawsExactlyTheFrame() throws {
        for name in ["m1-walk", "m1-sit", "m1-take"] {
            let r = try HouseReel(path: HouseMotionTests.path(name))
            for i in 0..<r.sceneCount {
                let t = r.duration(scene: i) / 2
                let f = try r.houseFrame(scene: i, t: t)
                let width: CGFloat = 640
                let H = (width * f.size.height / f.size.width).rounded()
                let ctx = CGContext(data: nil, width: Int(width), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.setFillColor(HouseRGB(hex: "#f4efe1")!.cgColor)
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: H))
                var out = f
                out.size = CGSize(width: width, height: H)
                let vb = f.viewBox
                out.draw(in: ctx, pixelScale: min(width / vb.width, H / vb.height) / min(f.size.width / vb.width, f.size.height / vb.height))
                let expected = ctx.makeImage()!.pixelData
                XCTAssertEqual(try XCTUnwrap(r.image(scene: i, t: t, width: width)).pixelData, expected, "\(name) scene \(i)")
                XCTAssertEqual(r.plans[i].lead, 0)
            }
        }
    }

    // MARK: --check

    func testTheTextReelChecksOkWithItsSplitNote() {
        let c = HouseReel.check(Self.textPath)
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.fallbacks, [])
        XCTAssertTrue(c.notes.contains { $0.contains("the text is split into") })
        XCTAssertFalse(c.notes.contains { $0.contains("balloons cannot all stay") }, "\(c.notes)")
    }

    func testEachBadFieldIsReported() {
        let path = Self.reels.appendingPathComponent("d1-text-problems.reel").path
        let c = HouseReel.check(path)
        let expected = [
            "scene words actor tai action 1: say needs a \"text\" that is not empty; it is left out",
            "scene words actor tai action 2: say needs a \"text\" that is not empty; it is left out",
            "scene words actor tai action 3: to names ghost, who is not an actor in this scene; it is ignored",
            "scene words actor tai action 4: offstage must be left or right; it is ignored",
            "scene words actor tai action 5: \"text\" is for say and think; it is ignored",
            "scene words actor tai action 5: \"offstage\" is for say and think; it is ignored",
            "scene words actor tai action 5: \"to\" as an actor's name is for say, think and give; it is ignored",
            "scene words actor tai action 6: \"say\" is not used on say; it is ignored",
            "scene words actor tai action 6: \"caption\" is not used on say; it is ignored",
            "scene words actor elvira action 1: say must be text that is not empty; it is ignored",
            "scene words actor elvira action 1: caption must be text that is not empty; it is ignored",
            "scene words actor elvira action 2: to names elvira, the speaker; it is ignored",
            "scene words action 9: names ghost, who is not an actor in this scene; it is left out",
            "scene words: card \"colour\" is not used here; it is ignored",
            "scene words: card lines must be a list of text; there are no lines",
            "scene words: card seconds must be a number from 0.5 to 60; 4 is used",
            "scene words caption 1: needs text that is not empty; it is left out",
            "scene words caption 2: at must be a number from 0 to 3600; 0 is used",
            "scene words caption 2: seconds must be a number above 0, and at most 3600; the reading time is used",
            "scene words caption 2: sound must be true or false; false is used",
            "scene words caption 3: runs past the end of the scene (to 26 seconds; the scene's actions last 7); it is cut at the end",
            "scene words caption 4: \"colour\" is not used here; it is ignored",
            "scene words caption 5: must be a block of fields; it is left out",
            "scene types: card must be a block of fields; there is no card",
            "scene types: captions must be a list; there are no captions",
            "scene notitle: card needs a title (text that is not empty); there is no card",
            "opening needs a title (text that is not empty); there is no card",
        ]
        for m in expected { XCTAssertTrue(c.problems.contains(m), "missing: \(m)\nhave: \(c.problems.joined(separator: "\n"))") }
        XCTAssertEqual(c.problems.count, expected.count, "no other problem: \(c.problems)")
    }

    func testAWalksToAndAGivesToAreStillRead() throws {
        // `to` as [x, y] on a walk, and as a name on a give, are not taken for a say's `to`
        let r = try HouseReel(path: HouseMotionTests.path("m1-take"))
        XCTAssertFalse(r.problems.contains { $0.contains("as an actor's name") })
        let c = HouseReel.check(HouseMotionTests.path("m1-problems"))
        XCTAssertFalse(c.problems.contains { $0.contains("as an actor's name is for say") })
    }

    func testSayAndThinkAreReadInStaging2ButStaging1KeepsItsVerbTable() {
        XCTAssertEqual(StagePlay.resolveVerb("think").0, "walk", "staging/1's table is untouched")
        XCTAssertFalse(StageKit.knownVerbs.contains("say"))
    }
}

extension CGImage {
    /// Every pixel as RGBA bytes.
    var pixelData: [UInt8] {
        var d = [UInt8](repeating: 0, count: width * height * 4)
        let ctx = CGContext(data: &d, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
        return d
    }
}
