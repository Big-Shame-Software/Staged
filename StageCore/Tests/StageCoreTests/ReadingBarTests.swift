import XCTest
@testable import StageCore

/// ST1 (D-0095): the reading bar that takes the scrub bar's place while stepping through the words. The count, Last
/// Words (⇧Space) and its edges, the hint, and no bar with the mode off.
final class ReadingBarTests: XCTestCase {
    /// Three lines: 1–3, 4–7 and 8–10, each holding on its last moment.
    let model = StepHolds(times: [2.999, 6.999, 9.999], items: [1...2.999, 4...6.999, 8...9.999])

    // MARK: the count

    func testTheCountIsTheWordsHeldOrTheNextToCome() {
        XCTAssertEqual(model.count, 3)
        XCTAssertEqual(model.position(at: 0), 0, "before any words: the first to come")
        XCTAssertEqual(model.position(at: 2.999), 0, "held at the first words")
        XCTAssertEqual(model.position(at: 3.5), 1, "between: the next to come")
        XCTAssertEqual(model.position(at: 6.999), 1)
        XCTAssertEqual(model.position(at: 9.999), 2, "held at the last words")
        XCTAssertEqual(model.position(at: 12), 2, "after the last words, still the last")
        XCTAssertNil(StepHolds.none.position(at: 1))
    }

    // MARK: Last Words (⇧Space)

    func testBackPlaysThePreviousWordsFromTheirStart() {
        XCTAssertEqual(model.back(at: 6.999), 1, "held at the second words: the first again")
        XCTAssertEqual(model.back(at: 9.999), 4, "held at the last: the second again")
        XCTAssertEqual(model.back(at: 5), 1, "the second line still up: the first again")
        XCTAssertEqual(model.back(at: 7.5), 4, "nothing written, the third to come: the second, the last seen")
        XCTAssertEqual(model.back(at: 12), 8, "after the last words: the last again")
    }

    func testPlayingOnFromBackHoldsAtThoseWordsEnd() {
        // from anywhere, back never goes later, and the next hold from it is the end of the words it went back to
        for t in stride(from: 1.0, through: 12, by: 0.25) {
            guard let s = model.back(at: t) else { XCTFail("no way back at \(t)"); continue }
            XCTAssertLessThanOrEqual(s, t)
            let next = model.next(after: s)!
            XCTAssertTrue(model.times.contains(next))
            XCTAssertLessThanOrEqual(next, max(t, model.times[0]) + StepHolds.tolerance, "at \(t)")
        }
    }

    func testBackAtTheReelsFirstWords() {
        XCTAssertEqual(model.back(at: 2.999), 1, "held at the first words: they play again from their start")
        XCTAssertEqual(model.back(at: 1.5), 1, "the first line up: from its start")
        XCTAssertNil(model.back(at: 0.5), "before any words: nowhere to go back to")
        XCTAssertNil(StepHolds.none.back(at: 3))
    }

    func testWordsEndingTogetherStartAtTheEarliest() {
        // two items ending 0.03 s apart are one hold (D-0075): back goes to the earlier start of the two
        let h = StepHolds(times: [2.999, 6.999], items: [1...2.999, 4...6.999, 5...7.029])
        XCTAssertEqual(h.start(ofWords: 1), 4)
        // an item that started before the previous hold: never before that hold, so the next stop is still its end
        let o = StepHolds(times: [2.999, 6.999], items: [1...2.999, 2...6.999])
        XCTAssertEqual(o.start(ofWords: 1), 2.999)
        XCTAssertEqual(o.next(after: o.start(ofWords: 1)), 6.999)
        // words with no item of their own: from the hold before them
        XCTAssertEqual(StepHolds(times: [2, 5], items: []).start(ofWords: 1), 2)
    }

    func testBackCrossesIntoThePreviousScene() throws {
        let pack = ReelLengthsTests.bundledPlan9.appendingPathComponent("reels/trailer.reel").path
        _ = try StageRunner.open(pack)
        let tl = StageRunner.timeline(speed: .standard), h = StageRunner.stepHolds(speed: .standard)
        // the first words of the first scene that has words after one that also has them
        var found = false
        for i in 1..<tl.count {
            let mine = h.times.filter { $0 >= tl.start(of: i) && $0 < tl.start(of: i) + tl.durations[i] }
            guard let first = mine.first, let k = h.times.firstIndex(of: first), k > 0 else { continue }
            let s = try XCTUnwrap(h.back(at: first))
            XCTAssertLessThan(tl.index(at: s), i, "back from scene \(i + 1)'s first words goes into an earlier scene")
            XCTAssertEqual(h.next(after: s), h.times[k - 1])
            found = true
            break
        }
        XCTAssertTrue(found, "Plan 9's trailer has words in more than one scene")
    }

    // MARK: the bar

    func bar(_ t: Double, held: Bool = false, playing: Bool = false, on: Bool = true, holds: StepHolds? = nil) -> ReadingBar? {
        ReadingBar.state(stepThrough: on, holds: holds ?? model, at: t, held: held, playing: playing, total: 12)
    }

    func testNoBarWithTheModeOff() {
        XCTAssertNil(bar(6.999, held: true, on: false), "the scrub bar shows instead")
        XCTAssertNotNil(bar(6.999, held: true))
    }

    func testTheBarAtAHold() {
        XCTAssertEqual(bar(6.999, held: true), ReadingBar(count: "Words 2 of 3", hint: "Space for the next", canGoBack: true))
        XCTAssertEqual(bar(9.999, held: true), ReadingBar(count: "Words 3 of 3", hint: "Space plays to the end", canGoBack: true))
        XCTAssertEqual(bar(2.999, held: true), ReadingBar(count: "Words 1 of 3", hint: "Space for the next", canGoBack: true))
    }

    func testTheBarPlayingPausedAndAtTheEnd() {
        XCTAssertEqual(bar(5, playing: true), ReadingBar(count: "Words 2 of 3", hint: "", canGoBack: true))
        XCTAssertEqual(bar(0), ReadingBar(count: "Words 1 of 3", hint: "Space to play", canGoBack: false))
        XCTAssertEqual(bar(12), ReadingBar(count: "Words 3 of 3", hint: "The end", canGoBack: true))
        XCTAssertEqual(bar(3, holds: StepHolds.none), ReadingBar(count: "No words in this reel", hint: "Space to play", canGoBack: false))
        XCTAssertEqual(bar(3, playing: true, holds: StepHolds.none)?.hint, "")
    }
}
