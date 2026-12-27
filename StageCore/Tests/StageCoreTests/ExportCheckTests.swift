import XCTest
import CoreGraphics
@testable import StageCore

/// The release checks' video reader (check 10, AC4): what a file says about itself, read as a player reads it; the bars;
/// the picture where the export draws it; the sound's level.
final class ExportCheckTests: XCTestCase {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let plan9 = root.appendingPathComponent("Resources/Packs/Plan 9 from Outer Space.stagedreel")

    /// A `W`×`H` black frame with `picture` drawn where the export draws it.
    func frame(_ W: Int, _ H: Int, picture: CGImage?) -> CGImage {
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        if let p = picture {
            ctx.draw(p, in: CGRect(x: (W - p.width) / 2, y: (H - p.height) / 2, width: p.width, height: p.height))
        }
        return ctx.makeImage()!
    }

    /// A picture: a coloured ground with a lighter block whose place is `shift` pixels to the right.
    func picture(_ w: Int, _ h: Int, shift: Int = 0) -> CGImage {
        let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 0.55, green: 0.47, blue: 0.4, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.setFillColor(CGColor(red: 0.96, green: 0.93, blue: 0.84, alpha: 1))
        ctx.fill(CGRect(x: w / 4 + shift, y: h / 4, width: w / 3, height: h / 3))
        return ctx.makeImage()!
    }

    func testTheBarsAreTheEdgeColumns() throws {
        let f = frame(320, 180, picture: picture(240, 180))
        let b = try XCTUnwrap(ExportCheck.bars(f))
        XCTAssertEqual(b.left, 0); XCTAssertEqual(b.right, 0)
        // inside the picture the columns are not black
        let inside = try XCTUnwrap(ExportCheck.bars(f, inset: 60))
        XCTAssertGreaterThan(inside.left, 100); XCTAssertGreaterThan(inside.right, 100)
        // a frame with no bars (the picture fills it) fails
        let full = try XCTUnwrap(ExportCheck.bars(frame(240, 180, picture: picture(240, 180))))
        XCTAssertGreaterThan(full.left, 0)
    }

    func testThePictureBoxIsWhereTheExportDrawsIt() {
        // Plan 9's frame at 1080p: 1781 wide, 69 pixels of bar at the left
        XCTAssertEqual(ExportCheck.pictureBox(w: 1781, h: 1080, inW: 1920, H: 1080), CGRect(x: 69, y: 0, width: 1781, height: 1080))
        // a picture shorter than the frame: rounded down from the bottom, as CoreGraphics draws it, so the top gets the rest
        XCTAssertEqual(ExportCheck.pictureBox(w: 960, h: 699, inW: 1280, H: 720), CGRect(x: 160, y: 11, width: 960, height: 699))
    }

    func testTheCompareFindsTheSamePictureAndADifferentOne() throws {
        let still = picture(240, 170)
        let same = try XCTUnwrap(ExportCheck.compare(frame: frame(320, 180, picture: still), still: still))
        XCTAssertEqual(same.mean, 0, accuracy: 0.01)
        XCTAssertEqual(same.over32, 0)
        let moved = try XCTUnwrap(ExportCheck.compare(frame: frame(320, 180, picture: picture(240, 170, shift: 40)), still: still))
        XCTAssertGreaterThan(moved.over32, 0.05, "a block 40 pixels away")
        XCTAssertNil(ExportCheck.compare(frame: frame(200, 150, picture: nil), still: still), "a still larger than the frame")
    }

    func testTheLevelOfASineSilenceAndAPeak() {
        var sine = ExportCheck.Level()
        sine.add((0..<48_000).map { Float(sin(2 * Double.pi * 440 * Double($0) / 48_000)) })
        XCTAssertEqual(sine.rmsDBFS, -3.01, accuracy: 0.02, "a full-scale sine")
        XCTAssertEqual(sine.peakDBFS, 0, accuracy: 0.01)
        XCTAssertEqual(sine.seconds(rate: 48_000, channels: 1), 1, accuracy: 1e-9)
        var quiet = ExportCheck.Level()
        quiet.add((0..<4800).map { Float(0.01 * sin(Double($0))) })
        XCTAssertEqual(quiet.rmsDBFS, -43, accuracy: 0.2)
        var silence = ExportCheck.Level()
        silence.add([Float](repeating: 0, count: 100))
        XCTAssertEqual(silence.rmsDBFS, -.infinity)
        XCTAssertEqual(ExportCheck.Level().rmsDBFS, -.infinity, "no samples")
    }

    /// Two seconds of Plan 9's trailer at 1080p, the check's size, as the app exports it: the reader sees H.264, the size, 30 fps, two
    /// seconds, one track of each; black bars; a picture equal to the reel's own still in the middle; a sound that is
    /// neither silent nor clipped. With the sound off, no audio track and no level.
    func testAShortExportReadsAsWritten() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("export-check-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        var o = VideoExport.Options()
        o.size = .hd1080; o.from = 4; o.limit = 2
        let src = try VideoExport.source(Self.plan9, length: "trailer")
        let out = dir.appendingPathComponent("clip.mp4")
        _ = try VideoExport.write(src, to: out, options: o)

        let f = try await ExportCheck.facts(out)
        XCTAssertEqual(f.codec, "avc1")
        XCTAssertEqual(f.width, 1920); XCTAssertEqual(f.height, 1080)
        XCTAssertEqual(f.fps, 30, accuracy: 0.01); XCTAssertEqual(f.minFrameFps, 30, accuracy: 0.01)
        XCTAssertEqual(f.duration, 2, accuracy: 0.05)
        XCTAssertEqual(f.videoTracks, 1); XCTAssertEqual(f.audioTracks, 1)

        let img = try await ExportCheck.frame(out, at: 1.0 + 0.25 / 30)
        let b = try XCTUnwrap(ExportCheck.bars(img))
        // black within the codec's step (ExportCheck.barLimit): H.264 decodes some black as 1 of 255
        XCTAssertLessThanOrEqual(b.left, ExportCheck.barLimit, "the left bar is black"); XCTAssertLessThanOrEqual(b.right, ExportCheck.barLimit, "the right bar is black")
        // the frame 30 frames in is the reel at 5.0 s, drawn at the picture's size in the video
        let reel = try HouseReel(path: Self.plan9.appendingPathComponent("reels/trailer.reel").path)
        let tl = StageTimeline(durations: (0..<reel.sceneCount).map { max(1, reel.duration(scene: $0)) })
        let i = tl.index(at: 5.0)
        let fit = VideoExport.fit(frame: reel.frameSize(scene: i) ?? CGSize(width: 16, height: 9), width: 1920, height: 1080)
        let still = try XCTUnwrap(reel.image(scene: i, t: tl.localTime(at: 5.0), width: CGFloat(fit.width)))
        let c = try XCTUnwrap(ExportCheck.compare(frame: img, still: still))
        XCTAssertLessThan(c.mean, 2, "the encoded numbers equal the still's, within H.264's loss")
        XCTAssertLessThan(c.over32, 0.002)

        let s = try await ExportCheck.level(out)
        let lv = try XCTUnwrap(s)
        XCTAssertTrue(lv.completed)
        XCTAssertEqual(lv.channels, 2); XCTAssertEqual(lv.rate, 48_000)
        XCTAssertTrue(lv.level.rmsDBFS > -60 && lv.level.rmsDBFS < -10, "\(lv.level.rmsDBFS) dBFS")
        XCTAssertLessThan(lv.level.peakDBFS, 0)

        o.sound = false
        let silent = dir.appendingPathComponent("silent.mp4")
        _ = try VideoExport.write(src, to: silent, options: o)
        let sf = try await ExportCheck.facts(silent)
        XCTAssertEqual(sf.audioTracks, 0)
        let none = try await ExportCheck.level(silent)
        XCTAssertNil(none)
    }
}
