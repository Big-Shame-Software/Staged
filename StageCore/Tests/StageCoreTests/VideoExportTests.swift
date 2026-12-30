import AVFoundation
import CoreGraphics
import CoreVideo
import XCTest
@_spi(StagedDebug) @testable import StageCore

/// Export Video (VX1a, D-0077). The files are read back with AVFoundation, not with the exporter's code: their tracks,
/// frame count, length and size, and decoded frames against StageRender's stills.
final class VideoExportTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let plan9 = root.appendingPathComponent("Resources/Packs/Plan 9 from Outer Space.stagedreel")
    static let houseReels = root.appendingPathComponent("Tests/house/reels")
    static let coast = houseReels.appendingPathComponent("sl1-coast.reel")
    static let packs = root.appendingPathComponent("Resources/Packs")

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func temp(_ name: String) -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("videoexport-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        temps.append(d)
        return d.appendingPathComponent(name)
    }

    func options(_ size: VideoExport.Size = .hd720, from: Double = 0, limit: Double? = nil, workers: Int = 3, sound: Bool = true) -> VideoExport.Options {
        var o = VideoExport.Options()
        o.size = size; o.from = from; o.limit = limit; o.workers = workers; o.sound = sound
        return o
    }

    func left(_ out: URL) throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: out.deletingLastPathComponent().path) }

    // MARK: the picture's place

    /// The house frame fits the height at its own shape, as HouseReel.image rounds it, with black bars at the sides.
    func testTheFrameFitsTheHeight() {
        let house = CGSize(width: 1280, height: 776)
        XCTAssertTrue(VideoExport.fit(frame: house, width: 1920, height: 1080) == (1781, 1080))
        XCTAssertTrue(VideoExport.fit(frame: house, width: 1280, height: 720) == (1188, 720))
        // a frame wider than the video fits the width instead: never cropped, never stretched
        XCTAssertTrue(VideoExport.fit(frame: CGSize(width: 3000, height: 1000), width: 1920, height: 1080) == (1920, 640))
        // the picture HouseReel draws at the fitted width is exactly the fitted height
        for (w, h) in [(1781, 1080), (1188, 720)] {
            XCTAssertEqual(Int((CGFloat(w) * house.height / house.width).rounded()), h)
        }
    }

    func testFrameCount() {
        XCTAssertEqual(VideoExport.frameCount(seconds: 2, fps: 30), 60)
        XCTAssertEqual(VideoExport.frameCount(seconds: 77.7, fps: 30), 2331)
        XCTAssertEqual(VideoExport.frameCount(seconds: 13.51, fps: 30), 406)
        XCTAssertEqual(VideoExport.frameCount(seconds: 0, fps: 30), 0)
    }

    // MARK: the file

    /// A reel's whole length: every frame that starts inside it, at 30 fps, one H.264 track at the size asked, no sound
    /// when it is turned off, the index at the front of the file.
    func testFrameCountAndLengthOfAWholeReel() async throws {
        let reel = try HouseReel(path: Self.coast.path)
        let total = (0..<reel.sceneCount).reduce(0.0) { $0 + max(1, reel.duration(scene: $1)) }
        let out = temp("coast.mp4")
        let s = try VideoExport.write(try VideoExport.source(Self.coast), to: out, options: options(sound: false))
        let n = VideoExport.frameCount(seconds: total, fps: 30)
        XCTAssertEqual(s.frames, n)
        XCTAssertEqual(s.seconds, Double(n) / 30, accuracy: 1e-9)
        XCTAssertEqual(try left(out), ["coast.mp4"], "only the finished file, no part left")
        let f = try await Self.read(out)
        XCTAssertEqual(f.frames, n, "frames in the file")
        XCTAssertEqual(f.duration, Double(n) / 30, accuracy: 0.001)
        XCTAssertEqual(f.size, CGSize(width: 1280, height: 720))
        XCTAssertEqual(f.fps, 30, accuracy: 0.01)
        XCTAssertEqual(f.codec, "avc1")
        XCTAssertEqual(f.audioTracks, 0, "silent: no audio track at all")
        XCTAssertFalse(s.sound)
        XCTAssertTrue(try Self.indexAtFront(out), "the moov box before the media data")
    }

    // MARK: the sound (VX1b)

    /// Sound is on by default: one AAC track, 48 kHz stereo, as long as the video within one frame, decoding to the end,
    /// and at the soundscape's level (the AAC encoder doesn't move it more than a decibel).
    func testTheSoundIsAsLongAsTheVideo() async throws {
        XCTAssertTrue(VideoExport.Options().sound, "on by default")
        let out = temp("sound.mp4")
        let src = try VideoExport.source(Self.packs.appendingPathComponent("Street Scene.stagedreel"), length: "trailer")
        let s = try VideoExport.write(src, to: out, options: options(from: 10, limit: 7.3))
        XCTAssertTrue(s.sound)
        XCTAssertEqual(s.frames, 219)
        XCTAssertEqual(s.soundSeconds, Double(s.frames) / 30, accuracy: 1e-9, "the sound made: exactly the video's length")
        XCTAssertTrue(try Self.indexAtFront(out))
        let f = try await Self.read(out)
        XCTAssertEqual(f.frames, 219)
        let asset = AVURLAsset(url: out)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertEqual(audio.count, 1)
        let track = try XCTUnwrap(audio.first)
        let descriptions = try await track.load(.formatDescriptions)
        let d = try XCTUnwrap(descriptions.first)
        let asbd = try XCTUnwrap(CMAudioFormatDescriptionGetStreamBasicDescription(d)?.pointee)
        XCTAssertEqual(asbd.mFormatID, kAudioFormatMPEG4AAC)
        XCTAssertEqual(asbd.mSampleRate, 48_000)
        XCTAssertEqual(asbd.mChannelsPerFrame, 2)
        let videoSeconds = try await asset.loadTracks(withMediaType: .video).first!.load(.timeRange).duration.seconds
        let audioSeconds = try await track.load(.timeRange).duration.seconds
        XCTAssertEqual(audioSeconds, videoSeconds, accuracy: 1.0 / 30, "the tracks' lengths")
        // decoded to the end: the samples come to the video's length within one frame
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false,
        ])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var samples = 0, sumSq = 0.0
        while let b = output.copyNextSampleBuffer() {
            let n = CMSampleBufferGetNumSamples(b)
            samples += n
            if let block = CMSampleBufferGetDataBuffer(b) {
                var length = 0, ptr: UnsafeMutablePointer<CChar>?
                CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &ptr)
                if let ptr, length == n * 8 {
                    ptr.withMemoryRebound(to: Float.self, capacity: 2 * n) { p in for k in 0..<(2 * n) { sumSq += Double(p[k] * p[k]) } }
                }
            }
        }
        XCTAssertEqual(reader.status, .completed, "the sound decodes to the end")
        XCTAssertEqual(Double(samples) / 48_000, Double(s.frames) / 30, accuracy: 1.0 / 30, "decoded sound against the video")
        let rms = 10 * log10(sumSq / Double(2 * max(1, samples)))
        let made = s.soundReport.reduce(0.0) { $0 + pow(10, Double($1.rms) / 10) * $1.seconds } / s.soundReport.reduce(0.0) { $0 + $1.seconds }
        XCTAssertEqual(rms, 10 * log10(made), accuracy: 1, "the file's level is the soundscape's")
    }

    /// With the sound off the file is VX1a's silent export: the writer gets only the video input, there is no audio
    /// track, and two runs give the same bytes apart from the writer's own dates and the encoder's one SEI field, which
    /// differ between any two runs (VX1a's too).
    func testNoSoundIsTheSilentExport() async throws {
        let sink = try AssetSink(url: temp("sink.mp4"), size: .hd720, fps: 30, sound: false)
        XCTAssertEqual(sink.writer.inputs.count, 1)
        XCTAssertNil(sink.soundInput)
        XCTAssertEqual(try AssetSink(url: temp("sink2.mp4"), size: .hd720, fps: 30, sound: true).writer.inputs.map(\.mediaType), [.video, .audio])
        let a = temp("a.mp4"), b = temp("b.mp4")
        _ = try VideoExport.write(try VideoExport.source(Self.coast), to: a, options: options(limit: 3, sound: false))
        _ = try VideoExport.write(try VideoExport.source(Self.coast), to: b, options: options(limit: 3, sound: false))
        let fa = try await Self.read(a)
        XCTAssertEqual(fa.audioTracks, 0)
        let da = try Data(contentsOf: a), db = try Data(contentsOf: b)
        XCTAssertEqual(da.count, db.count)
        XCTAssertEqual(Self.maskedForRuns(da), Self.maskedForRuns(db), "the same file apart from the dates and the SEI")
    }

    /// The watchdog covers both inputs: it fires when neither takes anything, when the video stops while the sound is
    /// done, and when the sound stops while the video is done; never one loop polling both.
    func testTheWatchdogFiresWithBothInputs() throws {
        let reel = try HouseReel(path: Self.coast.path)
        var o = options(limit: 2)
        o.watchdogSeconds = 4   // long enough for a debug build to level a scene's sound before its first buffer
        let out = temp("both.mp4")
        for (takes, buffers, says) in [(0, 0, "frame 0 of 60; sound 0.0 of 2.0 s"), (10, 1000, "frame 10 of 60; sound 2.0 of 2.0 s"),
                                       (61, 3, "frame 60 of 60; sound 0.3 of 2.0 s")] {
            let sink = FakeSink(takes: takes, soundTakes: buffers)
            let t0 = Date()
            XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: o, sink: { url in sink.touch(url); return sink },
                                                       progress: nil, cancelled: nil)) { e in
                XCTAssertTrue((e as? StageError)?.message.contains("stopped taking frames for 4 s (\(says))") ?? false, "\(e)")
            }
            XCTAssertLessThan(Date().timeIntervalSince(t0), 15)
            XCTAssertTrue(sink.cancelled)
            XCTAssertEqual(try left(out), [], "the part removed")
        }
        // a writer with no sound input is refused when the export has sound
        XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: o, sink: { _ in FakeSink(takes: 60) }, progress: nil, cancelled: nil)) { e in
            XCTAssertTrue((e as? StageError)?.message.contains("can't take sound") ?? false, "\(e)")
        }
    }

    /// A file's bytes with what differs between any two runs of the same export zeroed: the creation and modification
    /// dates of its movie, track and media headers, and the encoder's SEI messages (NAL type 6) in a video-only mdat.
    static func maskedForRuns(_ data: Data) -> [UInt8] {
        var d = [UInt8](data)
        func u32(_ i: Int) -> Int { Int(d[i]) << 24 | Int(d[i + 1]) << 16 | Int(d[i + 2]) << 8 | Int(d[i + 3]) }
        func walk(_ start: Int, _ end: Int) {
            var i = start
            while i + 8 <= end {
                var size = u32(i), header = 8
                if size == 1 { size = (0..<8).reduce(0) { $0 << 8 | Int(d[i + 8 + $1]) }; header = 16 }
                if size == 0 { size = end - i }
                guard size >= header, i + size <= end else { return }
                let kind = String(bytes: d[(i + 4)..<(i + 8)], encoding: .ascii) ?? ""
                let body = i + header
                if ["moov", "trak", "mdia"].contains(kind) { walk(body, i + size) }
                if ["mvhd", "tkhd", "mdhd"].contains(kind) {
                    let n = d[body] == 1 ? 8 : 4
                    for k in 0..<(2 * n) { d[body + 4 + k] = 0 }
                }
                if kind == "mdat" {
                    var j = body
                    while j + 4 <= i + size {
                        let n = u32(j)
                        guard n > 0, j + 4 + n <= i + size else { break }
                        if d[j + 4] & 0x1f == 6 { for k in 0..<n { d[j + 4 + k] = 0 } }
                        j += 4 + n
                    }
                }
                i += size
            }
        }
        walk(0, d.count)
        return d
    }

    /// One length of a pack, cut with `limit`: the frames asked for, at 1080p.
    func testALengthOfAPackAt1080p() async throws {
        let src = try VideoExport.source(Self.plan9, length: "full")
        XCTAssertEqual(src.lengths.map(\.name), ["full"])
        let out = temp("full.mp4")
        let s = try VideoExport.write(src, to: out, options: options(.hd1080, limit: 2))
        XCTAssertEqual(s.frames, 60)
        let f = try await Self.read(out)
        XCTAssertEqual(f.frames, 60)
        XCTAssertEqual(f.duration, 2, accuracy: 0.001)
        XCTAssertEqual(f.size, CGSize(width: 1920, height: 1080))
    }

    /// A pack with no length named starts on its trailer; a length it doesn't have is refused.
    func testAPacksDefaultLength() throws {
        XCTAssertEqual(try VideoExport.source(Self.plan9).lengths.map(\.name), ["trailer"])
        XCTAssertEqual(VideoExport.defaultLength(["full", "trailer"], watching: "full"), "full")
        XCTAssertEqual(VideoExport.defaultLength(["full", "abridged"], watching: nil), "full")
        XCTAssertEqual(VideoExport.defaultLength(["full", "trailer"], watching: "missing"), "trailer")
        XCTAssertThrowsError(try VideoExport.source(Self.plan9, length: "director's cut")) { e in
            XCTAssertNotNil(e as? ReelExport.Refused)
        }
    }

    /// A decoded frame against StageRender's still of the same moment (StageRunner.image at the fitted width): the
    /// picture within H.264's tolerance, the bars black. Tolerance: a mean difference of at most 4 levels in 255 over the
    /// picture's channels (measured 2.5 to 2.7), and at most 1% of samples off by more than 24 (H.264 at 8 Mb/s softens edges and lettering).
    func testADecodedFrameMatchesTheStill() async throws {
        let trailer = Self.plan9.appendingPathComponent("reels/trailer.reel")
        _ = try StageRunner.open(trailer.path)
        let tl = StageRunner.timeline()
        // two moments: an I-frame (the first) and a frame between key frames, in a scene with words
        let start = tl.start(of: min(1, tl.count - 1)) + 1.0
        let out = temp("frame.mp4")
        _ = try VideoExport.write(try VideoExport.source(trailer), to: out, options: options(.hd1080, from: start, limit: 1))
        let frameSize = try XCTUnwrap(try HouseReel(path: trailer.path).frameSize(scene: tl.index(at: start)))
        let fit = VideoExport.fit(frame: frameSize, width: 1920, height: 1080)
        XCTAssertTrue(fit == (1781, 1080))
        for k in [0, 17] {
            let c = start + Double(k) / 30
            _ = try StageRunner.open(trailer.path)
            let still = try XCTUnwrap(StageRunner.image(sceneIndex: tl.index(at: c), t: tl.localTime(at: c), width: CGFloat(fit.width)))
            XCTAssertEqual(still.width, fit.width); XCTAssertEqual(still.height, fit.height)
            let frame = try await Self.decode(out, frame: k)
            XCTAssertEqual(frame.width, 1920); XCTAssertEqual(frame.height, 1080)
            let a = Self.rgba(frame), b = Self.rgba(still)
            let x0 = (1920 - fit.width) / 2
            var sum = 0.0, far = 0, count = 0
            for y in 0..<1080 {
                for x in 0..<fit.width {
                    let p = (y * 1920 + x + x0) * 4, q = (y * fit.width + x) * 4
                    for ch in 0..<3 {
                        let d = abs(Int(a[p + ch]) - Int(b[q + ch]))
                        sum += Double(d); count += 1
                        if d > 24 { far += 1 }
                    }
                }
            }
            let mean = sum / Double(count), farShare = Double(far) / Double(count)
            print("decoded frame \(k): mean difference \(String(format: "%.2f", mean)), \(String(format: "%.3f", farShare * 100))% over 24, bars at most \(barMaxProbe(a, x0: x0, w: fit.width))")
            XCTAssertLessThanOrEqual(mean, 4, "frame \(k): mean difference \(mean)")
            XCTAssertLessThanOrEqual(farShare, 0.01, "frame \(k): \(farShare * 100)% of samples off by more than 24")
            // the bars: every pixel left and right of the picture is black, within 8 levels (H.264 rings a little at
            // the picture's edge; measured at most 5)
            var barMax = 0
            for y in stride(from: 0, to: 1080, by: 3) {
                for x in Array(0..<(x0 - 2)) + Array((x0 + fit.width + 2)..<1920) {
                    let p = (y * 1920 + x) * 4
                    barMax = max(barMax, Int(a[p]), Int(a[p + 1]), Int(a[p + 2]))
                }
            }
            XCTAssertLessThanOrEqual(barMax, 8, "frame \(k): the side bars are black")
        }
    }

    func barMaxProbe(_ a: [UInt8], x0: Int, w: Int) -> Int {
        var m = 0
        for y in 0..<1080 { for x in Array(0..<(x0 - 2)) + Array((x0 + w + 2)..<1920) { let p = (y * 1920 + x) * 4; m = max(m, Int(a[p]), Int(a[p + 1]), Int(a[p + 2])) } }
        return m
    }

    // MARK: the run

    /// 1 worker and 3 draw the same pictures, frame for frame, on a reel that moves in every frame (SL1's coast).
    func testWorkersDrawTheSamePictures() throws {
        var o = options()
        o.hashes = true
        o.fps = 15          // every other frame: the same test in half the time
        o.workers = 1
        let one = try VideoExport.write(try VideoExport.source(Self.coast), to: temp("w1.mp4"), options: o)
        o.workers = 3
        let three = try VideoExport.write(try VideoExport.source(Self.coast), to: temp("w3.mp4"), options: o)
        XCTAssertEqual(one.hashes.count, one.frames)
        XCTAssertEqual(one.hashes, three.hashes)
        XCTAssertGreaterThan(Set(one.hashes).count, 150, "a moving reel: many different pictures")
    }

    /// Cancel leaves no file, at the start or part way.
    func testCancelLeavesNothing() throws {
        let src = try VideoExport.source(Self.plan9, length: "trailer")
        let out = temp("cancelled.mp4")
        XCTAssertThrowsError(try VideoExport.write(src, to: out, options: options(), cancelled: { true })) { e in
            XCTAssertTrue(e is CancellationError)
        }
        XCTAssertEqual(try left(out), [])
        var seen = 0.0
        let lock = NSLock()
        XCTAssertThrowsError(try VideoExport.write(src, to: out, options: options(), progress: { f in
            lock.lock(); seen = f; lock.unlock()
        }, cancelled: { lock.lock(); defer { lock.unlock() }; return seen > 0.05 })) { e in
            XCTAssertTrue(e is CancellationError)
        }
        XCTAssertGreaterThan(seen, 0.05, "it had started")
        XCTAssertLessThan(seen, 1, "it stopped before the end")
        XCTAssertEqual(try left(out), [], "not even the part written")
    }

    /// The licence refusal (HT1's rule): a licensed pack, a licensed pack's reel file, and a drawing with a licence are
    /// refused, quoting the licence and saying "video"; nothing is written. An older staging/1 reel is refused too.
    func testALicenceRefusesTheVideo() throws {
        let copy = temp("Licensed.stagedreel")
        try FileManager.default.copyItem(at: Self.plan9, to: copy)
        let pj = copy.appendingPathComponent("pack.json")
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: pj)) as! [String: Any]
        top["licence"] = "Drawn for a story; all rights reserved."
        try JSONSerialization.data(withJSONObject: top).write(to: pj)
        for url in [copy, copy.appendingPathComponent("reels/trailer.reel")] {
            XCTAssertThrowsError(try VideoExport.source(url)) { e in
                let m = (e as? ReelExport.Refused)?.message ?? ""
                XCTAssertTrue(m.contains("all rights reserved"), m)
                XCTAssertTrue(m.contains("can't be exported as a video"), m)
            }
        }
        let out = temp("drawing.mp4")
        XCTAssertThrowsError(try VideoExport.write(try VideoExport.source(Self.houseReels.appendingPathComponent("licence.reel")), to: out)) { e in
            XCTAssertTrue((e as? ReelExport.Refused)?.message.contains("exported as a video") ?? false)
        }
        XCTAssertEqual(try left(out), [])
        let older = Self.root.appendingPathComponent("Resources/the-window.reel")
        XCTAssertEqual(VideoExport.notExportable(older), VideoExport.olderReel)
        XCTAssertThrowsError(try VideoExport.source(older)) { e in
            XCTAssertEqual((e as? ReelExport.Refused)?.message, "This older kind of reel can't be saved as a video yet.")
        }
        // the web page's own words are unchanged
        XCTAssertTrue(ReelExport.licenceRefusal(["x"])?.message.contains("be exported as a web page") ?? false)
        XCTAssertTrue(ReelExport.licenceRefusal(["x"], sharing: true)?.message.contains("be shared") ?? false)
    }

    /// The watchdog: a writer that never asks for frames fails the run after the watchdog's time, cleanly, leaving no
    /// file; a writer that takes frames slowly but steadily is not stopped; a writer that refuses a frame part way fails
    /// it at once.
    ///
    /// The watchdog reads a `StallClock` here, not the wall clock (VT1): it stands still while the writer takes frames
    /// (moving on 0.6 s for each frame taken) and runs in real seconds from the moment the writer stops. On a busy Mac
    /// drawing the first frames can take longer than the 1 s watchdog, which once fired it at "frame 0 of 60" in a
    /// gate; with this clock only the writer's own stall counts, as it should.
    func testTheWatchdogFiresOnAStuckWriter() throws {
        let reel = try HouseReel(path: Self.coast.path)
        var o = options(limit: 2, sound: false)
        o.watchdogSeconds = 1
        let out = temp("stuck.mp4")
        // a writer that never takes a frame: stalled from the start, so the clock runs in real seconds throughout
        let clock = StallClock()
        clock.stall()
        let stuck = FakeSink(takes: 0)
        let t0 = Date()
        // a watchdog that never fires would wait forever; Cancel after 30 s on the clock makes that a failure instead
        XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: o, sink: { url in stuck.touch(url); return stuck },
                                                   progress: nil, cancelled: { clock.now() > 30 }, clock: clock.now)) { e in
            XCTAssertTrue((e as? StageError)?.message.contains("stopped taking frames for 1 s (frame 0 of 60)") ?? false, "\(e)")
        }
        // it waited the watchdog's time; the upper bound is only a guard that it didn't wait for something else, so it is
        // far above the second the run takes, for a Mac under load
        let took = Date().timeIntervalSince(t0)
        XCTAssertGreaterThanOrEqual(took, 1)
        XCTAssertLessThan(took, 30)
        XCTAssertTrue(stuck.cancelled, "the writer was cancelled")
        XCTAssertEqual(try left(out), [], "the part removed")

        // ready, then it takes 10 frames and stops asking: the watchdog again, at frame 10. Each frame moves the clock
        // on 0.6 s, so the 10 take 6 s on the clock against a 1 s watchdog: it fires at frame 10, not 2, only because
        // each frame taken starts its time again. Each frame also takes a quarter of a real second, longer than the
        // watchdog's 0.2 s look, so it looks between frames
        let slow = StallClock()
        let stalls = FakeSink(takes: 10, clock: slow, step: 0.6, pause: 0.25)
        XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: o, sink: { url in stalls.touch(url); return stalls },
                                                   progress: nil, cancelled: { slow.now() > 36 }, clock: slow.now)) { e in
            XCTAssertTrue((e as? StageError)?.message.contains("stopped taking frames for 1 s (frame 10 of 60)") ?? false, "\(e)")
        }
        XCTAssertTrue(stalls.cancelled, "the writer was cancelled")
        XCTAssertEqual(try left(out), [])

        // a refused frame fails at once, not after the watchdog: the clock never moves, so the watchdog can't be what
        // stopped it, and the words say it was the refusal. The wall-clock bound is a guard against a hang, far under
        // the 60 s watchdog the run has
        let still = StallClock()
        let refuses = FakeSink(takes: 5, refuseAfter: true)
        let t1 = Date()
        XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: options(limit: 2, sound: false), sink: { url in refuses.touch(url); return refuses },
                                                   progress: nil, cancelled: { Date().timeIntervalSince(t1) > 50 }, clock: still.now)) { e in
            XCTAssertTrue((e as? StageError)?.message.contains("couldn't be written") ?? false, "\(e)")
        }
        XCTAssertLessThan(Date().timeIntervalSince(t1), 30)
        XCTAssertEqual(try left(out), [])
    }

    /// The Debug app's hook (VT1b, D-0096): a run tells it its working folder once when made, which then exists, and once
    /// when removed, which is then gone; a run that fails part way tells both too. Unset, nothing is told.
    func testTheWorkingFolderIsToldMadeAndRemoved() throws {
        let reel = try HouseReel(path: Self.coast.path)
        final class Heard: @unchecked Sendable {
            let lock = NSLock(); var lines: [String] = []
            func add(_ s: String) { lock.lock(); lines.append(s); lock.unlock() }
        }
        let heard = Heard()
        VideoExport.workFolderEvents = { e in
            switch e {
            case .made(let u, let fallback): heard.add("made \(fallback) \(FileManager.default.fileExists(atPath: u.path)) \(u.path)")
            case .removed(let u): heard.add("removed \(FileManager.default.fileExists(atPath: u.path)) \(u.path)")
            }
        }
        defer { VideoExport.workFolderEvents = nil }
        let out = temp("told.mp4")
        let refuses = FakeSink(takes: 5, refuseAfter: true)
        XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: options(limit: 2, sound: false), sink: { url in refuses.touch(url); return refuses },
                                                   progress: nil, cancelled: nil))
        XCTAssertEqual(heard.lines.count, 2, "\(heard.lines)")
        guard heard.lines.count == 2 else { return }
        let made = heard.lines[0].split(separator: " ", maxSplits: 3).map(String.init)
        let removed = heard.lines[1].split(separator: " ", maxSplits: 2).map(String.init)
        XCTAssertEqual([made[0], made[2]], ["made", "true"], "made, and it exists: \(heard.lines[0])")
        XCTAssertEqual(removed[0...1], ["removed", "false"], "removed, and it is gone: \(heard.lines[1])")
        XCTAssertEqual(made[3], removed[2], "the same folder")
        // the item replacement folder, or, where that can't be made, the fallback, and the flag says which
        if made[1] == "true" { XCTAssertTrue(made[3].contains("/staged-video-"), made[3]) }
        else { XCTAssertTrue(made[3].contains("/TemporaryItems/NSIRD_"), made[3]) }
        XCTAssertEqual(try left(out), [])
    }

    /// The watchdog test's clock: it stands still, moving on only when told (`advance`), until `stall()`; from then on
    /// it also runs in real seconds.
    final class StallClock: @unchecked Sendable {
        private let lock = NSLock()
        private var moved = 0.0
        private var stalledAt: Date? = nil
        func advance(_ s: Double) { lock.lock(); moved += s; lock.unlock() }
        func stall() { lock.lock(); if stalledAt == nil { stalledAt = Date() }; lock.unlock() }
        @Sendable func now() -> Double {
            lock.lock(); defer { lock.unlock() }
            return moved + (stalledAt.map { Date().timeIntervalSince($0) } ?? 0)
        }
    }

    /// Finishing has its own watchdog, which waits while the file grows and still hears Cancel. A writer that never
    /// finishes fails the run after the watchdog's time; Cancel while it finishes stops at once. Both leave nothing.
    func testFinishingHasAWatchdogAndHearsCancel() throws {
        let reel = try HouseReel(path: Self.coast.path)
        var o = options(limit: 2, sound: false)
        o.watchdogSeconds = 1
        let out = temp("finish.mp4")
        let never = FakeSink(takes: 61)        // takes all 60 frames, then never finishes
        let t0 = Date()
        XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: o, sink: { url in never.touch(url); return never },
                                                   progress: nil, cancelled: nil)) { e in
            XCTAssertTrue((e as? StageError)?.message.contains("didn't finish the file") ?? false, "\(e)")
        }
        XCTAssertTrue(never.finishing)
        XCTAssertLessThan(Date().timeIntervalSince(t0), 10)
        XCTAssertEqual(try left(out), [])

        let cancelMe = FakeSink(takes: 61)
        o.watchdogSeconds = 60
        let t1 = Date()
        XCTAssertThrowsError(try VideoExport.write(reel, to: out, options: o, sink: { url in cancelMe.touch(url); return cancelMe },
                                                   progress: nil, cancelled: { cancelMe.finishing })) { e in
            XCTAssertTrue(e is CancellationError, "\(e)")
        }
        XCTAssertLessThan(Date().timeIntervalSince(t1), 5, "Cancel is heard while finishing, not after the watchdog")
        XCTAssertEqual(try left(out), [])
    }

    /// Saving over an existing file replaces it with the video (one swap, so a failure would keep the old file).
    func testAnExistingFileIsReplaced() async throws {
        let out = temp("again.mp4")
        try Data("an older file".utf8).write(to: out)
        let s = try VideoExport.write(try VideoExport.source(Self.coast), to: out, options: options(limit: 1))
        XCTAssertEqual(try left(out), ["again.mp4"])
        let f = try await Self.read(out)
        XCTAssertEqual(f.frames, 30)
        XCTAssertEqual(s.bytes, (try FileManager.default.attributesOfItem(atPath: out.path)[.size] as? Int) ?? -1)
    }

    /// A stand-in writer: it takes `takes` frames, then is never ready again (or refuses the next frame). With
    /// `soundTakes` it has a sound input too, which takes that many buffers. It never finishes the file.
    final class FakeSink: VideoSink, @unchecked Sendable {
        let takes: Int, refuseAfter: Bool, soundTakes: Int?
        /// The watchdog test's clock: each frame taken moves it on `step`, and the last one the writer takes stalls it.
        /// `pause` is real seconds each frame takes, so the watchdog looks in between frames.
        let clock: StallClock?, step: Double, pause: TimeInterval
        private let lock = NSLock()
        private var count = 0, wasCancelled = false, wasFinishing = false, soundCount = 0
        init(takes: Int, refuseAfter: Bool = false, soundTakes: Int? = nil, clock: StallClock? = nil, step: Double = 0,
             pause: TimeInterval = 0) {
            self.takes = takes; self.refuseAfter = refuseAfter; self.soundTakes = soundTakes
            self.clock = clock; self.step = step; self.pause = pause
        }
        var hasSound: Bool { soundTakes != nil }
        func startSound(on queue: DispatchQueue, more: @escaping @Sendable () -> Void) { if (soundTakes ?? 0) > 0 { queue.async(execute: more) } }
        var isReadyForMoreSound: Bool { lock.lock(); defer { lock.unlock() }; return soundCount < (soundTakes ?? 0) }
        func appendSound(_ buffer: CMSampleBuffer) -> Bool {
            lock.lock(); defer { lock.unlock() }
            guard soundCount < (soundTakes ?? 0) else { return false }
            soundCount += 1
            return true
        }
        var finishing: Bool { lock.lock(); defer { lock.unlock() }; return wasFinishing }
        /// Leaves a part file where the writer would, so the test sees it removed.
        func touch(_ url: URL) { FileManager.default.createFile(atPath: url.path, contents: Data([0])) }
        var cancelled: Bool { lock.lock(); defer { lock.unlock() }; return wasCancelled }
        func start(on queue: DispatchQueue, more: @escaping @Sendable () -> Void) throws {
            if takes > 0 || refuseAfter { queue.async(execute: more) }
        }
        var isReadyForMoreMediaData: Bool { lock.lock(); defer { lock.unlock() }; return count < takes || refuseAfter }
        func append(_ pb: CVPixelBuffer, frame: Int) -> Bool {
            if pause > 0 { Thread.sleep(forTimeInterval: pause) }
            lock.lock(); defer { lock.unlock() }
            if count >= takes { return false }
            count += 1
            clock?.advance(step)
            if count == takes && !refuseAfter { clock?.stall() }
            return true
        }
        func markAsFinished() {}
        var failure: String? { nil }
        func finish(frames: Int, done: @escaping @Sendable () -> Void) { lock.lock(); wasFinishing = true; lock.unlock() }
        var finishFailure: String? { "never finished" }
        func cancel() { lock.lock(); wasCancelled = true; lock.unlock() }
    }

    // MARK: reading the file back (AVFoundation only)

    struct FileFacts { var frames = 0, duration = 0.0, size = CGSize.zero, fps: Float = 0, codec = "", audioTracks = 0 }

    static func read(_ url: URL) async throws -> FileFacts {
        let asset = AVURLAsset(url: url)
        var f = FileFacts()
        f.duration = try await asset.load(.duration).seconds
        let video = try await asset.loadTracks(withMediaType: .video)
        f.audioTracks = try await asset.loadTracks(withMediaType: .audio).count
        let track = try XCTUnwrap(video.first)
        XCTAssertEqual(video.count, 1)
        f.size = try await track.load(.naturalSize)
        f.fps = try await track.load(.nominalFrameRate)
        if let d = try await track.load(.formatDescriptions).first {
            let c = CMFormatDescriptionGetMediaSubType(d)
            f.codec = String(bytes: [24, 16, 8, 0].map { UInt8((c >> $0) & 0xff) }, encoding: .ascii) ?? ""
        }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        while let s = output.copyNextSampleBuffer() { f.frames += CMSampleBufferGetNumSamples(s) }
        XCTAssertEqual(reader.status, .completed, "decodes to the end")
        return f
    }

    /// True when the file's `moov` box comes before its `mdat` (fast start).
    static func indexAtFront(_ url: URL) throws -> Bool {
        let d = try Data(contentsOf: url)
        var at = 0
        while at + 8 <= d.count {
            let size = d[at..<(at + 4)].reduce(0) { $0 << 8 | Int($1) }
            let kind = String(bytes: d[(at + 4)..<(at + 8)], encoding: .ascii) ?? ""
            if kind == "moov" { return true }
            if kind == "mdat" { return false }
            guard size >= 8 else { return false }
            at += size
        }
        return false
    }

    /// Frame k of the file, decoded exactly (no time tolerance).
    static func decode(_ url: URL, frame k: Int) async throws -> CGImage {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        g.requestedTimeToleranceBefore = .zero
        g.requestedTimeToleranceAfter = .zero
        g.appliesPreferredTrackTransform = true
        let t = CMTime(value: CMTimeValue(k), timescale: 30)
        let (image, actual) = try await g.image(at: t)
        XCTAssertEqual(actual.value * 30 / Int64(actual.timescale), Int64(k), "the frame asked for")
        return image
    }

    /// A picture's pixels as sRGB RGBA bytes, top row first.
    static func rgba(_ img: CGImage) -> [UInt8] {
        var px = [UInt8](repeating: 0, count: img.width * img.height * 4)
        px.withUnsafeMutableBytes { p in
            let ctx = CGContext(data: p.baseAddress, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        }
        return px
    }
}
