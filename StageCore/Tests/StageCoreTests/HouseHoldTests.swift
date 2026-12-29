import XCTest
import CoreGraphics
@testable import StageCore

/// The hold move (HL1, FORMAT-2 §21, D-0094): `hold` is a wait that keeps the pose the actor is in. A sitter stays
/// seated on the same seat, someone standing stays where they stand, and the move after it stands them up as it would
/// have anyway. It takes no `to` and no `pose`. `stand` is unchanged. The drawings are the seat fixtures
/// (Tests/house/seat-catalogue), through HouseSeatTests' helpers.
final class HouseHoldTests: XCTestCase {
    let seats = HouseSeatTests()
    var savedCatalogues: [URL] = []
    override func setUp() {
        savedCatalogues = HouseReel.catalogues
        HouseReel.catalogues = HouseReel.macCatalogues(resources: ReelMakerTests.house, store: nil)   // stock, for the reel maker's reel
    }
    override func tearDown() { HouseReel.catalogues = savedCatalogues }
    static let robin = HouseSeatTests.robin, kit = HouseSeatTests.kit
    static let chair = ("chair", "fixture/interiors/kitchen-chair", CGFloat(1000), CGFloat(1500), false)

    func act(_ who: String, _ verb: String, _ seconds: Double, _ extra: [String: Any] = [:]) -> [String: Any] {
        var d: [String: Any] = ["actor": who, "verb": verb, "seconds": seconds]
        for (k, v) in extra { d[k] = v }
        return d
    }
    func oneActor(_ actions: [[String: Any]], start: CGPoint = CGPoint(x: 800, y: 1500)) throws -> HouseReel {
        try seats.reel(pieces: [Self.chair], actors: [("a", Self.robin, start, 1)], actions: actions)
    }

    // MARK: seated, then hold

    func testASitterWhoHoldsStaysSeatedOnTheSameSeatToTheEnd() throws {
        let r = try oneActor([seats.sit("a", on: "chair", seconds: 2), act("a", "hold", 6)])
        XCTAssertEqual(r.problems, [])
        let a = seats.actor(r, "a"), seated = HouseReel.state(a, 2), hip = seats.hipX(a, 2)
        XCTAssertEqual(seated.pose, .person(HouseSeatTests.sit), "seated when the sit ends")
        for t in [2.5, 4.0, 5.0, 7.0, 7.99, 8.0] {
            let s = HouseReel.state(a, t)
            XCTAssertEqual(s.pose, .person(HouseSeatTests.sit), "t \(t): still in the sit pose")
            XCTAssertEqual(s.pos.x, seated.pos.x, accuracy: 1e-9, "t \(t)"); XCTAssertEqual(s.pos.y, seated.pos.y, accuracy: 1e-9, "t \(t)")
            XCTAssertEqual(seats.hipX(a, t), hip, accuracy: 1e-9, "t \(t): hips on the same seat")
        }
        // the same reel with stand (unchanged): up by 5 s, so the fixture does tell the two apart
        let up = try oneActor([seats.sit("a", on: "chair", seconds: 2), act("a", "stand", 6)])
        XCTAssertNotEqual(HouseReel.state(seats.actor(up, "a"), 5).pose, .person(HouseSeatTests.sit))
    }

    func testTheSeatStaysTakenThroughTheHold() throws {
        // b sits on the one-seat chair while a holds there: it is taken, so b sits on the floor in front
        let r = try seats.reel(pieces: [Self.chair],
                               actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 1400, y: 1500), 1)],
                               actions: [seats.sit("a", on: "chair"), act("a", "hold", 6), act("b", "stand", 4), seats.sit("b", on: "chair")])
        XCTAssertEqual(r.notes.filter { $0.contains("taken") }.count, 1, "\(r.notes)")
        XCTAssertTrue(r.notes.contains { $0.contains("actor b action 2") && $0.contains("taken") }, "\(r.notes)")
    }

    // MARK: standing, then hold

    func testSomeoneStandingWhoHoldsStaysStandingInTheSamePlace() throws {
        let dest = CGPoint(x: 600, y: 1500)
        let held = try oneActor([act("a", "walk", 2, ["to": [600, 1500]]), act("a", "hold", 3)])
        let stood = try oneActor([act("a", "walk", 2, ["to": [600, 1500]]), act("a", "stand", 3)])
        XCTAssertEqual(held.problems, [])
        let h = seats.actor(held, "a"), s = seats.actor(stood, "a")
        for t in stride(from: 2.0, through: 5.0, by: 0.25) {
            let a = HouseReel.state(h, t), b = HouseReel.state(s, t)
            XCTAssertEqual(a.pos.x, dest.x, accuracy: 1e-9, "t \(t)"); XCTAssertEqual(a.pos.y, dest.y, accuracy: 1e-9, "t \(t)")
            XCTAssertEqual(a.pose, b.pose, "t \(t): standing, as a stand without a pose draws it")
            XCTAssertEqual(a.flip, b.flip, "t \(t)")
        }
        XCTAssertFalse(h.segs.contains { $0.walk && $0.t0 >= 2 - 1e-9 }, "the hold never moves anyone")
        // from the very start, too
        let still = try oneActor([act("a", "hold", 3)])
        XCTAssertEqual(still.problems, [])
        XCTAssertEqual(HouseReel.state(seats.actor(still, "a"), 2).pos, CGPoint(x: 800, y: 1500))
    }

    func testAHoldAfterAPosedStandKeepsThatPose() throws {
        let r = try oneActor([act("a", "stand", 2, ["pose": "point"]), act("a", "hold", 3)])
        XCTAssertEqual(r.problems, [])
        let a = seats.actor(r, "a"), posed = HouseReel.state(a, 2).pose
        XCTAssertNotNil(posed)
        for t in [2.5, 4.0, 5.0] { XCTAssertEqual(HouseReel.state(a, t).pose, posed, "t \(t): still pointing") }
        // a stand with no pose there would ease back to upright
        let up = try oneActor([act("a", "stand", 2, ["pose": "point"]), act("a", "stand", 3)])
        XCTAssertNotEqual(HouseReel.state(seats.actor(up, "a"), 5).pose, posed)
    }

    func testASeatedHoldKeepsTheSeatsFacing() throws {
        let plain = try oneActor([seats.sit("a", on: "chair", seconds: 2), act("a", "hold", 4)])
        let a0 = seats.actor(plain, "a"), was = HouseReel.state(a0, 2)
        let turn = was.flip ? "right" : "left"
        let r = try oneActor([seats.sit("a", on: "chair", seconds: 2), act("a", "hold", 4, ["facing": turn])])
        XCTAssertEqual(r.problems, ["scene s actor a action 2: a is seated; a hold keeps their facing (sit again with facing to turn them); facing is ignored"])
        let a = seats.actor(r, "a")
        for t in [3.0, 5.0] {
            XCTAssertEqual(HouseReel.state(a, t).flip, was.flip, "t \(t)")
            XCTAssertEqual(seats.hipX(a, t), seats.hipX(a0, 2), accuracy: 1e-9, "t \(t): hips still on the seat point")
        }
    }

    func testAClimberWhoHoldsStaysAtTheTopOfTheLadder() throws {
        // the climb reel with Strutt's line at the top (his action 3) as a hold: the same picture while it lasts
        let path = HouseClimbTests.reels.appendingPathComponent("m5-climb-pan.reel")
        var top = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: path)) as? [String: Any])
        var scenes = try XCTUnwrap(top["scenes"] as? [[String: Any]])
        let k = try XCTUnwrap(scenes.firstIndex { $0["id"] as? String == "climb" })
        var actions = try XCTUnwrap(scenes[k]["actions"] as? [[String: Any]])
        let i = try XCTUnwrap(actions.firstIndex { $0["actor"] as? String == "strutt" && $0["verb"] as? String == "say" })
        actions[i] = act("strutt", "hold", 2)
        scenes[k]["actions"] = actions; top["scenes"] = scenes
        let held = try HouseReel(data: JSONSerialization.data(withJSONObject: top), reelDir: HouseClimbTests.reels)
        let said = try HouseClimbTests.reel("m5-climb-pan")
        XCTAssertEqual(held.problems, said.problems)
        func strutt(_ r: HouseReel) -> HouseReel.Actor { r.plans[r.sceneIDs.firstIndex(of: "climb")!].actors.first { $0.name == "strutt" }! }
        let h = strutt(held), s = strutt(said)
        for t in stride(from: 7.0, through: 9.0, by: 0.25) {
            XCTAssertEqual(HouseReel.state(h, t).pos, HouseReel.state(s, t).pos, "t \(t)")
            XCTAssertEqual(HouseReel.state(h, t).pose, HouseReel.state(s, t).pose, "t \(t)")
        }
        XCTAssertEqual(h.segs.filter { $0.n == 3 }.map(\.layer), [0.5], "drawn in front of the ladder, as it is while on it")
        XCTAssertEqual(HouseReel.state(h, 20).pos, HouseReel.state(s, 20).pos, "and climbs down before the walk, as before")
    }

    // MARK: hold, then walk

    func testAWalkAfterAHoldStandsUpAsAWalkAfterTheSitDoes() throws {
        // sit 2 s and hold 3 s, then walk, is drawn as a 5 s sit then the walk: the same stand-up, the same stride
        let held = try oneActor([seats.sit("a", on: "chair", seconds: 2), act("a", "hold", 3), act("a", "walk", 2, ["to": [600, 1500]])])
        let sat = try oneActor([seats.sit("a", on: "chair", seconds: 5), act("a", "walk", 2, ["to": [600, 1500]])])
        XCTAssertEqual(held.problems, [])
        let h = seats.actor(held, "a"), s = seats.actor(sat, "a")
        for t in stride(from: 5.0, through: 7.0, by: 0.05) {
            let a = HouseReel.state(h, t), b = HouseReel.state(s, t)
            XCTAssertEqual(a.pos.x, b.pos.x, accuracy: 1e-9, "t \(t)"); XCTAssertEqual(a.pos.y, b.pos.y, accuracy: 1e-9, "t \(t)")
            XCTAssertEqual(a.pose, b.pose, "t \(t)"); XCTAssertEqual(a.flip, b.flip, "t \(t)")
        }
        XCTAssertNotEqual(HouseReel.state(h, 5.1).pose, .person(HouseSeatTests.sit), "standing up as the walk starts")
        XCTAssertEqual(HouseReel.state(h, 7).pos, CGPoint(x: 600, y: 1500))
    }

    // MARK: the check

    func check(_ action: [String: Any], format: String = "staging/2") throws -> StageReference.Check {
        let top: [String: Any] = [
            "format": format, "title": "Hold", "needs": "1.0", "catalogue": "../seat-catalogue",
            "places": ["room": ["frame": "room", "time": "day"]],
            "scenes": [[
                "id": "s", "place": "room", "pieces": [["id": "chair", "use": "fixture/interiors/kitchen-chair", "x": 1000, "y": 1500]],
                "actors": ["a": ["use": Self.robin]], "start": ["a": [800, 1500]],
                "actions": [seats.sit("a", on: "chair"), action],
            ]],
        ]
        return HouseReel.check(data: try JSONSerialization.data(withJSONObject: top), reelDir: HouseSeatTests.reels)
    }

    func testCheckAcceptsAPlainHoldAndRefusesOneWithAToOrAPose() throws {
        let plain = try check(act("a", "hold", 6))
        XCTAssertEqual(plain.problems, [])
        XCTAssertFalse(plain.fallbacks.contains { $0.contains("hold") }, "read as written")
        let to = try check(act("a", "hold", 6, ["to": [600, 1500]]))
        XCTAssertEqual(to.problems, ["scene s actor a action 2: \"to\" is not used on hold; a hold never moves anyone (walk first, then hold); it is ignored"])
        let posed = try check(act("a", "hold", 6, ["pose": "wave"]))
        XCTAssertEqual(posed.problems, ["scene s actor a action 2: \"pose\" is not used on hold; a hold keeps the pose a is in (use stand with a pose to change it); it is ignored"])
        // and the refused key is not played: still seated, in the same place
        let r = try oneActor([seats.sit("a", on: "chair", seconds: 2), act("a", "hold", 6, ["to": [600, 1500], "pose": "wave"])])
        let a = seats.actor(r, "a")
        XCTAssertEqual(HouseReel.state(a, 7).pose, .person(HouseSeatTests.sit))
        XCTAssertEqual(HouseReel.state(a, 7).pos, HouseReel.state(a, 2).pos)
    }

    func testAStagingOneReelDoesNotKnowHold() throws {
        // The Window (a staging/1 example) with its first action's verb written as hold: walked, as any verb it lacks
        let src = HouseSeatTests.reels.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/the-window.reel")
        var top = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: src)) as? [String: Any])
        XCTAssertEqual(top["format"] as? String, "staging/1")
        var scenes = try XCTUnwrap(top["scenes"] as? [[String: Any]])
        var actions = try XCTUnwrap(scenes[0]["actions"] as? [[String: Any]])
        actions[0]["verb"] = "hold"
        scenes[0]["actions"] = actions; top["scenes"] = scenes
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("hl1-staging-one-\(UUID().uuidString).reel")
        try JSONSerialization.data(withJSONObject: top).write(to: url); defer { try? FileManager.default.removeItem(at: url) }
        let c = StageReference.check(url.path)
        XCTAssertTrue(c.fallbacks.contains { $0.hasPrefix("fallback: verb hold -> walk (no near verb") }, "\(c.fallbacks) \(c.problems)")
    }

    func testTheReelMakerReadsASitterAsSeatedThroughAHold() throws {
        let d = try ReelDraft(data: Data(#"{ "format": "staging/2", "title": "Hold", "places": { "room": { "frame": "room" } }, "scenes": [ { "id": "s", "place": "room", "actors": { "a": { "use": "stock/cast/robin-the-grown-up" } }, "start": { "a": [800, 1700] }, "actions": [ { "actor": "a", "verb": "sit", "seconds": 2 }, { "actor": "a", "verb": "hold", "seconds": 3 }, { "actor": "a", "verb": "hold", "pose": "point", "seconds": 3 }, { "actor": "a", "verb": "say", "text": "Well.", "seconds": 2 } ] } ] }"#.utf8))
        let r = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        let row = try XCTUnwrap(d.timeline(0, reel: r, drawn: 0).row("a"))
        XCTAssertEqual(row.bars.map(\.verb), ["sit", "hold", "hold", "say"])
        XCTAssertTrue(d.seated(0, row, before: 2), "after the sit and a hold")
        XCTAssertTrue(d.seated(0, row, before: 3), "a hold's refused pose doesn't stand them up")
    }

    func testOnlyHouseReelsKnowHold() {
        XCTAssertEqual(StageKit.houseMove("hold")?.spec, "FORMAT-2 §21")
        XCTAssertTrue(HouseReel.isHold(" Hold ")); XCTAssertFalse(HouseReel.isHold("holds"))
        XCTAssertFalse(StageKit.knownVerbs.contains("hold"))
        XCTAssertEqual(StagePlay.resolveVerb("hold").1, "no near verb", "staging/1 lacks it, as any verb it lacks")
        XCTAssertFalse(HouseReel.walks("hold"))
        XCTAssertTrue(HouseReel.waitsInside("hold", posed: false), "a wait inside a vehicle, on a sled or on a ladder")
        XCTAssertEqual(ReelDraft.resolved("hold"), "hold", "the reel maker keeps a sitter seated through it")
    }
}
