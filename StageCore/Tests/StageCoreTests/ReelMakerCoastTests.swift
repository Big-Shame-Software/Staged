import CoreGraphics
import XCTest
@testable import StageCore

/// The reel maker's coast (RM5b, FORMAT-2 §16): an actor's rename reaches a coast's riders, a piece's id rename its
/// `down`, the add menu's Coast Down puts a coast at the play head (a slope piece without an id gets one), and the bar
/// inspector's Riders, Ends and To write their keys in the format's order and remove them at their defaults. Edits are
/// values, so an undo is the old draft whole: each test keeps the draft from before and compares the bytes. The slope
/// is a temporary catalogue's, made as HouseCoastTests makes its own; nothing in Tests/house/ is changed.
final class ReelMakerCoastTests: XCTestCase {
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

    /// A temporary catalogue with the little sled, two riders and a hill with a slope block.
    func catalogue() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rm5b-\(UUID().uuidString)", isDirectory: true)
        temps.append(dir)
        let cat = HouseGoldenTests.house.appendingPathComponent("catalogue/recipes")
        let rec = dir.appendingPathComponent("catalogue/recipes")
        for u in ["snow-queen/settings/little-sled", "snow-queen/cast/kai", "snow-queen/cast/gerda"] {
            let to = rec.appendingPathComponent(u + ".json")
            try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: cat.appendingPathComponent(u + ".json"), to: to)
        }
        var hills = try JSONSerialization.jsonObject(with: Data(contentsOf: cat.appendingPathComponent("plan-9/settings/cemetery-hill.json"))) as! [String: Any]
        let hr = try HouseRecipe(json: hills), sp = HouseRig.span(hr)
        hills["slope"] = ["line": HouseCoastTests.line.map { [Double(($0.x + 300) / 2.2 + sp.left), Double(($0.y - 1700) / 2.2 + hr.ground)] }]
        let hp = rec.appendingPathComponent("sl1/settings/hill.json")
        try FileManager.default.createDirectory(at: hp.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: hills).write(to: hp)
        return dir.appendingPathComponent("catalogue")
    }

    /// A reel with a hill (a piece with an id, or none), a sled and two riders, and a coast by the sled.
    func reel(hillID: String? = "hill", coast: String = #"{ "actor": "sled", "verb": "coast", "down": "hill", "riders": ["kai", "gerda"], "ends": "cut", "to": 1500, "seconds": 5 }"#) throws -> ReelDraft {
        let cat = try catalogue()
        let id = hillID.map { #""id": "\#($0)", "# } ?? ""
        let text = """
        {
          "format": "staging/2",
          "title": "Coast",
          "catalogue": "\(cat.path)",
          "places": { "hill": { "frame": "open" } },
          "scenes": [
            {
              "id": "run",
              "place": "hill",
              "pieces": [ { \(id)"use": "sl1/settings/hill", "x": -300, "y": 1700, "scale": 2.2 } ],
              "actors": {
                "sled": { "use": "snow-queen/settings/little-sled", "scale": 1.6, "layer": 1 },
                "kai": { "use": "snow-queen/cast/kai" },
                "gerda": { "use": "snow-queen/cast/gerda" }
              },
              "start": { "sled": [1066, 1353], "kai": [1150, 1353], "gerda": [1100, 1353] },
              "actions": [
                \(coast),
                { "actor": "kai", "verb": "say", "text": "Whee", "seconds": 2 }
              ]
            }
          ]
        }
        """
        return try ReelDraft(data: Data(text.utf8))
    }

    func text(_ d: ReelDraft) -> String { String(decoding: d.data, as: UTF8.self) }
    func problems(_ d: ReelDraft) -> [String] {
        HouseReel.check(data: d.data, reelDir: FileManager.default.temporaryDirectory).problems
    }
    /// An action as written, without the white space outside its strings.
    func action(_ d: ReelDraft, _ k: Int) -> String {
        guard let n = d.source.node(at: [.key("scenes"), .index(0), .key("actions"), .index(k)]) else { return "" }
        var t = ""
        ReelSource.write(n, into: &t)
        var out = "", inString = false
        for c in t { if c == "\"" { inString.toggle() }; if inString || !c.isWhitespace { out.append(c) } }
        return out
    }

    func testTheFixtureIsAGoodReel() throws {
        let d = try reel()
        XCTAssertEqual(problems(d), [])
        XCTAssertTrue(d.isCoast(0, 0))
        XCTAssertFalse(d.isCoast(0, 1))
    }

    // MARK: renames

    func testRenamingAnActorRenamesItInTheRidersOfEveryCoast() throws {
        let before = try reel()
        let original = before.data
        var d = before
        XCTAssertTrue(d.renameActor(0, "kai", to: "mattie"))
        XCTAssertEqual(action(d, 0), #"{"actor":"sled","verb":"coast","down":"hill","riders":["mattie","gerda"],"ends":"cut","to":1500,"seconds":5}"#)
        XCTAssertEqual(action(d, 1), #"{"actor":"mattie","verb":"say","text":"Whee","seconds":2}"#)
        XCTAssertEqual(problems(d), [])
        XCTAssertNotEqual(d.data, before.data)
        XCTAssertEqual(before.data, original, "the old draft is untouched, so undo gives its bytes")
        // a rider named in a second coast, and by a name that only looks alike, is renamed or left as it should be
        var two = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "hill", "riders": ["gerda", "kai"], "seconds": 5 }"#)
        XCTAssertTrue(two.renameActor(0, "gerda", to: "gerda2"))
        XCTAssertEqual(action(two, 0), #"{"actor":"sled","verb":"coast","down":"hill","riders":["gerda2","kai"],"seconds":5}"#)
        // renaming the sled itself still renames its own actions
        var sled = before
        XCTAssertTrue(sled.renameActor(0, "sled", to: "toboggan"))
        XCTAssertTrue(action(sled, 0).hasPrefix(#"{"actor":"toboggan","verb":"coast""#))
    }

    func testRenamingAPieceRenamesItInEveryCoastsDownAndNothingElse() throws {
        let before = try reel()
        var d = before
        XCTAssertTrue(d.renamePiece(0, 0, to: "slope"))
        XCTAssertEqual(d.piece(0, 0)?.id, "slope")
        XCTAssertEqual(action(d, 0), #"{"actor":"sled","verb":"coast","down":"slope","riders":["kai","gerda"],"ends":"cut","to":1500,"seconds":5}"#)
        XCTAssertEqual(action(d, 1), action(before, 1))
        XCTAssertEqual(problems(d), [])
        XCTAssertEqual(before.piece(0, 0)?.id, "hill", "the draft from before is untouched: undo gives its bytes")
        // the rest of the text is as it was: undoing by text gives the same bytes
        var back = d
        XCTAssertTrue(back.renamePiece(0, 0, to: "hill"))
        XCTAssertEqual(back.data, before.data)
        // a coast whose down is a written line, or another piece's id, isn't touched
        var line = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": [[1150, 1353], [1820, 1700]], "seconds": 5 }"#)
        let lineBefore = action(line, 0)
        XCTAssertTrue(line.renamePiece(0, 0, to: "slope"))
        XCTAssertEqual(action(line, 0), lineBefore)
        var other = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "elsewhere", "seconds": 5 }"#)
        XCTAssertTrue(other.renamePiece(0, 0, to: "slope"))
        XCTAssertTrue(action(other, 0).contains(#""down":"elsewhere""#))
    }

    // MARK: a piece rename's other references (RM7, D-0076)

    /// A reel that names the hill piece from every place a piece is named, and from places that only look alike.
    func refsReel(actorNamedHill: Bool = false, hillID: String = "hill") throws -> ReelDraft {
        let cat = try catalogue()
        let hillActor = actorNamedHill ? #", "hill": { "use": "snow-queen/cast/kai" }"# : ""
        let hillStart = actorNamedHill ? #", "hill": [900, 1353]"# : ""
        let hillActs = actorNamedHill
            ? #", { "actor": "hill", "verb": "say", "text": "Me too", "seconds": 2 }, { "actor": "kai", "verb": "give", "to": "hill", "seconds": 2 }"#
            : ""
        let text = """
        {
          "format": "staging/2",
          "title": "Refs",
          "catalogue": "\(cat.path)",
          "places": { "hill": { "frame": "open" } },
          "scenes": [
            {
              "id": "run",
              "place": "hill",
              "camera": { "fit": ["\(hillID)", "kai"] },
              "pieces": [
                { "id": "\(hillID)", "use": "sl1/settings/hill", "x": -300, "y": 1700, "scale": 2.2 },
                { "id": "box", "use": "snow-queen/settings/little-sled", "x": 1300, "on": "\(hillID)" },
                { "id": "hillside", "use": "snow-queen/settings/little-sled", "x": 1500, "y": 1700, "on": "hillsides" }
              ],
              "actors": {
                "kai": { "use": "snow-queen/cast/kai" },
                "gerda": { "use": "snow-queen/cast/gerda" }\(hillActor)
              },
              "start": { "kai": { "on": "\(hillID)", "x": 1150 }, "gerda": [1100, 1353]\(hillStart) },
              "actions": [
                { "actor": "kai", "verb": "sit", "on": "\(hillID)", "seconds": 2 },
                { "actor": "kai", "verb": "sit", "on": "ground", "seconds": 1 },
                { "actor": "gerda", "verb": "climb", "on": "\(hillID)", "seconds": 2 },
                { "actor": "gerda", "verb": "take", "what": "\(hillID)", "seconds": 2 },
                { "actor": "gerda", "verb": "say", "text": "\(hillID)", "on": "\(hillID)", "seconds": 2 },
                { "actor": "kai", "verb": "take", "what": "hillside", "seconds": 2 }\(hillActs)
              ]
            }
          ]
        }
        """
        return try ReelDraft(data: Data(text.utf8))
    }

    /// The check's lines with one name put back for another, so a reel's problems can be compared across a rename.
    func problems(_ d: ReelDraft, renaming new: String, to old: String) -> [String] {
        problems(d).map { $0.replacingOccurrences(of: new, with: old) }
    }

    func testRenamingAPieceFollowsItInASitAClimbATakeAStartAPieceAndTheCameraFit() throws {
        let before = try refsReel()
        let original = before.data
        var d = before
        XCTAssertTrue(d.renamePiece(0, 0, to: "slope"))
        XCTAssertEqual(action(d, 0), #"{"actor":"kai","verb":"sit","on":"slope","seconds":2}"#, "RM7 changes RM2's behaviour: a sit's on follows the piece")
        XCTAssertEqual(action(d, 1), #"{"actor":"kai","verb":"sit","on":"ground","seconds":1}"#, "the ground is never a piece")
        XCTAssertEqual(action(d, 2), #"{"actor":"gerda","verb":"climb","on":"slope","seconds":2}"#)
        XCTAssertEqual(action(d, 3), #"{"actor":"gerda","verb":"take","what":"slope","seconds":2}"#)
        XCTAssertEqual(action(d, 4), #"{"actor":"gerda","verb":"say","text":"hill","on":"hill","seconds":2}"#,
                       "a say's words, and an on that names no piece for a say, are left as written")
        XCTAssertEqual(action(d, 5), #"{"actor":"kai","verb":"take","what":"hillside","seconds":2}"#, "another piece's id that only starts alike")
        XCTAssertEqual(d.start(0, "kai"), .on("slope", x: 1150))
        XCTAssertEqual(d.start(0, "gerda"), .point(x: 1100, y: 1353))
        XCTAssertEqual(d.piece(0, 1)?.on, "slope")
        XCTAssertEqual(d.piece(0, 2)?.on, "hillsides", "a piece's on that names something else")
        XCTAssertEqual(d.piece(0, 2)?.id, "hillside")
        XCTAssertTrue(text(d).contains(#""fit": ["slope", "kai"]"#))
        // nothing new is wrong: the check reads the same, name for name
        XCTAssertEqual(problems(d, renaming: "slope", to: "hill"), problems(before))
        // one edit: the draft from before is untouched (undo gives its bytes), and renaming back gives them by text
        XCTAssertEqual(before.data, original)
        var back = d
        XCTAssertTrue(back.renamePiece(0, 0, to: "hill"))
        XCTAssertEqual(back.data, original)
        // the round trip: the renamed text reads back the same and writes the same bytes
        let reread = try ReelDraft(data: d.data)
        XCTAssertEqual(reread.data, d.data)
        XCTAssertEqual(reread.start(0, "kai"), .on("slope", x: 1150))
    }

    func testRenamingAPieceLeavesAnActorWithTheSameNameAlone() throws {
        let before = try refsReel(actorNamedHill: true)
        var d = before
        XCTAssertTrue(d.renamePiece(0, 0, to: "slope"))
        XCTAssertNotNil(d.actor(0, "hill"), "the actor keeps its name")
        XCTAssertEqual(d.start(0, "hill"), .point(x: 900, y: 1353))
        XCTAssertEqual(action(d, 6), #"{"actor":"hill","verb":"say","text":"Me too","seconds":2}"#)
        XCTAssertEqual(action(d, 7), #"{"actor":"kai","verb":"give","to":"hill","seconds":2}"#, "a give's to names an actor")
        XCTAssertEqual(action(d, 0), #"{"actor":"kai","verb":"sit","on":"slope","seconds":2}"#)
        XCTAssertTrue(text(d).contains(#""fit": ["slope", "kai"]"#), "a camera fit names the piece when an actor has the same name (the check says so)")
    }

    func testRenamingAPieceCalledGroundLeavesASitOnTheGround() throws {
        var d = try refsReel(hillID: "ground")
        XCTAssertTrue(d.renamePiece(0, 0, to: "slope"))
        XCTAssertEqual(action(d, 0), #"{"actor":"kai","verb":"sit","on":"ground","seconds":2}"#, "a sit on ground is the ground, whatever a piece is called")
        XCTAssertEqual(action(d, 2), #"{"actor":"gerda","verb":"climb","on":"slope","seconds":2}"#)
        XCTAssertEqual(d.start(0, "kai"), .on("slope", x: 1150))
        // and renaming a seat to ground leaves its sit naming the old id: it would otherwise sit on the ground
        var to = try refsReel()
        XCTAssertTrue(to.renamePiece(0, 0, to: "ground"))
        XCTAssertEqual(action(to, 0), #"{"actor":"kai","verb":"sit","on":"hill","seconds":2}"#)
        XCTAssertEqual(action(to, 2), #"{"actor":"gerda","verb":"climb","on":"ground","seconds":2}"#)
    }

    func testRemovingAPiecesIdLeavesEveryReferenceAsWritten() throws {
        let before = try refsReel()
        var d = before
        XCTAssertTrue(d.renamePiece(0, 0, to: ""))
        XCTAssertNil(d.piece(0, 0)?.id)
        XCTAssertEqual(action(d, 0), action(before, 0))
        XCTAssertEqual(d.start(0, "kai"), .on("hill", x: 1150))
        XCTAssertEqual(d.piece(0, 1)?.on, "hill")
    }

    // MARK: a still vehicle's row (RM7, D-0076)

    func testAStillVehicleHasItsOwnRowWithCoastSayThinkAndWait() throws {
        let d = try reel()
        let t = try timeline(d)
        XCTAssertEqual(t.row("sled")?.kind, .still)
        XCTAssertEqual(t.row("kai")?.kind, .person)
        XCTAssertEqual(ReelDraft.addVerbs(.still), ["coast", "say", "think", "stand"], "stand is the + menu's Wait (Stand)")
        for v in ["walk", "sit", "drive", "stop", "park", "take", "give", "board", "climb", "fly"] { XCTAssertFalse(ReelDraft.addVerbs(.still).contains(v), v) }
        XCTAssertEqual(ReelDraft.waitVerb(.still), "stand")
        XCTAssertEqual(ReelDraft.waitVerb(.vehicle), "stop")
        XCTAssertEqual(ReelDraft.waitVerb(.person), "stand")
    }

    /// The check's whole verdict on a draft: problems and fallbacks (a replaced word), which must both be empty.
    func unclean(_ d: ReelDraft) -> [String] {
        let c = HouseReel.check(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        return c.problems + c.fallbacks
    }

    func testAStillVehiclesWaitIsAStandWithNoPoseAndChecksClean() throws {
        let before = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "hill", "riders": ["kai", "gerda"], "to": 1500, "seconds": 5 }"#)
        let original = before.data
        var d = before
        let row = try XCTUnwrap(try timeline(d).row("sled"))
        // a say after the coast's end leaves a gap: the gap is filled with the sled's own wait
        let k = try XCTUnwrap(d.addAction(0, row: row, at: 8, verb: "say", [("text", .string("Down we go"))]))
        XCTAssertEqual(k, 2)
        XCTAssertEqual(action(d, 1), #"{"actor":"sled","verb":"stand","seconds":3}"#)
        XCTAssertEqual(action(d, 2), #"{"actor":"sled","verb":"say","text":"Down we go"}"#)
        XCTAssertEqual(unclean(d), [], "no problem, and no replaced word")
        let bar = try XCTUnwrap(try timeline(d).row("sled")?.bars.first { $0.index == 1 })
        XCTAssertTrue(bar.isWait)
        XCTAssertEqual(bar.label, "wait")
        XCTAssertEqual(before.data, original, "the old draft is untouched, so undo gives its bytes")
        // the menu's Wait adds one at the play head, and a wait before the coast checks clean too
        var w = before
        XCTAssertNotNil(w.addAction(0, row: row, at: 0, verb: ReelDraft.waitVerb(row.kind)))
        XCTAssertEqual(action(w, 0), #"{"actor":"sled","verb":"stand"}"#)
        XCTAssertEqual(unclean(w), [])
        // dragging the coast later puts the same wait before it
        var after = before
        let ps = try XCTUnwrap(try timeline(after).row("sled"))
        XCTAssertEqual(after.moveBar(0, row: ps, bar: 0, to: 1), .done)
        XCTAssertEqual(action(after, 0), #"{"actor":"sled","verb":"stand","seconds":1}"#)
        XCTAssertEqual(unclean(after), [])
    }

    func testAStillVehiclesWrittenStandStaysAWaitAndItsReelSavesAsItWas() throws {
        let d = try reel(coast: #"{ "actor": "sled", "verb": "stand", "seconds": 1 }"#)
        let bar = try XCTUnwrap(try timeline(d).row("sled")?.bars.first)
        XCTAssertTrue(bar.isWait, "a stand written before RM7 is still the sled's wait")
        // a pose is no sled's wait: a coaster refuses one
        let posed = try reel(coast: #"{ "actor": "sled", "verb": "stand", "pose": "arms-up", "seconds": 1 }"#)
        XCTAssertFalse(try XCTUnwrap(try timeline(posed).row("sled")?.bars.first).isWait)
        // reading a reel writes nothing: the bytes round-trip
        XCTAssertEqual(try ReelDraft(data: d.data).data, d.data)
    }

    // MARK: adding

    func timeline(_ d: ReelDraft) throws -> SceneTimeline {
        let r = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        return d.timeline(0, reel: r, drawn: r.sceneIDs.firstIndex(of: d.scenes[0].id))
    }

    func testCoastDownIsOfferedToVehiclesOnly() {
        XCTAssertTrue(ReelDraft.addVerbs(.vehicle).contains("coast"))
        for k in [TimelineRow.Kind.person, .animal, .flier, .voice, .notDrawn] { XCTAssertFalse(ReelDraft.addVerbs(k).contains("coast")) }
        XCTAssertEqual(ReelDraft.targetKind(ofVerb: "coast"), "slope")
        XCTAssertEqual(ReelDraft.GoToTarget.slope(0).verb, "coast")
    }

    func testAddingACoastToASlopePieceWithAnIdWritesDownAndNoSeconds() throws {
        let before = try reel(coast: #"{ "actor": "sled", "verb": "stand", "seconds": 1 }"#)
        let original = before.data
        var d = before
        let row = try XCTUnwrap(try timeline(d).row("sled"))
        let k = try XCTUnwrap(d.addAction(0, row: row, at: 1, verb: "coast", target: .slope(0)))
        XCTAssertEqual(k, 1)
        XCTAssertEqual(action(d, 1), #"{"actor":"sled","verb":"coast","down":"hill"}"#)
        XCTAssertEqual(d.piece(0, 0)?.id, "hill")
        XCTAssertEqual(problems(d), [])
        let bar = try XCTUnwrap(try timeline(d).row("sled")?.bars.first { $0.verb == "coast" })
        XCTAssertEqual(bar.length, HouseReel.defaultSeconds, accuracy: 1e-9, "no seconds written: the default holds")
        XCTAssertEqual(before.data, original, "the old draft is untouched, so undo gives its bytes")
        XCTAssertNotEqual(d.data, original)
    }

    func testAddingACoastToASlopePieceWithoutAnIdGivesItOneInTheSameEdit() throws {
        var d = try reel(hillID: nil, coast: #"{ "actor": "sled", "verb": "stand", "seconds": 1 }"#)
        XCTAssertNil(d.piece(0, 0)?.id)
        let old = d.data
        let row = try XCTUnwrap(try timeline(d).row("sled"))
        XCTAssertNotNil(d.addAction(0, row: row, at: 1, verb: "coast", target: .slope(0)))
        XCTAssertEqual(d.piece(0, 0)?.id, "hill", "the drawing's own name")
        XCTAssertEqual(action(d, 1), #"{"actor":"sled","verb":"coast","down":"hill"}"#)
        XCTAssertTrue(text(d).contains(#""id": "hill", "use""#), "the id is written first, as a piece has it")
        XCTAssertEqual(problems(d), [])
        XCTAssertNotEqual(d.data, old)
        // a click on something that isn't a piece adds nothing
        var none = d
        XCTAssertNil(none.addAction(0, row: row, at: 1, verb: "coast", target: .slope(7)))
        XCTAssertEqual(none.data, d.data)
    }

    func testTheClickPicksOnlyAPieceWhoseDrawingHasASlope() throws {
        let d = try reel()
        let h = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        let l = try XCTUnwrap(h.layout(scene: 0, t: 0))
        let hill = try XCTUnwrap(l.box(0))
        XCTAssertTrue(hill.slope)
        XCTAssertFalse(try XCTUnwrap(l.box(.actor("sled"))).slope)
        let on = CGPoint(x: hill.rect.midX, y: hill.rect.maxY - 2)
        XCTAssertEqual(l.slopePiece(on), 0)
        XCTAssertNil(l.slopePiece(CGPoint(x: hill.rect.minX - 5000, y: hill.rect.midY)), "off the hill")
        // a piece whose drawing has no slope (a chair) is not a slope
        let plain = try ReelDraft(data: Data(String(decoding: d.data, as: UTF8.self)
            .replacingOccurrences(of: "sl1/settings/hill", with: "snow-queen/settings/little-sled").utf8))
        let l2 = try XCTUnwrap(try HouseReel(data: plain.data, reelDir: FileManager.default.temporaryDirectory).layout(scene: 0, t: 0))
        XCTAssertFalse(try XCTUnwrap(l2.box(0)).slope)
        XCTAssertNil(l2.slopePiece(CGPoint(x: l2.box(0)!.rect.midX, y: l2.box(0)!.rect.midY)))
    }

    func testAClickOnASlopeRetargetsACoastAndNotAWalk() throws {
        var d = try reel(hillID: nil, coast: #"{ "actor": "sled", "verb": "coast", "down": "elsewhere", "seconds": 5 }"#)
        XCTAssertTrue(d.retarget(0, 0, .slope(0)))
        XCTAssertTrue(action(d, 0).contains(#""down":"hill""#))
        XCTAssertFalse(d.retarget(0, 1, .slope(0)), "a say goes nowhere")
    }

    // MARK: the inspector's rows

    func testRidersAreWrittenInTheOrderOfTheScenesActorsAndRemovedWhenNone() throws {
        let before = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "hill", "seconds": 5 }"#)
        var d = before
        XCTAssertTrue(d.setCoastRiders(0, 0, ["gerda", "kai"]))
        XCTAssertEqual(action(d, 0), #"{"actor":"sled","verb":"coast","down":"hill","seconds":5,"riders":["kai","gerda"]}"#, "the scene's order, in the format's place (after seconds)")
        XCTAssertEqual(d.coastFields(0, 0).riders, ["kai", "gerda"])
        XCTAssertFalse(d.setCoastRiders(0, 0, ["kai", "gerda"]), "the same riders change nothing")
        XCTAssertTrue(d.setCoastRiders(0, 0, ["gerda"]))
        XCTAssertEqual(action(d, 0), #"{"actor":"sled","verb":"coast","down":"hill","seconds":5,"riders":["gerda"]}"#)
        XCTAssertTrue(d.setCoastRiders(0, 0, []))
        XCTAssertEqual(d.data, before.data, "no riders: the key is removed, and the text is as it was")
        XCTAssertFalse(d.setCoastRiders(0, 0, []))
        XCTAssertFalse(d.setCoastRiders(0, 0, ["nobody"]), "only people the scene has")
        XCTAssertFalse(d.setCoastRiders(0, 1, ["kai"]), "a say isn't a coast")
        XCTAssertEqual(problems(d), [])
    }

    func testRidersAlreadyWrittenKeepTheirOrderAndANewOneGoesBehind() throws {
        var d = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "hill", "riders": ["gerda"], "seconds": 5 }"#)
        XCTAssertTrue(d.setCoastRiders(0, 0, ["gerda", "kai"]))
        XCTAssertEqual(d.coastFields(0, 0).riders, ["gerda", "kai"], "gerda stays in front, though kai comes first in the actors")
        let written = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "hill", "riders": ["gerda", "kai"], "seconds": 5 }"#)
        d = written
        XCTAssertFalse(d.setCoastRiders(0, 0, ["kai", "gerda"]), "the same riders, in their written order: no change")
        XCTAssertEqual(d.data, written.data)
    }

    func testEndsRestRemovesTheKeyAndCutWritesIt() throws {
        let before = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "hill", "seconds": 5 }"#)
        var d = before
        XCTAssertFalse(d.setCoastEnds(0, 0, cut: false))
        XCTAssertTrue(d.setCoastEnds(0, 0, cut: true))
        XCTAssertEqual(action(d, 0), #"{"actor":"sled","verb":"coast","down":"hill","seconds":5,"ends":"cut"}"#)
        XCTAssertTrue(d.coastFields(0, 0).cut)
        XCTAssertTrue(d.setCoastEnds(0, 0, cut: false))
        XCTAssertEqual(d.data, before.data)
        XCTAssertFalse(d.setCoastEnds(0, 1, cut: true))
    }

    func testToIsANumberAndEmptyRemovesIt() throws {
        let before = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": "hill", "riders": ["kai"], "ends": "cut", "seconds": 5 }"#)
        var d = before
        XCTAssertTrue(d.setCoastTo(0, 0, 1500.4))
        XCTAssertEqual(action(d, 0), #"{"actor":"sled","verb":"coast","to":1500,"down":"hill","riders":["kai"],"ends":"cut","seconds":5}"#,
                       "to goes where the format puts it: after the verb")
        XCTAssertEqual(d.coastFields(0, 0).to, 1500)
        XCTAssertTrue(d.setCoastTo(0, 0, 1600))
        XCTAssertTrue(d.setCoastTo(0, 0, nil))
        XCTAssertEqual(d.data, before.data)
        XCTAssertFalse(d.setCoastTo(0, 0, nil))
        XCTAssertFalse(d.setCoastTo(0, 0, .infinity))
        XCTAssertFalse(d.setCoastTo(0, 1, 5))
    }

    func testTheSlopeIsReadAsAPieceIdOrALine() throws {
        let d = try reel()
        XCTAssertEqual(d.coastFields(0, 0).down, "hill")
        let line = try reel(coast: #"{ "actor": "sled", "verb": "coast", "down": [[1150, 1353], [1820, 1700]], "seconds": 5 }"#)
        XCTAssertNil(line.coastFields(0, 0).down)
        XCTAssertTrue(line.coastFields(0, 0).hasDown)
        XCTAssertEqual(d.actionFields(0, 0).kept, [], "down, riders and ends are the inspector's own rows")
    }

    func testAnAddedCoastSavedIsAGoodReelThatPlays() throws {
        var d = try reel(hillID: nil, coast: #"{ "actor": "sled", "verb": "stand", "seconds": 1 }"#)
        let row = try XCTUnwrap(try timeline(d).row("sled"))
        XCTAssertNotNil(d.addAction(0, row: row, at: 1, verb: "coast", target: .slope(0)))
        let k = try XCTUnwrap(d.actions(0).first { $0.verb == "coast" }?.index)
        XCTAssertTrue(d.setCoastRiders(0, k, ["kai", "gerda"]))
        XCTAssertTrue(d.setCoastEnds(0, k, cut: true))
        let r = HouseReel.check(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertEqual(r.problems, [])
        let h = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertTrue(h.plans[0].actors.first { $0.name == "sled" }!.segs.contains { $0.coast != nil }, "the player coasts it")
    }
}
