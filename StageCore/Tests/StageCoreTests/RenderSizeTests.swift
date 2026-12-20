import XCTest
import CoreGraphics
@testable import StageCore

/// X1s (D-0039): a house reel's still at a given width and scene time, the way `StageRender --width W --t S` draws it.
/// At the frame's own size and t 0 it is the frame HouseStyle's reference frames are compared with
/// (`testEveryFrameAgainstHouseStyle`), within D-0029's limit. Without a width, nothing changes.
final class RenderSizeTests: XCTestCase {
    let plan9 = HouseProductionTests.dir.appendingPathComponent("plan-9.reel").path
    let nightSky = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/reels/night-sky.reel").path

    func bytes(_ img: CGImage?) -> Data? { img?.dataProvider?.data as Data? }

    func testHouseStillAtFrameSizeAndTimeZeroIsTheFrame() throws {
        let ids = try StageRunner.open(plan9)
        let reel = try HouseReel(path: plan9)
        for i in [0, ids.count - 1] {
            let f = try reel.houseFrame(scene: i, t: 0)
            let W = Int(f.size.width), H = Int(f.size.height)
            XCTAssertEqual(W, 3600, ids[i])   // the reference frames' width
            let img = try XCTUnwrap(StageRunner.image(sceneIndex: i, t: 0, width: f.size.width), ids[i])
            XCTAssertEqual([img.width, img.height], [W, H], ids[i])
            let ours = HouseGoldenTests.bitmap(W, H)
            ours.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
            let frame = HouseGoldenTests.bitmap(W, H)
            f.draw(in: frame)
            let (diff, _, _) = HouseRigTests.compare(frame, ours, W, H)
            XCTAssertLessThanOrEqual(Double(diff) / Double(W * H), HouseSceneTests.tolerance, ids[i])
        }
    }

    func testWidthAndTimeReachTheStill() throws {
        // Plan 9's scenes stand still (motion is chunk M1), so the time is shown on the test reel `use`, where someone walks
        let path = HouseReelTests.path("use")
        _ = try StageRunner.open(path)
        let reel = try HouseReel(path: path)
        let at0 = bytes(StageRunner.image(sceneIndex: 0, t: 0, width: 640))
        XCTAssertNotNil(at0)
        XCTAssertNotEqual(at0, bytes(StageRunner.image(sceneIndex: 0, t: 3, width: 640)))
        XCTAssertEqual(at0, bytes(reel.image(scene: 0, t: 0, width: 640)))
        XCTAssertEqual(StageRunner.image(sceneIndex: 0, t: 0, width: 640)?.width, 640)
    }

    func testDefaultsUnchanged() throws {
        _ = try StageRunner.open(plan9)
        let plain = try XCTUnwrap(StageRunner.image(sceneIndex: 0, t: 1.5))
        XCTAssertEqual(plain.width, 1280)
        XCTAssertEqual(bytes(plain), bytes(StageRunner.image(sceneIndex: 0, t: 1.5, width: nil)))
        XCTAssertEqual(bytes(plain), bytes(StageRunner.image(sceneIndex: 0, t: 1.5, width: 1280)))
        // a staging/1 reel has no width to set: it is ignored
        _ = try StageRunner.open(nightSky)
        XCTAssertEqual(bytes(StageRunner.image(sceneIndex: 0, t: 1, clock: 1)),
                       bytes(StageRunner.image(sceneIndex: 0, t: 1, clock: 1, width: 3600)))
    }
}
