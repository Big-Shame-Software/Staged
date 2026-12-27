import Foundation
import CryptoKit
import Combine

// The download list's engine (P4): fetch the list, download one pack file, check it, unpack it, install it. The server
// is trusted for nothing beyond the list. A download is one zip of a `<Title>.stagedreel` folder, and it goes through,
// in order: a byte cap while streaming, the byte count, the SHA-256, `PackArchive.inspect` on the zip (reads only),
// the unpack (`ditto`, nothing else unpacks), `PackArchive.checkUnpacked` (a second look with lstat, because ditto reads
// the local headers and the central directory alone can't be trusted), the id and version against the list, and last
// `PackStore.install`, which reruns every pack check. A refusal installs nothing and leaves the store as it was.

// MARK: errors

public enum PackDownloadError: Error, Equatable {
    case notAllowed(URL)
    case status(Int)
    case tooBig(limit: Int)
    case sizeMismatch(expected: Int, got: Int)
    case checksumMismatch
    case archive([String])
    case unpack(String)
    case wrongPack(String)
    case refused([String])
    case cancelled
    case transport(String)

    /// One plain sentence for the window.
    public var message: String {
        switch self {
        case .notAllowed: return "Staged only downloads from secure web addresses it recognises, and this one wasn't allowed. Nothing was installed."
        case .status(let s): return "The server answered with an error (\(s)), so nothing was downloaded."
        case .tooBig: return "The download was bigger than the list said it would be. Nothing was installed."
        case .sizeMismatch: return "The download didn't match the list (size). Nothing was installed."
        case .checksumMismatch: return "The download didn't match the list (checksum). Nothing was installed."
        case .archive(let p): return "The download isn't a safe reel pack file\(Self.first(p)). Nothing was installed."
        case .unpack(let p): return "Staged couldn't open the download\(Self.first([p])). Nothing was installed."
        case .wrongPack(let p): return "The download isn't the pack the list named\(Self.first([p])). Nothing was installed."
        case .refused(let p): return "Staged's pack checks refused it\(Self.first(p)). Nothing was installed."
        case .cancelled: return "The download was cancelled. Nothing was installed."
        case .transport(let p): return "The download failed\(Self.first([p])). Nothing was installed."
        }
    }

    private static func first(_ p: [String]) -> String {
        guard let s = p.first(where: { !$0.isEmpty }) else { return "" }
        let one = s.unicodeScalars.map { $0.properties.generalCategory == .control ? " " : String($0) }.joined()
        return " (\(one.count > 160 ? String(one.prefix(160)) + "…" : one))"
    }
}

// MARK: transport

public protocol PackTransport: AnyObject, Sendable {
    func fetch(_ url: URL, maxBytes: Int) async throws -> Data
    /// Streams to `file`; progress(bytesSoFar); throws `.tooBig` as soon as more than `maxBytes` arrive; Task
    /// cancellation stops it, deletes the partial file and throws `.cancelled`.
    func download(_ url: URL, to file: URL, maxBytes: Int, progress: @escaping @Sendable (Int) -> Void) async throws
}

public final class URLSessionTransport: NSObject, PackTransport, @unchecked Sendable {
    private let allowLocal: Bool
    private let protocolClasses: [AnyClass]?

    public init(allowLocal: Bool) {
        self.allowLocal = allowLocal
        self.protocolClasses = nil
        super.init()
    }

    /// For tests: the session uses these URLProtocol classes instead of the network.
    init(allowLocal: Bool, protocolClasses: [AnyClass]) {
        self.allowLocal = allowLocal
        self.protocolClasses = protocolClasses
        super.init()
    }

    /// https only; github.com or a host ending .githubusercontent.com; with allowLocal the local hosts too.
    public static func allowsRedirect(to url: URL, allowLocal: Bool) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme != "file" else { return false }
        if PackList.isGitHubURL(url) { return true }
        guard allowLocal, PackList.isAllowed(url, allowLocal: true) else { return false }
        let host = (URLComponents(url: url, resolvingAgainstBaseURL: false)?.host ?? "").lowercased()
        return PackList.localHosts.contains(host)
    }

    public func fetch(_ url: URL, maxBytes: Int) async throws -> Data {
        guard PackList.isAllowed(url, allowLocal: allowLocal) else { throw PackDownloadError.notAllowed(url) }
        if url.isFileURL { return try Self.readLocal(url, maxBytes: maxBytes) }
        let job = Job(allowLocal: allowLocal, maxBytes: maxBytes, file: nil, protocolClasses: protocolClasses, progress: { _ in })
        return try await job.run(url)
    }

    public func download(_ url: URL, to file: URL, maxBytes: Int, progress: @escaping @Sendable (Int) -> Void) async throws {
        guard PackList.isAllowed(url, allowLocal: allowLocal) else { throw PackDownloadError.notAllowed(url) }
        do {
            if url.isFileURL { try Self.copyLocal(url, to: file, maxBytes: maxBytes, progress: progress); return }
            guard FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]),
                  let fh = try? FileHandle(forWritingTo: file) else { throw PackDownloadError.transport("couldn't write the file") }
            let job = Job(allowLocal: allowLocal, maxBytes: maxBytes, file: fh, protocolClasses: protocolClasses, progress: progress)
            do { _ = try await job.run(url) } catch { try? fh.close(); throw error }
            try? fh.close()
        } catch {
            try? FileManager.default.removeItem(at: file)
            if error is CancellationError { throw PackDownloadError.cancelled }
            throw error
        }
    }

    // file: URLs (allowLocal only): FileManager, with the same caps, no URLSession.
    private static func readLocal(_ url: URL, maxBytes: Int) throws -> Data {
        guard case .file(let size) = ReelPack.kind(of: url.path) else { throw PackDownloadError.transport("the file isn't there") }
        guard size <= maxBytes else { throw PackDownloadError.tooBig(limit: maxBytes) }
        guard let fh = try? FileHandle(forReadingFrom: url) else { throw PackDownloadError.transport("couldn't read the file") }
        defer { try? fh.close() }
        let data = (try? fh.read(upToCount: maxBytes + 1)) ?? Data()
        guard data.count <= maxBytes else { throw PackDownloadError.tooBig(limit: maxBytes) }
        return data
    }

    private static func copyLocal(_ url: URL, to file: URL, maxBytes: Int, progress: @Sendable (Int) -> Void) throws {
        guard case .file(let size) = ReelPack.kind(of: url.path) else { throw PackDownloadError.transport("the file isn't there") }
        guard size <= maxBytes else { throw PackDownloadError.tooBig(limit: maxBytes) }
        guard let src = try? FileHandle(forReadingFrom: url) else { throw PackDownloadError.transport("couldn't read the file") }
        defer { try? src.close() }
        guard FileManager.default.createFile(atPath: file.path, contents: nil, attributes: [.posixPermissions: 0o600]),
              let dst = try? FileHandle(forWritingTo: file) else { throw PackDownloadError.transport("couldn't write the file") }
        defer { try? dst.close() }
        var total = 0
        while true {
            if Task.isCancelled { throw PackDownloadError.cancelled }
            guard let chunk = try? src.read(upToCount: 1 << 20), !chunk.isEmpty else { break }
            total += chunk.count
            guard total <= maxBytes else { throw PackDownloadError.tooBig(limit: maxBytes) }
            do { try dst.write(contentsOf: chunk) } catch { throw PackDownloadError.transport("couldn't write the file") }
            progress(total)
        }
    }

    /// One request: its own session and delegate, and a lock-guarded state, so nothing is shared between calls.
    private final class Job: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        let allowLocal: Bool, maxBytes: Int, file: FileHandle?, protocolClasses: [AnyClass]?, progress: @Sendable (Int) -> Void
        private let lock = NSLock()
        private var failure: PackDownloadError?
        private var task: URLSessionDataTask?
        private var cancelled = false
        private var continuation: CheckedContinuation<Data, Error>?
        private var body = Data()
        private var count = 0

        init(allowLocal: Bool, maxBytes: Int, file: FileHandle?, protocolClasses: [AnyClass]?, progress: @escaping @Sendable (Int) -> Void) {
            self.allowLocal = allowLocal; self.maxBytes = maxBytes; self.file = file; self.protocolClasses = protocolClasses
            self.progress = progress
        }

        func run(_ url: URL) async throws -> Data {
            let config = URLSessionConfiguration.ephemeral
            config.httpCookieStorage = nil
            config.httpShouldSetCookies = false
            config.urlCache = nil
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            config.timeoutIntervalForRequest = 30
            config.timeoutIntervalForResource = 1800
            if let protocolClasses { config.protocolClasses = protocolClasses }
            var request = URLRequest(url: url)
            request.setValue("Staged", forHTTPHeaderField: "User-Agent")
            request.timeoutInterval = 30
            let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (c: CheckedContinuation<Data, Error>) in
                    let t = session.dataTask(with: request)
                    lock.lock()
                    continuation = c
                    task = t
                    let already = cancelled
                    lock.unlock()
                    session.finishTasksAndInvalidate()
                    if already { fail(.cancelled) }
                    t.resume()
                }
            } onCancel: {
                lock.lock(); cancelled = true; lock.unlock()
                fail(.cancelled)
            }
        }

        /// The first failure wins; the task is cancelled, and `didCompleteWithError` then ends the call.
        private func fail(_ e: PackDownloadError) {
            lock.lock()
            if failure == nil { failure = e }
            let t = task
            lock.unlock()
            t?.cancel()
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            guard let u = request.url, URLSessionTransport.allowsRedirect(to: u, allowLocal: allowLocal) else {
                fail(.notAllowed(request.url ?? response.url ?? URL(fileURLWithPath: "/")))
                completionHandler(nil)
                return
            }
            completionHandler(request)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
            guard let http = response as? HTTPURLResponse else { fail(.transport("not an HTTP answer")); completionHandler(.cancel); return }
            guard http.statusCode == 200 else { fail(.status(http.statusCode)); completionHandler(.cancel); return }
            if response.expectedContentLength > Int64(maxBytes) { fail(.tooBig(limit: maxBytes)); completionHandler(.cancel); return }
            completionHandler(.allow)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            lock.lock()
            if failure != nil { lock.unlock(); return }
            count += data.count
            let n = count
            lock.unlock()
            if n > maxBytes { fail(.tooBig(limit: maxBytes)); return }
            if let file {
                do { try file.write(contentsOf: data) } catch { fail(.transport("couldn't write the file")); return }
            } else {
                lock.lock(); body.append(data); lock.unlock()
            }
            progress(n)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            lock.lock()
            let c = continuation
            continuation = nil
            let f = failure
            let data = body
            lock.unlock()
            guard let c else { return }
            if let f { c.resume(throwing: f) }
            else if let error { c.resume(throwing: PackDownloadError.transport((error as NSError).localizedDescription)) }
            else { c.resume(returning: data) }
        }
    }
}

// MARK: the archive

public enum PackArchive {
    static let maxCentralBytes = 16_000_000

    // Little-endian readers over bytes.
    private static func u16(_ b: [UInt8], _ i: Int) -> Int { Int(b[i]) | Int(b[i + 1]) << 8 }
    private static func u32(_ b: [UInt8], _ i: Int) -> UInt64 {
        UInt64(b[i]) | UInt64(b[i + 1]) << 8 | UInt64(b[i + 2]) << 16 | UInt64(b[i + 3]) << 24
    }

    /// The zip's end-of-central-directory, every central header, and each entry's local header. Reads only.
    public static func inspect(_ zip: URL, limits: ReelPack.Limits = .standard) -> (top: String?, problems: [String]) {
        func refuse(_ s: String) -> (top: String?, problems: [String]) { (nil, [s]) }
        guard case .file(let fileSize) = ReelPack.kind(of: zip.path), let fh = try? FileHandle(forReadingFrom: zip) else {
            return refuse("the download isn't a readable file")
        }
        defer { try? fh.close() }
        let size = UInt64(fileSize)
        func read(_ at: UInt64, _ n: Int) -> [UInt8]? {
            guard n >= 0, at + UInt64(n) <= size else { return nil }
            do { try fh.seek(toOffset: at); guard let d = try fh.read(upToCount: n), d.count == n else { return nil }; return [UInt8](d) }
            catch { return nil }
        }

        // The end record: the last signature whose comment length runs exactly to the end of the file.
        let tailLen = Int(min(size, 65_557))
        guard tailLen >= 22, let tail = read(size - UInt64(tailLen), tailLen) else { return refuse("the download isn't a zip file") }
        var eocd: Int?
        var i = tailLen - 22
        while i >= 0 {
            if tail[i] == 0x50, tail[i + 1] == 0x4b, tail[i + 2] == 5, tail[i + 3] == 6, i + 22 + u16(tail, i + 20) == tailLen { eocd = i; break }
            i -= 1
        }
        guard let e = eocd else { return refuse("the download isn't a zip file (no end record)") }
        var signatures = 0
        for k in 0...(tailLen - 4) where tail[k] == 0x50 && tail[k + 1] == 0x4b && tail[k + 2] == 5 && tail[k + 3] == 6 { signatures += 1 }
        if signatures > 1 { return refuse("the zip file has more than one end record") }
        let eocdAt = size - UInt64(tailLen) + UInt64(e)
        if e >= 20, tail[e - 20] == 0x50, tail[e - 19] == 0x4b, tail[e - 18] == 6, tail[e - 17] == 7 { return refuse("zip64 files aren't accepted") }
        let diskNo = u16(tail, e + 4), cdDisk = u16(tail, e + 6), onDisk = u16(tail, e + 8), total = u16(tail, e + 10)
        let cdSize = u32(tail, e + 12), cdOffset = u32(tail, e + 16)
        guard diskNo == 0, cdDisk == 0, onDisk == total else { return refuse("multi-disk zip files aren't accepted") }
        if diskNo == 0xFFFF || cdDisk == 0xFFFF || total == 0xFFFF || onDisk == 0xFFFF || cdSize == 0xFFFF_FFFF || cdOffset == 0xFFFF_FFFF {
            return refuse("zip64 files aren't accepted")
        }
        guard total > 0 else { return refuse("the zip file is empty") }
        guard total <= limits.maxFiles else { return refuse("the zip file has \(total) entries; the limit is \(limits.maxFiles)") }
        guard cdOffset + cdSize == eocdAt, cdSize <= UInt64(maxCentralBytes) else { return refuse("the zip file's directory is outside the file") }
        guard let cd = read(cdOffset, Int(cdSize)) else { return refuse("the zip file is cut short") }

        var problems: [String] = []
        func add(_ s: String) { if problems.count < HouseReel.maxProblems, !problems.contains(s) { problems.append(s) } }

        struct Item { var name: [UInt8]; var local: UInt64; var comp: UInt64; var uncomp: UInt64; var crc: UInt64 }
        var items: [Item] = []
        var topName: String?
        var seen = Set<String>()
        var sumBytes: UInt64 = 0
        var p = 0
        for _ in 0..<total {
            guard p + 46 <= cd.count, u32(cd, p) == 0x0201_4b50 else { add("a directory entry is damaged"); return (nil, problems) }
            let madeBy = u16(cd, p + 4), flags = u16(cd, p + 8), method = u16(cd, p + 10)
            let crc = u32(cd, p + 16), comp = u32(cd, p + 20), uncomp = u32(cd, p + 24)
            let nameLen = u16(cd, p + 28), extraLen = u16(cd, p + 30), commentLen = u16(cd, p + 32)
            let startDisk = u16(cd, p + 34), external = u32(cd, p + 38), local = u32(cd, p + 42)
            guard p + 46 + nameLen + extraLen + commentLen <= cd.count else { add("a directory entry is damaged"); return (nil, problems) }
            let nameBytes = Array(cd[(p + 46)..<(p + 46 + nameLen)])
            p += 46 + nameLen + extraLen + commentLen

            if comp == 0xFFFF_FFFF || uncomp == 0xFFFF_FFFF || local == 0xFFFF_FFFF || startDisk == 0xFFFF { add("zip64 files aren't accepted"); continue }
            if startDisk != 0 { add("multi-disk zip files aren't accepted"); continue }
            if flags & 0x0001 != 0 || flags & 0x0040 != 0 { add("an encrypted entry"); continue }
            if method != 0 && method != 8 { add("an entry uses a compression method that isn't accepted"); continue }
            if method == 0 && comp != uncomp { add("a stored entry has two different sizes"); continue }
            if uncomp > 250 * comp + 65_536 { add("an entry expands far more than a zip normally does"); continue }

            // the name
            guard !nameBytes.isEmpty, !nameBytes.contains(0), !nameBytes.contains(0x5C),
                  !nameBytes.contains(where: { $0 < 0x20 || $0 == 0x7F }), let name = String(bytes: nameBytes, encoding: .utf8) else {
                add("an entry has a name that isn't plain UTF-8 text"); continue
            }
            if name.hasPrefix("/") { add("an entry has an absolute path"); continue }
            if name.hasPrefix("__MACOSX") { add("the zip holds __MACOSX resource entries"); continue }
            let isDirName = name.hasSuffix("/")
            let comps = (isDirName ? String(name.dropLast()) : name).split(separator: "/", omittingEmptySubsequences: false)
            if comps.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) { add("an entry's path has an empty, . or .. part"); continue }

            // the kind
            let host = madeBy >> 8
            if host == 3 {
                let type = (external >> 16) & 0o170000
                if type != 0o100000 && type != 0o040000 { add("an entry is a link or another kind that isn't a file or folder"); continue }
                if (type == 0o040000) != isDirName { add("an entry's kind and name disagree"); continue }
            }
            if comps.count == 1, !isDirName { add("the zip's top level must be one folder"); continue }

            // one top folder
            let top = String(comps[0])
            if let t = topName, t != top { add("the zip has more than one top folder"); continue }
            if topName == nil {
                guard top.hasSuffix(".stagedreel"), top.count > ".stagedreel".count else { add("the top folder's name must end .stagedreel"); continue }
                topName = top
            }

            let key = String(name.dropLast(isDirName ? 1 : 0)).precomposedStringWithCanonicalMapping.lowercased()
            if !seen.insert(key).inserted { add("the zip lists the same name twice"); continue }

            sumBytes += uncomp
            items.append(Item(name: nameBytes, local: local, comp: comp, uncomp: uncomp, crc: crc))
        }
        if p != cd.count { add("the zip's directory has extra bytes") }
        if sumBytes > UInt64(limits.maxPackBytes) { add("the pack unpacks to \(sumBytes) bytes; the limit is \(limits.maxPackBytes)") }
        guard problems.isEmpty else { return (nil, problems) }

        // each local header: same name, no encryption, and the entries don't overlap
        var spans: [(UInt64, UInt64)] = []
        for it in items {
            guard let h = read(it.local, 30), u32(h, 0) == 0x0403_4b50 else { add("an entry's local header is damaged"); break }
            let flags = u16(h, 6), nLen = u16(h, 26), xLen = u16(h, 28)
            if flags & 0x0041 != 0 { add("an encrypted entry"); break }
            if flags & 0x0008 == 0, u32(h, 14) != it.crc || u32(h, 18) != it.comp || u32(h, 22) != it.uncomp {
                add("an entry's local header disagrees with its directory entry"); break
            }
            guard nLen == it.name.count, let n = read(it.local + 30, nLen), n == it.name else {
                add("an entry's local name differs from its directory name"); break
            }
            let end = it.local + 30 + UInt64(nLen) + UInt64(xLen) + it.comp
            guard end <= cdOffset else { add("an entry runs past the directory"); break }
            spans.append((it.local, end))
        }
        if problems.isEmpty {
            spans.sort { $0.0 < $1.0 }
            if spans.first?.0 != 0 { add("the zip has bytes before its first entry") }
            for k in 1..<max(spans.count, 1) where spans[k].0 < spans[k - 1].1 { add("entries overlap each other"); break }
        }
        guard problems.isEmpty, let top = topName else { return (nil, problems.isEmpty ? ["the zip has no folder"] : problems) }
        return (top, [])
    }

    /// Unpacks with ditto into an empty folder. Nothing else unpacks. While ditto runs, the folder is measured about
    /// every 0.1 s with an lstat walk; ditto is stopped, and `.archive` thrown, once it holds more than the limits
    /// allow. It is also stopped after 120 s, or when the calling task is cancelled.
    public static func unpack(_ zip: URL, into emptyFolder: URL, limits: ReelPack.Limits = .standard) throws {
        try Unpacker().run(zip, into: emptyFolder, limits: limits)
    }

    /// One ditto run. `cancel()` may be called from any thread (it stops the process).
    final class Unpacker: @unchecked Sendable {
        private let lock = NSLock()
        private var process: Process?
        private var cancelled = false
        private var errText = Data()
        var timeout: TimeInterval = 120

        func cancel() {
            lock.lock(); cancelled = true; let p = process; lock.unlock()
            if let p, p.isRunning { p.terminate() }
        }

        private var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return cancelled || Task.isCancelled }

        func run(_ zip: URL, into emptyFolder: URL, limits: ReelPack.Limits) throws {
            guard case .folder = ReelPack.kind(of: emptyFolder.path),
                  ((try? FileManager.default.contentsOfDirectory(atPath: emptyFolder.path)) ?? ["x"]).isEmpty else {
                throw PackDownloadError.unpack("the folder to unpack into isn't empty")
            }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            p.arguments = ["-x", "-k", "--norsrc", "--noextattr", "--noacl", "--noqtn", zip.path, emptyFolder.path]
            p.environment = [:]
            let err = Pipe()
            p.standardError = err
            p.standardOutput = FileHandle.nullDevice
            p.standardInput = FileHandle.nullDevice
            err.fileHandleForReading.readabilityHandler = { [weak self] h in
                let d = h.availableData
                if d.isEmpty { h.readabilityHandler = nil; return }   // the end of the stream
                guard let self else { return }
                self.lock.lock()
                if self.errText.count < 4_000 { self.errText.append(d.prefix(4_000 - self.errText.count)) }
                self.lock.unlock()
            }
            defer { err.fileHandleForReading.readabilityHandler = nil }

            lock.lock()
            if cancelled { lock.unlock(); throw PackDownloadError.cancelled }
            do { try p.run() } catch { lock.unlock(); throw PackDownloadError.unpack("ditto wouldn't start") }
            process = p
            lock.unlock()

            let deadline = Date().addingTimeInterval(timeout)
            var over: String?
            var stoppedBy: PackDownloadError?
            while p.isRunning {
                if isCancelled { stoppedBy = .cancelled; break }
                if Date() > deadline { stoppedBy = .unpack("ditto took too long"); break }
                if let o = measure(emptyFolder, limits) { over = o; break }
                Thread.sleep(forTimeInterval: 0.1)
            }
            if over != nil || stoppedBy != nil {
                if p.isRunning { p.terminate() }
                let end = Date().addingTimeInterval(2)
                while p.isRunning, Date() < end { Thread.sleep(forTimeInterval: 0.02) }
                if p.isRunning { kill(p.processIdentifier, SIGKILL) }
            }
            p.waitUntilExit()
            if let over { throw PackDownloadError.archive([over]) }
            if let stoppedBy { throw stoppedBy }
            if p.terminationStatus == 0, let o = measure(emptyFolder, limits) { throw PackDownloadError.archive([o]) }   // finished between two looks
            lock.lock(); let text = String(data: errText, encoding: .utf8) ?? ""; lock.unlock()
            guard p.terminationStatus == 0 else {
                throw PackDownloadError.unpack(text.isEmpty ? "ditto stopped with status \(p.terminationStatus)" : text)
            }
        }

        /// A problem if the folder already holds more than the limits allow. lstat only, nothing is followed.
        private func measure(_ root: URL, _ limits: ReelPack.Limits) -> String? {
            let fm = FileManager.default
            var entries = 0, bytes = 0
            var stack: [(String, Int)] = [(root.path, 0)]
            while let (dir, depth) = stack.popLast() {
                if depth > 40 { return "the zip unpacks to folders that go too deep" }
                for n in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] {
                    entries += 1
                    if entries > limits.maxFiles { return "the zip unpacks to more than \(limits.maxFiles) files and folders" }
                    switch ReelPack.kind(of: dir + "/" + n) {
                    case .file(let sz):
                        bytes += sz
                        if bytes > limits.maxPackBytes { return "the zip unpacks to more than \(limits.maxPackBytes) bytes" }
                    case .folder: stack.append((dir + "/" + n, depth + 1))
                    default: break
                    }
                }
            }
            return nil
        }
    }

    /// An lstat walk of the unpacked folder: one entry at its top, a folder named `<x>.stagedreel`; folders and plain
    /// files only; every path inside; entries and bytes within the limits.
    public static func checkUnpacked(_ folder: URL, limits: ReelPack.Limits = .standard) -> (pack: URL?, problems: [String]) {
        let fm = FileManager.default
        guard case .folder = ReelPack.kind(of: folder.path), let top = try? fm.contentsOfDirectory(atPath: folder.path) else {
            return (nil, ["the unpacked folder isn't there"])
        }
        guard top.count == 1, let name = top.first else { return (nil, ["the download must unpack to exactly one folder (found \(top.count) items)"]) }
        guard name.hasSuffix(".stagedreel"), name.count > ".stagedreel".count else { return (nil, ["the unpacked folder's name must end .stagedreel"]) }
        let pack = folder.appendingPathComponent(name, isDirectory: true)
        guard case .folder = ReelPack.kind(of: pack.path) else { return (nil, ["the unpacked top item isn't a folder"]) }

        var problems: [String] = []
        var entries = 0
        var bytes = 0
        var stack: [(String, Int)] = [(pack.path, 0)]
        walk: while let (dir, depth) = stack.popLast() {
            guard depth < 40 else { problems.append("the pack's folders go too deep"); break }
            guard let names = try? fm.contentsOfDirectory(atPath: dir) else { problems.append("a folder can't be read"); break }
            for n in names {
                entries += 1
                if entries > limits.maxFiles { problems.append("the pack has more than \(limits.maxFiles) files and folders"); break walk }
                guard !n.isEmpty, !n.contains("\0"), !n.contains("/") else { problems.append("an item has a bad name"); break walk }
                let path = dir + "/" + n
                switch ReelPack.kind(of: path) {
                case .file(let s):
                    bytes += s
                    if bytes > limits.maxPackBytes { problems.append("the pack is bigger than \(limits.maxPackBytes) bytes"); break walk }
                case .folder: stack.append((path, depth + 1))
                case .link: problems.append("the unpacked pack holds a link"); break walk
                case .other: problems.append("the unpacked pack holds something that isn't a file or folder"); break walk
                case .missing: problems.append("an item vanished while it was checked"); break walk
                }
            }
        }
        return problems.isEmpty ? (pack, []) : (nil, problems)
    }
}

// MARK: one download

public enum PackDownload {
    public static func install(_ entry: PackList.Entry, transport: PackTransport, store: PackStore,
                               limits: ReelPack.Limits = .standard,
                               progress: @escaping @Sendable (Int) -> Void = { _ in }) async throws -> PackStore.InstallResult {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("Staged-download-\(UUID().uuidString)", isDirectory: true)
        do { try fm.createDirectory(at: work, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]) }
        catch { throw PackDownloadError.transport("couldn't make a temporary folder") }
        defer { try? fm.removeItem(at: work) }
        do {
            return try await run(entry, transport, store, limits, progress, work)
        } catch let e as PackDownloadError {
            throw e
        } catch is CancellationError {
            throw PackDownloadError.cancelled
        } catch {
            throw PackDownloadError.transport((error as NSError).localizedDescription)
        }
    }

    private static func run(_ entry: PackList.Entry, _ transport: PackTransport, _ store: PackStore, _ limits: ReelPack.Limits,
                            _ progress: @escaping @Sendable (Int) -> Void, _ work: URL) async throws -> PackStore.InstallResult {
        let cap = min(entry.size, limits.maxPackBytes)
        guard entry.size <= limits.maxPackBytes else { throw PackDownloadError.tooBig(limit: limits.maxPackBytes) }
        let zip = work.appendingPathComponent("pack.zip")

        // 1 and 2: the cap while streaming, then the byte count
        try await transport.download(entry.url, to: zip, maxBytes: cap, progress: progress)
        try Task.checkCancellation()
        guard case .file(let got) = ReelPack.kind(of: zip.path) else { throw PackDownloadError.transport("the download didn't arrive") }
        if got > cap { throw PackDownloadError.tooBig(limit: cap) }
        if got != entry.size { throw PackDownloadError.sizeMismatch(expected: entry.size, got: got) }

        // 3: the SHA-256, streamed
        guard let digest = sha256(of: zip), digest == entry.sha256 else { throw PackDownloadError.checksumMismatch }
        try Task.checkCancellation()

        // 4: the zip's own structure, before anything is unpacked
        let inspected = PackArchive.inspect(zip, limits: limits)
        guard inspected.problems.isEmpty, inspected.top != nil else { throw PackDownloadError.archive(inspected.problems) }

        // 5 and 6: unpack into a new empty folder, then look at what was really written
        let unpacked = work.appendingPathComponent("unpacked", isDirectory: true)
        try fm().createDirectory(at: unpacked, withIntermediateDirectories: false)
        let unpacker = PackArchive.Unpacker()
        try await withTaskCancellationHandler {
            try await Task.detached { try unpacker.run(zip, into: unpacked, limits: limits) }.value
        } onCancel: { unpacker.cancel() }
        try Task.checkCancellation()
        let checked = PackArchive.checkUnpacked(unpacked, limits: limits)
        guard checked.problems.isEmpty, let pack = checked.pack else { throw PackDownloadError.archive(checked.problems) }

        // 7: it must be the pack the list named
        guard let info = ReelPack.readInfo(pack) else { throw PackDownloadError.wrongPack("the pack has no readable pack.json") }
        guard info.id == entry.id else { throw PackDownloadError.wrongPack("it is \"\(info.id)\", not \"\(entry.id)\"") }
        guard info.version == entry.version else { throw PackDownloadError.wrongPack("it is version \(info.version), not \(entry.version)") }
        try Task.checkCancellation()

        // 8: the store reruns every pack check
        do { return try await Task.detached { try store.install(pack) }.value }
        catch let r as PackStore.Refused { throw PackDownloadError.refused(r.problems) }
    }

    private static func fm() -> FileManager { .default }

    static func sha256(of file: URL) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? fh.close() }
        var h = SHA256()
        while true {
            let chunk: Data?
            do { chunk = try fh.read(upToCount: 1 << 20) } catch { return nil }
            guard let chunk, !chunk.isEmpty else { break }   // nil or empty is the end of the file
            h.update(data: chunk)
        }
        return h.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: the model behind the window

@MainActor public final class PackListModel: ObservableObject {
    public enum ListState: Equatable { case notFetched, fetching, loaded, failed(String) }
    public enum RowState: Equatable { case idle, downloading(received: Int, total: Int), installing, failed(String) }

    @Published public private(set) var state: ListState = .notFetched
    @Published public private(set) var entries: [PackList.Entry] = []
    @Published public private(set) var offers: [String: PackOffer] = [:]
    @Published public private(set) var rows: [String: RowState] = [:]

    private let listURL: URL
    private let transport: PackTransport
    private let appVersion: String
    private let allowLocal: Bool
    private let makeStore: @Sendable () throws -> PackStore
    private let onInstalled: (PackStore.InstallResult) -> Void
    private var listTask: Task<Void, Never>?
    private var listToken = UUID()
    private var downloads: [String: (token: UUID, task: Task<Void, Never>)] = [:]
    /// Cancelled downloads that haven't finished stopping; a new download of the same pack waits for them.
    private var stopping: [String: (token: UUID, task: Task<Void, Never>)] = [:]

    /// Touches neither the network nor the disk.
    public init(listURL: URL, transport: PackTransport, appVersion: String, allowLocal: Bool,
                makeStore: @escaping @Sendable () throws -> PackStore,
                onInstalled: @escaping (PackStore.InstallResult) -> Void) {
        self.listURL = listURL; self.transport = transport; self.appVersion = appVersion; self.allowLocal = allowLocal
        self.makeStore = makeStore; self.onInstalled = onInstalled
    }

    public func windowOpened() {
        guard state != .fetching else { return }
        fetchList()
    }

    public func refresh() { fetchList() }

    private func fetchList() {
        listTask?.cancel()
        let token = UUID()
        listToken = token
        state = .fetching
        let (transport, url, allowLocal) = (self.transport, listURL, self.allowLocal)
        listTask = Task { [weak self] in
            var failure: String?
            var list: PackList?
            do {
                let data = try await transport.fetch(url, maxBytes: PackList.maxBytes)
                list = try PackList.parse(data, allowLocal: allowLocal)
            } catch let e as PackList.Refused {
                failure = "the list isn't valid (\(e.problems.first ?? "unknown problem"))"
            } catch let e as PackDownloadError {
                failure = e.listMessage
            } catch {
                failure = "something went wrong"
            }
            if Task.isCancelled { return }
            guard let self, self.listToken == token else { return }
            if let list {
                self.entries = list.entries
                await self.recomputeOffers()
                guard self.listToken == token, !Task.isCancelled else { return }
                if self.state == .fetching { self.state = .loaded }
            } else {
                self.entries = []
                self.offers = [:]
                self.state = .failed("Staged couldn't get the list: \(failure ?? "something went wrong").")
            }
        }
    }

    private func recomputeOffers() async {
        let make = makeStore
        let have: [PackStore.Entry]?
        do { have = try await Task.detached { try make().list() }.value } catch { have = nil }
        guard let have else {
            state = .failed("Staged couldn't get the list: it couldn't read the packs already installed.")
            return
        }
        var o: [String: PackOffer] = [:]
        for e in entries { o[e.id] = PackOffer.of(e, have: have, appVersion: appVersion) }
        offers = o
    }

    public func download(_ id: String) {
        guard downloads[id] == nil, let entry = entries.first(where: { $0.id == id }) else { return }
        switch offers[id] {
        case .download?, .update?: break
        default: return
        }
        let token = UUID()
        rows[id] = .downloading(received: 0, total: entry.size)
        let (transport, make) = (self.transport, makeStore)
        let throttle = Throttle(total: entry.size)
        let progress: @Sendable (Int) -> Void = { [weak self] n in
            guard throttle.shouldReport(n) else { return }
            Task { @MainActor in self?.progressed(id, token, n, entry.size) }
        }
        let previous = stopping[id]?.task
        let task = Task { [weak self] in
            if let previous { await previous.value }
            var result: PackStore.InstallResult?
            var failure: PackDownloadError?
            do {
                try Task.checkCancellation()
                result = try await Self.run(entry, transport, make, progress)
            } catch let e as PackDownloadError { failure = e }
            catch is CancellationError { failure = .cancelled }
            catch { failure = .transport((error as NSError).localizedDescription) }
            guard let self else { return }
            if let result {
                // Stays "Checking…", and stays the running download, until the offers know it's installed (GM1):
                // an idle row with the old offer would show Download again and let a second download start.
                if self.downloads[id]?.token == token { self.rows[id] = .installing }
                await self.recomputeOffers()
                if self.downloads[id]?.token == token { self.downloads[id] = nil; self.rows[id] = .idle }
                self.onInstalled(result)
            } else if self.downloads[id]?.token == token {
                self.downloads[id] = nil
                if let failure, failure != .cancelled { self.rows[id] = .failed(failure.message) } else { self.rows[id] = .idle }
            }
            if self.stopping[id]?.token == token { self.stopping[id] = nil }
        }
        downloads[id] = (token, task)
    }

    /// Lets progress through only when it has advanced by 1% of the total, or has reached it.
    final class Throttle: @unchecked Sendable {
        private let lock = NSLock()
        private let total: Int
        private var last = 0
        init(total: Int) { self.total = total }
        func shouldReport(_ n: Int) -> Bool {
            lock.lock(); defer { lock.unlock() }
            guard n >= total || n - last >= max(total / 100, 1) else { return false }
            last = n
            return true
        }
    }

    private func progressed(_ id: String, _ token: UUID, _ n: Int, _ total: Int) {
        guard downloads[id]?.token == token, case .downloading(let have, _)? = rows[id] else { return }
        rows[id] = n >= total ? .installing : .downloading(received: max(have, n), total: total)
    }

    nonisolated private static func run(_ entry: PackList.Entry, _ transport: PackTransport, _ make: @Sendable () throws -> PackStore,
                                        _ progress: @escaping @Sendable (Int) -> Void) async throws -> PackStore.InstallResult {
        let store: PackStore
        do { store = try make() } catch { throw PackDownloadError.transport("couldn't open the pack store") }
        return try await PackDownload.install(entry, transport: transport, store: store, progress: progress)
    }

    public func cancel(_ id: String) {
        guard let d = downloads[id] else { return }
        d.task.cancel()
        stopping[id] = d
        downloads[id] = nil
        rows[id] = .idle
    }

    public func windowClosed() {
        listTask?.cancel()
        listTask = nil
        listToken = UUID()
        if state == .fetching { state = .notFetched }
        for id in Array(downloads.keys) { cancel(id) }
    }
}

private extension PackDownloadError {
    /// A short phrase for "Staged couldn't get the list: …".
    var listMessage: String {
        switch self {
        case .notAllowed: return "the address isn't allowed"
        case .status(404): return "there's no list there yet"
        case .status(let s): return "the server answered \(s)"
        case .tooBig: return "the list is too big"
        case .cancelled: return "it was cancelled"
        case .transport(let s): return s
        default: return "something went wrong"
        }
    }
}
