import XCTest
@testable import StageCore

/// The download list (`pack-list/1`): parsing, the offers, and the redirect rule. No network.
final class PackListTests: XCTestCase {
    static let sha = String(repeating: "ab", count: 32)

    func entry(_ over: [String: Any] = [:], drop: [String] = []) -> [String: Any] {
        var e: [String: Any] = ["id": "plan-9", "version": 1, "title": "Plan 9", "size": 1000, "sha256": Self.sha,
                                "url": "https://github.com/Big-Shame-Software/Staged/releases/download/packs/plan-9.zip"]
        for (k, v) in over { e[k] = v }
        for k in drop { e[k] = nil }
        return e
    }

    func data(_ packs: [[String: Any]], format: String = "pack-list/1") -> Data {
        try! JSONSerialization.data(withJSONObject: ["format": format, "packs": packs])
    }

    func refused(_ d: Data, allowLocal: Bool = false, _ contains: String? = nil, line: UInt = #line) {
        XCTAssertThrowsError(try PackList.parse(d, allowLocal: allowLocal), line: line) { e in
            guard let r = e as? PackList.Refused else { return XCTFail("wrong error \(e)", line: line) }
            if let contains { XCTAssertTrue(r.problems.joined().contains(contains), "\(r.problems)", line: line) }
        }
    }

    // MARK: parse

    func testGoodFullEntry() throws {
        let full = entry(["needs": "1.2", "credit": "Somebody", "note": "A note",
                          "lengths": [["length": "trailer", "seconds": 30], ["length": "full", "seconds": 600.5]]])
        let list = try PackList.parse(data([full, entry(["id": "other"])]))
        XCTAssertEqual(list.entries.count, 2)
        let e = list.entries[0]
        XCTAssertEqual(e.id, "plan-9"); XCTAssertEqual(e.version, 1); XCTAssertEqual(e.size, 1000)
        XCTAssertEqual(e.needs, "1.2"); XCTAssertEqual(e.credit, "Somebody"); XCTAssertEqual(e.note, "A note")
        XCTAssertEqual(e.lengths, [.init(length: "trailer", seconds: 30), .init(length: "full", seconds: 600.5)])
    }

    func testGoodMinimalEntryAndEmptyList() throws {
        let e = try PackList.parse(data([entry()])).entries[0]
        XCTAssertNil(e.needs); XCTAssertNil(e.credit); XCTAssertNil(e.note); XCTAssertEqual(e.lengths, [])
        XCTAssertEqual(try PackList.parse(data([])).entries.count, 0)
    }

    func testUnknownKeysIgnored() throws {
        XCTAssertEqual(try PackList.parse(data([entry(["future": [1, 2]])])).entries.count, 1)
    }

    func testRefusals() {
        refused(Data("not json".utf8), "JSON object")
        refused(Data("[1]".utf8), "JSON object")
        refused(data([entry()], format: "pack-list/2"), "format")
        refused(Data(#"{"format":"pack-list/1"}"#.utf8), "packs")
        for k in ["id", "version", "title", "size", "sha256", "url"] { refused(data([entry(drop: [k])])) }
        refused(data([entry(["id": "Bad Id"])]), "id")
        refused(data([entry(["version": 1.5])]), "version")
        refused(data([entry(["version": true])]), "version")
        refused(data([entry(["version": 0])]), "version")
        refused(data([entry(["size": 0])]), "size")
        refused(data([entry(["size": 200_000_001])]), "size")
        refused(data([entry(["size": 10.5])]), "size")
        refused(data([entry(["sha256": "ABCD"])]), "sha256")
        refused(data([entry(["sha256": String(repeating: "A", count: 64)])]), "sha256")
        refused(data([entry(["title": ""])]), "title")
        refused(data([entry(["title": "two\nlines"])]), "title")
        refused(data([entry(["title": String(repeating: "x", count: 201)])]), "title")
        refused(data([entry(["needs": "one"])]), "needs")
        refused(data([entry(["needs": "1.2.3.4"])]), "needs")
        refused(data([entry(["credit": String(repeating: "c", count: 1001)])]), "credit")
        refused(data([entry(["note": "a\nb"])]), "note")
        refused(data([entry(["note": String(repeating: "n", count: 201)])]), "note")
        refused(data([entry(), entry()]), "twice")
        refused(data([entry(["lengths": [["length": "full", "seconds": 1], ["length": "trailer", "seconds": 1]]])]), "lengths")
        refused(data([entry(["lengths": [["length": "full", "seconds": 1], ["length": "full", "seconds": 2]]])]), "lengths")
        refused(data([entry(["lengths": [["length": "huge", "seconds": 1]]])]), "lengths")
        refused(data([entry(["lengths": [["length": "full", "seconds": 0]]])]), "lengths")
        refused(data([entry(["lengths": [["length": "full", "seconds": -3]]])]), "lengths")
        refused(data([entry(), entry(["id": "bad id"])]))   // one bad entry refuses the whole list
    }

    func testUrlRules() throws {
        refused(data([entry(["url": "http://example.com/a.zip"])]), "url")
        refused(data([entry(["url": "file:///tmp/a.zip"])]), "url")
        refused(data([entry(["url": "https://user:pw@example.com/a.zip"])]), "url")
        refused(data([entry(["url": "ftp://example.com/a.zip"])]), "url")
        refused(data([entry(["url": "https:///a.zip"])]), "url")
        XCTAssertEqual(try PackList.parse(data([entry(["url": "file:///tmp/a.zip"])]), allowLocal: true).entries.count, 1)
        XCTAssertEqual(try PackList.parse(data([entry(["url": "http://localhost:8000/a.zip"])]), allowLocal: true).entries.count, 1)
        XCTAssertEqual(try PackList.parse(data([entry(["url": "http://127.0.0.1/a.zip"])]), allowLocal: true).entries.count, 1)
        XCTAssertEqual(try PackList.parse(data([entry(["url": "http://[::1]:8000/a.zip"])]), allowLocal: true).entries.count, 1)
        refused(data([entry(["url": "http://example.com/a.zip"])]), allowLocal: true, "url")
    }

    func testListSizeAndCountCaps() {
        refused(Data(repeating: 0x20, count: PackList.maxBytes + 1), "bigger")
        let many = (0..<(PackList.maxEntries + 1)).map { entry(["id": "p\($0)"]) }
        refused(data(many), "more than")
        let ok = (0..<PackList.maxEntries).map { entry(["id": "p\($0)"]) }
        XCTAssertEqual(try PackList.parse(data(ok)).entries.count, PackList.maxEntries)
    }

    func testOfficialURLIsAllowed() {
        XCTAssertTrue(PackList.isAllowed(PackList.officialURL, allowLocal: false))
    }

    // MARK: offers

    func packEntry(_ id: String, _ version: Int, bundled: Bool) -> PackStore.Entry {
        PackStore.Entry(id: id, version: version, title: "T", lengths: [], url: URL(fileURLWithPath: "/x"), readInPlace: bundled)
    }

    func listEntry(version: Int = 2, needs: String? = nil) throws -> PackList.Entry {
        var o: [String: Any] = ["version": version]
        if let needs { o["needs"] = needs }
        return try PackList.parse(data([entry(o)])).entries[0]
    }

    func testOffers() throws {
        XCTAssertEqual(PackOffer.of(try listEntry(), have: [], appVersion: "1.0"), .download)
        XCTAssertEqual(PackOffer.of(try listEntry(), have: [packEntry("plan-9", 1, bundled: false)], appVersion: "1.0"), .update(from: 1))
        XCTAssertEqual(PackOffer.of(try listEntry(), have: [packEntry("plan-9", 2, bundled: false)], appVersion: "1.0"), .installed(version: 2, bundled: false))
        XCTAssertEqual(PackOffer.of(try listEntry(), have: [packEntry("plan-9", 3, bundled: true)], appVersion: "1.0"), .installed(version: 3, bundled: true))
        XCTAssertEqual(PackOffer.of(try listEntry(), have: [packEntry("other", 9, bundled: false)], appVersion: "1.0"), .download)
        XCTAssertEqual(PackOffer.of(try listEntry(needs: "1.2"), have: [], appVersion: "1.1.9"), .needsNewer("1.2"))
        XCTAssertEqual(PackOffer.of(try listEntry(needs: "1.2"), have: [], appVersion: "1.2"), .download)
        XCTAssertEqual(PackOffer.of(try listEntry(needs: "1.10"), have: [], appVersion: "1.9"), .needsNewer("1.10"))
        XCTAssertEqual(PackOffer.of(try listEntry(needs: "2"), have: [packEntry("plan-9", 2, bundled: false)], appVersion: "1.0"),
                       .installed(version: 2, bundled: false), "installed wins over needsNewer")
    }

    func testUpdateThatNeedsANewerAppIsNeedsNewer() throws {
        XCTAssertEqual(PackOffer.of(try listEntry(needs: "3"), have: [packEntry("plan-9", 1, bundled: false)], appVersion: "1.0"),
                       .needsNewer("3"))
        XCTAssertEqual(PackOffer.of(try listEntry(needs: "1"), have: [packEntry("plan-9", 1, bundled: false)], appVersion: "1.0"),
                       .update(from: 1))
    }

    func testReleaseOnlyAllowsGitHubHosts() {
        func ok(_ s: String, _ local: Bool = false) -> Bool { PackList.isAllowed(URL(string: s)!, allowLocal: local) }
        XCTAssertTrue(ok("https://github.com/a/b.zip"))
        XCTAssertTrue(ok("https://github.com:443/a/b.zip"))
        XCTAssertTrue(ok("https://objects.githubusercontent.com/a"))
        XCTAssertFalse(ok("https://example.com/a"))
        XCTAssertFalse(ok("https://github.com:8443/a"))
        XCTAssertFalse(ok("https://evilgithub.com/a"))
        XCTAssertFalse(ok("https://github.com.evil.com/a"))
        XCTAssertFalse(ok("https://githubusercontent.com/a"), "the bare domain is not a subdomain")
        XCTAssertTrue(ok("https://example.com/a", true), "Debug may use any https host")
        XCTAssertTrue(ok("http://localhost:1/a", true))
        refused(data([entry(["url": "https://example.com/a.zip"])]), "url")
        XCTAssertEqual(try? PackList.parse(data([entry(["url": "https://example.com/a.zip"])]), allowLocal: true).entries.count, 1)
    }

    func testDottedCompare() {
        XCTAssertEqual(PackList.compareDotted("1", "1.0.0"), .orderedSame)
        XCTAssertEqual(PackList.compareDotted("1.2", "1.10"), .orderedAscending)
        XCTAssertEqual(PackList.compareDotted("2", "1.9.9"), .orderedDescending)
    }

    // MARK: redirects

    func testRedirectRule() {
        let r = URLSessionTransport.allowsRedirect
        XCTAssertTrue(r(URL(string: "https://github.com/a")!, false))
        XCTAssertTrue(r(URL(string: "https://objects.githubusercontent.com/a")!, false))
        XCTAssertFalse(r(URL(string: "http://github.com/a")!, false))
        XCTAssertFalse(r(URL(string: "https://evil.com/a")!, false))
        XCTAssertFalse(r(URL(string: "https://githubusercontent.com.evil.com/a")!, false))
        XCTAssertFalse(r(URL(string: "https://notgithub.com/a")!, false))
        XCTAssertFalse(r(URL(string: "http://localhost:8000/a")!, false))
        XCTAssertTrue(r(URL(string: "http://localhost:8000/a")!, true))
        XCTAssertFalse(r(URL(string: "https://github.com:8443/a")!, false))
        XCTAssertTrue(r(URL(string: "https://github.com:443/a")!, false))
        XCTAssertFalse(r(URL(string: "file:///tmp/a")!, true))
        XCTAssertFalse(r(URL(string: "https://evil.com/a")!, true))
    }
}
