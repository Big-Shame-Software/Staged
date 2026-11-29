import XCTest
import Foundation
@testable import StageCore

// A badly formed reel must be refused or reported. It must never crash the app or stall it.
final class BadReelTests: XCTestCase {
    func place(_ kind: String, _ features: [String]) -> [String: Any] {
        ["name": "yard", "interior": false, "kind": kind, "material": "log", "ground": "grass",
         "weather": "clear", "time": "night", "features": features]
    }

    func writeReel(places: [String: Any], scene extra: [String: Any] = [:]) throws -> String {
        var scene: [String: Any] = ["id": "s1", "place": "yard", "actors": [String: Any](), "start": [String: Any](), "actions": [Any]()]
        scene.merge(extra) { _, new in new }
        let obj: [String: Any] = ["format": "staging/1", "title": "Test", "credit": "A test", "places": places, "scenes": [scene]]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".reel")
        try JSONSerialization.data(withJSONObject: obj).write(to: url)
        return url.path
    }

    func testAPlaceThatIsNotABlockIsRefused() throws {
        for bad: Any in ["oops", 1, true, NSNull()] {
            let path = try writeReel(places: ["yard": place("pass", []), "bad": bad])
            XCTAssertThrowsError(try StageRunner.open(path)) { error in
                XCTAssertEqual((error as? StageRunnerError)?.message, "place bad is not a block of fields")
            }
        }
    }

    func testAnOversizedNumberInAPlaceIsRefused() throws {
        let path = try writeReel(places: ["yard": place("pass", [])])
        let text = try String(contentsOfFile: path, encoding: .utf8).replacingOccurrences(of: "\"material\"", with: "\"x\":1e400,\"material\"")
        try text.write(toFile: path, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try StageRunner.open(path))
    }

    func testRepeatedFeaturesAreDrawnOnce() {
        let spec = PlaceSpec(name: "room", interior: true, kind: "hall", material: "plank", ground: "plank", weather: "clear",
                             time: "night", features: Array(repeating: "window", count: 50_000) + ["stool", "stool", "stool"])
        XCTAssertEqual(StageKit.resolve(spec).features, ["window", "stool", "stool"])
    }

    func testAShortPivotIsReportedAndTheSceneStillDraws() throws {
        for pivot: [Double] in [[], [1]] {
            let path = try writeReel(places: ["yard": place("pass", [])],
                                     scene: ["gags": [["gag": "tilt", "target": "cabin", "pivot": pivot]]])
            _ = try StageRunner.open(path)
            XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("pivot needs two numbers") })
            XCTAssertNotNil(StageRunner.image(sceneIndex: 0, t: 1))
        }
    }

    func testAnEnormousFlockIsLimited() {
        let extras = StagePlay.parseExtras([["kind": "birds", "count": 1_000_000_000_000_000_000, "every": 1e-300]], scene: "s1")
        XCTAssertEqual(extras.first?.count, StagePlay.maxBirds)
        XCTAssertEqual(extras.first?.every, StagePlay.minBirdInterval)
    }

    func testEnormousTimesAndListsNeitherCrashNorStall() throws {
        let actions: [[String: Any]] = [
            ["actor": "a", "verb": "build", "what": "house", "at": "plot", "seconds": 1e308,
             "parts": Array(repeating: "walls", count: 50_000) + ["chimney"]],
            ["actor": "a", "verb": "stand", "to": "plot", "seconds": 1e308],
            ["actor": "a", "verb": "stand", "to": "plot", "seconds": -5]]
        let birds = Array(repeating: ["kind": "birds", "count": 40, "every": 1] as [String: Any], count: 1000)
        let path = try writeReel(places: ["yard": place("pass", ["plot"])],
                                 scene: ["actors": ["a": "partner"], "actions": actions,
                                         "extras": birds + [["kind": "smoke", "from": "chimney"], ["kind": "smoke", "from": "chimney"]]])
        _ = try StageRunner.open(path)
        XCTAssertEqual(StageRunner.duration(sceneIndex: 0), 2 * StagePlay.maxActionSeconds)
        let end = StageRunner.duration(sceneIndex: 0)
        XCTAssertNotNil(StageRunner.image(sceneIndex: 0, t: end / 2, clock: end / 2))
        let loaded = try StagePlay.load(path).scenes[0]
        XCTAssertEqual(loaded.actions[0].parts, ["walls", "chimney"])
        XCTAssertEqual(loaded.extras.filter { $0.kind == "birds" }.reduce(0) { $0 + $1.count }, StagePlay.maxBirds)
        XCTAssertEqual(loaded.extras.filter { $0.kind == "smoke" }.count, 1)
    }

    func testAPlotOutsideAPassOrClaimIsReported() throws {
        for kind in ["cabin", "hall"] {
            _ = try StageRunner.open(try writeReel(places: ["yard": place(kind, ["plot"])]))
            XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("plot is not used") }, kind)
        }
        for kind in ["pass", "claim"] {
            _ = try StageRunner.open(try writeReel(places: ["yard": place(kind, ["plot"])]))
            XCTAssertFalse(StageRunner.castProblems.contains { $0.contains("plot") }, kind)
        }
    }
}
