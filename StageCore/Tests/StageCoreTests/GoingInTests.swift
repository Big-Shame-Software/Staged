import XCTest
import CoreGraphics
import Foundation
@testable import StageCore

// No figure sits (the owner dropped all sitting). These tests hold the rule, and the going-indoors behaviour.
final class GoingInTests: XCTestCase {
    let reel = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/reels/features-p5.reel").path
    let cabin = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/the-cabin-on-the-cliff.reel").path

    func writeReel(_ scenes: [[String: Any]]) throws -> String {
        let yard: [String: Any] = ["name": "yard", "interior": false, "kind": "pass", "material": "plank", "ground": "grass",
                                   "weather": "clear", "time": "night", "features": ["peaks", "plot"]]
        let hall: [String: Any] = ["name": "hall", "interior": true, "kind": "hall", "material": "plank", "ground": "plank",
                                   "weather": "clear", "time": "night", "features": ["stove", "table", "stool", "window", "door"]]
        let obj: [String: Any] = ["format": "staging/1", "title": "Test", "credit": "A test", "places": ["yard": yard, "hall": hall], "scenes": scenes]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".reel")
        try JSONSerialization.data(withJSONObject: obj).write(to: url)
        return url.path
    }

    func bytes(_ img: CGImage?) -> Data? { img?.dataProvider?.data as Data? }

    func figuresAt(_ scenes: [StageScene], _ i: Int, _ t: Double, anchors: [String: CGPoint], arrivals: Set<String> = []) -> [ObjectID: FrameObject] {
        var out: [ObjectID: FrameObject] = [:]
        for f in StagePlay.figures(scenes[i], anchors: anchors, t: t, arrivals: arrivals) { out[f.id] = f }
        return out
    }

    func testASitIsDrawnStanding() {
        // the figure code resolves each word to its verb first; every sit word resolves to a verb drawn standing
        for word in ["sit", "perch", "rest", "seat", "settle"] {
            XCTAssertEqual(StagePlay.poseFor(StagePlay.resolveVerb(word).0), .stand, word)
        }
    }

    func testEatingStands() {
        // the body of a figure that eats is as tall as one that stands: the feet are at the same line
        let stand = StagePerson.draw(role: "prospector", pose: .stand, anchor: pt(300, 900), facing: 1, dist: 0, t: 0, scale: 1)
        let eat = StagePerson.draw(role: "prospector", pose: .eat, anchor: pt(300, 900), facing: 1, dist: 0, t: 0, scale: 1)
        let feetStand = stand.map { $0.bounds.maxY }.max() ?? 0
        let feetEat = eat.map { $0.bounds.maxY }.max() ?? 0
        XCTAssertEqual(feetEat, feetStand, accuracy: 1e-6)
    }

    func testASitAndAnOnAreReportedOrLogged() throws {
        let sitting = try writeReel([["id": "s1", "place": "yard", "actors": ["ana": ["cast": ["build": "woman"]]], "start": [:],
                                      "actions": [["actor": "ana", "verb": "sit", "to": "plot", "seconds": 3]]]])
        _ = try StageRunner.open(sitting)
        XCTAssertTrue(StageRunner.fallbackLog.contains { $0.contains("sit is drawn standing") })
        let onSeat = try writeReel([["id": "s1", "place": "yard", "actors": ["ana": ["cast": ["build": "woman"]]], "start": [:],
                                     "actions": [["actor": "ana", "verb": "sit", "to": "plot", "on": "bench", "seconds": 3]]]])
        _ = try StageRunner.open(onSeat)
        XCTAssertTrue(StageRunner.castProblems.contains { $0.contains("not supported") && $0.contains("bench") }, "\(StageRunner.castProblems)")
    }

    func testADogSitsStanding() throws {
        let scenes = try StagePlay.load(try writeReel([["id": "s1", "place": "yard", "actors": ["rex": ["kind": "dog"]], "start": [:],
                                                        "actions": [["actor": "rex", "verb": "sit", "to": "plot", "seconds": 3]]]])).scenes
        let anchors = StageKit.build(scenes[0].place).anchors
        XCTAssertEqual(figuresAt(scenes, 0, 2, anchors: anchors)[ObjectID("rex")]?.pose, .stand)
    }

    func testBeatThreeHasBothMenStanding() throws {
        let scenes = try StagePlay.load(cabin).scenes
        let i = scenes.firstIndex { $0.id == "beat3" }!
        let anchors = StageKit.build(scenes[i].place).anchors
        for t in [1.0, 5.0, 11.0] {
            let f = figuresAt(scenes, i, t, anchors: anchors)
            for id in ["wilf", "hal"] {
                let pose = f[ObjectID(id)]?.pose
                XCTAssertNotEqual(pose, .sit, "\(id) at \(t)")
            }
        }
    }

    func testIntoHidesTheActorOnceTheDoorShuts() throws {
        let scenes = try StagePlay.load(reel).scenes
        let anchors = StageKit.build(scenes[1].place).anchors
        XCTAssertNotNil(figuresAt(scenes, 1, 1, anchors: anchors)[ObjectID("ana")], "walking to the door")
        XCTAssertNil(figuresAt(scenes, 1, 6, anchors: anchors)[ObjectID("ana")], "inside: no longer drawn")
    }

    func testTheNextInteriorStartsThemAtItsDoor() throws {
        let scenes = try StagePlay.load(reel).scenes
        XCTAssertEqual(StageSeat.arrivals(scenes, 2), ["ana", "ben"])
        let hall = StageKit.build(scenes[2].place).anchors
        let ana = figuresAt(scenes, 2, 0, anchors: hall, arrivals: StageSeat.arrivals(scenes, 2))[ObjectID("ana")]
        XCTAssertNotNil(hall["door"])
        XCTAssertEqual(ana?.anchor.x ?? -1, hall["door"]?.x ?? -2, accuracy: 1e-6)
    }

    func testTheSilhouetteIsOnlyAtNightAndOnlyForSomeoneInside() throws {
        let scenes = try StagePlay.load(reel).scenes
        _ = try StageRunner.open(reel)
        let bb = StageRunner.builtBefore(sceneIndex: 3)
        let nobody = bytes(StagePlay.image(scenes[3], t: 3, clock: 3, builtBefore: bb, inside: []))
        let inside = bytes(StagePlay.image(scenes[3], t: 3, clock: 3, builtBefore: bb, inside: ["ana"]))
        XCTAssertNotEqual(nobody, inside, "someone inside shows at night")
        let day = try writeReel([["id": "s1", "place": "yard", "actors": [:], "start": [:], "actions": []]])
        var text = try String(contentsOfFile: day, encoding: .utf8)
        text = text.replacingOccurrences(of: "\"time\":\"night\"", with: "\"time\":\"day\"")
        try text.write(toFile: day, atomically: true, encoding: .utf8)
        let dayScenes = try StagePlay.load(day).scenes
        XCTAssertEqual(bytes(StagePlay.image(dayScenes[0], t: 1, clock: 1, inside: [])),
                       bytes(StagePlay.image(dayScenes[0], t: 1, clock: 1, inside: ["ana"])), "no silhouette in daylight")
    }

    func testTheGoingInReelChecksClean() throws {
        _ = try StageRunner.open(reel)
        XCTAssertTrue(StageRunner.castProblems.isEmpty, "\(StageRunner.castProblems)")
    }
}
