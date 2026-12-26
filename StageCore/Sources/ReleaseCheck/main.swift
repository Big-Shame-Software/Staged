// ReleaseCheck: readers for scripts/release-checks.sh (AC1, D-0081). Each verb reads a log or file the runner made and
// prints one verdict line; it opens no window and touches no settings.
//   ReleaseCheck probe <log>    the Debug app's --end-probe log: did the reel play to its end and stop there?
// Exit 0 on a pass, 1 on a fail, 2 on a usage error.
import Foundation
import StageCore

let args = CommandLine.arguments
func usage() -> Never {
    FileHandle.standardError.write(Data("usage: ReleaseCheck probe <log>\n".utf8)); exit(2)
}
guard args.count == 3, args[1] == "probe" else { usage() }
guard let text = try? String(contentsOfFile: args[2], encoding: .utf8) else {
    print("probe: FAIL: cannot read \(args[2])"); exit(1)
}
let log = EndProbeLog(text)
let problems = log.endProblems
if problems.isEmpty, let end = log.endedAt {
    print("probe: PASS: played, stopped at \(String(format: "%.2f", end)) s of \(String(format: "%.2f", log.samples.last!.total)) s; \(log.samples.count) samples\(log.controlsRead ? "; Play button and scrub bar agree" : "; the Play button and scrub bar were not readable, so not checked")")
    exit(0)
}
print("probe: FAIL: " + problems.joined(separator: "; "))
exit(1)
