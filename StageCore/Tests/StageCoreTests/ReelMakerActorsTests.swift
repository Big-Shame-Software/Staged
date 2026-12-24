import CoreGraphics
import XCTest
@testable import StageCore

/// The reel maker's cast (RM3, D-0063): an actor added, moved, nudged, removed and set one field at a time, each as the
/// text it saves, and back to the same bytes; "Go to" clicks adding a walk, a sit, a board and a drive at the end of an
/// actor's actions; renaming; the stage's hit-testing over actors and pieces; a vehicle's lanes; the problems that
/// point at an actor; every bundled reel's actor moved and moved back; and a street scene made from house stock that
/// saves, reopens, checks clean and plays.
final class ReelMakerActorsTests: XCTestCase {
    static let robin = "stock/cast/robin-the-grown-up", alex = "stock/cast/alex-the-parent", jo = "stock/cast/jo-the-parent"
    static let car = "stock/settings/old-car", chair = "stock/interiors/kitchen-chair", front = "stock/settings/house-front"

    var temps: [URL] = []
    var savedCatalogues: [URL] = []
    override func setUp() {
        savedCatalogues = HouseReel.catalogues
        HouseReel.catalogues = HouseReel.macCatalogues(resources: ReelMakerTests.house, store: nil)
    }
    override func tearDown() {
        HouseReel.catalogues = savedCatalogues
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
    }

    func temp(_ name: String) -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("rm3-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        temps.append(d)
        return d.appendingPathComponent(name)
    }

    func text(_ d: ReelDraft) -> String { String(decoding: d.data, as: UTF8.self) }
    func problems(_ d: ReelDraft) -> [String] { HouseReel.check(data: d.data, reelDir: FileManager.default.temporaryDirectory).problems }
    func json(_ d: ReelDraft) throws -> [String: Any] { try XCTUnwrap(JSONSerialization.jsonObject(with: d.data) as? [String: Any]) }
    func scene(_ d: ReelDraft, _ i: Int = 0) throws -> [String: Any] {
        try XCTUnwrap((try json(d)["scenes"] as? [[String: Any]])?[i])
    }
    func layout(_ d: ReelDraft, t: Double = 0) throws -> StageLayout {
        try XCTUnwrap(try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory).layout(scene: 0, t: t))
    }

    /// A hand-written street scene, compact: one-line entries, so new ones must be written the same way.
    func compactReel() -> ReelDraft {
        let s = #"{"format": "staging/2", "title": "T", "places": {"s": {"frame": "street", "time": "day"}}, "scenes": [{"id": "a", "place": "s", "pieces": [{"use": "stock/settings/lamp-post", "x": 900, "y": 1690}], "actors": {"kit": {"use": "stock/cast/kit-the-child"}}, "start": {"kit": [300, 1600]}, "actions": [{"actor": "kit", "verb": "walk", "to": [600, 1600]}]}]}"#
        return try! ReelDraft(data: Data(s.utf8))
    }

    // MARK: 1. drop: an actor added

    func testAnActorDroppedOnANewReelIsWrittenAsTheFormatHasIt() throws {
        var d = ReelDraft.newReel()
        XCTAssertEqual(d.addActor(0, use: Self.robin, x: 800.4, y: 1600), "robin")
        let s = try scene(d)
        XCTAssertEqual((s["actors"] as? [String: Any])?.keys.sorted(), ["robin"])
        XCTAssertEqual(((s["actors"] as? [String: Any])?["robin"] as? [String: Any])?["use"] as? String, Self.robin)
        XCTAssertEqual((s["start"] as? [String: Any])?["robin"] as? [Int], [800, 1600], "the start is [x, y], whole units")
        let t = text(d)
        let keys = ["\"pieces\"", "\"actors\"", "\"start\""].map { t.range(of: $0)!.lowerBound }
        XCTAssertEqual(keys, keys.sorted(), "actors after pieces, start after actors, as the format orders a scene")
        XCTAssertEqual(problems(d), [])
        let a = try XCTUnwrap(d.actor(0, "robin"))
        XCTAssertEqual(a.start, .point(x: 800, y: 1600))
        XCTAssertEqual(a.use, Self.robin)
        XCTAssertNotNil(try layout(d).box(.actor("robin")), "the new actor is drawn and laid out")
    }

    func testNewActorsGetFreshNamesThatNoPieceHas() throws {
        var d = ReelDraft.newReel()
        XCTAssertTrue(d.setPiece(0, 0, "id", .string("cat")))
        XCTAssertEqual(d.addActor(0, use: Self.robin, x: 100, y: 1600), "robin")
        XCTAssertEqual(d.addActor(0, use: Self.robin, x: 200, y: 1600), "robin-2")
        XCTAssertEqual(d.addActor(0, use: "stock/animals/cat", x: 300, y: 1600), "cat-2", "a piece is called cat")
        XCTAssertEqual(d.addActor(0, use: Self.car, x: 300, y: 1840), "old-car", "a drawing with no -the- keeps its name")
        XCTAssertEqual(d.actors(0).map(\.name), ["robin", "robin-2", "cat-2", "old-car"], "in the order they were added")
    }

    func testAnActorAddedBesideOneLineEntriesIsWrittenOnOneLine() throws {
        var d = compactReel()
        XCTAssertEqual(d.addActor(0, use: Self.robin, x: 800, y: 1600), "robin")
        let t = text(d)
        XCTAssertTrue(t.contains(#""actors": {"kit": {"use": "stock/cast/kit-the-child"}, "robin": {"use": "stock/cast/robin-the-grown-up"}}"#), t)
        XCTAssertTrue(t.contains(#""start": {"kit": [300, 1600], "robin": [800, 1600]}"#), t)
        XCTAssertEqual(problems(d), [])
    }

    func testAddingWithABadUseOrPositionChangesNothing() {
        var d = ReelDraft.newReel()
        let before = d.data
        XCTAssertNil(d.addActor(0, use: "../escape", x: 1, y: 1))
        XCTAssertNil(d.addActor(0, use: Self.robin, x: .nan, y: 1))
        XCTAssertNil(d.addActor(5, use: Self.robin, x: 1, y: 1))
        XCTAssertEqual(d.data, before)
    }

    func testANameIsNeverEmptyAndNeverALeftoverStartsName() throws {
        XCTAssertEqual(ReelDraft.actorName(for: "stock/cast/-the-nobody"), "-the-nobody")
        XCTAssertEqual(ReelDraft.actorName(for: "stock/cast/robin-the-grown-up"), "robin")
        let s = #"{"format": "staging/2", "places": {"s": {"frame": "street"}}, "scenes": [{"id": "a", "place": "s", "actors": {"kit": {"use": "stock/cast/kit-the-child"}}, "start": {"kit": [300, 1600], "robin": [500, 1600]}}]}"#
        var d = try ReelDraft(data: Data(s.utf8))
        XCTAssertEqual(d.addActor(0, use: Self.robin, x: 1, y: 1600), "robin-2", "a start named robin is left in the scene")
        XCTAssertFalse(d.canRename(0, "kit", to: "robin"))
        XCTAssertFalse(d.renameActor(0, "kit", to: "robin"))
    }

    // MARK: 2. move, nudge, delete

    func testMovingAnActorChangesOnlyItsStartAndMovingBackRestoresTheBytes() throws {
        var d = compactReel()
        let before = d.data
        XCTAssertTrue(d.moveActor(0, "kit", x: 350, y: 1620))
        XCTAssertTrue(text(d).contains(#""start": {"kit": [350, 1620]}"#), text(d))
        XCTAssertEqual(d.actions(0), compactReel().actions(0), "the actions are untouched")
        XCTAssertFalse(d.moveActor(0, "kit", x: 350, y: 1620), "the same place is no edit")
        XCTAssertTrue(d.moveActor(0, "kit", x: 345, y: 1670), "a nudge: exact units")
        XCTAssertTrue(d.moveActor(0, "kit", x: 300, y: 1600))
        XCTAssertEqual(d.data, before)
    }

    func testAnActorStandingOnAPieceMovesOnlyAlong() throws {
        let s = #"{"format": "staging/2", "places": {"s": {"frame": "room", "time": "day"}}, "scenes": [{"id": "a", "place": "s", "pieces": [{"id": "table", "use": "stock/interiors/kitchen-table", "x": 700, "y": 1760}], "actors": {"kit": {"use": "stock/cast/kit-the-child"}}, "start": {"kit": {"on": "table"}}}]}"#
        var d = try ReelDraft(data: Data(s.utf8))
        XCTAssertEqual(d.actor(0, "kit")?.start, .on("table", x: nil))
        XCTAssertTrue(d.moveActor(0, "kit", x: 720, y: 1500))
        XCTAssertEqual(d.actor(0, "kit")?.start, .on("table", x: 720), "the y is the table's: only x is written")
        XCTAssertTrue(text(d).contains(#""start": {"kit": {"on": "table", "x": 720}}"#), text(d))
    }

    func testDeletingAnActorTakesItsActionsAndItsPlaceAsADriver() throws {
        var d = ReelDraft.newReel()
        _ = d.addActor(0, use: Self.robin, x: 300, y: 1600)
        _ = d.addActor(0, use: Self.alex, x: 500, y: 1600)
        _ = d.addActor(0, use: Self.car, x: 200, y: 1840)
        XCTAssertTrue(d.setActor(0, "old-car", "driver", .string("robin")))
        XCTAssertTrue(d.setStart(0, "robin", .none), "a driver starts inside")
        XCTAssertNotNil(d.addAction(0, actor: "robin", verb: "say", [("text", .string("Hello."))]))
        XCTAssertNotNil(d.goTo(0, "alex", .ground(x: 700, y: 1600)))
        XCTAssertNotNil(d.addAction(0, actor: "alex", verb: "say", [("text", .string("Hi."))]))
        XCTAssertTrue(d.setAction(0, 2, "to", .string("robin")), "alex says hi to robin")
        XCTAssertNotNil(d.addAction(0, actor: "robin", verb: "say", [("text", .string("Bye."))]))

        XCTAssertEqual(d.removal(0, "robin"), ReelDraft.Removal(actions: 2, drives: ["old-car"], mentions: 1))
        XCTAssertEqual(d.removal(0, "old-car"), ReelDraft.Removal(actions: 0, drives: [], stranded: ["robin"], mentions: 0),
                       "deleting the car leaves its driver, who starts inside it, nowhere to start")
        XCTAssertFalse(d.removal(0, "old-car").isEmpty)
        XCTAssertTrue(d.removal(0, "alex").drives.isEmpty)
        let kept = d
        XCTAssertTrue(d.removeActor(0, "robin"))
        XCTAssertNil(d.actor(0, "robin"))
        XCTAssertNil(d.actor(0, "old-car")?.driver, "the car has no driver now")
        XCTAssertEqual(d.actions(0).map(\.actor), ["alex", "alex"], "robin's actions went; alex's stay, in order")
        XCTAssertEqual(d.actions(0).last?.toName, "robin", "an action naming robin stays as written, for the check")
        XCTAssertNotEqual(kept.data, d.data)
        XCTAssertNotNil(kept.actor(0, "robin"), "undo keeps the old draft whole")
        XCTAssertFalse(d.removeActor(0, "robin"), "already gone")
    }

    // MARK: 3. the cast inspector, field by field

    func testEveryInspectorFieldWritesItsTextAndRevertsToTheSameBytes() throws {
        var base = compactReel()
        _ = base.addActor(0, use: Self.car, x: 100, y: 1840)
        let bytes = base.data
        let cases: [(String, ReelSource.Value, String)] = [
            ("variant", .string("TOP"), #""variant": "TOP""#),
            ("scale", .double(1.25), #""scale": 1.25"#),
            ("layer", .int(2), #""layer": 2"#),
            ("glow", .bool(true), #""glow": true"#),
        ]
        for (key, v, written) in cases {
            var d = base
            XCTAssertTrue(d.setActor(0, "kit", key, v), key)
            XCTAssertTrue(text(d).contains(written), "\(key): \(text(d))")
            XCTAssertFalse(d.setActor(0, "kit", key, v), "\(key): the same value again is no edit")
            XCTAssertTrue(d.setActor(0, "kit", key, nil), key)
            XCTAssertEqual(d.data, bytes, "\(key) set and removed gives the same bytes")
        }
        var d = base
        XCTAssertTrue(d.setActor(0, "kit", "use", .string(Self.robin)))
        XCTAssertTrue(text(d).contains(#""kit": {"use": "stock/cast/robin-the-grown-up"}"#))
        XCTAssertFalse(d.setActor(0, "kit", "use", .string("/etc/passwd")), "only a catalogue path")
        XCTAssertTrue(d.setActor(0, "kit", "use", .string("stock/cast/kit-the-child")))
        XCTAssertEqual(d.data, bytes)

        XCTAssertTrue(d.setActor(0, "old-car", "driver", .string("kit")))
        XCTAssertTrue(text(d).contains(#""old-car": {"use": "stock/settings/old-car", "driver": "kit"}"#), text(d))
        XCTAssertFalse(d.setActor(0, "old-car", "driver", .string("old-car")), "a vehicle can't drive itself")
        XCTAssertTrue(d.setActor(0, "old-car", "driver", nil))
        XCTAssertEqual(d.data, bytes)

        // the head, one field at a time, in the format's order; the block goes with its last field
        for (key, v, written) in [("skin", ReelSource.Value.string("skin4"), #""skin": "skin4""#), ("top", .string("bun"), #""top": "bun""#),
                                  ("moustache", .bool(true), #""moustache": true"#), ("child", .bool(false), #""child": false"#),
                                  ("colour", .string("#aa3311"), ##""colour": "#aa3311""##)] {
            XCTAssertTrue(d.setHead(0, "kit", key, v), key)
            XCTAssertTrue(text(d).contains(written), "\(key): \(text(d))")
        }
        XCTAssertTrue(text(d).contains(##""head": {"skin": "skin4", "top": "bun", "moustache": true, "child": false, "colour": "#aa3311"}"##), text(d))
        XCTAssertEqual(d.actor(0, "kit")?.head, ["skin": "skin4", "top": "bun", "moustache": "true", "child": "false", "colour": "#aa3311"])
        XCTAssertEqual(problems(d), [], "every head value is one the house head has")
        for key in ["colour", "child", "moustache", "top", "skin"] { XCTAssertTrue(d.setHead(0, "kit", key, nil), key) }
        XCTAssertEqual(d.data, bytes, "the head block is gone with its last field")

        XCTAssertTrue(d.setHolds(0, "kit", "stock/interiors/crisp-packet"))
        XCTAssertTrue(text(d).contains(#""holds": {"use": "stock/interiors/crisp-packet"}"#), text(d))
        XCTAssertEqual(d.actor(0, "kit")?.holds, "stock/interiors/crisp-packet")
        XCTAssertEqual(problems(d), [])
        XCTAssertTrue(d.setHolds(0, "kit", nil))
        XCTAssertEqual(d.data, bytes)

        d = base
        XCTAssertTrue(d.setStart(0, "kit", .point(x: 410, y: 1590)))
        XCTAssertTrue(text(d).contains(#""kit": [410, 1590]"#))
        XCTAssertTrue(d.setStart(0, "kit", .point(x: 300, y: 1600)))
        XCTAssertEqual(d.data, bytes)
    }

    func testRenamingAnActorRenamesEveryPlaceTheSceneNamesIt() throws {
        var d = ReelDraft.newReel()
        _ = d.addActor(0, use: Self.robin, x: 300, y: 1600)
        _ = d.addActor(0, use: Self.alex, x: 500, y: 1600)
        _ = d.addActor(0, use: Self.car, x: 200, y: 1840)
        XCTAssertTrue(d.setActor(0, "old-car", "driver", .string("robin")))
        XCTAssertTrue(d.setStart(0, "robin", .none))
        XCTAssertNotNil(d.addAction(0, actor: "alex", verb: "say", [("text", .string("Hi.")), ("to", .string("robin"))]))
        XCTAssertNotNil(d.addAction(0, actor: "robin", verb: "say", [("text", .string("Hello."))]))
        XCTAssertFalse(d.renameActor(0, "robin", to: "alex"), "taken")
        XCTAssertFalse(d.renameActor(0, "robin", to: ""), "empty")
        XCTAssertFalse(d.canRename(0, "robin", to: "alex"))
        XCTAssertTrue(d.renameActor(0, "robin", to: "dot"))
        XCTAssertNil(d.actor(0, "robin"))
        XCTAssertEqual(d.actor(0, "old-car")?.driver, "dot")
        XCTAssertEqual(d.actions(0).map(\.actor), ["alex", "dot"])
        XCTAssertEqual(d.actions(0).first?.toName, "dot")
        XCTAssertEqual(d.actors(0).map(\.name), ["dot", "alex", "old-car"], "the renamed actor keeps its place")
        XCTAssertEqual(problems(d), [])
        XCTAssertTrue(d.renameActor(0, "dot", to: "robin"))
        var e = ReelDraft.newReel()
        _ = e.addActor(0, use: Self.robin, x: 300, y: 1600)
        _ = e.addActor(0, use: Self.alex, x: 500, y: 1600)
        _ = e.addActor(0, use: Self.car, x: 200, y: 1840)
        _ = e.setActor(0, "old-car", "driver", .string("robin"))
        _ = e.setStart(0, "robin", .none)
        _ = e.addAction(0, actor: "alex", verb: "say", [("text", .string("Hi.")), ("to", .string("robin"))])
        _ = e.addAction(0, actor: "robin", verb: "say", [("text", .string("Hello."))])
        XCTAssertEqual(d.data, e.data, "renamed and renamed back gives the same bytes")
    }

    // MARK: 4. Go to: each kind of click target

    /// A street with the new reel's lamp post (0), a house front (1), a chair on the sidewalk with no id (2), robin and
    /// an old car.
    func goToStreet() -> ReelDraft {
        var d = ReelDraft.newReel()
        _ = d.addPiece(0, use: Self.front, x: 300, y: 1450)
        _ = d.addPiece(0, use: Self.chair, x: 1100, y: 1560)
        _ = d.addActor(0, use: Self.robin, x: 500, y: 1600)
        _ = d.addActor(0, use: Self.car, x: 1300, y: 1840)
        return d
    }

    func testEachKindOfGoToClickAddsTheRightActionAtTheEnd() throws {
        let base = goToStreet()
        XCTAssertEqual(problems(base), [])
        var d = base
        XCTAssertEqual(d.goTo(0, "robin", .ground(x: 390.6, y: 1470)), 0)
        XCTAssertEqual(d.actions(0).last?.verb, "walk")
        XCTAssertEqual(d.actions(0).last?.toPoint?.x, 391)
        XCTAssertEqual(d.actions(0).last?.toPoint?.y, 1470)

        XCTAssertEqual(d.goTo(0, "robin", .seat(2)), 1)
        XCTAssertEqual(d.actions(0).last?.verb, "sit")
        XCTAssertEqual(d.actions(0).last?.on, "kitchen-chair", "the seat had no id: it gets one in the same edit")
        XCTAssertEqual(d.piece(0, 2)?.id, "kitchen-chair")

        XCTAssertEqual(d.goTo(0, "robin", .vehicle("old-car")), 2)
        XCTAssertEqual(d.actions(0).last?.verb, "board")
        XCTAssertEqual(d.actions(0).last?.into, "old-car")

        XCTAssertEqual(d.goTo(0, "old-car", .road(x: 2400)), 3)
        XCTAssertEqual(d.actions(0).last?.verb, "drive")
        XCTAssertEqual(d.actions(0).last?.toX, 2400)

        XCTAssertNil(d.goTo(0, "old-car", .vehicle("old-car")), "a vehicle doesn't board itself")
        XCTAssertNil(d.goTo(0, "robin", .vehicle("nobody")))
        XCTAssertNil(d.goTo(0, "nobody", .ground(x: 1, y: 1)))
        XCTAssertEqual(d.actions(0).map(\.actor), ["robin", "robin", "robin", "old-car"])
        let t = text(d)
        for line in [#""verb": "walk""#, #""to": ["#, #""on": "kitchen-chair""#, #""into": "old-car""#, #""to": 2400"#] {
            XCTAssertTrue(t.contains(line), line)
        }
        XCTAssertFalse(t.contains("\"seconds\""), "no timing field is written")
        XCTAssertEqual(problems(d), [], "walk, sit on the chair, board the car, then the car drives off")

        // each click is one edit: removing the four actions and the id the seat was given leaves only the list the
        // first click made (the document's undo keeps the whole old draft, so it gives the old bytes exactly)
        var u = d
        for k in (0..<4).reversed() { XCTAssertTrue(u.removeAction(0, k)) }
        XCTAssertTrue(u.setPiece(0, 2, "id", nil))
        XCTAssertEqual(u.actions(0), [])
        var left = try json(u), was = try json(base)
        var sc = try XCTUnwrap((left["scenes"] as? [[String: Any]])?.first)
        XCTAssertEqual((sc.removeValue(forKey: "actions") as? [Any])?.count, 0, "only the empty actions list the first click made is left")
        left["scenes"] = [sc]
        was["scenes"] = was["scenes"] as? [[String: Any]]
        XCTAssertEqual(left as NSDictionary, was as NSDictionary)
    }

    func testAGoToClickOnAListThatExistsKeepsTheOrderAndItsUndoGivesTheSameBytes() throws {
        var d = compactReel()
        let before = d.data
        XCTAssertEqual(d.goTo(0, "kit", .ground(x: 900, y: 1650)), 1)
        XCTAssertTrue(text(d).contains(#""actions": [{"actor": "kit", "verb": "walk", "to": [600, 1600]}, {"actor": "kit", "verb": "walk", "to": [900, 1650]}]"#), text(d))
        XCTAssertTrue(d.removeAction(0, 1))
        XCTAssertEqual(d.data, before)
    }

    func testRetargetingChangesOnlyAnActionOfTheSameKind() throws {
        var d = goToStreet()
        XCTAssertEqual(d.goTo(0, "robin", .ground(x: 400, y: 1600)), 0)
        XCTAssertEqual(d.goTo(0, "robin", .seat(2)), 1)
        let before = d.data
        XCTAssertFalse(d.retarget(0, 0, .seat(2)), "a walk goes to the ground, not a seat")
        XCTAssertFalse(d.retarget(0, 1, .ground(x: 1, y: 1)))
        XCTAssertEqual(d.data, before)
        XCTAssertTrue(d.retarget(0, 0, .ground(x: 800, y: 1620)))
        XCTAssertEqual(d.actions(0)[0].toPoint?.x, 800)
        XCTAssertEqual(d.actions(0)[0].toPoint?.y, 1620)
        XCTAssertEqual(d.actions(0).count, 2, "retargeting adds nothing")
        XCTAssertTrue(d.retarget(0, 0, .ground(x: 400, y: 1600)))
        XCTAssertEqual(d.data, before, "and back gives the same bytes")
        XCTAssertEqual(ReelDraft.targetKind(ofVerb: "Walk"), "ground")
        XCTAssertEqual(ReelDraft.targetKind(ofVerb: "park"), "lane")
        XCTAssertNil(ReelDraft.targetKind(ofVerb: "say"))
    }

    func testTheGoToTargetUnderAClickIsASeatOrAVehicleNeverTheActorItself() throws {
        let d = goToStreet()
        let l = try layout(d)
        let chair = try XCTUnwrap(l.box(2)), car = try XCTUnwrap(l.box(.actor("old-car"))), robin = try XCTUnwrap(l.box(.actor("robin")))
        XCTAssertTrue(chair.seat)
        XCTAssertFalse(try XCTUnwrap(l.box(1)).seat, "the house front is a setting, not a seat")
        XCTAssertTrue(car.vehicle)
        XCTAssertFalse(robin.vehicle)
        XCTAssertEqual(l.goToTarget(CGPoint(x: chair.rect.midX, y: chair.rect.midY), actor: "robin", vehicle: false, slop: 3), .piece(2))
        XCTAssertEqual(l.goToTarget(CGPoint(x: car.rect.midX, y: car.rect.midY), actor: "robin", vehicle: false, slop: 3), .actor("old-car"))
        XCTAssertNil(l.goToTarget(CGPoint(x: robin.rect.midX, y: robin.rect.midY), actor: "robin", vehicle: false), "robin is ground to robin")
        XCTAssertNil(l.goToTarget(CGPoint(x: chair.rect.midX, y: chair.rect.midY), actor: "old-car", vehicle: true), "a vehicle only drives")
    }

    // MARK: 5. hit-testing over actors and pieces

    func testHitTestingChoosesTheTopmostOfActorsAndPieces() throws {
        var d = ReelDraft.newReel()
        XCTAssertTrue(d.removePiece(0, 0), "the lamp post")
        _ = d.addPiece(0, use: Self.front, x: 300, y: 1450)
        _ = d.addActor(0, use: Self.robin, x: 480, y: 1460)
        var l = try layout(d)
        let front = try XCTUnwrap(l.box(0)), robin = try XCTUnwrap(l.box(.actor("robin")))
        XCTAssertEqual(robin.actor, "robin")
        XCTAssertNil(robin.piece)
        let shared = try XCTUnwrap(points(robin).first { p in front.shapes.contains { $0.path.contains(p) } }, "robin stands in front of the house")
        XCTAssertEqual(l.hit(shared), .actor("robin"), "robin is nearer: drawn over the front")
        XCTAssertEqual(l.boxes.map(\.thing).last, .actor("robin"))

        XCTAssertTrue(d.setPiece(0, 0, "layer", .int(1)))
        l = try layout(d)
        XCTAssertEqual(l.hit(shared), .piece(0), "a higher layer is drawn over robin")

        XCTAssertTrue(d.setPiece(0, 0, "layer", nil))
        XCTAssertTrue(d.setActor(0, "robin", "layer", .int(-1)))
        l = try layout(d)
        XCTAssertEqual(l.hit(shared), .piece(0), "robin on a lower layer is behind the front")
    }

    func testAnActorIsLaidOutWhereItIsAtThePlayHead() throws {
        var d = ReelDraft.newReel()
        _ = d.addActor(0, use: Self.robin, x: 200, y: 1600)
        XCTAssertNotNil(d.goTo(0, "robin", .ground(x: 1200, y: 1600)))
        let r = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        let a = try XCTUnwrap(r.layout(scene: 0, t: 0)?.box(.actor("robin"))), b = try XCTUnwrap(r.layout(scene: 0, t: r.duration(scene: 0))?.box(.actor("robin")))
        XCTAssertLessThan(a.rect.midX, 400)
        XCTAssertGreaterThan(b.rect.midX, 1100, "at the end of the walk")
    }

    func testARiderInsideAVehicleIsNotHit() throws {
        var d = goToStreet()
        XCTAssertTrue(d.setActor(0, "old-car", "driver", .string("robin")))
        XCTAssertTrue(d.setStart(0, "robin", .none))
        let l = try layout(d)
        XCTAssertNil(l.box(.actor("robin")), "the driver is inside: drawn only as a head in the window, so the car is chosen")
        let car = try XCTUnwrap(l.box(.actor("old-car")))
        XCTAssertEqual(l.hit(CGPoint(x: car.rect.midX, y: car.rect.midY), slop: 3), .actor("old-car"))
        XCTAssertEqual(d.actor(0, "robin")?.start, ReelDraft.Start.none)
    }

    /// Points of the box's drawn shapes on a grid.
    func points(_ b: StageLayout.Box, step: CGFloat = 4) -> [CGPoint] {
        var out: [CGPoint] = []
        var y = b.rect.minY
        while y <= b.rect.maxY {
            var x = b.rect.minX
            while x <= b.rect.maxX {
                let p = CGPoint(x: x, y: y)
                if b.shapes.contains(where: { $0.path.contains(p) }) { out.append(p) }
                x += step
            }
            y += step
        }
        return out
    }

    // MARK: 6. a vehicle's lanes

    func testAVehicleOffTheRoadLandsOnTheNearestLanePoint() throws {
        var d = ReelDraft.newReel()
        _ = d.addActor(0, use: Self.car, x: 300, y: 1840)
        let l = try layout(d)
        XCTAssertEqual(l.lanes, [1760, 1840], "a street's far and near lanes (FORMAT-2 §2.2)")
        XCTAssertEqual(l.nearestLane(1600), 1760, "dropped on the sidewalk: the far lane")
        XCTAssertEqual(l.nearestLane(1690), 1760, "on the kerb: the far lane")
        XCTAssertEqual(l.nearestLane(1990), 1840, "past the front of the road: the near lane")
        XCTAssertEqual(l.nearestLane(1800), 1760, "half way: the far lane, as a drive picks it")
        // the lane the maker writes is the one a drive to that point keeps to, so --check has nothing to move
        XCTAssertTrue(d.moveActor(0, "old-car", x: 300, y: Double(l.nearestLane(1600)!)))
        XCTAssertNotNil(d.goTo(0, "old-car", .road(x: 900)))
        XCTAssertEqual(problems(d), [])
        let r = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertFalse(r.notes.contains { $0.contains("off the road") })

        var room = ReelDraft.newReel()
        XCTAssertTrue(room.setPlace(0, try XCTUnwrap(room.addPlace(frame: "room"))))
        XCTAssertTrue(try layout(room).lanes.isEmpty, "a room has no road")
    }

    // MARK: 7. the check

    func testAProblemOrANoteSelectsItsActorAndAction() throws {
        var d = goToStreet()
        _ = d.addActor(0, use: Self.alex, x: 700, y: 1600)
        XCTAssertNotNil(d.goTo(0, "robin", .seat(2)))
        XCTAssertNotNil(d.goTo(0, "alex", .seat(2)))
        XCTAssertTrue(d.setActor(0, "old-car", "driver", .string("nobody")))
        let r = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        let bad = try XCTUnwrap(r.problems.first { $0.contains("driver") }, "\(r.problems)")
        let hit = try XCTUnwrap(d.actor(forProblem: bad))
        XCTAssertEqual(hit.actor, "old-car")
        XCTAssertNil(hit.action)
        let taken = try XCTUnwrap(r.notes.first { $0.contains("is taken") }, "\(r.notes)")
        let t = try XCTUnwrap(d.actor(forProblem: taken))
        let second = try XCTUnwrap(["robin", "alex"].first { taken.contains("actor \($0) action") }, taken)
        XCTAssertEqual(t.actor, second, "the second sitter, whom the note names")
        XCTAssertEqual(t.action, d.actions(0).first { $0.actor == second && $0.verb == "sit" }?.index, "that sitter's sit, by its place in the scene")
        XCTAssertNil(d.actor(forProblem: "scene scene-1 piece 1: bad x"))
        XCTAssertNil(d.actor(forProblem: "the reel has a field \"x\" that is not used"))
        XCTAssertEqual(d.actor(forProblem: "scene scene-1 action 2: names nobody")?.actor, "alex", "a scene-numbered action")
    }

    // MARK: 8. actors already in a reel

    func testEveryBundledReelsActorMovedAndMovedBackSavesTheSameBytes() throws {
        var exercised = 0
        for url in ReelMakerTests.bundledHouseReels {
            let data = try Data(contentsOf: url)
            let base = try ReelDraft(data: data)
            var found: (s: Int, name: String, x: Double, y: Double)? = nil
            search: for s in base.scenes.indices {
                for a in base.actors(s) {
                    if case .point(let x, let y) = a.start, wholeStart(base, s, a.name) { found = (s, a.name, x, y); break search }
                }
            }
            guard let f = found else { continue }
            exercised += 1
            var d = base
            let actions = d.actions(f.s)
            XCTAssertTrue(d.moveActor(f.s, f.name, x: f.x + 37, y: f.y - 12), url.lastPathComponent)
            XCTAssertNotEqual(d.data, data, url.lastPathComponent)
            XCTAssertEqual(d.actions(f.s), actions, "\(url.lastPathComponent): the actions are untouched")
            XCTAssertTrue(d.moveActor(f.s, f.name, x: f.x, y: f.y), url.lastPathComponent)
            XCTAssertEqual(d.data, data, "\(url.lastPathComponent): moved and moved back gives the same bytes")
        }
        XCTAssertGreaterThanOrEqual(exercised, 10, "the bundled reels with an actor to move")
    }

    func wholeStart(_ d: ReelDraft, _ s: Int, _ name: String) -> Bool {
        guard let es = d.source.node(at: [.key("scenes"), .index(s), .key("start"), .key(name)])?.elements, es.count == 2 else { return false }
        return es.allSatisfy { e in if case .scalar(let t) = e.value { return !t.isEmpty && t.allSatisfy { $0.isNumber || $0 == "-" } }; return false }
    }

    func testABundledReelEditedThenUndoneBackSavesTheSameBytes() throws {
        let url = try XCTUnwrap(ReelMakerTests.bundledHouseReels.first { $0.path.contains("Street Scene") && $0.lastPathComponent == "trailer.reel" })
        let data = try Data(contentsOf: url)
        let base = try ReelDraft(data: data)
        let s = try XCTUnwrap(base.scenes.indices.first { base.actors($0).count >= 2 })
        let names = base.actors(s).map(\.name)
        var d = base
        // the edits the stage makes, each undone by its inverse, in reverse order
        let added = try XCTUnwrap(d.addActor(s, use: Self.robin, x: 640, y: 1600))
        let k = try XCTUnwrap(d.goTo(s, names[0], .ground(x: 700, y: 1600)))
        XCTAssertTrue(d.setActor(s, names[1], "layer", .int(3)))
        XCTAssertTrue(d.setHead(s, names[1], "top", .string("bun")))
        XCTAssertNotEqual(d.data, data)
        XCTAssertTrue(d.setHead(s, names[1], "top", nil))
        XCTAssertTrue(d.setActor(s, names[1], "layer", nil))
        XCTAssertTrue(d.removeAction(s, k))
        XCTAssertTrue(d.removeActor(s, added))
        XCTAssertEqual(d.data, data, "the hand-made layout, the unknown fields and the order all come back")
        XCTAssertEqual(d.actors(s).map(\.name), names)
    }

    func testFieldsTheInspectorDoesntShowAreKeptAndListed() throws {
        let s = #"{"format": "staging/2", "places": {"s": {"frame": "street"}}, "scenes": [{"id": "a", "place": "s", "actors": {"kit": {"use": "stock/cast/kit-the-child", "far": true, "head": {"skin": "skin3", "variants": {}}, "holds": {"use": "stock/interiors/crisp-packet", "hand": "far"}}}, "start": {"kit": [300, 1600]}}]}"#
        var d = try ReelDraft(data: Data(s.utf8))
        let a = try XCTUnwrap(d.actor(0, "kit"))
        XCTAssertEqual(a.keptKeys, ["far", "head.variants", "holds.hand"])
        XCTAssertEqual(a.head, ["skin": "skin3"])
        XCTAssertTrue(d.setHolds(0, "kit", "stock/interiors/crisp"))
        XCTAssertTrue(text(d).contains(#""holds": {"use": "stock/interiors/crisp", "hand": "far"}"#), "hand stays")
        XCTAssertTrue(d.setHead(0, "kit", "skin", nil))
        XCTAssertTrue(text(d).contains(#""head": {"variants": {}}"#), "a head field it doesn't show keeps the block")
        XCTAssertTrue(text(d).contains(#""far": true"#))
    }

    // MARK: 9. a street scene made in the maker

    func testAStreetSceneMadeFromHouseStockSavesReopensChecksAndPlays() throws {
        var d = ReelDraft.newReel(title: "The Stoop")
        XCTAssertTrue(d.removePiece(0, 0), "the new reel's lamp post")
        XCTAssertNotNil(d.addPiece(0, use: Self.front, x: 300, y: 1450))
        XCTAssertNotNil(d.addPiece(0, use: "stock/settings/front-door", x: 350, y: 1450))
        let chair = try XCTUnwrap(d.addPiece(0, use: Self.chair, x: 1000, y: 1560))
        let robin = try XCTUnwrap(d.addActor(0, use: Self.robin, x: 900, y: 1640))
        let alex = try XCTUnwrap(d.addActor(0, use: Self.alex, x: 1400, y: 1640))
        let jo = try XCTUnwrap(d.addActor(0, use: Self.jo, x: 100, y: 1620))
        let car = try XCTUnwrap(d.addActor(0, use: Self.car, x: 1500, y: 1760))
        // robin walks to the doorstep and sits there; alex sits on the chair; jo boards the car, which drives off
        XCTAssertNotNil(d.goTo(0, robin, .ground(x: 360, y: 1470)))
        XCTAssertNotNil(d.addAction(0, actor: robin, verb: "sit"))
        XCTAssertNotNil(d.goTo(0, alex, .seat(chair)))
        XCTAssertNotNil(d.goTo(0, jo, .vehicle(car)))
        XCTAssertNotNil(d.addAction(0, actor: car, verb: "stop", [("seconds", .int(8))]))
        XCTAssertNotNil(d.goTo(0, car, .road(x: 2400)))
        XCTAssertEqual(problems(d), [], "the street scene checks clean")

        let url = temp("stoop.reel")
        try d.data.write(to: url)
        let reopened = try ReelDraft(data: try Data(contentsOf: url))
        XCTAssertEqual(reopened.data, d.data)
        XCTAssertEqual(HouseReel.check(url.path).problems, [])
        let r = try HouseReel(path: url.path)
        let end = r.duration(scene: 0)
        let l = try XCTUnwrap(r.layout(scene: 0, t: end))
        XCTAssertNil(l.box(.actor(jo)), "jo is in the car by the end")
        let rb = try XCTUnwrap(l.box(.actor(robin)))
        XCTAssertLessThan(abs(rb.rect.midX - 400), 80, "robin ends on the doorstep")
        let ids = try StageRunner.open(url.path)
        XCTAssertEqual(ids, ["scene-1"])
        XCTAssertNotNil(StageRunner.image(sceneIndex: 0, t: end / 2))
    }
}
