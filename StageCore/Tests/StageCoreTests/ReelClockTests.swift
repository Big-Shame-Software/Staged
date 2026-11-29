import XCTest
@testable import StageCore

final class ReelClockTests: XCTestCase {
    // three scenes of 4, 6 and 2 seconds: starts 0, 4, 10
    let tl = StageTimeline(durations: [4, 6, 2])

    func testClockIsSceneStartPlusLocalTime() {
        XCTAssertEqual(tl.reelClock(scene: 0, local: 0), 0)
        XCTAssertEqual(tl.reelClock(scene: 0, local: 3.5), 3.5)
        // across a cut: the first moment of scene 1 is at 4 on the reel clock
        XCTAssertEqual(tl.reelClock(scene: 1, local: 0), 4)
        XCTAssertEqual(tl.reelClock(scene: 1, local: 2), 6)
        // the last scene
        XCTAssertEqual(tl.reelClock(scene: 2, local: 1.5), 11.5)
    }

    func testClockAgreesWithTheTimelineAtFewTimes() {
        // a time on the reel maps to its scene and local time, and back to the same reel time
        for t in [0.0, 3.9, 4.0, 5.0, 9.99, 10.0, 11.5] {
            let i = tl.index(at: t)
            let local = tl.localTime(at: t)
            XCTAssertEqual(tl.reelClock(scene: i, local: local), t, accuracy: 1e-9, "at \(t)")
        }
    }
}
