import Foundation

/// Minutes since the last logged line, once it reaches 30. Nil when there is
/// nothing to say: no log yet today, or less than 30 minutes have passed.
public func unloggedMinutes(lastLogged: Date?, now: Date, calendar: Calendar = .current) -> Int? {
    guard let last = lastLogged, calendar.isDate(last, inSameDayAs: now) else { return nil }
    let minutes = Int(now.timeIntervalSince(last) / 60)
    return minutes >= 30 ? minutes : nil
}

extension DailyLog {
    /// Writes `last touched.md`: each linked item in the year note's redclub, with
    /// the last daily note that linked it. Returns false if no year note was found.
    @discardableResult
    public func writeLastTouched(today: Date) throws -> Bool {
        let fm = FileManager.default
        let notosur = vault.appendingPathComponent("notosur")
        let yearNotes = ((try? fm.contentsOfDirectory(at: notosur, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "md" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        var found: (name: String, items: [String])?
        for url in yearNotes {
            let items = Self.redItems(in: try String(contentsOf: url, encoding: .utf8))
            if let items { found = (url.deletingPathExtension().lastPathComponent, items); break }
        }
        guard let year = found else { return false }

        let dailyDir = vault.appendingPathComponent("datodine")
        var days: [(name: String, text: String)] = []
        for url in ((try? fm.contentsOfDirectory(at: dailyDir, includingPropertiesForKeys: nil)) ?? []) where url.pathExtension == "md" {
            days.append((url.deletingPathExtension().lastPathComponent, try String(contentsOf: url, encoding: .utf8)))
        }
        days.sort { $0.name < $1.name }

        var lines = ["# last touched", "", "[[Home]] · [[\(year.name)]]", "",
                     "This year's redclub, with the last daily note that links each item. Mahdi rewrites this page; change the list in the year note.", ""]
        for item in year.items {
            guard let target = Self.firstLink(in: item) else {
                lines.append("- \(item) — add a [[link]] to track"); continue
            }
            let pattern = "\\[\\[" + NSRegularExpression.escapedPattern(for: target) + "(\\]\\]|\\||#)"
            if let day = days.last(where: { $0.text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil }) {
                lines.append("- \(item) — [[\(day.name)]] · \(ago(day.name, today: today))")
            } else {
                lines.append("- \(item) — not in a daily note yet")
            }
        }
        let output = lines.joined(separator: "\n") + "\n"
        let path = vault.appendingPathComponent("last touched.md")
        if (try? String(contentsOf: path, encoding: .utf8)) != output {
            try output.write(to: path, atomically: true, encoding: .utf8)
        }
        return true
    }

    /// The `- item` lines under a redclub heading, or nil if the note has none.
    static func redItems(in text: String) -> [String]? {
        var inRed = false, seen = false
        var items: [String] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let heading = line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces).lowercased()
            if heading == "redclub" { inRed = true; seen = true; continue }
            if ["blueclub", "whiteclub", "goldclub"].contains(heading) || (line.hasPrefix("#") && inRed) { inRed = false; continue }
            guard inRed, line.hasPrefix("- ") else { continue }
            var item = String(line.dropFirst(2))
            for box in ["[ ] ", "[x] ", "[X] "] where item.hasPrefix(box) { item = String(item.dropFirst(4)) }
            if !item.isEmpty { items.append(item) }
        }
        return seen ? items : nil
    }

    static func firstLink(in item: String) -> String? {
        guard let open = item.range(of: "[["), let close = item.range(of: "]]", range: open.upperBound..<item.endIndex) else { return nil }
        let inner = item[open.upperBound..<close.lowerBound]
        let target = inner.split(whereSeparator: { $0 == "|" || $0 == "#" }).first.map(String.init) ?? ""
        return target.isEmpty ? nil : target
    }

    private func ago(_ name: String, today: Date) -> String {
        let cal = Calendar.current
        let parts = name.split(separator: "·").compactMap { Int($0) }
        guard parts.count == 2, let date = cal.date(from: DateComponents(year: 2000 + parts[0], month: 1, day: parts[1])),
              let days = cal.dateComponents([.day], from: date, to: cal.startOfDay(for: today)).day else { return "" }
        return days <= 0 ? "today" : days == 1 ? "1 day ago" : "\(days) days ago"
    }
}
