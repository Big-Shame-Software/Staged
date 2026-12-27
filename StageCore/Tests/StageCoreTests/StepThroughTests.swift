import XCTest
@testable import StageCore

/// SP1 (D-0075): step-through reading. Each card, balloon and caption holds on its last drawn moment until Space;
/// holds come per item (not per union of `WordClock.spans`), ends within 0.05 s are one hold, Space early goes to the
/// line's hold, the reading speed's warp places the holds, a scrub drops a hold, and nothing changes with the mode off.
final class StepThroughTests: XCTestCase {
    let eps = WordClock.holdLead

    // MARK: the holds on one scene's clock

    func testAHoldAtEachItemsLastDrawnMoment() {
        let c = WordClock(length: 10, spans: [(1, 3), (3, 5), (6, 8)])
        // back to back (1–3, 3–5) is one span for the warp, but two holds
        XCTAssertEqual(c.spans, [1...5, 6...8])
        XCTAssertEqual(c.holds, [3 - eps, 5 - eps, 8 - eps])
        XCTAssertEqual(c.items, [1...(3 - eps), 3...(5 - eps), 6...(8 - eps)])
    }

    func testHoldsWithinAFiftiethOfASecondAreOne() {
        // two items ending 0.03 s apart: one hold, the earlier, where both are still drawn; 0.06 apart: two
        let c = WordClock(length: 10, spans: [(1, 4), (2, 4.03), (5, 7), (5.5, 7.06)])
        XCTAssertEqual(c.holds, [4 - eps, 7 - eps, 7.06 - eps])
        XCTAssertEqual(c.items.count, 4, "every item is still its own item")
    }

    func testHoldsAreClampedAndCleanedLikeSpans() {
        let c = WordClock(length: 6, spans: [(-1, 2), (5, 9), (3, 3), (.nan, 1), (4, 4.0005)])
        // (-1,2) clamps to 0–2; (5,9) is cut at the length; an empty or non-finite item has no hold; a tiny item holds
        // at its own start
        XCTAssertEqual(c.holds, [2 - eps, 4, 6 - eps])
        XCTAssertEqual(WordClock(length: 0, spans: [(0, 2)]).holds, [])
    }

    func testItemsAreForTheHoldsOnlyTheSpansStayAsTheyWere() {
        let raw: [(Double, Double)] = [(0, 7), (7, 10), (10, 13)]
        let plain = WordClock(length: 20, spans: raw)
        let withItems = WordClock(length: 20, spans: raw, items: [(0, 3), (3, 7), (7, 10), (10, 13)])
        XCTAssertEqual(withItems.spans, plain.spans)
        XCTAssertEqual(withItems.wordSeconds, plain.wordSeconds)
        for k in [0.75, 1, 1.25] {
            XCTAssertEqual(withItems.shownLength(factor: k), plain.shownLength(factor: k))
            XCTAssertEqual(withItems.shown(8.5, factor: k), plain.shown(8.5, factor: k))
        }
        XCTAssertEqual(withItems.holds, [3 - eps, 7 - eps, 10 - eps, 13 - eps])
    }

    // MARK: house reels

    func reel(_ name: String) -> String { HouseTextTests.reels.appendingPathComponent(name).path }

    /// `rt1-words-over-action.reel`: a card, then a balloon (4–7) overlapped by a caption (5–8), on the scene's clock
    /// after the lead L.
    func testOverlappingWordsHoldAtEachEnd() throws {
        let r = try HouseReel(path: reel("rt1-words-over-action.reel"))
        let L = r.lead(scene: 0), c = r.wordClock(scene: 0)
        XCTAssertEqual(c.spans.count, 2, "the warp still sees the balloon and caption as one span")
        XCTAssertEqual(c.holds.count, 3)
        XCTAssertEqual(c.holds[0], L - eps, accuracy: 1e-9)        // the card
        XCTAssertEqual(c.holds[1], L + 7 - eps, accuracy: 1e-9)    // the balloon; the caption is still up
        XCTAssertEqual(c.holds[2], L + 8 - eps, accuracy: 1e-9)    // the caption
        // at the balloon's hold both are drawn; just after it, only the caption
        XCTAssertEqual(r.words(scene: 0, at: c.holds[1]), ["Is the kettle on?", "A kettle sings."])
        XCTAssertEqual(r.words(scene: 0, at: L + 7), ["A kettle sings."])
        XCTAssertEqual(r.words(scene: 0, at: c.holds[0]), ["Act Two"])
        XCTAssertEqual(r.words(scene: 0, at: L + 2), [], "Tai's walk: no words up")
    }

    /// `sp1-back-and-forth.reel`: an opening card (3 s), a title card (4 s), then Tai, Hook and Tai speak back to back
    /// (0–3, 3–5, 5–7), Tai walks with no words (7–10) and a caption runs 8–10.
    func testABackAndForthHoldsAfterEveryLine() throws {
        let r = try HouseReel(path: reel("sp1-back-and-forth.reel"))
        XCTAssertTrue(r.problems.isEmpty, "\(r.problems)")
        let L = r.lead(scene: 0), c = r.wordClock(scene: 0)
        XCTAssertEqual(L, 7, accuracy: 1e-9)
        XCTAssertEqual(r.duration(scene: 0), L + 10, accuracy: 1e-9)
        // the cards and the three lines touch: one span for the warp, as RT1 had it
        XCTAssertEqual(c.spans.count, 2)
        XCTAssertEqual(c.spans[0].upperBound, L + 7, accuracy: 1e-9)
        let want = [3, 7, L + 3, L + 5, L + 7, L + 10].map { $0 - eps }
        XCTAssertEqual(c.holds.count, want.count)
        for (h, w) in zip(c.holds, want) { XCTAssertEqual(h, w, accuracy: 1e-9) }
        XCTAssertEqual(r.words(scene: 0, at: c.holds[0]), ["Step Through"])
        XCTAssertEqual(r.words(scene: 0, at: c.holds[1]), ["Act One"])
        XCTAssertEqual(r.words(scene: 0, at: c.holds[3]), ["It is now."])
        XCTAssertEqual(r.words(scene: 0, at: c.holds[5]), ["A kettle sings."])
    }

    // MARK: on the player's timeline

    func testTheReelsHoldsAtStandardAndWithTheReadingSpeed() throws {
        _ = try StageRunner.open(reel("sp1-back-and-forth.reel"))
        let c = StageRunner.wordClock(sceneIndex: 0)
        let standard = StageRunner.stepHolds(speed: .standard)
        XCTAssertEqual(standard.times, c.holds, "one scene: on the reel's clock the holds are the scene's")
        for speed in [ReadingSpeed.slower, .faster] {
            let k = speed.factor, h = StageRunner.stepHolds(speed: speed)
            XCTAssertEqual(h.times.count, c.holds.count)
            for (a, b) in zip(h.times, c.holds) { XCTAssertEqual(a, c.shown(b, factor: k), accuracy: 1e-9) }
            // each item shows for k times its own time, then holds
            for (a, b) in zip(h.items, c.items) {
                XCTAssertEqual(a.upperBound - a.lowerBound, k * (b.upperBound - b.lowerBound), accuracy: 1e-9)
            }
            // the holds add no length: the timeline is RT1's
            XCTAssertEqual(StageRunner.timeline(speed: speed).total, c.shownLength(factor: k), accuracy: 1e-9)
            XCTAssertLessThan(h.times.last!, StageRunner.timeline(speed: speed).total)
        }
    }

    func testHoldsAcrossScenesSitOnEachScenesStart() throws {
        let pack = ReelLengthsTests.bundledPlan9.appendingPathComponent("reels/trailer.reel").path
        _ = try StageRunner.open(pack)
        let tl = StageRunner.timeline(speed: .slower), h = StageRunner.stepHolds(speed: .slower)
        var n = 0
        for i in 0..<tl.count {
            let c = StageRunner.wordClock(sceneIndex: i)
            let mine = h.times.filter { $0 >= tl.start(of: i) && $0 < tl.start(of: i) + tl.durations[i] }
            XCTAssertEqual(mine.count, c.holds.count, "scene \(i + 1)")
            n += mine.count
        }
        XCTAssertEqual(n, h.times.count)
        // the airliner scene's eleven back-to-back lines: one span, eleven holds (scene 3 since version 13, after Criswell's introduction)
        let c = StageRunner.wordClock(sceneIndex: 2)
        XCTAssertGreaterThanOrEqual(c.holds.count, 11)
        XCTAssertLessThan(c.spans.count, c.holds.count)
    }

    // MARK: Space

    let model = StepHolds(times: [2.999, 6.999, 9.999], items: [1...2.999, 4...6.999, 8...9.999])

    func testSpaceAtAHoldMovesOn() {
        XCTAssertEqual(model.press(at: 6.999, held: true, playing: false), .moveOn)
        // moving on from a hold doesn't hold there again: the next is the one after
        XCTAssertEqual(model.next(after: 6.999), 9.999)
    }

    func testSpaceEarlyGoesToThatLinesHold() {
        XCTAssertTrue(model.wordsUp(at: 5))
        XCTAssertEqual(model.press(at: 5, held: false, playing: true), .jump(to: 6.999))
        XCTAssertEqual(model.press(at: 1, held: false, playing: true), .jump(to: 2.999), "at a line's first moment")
    }

    func testSpaceWithNoWordsUpPlaysAndPausesAsBefore() {
        XCTAssertFalse(model.wordsUp(at: 3.5))
        XCTAssertEqual(model.press(at: 3.5, held: false, playing: true), .playPause)
        XCTAssertEqual(model.press(at: 3.5, held: false, playing: false), .playPause)
        // paused within a line (not at a hold): Space plays, as with the mode off
        XCTAssertEqual(model.press(at: 5, held: false, playing: false), .playPause)
        XCTAssertEqual(model.press(at: 12, held: false, playing: true), .playPause, "after the last hold")
    }

    func testScrubbingDuringAHold() {
        // a scrub drops the hold (the player's job) and the next hold is the first one ahead of the new place
        XCTAssertEqual(model.next(after: 0), 2.999)
        XCTAssertEqual(model.next(after: 3.5), 6.999, "a hold scrubbed past doesn't fire")
        XCTAssertEqual(model.next(after: 8.2), 9.999)
        XCTAssertNil(model.next(after: 9.999))
        XCTAssertNil(model.next(after: 20))
        // scrubbing back before a hold already passed holds there again
        XCTAssertEqual(model.next(after: 1.5), 2.999)
        XCTAssertTrue(model.isHold(6.999)); XCTAssertFalse(model.isHold(6.9))
        XCTAssertEqual(StepHolds.none.next(after: 0), nil)
        XCTAssertEqual(StepHolds.none.press(at: 1, held: false, playing: true), .playPause)
    }

    /// The player's stop at a hold is `PlayEndTimer` on a copy of the clock whose end is the hold.
    func testTheClockCopyThatStopsAtAHold() {
        let start = Date(timeIntervalSince1970: 1000)
        var clock = PlayClock(total: 30, at: 2, speed: 2)
        clock.play(at: start)
        var toHold = clock
        toHold.total = 6.999
        XCTAssertEqual(toHold.secondsToEnd(at: start)!, (6.999 - 2) / 2, accuracy: 1e-9)
        XCTAssertEqual(toHold.time(at: start.addingTimeInterval(10)), 6.999, "never past the hold")
        XCTAssertEqual(clock.time(at: start.addingTimeInterval(10)), 22, "the player's own clock is untouched")
    }

    // MARK: the mode off, unchanged

    /// Holds sit beside the warp. Every bundled length's timeline at every speed is the one the spans alone give, and
    /// every hold falls inside its scene.
    func testTheBundledPacksTimelinesAreUnchanged() throws {
        let packs = ReelLengthsTests.repo.appendingPathComponent("Resources/Packs")
        let names = try FileManager.default.contentsOfDirectory(atPath: packs.path).filter { $0.hasSuffix(".stagedreel") }.sorted()
        XCTAssertEqual(names.count, 2)   // Plan 9 and Street Scene (Ethan Frome left the bundle in P5)
        var lengths = 0
        for pack in names {
            for len in ["trailer", "summary", "abridged", "full"] {
                let path = packs.appendingPathComponent(pack).appendingPathComponent("reels/\(len).reel").path
                let r = try HouseReel(path: path)
                for i in 0..<r.sceneCount {
                    let c = r.wordClock(scene: i)
                    // the spans as RT1 built them: the lead as one item, then every balloon and caption, with no items given
                    let p = r.plans[i], lead = p.lead
                    let head: [(Double, Double)] = lead > 0 ? [(0, lead)] : []
                    let raw: [(Double, Double)] = head + p.balloons.map { ($0.t0 + lead, $0.t1 + lead) }
                        + p.captions.map { ($0.t0 + lead, $0.t1 + lead) }
                    let spansOnly = WordClock(length: r.duration(scene: i), spans: raw)
                    XCTAssertEqual(c.spans, spansOnly.spans, "\(pack) \(len) scene \(i + 1)")
                    for k in [0.75, 1.25] { XCTAssertEqual(c.shownLength(factor: k), spansOnly.shownLength(factor: k), accuracy: 1e-9) }
                    XCTAssertEqual(c.shownLength(factor: 1), r.duration(scene: i), "Standard: the reel as written")
                    for h in c.holds { XCTAssertTrue(h >= 0 && h < c.length, "\(pack) \(len) scene \(i + 1): hold \(h)") }
                    XCTAssertGreaterThanOrEqual(c.holds.count, c.spans.count, "at least one hold per span")
                }
                lengths += 1
            }
        }
        XCTAssertEqual(lengths, 8)
    }
}
