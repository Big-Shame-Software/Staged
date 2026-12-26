import Foundation

/// The release checks' reader for the Debug app's `--end-probe` log (AC1, D-0081). The probe (HT2) logs the player's
/// state every half second for 8 s, then "probe done". With `--reel <file> --reel-at S --reel-play` it shows whether the
/// reel played and stopped at its end. A line looks like
///
///     1766700000.123 probe 0.5 s: playing=true button=Pause time=92 of 95 seconds total=95.37
///
/// and the stop is logged as `clock reached the end at 95.37 s; stopped`. This reads the text only: no app, no window.
public struct EndProbeLog: Equatable {
    /// One probe line.
    public struct Sample: Equatable {
        public let at: Double          // seconds into the probe
        public let playing: Bool
        public let button: String?     // the Play button's label, "Play" or "Pause"; nil when the probe could not read it ("-")
        public let time: Int?          // the scrub bar's whole seconds, from its accessibility value; nil when not read
        public let total: Double       // the reel's length at the reading speed in use
    }

    public let samples: [Sample]
    /// The time of the first "clock reached the end" line, if there was one.
    public let endedAt: Double?
    /// How many samples came before that line; every sample from here on is after the stop.
    public let samplesBeforeEnd: Int?
    /// Whether the probe ran to its end ("probe done").
    public let done: Bool

    public init(_ text: String) {
        var samples: [Sample] = [], ended: Double? = nil, before: Int? = nil, done = false
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = String(raw)
            if line.hasSuffix(" probe done") || line == "probe done" { done = true; continue }
            if let r = line.range(of: "clock reached the end at ") {
                if ended == nil {                              // the first stop counts; a later one means it played again
                    ended = line[r.upperBound...].split(separator: " ").first.flatMap { Double($0) }
                    before = samples.count
                }
                continue
            }
            if let s = Self.sample(line) { samples.append(s) }
        }
        self.samples = samples; endedAt = ended; samplesBeforeEnd = before; self.done = done
    }

    private static func sample(_ line: String) -> Sample? {
        guard let p = line.range(of: "probe "), let colon = line.range(of: " s: ", range: p.upperBound..<line.endIndex),
              let at = Double(line[p.upperBound..<colon.lowerBound]) else { return nil }
        let body = String(line[colon.upperBound...])
        func field(_ name: String, upTo next: String?) -> String? {
            guard let a = body.range(of: name + "=") else { return nil }
            let end = next.flatMap { body.range(of: " " + $0 + "=", range: a.upperBound..<body.endIndex)?.lowerBound } ?? body.endIndex
            return String(body[a.upperBound..<end])
        }
        guard let playing = field("playing", upTo: "button"), playing == "true" || playing == "false",
              let button = field("button", upTo: "time"), let time = field("time", upTo: "total"),
              let totalText = field("total", upTo: nil), let total = Double(totalText) else { return nil }
        return Sample(at: at, playing: playing == "true", button: button == "-" ? nil : button,
                      time: time.split(separator: " ").first.flatMap { Int($0) }, total: total)
    }

    /// Why the reel did not play to its end and stop there; empty when it did. It did when: the probe ran to its end;
    /// the player was playing at some sample before the stop; the clock reached the end at the reel's length (within
    /// 0.01 s); there is a sample after the stop and every one says paused; and the last reads "Play" and the length. The button and the
    /// scrub bar come from the accessibility tree, which an app started from a shell may not offer ("-"); then they are
    /// not checked, and `controlsRead` is false.
    public var endProblems: [String] {
        var out: [String] = []
        if !done { out.append("the probe did not finish (no \"probe done\")") }
        guard let last = samples.last else { return out + ["no probe lines"] }
        guard let end = endedAt, let cut = samplesBeforeEnd else {
            if !samples.contains(where: \.playing) { out.append("the player never played") }
            return out + ["no \"clock reached the end\" line"]
        }
        if !samples[..<cut].contains(where: \.playing) { out.append("the player never played") }
        if abs(end - last.total) > 0.01 { out.append("stopped at \(end) s, but the reel is \(last.total) s") }
        let after = samples[cut...]
        if after.isEmpty { out.append("no sample after the stop") }
        else if last.playing { out.append("still playing at the last sample") }
        else if after.contains(where: \.playing) { out.append("played again after the stop") }
        if let b = last.button, b != "Play" { out.append("the button reads \"\(b)\" at the last sample, not \"Play\"") }
        if let t = last.time, t != Int(last.total) { out.append("the scrub bar reads \(t) s at the last sample, not \(Int(last.total))") }
        return out
    }

    /// Whether the last sample read the Play button and the scrub bar from the accessibility tree.
    public var controlsRead: Bool { samples.last.map { $0.button != nil && $0.time != nil } ?? false }
}
