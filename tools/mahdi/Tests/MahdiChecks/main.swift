import Foundation
import MahdiCore

enum CheckFailure: Error { case failed(String) }
func expect(_ value: Bool, _ message: String = "check failed") throws {
    guard value else { throw CheckFailure.failed(message) }
}

struct DailyLogChecks {
    private func withVault(_ run: (DailyLog, Date) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        // Noon local time keeps expectations independent of the runner's time zone.
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 4, hour: 12))!
        try run(DailyLog(vault: root), date)
    }
    func testCreatesPlainDailyEntryAndUpdatesWithoutDuplicates() throws {
        try withVault { log, date in
            try expect(log.dateName(date) == "26·308", "personal date")
            try log.write(id: "note", date: date, text: "first draft")
            try log.write(id: "note", date: date, text: "lecture 1\ncontinued!")
            let content = try String(contentsOf: log.file(date), encoding: .utf8)
            try expect(content.contains("12:00 lecture 1 continued!"))
            try expect(!content.contains("first draft"))
            try expect(!content.contains("<!--"))
            try expect(!content.contains("lap note"))
            try expect(content.components(separatedBy: "lecture 1").count == 2, "no duplicate autosaves")
            try expect(content.contains("redclub"))
            try expect(content.range(of: "lecture 1")!.lowerBound < content.range(of: "what got done")!.lowerBound)
        }
    }
    func testPreservesExistingTasksAndUnrelatedText() throws {
        try withVault { log, date in
            try FileManager.default.createDirectory(at: log.file(date).deletingLastPathComponent(), withIntermediateDirectories: true)
            let original = "# 26·308\n\nredclub\n- [ ] my existing task\n\nlogs\n9:00 my own entry\n\nwhat got done / where to start next\nmy summary\n"
            try original.write(to: log.file(date), atomically: true, encoding: .utf8)
            try log.write(id: "one", date: date, text: "new note")
            let content = try String(contentsOf: log.file(date), encoding: .utf8)
            try expect(content.contains("- [ ] my existing task"))
            try expect(content.contains("9:00 my own entry"))
            try expect(content.hasSuffix("my summary\n"))
        }
    }
    func testUserEditedEntryIsPreservedOnLaterAutosave() throws {
        try withVault { log, date in
            try log.write(id: "one", date: date, text: "original")
            let content = try String(contentsOf: log.file(date), encoding: .utf8)
            try content.replacingOccurrences(of: "12:00 original", with: "12:00 edited in Obsidian").write(to: log.file(date), atomically: true, encoding: .utf8)
            try log.write(id: "one", date: date, text: "continued in app")
            let updated = try String(contentsOf: log.file(date), encoding: .utf8)
            try expect(updated.contains("edited in Obsidian"))
            try expect(updated.contains("continued in app"))
        }
    }
    func testCorruptIndexDoesNotOverwriteDailyNote() throws {
        try withVault { log, date in
            try log.write(id: "one", date: date, text: "keep this")
            let original = try Data(contentsOf: log.file(date))
            try Data("invalid json".utf8).write(to: log.vault.appendingPathComponent(".laps-index.json"))
            var rejected = false
            do { try log.write(id: "one", date: date, text: "replacement") } catch { rejected = true }
            try expect(rejected, "corrupt index must reject save")
            try expect(try Data(contentsOf: log.file(date)) == original)
        }
    }
    func testLocalYearBoundaryAndLeapDay() throws {
        try withVault { log, _ in
            let cal = Calendar.current
            try expect(log.dateName(cal.date(from: DateComponents(year: 2028, month: 12, day: 31, hour: 12))!) == "28·366")
            try expect(log.dateName(cal.date(from: DateComponents(year: 2029, month: 1, day: 1, hour: 12))!) == "29·001")
        }
    }
}

let checks = DailyLogChecks()
try checks.testCreatesPlainDailyEntryAndUpdatesWithoutDuplicates()
try checks.testPreservesExistingTasksAndUnrelatedText()
try checks.testUserEditedEntryIsPreservedOnLaterAutosave()
try checks.testCorruptIndexDoesNotOverwriteDailyNote()
try checks.testLocalYearBoundaryAndLeapDay()
print("Passed 5 daily-log checks against temporary vaults.")

func checkDailyReport() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let log = DailyLog(vault: root)
    let calendar = Calendar.current
    let day = calendar.startOfDay(for: Date())
    func time(_ hour: Int, _ minute: Int) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
    }
    let original = """
    # test

    logs
    9:00 trying to fix keyboard
    9:01 fixed keyboard
    9:03 starting invoice matching
    9:04 idea about a timer
    9:15 submitted invoice matching
    9:20 back to invoice matching
    9:25 finished invoice matching
    23:51 had lunch earlier and listened to music

    what got done / where to start next
    - keep this manual bullet
    """
    let path = log.file(day)
    try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
    try original.write(to: path, atomically: true, encoding: .utf8)
    try log.saveTiming(id: "lap", timing: LapTiming(start: time(9, 3), end: time(9, 15)))
    try log.saveTiming(id: "break", timing: LapTiming(start: time(9, 15), end: time(9, 20), isBreak: true))
    try log.saveTiming(id: "overnight", timing: LapTiming(start: time(23, 50), end: time(23, 50).addingTimeInterval(25 * 60)))
    try log.writeReport(for: day, through: time(23, 59))
    try log.writeReport(for: day, through: time(23, 59))
    let contents = try String(contentsOf: path, encoding: .utf8)
    try expect(contents.contains("keyboard — ~1m from notes"), "completion closes estimated task")
    try expect(contents.contains("invoice matching — 12m timed + ~5m from notes"), "repeat groups without double counting")
    try expect(contents.contains("Unidentified focus — 9m timed"), "cutoff clips active lap")
    try expect(contents.contains("fixed keyboard · submitted invoice matching · finished invoice matching"), "completion outcomes")
    try expect(contents.contains("- keep this manual bullet"), "manual summary is preserved")
    try expect(contents.components(separatedBy: "- keyboard —").count == 2, "report is replaced")
    try expect(!contents.contains("timer —"), "asides do not become activities")
    try expect(!contents.contains("listened to music —"), "incidental notes do not label timed laps")
    let source = try log.reportSource(for: day, through: time(23, 59))
    try expect(source?.modelInput.contains("09:00 trying to fix keyboard") == true)
    try log.writeReport(for: day, through: time(23, 59),
                        summary: ["Invoice matching — Submitted the matching work."], source: source)
    let summarized = try String(contentsOf: path, encoding: .utf8)
    try expect(summarized.contains("- Invoice matching — Submitted the matching work."))
    try expect(summarized.contains("Mahdi timer total — 21m 0s"))
    try expect(summarized.contains("- keep this manual bullet"))
    try expect(!summarized.contains("### daily focus"))
    try expect(!summarized.contains("%%"), "report has no markers")
    try expect(!summarized.contains("keyboard —"), "plain previous report is replaced")
    let next = calendar.date(byAdding: .day, value: 1, to: day)!
    try log.writeReport(for: day, through: next)
    let final = try String(contentsOf: path, encoding: .utf8)
    try expect(final.contains("Unidentified focus — 10m timed"), "midnight refresh completes prior day")
    try log.writeReport(for: next, through: next.addingTimeInterval(60 * 60))
    let nextNote = try String(contentsOf: log.file(next), encoding: .utf8)
    try expect(nextNote.contains("Unidentified focus — 15m timed"), "cross-midnight lap splits")
}

try checkDailyReport()
print("Passed daily-report checks against a temporary vault.")

func checkBreakLength() throws {
    try expect(breakSeconds(focused: 25 * 60) == 300, "full lap earns 5 minutes")
    try expect(breakSeconds(focused: 7 * 60) == 120, "7 minutes earns 2")
    try expect(breakSeconds(focused: 3 * 60) == 60, "short lap earns the 1 minute floor")
    try expect(breakSeconds(focused: 0) == 60, "zero focus still floors at 1 minute")
    try expect(breakSeconds(focused: 40 * 60) == 300, "never more than 5 minutes")
}
try checkBreakLength()
print("Passed break-length checks.")

func checkNudgeAndLastTouched() throws {
    let cal = Calendar.current
    let noon = cal.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 12))!
    try expect(unloggedMinutes(lastLogged: nil, now: noon) == nil, "no log yet means no nudge")
    try expect(unloggedMinutes(lastLogged: noon.addingTimeInterval(-29 * 60), now: noon) == nil, "under 30m is quiet")
    try expect(unloggedMinutes(lastLogged: noon.addingTimeInterval(-42 * 60), now: noon) == 42, "30m or more nudges")
    try expect(unloggedMinutes(lastLogged: noon.addingTimeInterval(-20 * 3600), now: noon) == nil, "yesterday's log does not nudge")

    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let fm = FileManager.default
    try fm.createDirectory(at: root.appendingPathComponent("notosur"), withIntermediateDirectories: true)
    try fm.createDirectory(at: root.appendingPathComponent("datodine"), withIntermediateDirectories: true)
    let year = "# this year\n\n## redclub\n- mlp grade — [[MLP project]]\n- [ ] client work — [[Client project|Client]]\n- read the book\n- [[Never touched]]\n\n## blueclub\n- [[Other]]\n"
    try year.write(to: root.appendingPathComponent("notosur/This year.md"), atomically: true, encoding: .utf8)
    try "# 26·318\nworked on [[mlp project]] today\n".write(to: root.appendingPathComponent("datodine/26·318.md"), atomically: true, encoding: .utf8)
    try "# 26·320\n[[Client project]] call\n".write(to: root.appendingPathComponent("datodine/26·320.md"), atomically: true, encoding: .utf8)
    try "# 26·321\nmentions [[Other]] only\n".write(to: root.appendingPathComponent("datodine/26·321.md"), atomically: true, encoding: .utf8)
    let log = DailyLog(vault: root)
    try expect(try log.writeLastTouched(today: noon), "year note found")
    let page = try String(contentsOf: root.appendingPathComponent("last touched.md"), encoding: .utf8)
    try expect(page.contains("[[MLP project]] — [[26·318]] · 3 days ago"), "latest linking day, case-insensitive")
    try expect(page.contains("[[Client project|Client]] — [[26·320]] · 1 day ago"), "alias links count")
    try expect(page.contains("- read the book — add a [[link]] to track"), "unlinked items say so")
    try expect(page.contains("[[Never touched]] — not in a daily note yet"), "untouched item")
    try expect(!page.contains("Other"), "only redclub items are listed")
    let first = try Data(contentsOf: root.appendingPathComponent("last touched.md"))
    try expect(try log.writeLastTouched(today: noon) && (try Data(contentsOf: root.appendingPathComponent("last touched.md"))) == first, "rewrite is stable")
    try expect(try Data(contentsOf: root.appendingPathComponent("notosur/This year.md")) == Data(year.utf8), "year note untouched")
    let empty = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: empty, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: empty) }
    try expect(try DailyLog(vault: empty).writeLastTouched(today: noon) == false, "no year note means no page")
    try expect(!fm.fileExists(atPath: empty.appendingPathComponent("last touched.md").path))
}

try checkNudgeAndLastTouched()
print("Passed unlogged-nudge and last-touched checks against temporary vaults.")

func checkVerifiedSummary() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let log = DailyLog(vault: root)
    let day = Calendar.current.startOfDay(for: Date())
    let path = log.file(day)
    try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
    try """
    # t

    logs
    10:58 want mahdi to write summary with ai support so powered it with apple intelligence
    11:40 turned on apple intelligence, cleared some storage, replying to nikhil
    14:30 submitted genai ga and milestone w codex now mlp milestone
    15:07 codex struggling to improve on mlp rank, trying eda experiments
    15:24 genai rank improved somewhat still trying
    18:29 now learning about inference engineering and kv cache

    what got done / where to start next
    """.write(to: path, atomically: true, encoding: .utf8)
    let source = try log.reportSource(for: day, through: day.addingTimeInterval(86_000))!
    let result = source.verified([
        (["14:30"], "Submitted the GenAI GA and milestone with Codex."),
        (["15:24"], "GenAI rank improved somewhat."),
        (["15:07"], "MLP rank improved."),
        (["11:40"], "Submitted milestone for viva prep."),
        (["18:29"], "Learned about inference engineering and KV cache."),
        (["9:99"], "Learned about inference engineering."),
        ([], "Wrote a long essay about databases."),
    ])
    try expect(result.lines == ["14:30 — Submitted the GenAI GA and milestone with Codex.",
                                "15:24 — GenAI rank improved somewhat.",
                                "18:29 — Learned about inference engineering and KV cache."], "only backed-up lines, in time order: \(result.lines)")
    try expect(result.dropped == 4, "invented outcome, wrong source, bad time, no time are dropped")
    let notice = "Basic report — On-device AI is unavailable."
    try log.writeReport(for: day, through: day.addingTimeInterval(86_000), notice: notice)
    try expect(try String(contentsOf: path, encoding: .utf8).contains("- " + notice), "fallback names its reason")
}

try checkVerifiedSummary()
print("Passed AI-summary verification checks against a temporary vault.")
