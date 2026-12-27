import XCTest
import CryptoKit
import Combine
@testable import StageCore

/// The download engine: the archive checks, the unpack, the install, the transport on file: URLs, and the model.
/// No network: a stub transport copies prepared files.
final class PackDownloadTests: XCTestCase {
    // MARK: a tiny zip writer (stored method) for hostile files

    struct ZipItem {
        var name: String
        var data: [UInt8] = []
        var flags: UInt16 = 0
        var madeBy: UInt16 = 0x031E            // unix host
        var mode: UInt32 = 0o100644
        var localName: String?
        var method: UInt16 = 0
        var declaredUncomp: UInt32?       // central and local
        var localUncomp: UInt32?          // local only
    }

    static func crc32(_ bytes: [UInt8]) -> UInt32 {
        var c: UInt32 = 0xFFFF_FFFF
        for b in bytes {
            c ^= UInt32(b)
            for _ in 0..<8 { c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB8_8320 : c >> 1 }
        }
        return ~c
    }

    static func zip(_ items: [ZipItem], comment: [UInt8] = [], prefix: [UInt8] = []) -> Data {
        var out = prefix, central = [UInt8]()
        func le16(_ v: UInt16) -> [UInt8] { [UInt8(v & 0xFF), UInt8(v >> 8)] }
        func le32(_ v: UInt32) -> [UInt8] { (0..<4).map { UInt8((v >> (8 * UInt32($0))) & 0xFF) } }
        for it in items {
            let name = Array(it.name.utf8), lname = Array((it.localName ?? it.name).utf8)
            let crc = crc32(it.data), at = UInt32(out.count)
            let unc = it.declaredUncomp ?? UInt32(it.data.count)
            out += le32(0x0403_4b50) + le16(20) + le16(it.flags) + le16(it.method) + le16(0) + le16(0x21) + le32(crc)
                + le32(UInt32(it.data.count)) + le32(it.localUncomp ?? unc) + le16(UInt16(lname.count)) + le16(0) + lname + it.data
            central += le32(0x0201_4b50) + le16(it.madeBy) + le16(20) + le16(it.flags) + le16(it.method) + le16(0) + le16(0x21) + le32(crc)
                + le32(UInt32(it.data.count)) + le32(unc) + le16(UInt16(name.count)) + le16(0) + le16(0)
                + le16(0) + le16(0) + le32(it.mode << 16) + le32(at) + name
        }
        let cdAt = UInt32(out.count)
        out += central
        out += le32(0x0605_4b50) + le16(0) + le16(0) + le16(UInt16(items.count)) + le16(UInt16(items.count))
            + le32(UInt32(central.count)) + le32(cdAt) + le16(UInt16(comment.count)) + comment
        return Data(out)
    }

    static func dir(_ n: String) -> ZipItem { ZipItem(name: n, mode: 0o040755) }
    static func file(_ n: String, _ s: String = "x") -> ZipItem { ZipItem(name: n, data: Array(s.utf8)) }

    // MARK: scaffolding

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func tempFolder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("packdl-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        temps.append(u)
        return u
    }

    func write(_ d: Data, as name: String = "a.zip") throws -> URL {
        let u = try tempFolder().appendingPathComponent(name)
        try d.write(to: u)
        return u
    }

    func inspect(_ items: [ZipItem], limits: ReelPack.Limits = .standard) throws -> (top: String?, problems: [String]) {
        PackArchive.inspect(try write(Self.zip(items)), limits: limits)
    }

    func assertRefused(_ items: [ZipItem], _ part: String, limits: ReelPack.Limits = .standard, line: UInt = #line) throws {
        let r = try inspect(items, limits: limits)
        XCTAssertNil(r.top, line: line)
        XCTAssertTrue(r.problems.joined(separator: "|").contains(part), "\(r.problems)", line: line)
    }

    func ditto(_ source: URL) throws -> URL {
        let out = try tempFolder().appendingPathComponent("pack.zip")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        p.arguments = ["-c", "-k", "--norsrc", "--noextattr", "--noacl", "--keepParent", source.path, out.path]
        try p.run(); p.waitUntilExit()
        XCTAssertEqual(p.terminationStatus, 0)
        return out
    }

    func store() throws -> PackStore { try PackStore(root: tempFolder().appendingPathComponent("Staged")) }

    func listing(_ root: URL) -> [String] {
        var out: [String] = []
        for case let p as String in FileManager.default.enumerator(atPath: root.path) ?? NSEnumerator() {
            let u = root.appendingPathComponent(p)
            out.append(p + ":" + (((try? Data(contentsOf: u)).map { SHA256.hash(data: $0).description }) ?? "dir"))
        }
        return out.sorted()
    }

    static func sha(_ file: URL) -> String { SHA256.hash(data: try! Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined() }

    func entry(for zip: URL, id: String = "plan-9", version: Int = 1, size: Int? = nil, sha: String? = nil) -> PackList.Entry {
        let n = (try? FileManager.default.attributesOfItem(atPath: zip.path)[.size] as? Int) ?? 0
        let json: [String: Any] = ["id": id, "version": version, "title": "T", "size": size ?? n, "sha256": sha ?? Self.sha(zip),
                                   "url": "file://" + zip.path]
        let data = try! JSONSerialization.data(withJSONObject: ["format": "pack-list/1", "packs": [json]])
        return try! PackList.parse(data, allowLocal: true).entries[0]
    }

    func downloadTemps() -> Set<String> {
        Set(((try? FileManager.default.contentsOfDirectory(atPath: FileManager.default.temporaryDirectory.path)) ?? [])
            .filter { $0.hasPrefix("Staged-download-") })
    }

    // MARK: inspect

    static let top = "Ethan Frome.stagedreel"

    func testGoodHandMadeZipPasses() throws {
        let r = try inspect([Self.dir(Self.top + "/"), Self.file(Self.top + "/pack.json")])
        XCTAssertEqual(r.top, Self.top); XCTAssertEqual(r.problems, [])
    }

    func testHostileNamesRefused() throws {
        try assertRefused([Self.file("../x")], ".. part")
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "/../x")], ".. part")
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "/./x")], ".. part")
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "//x")], ".. part")
        try assertRefused([Self.file("/x")], "absolute")
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "\\x")], "UTF-8")
        try assertRefused([Self.dir(Self.top + "/"), Self.file("__MACOSX/x")], "__MACOSX")
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "/a\0b")], "UTF-8")
    }

    func testSymlinkRefused() throws {
        var link = Self.file(Self.top + "/l", "target"); link.mode = 0o120777
        try assertRefused([Self.dir(Self.top + "/"), link], "link")
        var dev = Self.file(Self.top + "/d"); dev.mode = 0o060000
        try assertRefused([Self.dir(Self.top + "/"), dev], "link")
    }

    func testLocalNameMustMatchCentral() throws {
        var f = Self.file(Self.top + "/a"); f.localName = Self.top + "/b"
        try assertRefused([Self.dir(Self.top + "/"), f], "local name")
    }

    func testTopFolderRules() throws {
        try assertRefused([Self.dir("A.stagedreel/"), Self.dir("B.stagedreel/")], "more than one top")
        try assertRefused([Self.dir("Pack/"), Self.file("Pack/a")], ".stagedreel")
        try assertRefused([Self.file("loose.stagedreel")], "one folder")
    }

    func testEncryptedAndMethod() throws {
        var f = Self.file(Self.top + "/a"); f.flags = 1
        try assertRefused([Self.dir(Self.top + "/"), f], "encrypted")
        var m = Self.file(Self.top + "/a"); m.method = 12
        try assertRefused([Self.dir(Self.top + "/"), m], "compression")
    }

    func testDuplicatesIgnoringCase() throws {
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "/A"), Self.file(Self.top + "/a")], "twice")
    }

    func testLimits() throws {
        let small = ReelPack.Limits(maxPackBytes: 100, maxFiles: 3)
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "/a"), Self.file(Self.top + "/b"), Self.file(Self.top + "/c")],
                          "limit is 3", limits: small)
        try assertRefused([Self.dir(Self.top + "/"), Self.file(Self.top + "/a", String(repeating: "x", count: 200))],
                          "limit is 100", limits: small)
    }

    func testTruncatedAndJunk() throws {
        let good = Self.zip([Self.dir(Self.top + "/"), Self.file(Self.top + "/a")])
        XCTAssertNotNil(PackArchive.inspect(try write(good.prefix(good.count - 5))).problems.first)
        XCTAssertNotNil(PackArchive.inspect(try write(good.prefix(30))).problems.first)
        XCTAssertNotNil(PackArchive.inspect(try write(Data())).problems.first)
        XCTAssertNotNil(PackArchive.inspect(try write(Data(repeating: 7, count: 5000))).problems.first)
        XCTAssertNotNil(PackArchive.inspect(URL(fileURLWithPath: "/nonexistent/a.zip")).problems.first)
    }

    func testEndRecordCommentMustReachTheEnd() throws {
        var d = Self.zip([Self.dir(Self.top + "/"), Self.file(Self.top + "/a")])
        d.append(contentsOf: [1, 2, 3])
        XCTAssertNotNil(PackArchive.inspect(try write(d)).problems.first)
    }

    // MARK: real ditto round trip, and the unpacked tree

    func testDittoZipOfPlan9RoundTrips() throws {
        let zip = try ditto(ReelPackTests.plan9)
        let r = PackArchive.inspect(zip)
        XCTAssertEqual(r.problems, [])
        XCTAssertEqual(r.top, "plan-9.stagedreel")
        let out = try tempFolder().appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: false)
        try PackArchive.unpack(zip, into: out)
        let c = PackArchive.checkUnpacked(out)
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.pack?.lastPathComponent, "plan-9.stagedreel")
        XCTAssertTrue(ReelPack.check(c.pack!).ok)
    }

    func testUnpackRefusesANonEmptyFolder() throws {
        let zip = try ditto(ReelPackTests.plan9)
        let out = try tempFolder()
        try Data().write(to: out.appendingPathComponent("junk"))
        XCTAssertThrowsError(try PackArchive.unpack(zip, into: out))
    }

    func testCheckUnpackedRefusals() throws {
        let fm = FileManager.default
        // a symlink inside
        var t = try tempFolder()
        try fm.createDirectory(at: t.appendingPathComponent("A.stagedreel"), withIntermediateDirectories: true)
        try fm.createSymbolicLink(atPath: t.appendingPathComponent("A.stagedreel/l").path, withDestinationPath: "/etc/hosts")
        XCTAssertNil(PackArchive.checkUnpacked(t).pack)
        XCTAssertTrue(PackArchive.checkUnpacked(t).problems.joined().contains("link"))
        // a symlink at the top
        t = try tempFolder()
        try fm.createSymbolicLink(atPath: t.appendingPathComponent("A.stagedreel").path, withDestinationPath: "/tmp")
        XCTAssertNil(PackArchive.checkUnpacked(t).pack)
        // two top entries
        t = try tempFolder()
        try fm.createDirectory(at: t.appendingPathComponent("A.stagedreel"), withIntermediateDirectories: true)
        try fm.createDirectory(at: t.appendingPathComponent("B.stagedreel"), withIntermediateDirectories: true)
        XCTAssertTrue(PackArchive.checkUnpacked(t).problems.joined().contains("exactly one"))
        // a top that isn't .stagedreel
        t = try tempFolder()
        try fm.createDirectory(at: t.appendingPathComponent("Pack"), withIntermediateDirectories: true)
        XCTAssertTrue(PackArchive.checkUnpacked(t).problems.joined().contains(".stagedreel"))
        // empty
        XCTAssertNil(PackArchive.checkUnpacked(try tempFolder()).pack)
        // limits
        t = try tempFolder()
        try fm.createDirectory(at: t.appendingPathComponent("A.stagedreel"), withIntermediateDirectories: true)
        try Data(count: 500).write(to: t.appendingPathComponent("A.stagedreel/f"))
        XCTAssertNil(PackArchive.checkUnpacked(t, limits: ReelPack.Limits(maxPackBytes: 100)).pack)
        XCTAssertNil(PackArchive.checkUnpacked(t, limits: ReelPack.Limits(maxFiles: 0)).pack)
        XCTAssertNotNil(PackArchive.checkUnpacked(t).pack)
    }


    func testZipBombRatioRefused() throws {
        var bomb = Self.file(Self.top + "/a", "0123456789"); bomb.method = 8; bomb.declaredUncomp = 1_000_000
        try assertRefused([Self.dir(Self.top + "/"), bomb], "expands")
        var fine = Self.file(Self.top + "/a", "0123456789"); fine.method = 8; fine.declaredUncomp = 5_000
        XCTAssertEqual(try inspect([Self.dir(Self.top + "/"), fine]).problems, [])
    }

    func testLocalHeaderMustAgreeWithDirectory() throws {
        var f = Self.file(Self.top + "/a", "abc"); f.localUncomp = 99
        try assertRefused([Self.dir(Self.top + "/"), f], "disagrees")
    }

    func testDoubleEndRecordAndStrayBytes() throws {
        let good = Self.zip([Self.dir(Self.top + "/"), Self.file(Self.top + "/a")])
        var twice = good; twice.append(good.suffix(22))
        let r = PackArchive.inspect(try write(twice))
        XCTAssertNil(r.top); XCTAssertTrue(r.problems.joined().contains("more than one end record"), "\(r.problems)")
        let shifted = Self.zip([Self.dir(Self.top + "/"), Self.file(Self.top + "/a")], prefix: [1, 2, 3])
        XCTAssertNotNil(PackArchive.inspect(try write(shifted)).problems.first)
        // a gap between the directory and the end record
        var gap = Data(good.prefix(good.count - 22)); gap.append(contentsOf: [0, 0]); gap.append(good.suffix(22))
        XCTAssertNotNil(PackArchive.inspect(try write(gap)).problems.first)
    }

    // MARK: the unpack watchdog

    /// A zip (made with ditto) of a pack folder holding one big sparse file: small zip, big unpack.
    func bigZip(megabytes: Int) throws -> URL {
        let dir = try tempFolder().appendingPathComponent("Big.stagedreel", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = dir.appendingPathComponent("big.bin")
        FileManager.default.createFile(atPath: f.path, contents: nil)
        let h = try FileHandle(forWritingTo: f)
        try h.truncate(atOffset: UInt64(megabytes) * 1_000_000)
        try h.close()
        return try ditto(dir)
    }

    func emptyFolder() throws -> URL {
        let u = try tempFolder().appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: false)
        return u
    }

    func testWatchdogStopsAnUnpackThatGrowsPastTheLimit() throws {
        let zip = try bigZip(megabytes: 400)
        let out = try emptyFolder()
        XCTAssertThrowsError(try PackArchive.unpack(zip, into: out, limits: ReelPack.Limits(maxPackBytes: 50_000_000))) { e in
            guard case .archive? = e as? PackDownloadError else { return XCTFail("\(e)") }
        }
        let files = ReelPack.Limits(maxFiles: 2)
        let small = try ditto(ReelPackTests.plan9)
        XCTAssertThrowsError(try PackArchive.unpack(small, into: try emptyFolder(), limits: files)) { e in
            guard case .archive? = e as? PackDownloadError else { return XCTFail("\(e)") }
        }
    }

    func testUnpackTimeoutAndCancel() throws {
        let zip = try bigZip(megabytes: 400)
        let u = PackArchive.Unpacker(); u.timeout = 0
        XCTAssertThrowsError(try u.run(zip, into: try emptyFolder(), limits: .standard)) { e in
            XCTAssertEqual(e as? PackDownloadError, .unpack("ditto took too long"))
        }
        let c = PackArchive.Unpacker(); c.cancel()
        XCTAssertThrowsError(try c.run(zip, into: try emptyFolder(), limits: .standard)) { e in
            XCTAssertEqual(e as? PackDownloadError, .cancelled)
        }
        // cancelled while it runs: stopped either way, and ditto is gone
        let m = PackArchive.Unpacker()
        let out = try emptyFolder()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) { m.cancel() }
        XCTAssertThrowsError(try m.run(zip, into: out, limits: ReelPack.Limits(maxPackBytes: 1_000_000_000)))
    }

    func testCancellingTheInstallTaskStopsDitto() async throws {
        let zip = try bigZip(megabytes: 400)
        let stub = Stub(zip)
        let s = try store(), before = downloadTemps()
        let e = entry(for: zip, id: "big")
        let t = Task { try await PackDownload.install(e, transport: stub, store: s) }
        try await Task.sleep(nanoseconds: 100_000_000)
        t.cancel()
        do { _ = try await t.value; XCTFail("installed") } catch { XCTAssertNotNil(error as? PackDownloadError) }
        XCTAssertEqual(s.list(), [])
        XCTAssertEqual(downloadTemps(), before)
    }

    // MARK: the real transport, through a URLProtocol

    final class FakeNet: URLProtocol {
        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        private func reply(_ code: Int, _ headers: [String: String] = [:]) {
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: headers)!,
                                cacheStoragePolicy: .notAllowed)
        }
        override func startLoading() {
            let url = request.url!
            switch url.path {
            case "/redir-evil", "/redir-gh":
                let to = url.path == "/redir-evil" ? "https://evil.example.com/x" : "https://objects.githubusercontent.com/ok"
                let resp = HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: ["Location": to])!
                client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: URL(string: to)!), redirectResponse: resp)
            case "/ok", "/body":
                reply(200); client?.urlProtocol(self, didLoad: Data("hello".utf8)); client?.urlProtocolDidFinishLoading(self)
            case "/big":
                reply(200)
                for _ in 0..<5 { client?.urlProtocol(self, didLoad: Data(count: 1_000)) }
                client?.urlProtocolDidFinishLoading(self)
            case "/clen":
                reply(200, ["Content-Length": "10000"]); client?.urlProtocol(self, didLoad: Data(count: 10)); client?.urlProtocolDidFinishLoading(self)
            case "/stream":
                reply(200); client?.urlProtocol(self, didLoad: Data(count: 200_000));   // and never finishes
            default:
                reply(404); client?.urlProtocolDidFinishLoading(self)
            }
        }
        override func stopLoading() {}
    }

    func fakeTransport() -> URLSessionTransport { URLSessionTransport(allowLocal: true, protocolClasses: [FakeNet.self]) }
    func u(_ path: String, host: String = "dl.example.test") -> URL { URL(string: "https://\(host)\(path)")! }

    func testTransportFetchReturnsTheBody() async throws {
        let d = try await fakeTransport().fetch(u("/body"), maxBytes: 100)
        XCTAssertEqual(String(data: d, encoding: .utf8), "hello")
    }

    func testTransportRedirects() async throws {
        let t = fakeTransport()
        do { _ = try await t.fetch(u("/redir-evil"), maxBytes: 100); XCTFail() }
        catch { guard case .notAllowed? = error as? PackDownloadError else { return XCTFail("\(error)") } }
        let d = try await t.fetch(u("/redir-gh"), maxBytes: 100)
        XCTAssertEqual(String(data: d, encoding: .utf8), "hello")
        // a refused redirect on a download leaves no file
        let f = try tempFolder().appendingPathComponent("f.bin")
        do { try await t.download(u("/redir-evil"), to: f, maxBytes: 100) { _ in }; XCTFail() } catch {}
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.path))
    }

    func testTransportStatusAndCaps() async throws {
        let t = fakeTransport()
        do { _ = try await t.fetch(u("/nothing"), maxBytes: 100); XCTFail() }
        catch { XCTAssertEqual(error as? PackDownloadError, .status(404)) }
        let f = try tempFolder().appendingPathComponent("f.bin")
        do { try await t.download(u("/big"), to: f, maxBytes: 3_000) { _ in }; XCTFail() }
        catch { XCTAssertEqual(error as? PackDownloadError, .tooBig(limit: 3_000)) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.path))
        do { try await t.download(u("/clen"), to: f, maxBytes: 5_000) { _ in }; XCTFail() }
        catch { XCTAssertEqual(error as? PackDownloadError, .tooBig(limit: 5_000)) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.path))
        try await t.download(u("/big"), to: f, maxBytes: 5_000) { _ in }
        XCTAssertEqual(try Data(contentsOf: f).count, 5_000)
    }

    func testTransportCancelMidStream() async throws {
        let t = fakeTransport()
        let f = try tempFolder().appendingPathComponent("f.bin")
        let seen = LockedInt()
        let task = Task { try await t.download(u("/stream"), to: f, maxBytes: 5_000_000) { seen.set($0) } }
        for _ in 0..<200 where seen.value == 0 { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertGreaterThan(seen.value, 0)
        task.cancel()
        do { try await task.value; XCTFail() } catch { XCTAssertEqual(error as? PackDownloadError, .cancelled) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: f.path))
    }

    func testTransportRefusesNonGitHubHostsInRelease() async throws {
        let t = URLSessionTransport(allowLocal: false, protocolClasses: [FakeNet.self])
        do { _ = try await t.fetch(u("/body"), maxBytes: 100); XCTFail() }
        catch { guard case .notAllowed? = error as? PackDownloadError else { return XCTFail("\(error)") } }
        let d = try await t.fetch(u("/body", host: "github.com"), maxBytes: 100)
        XCTAssertEqual(d.count, 5)
    }

    func testProgressThrottle() {
        let th = PackListModel.Throttle(total: 1_000)
        XCTAssertFalse(th.shouldReport(5))
        XCTAssertTrue(th.shouldReport(10))
        XCTAssertFalse(th.shouldReport(15))
        XCTAssertTrue(th.shouldReport(25))
        XCTAssertTrue(th.shouldReport(1_000))
        let tiny = PackListModel.Throttle(total: 10)
        XCTAssertTrue(tiny.shouldReport(1))
    }

    // MARK: the whole download

    final class Stub: PackTransport, @unchecked Sendable {
        private let lock = NSLock()
        private var _calls = 0
        var calls: Int { lock.lock(); defer { lock.unlock() }; return _calls }
        let source: URL?
        var extraBytes = 0
        var delay: Double = 0
        init(_ source: URL? = nil) { self.source = source }
        func fetch(_ url: URL, maxBytes: Int) async throws -> Data {
            lock.lock(); _calls += 1; lock.unlock()
            if delay > 0 { try await Task.sleep(nanoseconds: UInt64(delay * 1e9)) }
            return (try? Data(contentsOf: source!)) ?? Data()
        }
        func download(_ url: URL, to file: URL, maxBytes: Int, progress: @escaping @Sendable (Int) -> Void) async throws {
            lock.lock(); _calls += 1; lock.unlock()
            if delay > 0 {
                do { try await Task.sleep(nanoseconds: UInt64(delay * 1e9)) } catch { throw PackDownloadError.cancelled }
            }
            var d = try Data(contentsOf: source!)
            d.append(Data(count: extraBytes))
            if d.count > maxBytes { throw PackDownloadError.tooBig(limit: maxBytes) }
            try d.write(to: file)
            progress(d.count)
        }
    }

    func installError(_ e: PackList.Entry, _ stub: Stub, _ s: PackStore, line: UInt = #line) async -> PackDownloadError? {
        do { _ = try await PackDownload.install(e, transport: stub, store: s); XCTFail("installed", line: line); return nil }
        catch { return error as? PackDownloadError }
    }

    func testGoodDownloadInstallsThenIsAlreadyInstalled() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let s = try store(), stub = Stub(zip), before = downloadTemps()
        let e = entry(for: zip)
        let progress = LockedInt()
        let r = try await PackDownload.install(e, transport: stub, store: s, progress: { progress.set($0) })
        guard case .installed(let inst) = r else { return XCTFail("\(r)") }
        XCTAssertEqual(inst.id, "plan-9")
        XCTAssertEqual(s.list().map(\.id), ["plan-9"])
        XCTAssertEqual(progress.value, e.size)
        guard case .alreadyInstalled = try await PackDownload.install(e, transport: stub, store: s) else { return XCTFail() }
        XCTAssertEqual(stub.calls, 2)
        XCTAssertEqual(downloadTemps(), before)
    }

    func testChecksumMismatch() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        var bytes = try Data(contentsOf: zip); bytes[bytes.count / 2] ^= 0xFF
        let bad = try write(bytes, as: "bad.zip")
        let s = try store(), stub = Stub(bad), before = downloadTemps(), listed = listing(s.root)
        let e = entry(for: zip, size: bytes.count)       // the list's hash is of the good file
        let err = await installError(e, stub, s)
        XCTAssertEqual(err, .checksumMismatch)
        XCTAssertEqual(listing(s.root), listed)
        XCTAssertEqual(s.list(), [])
        XCTAssertEqual(downloadTemps(), before)
        XCTAssertTrue(err!.message.contains("checksum"))
    }

    func testSizeMismatch() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let n = try Data(contentsOf: zip).count
        let s = try store(), before = downloadTemps(), listed = listing(s.root)
        let err = await installError(entry(for: zip, size: n + 10), Stub(zip), s)
        XCTAssertEqual(err, .sizeMismatch(expected: n + 10, got: n))
        XCTAssertEqual(listing(s.root), listed)
        XCTAssertEqual(downloadTemps(), before)
    }

    func testTooBig() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let stub = Stub(zip); stub.extraBytes = 100
        let s = try store(), before = downloadTemps()
        let err = await installError(entry(for: zip), stub, s)
        guard case .tooBig? = err else { return XCTFail("\(String(describing: err))") }
        XCTAssertEqual(s.list(), [])
        XCTAssertEqual(downloadTemps(), before)
    }

    func testWrongIdOrVersion() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let s = try store(), before = downloadTemps(), listed = listing(s.root)
        for e in [entry(for: zip, id: "other-pack"), entry(for: zip, version: 7)] {
            let err = await installError(e, Stub(zip), s)
            guard case .wrongPack? = err else { return XCTFail("\(String(describing: err))") }
        }
        XCTAssertEqual(listing(s.root), listed)
        XCTAssertEqual(downloadTemps(), before)
    }

    func testHostileZipRefusedBeforeUnpack() async throws {
        let bad = try write(Self.zip([Self.dir(Self.top + "/"), Self.file(Self.top + "/../evil")]))
        let s = try store(), before = downloadTemps()
        let err = await installError(entry(for: bad), Stub(bad), s)
        guard case .archive? = err else { return XCTFail("\(String(describing: err))") }
        XCTAssertEqual(downloadTemps(), before)
    }

    func testStoreRefusalIsReported() async throws {
        // a zip that is well formed but whose folder is not a pack: the store's checks refuse it
        let bad = try write(Self.zip([Self.dir(Self.top + "/"), Self.file(Self.top + "/pack.json", "{}")]))
        let s = try store(), before = downloadTemps()
        let err = await installError(entry(for: bad), Stub(bad), s)
        switch err { case .wrongPack?, .refused?: break; default: XCTFail("\(String(describing: err))") }
        XCTAssertEqual(s.list(), [])
        XCTAssertEqual(downloadTemps(), before)
    }

    func testCancelDuringDownloadCleansUp() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let stub = Stub(zip); stub.delay = 30
        let s = try store(), before = downloadTemps(), e = entry(for: zip)
        let t = Task { try await PackDownload.install(e, transport: stub, store: s) }
        try await Task.sleep(nanoseconds: 200_000_000)
        t.cancel()
        do { _ = try await t.value; XCTFail() } catch { XCTAssertEqual(error as? PackDownloadError, .cancelled) }
        XCTAssertEqual(s.list(), [])
        XCTAssertEqual(downloadTemps(), before)
    }

    // MARK: the transport on file: URLs

    func testFileTransport() async throws {
        let src = try write(Data(repeating: 1, count: 1000), as: "src.bin")
        let dst = try tempFolder().appendingPathComponent("dst.bin")
        let off = URLSessionTransport(allowLocal: false), on = URLSessionTransport(allowLocal: true)
        do { try await off.download(src, to: dst, maxBytes: 5000) { _ in }; XCTFail() }
        catch { XCTAssertEqual(error as? PackDownloadError, .notAllowed(src)) }
        do { _ = try await off.fetch(src, maxBytes: 5000); XCTFail() } catch { XCTAssertEqual(error as? PackDownloadError, .notAllowed(src)) }
        let seen = LockedInt()
        try await on.download(src, to: dst, maxBytes: 5000) { seen.set($0) }
        XCTAssertEqual(try Data(contentsOf: dst).count, 1000); XCTAssertEqual(seen.value, 1000)
        let fetched = try await on.fetch(src, maxBytes: 5000)
        XCTAssertEqual(fetched.count, 1000)
        let dst2 = try tempFolder().appendingPathComponent("dst2.bin")
        do { try await on.download(src, to: dst2, maxBytes: 999) { _ in }; XCTFail() }
        catch { XCTAssertEqual(error as? PackDownloadError, .tooBig(limit: 999)) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: dst2.path))
        do { _ = try await on.fetch(src, maxBytes: 999); XCTFail() } catch { XCTAssertEqual(error as? PackDownloadError, .tooBig(limit: 999)) }
    }

    // MARK: the model

    final class LockedInt: @unchecked Sendable {
        private let l = NSLock(); private var v = 0
        var value: Int { l.lock(); defer { l.unlock() }; return v }
        func set(_ n: Int) { l.lock(); v = n; l.unlock() }
        func bump() { l.lock(); v += 1; l.unlock() }
    }

    func listData(_ e: PackList.Entry) -> Data {
        try! JSONSerialization.data(withJSONObject: ["format": "pack-list/1", "packs": [[
            "id": e.id, "version": e.version, "title": e.title, "size": e.size, "sha256": e.sha256, "url": e.url.absoluteString]]])
    }

    @MainActor func waitFor(_ what: String, _ cond: @escaping @MainActor () -> Bool) async {
        for _ in 0..<200 {
            if cond() { return }
            try? await Task.sleep(nanoseconds: 25_000_000)
        }
        XCTFail("timed out: \(what)")
    }

    @MainActor func testModelFetchesOnlyWhenOpened() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let e = entry(for: zip)
        let listFile = try write(listData(e), as: "packs.json")
        let stub = Stub(listFile), made = LockedInt(), installed = LockedInt()
        let root = try tempFolder().appendingPathComponent("Staged")
        let m = PackListModel(listURL: URL(string: "https://example.com/packs.json")!, transport: stub, appVersion: "1.0", allowLocal: true,
                              makeStore: { made.bump(); return try PackStore(root: root) }, onInstalled: { _ in installed.bump() })
        XCTAssertEqual(stub.calls, 0); XCTAssertEqual(made.value, 0); XCTAssertEqual(m.state, .notFetched)
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.path))
        m.windowOpened()
        m.windowOpened()      // already fetching: no second fetch
        await waitFor("loaded") { m.state == .loaded }
        XCTAssertEqual(stub.calls, 1)
        XCTAssertEqual(m.entries.map(\.id), ["plan-9"])
        XCTAssertEqual(m.offers["plan-9"], .download)
        XCTAssertEqual(made.value, 1)
        m.windowClosed()
    }

    @MainActor func testModelDownloadInstalls() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let e = entry(for: zip)
        // the list stub serves the list; the download stub serves the zip. One stub per role is simplest with a router.
        let listFile = try write(listData(e), as: "packs.json")
        let router = Router(list: listFile, zip: zip)
        let installed = LockedInt()
        let root = try tempFolder().appendingPathComponent("Staged")
        let m = PackListModel(listURL: URL(string: "https://example.com/packs.json")!, transport: router, appVersion: "1.0", allowLocal: true,
                              makeStore: { try PackStore(root: root) }, onInstalled: { _ in installed.bump() })
        m.windowOpened()
        await waitFor("loaded") { m.state == .loaded }
        m.download("plan-9")
        await waitFor("installed") { installed.value == 1 }
        await waitFor("offer") { m.offers["plan-9"] == .installed(version: 1, bundled: false) }
        XCTAssertEqual(m.rows["plan-9"], .idle)
        m.download("plan-9")          // not on offer any more
        XCTAssertEqual(m.rows["plan-9"], .idle)
    }

    /// GM1 (`get-more-download-flash`): once a download has installed, the row goes from downloading to Installed
    /// without ever offering Download in between, and no second download can start while the offers are recomputed.
    @MainActor func testInstalledRowNeverOffersDownloadAgain() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let e = entry(for: zip)
        let router = Router(list: try write(listData(e), as: "packs.json"), zip: zip)
        let installed = LockedInt()
        let root = try tempFolder().appendingPathComponent("Staged")
        let m = PackListModel(listURL: URL(string: "https://example.com/packs.json")!, transport: router, appVersion: "1.0", allowLocal: true,
                              makeStore: { try PackStore(root: root) }, onInstalled: { _ in installed.bump() })
        m.windowOpened()
        await waitFor("loaded") { m.state == .loaded }
        // What the row would draw after each change: an idle row draws its offer.
        var drawn: [String] = []
        var secondTries = 0
        let watch = m.$rows.sink { rows in
            let row = rows["plan-9"] ?? .idle
            if row == .idle, case .download? = m.offers["plan-9"] { drawn.append("Download") }
            else if row == .idle, case .update? = m.offers["plan-9"] { drawn.append("Update") }
            else { drawn.append("\(row)") }
        }
        m.download("plan-9")
        drawn.removeAll()             // the "Download" before the click is right; only what follows counts
        // Keep clicking until it's installed: none of these may start a second download.
        while installed.value == 0 {
            m.download("plan-9"); secondTries += 1
            try await Task.sleep(nanoseconds: 1_000_000)
            if secondTries > 20_000 { XCTFail("never installed"); break }
        }
        await waitFor("offer") { m.offers["plan-9"] == .installed(version: 1, bundled: false) }
        watch.cancel()
        XCTAssertFalse(drawn.contains("Download") || drawn.contains("Update"),
                       "the row offered the pack again after it installed: \(drawn)")
        XCTAssertEqual(router.zipCalls, 1, "a second download started")
        XCTAssertEqual(installed.value, 1)
        XCTAssertEqual(m.rows["plan-9"], .idle)
    }

    @MainActor func testModelFailureAndBadList() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        // the list says a different checksum from the file's
        let wrong = entry(for: zip, sha: String(repeating: "0", count: 64))
        let router = Router(list: try write(listData(wrong), as: "p2.json"), zip: zip)
        let m = PackListModel(listURL: URL(string: "https://example.com/packs.json")!, transport: router, appVersion: "1.0", allowLocal: true,
                              makeStore: { try PackStore(root: try self.tempFolder().appendingPathComponent("S")) }, onInstalled: { _ in XCTFail() })
        m.windowOpened()
        await waitFor("loaded") { m.state == .loaded }
        m.download("plan-9")
        await waitFor("failed") { if case .failed? = m.rows["plan-9"] { return true }; return false }
        if case .failed(let msg)? = m.rows["plan-9"] { XCTAssertTrue(msg.contains("checksum")) }

        let junk = PackListModel(listURL: URL(string: "https://example.com/packs.json")!, transport: Router(list: try write(Data("nope".utf8)), zip: zip),
                                 appVersion: "1.0", allowLocal: true, makeStore: { try PackStore(root: try self.tempFolder()) }, onInstalled: { _ in })
        junk.windowOpened()
        await waitFor("failed list") { if case .failed = junk.state { return true }; return false }
        if case .failed(let msg) = junk.state { XCTAssertTrue(msg.hasPrefix("Staged couldn't get the list")) }
    }

    @MainActor func testWindowClosedCancelsASlowDownload() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let e = entry(for: zip)
        let router = Router(list: try write(listData(e), as: "packs.json"), zip: zip)
        router.zipDelay = 30
        let installed = LockedInt()
        let root = try tempFolder().appendingPathComponent("Staged")
        let m = PackListModel(listURL: URL(string: "https://example.com/packs.json")!, transport: router, appVersion: "1.0", allowLocal: true,
                              makeStore: { try PackStore(root: root) }, onInstalled: { _ in installed.bump() })
        let before = downloadTemps()
        m.windowOpened()
        await waitFor("loaded") { m.state == .loaded }
        m.download("plan-9")
        await waitFor("downloading") { if case .downloading? = m.rows["plan-9"] { return router.zipCalls == 1 }; return false }
        m.windowClosed()
        XCTAssertEqual(m.rows["plan-9"], .idle)
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(m.rows["plan-9"], .idle)
        XCTAssertEqual(installed.value, 0)
        XCTAssertEqual(try PackStore(root: root).list(), [])
        XCTAssertEqual(downloadTemps(), before)
    }

    @MainActor func testNewDownloadWaitsForACancelledOne() async throws {
        let zip = try ditto(ReelPackTests.plan9)
        let e = entry(for: zip)
        let router = Router(list: try write(listData(e), as: "packs.json"), zip: zip)
        router.zipDelay = 30; router.lingerOnCancel = 0.4
        let installed = LockedInt()
        let root = try tempFolder().appendingPathComponent("Staged")
        let m = PackListModel(listURL: URL(string: "https://example.com/packs.json")!, transport: router, appVersion: "1.0", allowLocal: true,
                              makeStore: { try PackStore(root: root) }, onInstalled: { _ in installed.bump() })
        m.windowOpened()
        await waitFor("loaded") { m.state == .loaded }
        m.download("plan-9")
        await waitFor("first running") { router.zipCalls == 1 }
        m.cancel("plan-9")
        XCTAssertEqual(m.rows["plan-9"], .idle)
        router.zipDelay = 0
        m.download("plan-9")
        await waitFor("installed") { installed.value == 1 }
        XCTAssertEqual(router.zipCalls, 2)
        XCTAssertEqual(router.maxActive, 1, "the second download started while the cancelled one was still stopping")
        XCTAssertEqual(m.rows["plan-9"], .idle)
    }

    /// Serves the list for `fetch` and the zip for `download`.
    final class Router: PackTransport, @unchecked Sendable {
        let list: URL, zip: URL
        var zipDelay: Double = 0
        private let l = NSLock(); private var _z = 0
        var zipCalls: Int { l.lock(); defer { l.unlock() }; return _z }
        var lingerOnCancel: Double = 0
        private(set) var maxActive = 0
        private var active = 0
        init(list: URL, zip: URL) { self.list = list; self.zip = zip }
        func fetch(_ url: URL, maxBytes: Int) async throws -> Data { try Data(contentsOf: list) }
        func download(_ url: URL, to file: URL, maxBytes: Int, progress: @escaping @Sendable (Int) -> Void) async throws {
            l.lock(); _z += 1; active += 1; maxActive = max(maxActive, active); l.unlock()
            defer { l.lock(); active -= 1; l.unlock() }
            if zipDelay > 0 {
                do { try await Task.sleep(nanoseconds: UInt64(zipDelay * 1e9)) }
                catch { try? await Task.sleep(nanoseconds: UInt64(lingerOnCancel * 1e9)); throw PackDownloadError.cancelled }
            }
            let d = try Data(contentsOf: zip)
            try d.write(to: file)
            progress(d.count)
        }
    }
}
