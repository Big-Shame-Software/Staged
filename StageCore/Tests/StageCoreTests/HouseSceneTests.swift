import XCTest
import CoreGraphics
import ImageIO
@testable import StageCore

/// Golden test for house scenes (D-0034): ten frames of public-domain productions (Tests/house/scenes/, made by
/// scripts/house-scene-refs.py) composed by HouseScene and compared with the frames HouseStyle's compose.py drew. A
/// pixel differs when a channel is off by more than 24 (D-0029); a frame passes when at most `tolerance` of all its
/// pixels differ. Set HOUSE_GOLDEN_OUT to get side-by-sides and scene-report.tsv.
final class HouseSceneTests: XCTestCase {
    static let dir = HouseGoldenTests.house.appendingPathComponent("scenes")
    static let tolerance = 0.005

    func testEveryFrameMatchesHouseStyle() throws {
        let index = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.dir.appendingPathComponent("scenes.json"))) as! [String: Any]
        let names = index["scenes"] as! [String]
        XCTAssertEqual(names.count, 10)
        let out = ProcessInfo.processInfo.environment["HOUSE_GOLDEN_OUT"].map { URL(fileURLWithPath: $0) }
        if let out { try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true) }
        var cache: [String: HouseRecipe] = [:]
        func drawing(_ key: String) throws -> HouseRecipe {
            if let r = cache[key] { return r }
            let r = try HouseRigTests.recipe(key); cache[key] = r; return r
        }
        var report = "scene\tdiffering px\tpixels\tshare\n"
        for name in names {
            let json = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.dir.appendingPathComponent(name + ".json"))) as! [String: Any]
            let scene = try HouseScene(json: json)
            let frame = try scene.render(drawing)
            let src = try XCTUnwrap(CGImageSourceCreateWithURL(Self.dir.appendingPathComponent(name + ".png") as CFURL, nil))
            let img = try XCTUnwrap(CGImageSourceCreateImageAtIndex(src, 0, nil))
            XCTAssertEqual([img.width, img.height], [Int(frame.size.width), Int(frame.size.height)], name)
            let W = img.width, H = img.height
            let ctx = HouseGoldenTests.bitmap(W, H)
            frame.draw(in: ctx)
            let ref = HouseGoldenTests.bitmap(W, H)
            ref.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
            let (diff, _, mask) = HouseRigTests.compare(ref, ctx, W, H)
            let share = Double(diff) / Double(W * H)
            report += "\(name)\t\(diff)\t\(W * H)\t\(String(format: "%.4f", share))\n"
            XCTAssertLessThanOrEqual(share, Self.tolerance, "\(name): \(diff) of \(W * H) pixels differ")
            if let out {
                try HouseGoldenTests.writeSideBySide([ref.makeImage()!, ctx.makeImage()!, mask.makeImage()!],
                                                     to: out.appendingPathComponent("scene--\(name).png"))
            }
        }
        if let out { try report.write(to: out.appendingPathComponent("scene-report.tsv"), atomically: true, encoding: .utf8) }
        print(report)
    }

    func testPythonRandomAndCRC() {
        // values from CPython: zlib.crc32(b"street") and random.Random(12345).random(), .uniform(70, 120)
        XCTAssertEqual(crc32(Array("street".utf8)), 0xf0eed3d8)
        var r = PyRandom(seed: 12345)
        XCTAssertEqual(r.random(), 0.41661987254534116, accuracy: 1e-15)
        XCTAssertEqual(r.uniform(70, 120), 70 + 50 * 0.010169169457068392, accuracy: 1e-12)
    }

    func testPythonChoiceAndModulo() {
        var r = PyRandom(seed: 777)                  // CPython: [random.Random(777)._randbelow(3) for _ in range(12)]
        XCTAssertEqual((0..<12).map { _ in r.below(3) }, [0, 1, 1, 1, 2, 1, 1, 2, 0, 1, 2, 2])
        XCTAssertEqual(pmod(-7, 50), 43)
        XCTAssertEqual(pmod(-1300 * 37, 50), 0)
    }

    /// Scenes from outside the app are refused, never trapped on.
    func testHostileScenesAreRefused() throws {
        let base: [String: Any] = ["id": "x", "time": "day", "items": [["use": "bremen/animals/cat", "x": 100, "y": 1700]]]
        func scene(_ change: (inout [String: Any]) -> Void) -> [String: Any] {
            var sc = base; change(&sc); return ["format": "house-scene/1", "scene": sc]
        }
        func drawing(_ k: String) throws -> HouseRecipe { try HouseRigTests.recipe(k) }
        func refused(_ j: [String: Any], _ why: String) {
            XCTAssertThrowsError(try HouseScene(json: j).render(drawing), why)
        }
        XCTAssertNoThrow(try HouseScene(json: scene { _ in }).render(drawing))
        refused(scene { $0["camera"] = ["x": 1e300, "y": 0, "w": 100] }, "huge camera")
        refused(scene { $0["camera"] = ["x": 0, "y": 0, "w": 0.001] }, "tiny camera")
        refused(scene { $0["camera"] = ["fit": [Int]()] }, "empty fit")
        refused(scene { $0["camera"] = ["fit": [7]] }, "fit out of range")
        refused(scene { $0["items"] = [["use": "bremen/animals/cat", "x": 100, "y": 1e300]] }, "huge y")
        refused(scene { $0["items"] = [["use": "bremen/animals/cat", "x": 100, "y": 1700, "scale": 0]] }, "scale 0")
        refused(scene { $0["items"] = [["use": "bremen/animals/cat", "x": 100, "y": 1700, "scale": -2]] }, "negative scale")
        refused(scene { $0["items"] = [["use": "bremen/animals/cat", "x": 100, "y": -90000, "scale": 100]] }, "too tall")
        refused(scene { $0["items"] = [["use": "bremen/animals/cat", "x": 100]] }, "no y")
        refused(scene { $0["items"] = [["id": "a", "use": "bremen/animals/cat", "x": 100, "on": "b"],
                                       ["id": "b", "use": "bremen/animals/cat", "x": 300, "on": "a"]] }, "on cycle")
        refused(scene { $0["items"] = [["use": "bremen/animals/cat", "x": 100, "y": 1700],
                                       ["use": "bremen/animals/cat", "x": 300, "on": "nobody"]] }, "on a missing id")
        refused(scene { $0["rain"] = ["density": 1e12] }, "rain density")
        refused(scene { $0["time"] = "noon" }, "unknown time")
        // these draw, bounded: a huge road edge or water band is no number, a big brace phase is ignored
        XCTAssertNoThrow(try HouseScene(json: scene { $0["env"] = ["road": ["y0": 1e300, "y1": 2e300], "water": [1e300, 2e300]] }).render(drawing))
        XCTAssertNoThrow(try HouseScene(json: scene { $0["frame"] = "room"; $0["room"] = ["wall": "stone", "brace_phase": 1e300] }).render(drawing))
        // an empty rain table is no rain, as in compose.py
        XCTAssertNil(try HouseScene(json: scene { $0["rain"] = [String: Any]() }).rain)
    }
}
