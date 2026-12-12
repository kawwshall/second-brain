import SwiftUI
import AppKit
import MahdiCore

/// The timer's display name, set when the app is built (default Mahdi).
let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Mahdi"

struct Session: Codable {
    var phase = "ready"
    var deadline: Date?
    var started: Date?
    var topic = ""
    var opening = ""
    var update = ""
    var closing = ""
    var noteID = UUID().uuidString
    var noteDate = Date()
    var noteHasTimestamp: Bool?
    var lapID = UUID().uuidString
    var lastLogged: Date?
    var focusEnd: Date?
    var breakSeconds: Double?
}

@MainActor final class Model: ObservableObject {
    @Published var s: Session
    @Published var now = Date()
    @Published var error = ""
    @Published var saved = ""
    @Published var vault: URL?
    var log: DailyLog? { vault.map { DailyLog(vault: $0) } }
    let configURL: URL
    let stateURL: URL
    var timer: Timer?
    var pending: Task<Void, Never>?
    private var lastReportCheck: Date?
    private var lastTouchedRefresh: Date?
    @Published var reportStatus = ""
    @Published private(set) var reporting = false
    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("SecondBrainPomodoro")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        stateURL = dir.appendingPathComponent("session.json")
        configURL = dir.appendingPathComponent("config.json")
        if let data = try? Data(contentsOf: configURL),
           let path = try? JSONDecoder().decode(String.self, from: data) {
            vault = URL(fileURLWithPath: path)
        }
        s = (try? JSONDecoder().decode(Session.self, from: Data(contentsOf: stateURL))) ?? Session()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in Task { @MainActor in self?.tick() } }
        if s.noteHasTimestamp == nil { s.noteHasTimestamp = !s.update.isEmpty }
        if vault != nil { _ = flush(); refreshTouched() }
        tick()
    }
    /// Minutes unlogged, shown only while ready and the Mac is actually in use.
    var nudge: Int? {
        guard s.phase == "ready", vault != nil,
              CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!) < 300 else { return nil }
        return unloggedMinutes(lastLogged: s.lastLogged, now: now)
    }
    func refreshTouched(announce: Bool = false) {
        guard let log else { return }
        do {
            let ok = try log.writeLastTouched(today: Date())
            if announce { reportStatus = ok ? "Last touched updated." : "No year note with a redclub list found in notosur." }
        } catch { if announce { reportStatus = "Last touched could not be saved: \(error.localizedDescription)" } }
    }
    var remaining: Int { max(0, Int(ceil((s.deadline ?? now).timeIntervalSince(now)))) }
    var clock: String { String(format: "%02d:%02d", remaining / 60, remaining % 60) }
    func persist() {
        do { try JSONEncoder().encode(s).write(to: stateURL, options: .atomic) }
        catch { self.error = "Could not save session: \(error.localizedDescription)" }
    }
    @discardableResult func record(_ id: String, _ date: Date, _ text: String) -> Bool {
        guard let log, let vault, FileManager.default.fileExists(atPath: vault.path) else {
            error = "Choose an available Obsidian vault first."; return false
        }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { error = ""; return true }
        do { try log.write(id: id, date: date, text: text); error = ""; saved = "Saved to \(log.dateName(date))"; s.lastLogged = Date(); return true }
        catch { self.error = "Could not write daily note: \(error.localizedDescription)"; return false }
    }
    func start() {
        let date = Date()
        let deadline = date.addingTimeInterval(25 * 60)
        let id = UUID().uuidString
        guard record(id + "-start", date, s.opening),
              saveTiming(id: id, start: date, end: deadline) else { return }
        s.lapID = id
        s.started = date; s.deadline = deadline; s.phase = "focus"
        s.update = ""; s.closing = ""; s.noteID = UUID().uuidString; s.noteDate = date; s.noteHasTimestamp = false
        now = date; persist()
    }
    func tick() {
        now = Date()
        if let deadline = s.deadline, now >= deadline {
            if s.phase == "focus" {
                if let start = s.started, !saveTiming(id: s.lapID, start: start, end: deadline) { return }
                s.focusEnd = deadline
                s.phase = "closing"; NSSound(named: "Glass")?.play(); NSApp.activate(ignoringOtherApps: true)
            }
            else if s.phase == "break" { s.phase = "ready"; s.opening = ""; NSSound(named: "Glass")?.play(); NSApp.activate(ignoringOtherApps: true) }
            s.deadline = nil; persist()
        }
        checkReports(at: now)
    }
    func changed() {
        if s.noteHasTimestamp != true, !s.update.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            s.noteDate = Date()
            s.noteHasTimestamp = true
        }
        persist(); pending?.cancel()
        pending = Task { try? await Task.sleep(nanoseconds: 800_000_000); guard !Task.isCancelled else { return }; flush() }
    }
    @discardableResult func flush() -> Bool {
        guard !s.update.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return true }
        return record(s.noteID, s.noteDate, s.update)
    }
    func newNote() {
        guard flush() else { return }; s.update = ""; s.noteID = UUID().uuidString; s.noteDate = Date(); s.noteHasTimestamp = false; persist()
    }
    func finish() {
        pending?.cancel()
        guard flush() else { return }
        if let start = s.started, let deadline = s.deadline {
            let end = min(Date(), deadline)
            guard saveTiming(id: s.lapID, start: start, end: end) else { return }
            s.focusEnd = end
        }
        s.phase = "closing"; s.deadline = nil; persist()
    }

    private func saveTiming(id: String, start: Date, end: Date, isBreak: Bool = false) -> Bool {
        guard let log else { return false }
        do {
            try log.saveTiming(id: id, timing: LapTiming(start: start, end: end, isBreak: isBreak))
            return true
        } catch {
            self.error = "Could not save lap timing: \(error.localizedDescription)"
            return false
        }
    }

    private func checkReports(at date: Date) {
        let calendar = Calendar.current
        // Keep `last touched` current through the day, without needing a report.
        if let last = lastTouchedRefresh, date.timeIntervalSince(last) < 1800 {} else { lastTouchedRefresh = date; refreshTouched() }
        // Nightly report in the daily note is opt-in: `defaults write local.kaushal.secondbrainlaps mahdiNightlyReport -bool true`.
        guard UserDefaults.standard.bool(forKey: "mahdiNightlyReport") else { return }
        guard !reporting, let log, let minute = calendar.dateInterval(of: .minute, for: date)?.start,
              minute != lastReportCheck else { return }
        lastReportCheck = minute
        let today = calendar.startOfDay(for: date)
        let key = "dailyReportCursor:" + log.vault.standardizedFileURL.path
        let defaults = UserDefaults.standard
        let day = min(defaults.object(forKey: key) as? Date ?? today, today)
        defaults.set(day, forKey: key)
        let deadline = calendar.date(bySettingHour: 23, minute: 59, second: 0, of: today)
        let dueTonight = deadline.map { date >= $0 } ?? false
        guard day < today || dueTonight else { return }

        runReport {
            var pendingDay = day
            while pendingDay < today {
                guard let next = calendar.date(byAdding: .day, value: 1, to: pendingDay) else { return }
                try await self.writeReport(log, for: pendingDay, through: next)
                pendingDay = next
                defaults.set(pendingDay, forKey: key)
            }
            if dueTonight { try await self.writeReport(log, for: today, through: date) }
        }
    }

    func reportToday() {
        guard !reporting, let log, flush() else { return }
        let date = Date()
        runReport {
            try await self.writeReport(log, for: date, through: date)
        }
    }

    private func runReport(_ work: @escaping @MainActor () async throws -> Void) {
        reporting = true
        reportStatus = "Writing focus report…"
        Task {
            defer { reporting = false }
            do { try await work() }
            catch { reportStatus = "Daily report could not be saved: \(error.localizedDescription)" }
        }
    }

    private func writeReport(_ log: DailyLog, for date: Date, through cutoff: Date) async throws {
        guard let source = try log.reportSource(for: date, through: cutoff) else {
            reportStatus = "Add a timestamped note or start a lap first."
            return
        }
        var summary: [String]?
        var detail = ReportAI.status
        var dropped = 0
        // The on-device AI summary is opt-in: `defaults write local.kaushal.secondbrainlaps mahdiUseAI -bool true`.
        let useAI = UserDefaults.standard.bool(forKey: "mahdiUseAI")
        if useAI {
            do {
                if let result = try await ReportAI.summarize(source) {
                    dropped = result.dropped
                    if result.lines.isEmpty {
                        if detail == "On-device AI is ready." { detail = "AI lines did not match your notes." }
                    } else { summary = result.lines }
                } else if detail == "On-device AI is ready." {
                    detail = "AI returned no summary."
                }
            } catch {
                detail = "On-device AI couldn’t summarize this log."
            }
        }
        if try log.writeReport(for: date, through: cutoff, summary: summary, source: source,
                               notice: useAI && summary == nil ? "Basic report — \(detail)" : nil) {
            let method = summary == nil ? "Basic report" : "AI report"
            reportStatus = "\(method) saved to \(log.dateName(date))."
            if summary == nil, useAI { reportStatus += " " + detail }
            else if dropped > 0 { reportStatus += " \(dropped) AI line(s) left out: your notes didn’t back them up." }
        }
        refreshTouched()
    }
    func closeLap() {
        guard flush() else { return }
        let date = Date()
        let length = s.started.flatMap { start in s.focusEnd.map { breakSeconds(focused: $0.timeIntervalSince(start)) } } ?? 300
        let breakEnd = date.addingTimeInterval(length)
        guard record(s.lapID + "-end", date, s.closing),
              saveTiming(id: s.lapID + "-break", start: date, end: breakEnd, isBreak: true) else { return }
        s.phase = "break"; s.deadline = breakEnd; s.breakSeconds = length; s.update = ""; s.noteID = UUID().uuidString; s.noteDate = date; s.noteHasTimestamp = false; now = date; persist()
    }
    func chooseVault() {
        guard !reporting else { return }
        guard s.phase == "ready" || vault == nil else {
            error = "Finish the lap and break before switching vaults."; return
        }
        let picker = NSOpenPanel()
        picker.title = "Choose your Obsidian vault"
        picker.prompt = "Connect vault"
        picker.canChooseDirectories = true; picker.canChooseFiles = false
        picker.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard picker.runModal() == .OK, let selected = picker.url else { return }
        do {
            try JSONEncoder().encode(selected.path).write(to: configURL, options: .atomic)
            vault = selected; error = ""; saved = "Vault connected"
            lastReportCheck = nil
            refreshTouched()
            checkReports(at: Date())
        } catch { self.error = "Could not save vault setting: \(error.localizedDescription)" }
    }
    func openDaily() {
        guard let log else { chooseVault(); return }
        let file = log.file(Date())
        if FileManager.default.fileExists(atPath: file.path) { NSWorkspace.shared.open(file) }
        else { error = "Today's note will be created when you log your first note." }
    }
}

struct ContentView: View {
    @EnvironmentObject var m: Model
    @State private var notes = false
    var title: String { m.s.phase == "focus" ? "focus" : m.s.phase == "break" ? "break" : m.s.phase == "closing" ? "lap done" : "ready" }
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().stroke(.secondary.opacity(0.2), lineWidth: 3)
                Circle().trim(from: 0, to: m.s.phase == "focus" ? CGFloat(m.remaining) / 1500 : m.s.phase == "break" ? CGFloat(m.remaining) / CGFloat(m.s.breakSeconds ?? 300) : 1)
                    .stroke(m.s.phase == "break" ? Color.green : Color.orange, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                Image(systemName: m.s.phase == "break" ? "leaf" : "timer").font(.system(size: 15))
            }.frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text(m.s.phase == "focus" || m.s.phase == "break" ? m.clock : m.s.phase == "ready" ? "25:00" : "00:00").font(.system(size: 25, weight: .medium, design: .rounded)).monospacedDigit()
                Text(!m.error.isEmpty ? "save failed" : m.nudge.map { "\($0)m unlogged" } ?? title).font(.system(size: 10))
                    .foregroundStyle(!m.error.isEmpty ? Color.red : m.nudge != nil ? .orange : .secondary)
            }
            Spacer(minLength: 0)
            Button { notes.toggle() } label: { Image(systemName: m.s.phase == "ready" ? "play.fill" : "square.and.pencil").frame(width: 25, height: 30) }.buttonStyle(.plain).help("Open notes and lap controls")
                .popover(isPresented: $notes, arrowEdge: .top) { notePanel }
        }.padding(.horizontal, 16).frame(width: 240, height: 70)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        .onChange(of: m.s.phase) { _, phase in if phase == "closing" { notes = true } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in _ = m.flush(); m.persist() }
        .onChange(of: m.s.update) { _, _ in m.changed() }
        .onChange(of: m.s.opening) { _, _ in m.persist() }
        .onChange(of: m.s.closing) { _, _ in m.persist() }
    }
    var notePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text(title).font(.headline); Spacer(); Button { m.openDaily() } label: { Image(systemName: "book") }; Button { notes = false } label: { Image(systemName: "xmark") } }.buttonStyle(.plain)
            if m.vault == nil {
                Text("Connect your Obsidian vault to save lap notes.").font(.callout)
                Button("Choose vault…", action: m.chooseVault).buttonStyle(.borderedProminent)
            } else if m.s.phase == "ready" {
                editor("Starting note", text: $m.s.opening)
                Button("Start lap", action: { m.start(); if m.error.isEmpty { notes = false } }).buttonStyle(.borderedProminent)
            } else if m.s.phase == "focus" || m.s.phase == "closing" {
                editor("Note · autosaves", text: $m.s.update)
                HStack { Button("New note", action: m.newNote); Spacer(); if m.s.phase == "focus" { Button("Finish…", action: m.finish) } }
                if m.s.phase == "closing" {
                    editor("Closing note", text: $m.s.closing)
                    Button("Save & take break", action: { m.closeLap(); if m.error.isEmpty { notes = false } }).buttonStyle(.borderedProminent)
                }
            } else { Text("Five minutes to breathe.").foregroundStyle(.secondary) }
            if !m.error.isEmpty { Text(m.error).font(.caption).foregroundStyle(.red); Button("Retry") { _ = m.flush() } }
            else if !m.saved.isEmpty { Text(m.saved).font(.caption2).foregroundStyle(.secondary) }
        }.padding(16).frame(width: 280)
    }
    func editor(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) { Text(title).font(.caption).foregroundStyle(.secondary); TextEditor(text: text).font(.system(size: 13)).frame(height: 70).padding(5).overlay(RoundedRectangle(cornerRadius: 6).stroke(.secondary.opacity(0.25))) }
    }
}

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
@MainActor final class PanelHost: NSObject, NSApplicationDelegate {
    static var panel: NSPanel?
    static let model = Model()
    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = FloatingPanel(contentRect: NSRect(x: 0, y: 0, width: 240, height: 70), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = appName
        panel.isFloatingPanel = true; panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true; panel.hidesOnDeactivate = false
        panel.backgroundColor = .clear; panel.isOpaque = false; panel.hasShadow = true
        panel.contentView = NSHostingView(rootView: ContentView().environmentObject(Self.model))
        if let screen = NSScreen.main { let frame = screen.visibleFrame; panel.setFrameOrigin(NSPoint(x: frame.maxX - 264, y: frame.minY + 16)) }
        Self.panel = panel; panel.orderFrontRegardless()
    }
    static func show() { panel?.orderFrontRegardless() }
    func applicationWillTerminate(_ notification: Notification) { _ = Self.model.flush(); Self.model.persist() }
}
@main struct PomodoroApp: App {
    @NSApplicationDelegateAdaptor(PanelHost.self) var delegate
    @StateObject var model = PanelHost.model
    var body: some Scene {
        Settings {
            VStack(alignment: .leading, spacing: 12) {
                Text(appName).font(.title2.bold())
                Text(model.vault?.path ?? "No vault connected").font(.caption).textSelection(.enabled)
                Button("Choose vault…", action: model.chooseVault).disabled(model.s.phase != "ready" && model.vault != nil)
                Text(ReportAI.status).font(.caption).foregroundStyle(.secondary)
            }.padding(24).frame(width: 360)
        }
        MenuBarExtra {
            Button("Show \(appName)", action: PanelHost.show)
            Button("Daily note", action: model.openDaily)
            Button("Write today’s focus report", action: model.reportToday).disabled(model.vault == nil || model.reporting)
            Button("Update last touched") { model.refreshTouched(announce: true) }.disabled(model.vault == nil)
            if !model.reportStatus.isEmpty { Text(model.reportStatus) }
            Button("Choose vault…", action: model.chooseVault).disabled(model.s.phase != "ready" && model.vault != nil)
            Divider()
            Button("Quit") { _ = model.flush(); model.persist(); NSApp.terminate(nil) }
        } label: { Text(model.s.phase == "focus" || model.s.phase == "break" ? "◷ \(model.clock)" : "◷ \(appName)") }
    }
}
