import XCTest
@testable import StageCore

/// RT1 (D-0074): the reading speed. While words are on screen the scene's clock is warped by the factor, once over the
/// union of every card, balloon and caption; action with no words on screen keeps its own timing; Standard is untouched.
final class ReadingClockTests: XCTestCase {

    // MARK: the warp on its own

    func testTheSpeedsAndWhatTheyMultiply() {
        XCTAssertEqual(ReadingSpeed.slower.factor, 1.25)
        XCTAssertEqual(ReadingSpeed.standard.factor, 1)
        XCTAssertEqual(ReadingSpeed.faster.factor, 0.75)
        XCTAssertEqual(ReadingSpeed.allCases.map(\.title), ["Slower", "Standard", "Faster"])
    }

    func testSpansAreMergedClampedAndCleaned() {
        let c = WordClock(length: 10, spans: [(6, 8), (1, 3), (2, 4), (4, 5), (9, 12), (-2, 0.5), (7, 7), (.nan, 3), (5.5, .infinity)])
        // (1,3)+(2,4)+(4,5) touch and merge; (-2,0.5) is clamped; (9,12) is cut at the length; empty and non-finite are dropped
        XCTAssertEqual(c.spans, [0...0.5, 1...5, 6...8, 9...10])
        XCTAssertEqual(c.wordSeconds, 0.5 + 4 + 2 + 1, accuracy: 1e-12)
        XCTAssertEqual(WordClock(length: 5, spans: []).spans, [])
        // a scene of no length has no words to warp, at any speed
        let empty = WordClock(length: 0, spans: [(0, 2)])
        XCTAssertEqual(empty.spans, [])
        XCTAssertEqual(empty.shownLength(factor: 1.25), 0); XCTAssertEqual(empty.sceneTime(0.5, factor: 0.75), 0.5)
        XCTAssertEqual(WordClock(length: .nan, spans: [(0, 1)]).length, 0)
    }

    func testStandardIsTheIdentityExactly() {
        let c = WordClock(length: 10, spans: [(1, 3), (6, 8)])
        for t in stride(from: -1.0, through: 12, by: 0.37) {
            XCTAssertEqual(c.shown(t, factor: 1), t)          // exact: no arithmetic at all
            XCTAssertEqual(c.sceneTime(t, factor: 1), t)
        }
        XCTAssertEqual(c.shownLength(factor: 1), 10)
        // a factor that isn't a positive number is treated as Standard
        XCTAssertEqual(c.shown(4, factor: 0), 4); XCTAssertEqual(c.sceneTime(4, factor: .nan), 4)
    }

    func testOnlyWordTimeIsStretched() {
        let c = WordClock(length: 10, spans: [(1, 3), (6, 8)])   // 4 s of words, 6 s without
        for k in [1.25, 0.75] {
            XCTAssertEqual(c.shownLength(factor: k), 6 + 4 * k, accuracy: 1e-12)
            // no words from 3 to 6: three seconds on the scene's clock are three on the player's
            XCTAssertEqual(c.shown(6, factor: k) - c.shown(3, factor: k), 3, accuracy: 1e-12)
            // words from 6 to 8: two seconds become 2k
            XCTAssertEqual(c.shown(8, factor: k) - c.shown(6, factor: k), 2 * k, accuracy: 1e-12)
            // before the first word, nothing moves
            XCTAssertEqual(c.shown(0.5, factor: k), 0.5)
        }
    }

    func testTheWarpRoundTrips() {
        let c = WordClock(length: 10, spans: [(0, 1.5), (2, 3), (3.5, 7), (9, 10)])
        for k in [1.25, 0.75] {
            var last = -Double.infinity
            for t in stride(from: 0.0, through: 11, by: 0.05) {
                let s = c.shown(t, factor: k)
                XCTAssertGreaterThan(s, last, "the warp keeps time moving forward")
                last = s
                XCTAssertEqual(c.sceneTime(s, factor: k), t, accuracy: 1e-9, "scene \(t) at \(k)")
            }
            for s in stride(from: 0.0, through: c.shownLength(factor: k) + 1, by: 0.05) {
                XCTAssertEqual(c.shown(c.sceneTime(s, factor: k), factor: k), s, accuracy: 1e-9, "shown \(s) at \(k)")
            }
        }
    }

    // MARK: a house reel

    /// `rt1-words-over-action.reel` (Tests/house/reels): one scene, made for this. A card, then Tai walks with no words
    /// up (0 to 4 on the scene's own clock), then says a line for 3 s (4 to 7) while Hook walks under it (4 to 7), a
    /// sound caption from 5 to 8 overlaps the balloon, and Tai stands to 10 with no words. The deck plays it too.
    func rtReel() throws -> String { HouseTextTests.reels.appendingPathComponent("rt1-words-over-action.reel").path }

    func testTheSceneWarpsOnceOverTheUnionOfItsWords() throws {
        let r = try HouseReel(path: try rtReel())
        XCTAssertTrue(r.problems.isEmpty, "\(r.problems)")
        let L = r.lead(scene: 0)
        XCTAssertGreaterThanOrEqual(L, 4, "the card")
        XCTAssertEqual(r.duration(scene: 0), L + 10, accuracy: 1e-9)
        let c = r.wordClock(scene: 0)
        // the card, then the balloon (4 to 7) and the caption (5 to 8) as one span
        XCTAssertEqual(c.spans.count, 2)
        XCTAssertEqual(c.spans[0].lowerBound, 0); XCTAssertEqual(c.spans[0].upperBound, L, accuracy: 1e-9)
        XCTAssertEqual(c.spans[1].lowerBound, L + 4, accuracy: 1e-9); XCTAssertEqual(c.spans[1].upperBound, L + 8, accuracy: 1e-9)
        for k in [1.25, 0.75] {
            // the card and the overlapping balloon and caption: (L + 4) k, warped once (not 3k + 3k for the two)
            XCTAssertEqual(c.shownLength(factor: k), (L + 10) + (k - 1) * (L + 4), accuracy: 1e-9)
            XCTAssertEqual(c.shown(L + 8, factor: k) - c.shown(L + 4, factor: k), 4 * k, accuracy: 1e-9)
        }
    }

    func testActionKeepsItsTimingWhereNoWordsAreUp() throws {
        let r = try HouseReel(path: try rtReel())
        let L = r.lead(scene: 0), c = r.wordClock(scene: 0)
        let tai = try XCTUnwrap(r.plans[0].actors.first { $0.name == "tai" })
        let walk = try XCTUnwrap(tai.segs.first { $0.walk })
        XCTAssertEqual(walk.t0, 0, accuracy: 1e-9); XCTAssertEqual(walk.t1, 4, accuracy: 1e-9)
        let hook = try XCTUnwrap(r.plans[0].actors.first { $0.name == "hook" })
        let under = try XCTUnwrap(hook.segs.first { $0.walk })
        XCTAssertEqual(under.t0, 4, accuracy: 1e-9); XCTAssertEqual(under.t1, 7, accuracy: 1e-9)
        for speed in ReadingSpeed.allCases {
            let k = speed.factor
            // Tai's walk has no words on screen: 4 s at every speed
            XCTAssertEqual(c.shown(L + walk.t1, factor: k) - c.shown(L + walk.t0, factor: k), 4, accuracy: 1e-9, "\(speed)")
            // Hook's walk is under the balloon: it stretches with the words
            XCTAssertEqual(c.shown(L + under.t1, factor: k) - c.shown(L + under.t0, factor: k), 3 * k, accuracy: 1e-9, "\(speed)")
        }
    }

    func testThePlayersTimelineAndTheScrubRoundTrip() throws {
        let path = try rtReel()
        _ = try StageRunner.open(path)
        defer { _ = try? StageRunner.open(HouseTextTests.textPath) }
        let standard = StageRunner.timeline(speed: .standard), plain = StageRunner.timeline()
        XCTAssertEqual(standard.durations, plain.durations, "Standard is the timeline the player has always had")
        for speed in [ReadingSpeed.slower, .faster] {
            let tl = StageRunner.timeline(speed: speed)
            XCTAssertEqual(tl.total, max(1, StageRunner.wordClock(sceneIndex: 0).shownLength(factor: speed.factor)), accuracy: 1e-9,
                           "the scrub bar's length is the reel's length at the speed")
            // every point of the scrub bar maps to a scene time and back
            for s in stride(from: 0.0, through: tl.total, by: 0.1) {
                let i = tl.index(at: s), local = tl.localTime(at: s)
                let scene = StageRunner.sceneTime(sceneIndex: i, shown: local, speed: speed)
                XCTAssertEqual(StageRunner.shownTime(sceneIndex: i, sceneTime: scene, speed: speed), local, accuracy: 1e-9)
            }
            // changing the speed keeps the moment: the same scene time, at the other speed's reel time
            for s in stride(from: 0.0, through: standard.total, by: 0.25) {
                let moved = StageRunner.reelTime(s, from: .standard, to: speed)
                let i = tl.index(at: moved)
                XCTAssertEqual(StageRunner.sceneTime(sceneIndex: i, shown: tl.localTime(at: moved), speed: speed), s, accuracy: 1e-9)
                XCTAssertEqual(StageRunner.reelTime(moved, from: speed, to: .standard), s, accuracy: 1e-9)
            }
        }
        XCTAssertEqual(StageRunner.reelTime(3.7, from: .standard, to: .standard), 3.7)
    }

    func testABundledPackAtEachSpeed() throws {
        let pack = HouseGoldenTests.house.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Packs/Street Scene.stagedreel/reels/trailer.reel")
        let r = try HouseReel(path: pack.path)
        _ = try StageRunner.open(pack.path)
        defer { _ = try? StageRunner.open(HouseTextTests.textPath) }
        let standard = StageRunner.timeline(speed: .standard)
        XCTAssertEqual(standard.total, StageRunner.timeline().total, "Standard: the length as before")
        let words = (0..<r.sceneCount).map { r.wordClock(scene: $0).wordSeconds }.reduce(0, +)
        XCTAssertGreaterThan(words / standard.total, 0.9, "Street Scene's trailer is nearly all words")
        for speed in [ReadingSpeed.slower, .faster] {
            let tl = StageRunner.timeline(speed: speed)
            let want = (0..<r.sceneCount).map { max(1, r.duration(scene: $0) + (speed.factor - 1) * r.wordClock(scene: $0).wordSeconds) }
            XCTAssertEqual(tl.durations.count, want.count)
            for (a, b) in zip(tl.durations, want) { XCTAssertEqual(a, b, accuracy: 1e-9) }
        }
    }

    func testAReelWithoutWordsIsNeverWarped() throws {
        let cabin = HouseGoldenTests.house.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/the-cabin-on-the-cliff.reel")
        _ = try StageRunner.open(cabin.path)
        defer { _ = try? StageRunner.open(HouseTextTests.textPath) }
        for speed in ReadingSpeed.allCases {
            XCTAssertEqual(StageRunner.timeline(speed: speed).durations, StageRunner.timeline().durations, "\(speed)")
        }
    }
}
