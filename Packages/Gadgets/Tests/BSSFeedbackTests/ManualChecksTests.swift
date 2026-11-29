import Foundation
import Testing
import BSSFeedback

struct ManualChecksTests {
    let sample = """
    # Manual checks

    Intro text.

    ## 1. Sandbox session

    - [ ] **Rating still saves** (added 2026-11-10)
      - Do: rate a movie.
      - Look for: it saves.
    - [x] **Import works** (added 2026-11-10)

    ## Done

    - [x] Old one
    """

    @Test func parsesSectionsTitlesDetailsAndBoxes() {
        let m = ManualChecks(text: sample)
        #expect(m.checks.count == 3)
        #expect(m.checks[0].section == "1. Sandbox session")
        #expect(m.checks[0].title == "Rating still saves (added 2026-11-10)")
        #expect(m.checks[0].details == "- Do: rate a movie.\n- Look for: it saves.")
        #expect(!m.checks[0].done)
        #expect(m.checks[1].done)
        #expect(m.checks[2].section == "Done")
    }

    @Test func tickingRewritesOnlyTheBox() throws {
        let m = ManualChecks(text: sample)
        let ticked = try #require(m.setting(line: m.checks[0].line, done: true))
        #expect(ticked.checks[0].done)
        #expect(ticked.text == sample.replacingOccurrences(of: "- [ ] **Rating", with: "- [x] **Rating"))
        #expect(m.setting(line: 0, done: true) == nil)
    }

    @Test func addingGoesAboveDone() {
        let m = ManualChecks(text: sample).adding(title: "New thing", today: Date(timeIntervalSince1970: 0))
        let new = m.checks.first { $0.title.hasPrefix("New thing") }
        #expect(new?.section == "New")
        #expect(new?.title == "New thing (added 1970-01-01)")
        #expect(m.checks.last?.section == "Done")
        // A second add joins the same New group.
        let again = m.adding(title: "Another")
        #expect(again.checks.filter { $0.section == "New" }.count == 2)
    }

    @Test func renewalsAndAbandonedAreNotTheNewOrDoneGroups() {
        let text = """
        # Manual checks

        ## Renewals

        - [ ] Renew the licence

        ## Abandoned

        - [x] Old idea
        """
        let m = ManualChecks(text: text).adding(title: "Fresh", today: Date(timeIntervalSince1970: 0))
        // No real "New" group existed, so one was created rather than adding into Renewals or Abandoned.
        #expect(m.checks.first { $0.title.hasPrefix("Fresh") }?.section == "New")
        #expect(m.checks.filter { $0.section == "Renewals" }.count == 1)
        #expect(m.checks.filter { $0.section == "Abandoned" }.count == 1)
    }

    @Test func numberedNewAndDoneHeadingsStillMatch() {
        let text = """
        ## 3. New

        - [ ] First

        ## 4. Done

        - [x] Finished
        """
        let m = ManualChecks(text: text).adding(title: "Second", today: Date(timeIntervalSince1970: 0))
        #expect(m.checks.filter { $0.section == "3. New" }.count == 2)
        let moved = ManualChecks(text: text).movingTickedToDone()
        #expect(moved.checks.count == 2)
    }

    @Test func movingTickedToDoneMovesBlocksAndStampsThem() {
        let text = """
        ## 1. Sandbox

        - [x] **Import works** (added 2026-11-10)
          - Do: import a CSV.
        - [ ] **Rating saves** (added 2026-11-10)

        ## Done

        - [x] Old one
        """
        let m = ManualChecks(text: text)
        #expect(m.tickedOutsideDone == 1)
        let moved = m.movingTickedToDone(today: Date(timeIntervalSince1970: 0))
        #expect(moved.tickedOutsideDone == 0)
        // The ticked check, with its detail line, now sits at the end of Done, stamped.
        let done = moved.checks.filter { $0.section == "Done" }
        #expect(done.map(\.title) == ["Old one", "Import works (added 2026-11-10) (done 1970-01-01)"])
        #expect(done.last?.details == "- Do: import a CSV.")
        // The unticked check stayed in its group.
        #expect(moved.checks.first { $0.title.hasPrefix("Rating") }?.section == "1. Sandbox")
    }

    @Test func movingWithoutDoneGroupCreatesOne() {
        let text = """
        ## New

        - [x] Only one
        """
        let moved = ManualChecks(text: text).movingTickedToDone(today: Date(timeIntervalSince1970: 0))
        #expect(moved.checks.map(\.section) == ["Done"])
        #expect(moved.text.hasSuffix("- [x] Only one (done 1970-01-01)\n"))
    }

    @Test func templateRoundTrip() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "mc-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        #expect(try ManualChecksFile.read(in: folder) == nil)
        let m = ManualChecks(text: ManualChecks.template(appName: "Demo")).adding(title: "Try it")
        try ManualChecksFile.write(m, in: folder)
        let back = try #require(try ManualChecksFile.read(in: folder))
        #expect(back.checks.map(\.section) == ["New"])
    }
}
