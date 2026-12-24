import CoreGraphics
import XCTest
@testable import StageCore

/// The reel maker's words and camera (RM5a, D-0069): the cards, captions, marks, credit, rights, camera and camera moves
/// a reel's text holds, and what the edits write (each as its exact text, with the rest of the file unchanged); every
/// edit undone to the same bytes, on a small reel and on every bundled reel; a `devil-ears` mark kept as written; where
/// each new key goes; the timeline's four new rows against an independent sum from every bundled reel's text; their drags
/// and refusals; the camera as drawn; and a reel made in the maker that saves, reopens, checks clean and draws as made.
final class ReelMakerWordsTests: XCTestCase {
    static let robin = ReelMakerActorsTests.robin, alex = ReelMakerActorsTests.alex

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
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("rm5a-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        temps.append(d)
        return d.appendingPathComponent(name)
    }

    // MARK: helpers

    /// A node's text with the white space outside its strings taken out.
    func flat(_ n: ReelSource.Node) -> String {
        var t = ""
        ReelSource.write(n, into: &t)
        var out = "", inString = false, escaped = false
        for c in t {
            if inString {
                out.append(c)
                if escaped { escaped = false } else if c == "\\" { escaped = true } else if c == "\"" { inString = false }
            } else if c == "\"" { inString = true; out.append(c) }
            else if !c.isWhitespace { out.append(c) }
        }
        return out
    }
    func flat(_ d: ReelDraft) -> String { flat(d.source.root) }
    func flat(_ d: ReelDraft, _ path: [ReelSource.Step]) -> String { d.source.node(at: path).map(flat) ?? "(none)" }
    let sc = ReelDraft.scenePath(0)

    func reel(_ d: ReelDraft) throws -> HouseReel { try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory) }
    func problems(_ d: ReelDraft) -> [String] { HouseReel.check(data: d.data, reelDir: FileManager.default.temporaryDirectory).problems }
    func timeline(_ d: ReelDraft, _ i: Int = 0) throws -> SceneTimeline {
        let r = try reel(d)
        return d.timeline(i, reel: r, drawn: r.sceneIDs.firstIndex(of: d.scenes[i].id))
    }
    func item(_ d: ReelDraft, _ kind: TimelineExtraRow.Kind, _ what: TimelineItem.What, _ i: Int = 0) throws -> TimelineItem {
        let t = try timeline(d, i)
        return try XCTUnwrap(t.extras.first { $0.kind == kind }?.items.first { $0.what == what }, "\(kind) \(what)")
    }
    func close(_ a: Double, _ b: Double, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a, b, accuracy: 0.05, m, file: file, line: line)
    }

    /// Runs an edit that must succeed and checks the whole file's text changed from `before` to `after` and nowhere else.
    func edit(_ d: inout ReelDraft, _ before: String, _ after: String, file: StaticString = #filePath, line: UInt = #line,
              _ body: (inout ReelDraft) -> Bool) {
        let was = flat(d)
        XCTAssertEqual(was.components(separatedBy: before).count, 2, "'\(before)' is in the text once", file: file, line: line)
        XCTAssertTrue(body(&d), file: file, line: line)
        XCTAssertEqual(flat(d), was.replacingOccurrences(of: before, with: after), file: file, line: line)
    }
    /// Runs an edit that must be refused, and checks the bytes didn't change.
    func refused(_ d: inout ReelDraft, file: StaticString = #filePath, line: UInt = #line, _ body: (inout ReelDraft) -> Bool) {
        let was = d.data
        XCTAssertFalse(body(&d), file: file, line: line)
        XCTAssertEqual(d.data, was, "a refused edit changes nothing", file: file, line: line)
    }

    /// A scene with robin walking over (3 s) and saying a line. Written one key a line, as the house writes reels.
    func base(title: String = "Words") throws -> ReelDraft {
        var d = ReelDraft.newReel(title: title)
        let robin = try XCTUnwrap(d.addActor(0, use: Self.robin, x: 300, y: 1640))
        XCTAssertNotNil(d.goTo(0, robin, .ground(x: 700, y: 1640)))
        XCTAssertNotNil(d.addAction(0, actor: robin, verb: "say", [("text", .string("Hello there."))]))
        return d
    }
    /// The end of a scene's text: everything a new last key of scene 0 goes before.
    func plus(_ flatText: String, _ add: String) -> String { String(flatText.dropLast(3)) + add + "}]}" }

    // MARK: 1. cards

    func testACardIsAddedEditedAndTakenOut() throws {
        var d = try base()
        let b0 = d.data, f0 = flat(d)
        XCTAssertNil(d.card(0))
        XCTAssertTrue(d.addCard(0))
        XCTAssertEqual(flat(d), plus(f0, ",\"card\":{\"title\":\"scene-1\"}"), "titled with the scene's id when it has no title")
        XCTAssertFalse(d.addCard(0), "a card is there")
        XCTAssertEqual(d.card(0), ReelDraft.Card(title: "scene-1", lines: [], seconds: nil, isObject: true, kept: []))

        edit(&d, "\"title\":\"scene-1\"", "\"title\":\"Morning\"") { $0.setCardTitle(0, "  Morning \n") }
        refused(&d) { $0.setCardTitle(0, "Morning") }
        refused(&d) { $0.setCardTitle(0, "   ") }
        refused(&d) { $0.setCardTitle(0, String(repeating: "x", count: 161)) }
        XCTAssertTrue(d.setCardTitle(0, String(repeating: "x", count: 160)), "160 characters is the most")
        XCTAssertTrue(d.setCardTitle(0, "Morning"))

        // seconds before lines: a new key goes in the format's order (title, lines, seconds)
        edit(&d, "\"title\":\"Morning\"}", "\"title\":\"Morning\",\"seconds\":5}") { $0.setCardSeconds(0, 5.04) }
        edit(&d, "\"title\":\"Morning\",", "\"title\":\"Morning\",\"lines\":[\"one\",\"two\"],") { $0.setCardLines(0, [" one ", "", "two"]) }
        refused(&d) { $0.setCardLines(0, ["one", "two"]) }
        refused(&d) { $0.setCardLines(0, ["a", "b", "c", "d"]) }
        refused(&d) { $0.setCardLines(0, [String(repeating: "x", count: 81)]) }
        XCTAssertTrue(d.setCardLines(0, ["a", String(repeating: "x", count: 80), "c"]), "three lines of 80 is the most")
        XCTAssertTrue(d.setCardLines(0, ["one", "two"]))
        edit(&d, "\"seconds\":5}", "\"seconds\":4.5}") { $0.setCardSeconds(0, 4.46) }
        refused(&d) { $0.setCardSeconds(0, 4.5) }
        refused(&d) { $0.setCardSeconds(0, 0.4) }
        refused(&d) { $0.setCardSeconds(0, 61) }
        refused(&d) { $0.setCardSeconds(0, .nan) }
        XCTAssertTrue(d.setCardSeconds(0, 0.5))
        XCTAssertTrue(d.setCardSeconds(0, 60))
        XCTAssertEqual(d.card(0), ReelDraft.Card(title: "Morning", lines: ["one", "two"], seconds: 60, isObject: true, kept: []))
        XCTAssertEqual(problems(d), [])

        edit(&d, ",\"seconds\":60}", "}") { $0.setCardSeconds(0, nil) }
        refused(&d) { $0.setCardSeconds(0, nil) }
        edit(&d, ",\"lines\":[\"one\",\"two\"]", "") { $0.setCardLines(0, []) }
        refused(&d) { $0.setCardLines(0, ["  "]) }
        XCTAssertTrue(d.setCardTitle(0, "scene-1"))
        XCTAssertTrue(d.removeCard(0))
        XCTAssertEqual(d.data, b0, "added and taken out: the same bytes")
        XCTAssertFalse(d.removeCard(0))
        XCTAssertNil(d.card(1), "no such scene")
        XCTAssertFalse(d.addCard(3))
    }

    func testACardTakesItsScenesTitleAndAnythingElseIsKept() throws {
        var d = try base()
        XCTAssertTrue(d.setSceneTitle(0, "  Dawn  "))
        XCTAssertTrue(d.addCard(0))
        XCTAssertEqual(d.card(0)?.title, "Dawn", "the scene's title, trimmed")
        // a key the maker doesn't edit is listed and kept
        XCTAssertTrue(d.source.set("note", .string("keep me"), in: ReelDraft.cardPath(0)))
        XCTAssertEqual(d.card(0)?.kept, ["note"])
        XCTAssertTrue(d.setCardSeconds(0, 3))
        XCTAssertTrue(flat(d, ReelDraft.cardPath(0)).contains("\"note\":\"keep me\""))
        // a card that isn't a block of fields: every edit but taking it out is refused
        var e = try base()
        XCTAssertTrue(e.source.set("card", .string("Oops"), in: sc))
        XCTAssertEqual(e.card(0), ReelDraft.Card(title: nil, lines: [], seconds: nil, isObject: false, kept: []))
        XCTAssertFalse(e.addCard(0))
        refused(&e) { $0.setCardTitle(0, "x") }
        refused(&e) { $0.setCardLines(0, ["x"]) }
        refused(&e) { $0.setCardSeconds(0, 3) }
        refused(&e) { $0.setCardSeconds(0, nil) }
        XCTAssertTrue(e.removeCard(0))
    }

    func testTheOpeningCardCreditAndRightsAndWhereTheyGo() throws {
        var d = try base(title: "Words")
        let b0 = d.data
        // the opening takes the reel's title; each new top key goes where the house exporter puts it
        edit(&d, "\"title\":\"Words\",", "\"title\":\"Words\",\"opening\":{\"title\":\"Words\"},") { $0.addCard(nil) }
        XCTAssertEqual(d.card(nil)?.title, "Words")
        edit(&d, "\"opening\":{\"title\":\"Words\"},", "\"rights\":{\"notice\":\"Public domain.\"},\"opening\":{\"title\":\"Words\"},") {
            $0.setRightsNotice("  Public domain. ")
        }
        edit(&d, "\"title\":\"Words\",", "\"title\":\"Words\",\"credit\":\"By Hand\",") { $0.setCredit(" By Hand ") }
        XCTAssertEqual(d.source.root.members?.map(\.key).prefix(6).map { $0 }, ["format", "title", "credit", "rights", "opening", "places"])
        XCTAssertEqual(d.credit, "By Hand")
        XCTAssertEqual(d.rightsNotice, "Public domain.")
        XCTAssertEqual(d.rightsKept, [])
        refused(&d) { $0.setCredit("By Hand") }
        refused(&d) { $0.setRightsNotice("Public domain.") }
        refused(&d) { $0.setRightsNotice(String(repeating: "x", count: 401)) }
        XCTAssertTrue(d.setRightsNotice(String(repeating: "x", count: 400)), "400 characters is the most")
        XCTAssertTrue(d.setRightsNotice("Public domain."))
        edit(&d, "\"credit\":\"By Hand\",", "") { $0.setCredit("  ") }
        refused(&d) { $0.setCredit("") }
        edit(&d, "\"rights\":{\"notice\":\"Public domain.\"},", "") { $0.setRightsNotice(nil) }
        refused(&d) { $0.setRightsNotice("") }
        XCTAssertTrue(d.removeCard(nil))
        XCTAssertEqual(d.data, b0, "everything taken out again: the same bytes")

        // without the neighbours: with no title the key goes after the format; a reel with only credit puts rights after it
        var e = try base()
        XCTAssertTrue(e.setTitle(""))
        XCTAssertTrue(e.setRightsNotice("R."))
        XCTAssertTrue(e.addCard(nil))
        XCTAssertEqual(e.card(nil)?.title, "Title", "no reel title: Title")
        XCTAssertTrue(e.setCredit("C"))
        XCTAssertEqual(e.source.root.members?.map(\.key).prefix(5).map { $0 }, ["format", "credit", "rights", "opening", "places"])
        // opening after the rights, and rights after the credit, whichever came first
        var f = try base()
        XCTAssertTrue(f.setCredit("C"))
        XCTAssertTrue(f.addCard(nil))
        XCTAssertTrue(f.setRightsNotice("R."))
        XCTAssertEqual(f.source.root.members?.map(\.key).prefix(6).map { $0 }, ["format", "title", "credit", "rights", "opening", "places"])
        // a `rights` with another key keeps it; its notice goes first; taking the notice out keeps the rest
        var g = try base()
        XCTAssertTrue(g.source.set("rights", .object([("extra", .int(1))]), in: [], after: ["title"]))
        XCTAssertEqual(g.rightsKept, ["extra"])
        XCTAssertNil(g.rightsNotice)
        refused(&g) { $0.setRightsNotice(nil) }
        XCTAssertTrue(g.setRightsNotice("N."))
        XCTAssertEqual(flat(g, [.key("rights")]), "{\"notice\":\"N.\",\"extra\":1}")
        XCTAssertTrue(g.setRightsNotice(nil))
        XCTAssertEqual(flat(g, [.key("rights")]), "{\"extra\":1}")
        // a credit that isn't text is replaced
        XCTAssertTrue(g.source.set("credit", .int(5), in: [], after: ["title"]))
        XCTAssertEqual(g.credit, "")
        XCTAssertTrue(g.setCredit("Real"))
        XCTAssertEqual(g.credit, "Real")
    }

    // MARK: 2. captions, marks, and what rides on an action

    func testCaptionsAreAddedEditedAndRemoved() throws {
        var d = try base()
        let b0 = d.data, f0 = flat(d)
        XCTAssertEqual(d.captions(0), [])
        XCTAssertEqual(d.addCaption(0, at: 1.04, text: "  Once.  "), 0)
        XCTAssertEqual(flat(d), plus(f0, ",\"captions\":[{\"text\":\"Once.\",\"at\":1}]"))
        XCTAssertEqual(d.addCaption(0, at: 2.5, text: "Twice."), 1)
        XCTAssertEqual(flat(d, sc + [.key("captions")]), "[{\"text\":\"Once.\",\"at\":1},{\"text\":\"Twice.\",\"at\":2.5}]")
        XCTAssertEqual(d.captions(0).map(\.text), ["Once.", "Twice."])
        for (at, text) in [(-1.0, "x"), (3601, "x"), (1, "  "), (1, String(repeating: "x", count: 201)), (.nan, "x")] {
            let was = d.data
            XCTAssertNil(d.addCaption(0, at: at, text: text), "\(at) \(text.count)")
            XCTAssertEqual(d.data, was)
        }
        XCTAssertNil(d.addCaption(1, at: 0, text: "no such scene"))
        XCTAssertNotNil(d.addCaption(0, at: 3600, text: String(repeating: "x", count: 200)), "the most")
        XCTAssertTrue(d.removeCaption(0, 2))

        // a new key goes in the format's order (text, at, seconds, sound), whichever is written first
        let one = sc + [.key("captions"), .index(0)]
        edit(&d, "{\"text\":\"Once.\",\"at\":1}", "{\"text\":\"Once.\",\"at\":1,\"sound\":true}") { $0.setCaptionSound(0, 0, true) }
        edit(&d, "\"at\":1,\"sound\":true}", "\"at\":1,\"seconds\":3.5,\"sound\":true}") { $0.setCaptionSeconds(0, 0, 3.46) }
        refused(&d) { $0.setCaptionSound(0, 0, true) }
        refused(&d) { $0.setCaptionSeconds(0, 0, 3.5) }
        refused(&d) { $0.setCaptionSeconds(0, 0, 0.04) }
        refused(&d) { $0.setCaptionSeconds(0, 0, 3601) }
        refused(&d) { $0.setCaptionAt(0, 0, -0.5) }
        refused(&d) { $0.setCaptionAt(0, 0, 3601) }
        refused(&d) { $0.setCaptionAt(0, 0, 1) }
        refused(&d) { $0.setCaptionText(0, 0, "Once.") }
        refused(&d) { $0.setCaptionText(0, 0, "") }
        refused(&d) { $0.setCaptionText(0, 5, "x") }
        edit(&d, "{\"text\":\"Once.\",\"at\":1,", "{\"text\":\"Again.\",\"at\":1.2,") { var e = $0; let ok = e.setCaptionText(0, 0, "Again.") && e.setCaptionAt(0, 0, 1.2); $0 = e; return ok }
        XCTAssertEqual(d.captions(0)[0], ReelDraft.Caption(index: 0, text: "Again.", at: 1.2, seconds: 3.5, sound: true, isObject: true, kept: []))
        edit(&d, "\"at\":1.2,", "") { $0.setCaptionAt(0, 0, nil) }
        refused(&d) { $0.setCaptionAt(0, 0, nil) }
        edit(&d, "\"seconds\":3.5,", "") { $0.setCaptionSeconds(0, 0, nil) }
        edit(&d, ",\"sound\":true", "") { $0.setCaptionSound(0, 0, false) }
        refused(&d) { $0.setCaptionSound(0, 0, false) }
        XCTAssertNotNil(d.source.node(at: one))
        XCTAssertEqual(problems(d), [])
        // removing the last entry takes the key
        XCTAssertTrue(d.removeCaption(0, 0))
        XCTAssertNotNil(d.source.node(at: sc + [.key("captions")]))
        XCTAssertTrue(d.removeCaption(0, 0))
        XCTAssertNil(d.source.node(at: sc + [.key("captions")]), "the last caption takes the key with it")
        XCTAssertEqual(d.data, b0)
        XCTAssertFalse(d.removeCaption(0, 0))
    }

    func testAnActionsOwnCaptionAndMarkAreReadAndWrittenByTheActionEdit() throws {
        var d = try base()
        let b0 = d.data
        // a caption rides on an action that isn't a say or a think (those have their own words)
        XCTAssertEqual(d.actionWords(0, 0).caption, nil)
        edit(&d, "\"to\":[700,1640]}", "\"to\":[700,1640],\"caption\":\"A line.\"}") { $0.setAction(0, 0, "caption", .string("A line.")) }
        XCTAssertEqual(d.actionWords(0, 0).caption, "A line.")
        edit(&d, "\"caption\":\"A line.\"}", "\"caption\":\"A line.\",\"mark\":\"horns\"}") { $0.setAction(0, 0, "mark", .string("horns")) }
        XCTAssertEqual(d.actionWords(0, 0).mark, "horns")
        XCTAssertEqual(d.actionWords(0, 1).mark, nil)
        XCTAssertEqual(problems(d), [])
        // the mark's word is read as written
        XCTAssertTrue(d.setAction(0, 0, "mark", .string("anti-halo")))
        XCTAssertEqual(d.actionWords(0, 0).mark, "anti-halo")
        XCTAssertTrue(d.setAction(0, 0, "mark", .string("sparkles")))
        XCTAssertEqual(d.actionWords(0, 0).mark, "sparkles")
        XCTAssertTrue(d.setAction(0, 0, "mark", nil))
        XCTAssertTrue(d.setAction(0, 0, "caption", nil))
        XCTAssertEqual(d.data, b0, "written and taken out: the same bytes")
        XCTAssertEqual(d.actionWords(0, 9).caption, nil, "no such action")
    }

    func testAMarkIsAddedEditedAndRemovedAndItsWordIsNeverRewritten() throws {
        var d = try base()
        let alex = try XCTUnwrap(d.addActor(0, use: Self.alex, x: 1300, y: 1640))
        let b0 = d.data, f0 = flat(d)
        XCTAssertEqual(d.addMark(0, actor: "robin", from: 0.54, to: 2.04), 0)
        XCTAssertEqual(flat(d), plus(f0, ",\"marks\":[{\"mark\":\"horns\",\"actor\":\"robin\",\"from\":0.5,\"to\":2}]"))
        XCTAssertEqual(d.marks(0), [ReelDraft.MarkEntry(index: 0, mark: "horns", actor: "robin", from: 0.5, to: 2, isObject: true, kept: [])])
        for (a, f, t) in [("nobody", 0.0, 1.0), ("robin", 2, 2), ("robin", 3, 1), ("robin", -1, 1), ("robin", 0, .nan)] {
            let was = d.data
            XCTAssertNil(d.addMark(0, actor: a, from: f, to: t), "\(a) \(f) \(t)")
            XCTAssertEqual(d.data, was)
        }
        XCTAssertEqual(problems(d), [])
        edit(&d, "\"from\":0.5,", "\"from\":1,") { $0.setMarkFrom(0, 0, 1) }
        edit(&d, "\"to\":2}", "\"to\":2.5}") { $0.setMarkTo(0, 0, 2.5) }
        refused(&d) { $0.setMarkTo(0, 0, 1) }
        refused(&d) { $0.setMarkFrom(0, 0, 2.5) }
        refused(&d) { $0.setMarkFrom(0, 0, -1) }
        refused(&d) { $0.setMarkFrom(0, 0, 1) }
        edit(&d, "\"mark\":\"horns\",\"actor\":\"robin\"", "\"mark\":\"horns\",\"actor\":\"\(alex)\"") { $0.setMarkActor(0, 0, alex) }
        refused(&d) { $0.setMarkActor(0, 0, "nobody") }
        refused(&d) { $0.setMarkActor(0, 0, alex) }
        refused(&d) { $0.setMarkFrom(0, 3, 1) }
        edit(&d, "\"from\":1,", "") { $0.setMarkFrom(0, 0, nil) }
        edit(&d, ",\"to\":2.5", "") { $0.setMarkTo(0, 0, nil) }
        refused(&d) { $0.setMarkTo(0, 0, nil) }
        XCTAssertTrue(d.setMarkActor(0, 0, "robin"))
        // from and to put back after being taken out: the format's order
        XCTAssertTrue(d.setMarkTo(0, 0, 2))
        XCTAssertTrue(d.setMarkFrom(0, 0, 0.5))
        XCTAssertEqual(flat(d, sc + [.key("marks")]), "[{\"mark\":\"horns\",\"actor\":\"robin\",\"from\":0.5,\"to\":2}]")
        XCTAssertTrue(d.removeMark(0, 0))
        XCTAssertNil(d.source.node(at: sc + [.key("marks")]))
        XCTAssertEqual(d.data, b0)
        XCTAssertFalse(d.removeMark(0, 0))
    }

    func testAMarkWrittenDevilEarsKeepsItsWordThroughEveryEdit() throws {
        var d = try base()
        let alex = try XCTUnwrap(d.addActor(0, use: Self.alex, x: 1300, y: 1640))
        XCTAssertNotNil(d.addMark(0, actor: "robin", from: 0.5, to: 2))
        XCTAssertNotNil(d.addMark(0, actor: "robin", from: 1, to: 3))
        for (k, word) in ["devil-ears", "anti-halo"].enumerated() {
            XCTAssertTrue(d.source.set("mark", .string(word), in: sc + [.key("marks"), .index(k)]))
        }
        XCTAssertEqual(problems(d), [], "the other names are read as horns")
        for k in 0...1 {
            let word = d.marks(0)[k].mark
            XCTAssertTrue(d.setMarkActor(0, k, alex))
            XCTAssertTrue(d.setMarkFrom(0, k, 0.2))
            XCTAssertTrue(d.setMarkTo(0, k, 3.3))
            XCTAssertTrue(d.setMarkFrom(0, k, nil))
            XCTAssertTrue(d.setMarkTo(0, k, 4))
            XCTAssertEqual(d.marks(0)[k].mark, word, "entry \(k) keeps its word")
        }
        XCTAssertEqual(d.marks(0).map(\.mark), ["devil-ears", "anti-halo"])
        // dragged on the timeline too
        var e = try base()
        XCTAssertNotNil(e.addMark(0, actor: "robin", from: 1, to: 3))
        XCTAssertTrue(e.source.set("mark", .string("devil-ears"), in: sc + [.key("marks"), .index(0)]))
        let t = try timeline(e), m = try item(e, .marks, .mark(0))
        XCTAssertEqual(e.moveItem(0, m, to: t.lead + 2, timeline: t), .done)
        XCTAssertEqual(e.marks(0)[0].mark, "devil-ears")
        XCTAssertEqual(e.marks(0)[0].from, 2)
    }

    // MARK: 3. the camera and camera moves

    func testTheCameraIsReadAndWrittenInWholeUnits() throws {
        var d = try base()
        let f0 = flat(d), b0 = d.data
        XCTAssertNil(d.camera(0))
        edit(&d, "\"place\":\"street\",", "\"place\":\"street\",\"camera\":{\"x\":100,\"y\":200,\"w\":1600},") { $0.setCamera(0, x: 100.4, y: 199.6, w: 1600) }
        XCTAssertEqual(d.camera(0), ReelDraft.Camera(x: 100, y: 200, w: 1600, fit: nil, pad: nil, isObject: true, kept: []))
        refused(&d) { $0.setCamera(0, x: 100, y: 200, w: 1600) }
        refused(&d) { $0.setCamera(0, x: 100, y: 200, w: 9) }
        refused(&d) { $0.setCamera(0, x: .nan, y: 200, w: 900) }
        refused(&d) { $0.setCamera(1, x: 0, y: 0, w: 900) }
        edit(&d, "\"x\":100,", "\"x\":-50,") { $0.setCameraField(0, "x", -50.2) }
        edit(&d, "\"y\":200,", "\"y\":300,") { $0.setCameraField(0, "y", 300) }
        edit(&d, "\"w\":1600}", "\"w\":1200}") { $0.setCameraField(0, "w", 1200) }
        refused(&d) { $0.setCameraField(0, "w", 1200) }
        refused(&d) { $0.setCameraField(0, "w", 9) }
        refused(&d) { $0.setCameraField(0, "fit", 3) }
        refused(&d) { $0.setCameraField(0, "x", .infinity) }
        XCTAssertTrue(d.setCameraField(0, "x", 9_999_999))
        XCTAssertEqual(d.camera(0)?.x, 100_000, "within the numbers a scene may hold, as a piece's")
        XCTAssertEqual(problems(d), [])
        // a camera that fits names: its fields can't be set one at a time; setting the whole camera replaces it
        XCTAssertTrue(d.source.set("camera", .object([("fit", .array([.string("robin")])), ("pad", .int(40)), ("note", .int(1))]), in: sc, after: ["place"]))
        XCTAssertEqual(d.camera(0), ReelDraft.Camera(x: nil, y: nil, w: nil, fit: ["robin"], pad: 40, isObject: true, kept: ["note"]))
        refused(&d) { $0.setCameraField(0, "x", 3) }
        XCTAssertTrue(d.setCamera(0, x: 0, y: 0, w: 900))
        XCTAssertEqual(flat(d, sc + [.key("camera")]), "{\"x\":0,\"y\":0,\"w\":900}")
        // undone: the camera taken out puts back the bytes
        XCTAssertTrue(d.source.remove("camera", in: sc))
        XCTAssertEqual(flat(d), f0)
        XCTAssertEqual(d.data, b0)
    }

    func testACameraMoveNeedsACameraAndIsWrittenInTheFormatsOrder() throws {
        var d = try base()
        let b0 = d.data
        XCTAssertNil(d.addPan(0, at: 1, seconds: 2, to: 500, y: 300, w: 800), "no camera to start from, and none given")
        XCTAssertEqual(d.data, b0)
        XCTAssertEqual(d.addPan(0, at: 1.04, seconds: 2, to: 500.4, y: 300, w: 800, camera: (x: 100, y: 200, w: 1600)), 0)
        let keys = d.source.node(at: sc)?.members?.map(\.key)
        XCTAssertEqual(keys, ["id", "place", "camera", "pieces", "actors", "start", "actions", "shots"], "camera in the scene's order, shots after the actions")
        XCTAssertEqual(flat(d, sc + [.key("camera")]), "{\"x\":100,\"y\":200,\"w\":1600}")
        XCTAssertEqual(flat(d, sc + [.key("shots")]), "[{\"at\":1,\"pan\":{\"x\":500,\"y\":300,\"w\":800},\"seconds\":2}]")
        XCTAssertEqual(d.shots(0), [ReelDraft.Shot(index: 0, at: 1, seconds: 2, panX: 500, panY: 300, panW: 800, isPan: true, isObject: true, kept: [])])
        // the camera that was there stays: a camera given is only for a scene with none
        XCTAssertEqual(d.addPan(0, at: 3, seconds: 1, to: 0, y: 0, w: 900, camera: (x: 9, y: 9, w: 9)), 1)
        XCTAssertEqual(flat(d, sc + [.key("camera")]), "{\"x\":100,\"y\":200,\"w\":1600}")
        let was = d.data
        XCTAssertNil(d.addPan(0, at: -1, seconds: 1, to: 0, y: 0, w: 900))
        XCTAssertNil(d.addPan(0, at: 3601, seconds: 1, to: 0, y: 0, w: 900))
        XCTAssertNil(d.addPan(0, at: 1, seconds: 0.04, to: 0, y: 0, w: 900))
        XCTAssertNil(d.addPan(0, at: 1, seconds: 3601, to: 0, y: 0, w: 900))
        XCTAssertNil(d.addPan(0, at: 1, seconds: 1, to: 0, y: 0, w: 9))
        XCTAssertNil(d.addPan(0, at: 1, seconds: 1, to: .nan, y: 0, w: 900))
        XCTAssertNil(d.addPan(4, at: 1, seconds: 1, to: 0, y: 0, w: 900))
        XCTAssertEqual(d.data, was, "refused pans change nothing")
        XCTAssertTrue(d.removeShot(0, 1))

        edit(&d, "\"at\":1,\"pan\"", "\"at\":2,\"pan\"") { $0.setShotAt(0, 0, 2.04) }
        edit(&d, "\"seconds\":2}", "\"seconds\":1.5}") { $0.setShotSeconds(0, 0, 1.54) }
        edit(&d, "\"pan\":{\"x\":500,", "\"pan\":{\"x\":-5,") { $0.setPanField(0, 0, "x", -5) }
        edit(&d, "\"y\":300,\"w\":800}", "\"y\":310,\"w\":800}") { $0.setPanField(0, 0, "y", 310) }
        edit(&d, "\"w\":800}", "\"w\":700}") { $0.setPanField(0, 0, "w", 700) }
        refused(&d) { $0.setPanField(0, 0, "w", 700) }
        refused(&d) { $0.setPanField(0, 0, "w", 9) }
        refused(&d) { $0.setPanField(0, 0, "q", 9) }
        refused(&d) { $0.setPanField(0, 4, "x", 9) }
        refused(&d) { $0.setShotAt(0, 0, -1) }
        refused(&d) { $0.setShotAt(0, 0, 2) }
        refused(&d) { $0.setShotSeconds(0, 0, 0) }
        refused(&d) { $0.setShotSeconds(0, 0, 1.5) }
        XCTAssertEqual(problems(d), [])
        // a cut isn't a pan: house reels don't play it; only taking it out works
        XCTAssertTrue(d.source.insert(d.source.node(.object([("shot", .string("wide")), ("at", .int(1))]), depth: 4), at: 1, in: sc + [.key("shots")]))
        XCTAssertEqual(d.shots(0)[1].isPan, false)
        XCTAssertEqual(d.shots(0)[1].kept, ["shot"])
        refused(&d) { $0.setShotAt(0, 1, 3) }
        refused(&d) { $0.setShotSeconds(0, 1, 3) }
        refused(&d) { $0.setPanField(0, 1, "x", 3) }
        XCTAssertTrue(d.removeShot(0, 1))
        XCTAssertTrue(d.removeShot(0, 0))
        XCTAssertNil(d.source.node(at: sc + [.key("shots")]), "the last move takes the key")
        XCTAssertFalse(d.removeShot(0, 0))
        XCTAssertTrue(d.source.remove("camera", in: sc))
        XCTAssertEqual(d.data, b0)
    }

    func testNewSceneKeysGoInTheScenesOrder() throws {
        var d = try base()
        _ = d.addMark(0, actor: "robin", from: 0, to: 1)
        _ = d.addCaption(0, at: 0, text: "c")
        XCTAssertTrue(d.addCard(0))
        _ = d.addPan(0, at: 1, seconds: 1, to: 0, y: 0, w: 900, camera: (x: 0, y: 0, w: 1600))
        let want = HouseReel.sceneKeys.filter { ["id", "place", "camera", "pieces", "actors", "start", "actions", "card", "captions", "shots", "marks"].contains($0) }
        XCTAssertEqual(d.source.node(at: sc)?.members?.map(\.key), want)
        // and a scene that already has a later key: a new one goes before it, not at the end
        var e = try base()
        _ = e.addMark(0, actor: "robin", from: 0, to: 1)
        XCTAssertTrue(e.addCard(0))
        _ = e.addCaption(0, at: 0, text: "c")
        XCTAssertEqual(e.source.node(at: sc)?.members?.map(\.key).suffix(3).map { $0 }, ["card", "captions", "marks"])
        // a scene written on one line gets one-line values
        var one = try ReelDraft(data: Data(#"{"format": "staging/2", "places": {"p": {"frame": "open"}}, "scenes": [{"id": "a", "place": "p", "pieces": [{"use": "stock/settings/lamp-post", "x": 900, "y": 1600}]}]}"#.utf8))
        XCTAssertNotNil(one.addCaption(0, at: 1, text: "Hi"))
        XCTAssertTrue(one.addCard(0))
        XCTAssertTrue(one.setCardLines(0, ["a"]))
        let line = String(decoding: one.data, as: UTF8.self)
        XCTAssertFalse(line.contains("\n"), line)
        XCTAssertTrue(line.contains(#""card": {"title": "a", "lines": ["a"]}"#), line)
        XCTAssertTrue(line.contains(#""captions": [{"text": "Hi", "at": 1}]"#), line)
    }

    // MARK: 4. every edit undone, on every bundled reel

    /// Whether a written number is the text the maker writes for it (and a tenth of a second), so putting it back by
    /// the number gives the same text.
    func tidy(_ n: ReelSource.Node?, tenths: Bool = true) -> Double? {
        guard let n, case .scalar(let t) = n, let v = n.number, t == ReelSource.number(v) else { return nil }
        if tenths && abs(v * 10 - (v * 10).rounded()) > 1e-9 { return nil }
        return v
    }

    func testEveryBundledReelsWordsAndCameraEditedAndUndoneSaveTheSameBytes() throws {
        var changed = 0, added = 0
        var kinds: [String: Int] = [:]
        func check(_ name: String, _ what: String, _ data: Data, _ d: ReelDraft) {
            XCTAssertEqual(d.data, data, "\(name): \(what), changed and changed back, the same bytes")
            kinds[what, default: 0] += 1
        }
        for url in ReelMakerTests.bundledHouseReels {
            let data = try Data(contentsOf: url)
            let orig = try ReelDraft(data: data)
            let name = url.lastPathComponent
            // credit, rights, the opening
            if !orig.credit.isEmpty {
                var d = orig
                XCTAssertTrue(d.setCredit(orig.credit + "x"), name)
                XCTAssertNotEqual(d.data, data)
                XCTAssertTrue(d.setCredit(orig.credit), name)
                check(name, "credit", data, d)
                XCTAssertTrue(d.setCredit(""), name)
                XCTAssertTrue(d.setCredit(orig.credit), name)
                check(name, "credit removed and put back", data, d)
            } else {
                var d = orig
                XCTAssertTrue(d.setCredit("Someone"), name)
                XCTAssertTrue(d.setCredit(""), name)
                check(name, "credit added and removed", data, d)
            }
            if let n = orig.rightsNotice, orig.rightsKept.isEmpty {
                var d = orig
                XCTAssertTrue(d.setRightsNotice(n + "x"), name)
                XCTAssertTrue(d.setRightsNotice(n), name)
                check(name, "rights", data, d)
                XCTAssertTrue(d.setRightsNotice(nil), name)
                XCTAssertTrue(d.setRightsNotice(n), name)
                check(name, "rights removed and put back", data, d)
            } else if orig.source.root["rights"] == nil {
                var d = orig
                XCTAssertTrue(d.setRightsNotice("Notice."), name)
                XCTAssertTrue(d.setRightsNotice(nil), name)
                check(name, "rights added and removed", data, d)
            }
            if let c = orig.card(nil) {
                try undoCard(orig, nil, c, name, data, &kinds)
            } else {
                var d = orig
                XCTAssertTrue(d.addCard(nil), name)
                XCTAssertTrue(d.removeCard(nil), name)
                check(name, "opening added and removed", data, d)
                added += 1
            }
            for i in orig.scenes.indices {
                let tag = "\(name) scene \(orig.scenes[i].id)"
                if let c = orig.card(i) { try undoCard(orig, i, c, tag, data, &kinds) }
                else {
                    var d = orig
                    XCTAssertTrue(d.addCard(i), tag)
                    XCTAssertTrue(d.removeCard(i), tag)
                    check(tag, "card added and removed", data, d)
                    added += 1
                }
                // captions
                for c in orig.captions(i) {
                    let p = ReelDraft.scenePath(i) + [.key("captions"), .index(c.index)]
                    guard c.isObject, c.kept.isEmpty, let text = c.text, text == text.trimmingCharacters(in: .whitespacesAndNewlines) else { continue }
                    var d = orig
                    XCTAssertTrue(d.setCaptionText(i, c.index, text + "x"), tag)
                    XCTAssertTrue(d.setCaptionText(i, c.index, text), tag)
                    check(tag, "caption text", data, d)
                    if let at = tidy(orig.source.node(at: p + [.key("at")])) {
                        XCTAssertTrue(d.setCaptionAt(i, c.index, at + 1.5), tag)
                        XCTAssertTrue(d.setCaptionAt(i, c.index, at), tag)
                        check(tag, "caption at", data, d)
                        XCTAssertTrue(d.setCaptionAt(i, c.index, nil), tag)
                        XCTAssertTrue(d.setCaptionAt(i, c.index, at), tag)
                        check(tag, "caption at removed and put back", data, d)
                    }
                    if let s = tidy(orig.source.node(at: p + [.key("seconds")])) {
                        XCTAssertTrue(d.setCaptionSeconds(i, c.index, s + 1), tag)
                        XCTAssertTrue(d.setCaptionSeconds(i, c.index, s), tag)
                        check(tag, "caption seconds", data, d)
                    }
                    if orig.source.node(at: p + [.key("sound")]) != nil, orig.source.node(at: p + [.key("sound")])?.bool != nil {
                        XCTAssertTrue(d.setCaptionSound(i, c.index, !c.sound), tag)
                        XCTAssertTrue(d.setCaptionSound(i, c.index, c.sound), tag)
                        // `"sound": false` written is taken out when set false: only a `true` comes back byte for byte
                        if c.sound { check(tag, "caption sound", data, d) }
                    }
                }
                do {
                    var d = orig
                    let k = d.addCaption(i, at: 1, text: "Added.")
                    XCTAssertNotNil(k, tag)
                    XCTAssertEqual(try ReelSource(data: d.data).root.members?.count, orig.source.root.members?.count)
                    XCTAssertTrue(d.removeCaption(i, k ?? 0), tag)
                    check(tag, "caption added and removed", data, d)
                    added += 1
                    if let m = orig.actors(i).first {
                        var e = orig
                        XCTAssertNotNil(e.addMark(i, actor: m.name, from: 1, to: 2), tag)
                        XCTAssertTrue(e.removeMark(i, e.marks(i).count - 1), tag)
                        check(tag, "mark added and removed", data, e)
                        added += 1
                    }
                    var f = orig
                    XCTAssertNotNil(f.addPan(i, at: 1, seconds: 1, to: 0, y: 0, w: 900, camera: (x: 0, y: 0, w: 1600)), tag)
                    XCTAssertTrue(f.removeShot(i, f.shots(i).count - 1), tag)
                    if orig.camera(i) == nil { XCTAssertTrue(f.source.remove("camera", in: ReelDraft.scenePath(i)), tag) }
                    check(tag, "pan added and removed", data, f)
                    added += 1
                }
                // the camera's numbers
                if let c = orig.camera(i), c.fit == nil, c.kept.isEmpty, c.isObject {
                    for key in ["x", "y", "w"] {
                        let p = ReelDraft.scenePath(i) + [.key("camera"), .key(key)]
                        guard let v = tidy(orig.source.node(at: p), tenths: false), v == v.rounded(), v + 10 != 0 else { continue }
                        var d = orig
                        XCTAssertTrue(d.setCameraField(i, key, v + 25), tag)
                        XCTAssertTrue(d.setCameraField(i, key, v), tag)
                        check(tag, "camera \(key)", data, d)
                    }
                    var d = orig
                    if let x = c.x, let y = c.y, let w = c.w, d.setCamera(i, x: x + 1, y: y, w: w) {
                        XCTAssertTrue(d.setCamera(i, x: x, y: y, w: w), tag)
                        // laid out as the maker writes a camera: the same bytes when the file does so too
                        if flat(orig, ReelDraft.scenePath(i) + [.key("camera")]) == "{\"x\":\(Int(x)),\"y\":\(Int(y)),\"w\":\(Int(w))}" {
                            check(tag, "whole camera", data, d)
                        }
                    }
                }
            }
            changed += 1
        }
        for (k, v) in kinds.sorted(by: { $0.key < $1.key }) { print("rm5a: undo \(k): \(v)") }
        XCTAssertGreaterThanOrEqual(changed, 18)
        XCTAssertGreaterThan(added, 100)
        for k in ["credit", "rights", "caption text", "caption at", "caption seconds", "card title", "card seconds", "camera x", "camera w",
                  "caption added and removed", "mark added and removed", "pan added and removed", "opening card title"] {
            XCTAssertGreaterThan(kinds[k] ?? 0, 0, "the bundled reels exercise \(k)")
        }
    }

    func undoCard(_ orig: ReelDraft, _ scene: Int?, _ c: ReelDraft.Card, _ tag: String, _ data: Data, _ kinds: inout [String: Int]) throws {
        let p = ReelDraft.cardPath(scene)
        let label = scene == nil ? "opening card" : "card"
        guard c.isObject, let title = c.title, title == title.trimmingCharacters(in: .whitespacesAndNewlines), title.count < 150 else { return }
        var d = orig
        XCTAssertTrue(d.setCardTitle(scene, title + "x"), tag)
        XCTAssertTrue(d.setCardTitle(scene, title), tag)
        XCTAssertEqual(d.data, data, "\(tag): \(label) title")
        kinds["\(label) title", default: 0] += 1
        if let s = tidy(orig.source.node(at: p + [.key("seconds")])), s >= 0.5, s <= 59 {
            XCTAssertTrue(d.setCardSeconds(scene, s + 1), tag)
            XCTAssertTrue(d.setCardSeconds(scene, s), tag)
            XCTAssertEqual(d.data, data, "\(tag): \(label) seconds")
            XCTAssertTrue(d.setCardSeconds(scene, nil), tag)
            XCTAssertTrue(d.setCardSeconds(scene, s), tag)
            XCTAssertEqual(d.data, data, "\(tag): \(label) seconds removed and put back")
            kinds["\(label) seconds", default: 0] += 1
        }
        let lines = c.lines
        if !lines.isEmpty, lines.allSatisfy({ $0 == $0.trimmingCharacters(in: .whitespacesAndNewlines) && !$0.isEmpty }) {
            XCTAssertTrue(d.setCardLines(scene, lines + (lines.count < 3 ? ["More"] : [])) || lines.count == 3, tag)
            XCTAssertTrue(d.setCardLines(scene, []), tag)
            XCTAssertTrue(d.setCardLines(scene, lines), tag)
            // `lines` is put back where the format has it: the same bytes when the file wrote it there
            if d.data == data { kinds["\(label) lines", default: 0] += 1 }
            else { XCTAssertEqual(flat(d).count, flat(orig).count, "\(tag): \(label) lines differ only in layout") }
        }
    }

    // MARK: 5. the new rows against the reel's own text

    /// For every bundled reel's drawn scenes: the cards, captions, action captions, marks and camera moves on the
    /// timeline against times worked out from the reel's text alone (written seconds, else 4 for a card and the reading
    /// time for a caption; a caption cut at the scene's end), within 0.05 s.
    func testTheNewRowsMatchAnIndependentSumFromEveryBundledReel() throws {
        var scenes = 0, cards = 0, captions = 0, riding = 0, marks = 0, pans = 0, leftOut = 0, openings = 0
        for url in ReelMakerTests.bundledHouseReels {
            let name = url.lastPathComponent
            let d = try ReelDraft(data: try Data(contentsOf: url))
            let r = try HouseReel(path: url.path)
            // the opening, from the text: its seconds, or 4; with a rights notice, at least the time to read it all
            var opening: Double? = nil
            let notice = d.rightsNotice?.trimmingCharacters(in: .whitespacesAndNewlines).prefix(HouseReel.maxNoticeChars).description
            if let o = d.card(nil), let t = o.title?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { opening = o.seconds ?? 4 }
            if let n = notice, !n.isEmpty {
                let t = d.card(nil)?.title?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? (d.title.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? "Notice")
                let lines = (d.card(nil)?.lines ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.prefix(3)
                opening = max(opening ?? 4, HouseText.readingSeconds(([t] + lines + [n]).joined(separator: " ")))
            }
            for (i, s) in d.scenes.enumerated() {
                guard let k = r.sceneIDs.firstIndex(of: s.id) else { continue }
                let tl = d.timeline(i, reel: r, drawn: k)
                let tag = "\(name) \(s.id)"
                XCTAssertEqual(tl.extras.map(\.kind), [.cards, .captions, .marks, .camera], tag)
                func row(_ kind: TimelineExtraRow.Kind) -> [TimelineItem] { tl.extras.first { $0.kind == kind }!.items }
                // cards
                var lead = 0.0
                if k == 0, let o = opening {
                    let it = try XCTUnwrap(row(.cards).first { $0.what == .opening }, "\(tag): opening")
                    close(it.t0, 0, tag); close(it.t1, o, "\(tag): the opening's seconds")
                    XCTAssertTrue(it.kept)
                    lead += o
                    openings += 1
                }
                let sceneCard = d.card(i)
                if let c = sceneCard, let t = c.title?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
                    let it = try XCTUnwrap(row(.cards).first { $0.what == .card }, "\(tag): card")
                    close(it.t0, lead, "\(tag): the card follows the opening"); close(it.t1, lead + (c.seconds ?? 4), "\(tag): the card's seconds")
                    XCTAssertEqual(it.written, c.seconds != nil, tag)
                    lead += c.seconds ?? 4
                    cards += 1
                } else { XCTAssertNil(row(.cards).first { $0.what == .card }, tag) }
                close(tl.lead, lead, "\(tag): the lead is the cards")
                let end = tl.length - tl.lead
                // captions on their own
                for c in d.captions(i) {
                    guard let text = c.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
                        XCTAssertFalse(row(.captions).contains { $0.what == .caption(c.index) && $0.kept }, tag); continue
                    }
                    let at = c.at ?? 0, secs = c.seconds ?? HouseText.readingSeconds(String(text.prefix(HouseText.maxCaptionChars)))
                    let it = try XCTUnwrap(row(.captions).first { $0.what == .caption(c.index) }, "\(tag): caption \(c.index)")
                    if at < end - 1e-9 {
                        XCTAssertTrue(it.kept, "\(tag) caption \(c.index)")
                        close(it.t0, lead + at, "\(tag) caption \(c.index) starts"); close(it.t1, lead + min(at + secs, end), "\(tag) caption \(c.index) ends, cut at the scene's end")
                        captions += 1
                    } else { XCTAssertFalse(it.kept, "\(tag) caption \(c.index) starts after the scene"); leftOut += 1 }
                }
                // an action's own caption and mark ride on its bar
                for a in d.actions(i) {
                    let f = d.fields(i, a.index)
                    guard let who = a.actor, let bar = tl.row(who)?.bars.first(where: { $0.index == a.index }) else { continue }
                    if f["caption"]?.string != nil {
                        let it = try XCTUnwrap(row(.captions).first { $0.what == .actionCaption(a.index) }, tag)
                        XCTAssertEqual(it.kept, bar.kept, tag)
                        if bar.kept { close(it.t0, bar.t0, "\(tag): rides on its action"); close(it.t1, bar.t1, tag); riding += 1 }
                    }
                    if f["mark"]?.string != nil {
                        let it = try XCTUnwrap(row(.marks).first { $0.what == .actionMark(a.index) }, "\(tag): action \(a.index) mark")
                        if it.kept { close(it.t0, bar.t0, "\(tag): rides on its action"); close(it.t1, bar.t1, tag); marks += 1 }
                        else { leftOut += 1 }
                    }
                }
                for m in d.marks(i) {
                    let it = try XCTUnwrap(row(.marks).first { $0.what == .mark(m.index) }, tag)
                    if it.kept { close(it.t0, lead + max(0, m.from ?? 0), tag); close(it.t1, lead + min(end, m.to ?? end), tag); marks += 1 }
                }
                for sh in d.shots(i) where sh.isPan {
                    let it = try XCTUnwrap(row(.camera).first { $0.what == .pan(sh.index) }, tag)
                    if it.kept { close(it.t0, lead + (sh.at ?? 0), tag); close(it.t1, lead + (sh.at ?? 0) + (sh.seconds ?? 0), tag); pans += 1 }
                }
                // nothing on a row the text doesn't have
                XCTAssertEqual(row(.captions).filter { if case .caption = $0.what { return true }; return false }.count, d.captions(i).count, tag)
                XCTAssertEqual(row(.camera).count, d.shots(i).count, tag)
                scenes += 1
            }
        }
        XCTAssertGreaterThanOrEqual(scenes, 50)
        XCTAssertGreaterThan(cards, 20)
        XCTAssertGreaterThan(captions, 20)
        XCTAssertGreaterThan(marks, 10)
        XCTAssertGreaterThanOrEqual(openings, 3)
        print("rm5a: words checked over \(scenes) scenes, \(openings) openings, \(cards) cards, \(captions) captions, \(riding) action captions, \(marks) marks, \(pans) camera moves; \(leftOut) left out")
    }

    func testAnEntryTheLoaderLeavesOutIsAMarkAtItsWrittenTimeWithNoLength() throws {
        var d = try base()
        XCTAssertNotNil(d.addCaption(0, at: 50, text: "Too late."))                       // after the scene's actions end
        XCTAssertNotNil(d.addCaption(0, at: 1, text: "Fine."))
        XCTAssertTrue(d.source.set("mark", .string("sparkles"), in: ReelDraft.scenePath(0) + [.key("actions"), .index(1)]))
        XCTAssertNotNil(d.addMark(0, actor: "robin", from: 60, to: 70))                    // outside the scene: nothing left
        XCTAssertNotNil(d.addCaption(0, at: 1, text: "x"))
        XCTAssertTrue(d.source.set("text", .string("  "), in: ReelDraft.scenePath(0) + [.key("captions"), .index(2)]))
        let t = try timeline(d)
        let end = t.length - t.lead
        let late = try item(d, .captions, .caption(0))
        XCTAssertFalse(late.kept)
        close(late.t0, t.lead + end, "placed at its written time, cut to the scene")
        XCTAssertEqual(late.t1, late.t0)
        XCTAssertEqual(late.label, "Too late.")
        XCTAssertTrue(try item(d, .captions, .caption(1)).kept)
        XCTAssertFalse(try item(d, .captions, .caption(2)).kept, "a caption with no words")
        XCTAssertFalse(try item(d, .marks, .actionMark(1)).kept, "a mark the format doesn't have")
        let out = try item(d, .marks, .mark(0))
        XCTAssertFalse(out.kept)
        // a scene that isn't drawn: everything is left out, at 0
        var e = try base()
        XCTAssertNotNil(e.addCaption(0, at: 1, text: "Hi"))
        XCTAssertTrue(e.addCard(0))
        XCTAssertTrue(e.addCard(nil))
        let nd = e.timeline(0, reel: nil, drawn: nil)
        XCTAssertEqual(nd.extras.map(\.kind), [.cards, .captions, .marks, .camera])
        XCTAssertEqual(nd.extras.flatMap(\.items).map(\.kept), [false, false, false])
        XCTAssertEqual(nd.extras.flatMap(\.items).map(\.t0), [0, 0, 0])
        XCTAssertEqual(nd.extras[0].items.map(\.what), [.opening, .card])
        XCTAssertEqual(SceneTimeline.empty.extras, [])
        XCTAssertEqual(try timeline(try base()).extras.map(\.items.count), [0, 0, 0, 0])
    }

    func testTheItemKindsSayWhatMayBeDragged() {
        func it(_ w: TimelineItem.What) -> TimelineItem { TimelineItem(what: w, t0: 0, t1: 1, kept: true, written: false, label: "") }
        XCTAssertEqual([.opening, .card, .caption(0), .actionCaption(0), .mark(0), .actionMark(0), .pan(0)].map { it($0).movable },
                       [false, false, true, false, true, false, true])
        XCTAssertEqual([.opening, .card, .caption(0), .actionCaption(0), .mark(0), .actionMark(0), .pan(0)].map { it($0).resizable },
                       [true, true, true, false, true, false, true])
    }

    // MARK: 6. the drags

    /// A scene with the opening and a card, two captions, a mark, a camera move, and a caption and a mark riding on
    /// robin's walk. Robin walks 3 s, then says a line.
    func rich() throws -> ReelDraft {
        var d = try base()
        XCTAssertTrue(d.addCard(nil)); XCTAssertTrue(d.setCardSeconds(nil, 2))
        XCTAssertTrue(d.addCard(0)); XCTAssertTrue(d.setCardSeconds(0, 3))
        XCTAssertNotNil(d.addCaption(0, at: 1, text: "First."))
        XCTAssertTrue(d.setCaptionSeconds(0, 0, 2))
        XCTAssertNotNil(d.addCaption(0, at: 2, text: "Second."))
        XCTAssertNotNil(d.addMark(0, actor: "robin", from: 1, to: 3))
        XCTAssertNotNil(d.addPan(0, at: 1, seconds: 2, to: 500, y: 300, w: 800, camera: (x: 100, y: 200, w: 1600)))
        XCTAssertTrue(d.setAction(0, 0, "caption", .string("Riding.")))
        XCTAssertTrue(d.setAction(0, 0, "mark", .string("horns")))
        XCTAssertEqual(problems(d), [])
        return d
    }

    func testTheRowsReadTheirTimesFromThePlayersOwnPlan() throws {
        let d = try rich()
        let t = try timeline(d)
        close(t.lead, 5)
        let o = try item(d, .cards, .opening), c = try item(d, .cards, .card)
        close(o.t0, 0); close(o.t1, 2); close(c.t0, 2); close(c.t1, 5)
        XCTAssertEqual([o.label, c.label], ["Opening", "Card"])
        XCTAssertTrue(o.written && c.written)
        let cap = try item(d, .captions, .caption(0))
        close(cap.t0, 6); close(cap.t1, 8)
        XCTAssertEqual(cap.label, "First."); XCTAssertTrue(cap.written)
        let second = try item(d, .captions, .caption(1))
        close(second.t0, 7); close(second.length, HouseText.readingSeconds("Second.")); XCTAssertFalse(second.written)
        let ride = try item(d, .captions, .actionCaption(0)), bar = try XCTUnwrap(t.row("robin")?.bars[0])
        close(ride.t0, bar.t0); close(ride.t1, bar.t1); XCTAssertEqual(ride.label, "Riding.")
        XCTAssertEqual(t.extras[1].items.map(\.what), [.caption(0), .caption(1), .actionCaption(0)].sorted { a, b in
            func k(_ w: TimelineItem.What) -> Double { try! item(d, .captions, w).t0 }
            return k(a) < k(b)
        }, "in the order they start")
        let m = try item(d, .marks, .mark(0))
        close(m.t0, 6); close(m.t1, 8); XCTAssertEqual(m.label, "horns on robin"); XCTAssertTrue(m.written)
        let am = try item(d, .marks, .actionMark(0))
        close(am.t0, bar.t0); close(am.t1, bar.t1)
        let p = try item(d, .camera, .pan(0))
        close(p.t0, 6); close(p.t1, 8); XCTAssertEqual(p.label, "pan to 500, 300, 800")
        XCTAssertEqual(d.scenes.count, 1)
    }

    func testCardsAreDraggedByTheirEndOnly() throws {
        var d = try rich()
        var t = try timeline(d)
        let o = try item(d, .cards, .opening), c = try item(d, .cards, .card)
        let was = d.data
        XCTAssertEqual(d.moveItem(0, c, to: 1, timeline: t), .refused("A card comes before its scene; drag its end to change how long it shows."))
        XCTAssertEqual(d.moveItem(0, o, to: 1, timeline: t), .refused("A card comes before its scene; drag its end to change how long it shows."))
        XCTAssertEqual(d.resizeItem(0, c, to: 0.4, timeline: t), .refused("A card shows for 0.5 to 60 seconds."))
        XCTAssertEqual(d.resizeItem(0, c, to: 61, timeline: t), .refused("A card shows for 0.5 to 60 seconds."))
        XCTAssertEqual(d.resizeItem(0, o, to: 0, timeline: t), .refused("A card shows for 0.5 to 60 seconds."))
        XCTAssertEqual(d.data, was)
        XCTAssertEqual(d.resizeItem(0, c, to: 3, timeline: t), .unchanged, "the same text")
        XCTAssertEqual(d.resizeItem(0, c, to: 4.04, timeline: t), .done)
        XCTAssertEqual(d.card(0)?.seconds, 4)
        XCTAssertEqual(d.resizeItem(0, o, to: 3.5, timeline: t), .done)
        XCTAssertEqual(d.card(nil)?.seconds, 3.5)
        t = try timeline(d)
        close(t.lead, 7.5)
        XCTAssertEqual(d.resizeItem(0, try item(d, .cards, .opening), to: 2, timeline: t), .done)
        XCTAssertEqual(d.resizeItem(0, try item(d, .cards, .card), to: 3, timeline: t), .done)
        XCTAssertEqual(d.data, was, "dragged and dragged back: the same bytes")
        // a card with no seconds written: the drag writes them
        var e = try base()
        XCTAssertTrue(e.addCard(0))
        let te = try timeline(e)
        XCTAssertFalse(try item(e, .cards, .card).written)
        XCTAssertEqual(e.resizeItem(0, try item(e, .cards, .card), to: 6, timeline: te), .done)
        XCTAssertEqual(e.card(0)?.seconds, 6)
    }

    func testCaptionsMarksAndCameraMovesAreDraggedAndDraggedBack() throws {
        var d = try rich()
        let was = d.data
        var t = try timeline(d)
        // a caption: its start (scene time, so the lead comes off), then its end
        XCTAssertEqual(d.moveItem(0, try item(d, .captions, .caption(0)), to: t.lead + 2.04, timeline: t), .done)
        XCTAssertEqual(d.captions(0)[0].at, 2)
        XCTAssertEqual(flat(d, ReelDraft.scenePath(0) + [.key("captions"), .index(0)]), "{\"text\":\"First.\",\"at\":2,\"seconds\":2}")
        t = try timeline(d)
        close(try item(d, .captions, .caption(0)).t0, t.lead + 2)
        XCTAssertEqual(d.moveItem(0, try item(d, .captions, .caption(0)), to: t.lead + 1, timeline: t), .done)
        XCTAssertEqual(d.moveItem(0, try item(d, .captions, .caption(0)), to: t.lead + 1, timeline: t), .unchanged)
        XCTAssertEqual(d.resizeItem(0, try item(d, .captions, .caption(0)), to: 3.5, timeline: t), .done)
        XCTAssertEqual(d.captions(0)[0].seconds, 3.5)
        XCTAssertEqual(d.resizeItem(0, try item(d, .captions, .caption(0)), to: 3.5, timeline: t), .unchanged)
        XCTAssertEqual(d.resizeItem(0, try item(d, .captions, .caption(0)), to: 0, timeline: t), .done)
        XCTAssertEqual(d.captions(0)[0].seconds, 0.1, "never less than a tenth")
        XCTAssertEqual(d.resizeItem(0, try item(d, .captions, .caption(0)), to: 2, timeline: t), .done)
        XCTAssertEqual(d.data, was, "the caption dragged and dragged back: the same bytes")

        // a mark: both ends move, keeping its length
        XCTAssertEqual(d.moveItem(0, try item(d, .marks, .mark(0)), to: t.lead + 2.04, timeline: t), .done)
        XCTAssertEqual(flat(d, ReelDraft.scenePath(0) + [.key("marks"), .index(0)]), "{\"mark\":\"horns\",\"actor\":\"robin\",\"from\":2,\"to\":4}")
        XCTAssertEqual(d.moveItem(0, try item(d, .marks, .mark(0)), to: t.lead + 1, timeline: t), .done)
        XCTAssertEqual(d.data, was, "the mark dragged later and back: the same bytes")
        XCTAssertEqual(d.resizeItem(0, try item(d, .marks, .mark(0)), to: 1.54, timeline: t), .done)
        XCTAssertEqual(d.marks(0)[0].to, 2.5)
        XCTAssertEqual(d.resizeItem(0, try item(d, .marks, .mark(0)), to: 2, timeline: t), .done)
        XCTAssertEqual(d.data, was)
        XCTAssertEqual(d.moveItem(0, try item(d, .marks, .mark(0)), to: t.lead, timeline: t), .done, "earlier: the start first")
        XCTAssertEqual(d.marks(0)[0].from, 0); XCTAssertEqual(d.marks(0)[0].to, 2)
        XCTAssertEqual(d.moveItem(0, try item(d, .marks, .mark(0)), to: t.lead + 1, timeline: t), .done)
        XCTAssertEqual(d.data, was)

        // a camera move: its start and its length
        XCTAssertEqual(d.moveItem(0, try item(d, .camera, .pan(0)), to: t.lead + 2, timeline: t), .done)
        XCTAssertEqual(d.shots(0)[0].at, 2)
        XCTAssertEqual(d.resizeItem(0, try item(d, .camera, .pan(0)), to: 1.5, timeline: t), .done)
        XCTAssertEqual(d.shots(0)[0].seconds, 1.5)
        XCTAssertEqual(d.resizeItem(0, try item(d, .camera, .pan(0)), to: 0.01, timeline: t), .done)
        XCTAssertEqual(d.shots(0)[0].seconds, 0.1)
        XCTAssertEqual(d.moveItem(0, try item(d, .camera, .pan(0)), to: t.lead + 1, timeline: t), .done)
        XCTAssertEqual(d.resizeItem(0, try item(d, .camera, .pan(0)), to: 2, timeline: t), .done)
        XCTAssertEqual(d.data, was, "the camera move dragged and dragged back: the same bytes")
        XCTAssertEqual(problems(d), [])
    }

    func testDragsThatCantBeDoneAreRefusedAndChangeNothing() throws {
        var d = try rich()
        let was = d.data
        let t = try timeline(d)
        let end = t.length - t.lead
        let cap = try item(d, .captions, .caption(0)), mk = try item(d, .marks, .mark(0)), pan = try item(d, .camera, .pan(0))
        XCTAssertEqual(d.moveItem(0, cap, to: t.lead - 1, timeline: t), .refused("A caption can't start before its scene does."))
        XCTAssertEqual(d.moveItem(0, cap, to: t.lead + end, timeline: t), .refused("A caption must start before the scene's actions end."))
        XCTAssertEqual(d.moveItem(0, cap, to: t.lead + end + 5, timeline: t), .refused("A caption must start before the scene's actions end."))
        XCTAssertEqual(d.resizeItem(0, cap, to: 4000, timeline: t), .refused("A caption can show for at most 3600 seconds."))
        XCTAssertEqual(d.moveItem(0, pan, to: t.lead - 1, timeline: t), .refused("A camera move can't start before its scene does."))
        XCTAssertEqual(d.moveItem(0, pan, to: t.lead + end, timeline: t), .refused("A camera move must start before the scene's actions end."))
        XCTAssertEqual(d.resizeItem(0, pan, to: 4000, timeline: t), .refused("A camera move can take at most 3600 seconds."))
        XCTAssertEqual(d.moveItem(0, mk, to: t.lead - 0.5, timeline: t), .refused("A mark must stay inside its scene."))
        XCTAssertEqual(d.moveItem(0, mk, to: t.lead + end - 1, timeline: t), .refused("A mark must stay inside its scene."))
        XCTAssertEqual(d.resizeItem(0, mk, to: end, timeline: t), .refused("A mark must stay inside its scene."))
        // what rides on an action goes with the action
        let line = "It rides on its action: drag the action's bar to move it."
        for w in [TimelineItem.What.actionCaption(0), .actionMark(0)] {
            let kind: TimelineExtraRow.Kind = w == .actionCaption(0) ? .captions : .marks
            let it = try item(d, kind, w)
            XCTAssertFalse(it.movable); XCTAssertFalse(it.resizable)
            XCTAssertEqual(d.moveItem(0, it, to: 9, timeline: t), .refused(line))
            XCTAssertEqual(d.resizeItem(0, it, to: 9, timeline: t), .refused(line))
        }
        // the loader leaves it out: no time to drag
        XCTAssertNotNil(d.addCaption(0, at: 50, text: "Too late."))
        let was2 = d.data
        let t2 = try timeline(d)
        let late = try item(d, .captions, .caption(2))
        XCTAssertFalse(late.kept)
        XCTAssertEqual(d.moveItem(0, late, to: 2, timeline: t2), .refused("This caption is left out of the scene (the check says why), so it can't be moved."))
        XCTAssertEqual(d.resizeItem(0, late, to: 2, timeline: t2), .refused("This caption is left out of the scene (the check says why), so it has no length to change."))
        XCTAssertEqual(d.moveItem(5, cap, to: 2, timeline: t2), .unchanged, "no such scene")
        XCTAssertEqual(d.moveItem(0, cap, to: .nan, timeline: t2), .unchanged)
        XCTAssertEqual(d.data, was2)
        XCTAssertTrue(d.removeCaption(0, 2))
        XCTAssertEqual(d.data, was)
    }

    func testEveryBundledReelsCardAndCaptionDraggedAndBackSaveTheSameBytes() throws {
        var exercised = 0, skipped: [String] = []
        for url in ReelMakerTests.bundledHouseReels {
            let data = try Data(contentsOf: url)
            let original = try ReelDraft(data: data)
            let r = try HouseReel(path: url.path)
            let before = exercised
            defer { if exercised == before { skipped.append(url.lastPathComponent) } }
            var didCard = false, didCaption = false
            for (i, s) in original.scenes.enumerated() {
                guard let k = r.sceneIDs.firstIndex(of: s.id) else { continue }
                let t = original.timeline(i, reel: r, drawn: k)
                if !didCard, let c = t.extras[0].items.first(where: { $0.what == .card && $0.kept && $0.written }),
                   tidy(original.source.node(at: ReelDraft.cardPath(i) + [.key("seconds")])).map({ $0 + 1 <= 60 }) == true {
                    var d = original
                    XCTAssertEqual(d.resizeItem(i, c, to: c.length + 1, timeline: t), .done, url.lastPathComponent)
                    XCTAssertNotEqual(d.data, data)
                    let t2 = d.timeline(i, reel: try HouseReel(data: d.data, reelDir: url.deletingLastPathComponent()), drawn: k)
                    let c2 = try XCTUnwrap(t2.extras[0].items.first { $0.what == .card })
                    close(c2.length, c.length + 1, url.lastPathComponent)
                    XCTAssertEqual(d.resizeItem(i, c2, to: c.length, timeline: t2), .done)
                    XCTAssertEqual(d.data, data, "\(url.lastPathComponent): the card's end dragged and back, the same bytes")
                    didCard = true; exercised += 1
                }
                if !didCaption, let c = t.extras[1].items.first(where: { if case .caption(let n) = $0.what { return $0.kept && $0.written && original.captions(i)[n].at != nil && tidy(original.source.node(at: ReelDraft.scenePath(i) + [.key("captions"), .index(n), .key("at")])) != nil && tidy(original.source.node(at: ReelDraft.scenePath(i) + [.key("captions"), .index(n), .key("seconds")])) != nil }; return false }),
                   c.t0 + 1 - t.lead < t.length - t.lead - 0.2 {
                    var d = original
                    XCTAssertEqual(d.moveItem(i, c, to: c.t0 + 1, timeline: t), .done, url.lastPathComponent)
                    let t2 = d.timeline(i, reel: try HouseReel(data: d.data, reelDir: url.deletingLastPathComponent()), drawn: k)
                    let c2 = try XCTUnwrap(t2.extras[1].items.first { $0.what == c.what })
                    close(c2.t0, c.t0 + 1, url.lastPathComponent)
                    XCTAssertEqual(d.moveItem(i, c2, to: c.t0, timeline: t2), .done)
                    XCTAssertEqual(d.data, data, "\(url.lastPathComponent): the caption dragged and back, the same bytes")
                    var e = original
                    XCTAssertEqual(e.resizeItem(i, c, to: c.length + 0.5, timeline: t), .done)
                    XCTAssertEqual(e.resizeItem(i, c, to: c.length, timeline: t), .done)
                    XCTAssertEqual(e.data, data, "\(url.lastPathComponent): the caption's end dragged and back")
                    didCaption = true; exercised += 1
                }
            }
        }
        XCTAssertGreaterThanOrEqual(exercised, 8)
        print("rm5a: cards and captions dragged and back in \(exercised) drags over \(ReelMakerTests.bundledHouseReels.count) bundled reels; skipped: \(skipped)")
    }

    // MARK: 7. the camera as drawn

    func testTheCameraReadsBackAsWrittenAndFollowsAPansEase() throws {
        var d = try base()
        XCTAssertNotNil(d.addPan(0, at: 1, seconds: 2, to: 500, y: 300, w: 800, camera: (x: 100, y: 200, w: 1600)))
        let r = try reel(d)
        let c0 = try XCTUnwrap(r.camera(scene: 0, t: 0))
        XCTAssertEqual(c0.x, 100, accuracy: 0.01); XCTAssertEqual(c0.y, 200, accuracy: 0.01); XCTAssertEqual(c0.w, 1600, accuracy: 0.01)
        let c1 = try XCTUnwrap(r.camera(scene: 0, t: 1))
        XCTAssertEqual(c1.x, 100, accuracy: 0.01, "at the start of the move it is where it was")
        // mid-pan: the cosine ease, half way
        let mid = try XCTUnwrap(r.camera(scene: 0, t: 2))
        XCTAssertEqual(mid.x, 300, accuracy: 0.01); XCTAssertEqual(mid.y, 250, accuracy: 0.01); XCTAssertEqual(mid.w, 1200, accuracy: 0.01)
        let u = 0.25, e = 0.5 - 0.5 * cos(Double.pi * u)
        let q = try XCTUnwrap(r.camera(scene: 0, t: 1 + 2 * u))
        XCTAssertEqual(q.x, 100 + 400 * e, accuracy: 0.01); XCTAssertEqual(q.w, 1600 - 800 * e, accuracy: 0.01)
        // the player's own pan agrees
        let p = r.plans[0].pans[0], pc = p.camera(u)
        XCTAssertEqual(q.x, Double(pc.x), accuracy: 0.001); XCTAssertEqual(q.y, Double(pc.y), accuracy: 0.001)
        // after it, its end
        let end = try XCTUnwrap(r.camera(scene: 0, t: 3.5))
        XCTAssertEqual(end.x, 500, accuracy: 0.01); XCTAssertEqual(end.y, 300, accuracy: 0.01); XCTAssertEqual(end.w, 800, accuracy: 0.01)
        // the move starts from where the camera is as drawn: the pan's own start agrees with the reading
        XCTAssertEqual(Double(p.from.x), c0.x, accuracy: 0.001); XCTAssertEqual(Double(p.from.y), c0.y, accuracy: 0.001); XCTAssertEqual(Double(p.from.w), c0.w, accuracy: 0.001)
        XCTAssertNil(r.camera(scene: 3, t: 0))
        XCTAssertNil(r.camera(scene: 0, t: .nan))
        // a scene with no camera: the frame as laid out, which a pan then starts from
        let b = try reel(try base())
        let free = try XCTUnwrap(b.camera(scene: 0, t: 0))
        var f = try base()
        XCTAssertNotNil(f.addPan(0, at: 1, seconds: 2, to: 0, y: 0, w: 900, camera: free))
        XCTAssertEqual(f.camera(0)?.w, free.w.rounded())
        let fr = try reel(f)
        XCTAssertEqual(Double(fr.plans[0].pans[0].from.x), free.x.rounded(), accuracy: 1)
        XCTAssertEqual(fr.camera(scene: 0, t: 0)?.w ?? 0, free.w.rounded(), accuracy: 1, "written in whole units, read back as drawn")
    }

    func testTheCameraAgreesWithTheStartOfEveryBundledPanLikeCamera() throws {
        // every bundled scene with a written camera: read back at 0 as written
        var n = 0
        for url in ReelMakerTests.bundledHouseReels {
            let d = try ReelDraft(data: try Data(contentsOf: url))
            let r = try HouseReel(path: url.path)
            for (i, s) in d.scenes.enumerated() {
                guard let k = r.sceneIDs.firstIndex(of: s.id), let c = d.camera(i), c.fit == nil, let x = c.x, let y = c.y, let w = c.w, w >= 10 else { continue }
                let got = try XCTUnwrap(r.camera(scene: k, t: 0), "\(url.lastPathComponent) \(s.id)")
                XCTAssertEqual(got.x, x, accuracy: 0.01, "\(url.lastPathComponent) \(s.id)")
                XCTAssertEqual(got.y, y, accuracy: 0.01, "\(url.lastPathComponent) \(s.id)")
                XCTAssertEqual(got.w, w, accuracy: 0.01, "\(url.lastPathComponent) \(s.id)")
                n += 1
            }
        }
        XCTAssertGreaterThan(n, 100)
        print("rm5a: written cameras read back over \(n) scenes")
    }

    // MARK: 8. a reel made in the maker

    func pixels(_ i: CGImage?) throws -> Data {
        let img = try XCTUnwrap(i)
        return try XCTUnwrap(img.dataProvider?.data as Data?)
    }

    func testAReelMadeInTheMakerWithWordsAndACameraMoveSavesReopensChecksAndDrawsAsMade() throws {
        var d = ReelDraft.newReel(title: "Made")
        let robin = try XCTUnwrap(d.addActor(0, use: Self.robin, x: 300, y: 1640))
        XCTAssertNotNil(d.goTo(0, robin, .ground(x: 700, y: 1640)))
        XCTAssertNotNil(d.addAction(0, actor: robin, verb: "say", [("text", .string("Good morning."))]))
        // the words
        XCTAssertTrue(d.addCard(0)); XCTAssertTrue(d.setCardTitle(0, "The Street")); XCTAssertTrue(d.setCardLines(0, ["A short film"])); XCTAssertTrue(d.setCardSeconds(0, 2))
        XCTAssertTrue(d.addCard(nil)); XCTAssertTrue(d.setCardSeconds(nil, 2))
        XCTAssertTrue(d.setCredit("Made by hand")); XCTAssertTrue(d.setRightsNotice("Public domain."))
        let c0 = try XCTUnwrap(d.addCaption(0, at: 0.5, text: "Early."))
        let c1 = try XCTUnwrap(d.addCaption(0, at: 1, text: "Click."))
        XCTAssertTrue(d.setCaptionSound(0, c1, true))
        XCTAssertTrue(d.setCaptionSeconds(0, c0, 1))
        XCTAssertTrue(d.setAction(0, 0, "caption", .string("She greets.")))
        let m0 = try XCTUnwrap(d.addMark(0, actor: robin, from: 0.5, to: 2.5))
        XCTAssertTrue(d.setAction(0, 0, "mark", .string("horns")))
        // the camera move: the scene has no camera, so the one as drawn goes in with it
        let drawn = try XCTUnwrap(try reel(d).camera(scene: 0, t: 0))
        XCTAssertNil(d.camera(0))
        let pan = try XCTUnwrap(d.addPan(0, at: 4, seconds: 1.4, to: drawn.x + 300, y: drawn.y + 100, w: drawn.w * 0.6, camera: drawn))
        XCTAssertNotNil(d.camera(0))

        let url = temp("made.reel")
        try d.data.write(to: url)
        let reopened = try ReelDraft(data: try Data(contentsOf: url))
        XCTAssertEqual(reopened.data, d.data)
        XCTAssertEqual(HouseReel.check(url.path).problems, [], "no problems")
        let r = try HouseReel(path: url.path)
        let p = r.plans[0]
        XCTAssertEqual(p.card?.title, "The Street"); XCTAssertEqual(p.card?.lines, ["A short film"]); XCTAssertEqual(p.card?.seconds, 2)
        XCTAssertEqual(p.opening?.title, "Made"); XCTAssertEqual(p.opening?.notice, "Public domain.")
        XCTAssertEqual(r.credit, "Made by hand")
        XCTAssertEqual(r.rightsNotice, "Public domain.")
        XCTAssertEqual(p.captions.filter { $0.rider == nil }.map(\.text), ["Early.", "Click."])
        XCTAssertEqual(p.captions.first { $0.text == "Click." }?.sound, true)
        XCTAssertEqual(p.captions.filter { $0.rider != nil }.map(\.text), ["She greets."])
        XCTAssertEqual(p.marks.count, 2)
        XCTAssertEqual(p.marks.filter { $0.rider == nil }.map(\.source), [m0])
        XCTAssertEqual(p.pans.count, 1)
        XCTAssertEqual(p.pans[0].source, pan)
        close(p.pans[0].at, 4); close(p.pans[0].seconds, 1.4)
        // and the timeline has each as made
        let tl = reopened.timeline(0, reel: r, drawn: 0)
        XCTAssertEqual(tl.extras.map(\.items.count), [2, 3, 2, 1])
        close(tl.lead, r.lead(scene: 0))
        XCTAssertGreaterThan(tl.lead, 4)
        let opening = tl.extras[0].items[0]
        XCTAssertEqual(opening.what, .opening); XCTAssertEqual(opening.length, p.opening?.seconds ?? 0, accuracy: 0.001)
        // the picture follows the camera move: in the middle it differs from the start; held, it doesn't
        let start = r.lead(scene: 0) + 4, mid = start + 0.7
        let a = try pixels(r.image(scene: 0, t: start, width: 320)), b = try pixels(r.image(scene: 0, t: mid, width: 320))
        XCTAssertNotEqual(a, b, "the camera moved")
        let held = try pixels(r.image(scene: 0, t: mid, width: 320, pans: false)), heldStart = try pixels(r.image(scene: 0, t: start, width: 320, pans: false))
        XCTAssertEqual(held, heldStart, "with the move held, mid-move is the start")
        XCTAssertEqual(a, heldStart, "at its start the move changes nothing")
        let cam = try XCTUnwrap(r.camera(scene: 0, t: 4.7))
        XCTAssertEqual(cam.w, (drawn.w.rounded() + (drawn.w * 0.6).rounded()) / 2, accuracy: 0.01, "the camera at the middle of the move")
    }
    // MARK: 9. does writing the camera the scene is drawn with shift the picture?

    /// The largest difference of any byte, and the share of bytes that differ, between two pictures (nil: not the same size).
    func pictureDiff(_ a: CGImage?, _ b: CGImage?) throws -> (max: Int, share: Double)? {
        let x = try pixels(a), y = try pixels(b)
        guard x.count == y.count, !x.isEmpty else { return nil }
        var worst = 0, differing = 0
        x.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
            y.withUnsafeBytes { (q: UnsafeRawBufferPointer) in
                for k in 0..<p.count where p[k] != q[k] { differing += 1; worst = max(worst, abs(Int(p[k]) - Int(q[k]))) }
            }
        }
        return (worst, Double(differing) / Double(x.count))
    }

    /// A scene with no camera is framed to fit what is in it, at any shape; `framingCamera` is the camera that Add Camera
    /// writes: the smallest 16:9 view holding the whole drawn view, its bottom on the old bottom. Checked over a new
    /// reel's scene and every camera-less scene of the test and bundled reels: at the start the new view contains the old
    /// drawn part, the bottoms agree, and the view is 16:9 by the camera rule. "Use Numbers" on a `fit` camera writes the
    /// camera as drawn (already 16:9): what that does to the picture is only printed.
    func testAddCameraKeepsTheDrawnViewAndItsBottom() throws {
        struct Case { let name: String; let data: Data; let dir: URL; let scene: Int; let fit: Bool }
        var cases: [Case] = []
        var made = try base()
        _ = made.addCaption(0, at: 0, text: "x")
        cases.append(Case(name: "new reel", data: made.data, dir: FileManager.default.temporaryDirectory, scene: 0, fit: false))
        let testReels = ReelMakerTests.house.appendingPathComponent("reels")
        let urls = ((try? FileManager.default.contentsOfDirectory(at: testReels, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "reel" }.sorted { $0.path < $1.path }
        for url in urls + ReelMakerTests.bundledHouseReels {
            guard let data = try? Data(contentsOf: url), let d = try? ReelDraft(data: data) else { continue }
            for i in d.scenes.indices {
                let name = "\(url.lastPathComponent) \(d.scenes[i].id)"
                if let c = d.camera(i) { if c.fit != nil { cases.append(Case(name: name, data: data, dir: url.deletingLastPathComponent(), scene: i, fit: true)) } }
                else { cases.append(Case(name: name, data: data, dir: url.deletingLastPathComponent(), scene: i, fit: false)) }
            }
        }
        struct Tally { var size = 0, same = 0, differ = 0, worst = 0, share = 0.0 }
        var fit: [String: Tally] = [:]
        var framed = 0, taller = 0, wider = 0, sameShape = 0
        for c in cases {
            var d = try ReelDraft(data: c.data)
            let before = try HouseReel(data: c.data, reelDir: c.dir)
            guard let k = before.sceneIDs.firstIndex(of: d.scenes[c.scene].id) else { continue }
            if c.fit {
                guard let cam = before.camera(scene: k, t: 0), d.setCamera(c.scene, x: cam.x, y: cam.y, w: cam.w) else { continue }
                XCTAssertNil(before.framingCamera(scene: k), "\(c.name): a scene with a camera has none to add")
                let after = try HouseReel(data: d.data, reelDir: c.dir)
                let k2 = try XCTUnwrap(after.sceneIDs.firstIndex(of: d.scenes[c.scene].id), c.name)
                let end = max(1, before.duration(scene: k) - before.lead(scene: k))
                for (label, t) in [("start", 0.0), ("middle", end / 2)] {
                    let a = try XCTUnwrap(before.image(scene: k, t: before.lead(scene: k) + t, width: 320, pans: true), c.name)
                    let b = try XCTUnwrap(after.image(scene: k2, t: after.lead(scene: k2) + t, width: 320, pans: true), c.name)
                    var row = fit[label, default: Tally()]
                    if a.width != b.width || a.height != b.height { row.size += 1 }
                    else if let diff = try pictureDiff(a, b) {
                        if diff.max <= 2 && diff.share < 0.001 { row.same += 1 } else { row.differ += 1 }
                        row.worst = max(row.worst, diff.max); row.share = max(row.share, diff.share)
                    }
                    fit[label] = row
                }
                continue
            }
            let fc = try XCTUnwrap(before.framingCamera(scene: k), c.name)
            let old = try HouseReel.render(before.plans[k], t: 0, recipes: before.recipes, layoutOnly: true, pans: false).viewBox
            XCTAssertTrue(d.setCamera(c.scene, x: fc.x, y: fc.y, w: fc.w), c.name)
            let after = try HouseReel(data: d.data, reelDir: c.dir)
            let k2 = try XCTUnwrap(after.sceneIDs.firstIndex(of: d.scenes[c.scene].id), c.name)
            XCTAssertNil(after.framingCamera(scene: k2), "\(c.name): it has a camera now")
            let new = try HouseReel.render(after.plans[k2], t: 0, recipes: after.recipes, layoutOnly: true, pans: false).viewBox
            // the drawn part: from 30 units under the view's top (the header band) to its bottom
            XCTAssertLessThanOrEqual(Double(new.minX), Double(old.minX) + 1e-6, "\(c.name): left")
            XCTAssertGreaterThanOrEqual(Double(new.maxX), Double(old.maxX) - 1e-6, "\(c.name): right")
            XCTAssertLessThanOrEqual(Double(new.minY), Double(old.minY) + 1e-6, "\(c.name): top")
            XCTAssertGreaterThanOrEqual(Double(new.maxY), Double(old.maxY) - 1e-6, "\(c.name): the bottom is not above the old")
            XCTAssertLessThan(Double(new.maxY), Double(old.maxY) + 1, "\(c.name): and under a unit below it")
            XCTAssertEqual(Double(new.height), Double(new.width) * 9 / 16 + 30, accuracy: 1e-6, "\(c.name): 16:9 by the camera rule")
            let read = try XCTUnwrap(after.camera(scene: k2, t: 0), c.name)
            XCTAssertEqual(read.x, fc.x, accuracy: 0.01, c.name); XCTAssertEqual(read.y, fc.y, accuracy: 0.01, c.name); XCTAssertEqual(read.w, fc.w, accuracy: 0.01, c.name)
            framed += 1
            let oldH = Double(old.maxY - old.minY - 30), oldW = Double(old.width)
            if oldH > oldW * 9 / 16 + 1 { wider += 1 } else if oldH < oldW * 9 / 16 - 1 { taller += 1 } else { sameShape += 1 }
        }
        print("rm5a: Add Camera over \(framed) camera-less scenes: the drawn view and its bottom kept; \(taller) get more sky, \(wider) get wider, \(sameShape) were already 16:9")
        for (k, v) in fit.sorted(by: { $0.key < $1.key }) {
            print("rm5a: Use Numbers on a fit camera, \(k): \(v.size) change size, \(v.same) same, \(v.differ) differ (largest byte change \(v.worst), up to \(String(format: "%.1f", v.share * 100))% of bytes)")
        }
        XCTAssertGreaterThan(framed, 40)
        XCTAssertGreaterThan(taller, 0)
    }

    /// Report only: does the auto frame of a scene with no camera change over the scene's time? The layout view at the
    /// start, the middle and the end, over every camera-less scene of the test and bundled reels.
    func testAnAutoFrameOverTheScenesTime() throws {
        let testReels = ReelMakerTests.house.appendingPathComponent("reels")
        let urls = ((try? FileManager.default.contentsOfDirectory(at: testReels, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "reel" }.sorted { $0.path < $1.path }
        var scenes = 0, moving = 0, worst = 0.0, worstName = ""
        for url in urls + ReelMakerTests.bundledHouseReels {
            guard let data = try? Data(contentsOf: url), let d = try? ReelDraft(data: data), let r = try? HouseReel(data: data, reelDir: url.deletingLastPathComponent()) else { continue }
            for (i, sc) in d.scenes.enumerated() where d.camera(i) == nil {
                guard let k = r.sceneIDs.firstIndex(of: sc.id) else { continue }
                let end = r.plans[k].duration
                func view(_ t: Double) throws -> CGRect { try HouseReel.render(r.plans[k], t: t, recipes: r.recipes, layoutOnly: true, pans: false).viewBox }
                let a = try view(0), b = try view(end / 2), c = try view(end)
                func gap(_ v: CGRect) -> Double {
                    let dx: Double = abs(Double(v.minX - a.minX)), dy: Double = abs(Double(v.minY - a.minY))
                    let dw: Double = abs(Double(v.width - a.width)), dm: Double = abs(Double(v.maxY - a.maxY))
                    return dx + dy + dw + dm
                }
                let moved = max(gap(b), gap(c))
                scenes += 1
                if moved > 0.5 { moving += 1 }
                if moved > worst { worst = moved; worstName = "\(url.lastPathComponent) \(sc.id) (\(String(format: "%.0f", end)) s): \(a) -> \(c)" }
            }
        }
        print("rm5a: auto frames over time: \(moving) of \(scenes) camera-less scenes change by more than half a unit between the start, middle and end; largest \(String(format: "%.1f", worst)) units, \(worstName)")
        XCTAssertGreaterThan(scenes, 40)
    }

    // MARK: 10. review fixes: one line of text, one-line files, a mark with no length, the opening's scene

    func testTextThatIsOneLineNeverHoldsANewline() throws {
        var d = try base()
        XCTAssertTrue(d.addCard(0))
        XCTAssertTrue(d.setCardTitle(0, "Two\nlines\r\nand\u{2028}more"))
        XCTAssertEqual(d.card(0)?.title, "Two lines and more")
        XCTAssertTrue(d.setCardLines(0, ["a\nb", "c\rd"]))
        XCTAssertEqual(d.card(0)?.lines, ["a b", "c d"])
        XCTAssertNotNil(d.addCaption(0, at: 1, text: "Door\nslams"))
        XCTAssertEqual(d.captions(0)[0].text, "Door slams")
        XCTAssertTrue(d.setCaptionText(0, 0, "Door\r\nopens\n"))
        XCTAssertEqual(d.captions(0)[0].text, "Door opens")
        XCTAssertTrue(d.setCredit("By\nme"))
        XCTAssertEqual(d.credit, "By me")
        XCTAssertFalse(String(decoding: d.data, as: UTF8.self).contains("\\n"), "no newline escape written")
        // the rights notice may keep its lines: the opening card lays them out
        XCTAssertTrue(d.setRightsNotice("One.\nTwo."))
        XCTAssertEqual(d.rightsNotice, "One.\nTwo.")
        // a scene whose title has a newline: its card takes it as one line
        var e = try base()
        XCTAssertTrue(e.setSceneTitle(0, "A\nB"))
        XCTAssertTrue(e.addCard(0))
        XCTAssertEqual(e.card(0)?.title, "A B")
    }

    func testNewWordsInAOneLineReelAreWrittenOnOneLine() throws {
        let text = #"{"format": "staging/2", "title": "T", "places": {"p": {"frame": "open"}}, "scenes": [{"id": "a", "place": "p", "pieces": [{"use": "stock/settings/lamp-post", "x": 900, "y": 1600}]}]}"#
        var d = try ReelDraft(data: Data(text.utf8))
        XCTAssertTrue(d.setCredit("C"))
        XCTAssertTrue(d.setRightsNotice("R."))
        XCTAssertTrue(d.addCard(nil))
        XCTAssertTrue(d.addCard(0))
        XCTAssertNotNil(d.addCaption(0, at: 1, text: "Hi"))
        XCTAssertEqual(String(decoding: d.data, as: UTF8.self),
                       #"{"format": "staging/2", "title": "T", "credit": "C", "rights": {"notice": "R."}, "opening": {"title": "T"}, "places": {"p": {"frame": "open"}}, "scenes": [{"id": "a", "place": "p", "pieces": [{"use": "stock/settings/lamp-post", "x": 900, "y": 1600}], "card": {"title": "a"}, "captions": [{"text": "Hi", "at": 1}]}]}"#)
    }

    func testAMarkTooShortToMoveIsRefusedAndNeverHalfMoved() throws {
        var d = try rich()
        // a mark a hundredth of a second long: written by hand, as the maker never writes one
        XCTAssertTrue(d.source.set("from", .double(1), in: ReelDraft.scenePath(0) + [.key("marks"), .index(0)]))
        XCTAssertTrue(d.source.set("to", .double(1.01), in: ReelDraft.scenePath(0) + [.key("marks"), .index(0)]))
        let was = d.data
        let t = try timeline(d), m = try item(d, .marks, .mark(0))
        XCTAssertEqual(d.moveItem(0, m, to: t.lead + 2, timeline: t), .refused("A mark under a tenth of a second long can't be moved; drag its end to make it longer first."))
        XCTAssertEqual(d.data, was)
        // and a mark that can move, moved to a place only one end could take, is refused whole
        var e = try rich()
        let t2 = try timeline(e), m2 = try item(e, .marks, .mark(0))
        let end = t2.length - t2.lead
        let before = e.data
        XCTAssertEqual(e.moveItem(0, m2, to: t2.lead + end, timeline: t2), .refused("A mark must stay inside its scene."))
        XCTAssertEqual(e.data, before)
    }

    func testTheOpeningIsOnTheFirstDrawnSceneWhateverThePlaceOfTheTextScene() throws {
        // scene 1 has nothing in it, so it isn't drawn; scene 2 is the first drawn scene
        var d = try base()
        XCTAssertNotNil(d.addScene(after: 0))
        XCTAssertTrue(d.removePiece(0, 0))
        XCTAssertTrue(d.removeAction(0, 1)); XCTAssertTrue(d.removeAction(0, 0))
        XCTAssertTrue(d.removeActor(0, "robin"))
        XCTAssertTrue(d.addCard(nil))
        XCTAssertTrue(d.setCardSeconds(nil, 2))
        let r = try reel(d)
        XCTAssertEqual(r.sceneCount, 1, "the first scene isn't drawn")
        let first = d.timeline(0, reel: r, drawn: nil), second = d.timeline(1, reel: r, drawn: 0)
        XCTAssertEqual(first.extras[0].items, [], "the opening isn't on a scene that isn't drawn")
        XCTAssertEqual(second.extras[0].items.map(\.what), [.opening])
        XCTAssertTrue(second.extras[0].items[0].kept)
        close(second.extras[0].items[0].t1, 2)
        // an opening the loader leaves out (no title) goes on that same scene
        var e = d
        XCTAssertTrue(e.source.remove("title", in: [.key("opening")]))
        let r2 = try reel(e)
        XCTAssertNil(r2.plans[0].opening)
        let first2 = e.timeline(0, reel: r2, drawn: nil), second2 = e.timeline(1, reel: r2, drawn: 0)
        XCTAssertEqual(first2.extras[0].items, [])
        XCTAssertEqual(second2.extras[0].items.map(\.what), [.opening])
        XCTAssertFalse(second2.extras[0].items[0].kept)
        // no scene drawn at all: it goes on scene 0
        var f = ReelDraft.newReel()
        XCTAssertTrue(f.removePiece(0, 0))
        XCTAssertTrue(f.addCard(nil))
        let none = f.timeline(0, reel: nil, drawn: nil)
        XCTAssertEqual(none.extras[0].items.map(\.what), [.opening])
        XCTAssertFalse(none.extras[0].items[0].kept)
    }

}

extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}
