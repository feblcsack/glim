// SPDX-License-Identifier: GPL-3.0-or-later
// The desk: a quick timer with a goal, a stopwatch, quick notes that can float on the desktop, and the care
// reminders (water, eyes, a stretch, a word when it is late). After Lumi's Timer, Notes and "Looking after you".

import AppKit
import Combine
import SwiftUI

// MARK: Quick timer and stopwatch

final class QuickTimer: ObservableObject {
    @Published private(set) var endsAt: Date?
    @Published private(set) var pausedLeft: TimeInterval?
    @Published private(set) var total: TimeInterval = 0
    @Published var goal = ""
    /// When one finished, with its goal, for the cheer and the alert.
    @Published private(set) var finished: (at: Date, goal: String)?
    private var tick: Timer?

    var running: Bool { endsAt != nil }
    var active: Bool { endsAt != nil || pausedLeft != nil }

    var left: TimeInterval {
        if let endsAt { return max(0, endsAt.timeIntervalSinceNow) }
        return pausedLeft ?? 0
    }

    var level: Double { total > 0 ? 1 - left / total : 0 }

    func start(seconds: TimeInterval) {
        guard seconds > 0 else { return }
        total = seconds
        pausedLeft = nil
        endsAt = Date().addingTimeInterval(seconds)
        watch()
    }

    func toggle() {
        if let endsAt {
            pausedLeft = max(0, endsAt.timeIntervalSinceNow)
            self.endsAt = nil
        } else if let pausedLeft {
            endsAt = Date().addingTimeInterval(pausedLeft)
            self.pausedLeft = nil
            watch()
        }
    }

    func stop() {
        endsAt = nil
        pausedLeft = nil
        tick?.invalidate()
    }

    func add(minutes: Double) {
        if let endsAt { self.endsAt = endsAt.addingTimeInterval(minutes * 60); total += minutes * 60 }
        else if let pausedLeft { self.pausedLeft = pausedLeft + minutes * 60; total += minutes * 60 }
    }

    private func watch() {
        tick?.invalidate()
        tick = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, let endsAt = self.endsAt else { return }
            self.objectWillChange.send()
            if endsAt <= .now {
                self.endsAt = nil
                self.tick?.invalidate()
                self.finished = (.now, self.goal)
                self.goal = ""
            }
        }
    }
}

final class Stopwatch: ObservableObject {
    @Published private(set) var startedAt: Date?
    @Published private(set) var banked: TimeInterval = 0
    @Published private(set) var laps: [TimeInterval] = []
    private var tick: Timer?

    var running: Bool { startedAt != nil }
    var elapsed: TimeInterval { banked + (startedAt.map { Date().timeIntervalSince($0) } ?? 0) }

    func toggle() {
        if let startedAt {
            banked += Date().timeIntervalSince(startedAt)
            self.startedAt = nil
            tick?.invalidate()
        } else {
            // No clock here: the page counts with a timeline of its own, so the rest of Cove is left alone.
            startedAt = .now
        }
    }

    func lap() { if running { laps.insert(elapsed, at: 0) } }

    func reset() {
        tick?.invalidate()
        startedAt = nil
        banked = 0
        laps = []
    }
}

// MARK: Notes

struct QuickNote: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var color: String = "#FFE38A"
    var updated = Date()
    var title: String {
        let first = text.split(separator: "\n").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
        return first.isEmpty ? "Untitled note" : first
    }
}

final class NotesStore: ObservableObject {
    static let colours = ["#FFE38A", "#BFF3E0", "#CFE6FF", "#FFD3E2", "#E3D9FF", "#FFD8C2"]

    @Published var notes: [QuickNote] = Store.loadCodable("notes.json", as: [QuickNote].self) ?? [] {
        didSet { Store.saveCodable("notes.json", notes) }
    }
    private var windows: [UUID: NSPanel] = [:]

    @discardableResult
    func add(_ text: String = "") -> QuickNote {
        let note = QuickNote(text: text, color: Self.colours[notes.count % Self.colours.count])
        notes.insert(note, at: 0)
        return note
    }

    func update(_ id: UUID, text: String) {
        guard let i = notes.firstIndex(where: { $0.id == id }), notes[i].text != text else { return }
        notes[i].text = text
        notes[i].updated = .now
    }

    func recolour(_ id: UUID) {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { return }
        let next = (Self.colours.firstIndex(of: notes[i].color) ?? -1) + 1
        notes[i].color = Self.colours[next % Self.colours.count]
    }

    func delete(_ id: UUID) {
        notes.removeAll { $0.id == id }
        windows[id]?.close()
        windows[id] = nil
    }

    func isFloating(_ id: UUID) -> Bool { windows[id] != nil }

    /// Floats the note on the desktop, above other windows, like a sticky note; again to fold it back.
    func toggleFloat(_ id: UUID) {
        if let panel = windows[id] {
            panel.close()
            windows[id] = nil
            objectWillChange.send()
            return
        }
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 260, height: 220),
                            styleMask: [.titled, .closable, .resizable, .nonactivatingPanel, .utilityWindow, .fullSizeContentView],
                            backing: .buffered, defer: false)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: FloatingNote(store: self, id: id))
        if let screen = NSScreen.main {
            let n = CGFloat(windows.count)
            panel.setFrameOrigin(NSPoint(x: screen.visibleFrame.maxX - 300 - n * 24, y: screen.visibleFrame.maxY - 280 - n * 24))
        }
        panel.orderFrontRegardless()
        windows[id] = panel
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: panel, queue: .main) { [weak self] _ in
            self?.windows[id] = nil
            self?.objectWillChange.send()
        }
        objectWillChange.send()
    }
}

/// A note floating on the desktop: paper in its own colour, the text editable in place.
struct FloatingNote: View {
    @ObservedObject var store: NotesStore
    let id: UUID
    @State private var text = ""

    var body: some View {
        let note = store.notes.first { $0.id == id }
        let paper = Color(hex: note?.color ?? "#FFE38A")
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { store.recolour(id) } label: { Image(systemName: "paintpalette") }
                    .buttonStyle(.plain).help("Change the colour")
                Button { store.toggleFloat(id) } label: { Image(systemName: "pin.slash") }
                    .buttonStyle(.plain).help("Fold it back into the island")
            }
            .font(.system(size: 12))
            .foregroundStyle(Color.black.opacity(0.5))
            .padding(.horizontal, 12).padding(.top, 8)
            TextEditor(text: $text)
                .font(CoveType.ui(14))
                .scrollContentBackground(.hidden)
                .foregroundStyle(Color.black.opacity(0.85))
                .padding(.horizontal, 8).padding(.bottom, 8)
        }
        .background(paper)
        .onAppear { text = note?.text ?? "" }
        .onChange(of: text) { store.update(id, text: $0) }
    }
}

// MARK: Habits

struct Habit: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    /// The days it was done, as yyyy-MM-dd.
    var days: [String] = []
}

final class HabitsStore: ObservableObject {
    @Published var habits: [Habit] = Store.loadCodable("habits.json", as: [Habit].self)
        ?? [Habit(name: "Water"), Habit(name: "Walk"), Habit(name: "Read")] {
        didSet { Store.saveCodable("habits.json", habits) }
    }

    static func key(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    func doneToday(_ h: Habit) -> Bool { h.days.contains(Self.key(.now)) }

    func toggle(_ h: Habit) {
        guard let i = habits.firstIndex(of: h) else { return }
        let today = Self.key(.now)
        if habits[i].days.contains(today) { habits[i].days.removeAll { $0 == today } }
        else { habits[i].days.append(today) }
    }

    /// Days in a row up to today (or yesterday, when today is not done yet).
    func streak(_ h: Habit) -> Int {
        let set = Set(h.days)
        var day = Date()
        if !set.contains(Self.key(day)) { day = Calendar.current.date(byAdding: .day, value: -1, to: day)! }
        var n = 0
        while set.contains(Self.key(day)) {
            n += 1
            day = Calendar.current.date(byAdding: .day, value: -1, to: day)!
        }
        return n
    }

    func add(_ name: String) { habits.append(Habit(name: name)) }
    func remove(_ h: Habit) { habits.removeAll { $0.id == h.id } }
}

// MARK: Care

/// Water, eyes, stretching and a word when it is late: each on its own interval (0 turns one off), counted only
/// while you are at the computer, and never during a call, a presentation or Do Not Disturb.
final class CareService {
    var onCare: ((String, String, GlimMood) -> Void)?
    private var last: [String: Date] = [:]
    private var activeMinutes: [String: Double] = [:]
    private var saidLate: Date?

    func start() {
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.minute() }
    }

    private func minute() {
        let s = Settings.shared
        guard !s.doNotDisturb else { return }
        // Away from the computer for more than five minutes: that was a break already.
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        if idle > 300 { activeMinutes = [:]; return }
        let kinds: [(String, Int, String, String, GlimMood)] = [
            ("water", s.careWater, "A sip of water", "It has been a while since the last one", .drink),
            ("eyes", s.careEyes, "Rest your eyes", "Look at something far away for 20 seconds", .sleepy),
            ("stretch", s.careStretch, "Stretch break", "Stand up, roll your shoulders, look away from the screen", .cheer),
        ]
        for (kind, every, title, detail, mood) in kinds where every > 0 {
            activeMinutes[kind, default: 0] += 1
            if activeMinutes[kind, default: 0] >= Double(every) {
                activeMinutes[kind] = 0
                onCare?(title, detail, mood)
                return
            }
        }
        let hour = Calendar.current.component(.hour, from: .now)
        if s.careLate, (0...3).contains(hour), saidLate.map({ Date().timeIntervalSince($0) > 4 * 3600 }) ?? true {
            saidLate = .now
            onCare?("Late one tonight", "Whatever is left will still be there tomorrow", .sleepy)
        }
    }
}
