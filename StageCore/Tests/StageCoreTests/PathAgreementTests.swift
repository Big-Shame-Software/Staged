import XCTest
import Foundation
@testable import StageCore

final class PathAgreementTests: XCTestCase {
    // the night test reel, found from this file: Staged/Tests/reels
    let reel = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/reels/night-sky.reel").path

    func bytes(_ img: CGImage?) -> Data? { img?.dataProvider?.data as Data? }

    func testAppPathAndStageRenderPathDrawTheSameMoon() throws {
        _ = try StageRunner.open(reel)
        let tl = StageRunner.timeline()
        for c in [0.0, 10.0, 35.0, 59.0] {
            // the app's path: the scene playing at c, its local time, and c as the reel clock
            let i = tl.index(at: c)
            let local = tl.localTime(at: c)
            let app = StageRunner.image(sceneIndex: i, t: local, clock: c)
            // the shared path the app's frame uses now
            let shared = StageRunner.frame(atReelTime: c).image
            // StageRender's still path: the scene at its local time, with the clock from the reel
            let render = StageRunner.image(sceneIndex: i, t: local, clock: StageRunner.reelTime(sceneIndex: i, localT: local))
            XCTAssertNotNil(bytes(app))
            XCTAssertEqual(bytes(app), bytes(shared), "at \(c): app and shared path differ")
            XCTAssertEqual(bytes(app), bytes(render), "at \(c): app and StageRender differ")
        }
    }

    func testTheMoonMovesAcrossACutWithTheClock() throws {
        _ = try StageRunner.open(reel)
        let tl = StageRunner.timeline()
        // the moon's place is the same whichever scene draws it: the position depends only on the reel clock
        let s = StageSky(object: "moon", shape: "crescent", from: "low-left", to: "low-right", over: nil)
        let total = tl.total
        let before = StageSkyBlock.position(s, clock: tl.starts[1] - 0.5, reelTotal: total)!
        let after = StageSkyBlock.position(s, clock: tl.starts[1] + 0.5, reelTotal: total)!
        XCTAssertGreaterThan(after.x, before.x)
    }
}
