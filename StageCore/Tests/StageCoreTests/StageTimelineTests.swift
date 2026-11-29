import XCTest
@testable import StageCore

final class StageTimelineTests: XCTestCase {
    // three scenes of 4, 6 and 2 seconds: starts 0, 4, 10; total 12
    let tl = StageTimeline(durations: [4, 6, 2])

    func testStartsAndTotal() {
        XCTAssertEqual(tl.starts, [0, 4, 10])
        XCTAssertEqual(tl.total, 12)
        XCTAssertEqual(tl.count, 3)
    }

    func testSceneAtTime() {
        XCTAssertEqual(tl.index(at: 0), 0)
        XCTAssertEqual(tl.index(at: 3.9), 0)
        XCTAssertEqual(tl.index(at: 4), 1)      // a boundary belongs to the scene that starts there
        XCTAssertEqual(tl.index(at: 9.99), 1)
        XCTAssertEqual(tl.index(at: 10), 2)
        XCTAssertEqual(tl.index(at: 11.5), 2)
    }

    func testLocalTimeIntoScene() {
        XCTAssertEqual(tl.localTime(at: 0), 0)
        XCTAssertEqual(tl.localTime(at: 5), 1)
        XCTAssertEqual(tl.localTime(at: 10), 0)
        XCTAssertEqual(tl.localTime(at: -3), 0)     // before the film: clamped
    }

    func testNextAndPreviousBoundaries() {
        XCTAssertEqual(tl.nextBoundary(after: 0), 4)
        XCTAssertEqual(tl.nextBoundary(after: 4), 10)
        XCTAssertEqual(tl.nextBoundary(after: 10), 12)      // the end of the last scene
        XCTAssertEqual(tl.previousBoundary(before: 5), 4)
        XCTAssertEqual(tl.previousBoundary(before: 4), 0)   // exactly on a boundary: the one before
        XCTAssertEqual(tl.previousBoundary(before: 0.5), 0)
    }

    func testSpeedScalesTheClock() {
        XCTAssertEqual(tl.advance(from: 0, by: 1, speed: 1), 1)
        XCTAssertEqual(tl.advance(from: 0, by: 1, speed: 0.5), 0.5)
        XCTAssertEqual(tl.advance(from: 0, by: 1, speed: 2), 2)
        XCTAssertEqual(tl.advance(from: 0, by: 1, speed: 4), 4)
    }

    func testClockStopsAtTheEnd() {
        XCTAssertEqual(tl.advance(from: 11, by: 5, speed: 1), 12)
        XCTAssertEqual(tl.advance(from: 0, by: -3, speed: 1), 0)
    }

    func testSceneStartClampsToTheFilm() {
        XCTAssertEqual(tl.start(of: 1), 4)
        XCTAssertEqual(tl.start(of: 9), 12)
    }

    func testEmptyFilm() {
        let empty = StageTimeline(durations: [])
        XCTAssertEqual(empty.total, 0)
        XCTAssertEqual(empty.index(at: 5), 0)
        XCTAssertEqual(empty.localTime(at: 5), 0)
    }
}
