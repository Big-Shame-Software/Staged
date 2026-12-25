import XCTest
import CoreGraphics
import ImageIO
@testable import StageCore

/// A7 (D-0036): the seven public-domain productions as house reels (Tests/house/productions/, HouseStyle's export,
/// converted from each production's scenes.json), and the house stock's reel (St-B, D-0041). Every reel opens with no
/// problems and every scene draws. With HOUSE_FRAMES pointing at HouseStyle's export/staged/reference/frames, each
/// scene is also drawn at full size and compared with the frame compose.py drew; HOUSE_GOLDEN_OUT then gets
/// side-by-sides and frames-report.tsv.
final class HouseProductionTests: XCTestCase {
    static let dir = HouseGoldenTests.house.appendingPathComponent("productions")
    static let productions = ["bremen", "frankenstein", "snow-queen", "treasure-island", "turk-street", "war-of-the-worlds", "plan-9", "stock", "street-scene", "ethan-frome"]

    func testEveryProductionReelPlays() throws {
        var scenes = 0
        for p in Self.productions {
            let path = Self.dir.appendingPathComponent(p + ".reel").path
            let ids = try StageRunner.open(path)
            XCTAssertEqual(StageRunner.castProblems, [], p)
            XCTAssertFalse(ids.isEmpty, p)
            for i in ids.indices {
                let img = try XCTUnwrap(StageRunner.image(sceneIndex: i, t: 0.5), "\(p) \(ids[i])")
                XCTAssertGreaterThan(img.width, 100)
            }
            scenes += ids.count
        }
        XCTAssertEqual(scenes, 127)
    }

    func testEveryFrameAgainstHouseStyle() throws {
        guard let frames = ProcessInfo.processInfo.environment["HOUSE_FRAMES"].map({ URL(fileURLWithPath: $0) }) else {
            throw XCTSkip("HOUSE_FRAMES not set")
        }
        let out = ProcessInfo.processInfo.environment["HOUSE_GOLDEN_OUT"].map { URL(fileURLWithPath: $0) }
        if let out { try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true) }
        var report = "frame\tdiffering px\tpixels\tshare\n"
        for p in Self.productions {
            let reel = try HouseReel(path: Self.dir.appendingPathComponent(p + ".reel").path)
            for (i, id) in reel.sceneIDs.enumerated() {
                let ref = frames.appendingPathComponent(p).appendingPathComponent(id + ".png")
                guard let src = CGImageSourceCreateWithURL(ref as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                    XCTFail("\(p)/\(id): no reference frame"); continue
                }
                let f = try reel.houseFrame(scene: i, t: 0)
                let W = img.width, H = img.height
                XCTAssertEqual([W, H], [Int(f.size.width), Int(f.size.height)], "\(p)/\(id)")
                let ctx = HouseGoldenTests.bitmap(W, H)
                f.draw(in: ctx)
                let r = HouseGoldenTests.bitmap(W, H)
                r.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
                let (diff, _, mask) = HouseRigTests.compare(r, ctx, W, H)
                report += "\(p)/\(id)\t\(diff)\t\(W * H)\t\(String(format: "%.4f", Double(diff) / Double(W * H)))\n"
                if let out {
                    try HouseGoldenTests.writeSideBySide([r.makeImage()!, ctx.makeImage()!, mask.makeImage()!],
                                                         to: out.appendingPathComponent("frame--\(p)--\(id).png"))
                }
            }
        }
        if let out { try report.write(to: out.appendingPathComponent("frames-report.tsv"), atomically: true, encoding: .utf8) }
        print(report)
    }
}
