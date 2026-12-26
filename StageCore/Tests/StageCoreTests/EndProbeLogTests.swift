import XCTest
@testable import StageCore

/// AC1: the release checks read the Debug app's `--end-probe` log. These logs are shaped like the app's own lines
/// (`EndProbe` and `Player.stopIfAtEnd` in Sources/StagedApp.swift).
final class EndProbeLogTests: XCTestCase {

    /// A probe of `n` samples, half a second apart. `endAt` is the sample after which the clock has stopped.
    private func log(total: Double = 95.37, from start: Double = 92.37, samples n: Int = 16, endAt: Int? = 6,
                     done: Bool = true, stoppedAt: Double? = nil) -> String {
        var lines = ["1766700000.000 reel-at: open \"Plan 9 from Outer Space\" with 12 scenes, \(total) s",
                     "1766700000.010 reel-play: play from \(start) s at 1.0x"]
        for k in 0..<n {
            let at = Double(k + 1) / 2
            let stopped = endAt.map { k >= $0 } ?? false
            let t = stopped ? total : min(start + at, total)
            if let e = endAt, k == e { lines.append("1766700003.000 clock reached the end at \(String(format: "%.2f", stoppedAt ?? total)) s; stopped") }
            lines.append("1766700000.\(k) probe \(String(format: "%.1f", at)) s: playing=\(!stopped) button=\(stopped ? "Play" : "Pause") time=\(Int(t)) of \(Int(total)) seconds total=\(String(format: "%.2f", total))")
        }
        if done { lines += ["1766700008.100 probe: window shot 2400x1500", "1766700008.200 probe done"] }
        return lines.joined(separator: "\n") + "\n"
    }

    func testReadsTheProbeLines() {
        let p = EndProbeLog(log())
        XCTAssertEqual(p.samples.count, 16)
        XCTAssertEqual(p.samples.first, .init(at: 0.5, playing: true, button: "Pause", time: 92, total: 95.37))
        XCTAssertEqual(p.samples.last, .init(at: 8.0, playing: false, button: "Play", time: 95, total: 95.37))
        XCTAssertEqual(p.endedAt, 95.37)
        XCTAssertTrue(p.done)
    }

    func testAReelThatPlaysToItsEndAndStopsPasses() {
        XCTAssertEqual(EndProbeLog(log()).endProblems, [])
    }

    /// HT2's bug: the clock ran past the end and nothing stopped it.
    func testAPlayerThatRunsPastTheEndFails() {
        let p = EndProbeLog(log(endAt: nil))
        XCTAssertEqual(p.endProblems, ["no \"clock reached the end\" line"])
    }

    func testAStopShortOfTheLengthFails() {
        XCTAssertEqual(EndProbeLog(log(stoppedAt: 90)).endProblems, ["stopped at 90.0 s, but the reel is 95.37 s"])
    }

    func testAPlayerThatNeverPlayedFails() {
        let text = log().replacingOccurrences(of: "playing=true", with: "playing=false")
        XCTAssertTrue(EndProbeLog(text).endProblems.contains("the player never played"))
    }

    func testAProbeThatDidNotFinishFails() {
        XCTAssertTrue(EndProbeLog(log(done: false)).endProblems.contains("the probe did not finish (no \"probe done\")"))
    }

    func testStillPlayingAfterTheStopFails() {
        // a stop line, but the last sample still says playing (the button and the time follow it)
        var lines = log().split(separator: "\n").map(String.init)
        let i = lines.lastIndex { $0.contains(" probe 8.0 s:") }!
        lines[i] = "1766700008.000 probe 8.0 s: playing=true button=Pause time=95 of 95 seconds total=95.37"
        XCTAssertEqual(EndProbeLog(lines.joined(separator: "\n")).endProblems,
                       ["still playing at the last sample", "the button reads \"Pause\" at the last sample, not \"Play\""])
    }

    /// An app started from a shell may not offer its controls to the probe: they log "-", and only the clock is checked.
    func testUnreadControlsAreNotChecked() {
        let text = log().replacingOccurrences(of: "button=Play ", with: "button=- ").replacingOccurrences(of: "button=Pause ", with: "button=- ")
            .replacingOccurrences(of: #"time=\d+ of \d+ seconds"#, with: "time=-", options: .regularExpression)
        let p = EndProbeLog(text)
        XCTAssertEqual(p.samples.last, .init(at: 8.0, playing: false, button: nil, time: nil, total: 95.37))
        XCTAssertEqual(p.endProblems, [])
        XCTAssertFalse(p.controlsRead)
        XCTAssertTrue(EndProbeLog(log()).controlsRead)
        // the clock is still checked: running past the end fails with the controls unread
        XCTAssertEqual(EndProbeLog(text.replacingOccurrences(of: "clock reached the end", with: "something else")).endProblems,
                       ["no \"clock reached the end\" line"])
    }

    /// A stop, then playing again, then paused at the end: the stop didn't hold.
    func testPlayingAgainAfterTheStopFails() {
        var lines = log().split(separator: "\n").map(String.init)
        let i = lines.firstIndex { $0.contains(" probe 5.0 s:") }!
        lines[i] = "1766700005.000 probe 5.0 s: playing=true button=Pause time=95 of 95 seconds total=95.37"
        XCTAssertEqual(EndProbeLog(lines.joined(separator: "\n")).endProblems, ["played again after the stop"])
    }

    /// The stop logged after the last sample: nothing shows it held.
    func testAStopWithNoSampleAfterItFails() {
        let p = EndProbeLog(log(samples: 6, endAt: 6))   // the stop line would come with the seventh sample, which never comes
        XCTAssertEqual(p.endedAt, nil)
        XCTAssertEqual(EndProbeLog(log(samples: 6, endAt: 6) + "1766700009.000 clock reached the end at 95.37 s; stopped\n").endProblems,
                       ["no sample after the stop", "the button reads \"Pause\" at the last sample, not \"Play\""])
    }

    /// A real log: AC1's run of the isolated Debug copy on Plan 9's trailer (the line naming the scratch folder left out).
    func testARealRunPasses() {
        let text = """
        1798267342.133 reel list: 6 reels (bundled 1, examples 2)
        1798267342.135 start: open "The Cabin on the Cliff" with 11 scenes, 76.00 s; speed 1.0x (keep speed false); reading standard
        1798267342.148 reel-at: open "Plan 9 from Outer Space (trailer)" with 2 scenes, 77.70 s; speed 1.0x (keep speed false); reading standard
        1798267342.148 reel-at: seek to 74.70 s
        1798267342.148 reel-play: play from 74.70 s at 1.0x
        1798267342.397 picture: draw house frames 2026 px wide
        1798267342.543 probe 0.5 s: playing=true button=- time=- total=77.70
        1798267343.066 probe 1.0 s: playing=true button=- time=- total=77.70
        1798267343.581 probe 1.5 s: playing=true button=- time=- total=77.70
        1798267344.106 probe 2.0 s: playing=true button=- time=- total=77.70
        1798267344.609 probe 2.5 s: playing=true button=- time=- total=77.70
        1798267345.128 probe 3.0 s: playing=true button=- time=- total=77.70
        1798267345.190 clock reached the end at 77.70 s; stopped
        1798267345.649 probe 3.5 s: playing=false button=- time=- total=77.70
        1798267346.155 probe 4.0 s: playing=false button=- time=- total=77.70
        1798267346.665 probe 4.5 s: playing=false button=- time=- total=77.70
        1798267347.185 probe 5.0 s: playing=false button=- time=- total=77.70
        1798267347.704 probe 5.5 s: playing=false button=- time=- total=77.70
        1798267348.226 probe 6.0 s: playing=false button=- time=- total=77.70
        1798267348.749 probe 6.5 s: playing=false button=- time=- total=77.70
        1798267349.273 probe 7.0 s: playing=false button=- time=- total=77.70
        1798267349.795 probe 7.5 s: playing=false button=- time=- total=77.70
        1798267350.309 probe 8.0 s: playing=false button=- time=- total=77.70
        1798267350.398 probe: window shot 2560x1600
        1798267350.398 probe done
        """
        let p = EndProbeLog(text)
        XCTAssertEqual(p.samples.count, 16)
        XCTAssertEqual(p.endedAt, 77.70)
        XCTAssertEqual(p.endProblems, [])
        XCTAssertFalse(p.controlsRead)                    // the app was started from a shell: its controls read "-"
    }

    func testAnEmptyLogFails() {
        XCTAssertEqual(EndProbeLog("").endProblems, ["the probe did not finish (no \"probe done\")", "no probe lines"])
    }

    /// Other lines in the log (the shelf, the reel list, the window shot) are not samples.
    func testOtherLinesAreIgnored() {
        let p = EndProbeLog("1.0 reel list: 9 reels (bundled 2, examples 3)\n1.1 probe: window shot 10x10\n1.2 isolated: defaults x, store y; nothing is saved\n")
        XCTAssertEqual(p.samples, [])
        XCTAssertNil(p.endedAt)
        XCTAssertFalse(p.done)
    }
}
