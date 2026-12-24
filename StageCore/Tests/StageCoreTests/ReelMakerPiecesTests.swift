import CoreGraphics
import XCTest
@testable import StageCore

/// The reel maker's piece editing (RM2, D-0062): a piece added, moved, nudged, removed and set one field at a time,
/// each as the text it saves; the undo of each back to the same bytes; the stage's hit-testing and layout; the bands a
/// drop lands on; the problems that point at a piece; a card's time; and a furnished room that saves and plays.
final class ReelMakerPiecesTests: XCTestCase {
    static let heron = ReelMakerTests.root.appendingPathComponent("Examples/house/the-heron-on-the-high-road.reel")

    var temps: [URL] = []
    var savedCatalogues: [URL] = []
    /// New reels draw from the Mac's catalogues; here that is the bundled house stock, as the app sets it.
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
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("rm2-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        temps.append(d)
        return d.appendingPathComponent(name)
    }

    func text(_ d: ReelDraft) -> String { String(decoding: d.data, as: UTF8.self) }
    func problems(_ d: ReelDraft, reelDir: URL? = nil) -> [String] {
        HouseReel.check(data: d.data, reelDir: reelDir ?? FileManager.default.temporaryDirectory).problems
    }
    func heronDraft() throws -> ReelDraft { try ReelDraft(data: Data(contentsOf: Self.heron)) }
    var heronDir: URL { Self.heron.deletingLastPathComponent() }

    /// The indent a line holding `s` is written with.
    func indent(ofLineContaining s: String, in t: String) -> String? {
        guard let line = t.split(separator: "\n", omittingEmptySubsequences: false).first(where: { $0.contains(s) }) else { return nil }
        return String(line.prefix { $0 == " " || $0 == "\t" })
    }

    /// A reel with one street scene holding the given pieces (a JSON fragment each).
    func streetReel(pieces: String, extra: String = "") -> Data {
        Data(("{\"format\": \"staging/2\", \"title\": \"T\", \"places\": {\"s\": {\"frame\": \"street\", \"time\": \"day\"}}, "
            + "\"scenes\": [{\"id\": \"a\", \"place\": \"s\"\(extra), \"pieces\": [\(pieces)]}]}").utf8)
    }

    /// Every point of the grid over `r` at which one of the box's drawn shapes covers the point.
    func covered(_ b: StageLayout.Box, in r: CGRect, step: CGFloat = 6) -> [CGPoint] {
        var out: [CGPoint] = []
        var y = r.minY
        while y <= r.maxY {
            var x = r.minX
            while x <= r.maxX {
                let p = CGPoint(x: x, y: y)
                if b.shapes.contains(where: { $0.path.contains(p) }) { out.append(p) }
                x += step
            }
            y += step
        }
        return out
    }

    // MARK: 1. drop and add

    func testAddingAPieceWritesItsTextAtTheEnd() throws {
        var d = ReelDraft.newReel()
        let before = text(d)
        XCTAssertEqual(d.addPiece(0, use: "stock/interiors/sofa", x: 500, y: 1800), 1, "added after the lamp post")
        let t = text(d)
        XCTAssertTrue(t.contains("    {\n     \"use\": \"stock/settings/lamp-post\",\n     \"x\": 900,\n     \"y\": 1600\n    },\n    {\n"
                                 + "     \"use\": \"stock/interiors/sofa\",\n     \"x\": 500,\n     \"y\": 1800\n    }\n   ]"),
                      "a new piece is laid out in the file's indent, after the last one")
        XCTAssertEqual(t, before.replacingOccurrences(of: "    }\n   ]",
                                                      with: "    },\n    {\n     \"use\": \"stock/interiors/sofa\",\n     \"x\": 500,\n     \"y\": 1800\n    }\n   ]"),
                       "the rest of the text is unchanged")
        XCTAssertEqual(problems(d), [], "the added reel passes the check")
        XCTAssertEqual(d.pieces(0).map(\.use), ["stock/settings/lamp-post", "stock/interiors/sofa"])
    }

    func testAddingToASceneWithNoPiecesKeyCreatesTheList() throws {
        let data = Data(#"{"format": "staging/2", "places": {"s": {"frame": "street", "time": "day"}}, "scenes": [{"id": "a", "place": "s", "title": "Empty"}]}"#.utf8)
        var d = try ReelDraft(data: data)
        XCTAssertEqual(d.addPiece(0, use: "stock/settings/lamp-post", x: 900, y: 1600), 0)
        XCTAssertTrue(text(d).contains("\"pieces\": ["), "the scene gets a pieces list")
        XCTAssertEqual(d.pieces(0).count, 1)
        XCTAssertEqual(d.pieces(0).first?.x, 900)
        XCTAssertEqual(d.pieces(0).first?.y, 1600)
        XCTAssertEqual(problems(d), [])
    }

    func testAddingToTheHeronsFirstSceneWritesOneLineLikeItsNeighbours() throws {
        var d = try heronDraft()
        XCTAssertEqual(problems(d, reelDir: heronDir), [], "the worked example checks clean")
        XCTAssertEqual(d.addPiece(0, use: "stock/interiors/sofa", x: 500, y: 1800), 3)
        let t = text(d)
        XCTAssertTrue(t.contains("{ \"use\": \"stock/interiors/sofa\", \"x\": 500, \"y\": 1800 }"), "one line, the neighbours' gaps")
        XCTAssertEqual(indent(ofLineContaining: "\"use\": \"stock/interiors/sofa\"", in: t),
                       indent(ofLineContaining: "\"id\": \"reeds\"", in: t), "on the line indent of the piece before it")
        XCTAssertEqual(problems(d, reelDir: heronDir), [])
    }

    func testAddingAPieceWithABadUseChangesNothing() throws {
        var d = ReelDraft.newReel()
        let before = d.data
        XCTAssertNil(d.addPiece(0, use: "Not A Path", x: 500, y: 1800))
        XCTAssertEqual(d.data, before)
    }

    func testAddingRoundsToWholeUnitsAwayFromZero() throws {
        var d = ReelDraft.newReel()
        XCTAssertEqual(d.addPiece(0, use: "stock/interiors/sofa", x: 500.5, y: -2.5), 1)
        XCTAssertTrue(text(d).contains("\"x\": 501,\n     \"y\": -3\n"))
    }

    // MARK: 2. move, nudge, delete, and their undo

    func testMovingOnlyXChangesOnlyTheXLine() throws {
        let before = ReelDraft.newReel()
        var d = before
        XCTAssertTrue(d.movePiece(0, 0, x: 905, y: nil))
        XCTAssertEqual(text(d), text(before).replacingOccurrences(of: "\"x\": 900,", with: "\"x\": 905,"), "only the x value changed")
        XCTAssertFalse(d.movePiece(0, 0, x: 905, y: nil), "the same place changes nothing")
    }

    func testNudgeMovesXAndYAndItsInverseRestoresTheBytes() throws {
        let original = ReelDraft.newReel()
        var d = original
        XCTAssertTrue(d.movePiece(0, 0, x: 950, y: 1550))
        XCTAssertEqual(text(d), text(original).replacingOccurrences(of: "\"x\": 900,", with: "\"x\": 950,")
                                                .replacingOccurrences(of: "\"y\": 1600", with: "\"y\": 1550"))
        XCTAssertTrue(d.movePiece(0, 0, x: 895, y: 1595), "a nudge of -5")
        XCTAssertEqual(d.piece(0, 0)?.x, 895)
        XCTAssertEqual(d.piece(0, 0)?.y, 1595)
        XCTAssertTrue(d.movePiece(0, 0, x: 900, y: 1600), "the inverse edit")
        XCTAssertEqual(d.data, original.data, "moved and moved back gives the same bytes")
    }

    func testMovingRoundsToWholeUnits() throws {
        var d = ReelDraft.newReel()
        XCTAssertTrue(d.movePiece(0, 0, x: 905.5, y: 1600.4))
        XCTAssertEqual(d.piece(0, 0)?.x, 906)
        XCTAssertEqual(d.piece(0, 0)?.y, 1600)
    }

    func testUndoingAMoveRestoresTheOldDraft() throws {
        let before = ReelDraft.newReel()
        var d = before
        XCTAssertTrue(d.movePiece(0, 0, x: 1000, y: 1700))
        d = before
        XCTAssertEqual(d.data, before.data)
    }

    func testRemovingAPieceAndItsUndo() throws {
        let before = try heronDraft()
        var d = before
        XCTAssertTrue(d.removePiece(0, 1), "the raft")
        XCTAssertEqual(d.pieces(0).map(\.id), ["stage", "reeds"])
        let lines = text(before).split(separator: "\n", omittingEmptySubsequences: false)
        XCTAssertEqual(text(d).split(separator: "\n", omittingEmptySubsequences: false).map(String.init),
                       lines.filter { !$0.contains("\"id\": \"raft\"") }.map(String.init), "only the raft's line went")
        XCTAssertEqual(problems(d, reelDir: heronDir), [])
        d = before
        XCTAssertEqual(d.data, before.data, "the undo gives the same bytes")
    }

    func testRemovingTheLastPieceLeavesAnEmptyList() throws {
        let before = ReelDraft.newReel()
        var d = before
        XCTAssertTrue(d.removePiece(0, 0))
        XCTAssertTrue(text(d).contains("\"pieces\": []"))
        XCTAssertTrue(d.pieces(0).isEmpty)
        XCTAssertFalse(d.removePiece(0, 0), "there is no piece 1")
        d = before
        XCTAssertEqual(d.data, before.data)
    }

    // MARK: 3. every inspector field

    func testEveryShownFieldWritesAndUndoesToTheSameBytes() throws {
        let original = try heronDraft()
        // the raft is `{ "id": "raft", "use": "stock/settings/round-raft", "x": 980, "y": 1668 }` on one line
        // `on` a piece the raft isn't over: the check reports that and leaves the raft out, as it would for any reel
        let noStanding = ["scene bank piece raft: nothing of reeds to stand on at that x; it is left out"]
        let rows: [(key: String, value: ReelSource.Value, expect: String, revert: ReelSource.Value?, problems: [String])] = [
            ("id", .string("float"), "{ \"id\": \"float\", \"use\": \"stock/settings/round-raft\", \"x\": 980, \"y\": 1668 }", .string("raft"), []),
            ("use", .string("stock/settings/fire-hydrant"), "\"use\": \"stock/settings/fire-hydrant\", \"x\": 980", .string("stock/settings/round-raft"), []),
            ("x", .int(1000), "\"x\": 1000, \"y\": 1668 }", .int(980), []),
            ("y", .int(1700), "\"x\": 980, \"y\": 1700 }", .int(1668), []),
            ("scale", .double(0.75), "\"y\": 1668, \"scale\": 0.75 }", nil, []),
            ("flip", .bool(true), "\"y\": 1668, \"flip\": true }", .bool(false), []),
            ("variant", .string("ON"), "\"y\": 1668, \"variant\": \"ON\" }", nil, []),
            ("glow", .bool(true), "\"y\": 1668, \"glow\": true }", .bool(false), []),
            ("layer", .double(2), "\"y\": 1668, \"layer\": 2 }", nil, []),
            ("on", .string("reeds"), "\"y\": 1668, \"on\": \"reeds\" }", nil, noStanding),
            ("sink", .int(10), "\"y\": 1668, \"sink\": 10 }", nil, []),
            ("solid", .bool(true), "\"y\": 1668, \"solid\": true }", .bool(false), []),
            ("lean", .double(-0.5), "\"y\": 1668, \"lean\": -0.5 }", nil, []),
        ]
        for row in rows {
            var d = original
            XCTAssertTrue(d.setPiece(0, 1, row.key, row.value), row.key)
            XCTAssertTrue(text(d).contains(row.expect), "\(row.key): \(row.expect) in \(text(d))")
            XCTAssertEqual(problems(d, reelDir: heronDir), row.problems, row.key)
            XCTAssertTrue(d.setPiece(0, 1, row.key, row.revert), "\(row.key) back")
            XCTAssertEqual(d.data, original.data, "\(row.key): undone gives the same bytes")
        }
    }

    func testScaleWritesWholeNumbersAsIntegers() throws {
        var d = try heronDraft()
        XCTAssertTrue(d.setPiece(0, 1, "scale", .double(0.75)))
        XCTAssertTrue(d.setPiece(0, 1, "scale", .double(2)))
        XCTAssertTrue(text(d).contains("\"scale\": 2 }"), "2 is written as 2")
        XCTAssertEqual(d.piece(0, 1)?.scale, 2)
    }

    func testSettingAFieldToItsOwnValueChangesNothing() throws {
        var d = try heronDraft()
        let before = d.data
        XCTAssertFalse(d.setPiece(0, 1, "x", .int(980)))
        XCTAssertFalse(d.setPiece(0, 1, "id", .string("raft")))
        XCTAssertFalse(d.setPiece(0, 1, "flip", .bool(false)), "false for a key that isn't there is the default")
        XCTAssertFalse(d.setPiece(0, 1, "skip", .array([.int(1)])), "skip is kept as written, not edited here")
        XCTAssertFalse(d.setPiece(0, 1, "head", .string("x")))
        XCTAssertFalse(d.setPiece(0, 1, "nonsense", .int(1)))
        XCTAssertEqual(d.data, before)
    }

    func testEmptyStringRemovesTheKeyButNotUse() throws {
        var d = try heronDraft()
        let before = d.data
        XCTAssertTrue(d.setPiece(0, 1, "id", .string("")))
        XCTAssertNil(d.piece(0, 1)?.id)
        XCTAssertTrue(d.setPiece(0, 1, "id", .string("raft")))
        XCTAssertEqual(d.data, before)
        XCTAssertFalse(d.setPiece(0, 1, "use", .string("")), "a piece always has a use")
        XCTAssertEqual(d.piece(0, 1)?.use, "stock/settings/round-raft")
    }

    func testAUsePathThatIsNotACataloguePathIsRefused() throws {
        var d = try heronDraft()
        let before = d.data
        XCTAssertFalse(d.setPiece(0, 1, "use", .string("Not A Path")))
        XCTAssertEqual(d.data, before)
    }

    // MARK: 4. a hand-written reel, edited and undone

    func testAnOddlyWrittenReelEditedAndUndoneSavesTheSameBytes() throws {
        let odd = "{\t\"format\":\"staging/2\", \"title\" : \"Odd\",\n"
            + "\t\"places\": {\"road\": {\"frame\": \"street\", \"time\": \"day\"}},\n"
            + "\t\"scenes\": [\n"
            + "\t\t{\"id\": \"a\", \"place\": \"road\",\n"
            + "\t\t \"pieces\": [ {\"use\": \"stock/settings/lamp-post\", \"x-mine\": 1, \"x\": 900, \"y\": 1600, \"skip\": [1, 2]},\n"
            + "\t\t\t{ \"id\": \"bench\", \"use\": \"stock/settings/house-front\",\"x\":500,\"y\":1450 } ]}\n"
            + "\t]\n}"
        let original = Data(odd.utf8)
        var d = try ReelDraft(data: original)
        XCTAssertEqual(d.data, original)

        XCTAssertEqual(d.addPiece(0, use: "stock/interiors/rug", x: 700, y: 1800), 2)
        let s1 = d
        XCTAssertTrue(d.movePiece(0, 0, x: 950, y: 1550))
        XCTAssertTrue(d.setPiece(0, 1, "variant", .string("ON")))
        XCTAssertTrue(d.setPiece(0, 0, "flip", .bool(true)))
        XCTAssertEqual(d.piece(0, 0)?.keptKeys, ["x-mine", "skip"], "the unknown key and the skip list are kept through the edits")
        XCTAssertTrue(text(d).contains("\"x-mine\": 1") && text(d).contains("\"skip\": [1, 2]"))
        XCTAssertNotEqual(d.data, original)

        XCTAssertTrue(d.setPiece(0, 0, "flip", .bool(false)), "the inverse of flip")
        XCTAssertTrue(d.setPiece(0, 1, "variant", nil), "the inverse of the variant")
        XCTAssertTrue(d.movePiece(0, 0, x: 900, y: 1600), "the inverse of the move")
        d = s1
        XCTAssertTrue(d.removePiece(0, 2), "the rug's removal is undone by restoring the draft before the add")
        d = s1
        XCTAssertEqual(d.piece(0, 0)?.keptKeys, ["x-mine", "skip"])
        XCTAssertTrue(d.removePiece(0, 2), "the inverse of the add")
        XCTAssertEqual(d.data, original, "every edit undone gives the original bytes")
    }

    // MARK: 5. bundled reels

    func testMovingAPieceInEveryBundledReelAndBackRestoresTheBytes() throws {
        var exercised = 0
        for url in ReelMakerTests.bundledHouseReels {
            let data = try Data(contentsOf: url)
            let base = try ReelDraft(data: data)
            var found: (scene: Int, piece: Int, x: Double, y: Double)? = nil
            search: for (s, _) in base.scenes.enumerated() {
                for p in base.pieces(s) where p.isObject && p.on == nil {
                    guard let x = p.x, let y = p.y, wholeText(base, s, p.index, "x"), wholeText(base, s, p.index, "y") else { continue }
                    found = (s, p.index, x, y)
                    break search
                }
            }
            guard let f = found else { continue }
            exercised += 1
            var d = base
            XCTAssertTrue(d.movePiece(f.scene, f.piece, x: f.x + 37, y: f.y - 12), url.lastPathComponent)
            XCTAssertNotEqual(d.data, data, url.lastPathComponent)
            XCTAssertTrue(d.movePiece(f.scene, f.piece, x: f.x, y: f.y), url.lastPathComponent)
            XCTAssertEqual(d.data, data, "\(url.lastPathComponent): moved and moved back gives the same bytes")
        }
        XCTAssertGreaterThanOrEqual(exercised, 15, "the bundled reels with a piece to move")
    }

    /// Whether piece k's key is written as a whole number (no point or exponent), so a move writes it back the same.
    func wholeText(_ d: ReelDraft, _ s: Int, _ k: Int, _ key: String) -> Bool {
        guard case .scalar(let t)? = d.source.node(at: [.key("scenes"), .index(s), .key("pieces"), .index(k), .key(key)]) else { return false }
        return !t.isEmpty && t.allSatisfy { $0.isNumber || $0 == "-" }
    }

    // MARK: 6. hit-testing and the stage's layout

    func testTheTopmostPieceUnderThePointWins() throws {
        var d = ReelDraft.newReel()                                                  // 0: the lamp post at 900, 1600
        XCTAssertEqual(d.addPiece(0, use: "stock/settings/house-front", x: 600, y: 1450), 1)
        XCTAssertEqual(d.addPiece(0, use: "stock/settings/lamp-post", x: 600, y: 1600), 2)
        let reel = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        let l = try XCTUnwrap(reel.layout(scene: 0, t: 0))
        let front = try XCTUnwrap(l.box(1)), post = try XCTUnwrap(l.box(2))
        let overlap = try XCTUnwrap(covered(post, in: post.rect.intersection(front.rect)).first(where: { p in
            front.shapes.contains { $0.path.contains(p) }
        }), "the post and the house front share a point they both draw")

        XCTAssertEqual(l.hit(overlap), .piece(2), "the post is in front: lower on the ground")
        let sky = CGPoint(x: l.viewBox.minX + 1, y: l.viewBox.minY + 1)
        XCTAssertFalse([l.box(1), l.box(2)].contains { $0?.rect.contains(sky) ?? false }, "the corner of the view is empty sky")
        XCTAssertNil(l.hit(sky), "empty sky")

        // a layer above the post: the house front is drawn last, so it wins
        XCTAssertTrue(d.setPiece(0, 1, "layer", .double(1)))
        let l2 = try XCTUnwrap(try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory).layout(scene: 0, t: 0))
        XCTAssertEqual(l2.hit(overlap), .piece(1), "a higher layer is drawn over the post")
    }

    func testBoxesAreInWorldUnitsAndTheViewMapsBack() throws {
        var d = ReelDraft.newReel()
        _ = d.addPiece(0, use: "stock/settings/house-front", x: 600, y: 1450)
        let l = try XCTUnwrap(try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory).layout(scene: 0, t: 0))
        let r = try XCTUnwrap(l.box(1)?.rect)
        XCTAssertGreaterThan(r.width, 0)
        XCTAssertGreaterThan(r.height, 0)
        XCTAssertTrue(l.viewBox.intersects(r), "the box is in the view, in world units")
        XCTAssertLessThan(r.maxY, 2000, "the ground sits at most at the front of the world")
        for p in [CGPoint(x: 700, y: 1500), CGPoint(x: 0.2, y: 1234.5), CGPoint(x: 1000, y: 1900)] {
            let w = l.world(unit: l.unit(world: p))
            XCTAssertEqual(w.x, p.x, accuracy: 1e-6)
            XCTAssertEqual(w.y, p.y, accuracy: 1e-6)
        }
    }

    func testWithEqualLayerAndGroundTheLaterPieceInTheFileWins() throws {
        var d = ReelDraft.newReel()                                                  // 0: the lamp post at 900, 1600
        XCTAssertEqual(d.addPiece(0, use: "stock/settings/lamp-post", x: 900, y: 1600), 1)
        let l = try XCTUnwrap(try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory).layout(scene: 0, t: 0))
        let a = try XCTUnwrap(l.box(0)), b = try XCTUnwrap(l.box(1))
        let p = try XCTUnwrap(covered(b, in: b.rect).first { p in a.shapes.contains { $0.path.contains(p) } },
                              "the two posts share a point they both draw")
        XCTAssertEqual(l.hit(p), .piece(1))
    }

    // MARK: 7. bands and where a drop lands

    func testTheStreetsBandsAndDropPoints() {
        let f = "street"
        XCTAssertEqual(StageBands.place(frame: f, y: 900), 1450, "above the back band: onto its line")
        XCTAssertEqual(StageBands.place(frame: f, y: 1454.9), 1450, "back row line")
        XCTAssertEqual(StageBands.place(frame: f, y: 1455), 1455, "the sidewalk keeps the y")
        XCTAssertEqual(StageBands.place(frame: f, y: 1684.9), 1684.9)
        XCTAssertEqual(StageBands.place(frame: f, y: 1685), 1690, "the kerb line")
        XCTAssertEqual(StageBands.place(frame: f, y: 1694.9), 1690)
        XCTAssertEqual(StageBands.place(frame: f, y: 1695), 1695, "the road keeps the y")
        XCTAssertEqual(StageBands.place(frame: f, y: 2500), 1900, "nothing stands nearer than the front")
        XCTAssertEqual(StageBands.band(frame: f, y: 1454.9).name, "back")
        XCTAssertEqual(StageBands.band(frame: f, y: 1455).name, "walk")
        XCTAssertEqual(StageBands.band(frame: f, y: 1684.9).name, "walk")
        XCTAssertEqual(StageBands.band(frame: f, y: 1685).name, "kerb")
        XCTAssertEqual(StageBands.band(frame: f, y: 1694.9).name, "kerb")
        XCTAssertEqual(StageBands.band(frame: f, y: 1695).name, "road")
        XCTAssertEqual(StageBands.band(frame: f, y: 900).name, "back", "above the frame: the back band")
        XCTAssertEqual(StageBands.band(frame: f, y: 2500).name, "road", "below the front: the front band")
    }

    func testTheRoomsBandsAndDropPoints() {
        let f = "room"
        XCTAssertEqual(StageBands.place(frame: f, y: 900), 1300, "a wall keeps its height, clamped to the top")
        XCTAssertEqual(StageBands.place(frame: f, y: 1300), 1300)
        XCTAssertEqual(StageBands.place(frame: f, y: 1651.9), 1651.9, "the wall strip keeps the y")
        XCTAssertEqual(StageBands.place(frame: f, y: 1652), 1660, "against the wall: the wall line")
        XCTAssertEqual(StageBands.place(frame: f, y: 1667.9), 1660)
        XCTAssertEqual(StageBands.place(frame: f, y: 1668), 1668, "the floor keeps the y")
        XCTAssertEqual(StageBands.place(frame: f, y: 2500), 1900)
        XCTAssertEqual(StageBands.band(frame: f, y: 1651.9).name, "wall")
        XCTAssertEqual(StageBands.band(frame: f, y: 1652).name, "back")
        XCTAssertEqual(StageBands.band(frame: f, y: 1668).name, "floor")
        XCTAssertEqual(StageBands.band(frame: f, y: 900).name, "wall")
    }

    func testTheOpenCountrysBandsAndDropPoints() {
        let f = "open"
        XCTAssertEqual(StageBands.place(frame: f, y: 1000), 1450, "the horizon")
        XCTAssertEqual(StageBands.place(frame: f, y: 1459.9), 1450)
        XCTAssertEqual(StageBands.place(frame: f, y: 1460), 1460, "the ground keeps the y")
        XCTAssertEqual(StageBands.place(frame: f, y: 1694.9), 1694.9)
        XCTAssertEqual(StageBands.place(frame: f, y: 1695), 1695, "the near ground keeps the y")
        XCTAssertEqual(StageBands.place(frame: f, y: 2500), 1900)
        XCTAssertEqual(StageBands.band(frame: f, y: 1459.9).name, "far")
        XCTAssertEqual(StageBands.band(frame: f, y: 1460).name, "ground")
        XCTAssertEqual(StageBands.band(frame: f, y: 1695).name, "near")
    }

    func testMovingToABandSetsTheY() {
        let street = StageBands.bands(frame: "street")
        XCTAssertEqual(StageBands.y(moving: 1600, to: street[2]), 1690, "a kerb piece goes onto the kerb line")
        XCTAssertEqual(StageBands.y(moving: 1500, to: street[1]), 1500, "already on the sidewalk: the y stays")
        XCTAssertEqual(StageBands.y(moving: 1700, to: street[1]), 1570, "off the sidewalk: its middle")
        XCTAssertEqual(StageBands.y(moving: 1500, to: street[3]), 1798, "the road's middle")
        let room = StageBands.bands(frame: "room")
        XCTAssertEqual(StageBands.y(moving: 1800, to: room[1]), 1660, "a room's back band is its wall line")
    }

    // MARK: 8. problems select pieces

    func testAProblemSelectsItsPiece() throws {
        let data = Data(("{\"format\": \"staging/2\", \"title\": \"T\", \"places\": {\"s\": {\"frame\": \"street\", \"time\": \"day\"}}, "
            + "\"scenes\": [{\"id\": \"a\", \"place\": \"s\", \"pieces\": ["
            + "{\"id\": \"sofa\", \"use\": \"stock/settings/lamp-post\", \"x\": 900, \"y\": 1600, \"flip\": \"yes\"}, "
            + "{\"use\": \"stock/settings/lamp-post\", \"x\": \"far\", \"y\": 1600}, "
            + "{\"use\": \"stock/settings/house-front\", \"x\": 600, \"y\": 1450}]}]}").utf8)
        let d = try ReelDraft(data: data)
        let probs = problems(d)
        XCTAssertTrue(probs.contains("scene a piece sofa: bad flip; it is left out"), "\(probs)")
        XCTAssertTrue(probs.contains("scene a piece 2: bad x; it is left out"), "\(probs)")
        for p in probs where p.hasPrefix("scene a piece") {
            XCTAssertEqual(d.piece(forProblem: p)?.scene, 0, p)
        }
        XCTAssertEqual(probs.first { $0.contains("sofa") }.flatMap { d.piece(forProblem: $0)?.piece }, 0)
        XCTAssertEqual(probs.first { $0.contains("piece 2") }.flatMap { d.piece(forProblem: $0)?.piece }, 1)
        XCTAssertEqual(d.piece(forProblem: "scene a piece 3: a line about the good house front")?.piece, 2, "piece 3 is the third")
        XCTAssertNil(d.piece(forProblem: "scene a piece 4: bad x; it is left out"), "there is no piece 4")
    }

    // MARK: 9. a card's time

    func testLayoutIsNilDuringACardAndSetAfterIt() throws {
        let data = Data(("{\"format\": \"staging/2\", \"title\": \"T\", \"places\": {\"s\": {\"frame\": \"street\", \"time\": \"day\"}}, "
            + "\"scenes\": [{\"id\": \"a\", \"place\": \"s\", \"card\": {\"title\": \"T\", \"seconds\": 2}, "
            + "\"pieces\": [{\"use\": \"stock/settings/lamp-post\", \"x\": 900, \"y\": 1600}]}]}").utf8)
        let reel = try HouseReel(data: data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertNil(reel.layout(scene: 0, t: 1), "a card shows instead of the scene")
        XCTAssertNotNil(reel.layout(scene: 0, t: 2.5))
        XCTAssertEqual(reel.lead(scene: 0), 2)
    }

    // MARK: 10. a furnished room saves, reopens and plays

    func testARoomFurnishedFromTheStockSavesReopensAndPlays() throws {
        var d = ReelDraft.newReel(title: "Furnished")
        let room = try XCTUnwrap(d.addPlace(frame: "room"))
        XCTAssertTrue(d.setPlace(0, room))
        XCTAssertTrue(d.removePiece(0, 0), "the street's lamp post")
        func at(_ frame: String, _ y: CGFloat) -> Double { Double(StageBands.place(frame: frame, y: y)) }
        XCTAssertNotNil(d.addPiece(0, use: "stock/interiors/sofa", x: 300, y: at("room", 1800)))
        XCTAssertNotNil(d.addPiece(0, use: "stock/interiors/armchair", x: 900, y: at("room", 1790)))
        let tv = try XCTUnwrap(d.addPiece(0, use: "stock/interiors/television", x: 1200, y: at("room", 1660)))
        XCTAssertTrue(d.setPiece(0, tv, "variant", .string("ON")))
        XCTAssertNotNil(d.addPiece(0, use: "stock/interiors/rug", x: 500, y: at("room", 1850)))
        XCTAssertNotNil(d.addPiece(0, use: "stock/interiors/floor-lamp", x: 1400, y: at("room", 1780)))
        XCTAssertNotNil(d.addPiece(0, use: "stock/interiors/bookcase", x: 1600, y: at("room", 1660)))
        XCTAssertNotNil(d.addPiece(0, use: "stock/interiors/framed-picture", x: 1000, y: at("room", 1500)))
        XCTAssertEqual(d.pieces(0).count, 7)
        XCTAssertEqual(problems(d), [], "the furnished room checks clean")

        let url = temp("furnished.reel")
        try d.data.write(to: url)
        let reopened = try ReelDraft(data: try Data(contentsOf: url))
        XCTAssertEqual(reopened.data, d.data)
        XCTAssertEqual(HouseReel.check(url.path).problems, [])
        let ids = try StageRunner.open(url.path)
        XCTAssertEqual(ids, ["scene-1"])
        XCTAssertNotNil(StageRunner.image(sceneIndex: 0, t: 0.5))
    }

    // MARK: 11. variants and recipes

    func testTheTelevisionHasAnOnLookAndTheLampPostALitOne() throws {
        let tv = try XCTUnwrap(CatalogueBrowser.readRecipe(ReelMakerTests.house.appendingPathComponent("catalogue/recipes/stock/interiors/television.json")))
        XCTAssertTrue(HouseReel.variants(tv).contains("ON"))
        let post = try XCTUnwrap(CatalogueBrowser.readRecipe(ReelMakerTests.house.appendingPathComponent("catalogue/recipes/stock/settings/lamp-post.json")))
        XCTAssertTrue(HouseReel.variants(post).contains("LIT"))
    }

    func testTheRecipeOfAUseIsReadFromTheReel() throws {
        let reel = try HouseReel(data: ReelDraft.newReel().data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertTrue(HouseReel.variants(try XCTUnwrap(reel.recipe("stock/settings/lamp-post"))).contains("LIT"))
    }

    // MARK: from the independent review

    func testAnyTypedPositionIsAWholeUnitWithinTheSceneAndNeverTraps() {
        XCTAssertEqual(ReelDraft.unit(1e20), 100_000, "a huge typed number is clamped, not trapped")
        XCTAssertEqual(ReelDraft.unit(-1e300), -100_000)
        XCTAssertEqual(ReelDraft.unit(.nan), 0)
        XCTAssertEqual(ReelDraft.unit(.infinity), 0)
        XCTAssertEqual(ReelDraft.unit(-2.5), -3)
        var d = ReelDraft.newReel()
        XCTAssertTrue(d.setPiece(0, 0, "x", .int(ReelDraft.unit(99999999999999999999))))
        XCTAssertTrue(text(d).contains("\"x\": 100000,"))
        XCTAssertFalse(d.setPiece(0, 0, "lean", .double(.nan)), "a number that isn't finite is refused")
    }

    func testFractionalNumbersAreWrittenAsValidJSON() throws {
        for (v, t) in [(0.55, "0.55"), (2.0, "2"), (-0.0, "0"), (1e-7, "1e-07"), (1e16, "1e+16"), (-3.25, "-3.25")] {
            XCTAssertEqual(ReelSource.number(v), t)
            let parsed = try JSONSerialization.jsonObject(with: Data("[\(ReelSource.number(v))]".utf8)) as? [Double]
            XCTAssertEqual(parsed?.first ?? .nan, v, accuracy: abs(v) * 1e-12)
        }
    }

    func testAddingToAWindowsFileKeepsItsLineEndings() throws {
        let crlf = "{\r\n \"format\": \"staging/2\",\r\n \"places\": {\"s\": {\"frame\": \"street\"}},\r\n \"scenes\": [\r\n  {\r\n   \"id\": \"a\",\r\n   \"place\": \"s\",\r\n   \"pieces\": [\r\n    {\r\n     \"use\": \"stock/settings/lamp-post\",\r\n     \"x\": 900,\r\n     \"y\": 1600\r\n    }\r\n   ]\r\n  }\r\n ]\r\n}\r\n"
        var d = try ReelDraft(data: Data(crlf.utf8))
        XCTAssertEqual(d.addPiece(0, use: "stock/settings/ash-can", x: 1000, y: 1650), 1)
        XCTAssertTrue(d.setPiece(0, 1, "flip", .bool(true)))
        let t = text(d)
        XCTAssertFalse(t.replacingOccurrences(of: "\r\n", with: "").contains("\n"), "every line ends with CR LF")
        XCTAssertTrue(t.contains("    {\r\n     \"use\": \"stock/settings/ash-can\",\r\n     \"x\": 1000,\r\n     \"y\": 1650,\r\n     \"flip\": true\r\n    }\r\n   ]"), t)
        XCTAssertEqual(problems(d), [])
    }

    func testAddingToAnEmptyListAndToAListWithANonPiece() throws {
        var d = try ReelDraft(data: streetReel(pieces: ""))
        XCTAssertEqual(d.addPiece(0, use: "stock/settings/ash-can", x: 1000, y: 1650), 0)
        XCTAssertEqual(d.pieces(0).count, 1)
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: d.data))
        var e = try ReelDraft(data: streetReel(pieces: "7, {\"use\": \"stock/settings/lamp-post\", \"x\": 900, \"y\": 1600}"))
        XCTAssertFalse(e.pieces(0)[0].isObject)
        XCTAssertFalse(e.setPiece(0, 0, "flip", .bool(true)), "an entry that isn't a block of fields can't be set")
        XCTAssertFalse(e.movePiece(0, 0, x: 1, y: 1))
        XCTAssertTrue(e.removePiece(0, 0), "but it can be removed")
        XCTAssertEqual(e.pieces(0).first?.use, "stock/settings/lamp-post")
    }

    func testAProblemNamesTheLongestMatchingID() throws {
        let d = try ReelDraft(data: streetReel(pieces: """
            {"id": "bar", "use": "stock/settings/ash-can", "x": 1, "y": 1600}, {"id": "bar2", "use": "stock/settings/ash-can", "x": 100, "y": 1600}, {"use": "stock/settings/ash-can", "x": 200, "y": 1600}
            """))
        XCTAssertEqual(d.piece(forProblem: "scene a piece bar2: bad x; it is left out")?.piece, 1)
        XCTAssertEqual(d.piece(forProblem: "scene a piece bar: bad x; it is left out")?.piece, 0)
        XCTAssertEqual(d.piece(forProblem: "scene a piece 3: bad x; it is left out")?.piece, 2)
        XCTAssertNil(d.piece(forProblem: "scene a piece 1: bad x; it is left out"), "piece 1 has an id, so the check names it by that")
        XCTAssertNil(d.piece(forProblem: "scene b piece bar: bad x"), "no scene b")
    }

    func testAClickJustBesideAThinPoleChoosesThePoleNotWhatIsBehindIt() throws {
        var d = ReelDraft.newReel()                                                  // 0: the lamp post at 900, 1600
        XCTAssertEqual(d.addPiece(0, use: "stock/settings/house-front", x: 700, y: 1450), 1)
        XCTAssertTrue(d.setPiece(0, 1, "layer", .double(-1)))                        // behind the post
        let l = try XCTUnwrap(try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory).layout(scene: 0, t: 0))
        let post = try XCTUnwrap(l.box(0)), front = try XCTUnwrap(l.box(1))
        // a point on the pole, then the same point moved just off its edge, still over the house front
        let band = post.rect.intersection(front.rect)
        let on = try XCTUnwrap(covered(post, in: band, step: 1).first { p in front.shapes.contains { $0.path.contains(p) } })
        var off = on
        while post.shapes.contains(where: { $0.path.contains(off) }) { off.x += 0.5 }
        off.x += 1
        XCTAssertTrue(front.shapes.contains { $0.path.contains(off) }, "the house front is behind the point")
        XCTAssertEqual(l.hit(off, slop: 3), .piece(0), "within the slop of the pole: the pole")
        XCTAssertEqual(l.hit(off, slop: 0), .piece(1), "with no slop: the house front behind it")
    }
}
