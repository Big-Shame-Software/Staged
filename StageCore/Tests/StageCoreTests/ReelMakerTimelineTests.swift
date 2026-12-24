import CoreGraphics
import XCTest
@testable import StageCore

/// The reel maker's timeline (RM4, D-0065): the bars a scene's actions make, read from the player's own clock; what a
/// drag of a bar's end, a drag of a bar, an action added at the play head and a delete write, each as its exact text;
/// what they refuse; edits undone to the same bytes; every bundled house reel's bars against an independent sum from
/// the reel's text, the balloons it shows and the player's scene lengths; and a scene made and timed in the maker
/// that saves, reopens, checks clean and plays as timed.
final class ReelMakerTimelineTests: XCTestCase {
    static let robin = ReelMakerActorsTests.robin, alex = ReelMakerActorsTests.alex, car = ReelMakerActorsTests.car
    static let chair = ReelMakerActorsTests.chair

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
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("rm4-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        temps.append(d)
        return d.appendingPathComponent(name)
    }

    func text(_ d: ReelDraft) -> String { String(decoding: d.data, as: UTF8.self) }
    func problems(_ d: ReelDraft) -> [String] { HouseReel.check(data: d.data, reelDir: FileManager.default.temporaryDirectory).problems }
    func reel(_ d: ReelDraft) throws -> HouseReel { try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory) }
    func timeline(_ d: ReelDraft, _ i: Int = 0) throws -> SceneTimeline {
        let r = try reel(d)
        return d.timeline(i, reel: r, drawn: r.sceneIDs.firstIndex(of: d.scenes[i].id))
    }
    func row(_ d: ReelDraft, _ name: String) throws -> TimelineRow { try XCTUnwrap(try timeline(d).row(name)) }
    /// The scene's actions as written, each with the white space outside its strings taken out (the file's own text,
    /// in its own key order).
    func actions(_ d: ReelDraft, _ i: Int = 0) throws -> [String] {
        let es = try XCTUnwrap(d.source.node(at: [.key("scenes"), .index(i)])?["actions"]?.elements)
        return es.map { e in
            var t = ""
            ReelSource.write(e.value, into: &t)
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
    }
    func close(_ a: Double, _ b: Double, _ m: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a, b, accuracy: 0.05, m, file: file, line: line)
    }

    /// A street with robin and alex: robin walks (3 s, the default), says a line (its reading time) and waits 2 s;
    /// alex walks for 4 s, sits on the chair and says a line seated. Laid out one key a line, as the house writes reels.
    func street() -> ReelDraft {
        let s = """
        {
          "format": "staging/2",
          "title": "T",
          "places": {
            "s": {
              "frame": "street",
              "time": "day"
            }
          },
          "scenes": [
            {
              "id": "a",
              "place": "s",
              "pieces": [
                {
                  "id": "chair",
                  "use": "\(Self.chair)",
                  "x": 1000,
                  "y": 1560
                }
              ],
              "actors": {
                "robin": {
                  "use": "\(Self.robin)"
                },
                "alex": {
                  "use": "\(Self.alex)"
                }
              },
              "start": {
                "robin": [
                  300,
                  1600
                ],
                "alex": [
                  1300,
                  1600
                ]
              },
              "actions": [
                {
                  "actor": "robin",
                  "verb": "walk",
                  "to": [
                    600,
                    1600
                  ]
                },
                {
                  "actor": "alex",
                  "verb": "walk",
                  "to": [
                    1100,
                    1600
                  ],
                  "seconds": 4
                },
                {
                  "actor": "robin",
                  "verb": "say",
                  "text": "Hot out."
                },
                {
                  "actor": "alex",
                  "verb": "sit",
                  "on": "chair"
                },
                {
                  "actor": "robin",
                  "verb": "stand",
                  "seconds": 2
                },
                {
                  "actor": "alex",
                  "verb": "say",
                  "text": "It is."
                }
              ]
            }
          ]
        }

        """
        return try! ReelDraft(data: Data(s.utf8))
    }

    // MARK: 1. the bars

    func testTheBarsFollowTheHouseClockInTurnPerActor() throws {
        let d = street()
        XCTAssertEqual(problems(d), [])
        let tl = try timeline(d)
        XCTAssertEqual(tl.lead, 0)
        XCTAssertEqual(tl.rows.map(\.name), ["robin", "alex"], "the scene's actor order")
        XCTAssertEqual(tl.rows.map(\.kind), [.person, .person])
        let r = tl.rows[0].bars, a = tl.rows[1].bars
        XCTAssertEqual(r.map(\.index), [0, 2, 4])
        XCTAssertEqual(a.map(\.index), [1, 3, 5])
        let hot = HouseText.pieces("Hot out.").last!.to, itIs = HouseText.pieces("It is.").last!.to
        close(r[0].t0, 0); close(r[0].t1, 3, "the default 3 s")
        close(r[1].t0, 3); close(r[1].t1, 3 + hot, "the reading time")
        close(r[2].t0, 3 + hot); close(r[2].t1, 5 + hot)
        close(a[0].t1, 4); close(a[1].t0, 4); close(a[1].t1, 7); close(a[2].t1, 7 + itIs)
        XCTAssertEqual(r.map(\.written), [false, false, true])
        XCTAssertEqual(r.map(\.isWait), [false, false, true])
        XCTAssertTrue(r[2].isPlainWait)
        XCTAssertEqual(r.map(\.label), ["walk to 600, 1600", "say “Hot out.”", "wait"])
        XCTAssertEqual(r[1].text, "Hot out.")
        XCTAssertEqual(a[1].label, "sit on chair")
        XCTAssertTrue((r + a).allSatisfy(\.kept))
        let player = try reel(d)
        close(tl.length, player.duration(scene: 0), "the scene's length is the player's")
        close(tl.length, 7 + itIs)
    }

    func testALeftOutActionIsAMarkAtItsTurnAndCantBeDragged() throws {
        var d = street()
        // a sit on a piece that isn't there is left out: it takes no time
        XCTAssertTrue(d.setAction(0, 3, "on", .string("nowhere")))
        var tl = try timeline(d)
        let a = try XCTUnwrap(tl.row("alex"))
        XCTAssertFalse(a.bars[1].kept)
        close(a.bars[1].t0, 4); close(a.bars[1].t1, 4)
        close(a.bars[2].t0, 4, "the next action starts where the left-out one would have")
        var e = d
        XCTAssertEqual(e.resizeBar(0, row: a, bar: 1, to: 2), .refused("This action is left out of the scene (the check says why), so it has no length to change."))
        if case .refused = e.moveBar(0, row: a, bar: 1, to: 6) {} else { XCTFail("a left-out action can't be moved") }
        XCTAssertEqual(e.data, d.data)
        // a scene that isn't drawn: no times
        tl = d.timeline(0, reel: nil, drawn: nil)
        XCTAssertTrue(tl.rows.allSatisfy { $0.kind == .notDrawn && $0.bars.allSatisfy { !$0.kept && $0.t0 == 0 } })
    }

    // MARK: 2. drag a bar's end: seconds

    func testDraggingABarsEndWritesItsSeconds() throws {
        var d = street()
        let before = d.data
        let r = try row(d, "robin")
        XCTAssertEqual(d.resizeBar(0, row: r, bar: 0, to: 4.26), .done)
        XCTAssertEqual(try actions(d)[0], #"{"actor":"robin","verb":"walk","to":[600,1600],"seconds":4.3}"#, "snapped to a tenth")
        XCTAssertTrue(text(d).contains("""
                    1600
                  ],
                  "seconds": 4.3
                },
        """), "written after to, laid out as the file is")
        let r2 = try row(d, "robin")
        close(r2.bars[0].t1, 4.3); close(r2.bars[1].t0, 4.3, "the say follows: no wait after the walk")
        // undone as a text edit: the seconds taken out again gives the same bytes
        XCTAssertTrue(d.setAction(0, 0, "seconds", nil))
        XCTAssertEqual(d.data, before, "the walk's seconds taken out: the same bytes")
        XCTAssertEqual(problems(d), [])
    }

    func testAWaitAfterABarGivesOrTakesWhatItsEndGains() throws {
        var d = street()
        let r = try row(d, "robin")
        // the say is followed by robin's 2 s wait: lengthen the say by a second, and the wait loses one
        let say = r.bars[1]
        XCTAssertEqual(d.resizeBar(0, row: r, bar: 1, to: say.length + 1), .done)
        let a = try actions(d)
        XCTAssertEqual(a[4], #"{"actor":"robin","verb":"stand","seconds":1}"#)
        let r2 = try row(d, "robin")
        close(r2.bars[2].t1, r.bars[2].t1, "the wait's end stays put")
        // more than the wait holds: the wait comes to 0 and is taken out (a plain wait), and later bars follow
        let r3 = try row(d, "robin")
        XCTAssertEqual(d.resizeBar(0, row: r3, bar: 1, to: r3.bars[1].length + 5), .done)
        XCTAssertEqual(try actions(d).count, 5, "the plain wait is gone")
        XCTAssertEqual(try row(d, "robin").bars.count, 2)
    }

    func testResizingAWaitChangesOnlyItsSecondsAndAtZeroTakesItOut() throws {
        var d = street()
        let r = try row(d, "robin")
        XCTAssertEqual(d.resizeBar(0, row: r, bar: 2, to: 3.5), .done)
        XCTAssertEqual(try actions(d)[4], #"{"actor":"robin","verb":"stand","seconds":3.5}"#)
        XCTAssertEqual(d.resizeBar(0, row: try row(d, "robin"), bar: 2, to: 0), .done)
        XCTAssertEqual(try actions(d).count, 5)
        var e = street()
        XCTAssertEqual(e.resizeBar(0, row: r, bar: 2, to: 2), .unchanged, "a drag back to where it was")
        XCTAssertEqual(e.resizeBar(0, row: r, bar: 0, to: 3601), .refused("An action can last at most 3600 seconds."))
        XCTAssertEqual(e.data, street().data)
    }

    // MARK: 3. drag a bar: the wait before it

    func testDraggingABarLaterPutsInAWaitAndBackTakesItOut() throws {
        var d = street()
        let original = d.data
        let r = try row(d, "robin")
        XCTAssertEqual(d.moveBar(0, row: r, bar: 1, to: r.bars[1].t0 + 1.52), .done)
        let a = try actions(d)
        XCTAssertEqual(a.count, 7)
        XCTAssertEqual(a[2], #"{"actor":"robin","verb":"stand","seconds":1.5}"#, "a wait just before the say")
        XCTAssertEqual(a[3], #"{"actor":"robin","verb":"say","text":"Hot out."}"#)
        XCTAssertEqual(a[5], #"{"actor":"robin","verb":"stand","seconds":0.5}"#, "the wait after it gives the 1.5 s back")
        XCTAssertTrue(text(d).contains("""
                {
                  "actor": "robin",
                  "verb": "stand",
                  "seconds": 1.5
                },
        """), "laid out like its neighbours")
        let r2 = try row(d, "robin")
        close(r2.bars[2].t0, r.bars[1].t0 + 1.5)
        close(r2.bars.last!.t1, r.bars.last!.t1, "later bars stay put while the wait after has room")
        XCTAssertEqual(problems(d), [])
        // dragged back: the wait before comes to 0 and goes, the wait after gets its 2 s back: the same bytes
        XCTAssertEqual(d.moveBar(0, row: r2, bar: 2, to: r2.bars[2].t0 - 1.5), .done)
        XCTAssertEqual(d.data, original)
    }

    func testDraggingABarEarlierShortensTheWaitBeforeItAndNoFurther() throws {
        var d = street()
        // robin's wait, then a new walk after it
        XCTAssertNotNil(d.addAction(0, actor: "robin", verb: "walk", [("to", .array([.int(200), .int(1600)]))]))
        let r = try row(d, "robin")
        XCTAssertEqual(r.bars.count, 4)
        XCTAssertEqual(d.moveBar(0, row: r, bar: 3, to: r.bars[3].t0 - 0.5), .done)
        XCTAssertEqual(try actions(d)[4], #"{"actor":"robin","verb":"stand","seconds":1.5}"#)
        let r2 = try row(d, "robin")
        let line = "robin's actions run in turn: this one can't start before the one before it ends."
        var e = d
        XCTAssertEqual(e.moveBar(0, row: r2, bar: 3, to: r2.bars[3].t0 - 1.6), .refused(line), "before the say ends")
        XCTAssertEqual(e.moveBar(0, row: r2, bar: 1, to: r2.bars[1].t0 - 0.1), .refused(line), "no wait before the say")
        XCTAssertEqual(e.moveBar(0, row: r2, bar: 0, to: -1), .refused(line), "nothing starts before the scene")
        XCTAssertEqual(e.data, d.data)
        // all the way: the plain wait goes
        XCTAssertEqual(d.moveBar(0, row: r2, bar: 3, to: r2.bars[3].t0 - 1.5), .done)
        XCTAssertEqual(try row(d, "robin").bars.map(\.verb), ["walk", "say", "walk"])
    }

    func testAWaitCantBeMovedOnlyResized() throws {
        var d = street()
        let r = try row(d, "robin")
        XCTAssertEqual(d.moveBar(0, row: r, bar: 2, to: r.bars[2].t0 + 1),
                       .refused("A wait starts when the action before it ends. Drag its end to make it longer or shorter, or delete it."))
    }

    func testASeatedActorGetsNoWaitButTheSitCanBeLengthened() throws {
        var d = street()
        let a = try row(d, "alex")
        // alex's say comes while seated: a wait before it would stand alex up (D-0065, the owner: no waits)
        XCTAssertEqual(d.moveBar(0, row: a, bar: 2, to: a.bars[2].t0 + 1),
                       .refused("alex is seated; a wait would stand them up. Lengthen the sit, or add a Stand first."))
        XCTAssertEqual(d.data, street().data)
        // the sit's end is dragged instead: it holds alex longer, and the say follows
        XCTAssertEqual(d.resizeBar(0, row: a, bar: 1, to: a.bars[1].length + 1), .done)
        XCTAssertEqual(try actions(d)[3], #"{"actor":"alex","verb":"sit","seconds":4,"on":"chair"}"#)
        close(try row(d, "alex").bars[2].t0, a.bars[2].t0 + 1)
        // a sit itself can be moved later: alex is standing before it
        var e = street()
        XCTAssertEqual(e.moveBar(0, row: a, bar: 1, to: a.bars[1].t0 + 1), .done)
        XCTAssertEqual(try actions(e)[3], #"{"actor":"alex","verb":"stand","seconds":1}"#)
    }

    func testAWaitAfterAPosedActionKeepsThePose() throws {
        var e = street()
        XCTAssertTrue(e.setAction(0, 2, "pose", .string("point")))
        let r0 = try row(e, "robin")
        // robin's wait after the posed say is lengthened, never replaced; a new wait after the say copies its pose
        XCTAssertTrue(e.removeAction(0, 4))
        XCTAssertNotNil(e.addAction(0, actor: "robin", verb: "walk", [("to", .array([.int(200), .int(1600)]))]))
        let r1 = try row(e, "robin")
        XCTAssertEqual(e.moveBar(0, row: r1, bar: 2, to: r1.bars[2].t0 + 1), .done)
        XCTAssertEqual(try actions(e)[5], #"{"actor":"robin","verb":"stand","seconds":1,"pose":"point"}"#, "the say's pose is held")
        XCTAssertEqual(problems(e), [])
        _ = r0
    }

    func testAVehiclesWaitIsAStop() throws {
        var d = ReelDraft.newReel()
        let car = try XCTUnwrap(d.addActor(0, use: Self.car, x: 300, y: 1760))
        XCTAssertNotNil(d.goTo(0, car, .road(x: 1200)))
        XCTAssertNotNil(d.goTo(0, car, .road(x: 2000)))
        let r = try row(d, car)
        XCTAssertEqual(r.kind, .vehicle)
        XCTAssertEqual(d.moveBar(0, row: r, bar: 1, to: r.bars[1].t0 + 2), .done)
        XCTAssertEqual(try actions(d)[1], #"{"actor":"old-car","verb":"stop","seconds":2}"#)
        XCTAssertTrue(try row(d, car).bars[1].isWait)
        XCTAssertEqual(problems(d), [])
    }

    // MARK: 4. add at the play head, and delete

    func testAnActionAddedAfterTheLastOneWaitsForThePlayHead() throws {
        var d = street()
        let r = try row(d, "robin")
        let end = r.bars.last!.t1
        let k = try XCTUnwrap(d.addAction(0, row: r, at: end + 2.04, verb: "walk", [("to", .array([.int(900), .int(1600)]))]))
        let a = try actions(d)
        XCTAssertEqual(k, 6)
        XCTAssertEqual(a[5], #"{"actor":"robin","verb":"stand","seconds":2}"#)
        XCTAssertEqual(a[6], #"{"actor":"robin","verb":"walk","to":[900,1600]}"#, "no seconds: the default holds")
        close(try row(d, "robin").bars.last!.t0, end + 2)
        XCTAssertEqual(problems(d), [])
    }

    func testAnActionAddedInsideAWaitSplitsItSoLaterBarsKeepTheirTimes() throws {
        var d = street()
        XCTAssertTrue(d.setAction(0, 4, "seconds", .int(8)))
        XCTAssertNotNil(d.addAction(0, actor: "robin", verb: "walk", [("to", .array([.int(200), .int(1600)]))]))
        let r = try row(d, "robin")
        let wait = r.bars[2], last = r.bars[3]
        let k = try XCTUnwrap(d.addAction(0, row: r, at: wait.t0 + 1, verb: "say", [("text", .string("Hm."))]))
        let a = try actions(d)
        XCTAssertEqual(a[4], #"{"actor":"robin","verb":"stand","seconds":1}"#)
        XCTAssertEqual(a[k], #"{"actor":"robin","verb":"say","text":"Hm."}"#)
        let hm = HouseText.pieces("Hm.").last!.to
        XCTAssertEqual(a[k + 1], "{\"actor\":\"robin\",\"verb\":\"stand\",\"seconds\":\(ReelSource.number(((7 - hm) * 10).rounded() / 10))}", "the rest, to a tenth")
        close(try row(d, "robin").bars.last!.t0, last.t0, "the walk after keeps its time")
    }

    func testAnActionAddedInsideAnotherGoesAfterIt() throws {
        var d = street()
        let r = try row(d, "robin")
        let k = try XCTUnwrap(d.addAction(0, row: r, at: 1, verb: "think", [("text", .string("Hm."))]))
        XCTAssertEqual(k, 1, "right after the walk in the list")
        let r2 = try row(d, "robin")
        XCTAssertEqual(r2.bars.map(\.verb), ["walk", "think", "say", "stand"])
        close(r2.bars[1].t0, 3)
        // before every action: first in the list
        let r3 = try row(d, "robin")
        XCTAssertEqual(d.addAction(0, row: r3, at: 0, verb: "stand", [("seconds", .int(1))]), 0)
        // a seated actor's new action after its last starts when the last ends: no wait to stand it up
        var e = street()
        let a = try row(e, "alex")
        let j = try XCTUnwrap(e.addAction(0, row: a, at: a.bars.last!.t1 + 3, verb: "think", [("text", .string("Hot."))]))
        XCTAssertEqual(try actions(e).count, 7)
        XCTAssertEqual(try actions(e)[j], #"{"actor":"alex","verb":"think","text":"Hot."}"#)
        close(try row(e, "alex").bars.last!.t0, a.bars.last!.t1)
        // an actor with no actions yet: a wait from the scene's start, then the action
        var f = ReelDraft.newReel()
        let robin = try XCTUnwrap(f.addActor(0, use: Self.robin, x: 300, y: 1600))
        XCTAssertNotNil(f.addAction(0, row: try row(f, robin), at: 2.5, verb: "say", [("text", .string("Hello."))]))
        XCTAssertEqual(try actions(f), [#"{"actor":"robin","verb":"stand","seconds":2.5}"#, #"{"actor":"robin","verb":"say","text":"Hello."}"#])
        close(try row(f, robin).bars[1].t0, 2.5)
        XCTAssertEqual(problems(f), [])
    }

    func testDeletingABarRemovesTheActionAndLaterBarsFollow() throws {
        var d = street()
        XCTAssertTrue(d.removeAction(0, 2))
        let r = try row(d, "robin")
        XCTAssertEqual(r.bars.map(\.verb), ["walk", "stand"])
        close(r.bars[1].t0, 3)
    }

    func testTheAddMenuOffersTheVerbsHouseReelsAcceptForEachKind() {
        XCTAssertEqual(ReelDraft.addVerbs(.animal), ["walk", "sit", "stand"])
        XCTAssertEqual(ReelDraft.addVerbs(.vehicle), ["drive", "stop", "park", "coast", "say"])
        XCTAssertFalse(ReelDraft.addVerbs(.flier).contains("coast"))
        XCTAssertTrue(ReelDraft.addVerbs(.person).contains("board"))
        for v in ReelDraft.addVerbs(.person) + ReelDraft.addVerbs(.vehicle) + ReelDraft.addVerbs(.flier) {
            let w = ReelDraft.resolved(v)
            XCTAssertTrue(["say", "think", "climb", "fly"].contains(w) || HouseReel.vehicleVerbs.contains(w) || HouseReel.riderVerbs.contains(w)
                          || StageKit.knownVerbs.contains(w), "\(v) is a house verb")
        }
    }

    // MARK: 4b. the review's cases

    func testAnOffstageVoicesLineCanBeLengthenedButNotMoved() throws {
        var d = street()
        XCTAssertNotNil(d.addAction(0, actor: "robin", verb: "walk", [("to", .array([.int(200), .int(1600)]))]))
        // a voice is a name that isn't an actor, speaking from off the picture
        let path = ReelDraft.actionsPath(0)
        let n = try XCTUnwrap(d.source.node(at: path)?.elements?.count)
        for (k, t) in ["Who's there?", "Only me."].enumerated() {
            XCTAssertTrue(d.insertAction(0, at: n + k, .object([("actor", .string("voice")), ("verb", .string("say")), ("text", .string(t)), ("offstage", .string("left"))])))
        }
        XCTAssertEqual(problems(d), [])
        let v = try row(d, "voice")
        XCTAssertEqual(v.kind, .voice)
        XCTAssertEqual(v.bars.count, 2)
        close(v.bars[1].t0, v.bars[0].t1, "in turn, on its own clock")
        var e = d
        if case .refused = e.moveBar(0, row: v, bar: 1, to: v.bars[1].t0 + 1) {} else { XCTFail("a voice gets no wait") }
        XCTAssertEqual(e.data, d.data)
        XCTAssertEqual(e.resizeBar(0, row: v, bar: 0, to: 4), .done)
        close(try row(e, "voice").bars[1].t0, 4, "its next line follows")
        XCTAssertEqual(problems(e), [])
        XCTAssertNil(e.addAction(0, row: v, at: 1, verb: "say", [("text", .string("Hm."))]), "no add for a voice")
    }

    func testAnyVerbWithNoPoseKeepsASitterSeatedAndAPoseStandsThemUp() throws {
        var d = street()
        // alex sits on the chair, then (with no pose) uses something: a wait before the use would stand alex up
        XCTAssertTrue(d.insertAction(0, at: 4, .object([("actor", .string("alex")), ("verb", .string("use"))])))
        XCTAssertEqual(problems(d), [])
        let a = try row(d, "alex")
        XCTAssertEqual(a.bars.map(\.verb), ["walk", "sit", "use", "say"])
        XCTAssertTrue(d.seated(0, a, before: 2))
        XCTAssertTrue(d.seated(0, a, before: 3), "still seated after the use")
        var e = d
        XCTAssertEqual(e.moveBar(0, row: a, bar: 2, to: a.bars[2].t0 + 1), .refused(ReelDraft.seatedLine("alex")))
        // a take keeps them seated, even with a pose; a pose on anything else stands them up
        XCTAssertTrue(d.setAction(0, 4, "pose", .string("point")))
        let a2 = try row(d, "alex")
        XCTAssertFalse(d.seated(0, a2, before: 3), "a posed use stands alex up")
        XCTAssertEqual(d.moveBar(0, row: a2, bar: 3, to: a2.bars[3].t0 + 1), .done)
        var f = street()
        XCTAssertTrue(f.insertAction(0, at: 4, .object([("actor", .string("alex")), ("verb", .string("take")), ("what", .string("chair")), ("pose", .string("point"))])))
        XCTAssertTrue(f.seated(0, try row(f, "alex"), before: 3), "a take never stands them up")
        // an animal sits too
        XCTAssertFalse(f.seated(0, try row(f, "robin"), before: 3))
    }

    func testASitAddedInsideAWaitIsNotFollowedByAWait() throws {
        var d = street()
        XCTAssertTrue(d.setAction(0, 4, "seconds", .int(8)))
        let r = try row(d, "robin")
        let wait = r.bars[2]
        let k = try XCTUnwrap(d.addAction(0, row: r, at: wait.t0 + 1, verb: "sit"))
        let a = try actions(d)
        XCTAssertEqual(a[4], #"{"actor":"robin","verb":"stand","seconds":1}"#)
        XCTAssertEqual(a[k], #"{"actor":"robin","verb":"sit"}"#)
        XCTAssertEqual(try row(d, "robin").bars.map(\.verb), ["walk", "say", "stand", "sit"], "no stand after the sit to undo it")
        // any other action's rest of the wait holds that action's own pose, not the one before the wait
        var e = street()
        XCTAssertTrue(e.setAction(0, 4, "seconds", .int(8)))
        XCTAssertTrue(e.setAction(0, 2, "pose", .string("point")))
        let r2 = try row(e, "robin")
        let j = try XCTUnwrap(e.addAction(0, row: r2, at: r2.bars[2].t0 + 1, verb: "stand", [("seconds", .int(1))]))
        XCTAssertEqual(try actions(e)[j + 1], #"{"actor":"robin","verb":"stand","seconds":6}"#, "the plain stand's rest has no pose")
    }

    func testAWaitAfterABarNeverGrowsPastTheMostSeconds() throws {
        var d = street()
        XCTAssertTrue(d.setAction(0, 4, "seconds", .int(3599)))
        let r = try row(d, "robin")
        var e = d
        XCTAssertEqual(e.resizeBar(0, row: r, bar: 1, to: r.bars[1].length - 1.5), .refused("A wait can last at most 3600 seconds."))
        XCTAssertEqual(e.data, d.data)
        XCTAssertEqual(e.resizeBar(0, row: r, bar: 1, to: r.bars[1].length - 0.5), .done)
    }

    func testAnActionsEndNeverComesToNothing() throws {
        var d = street()
        let r = try row(d, "robin")
        XCTAssertEqual(d.resizeBar(0, row: r, bar: 0, to: 0), .done)
        XCTAssertEqual(try actions(d)[0], #"{"actor":"robin","verb":"walk","to":[600,1600],"seconds":0.1}"#, "a walk lasts at least a tenth")
    }

    // MARK: 5. bundled reels

    /// For every bundled house reel's drawn scenes, each actor's bars against a sum made from the reel's own text (in
    /// turn; `seconds`, else 3 s, else the reading time; a left-out action takes none), each say's and think's bar
    /// against the balloons the frame shows, and the scene's length against the player's (StageRunner), within 0.05 s.
    func testTheBarsMatchThePlayersClockForEveryBundledHouseReel() throws {
        var scenesChecked = 0, barsChecked = 0, balloonsChecked = 0, leftOut = 0
        // and the sled's coasts (RM5b), which no bundled reel has
        let coasts = HouseCoastTests.reels.appendingPathComponent("sl1-coast.reel")
        for url in ReelMakerTests.bundledHouseReels + [coasts] {
            let name = url.lastPathComponent
            let d = try ReelDraft(data: try Data(contentsOf: url))
            let r = try HouseReel(path: url.path)
            XCTAssertEqual(try StageRunner.open(url.path), r.sceneIDs, name)
            let check = HouseReel.check(url.path)
            for (i, s) in d.scenes.enumerated() {
                guard let k = r.sceneIDs.firstIndex(of: s.id) else { continue }
                let tl = d.timeline(i, reel: r, drawn: k)
                let lead = r.lead(scene: k)
                XCTAssertEqual(tl.length, StageRunner.duration(sceneIndex: k), accuracy: 0.05, "\(name) \(s.id): the player's length")
                var end = 0.0
                for row in tl.rows {
                    var t = 0.0
                    for b in row.bars {
                        let f = d.fields(i, b.index)
                        let tag = "\(name) \(s.id) \(row.name) action \(b.n)"
                        XCTAssertEqual(b.t0, lead + t, accuracy: 0.05, "\(tag): starts in turn")
                        guard b.kept else {
                            XCTAssertEqual(b.t1, b.t0, tag)
                            // left out: the check says so, naming this action
                            let label = "scene \(s.id) actor \(row.name) action \(b.n)"
                            XCTAssertTrue(check.problems.contains { $0.hasPrefix(label) } || row.kind == .voice, "\(tag): left out, and the check names it")
                            leftOut += 1
                            continue
                        }
                        let raw = b.verb.lowercased().trimmingCharacters(in: .whitespaces)
                        var expect = f["seconds"]?.number ?? HouseReel.defaultSeconds
                        if f["seconds"] == nil, ["say", "think"].contains(raw), let tx = f["text"]?.string {
                            expect = HouseText.pieces(tx).last?.to ?? 0
                        }
                        XCTAssertEqual(b.length, expect, accuracy: 0.05, "\(tag): lasts its seconds")
                        t += expect
                        barsChecked += 1
                    }
                    end = max(end, t)
                }
                XCTAssertEqual(tl.length, lead + max(1, end), accuracy: 0.05, "\(name) \(s.id): the last end is the scene's end")
                // the balloons the frame shows start and end with their bars
                let p = r.plans[k]
                for bl in p.balloons {
                    guard let ai = bl.actor else { continue }
                    let who = p.actors[ai].name
                    let bars = tl.row(who)?.bars.filter(\.kept) ?? []     // a say, a think, or a say riding on another action
                    XCTAssertTrue(bars.contains { $0.t0 - 0.05 <= lead + bl.t0 && lead + bl.t1 <= $0.t1 + 0.05 },
                                  "\(name) \(s.id): \(who)'s balloon \(bl.text.prefix(20)) at \(bl.t0) lies within a bar")
                    balloonsChecked += 1
                }
                for bl in p.balloons where bl.actor == nil {
                    let voiceBars = tl.rows.filter { $0.kind == .voice }.flatMap(\.bars)
                    XCTAssertTrue(voiceBars.contains { $0.t0 - 0.05 <= lead + bl.t0 && lead + bl.t1 <= $0.t1 + 0.05 },
                                  "\(name) \(s.id): the voice's balloon \(bl.text.prefix(20)) lies within a voice bar")
                    balloonsChecked += 1
                }
                scenesChecked += 1
            }
        }
        XCTAssertGreaterThanOrEqual(scenesChecked, 50, "every bundled reel's scenes")
        XCTAssertGreaterThanOrEqual(barsChecked, 1000)
        XCTAssertGreaterThan(balloonsChecked, 10)
        print("rm4: clock checked over \(scenesChecked) scenes, \(barsChecked) bars, \(balloonsChecked) balloons; \(leftOut) left out")
    }

    /// For every bundled house reel, an action dragged later (a wait put in before it) and back saves the same bytes,
    /// and its end dragged and the edit undone (the window keeps the text from before) does too.
    func testEveryBundledReelsBarDraggedAndBackSavesTheSameBytes() throws {
        var exercised = 0, skipped: [String] = []
        for url in ReelMakerTests.bundledHouseReels {
            let data = try Data(contentsOf: url)
            let original = try ReelDraft(data: data)
            XCTAssertEqual(original.data, data, url.lastPathComponent)
            let r = try HouseReel(path: url.path)
            let before = exercised
            defer { if exercised == before { skipped.append(url.lastPathComponent) } }
            search: for (i, s) in original.scenes.enumerated() {
                guard let k = r.sceneIDs.firstIndex(of: s.id) else { continue }
                let tl = original.timeline(i, reel: r, drawn: k)
                for row in tl.rows where row.kind != .voice {
                    // a wait beside it is changed and changed back: its seconds must be written as the maker writes them
                    func tidy(_ w: TimelineBar, least: Double) -> Bool {
                        guard w.kept, w.length >= least, let raw = original.fields(i, w.index)["seconds"], case .scalar(let t) = raw,
                              let v = raw.number else { return false }
                        return t == ReelSource.number(v) && abs(v * 10 - (v * 10).rounded()) < 1e-9
                    }
                    for (b, bar) in row.bars.enumerated() where bar.kept && !bar.isWait && b > 0
                        && (!row.bars[b - 1].isWait || tidy(row.bars[b - 1], least: 0))
                        && (!row.bars.indices.contains(b + 1) || !row.bars[b + 1].isWait || tidy(row.bars[b + 1], least: 1))
                        && (row.bars[b - 1].isWait || !original.seated(i, row, before: b)) {
                        var d = original
                        XCTAssertEqual(d.moveBar(i, row: row, bar: b, to: bar.t0 + 1), .done, url.lastPathComponent)
                        XCTAssertNotEqual(d.data, data)
                        let r2 = try HouseReel(data: d.data, reelDir: url.deletingLastPathComponent())
                        let moved = d.timeline(i, reel: r2, drawn: r2.sceneIDs.firstIndex(of: s.id))
                        let mr = try XCTUnwrap(moved.row(row.name))
                        let nb = row.bars[b - 1].isWait ? b : b + 1         // a new wait goes in before it
                        XCTAssertEqual(mr.bars[nb].t0, bar.t0 + 1, accuracy: 0.05, url.lastPathComponent)
                        XCTAssertEqual(d.moveBar(i, row: mr, bar: nb, to: bar.t0), .done)
                        XCTAssertEqual(d.data, data, "\(url.lastPathComponent): dragged back, the same bytes")
                        // its end dragged, then its seconds put back as they were written (or taken out): the same bytes
                        var e = original
                        XCTAssertEqual(e.resizeBar(i, row: row, bar: b, to: bar.length + 0.5), .done)
                        XCTAssertNotEqual(e.data, data)
                        // the bar's seconds and the wait after it (which gave up the half second), as they were written
                        var touched = [bar.index]
                        if let w = original.waitAfter(row, b) { touched.append(w.index) }
                        for k in touched {
                            let was = original.source.node(at: ReelDraft.actionPath(i, k))?["seconds"]
                            if let was {            // its own text ("3.0" stays "3.0")
                                XCTAssertTrue(e.source.set("seconds", node: was, in: ReelDraft.actionPath(i, k), after: ["actor", "verb", "to"]))
                            } else { e.setAction(i, k, "seconds", nil) }
                        }
                        XCTAssertEqual(e.data, data, "\(url.lastPathComponent): its end dragged and put back, the same bytes")
                        exercised += 1
                        break search
                    }
                }
            }
        }
        XCTAssertGreaterThanOrEqual(exercised, 9, "the bundled reels with an action to drag")
        print("rm4: bars dragged and back in \(exercised) of \(ReelMakerTests.bundledHouseReels.count) bundled reels; skipped: \(skipped)")
    }

    // MARK: 6. made and timed in the maker

    func testASceneMadeAndTimedInTheMakerSavesReopensChecksAndPlaysAsTimed() throws {
        var d = ReelDraft.newReel(title: "Timed")
        let chair = try XCTUnwrap(d.addPiece(0, use: Self.chair, x: 1000, y: 1560))
        let robin = try XCTUnwrap(d.addActor(0, use: Self.robin, x: 300, y: 1640))
        let alex = try XCTUnwrap(d.addActor(0, use: Self.alex, x: 1400, y: 1640))
        // robin walks over and greets; alex waits for the greeting, then answers and sits
        XCTAssertNotNil(d.goTo(0, robin, .ground(x: 700, y: 1640)))
        XCTAssertEqual(d.resizeBar(0, row: try row(d, robin), bar: 0, to: 4), .done)
        XCTAssertNotNil(d.addAction(0, row: try row(d, robin), at: 4, verb: "say", [("text", .string("Morning."))]))
        let greet = try row(d, robin).bars[1]
        XCTAssertNotNil(d.addAction(0, row: try row(d, alex), at: greet.t1 + 0.5, verb: "say", [("text", .string("Morning to you."))]))
        XCTAssertNotNil(d.goTo(0, alex, .seat(chair)))
        let answer = try row(d, alex).bars[1]
        close(answer.t0, greet.t1 + 0.5, "alex answers half a second after robin")
        XCTAssertEqual(problems(d), [])

        let url = temp("timed.reel")
        try d.data.write(to: url)
        let reopened = try ReelDraft(data: try Data(contentsOf: url))
        XCTAssertEqual(reopened.data, d.data)
        XCTAssertEqual(HouseReel.check(url.path).problems, [])
        let r = try HouseReel(path: url.path)
        XCTAssertEqual(try StageRunner.open(url.path), ["scene-1"])
        let tl = reopened.timeline(0, reel: r, drawn: 0)
        close(tl.length, StageRunner.duration(sceneIndex: 0))
        // as timed: robin's balloon from 4 s, alex's from half a second after it ends
        let bs = r.plans[0].balloons
        let rb = try XCTUnwrap(bs.first { $0.text == "Morning." }), ab = try XCTUnwrap(bs.first { $0.text == "Morning to you." })
        close(rb.t0, 4); close(ab.t0, rb.t1 + 0.5)
        XCTAssertNotNil(StageRunner.image(sceneIndex: 0, t: ab.t0))
    }
}
