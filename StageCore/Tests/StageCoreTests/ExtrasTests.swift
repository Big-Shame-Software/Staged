import XCTest
import CoreGraphics
import Foundation
@testable import StageCore

final class ExtrasTests: XCTestCase {
    let place: [String: Any] = ["name": "field", "interior": false, "kind": "pass", "material": "plank", "ground": "grass",
                                "weather": "clear", "time": "day", "features": ["peaks", "plot"]]

    func writeReel(format: String = "staging/1", scenes: [[String: Any]], place p: [String: Any]? = nil) throws -> String {
        let obj: [String: Any] = ["format": format, "title": "Test", "credit": "A test",
                                  "places": ["field": p ?? place], "scenes": scenes]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".reel")
        try JSONSerialization.data(withJSONObject: obj).write(to: url)
        return url.path
    }

    func scene(_ id: String, extras: [[String: Any]] = [], actions: [[String: Any]] = [], actors: [String: Any] = [:]) -> [String: Any] {
        ["id": id, "place": "field", "actors": actors, "start": [:], "actions": actions, "extras": extras]
    }

    func bytes(_ img: CGImage?) -> Data? { img?.dataProvider?.data as Data? }

    // gap 1: --check reports the extras it cannot draw

    func testAnUnknownExtraIsAProblem() throws {
        _ = try StageRunner.open(try writeReel(scenes: [scene("s1", extras: [["kind": "bats", "count": 2, "every": 10]])]))
        XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("bats") }, "\(StageRunner.castProblems)")
    }

    func testATypoExtraIsReadAndLogged() throws {
        _ = try StageRunner.open(try writeReel(scenes: [scene("s1", extras: [["kind": "brids", "count": 3, "every": 40]])]))
        XCTAssertTrue(StageRunner.fallbackLog.contains { $0.contains("brids") && $0.contains("birds") })
        XCTAssertTrue(StageRunner.castProblems.isEmpty)
        XCTAssertEqual(try StagePlay.load(try writeReel(scenes: [scene("s1", extras: [["kind": "brids", "count": 3, "every": 40]])])).scenes[0].extras.first?.kind, "birds")
    }

    func testBirdsNeedACountAndAnInterval() throws {
        _ = try StageRunner.open(try writeReel(scenes: [scene("s1", extras: [["kind": "birds", "every": 40]])]))
        XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("count") })
        _ = try StageRunner.open(try writeReel(scenes: [scene("s1", extras: [["kind": "birds", "count": 3, "every": 0]])]))
        XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("every") })
    }

    func testSmokeNeedsAChimneyBuiltByThen() throws {
        let smoke: [[String: Any]] = [["kind": "smoke", "from": "chimney"]]
        _ = try StageRunner.open(try writeReel(scenes: [scene("s1", extras: smoke)]))
        XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("chimney") }, "\(StageRunner.castProblems)")
        let build: [[String: Any]] = [["actor": "tom", "verb": "build", "what": "house", "parts": ["base", "chimney"], "at": "plot", "seconds": 8]]
        let cast: [String: Any] = ["tom": ["cast": ["build": "man"]]]
        _ = try StageRunner.open(try writeReel(scenes: [scene("s1", extras: smoke, actions: build, actors: cast)]))
        XCTAssertFalse(StageRunner.castProblems.contains { $0.contains("chimney") }, "\(StageRunner.castProblems)")
    }

    func testSmokeFromSomewhereElseIsAProblem() throws {
        _ = try StageRunner.open(try writeReel(scenes: [scene("s1", extras: [["kind": "smoke", "from": "roof"]])]))
        XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("roof") })
    }

    // gap 2: unit tests for Phase 4

    func testTheFlockIsPlacedByTheReelClockAcrossACut() {
        let tl = StageTimeline(durations: [4, 6, 2])
        let c = tl.starts[1] + 0.5                    // half a second into the second scene
        let i = tl.index(at: c), local = tl.localTime(at: c)
        XCTAssertEqual(tl.reelClock(scene: i, local: local), c, accuracy: 1e-9)
        let fromCut = StageBirds.marks(count: 3, every: 40, clock: tl.reelClock(scene: i, local: local), horizon: StageKit.horizon)
        let direct = StageBirds.marks(count: 3, every: 40, clock: c, horizon: StageKit.horizon)
        XCTAssertFalse(direct.isEmpty)
        XCTAssertEqual(fromCut.count, direct.count)
        for (a, b) in zip(fromCut, direct) { XCTAssertEqual(a.bounds, b.bounds) }
    }

    func testSmokeStartsAtTheChimney() {
        let source = pt(500, 400)
        let puffs = StageSmoke.marks(source: source, clock: 0)
        XCTAssertEqual(puffs.count, 1)
        XCTAssertTrue(puffs[0].bounds.contains(source), "the first puff is at the chimney")
        XCTAssertEqual(StageSmoke.marks(source: source, clock: -1).count, 0)
    }

    func testNoSmokeBeforeTheChimneyIsBuilt() throws {
        let build: [[String: Any]] = [["actor": "tom", "verb": "build", "what": "house", "parts": ["base", "chimney"], "at": "plot", "seconds": 8]]
        let cast: [String: Any] = ["tom": ["cast": ["build": "man"]]]
        let plain = try writeReel(scenes: [scene("s1", actions: build, actors: cast)])
        let withSmoke = try writeReel(scenes: [scene("s1", extras: [["kind": "smoke", "from": "chimney"]], actions: build, actors: cast)])
        _ = try StageRunner.open(plain)
        let before = bytes(StageRunner.image(sceneIndex: 0, t: 1, clock: 1))
        _ = try StageRunner.open(withSmoke)
        // at 1 second the chimney has not started: no smoke, so the picture is the same as the reel without it
        XCTAssertEqual(before, bytes(StageRunner.image(sceneIndex: 0, t: 1, clock: 1)))
        // at 8.5 seconds the build is done and the chimney stands: the same moment with the smoke differs from the reel without it
        _ = try StageRunner.open(withSmoke)
        let smoky = bytes(StageRunner.image(sceneIndex: 0, t: 8.5, clock: 8.5))
        _ = try StageRunner.open(plain)
        XCTAssertNotEqual(smoky, bytes(StageRunner.image(sceneIndex: 0, t: 8.5, clock: 8.5)))
    }

    func testSnowMovesOnlyInFormatOne() throws {
        let snowPlace: [String: Any] = ["name": "field", "interior": false, "kind": "pass", "material": "plank", "ground": "grass",
                                        "weather": "snow", "time": "day", "features": []]
        let s = scene("s1")
        _ = try StageRunner.open(try writeReel(format: "staging/1", scenes: [s], place: snowPlace))
        XCTAssertNotEqual(bytes(StageRunner.image(sceneIndex: 0, t: 2, clock: 2)), bytes(StageRunner.image(sceneIndex: 0, t: 5, clock: 5)))
        _ = try StageRunner.open(try writeReel(format: "staging/2", scenes: [s], place: snowPlace))
        XCTAssertEqual(bytes(StageRunner.image(sceneIndex: 0, t: 2, clock: 2)), bytes(StageRunner.image(sceneIndex: 0, t: 5, clock: 5)))
    }

    func testADogIsNotGivenPeoplesVerbs() throws {
        for verb in ["eat", "take", "give", "fight", "use"] {
            let r = try writeReel(scenes: [scene("s1", actions: [["actor": "rex", "verb": verb, "to": "edge", "seconds": 2]],
                                                  actors: ["rex": ["kind": "dog"]])])
            _ = try StageRunner.open(r)
            XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("dog") && $0.contains(verb) }, verb)
        }
        for verb in ["walk", "sit", "stand", "wag"] {
            let r = try writeReel(scenes: [scene("s1", actions: [["actor": "rex", "verb": verb, "to": "edge", "seconds": 2]],
                                                  actors: ["rex": ["kind": "dog"]])])
            _ = try StageRunner.open(r)
            XCTAssertFalse(StageRunner.castProblems.contains { $0.contains("dog") }, verb)
        }
    }
}
