import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation

/// The release checks' reader for an exported video (check 10, AC4). It reads the file as any player would, through
/// AVFoundation, and never through `VideoExport`'s own numbers, so a writer that reports one thing and writes another is
/// caught. It opens no window and touches no settings: the runner (`scripts/release-checks.sh`) and `ReleaseCheck video`
/// call it on a file in the scratch folder.
public enum ExportCheck {
    /// What the file says about itself.
    public struct Facts: Equatable {
        /// The video track's codec as its four letters ("avc1" for H.264).
        public var codec = ""
        public var width = 0, height = 0
        /// The track's nominal frame rate, and its frames' shortest duration as a rate (both 30 for an export).
        public var fps = 0.0, minFrameFps = 0.0
        /// The file's length in seconds.
        public var duration = 0.0
        public var videoTracks = 0, audioTracks = 0
        public init() {}
    }

    public static func facts(_ url: URL) async throws -> Facts {
        let asset = AVURLAsset(url: url)
        var f = Facts()
        f.duration = try await asset.load(.duration).seconds
        let video = try await asset.loadTracks(withMediaType: .video)
        f.videoTracks = video.count
        f.audioTracks = try await asset.loadTracks(withMediaType: .audio).count
        if let v = video.first {
            if let d = try await v.load(.formatDescriptions).first {
                f.codec = fourCC(CMFormatDescriptionGetMediaSubType(d))
                let dims = CMVideoFormatDescriptionGetDimensions(d)
                f.width = Int(dims.width); f.height = Int(dims.height)
            }
            f.fps = Double(try await v.load(.nominalFrameRate))
            let m = try await v.load(.minFrameDuration)
            f.minFrameFps = m.seconds > 0 ? 1 / m.seconds : 0
        }
        return f
    }

    static func fourCC(_ c: FourCharCode) -> String {
        String([24, 16, 8, 0].map { Character(UnicodeScalar(UInt8((c >> $0) & 0xff))) })
    }

    /// The frame shown at `seconds`, decoded exactly there (no tolerance either way), as the numbers the file holds.
    /// The decoder tags the frame as HDTV (Rec. 709); drawn into sRGB under that tag every value moves by several
    /// steps (a mean of 9.5 of 255 against the still in AC4's first run, with no pixel more than 32 apart), although the
    /// numbers themselves equal the still's to a step or two. So the frame is re-tagged as sRGB, unchanged, and the
    /// checks compare what was encoded.
    public static func frame(_ url: URL, at seconds: Double) async throws -> CGImage {
        let g = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        g.requestedTimeToleranceBefore = .zero
        g.requestedTimeToleranceAfter = .zero
        g.appliesPreferredTrackTransform = true
        let image = try await g.image(at: CMTime(seconds: seconds, preferredTimescale: 600)).image
        guard let srgb = CGColorSpace(name: CGColorSpace.sRGB) else { return image }
        return image.copy(colorSpace: srgb) ?? image
    }

    // MARK: the bars

    /// The brightest a bar's column may be and still count as black: 2 of 255. The export fills the bars with 0, but
    /// H.264 decodes some of that black as 1 (AC4's test frame, at 1080p and 720p), so 0 exactly would fail a good file;
    /// a column inside the picture is over 100.
    public static let barLimit: UInt8 = 2

    /// The brightest channel value in pixel column `x` of `p` (0 for a column of pure black).
    public static func brightest(column x: Int, of p: WindowShot.Pixels) -> UInt8 {
        guard x >= 0, x < p.width else { return 255 }
        var m: UInt8 = 0
        for y in 0..<p.height {
            let i = (y * p.width + x) * 4
            m = max(m, p.data[i], p.data[i + 1], p.data[i + 2])
        }
        return m
    }

    /// The brightest value in the leftmost and the rightmost columns, `inset` columns in from each edge (0: the edges).
    public static func bars(_ image: CGImage, inset: Int = 0) -> (left: UInt8, right: UInt8)? {
        guard let p = WindowShot.Pixels(image) else { return nil }
        return (brightest(column: inset, of: p), brightest(column: p.width - 1 - inset, of: p))
    }

    // MARK: the picture

    /// Where `VideoExport` draws a picture `w` by `h` in a `W` by `H` frame, y from the top: centred, rounded down as it
    /// rounds it (bottom-left origin there, so the top offset is the rest).
    public static func pictureBox(w: Int, h: Int, inW W: Int, H: Int) -> CGRect {
        let x = (W - w) / 2, yUp = (H - h) / 2
        return CGRect(x: x, y: H - h - yUp, width: w, height: h)
    }

    /// The picture in a video frame against the still, inside `margin` pixels at each side: the mean difference per
    /// channel (0 to 255) and the share of pixels more than 32 apart on some channel, as `WindowShot.compare` measures
    /// it. The still sits where the export draws it (`pictureBox`). Nil when the still doesn't fit the frame.
    public static func compare(frame: CGImage, still: CGImage, margin: Int = WindowShot.margin) -> WindowShot.Comparison? {
        guard let f = WindowShot.Pixels(frame), let s = WindowShot.Pixels(still), s.width <= f.width, s.height <= f.height,
              s.width > 2 * margin, s.height > 2 * margin else { return nil }
        let box = pictureBox(w: s.width, h: s.height, inW: f.width, H: f.height)
        let ox = Int(box.minX), oy = Int(box.minY)
        var sum = 0, over = 0, n = 0
        for y in margin..<(s.height - margin) {
            for x in margin..<(s.width - margin) {
                let a = ((oy + y) * f.width + ox + x) * 4, b = (y * s.width + x) * 4
                var worst = 0
                for c in 0..<3 {
                    let d = abs(Int(f.data[a + c]) - Int(s.data[b + c]))
                    sum += d; worst = max(worst, d)
                }
                if worst > 32 { over += 1 }
                n += 1
            }
        }
        guard n > 0 else { return nil }
        return WindowShot.Comparison(picture: box, mean: Double(sum) / Double(n * 3), over32: Double(over) / Double(n))
    }

    // MARK: the sound

    /// A running level: the sum of squares, the count and the peak of every sample, every channel.
    public struct Level: Equatable {
        public var sumSquares = 0.0
        public var count = 0
        public var peak: Float = 0
        public init() {}
        public mutating func add<S: Sequence>(_ samples: S) where S.Element == Float {
            for v in samples { sumSquares += Double(v) * Double(v); count += 1; peak = max(peak, abs(v)) }
        }
        /// The RMS in dBFS (a full-scale sine is −3.0); −infinity for silence or no samples.
        public var rmsDBFS: Double { count == 0 || sumSquares == 0 ? -.infinity : 10 * log10(sumSquares / Double(count)) }
        public var peakDBFS: Double { peak == 0 ? -.infinity : 20 * log10(Double(peak)) }
        /// Seconds of sound, at `rate` frames a second of `channels` channels.
        public func seconds(rate: Double, channels: Int) -> Double { Double(count) / Double(max(1, channels)) / rate }
    }

    /// The first audio track decoded to 32-bit float and measured from start to end. Nil when there is no audio track.
    /// `channels` and `rate` are the decoded format's.
    public static func level(_ url: URL) async throws -> (level: Level, channels: Int, rate: Double, completed: Bool)? {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else { return nil }
        var channels = 2, rate = 48_000.0
        if let d = try await track.load(.formatDescriptions).first, let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(d)?.pointee {
            channels = Int(asbd.mChannelsPerFrame); rate = asbd.mSampleRate
        }
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false,
        ])
        reader.add(output)
        guard reader.startReading() else { return (Level(), channels, rate, false) }
        var lv = Level()
        while let b = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(b), CMBlockBufferGetDataLength(block) >= 4 else { continue }
            // copied out, so a block in several pieces is read whole
            var samples = [Float](repeating: 0, count: CMBlockBufferGetDataLength(block) / 4)
            let ok = samples.withUnsafeMutableBytes { buf in
                CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: buf.count, destination: buf.baseAddress!) == kCMBlockBufferNoErr
            }
            if ok { lv.add(samples) }
        }
        return (lv, channels, rate, reader.status == .completed)
    }
}
