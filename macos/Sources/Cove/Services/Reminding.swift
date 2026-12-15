// SPDX-License-Identifier: GPL-3.0-or-later
// Reminders that come before something: how long before an event or a task's deadline Glim speaks up, how she
// does it (a chime, her voice, or quietly), and the extra details a task can carry (deadline, priority).

import Combine
import Foundation

/// How early to be told, in minutes. The chips in the app and the settings offer these.
enum Lead {
    static let choices = [5, 15, 30, 60, 300, 1440]

    static func label(_ minutes: Int) -> String {
        if minutes == 0 { return "At the time" }
        if minutes % 1440 == 0 { return "\(minutes / 1440) day\(minutes == 1440 ? "" : "s")" }
        if minutes % 60 == 0 { return "\(minutes / 60) h" }
        if minutes > 60 { return "\(minutes / 60) h \(minutes % 60) min" }
        return "\(minutes) min"
    }

    /// "in 1 hour", "in 5 minutes", "tomorrow", for the words of a reminder.
    static func phrase(_ minutes: Int) -> String {
        if minutes == 0 { return "now" }
        if minutes < 60 { return "in \(minutes) min" }
        if minutes < 1440 { let h = minutes / 60; return "in \(h) h" + (minutes % 60 > 0 ? " \(minutes % 60) min" : "") }
        let d = minutes / 1440
        return d == 1 ? "tomorrow" : "in \(d) days"
    }
}

struct ReminderPrefs: Codable, Equatable {
    /// How long before an event (or a deadline) Glim tells you, unless the event has its own.
    var leads: [Int] = [15]
    /// "glim" (her voice), "chime" (a bell that repeats), or "off".
    var alarm = "glim"
    /// The minutes the Snooze button waits.
    var snooze = 5
    /// How long a reminder stays out before it folds away on its own.
    var stay = 40
    /// How loud the alarm is, 0...1, on its own: the interface volume and switches do not touch it.
    var volume = 0.8
    /// Extra "before" times the user made, in minutes, kept as chips beside the usual ones.
    var customLeads: [Int] = []
    /// The kinds of reminder whose wide card is off (they show as a small alert): care, calendar, reminders, bottles, timer.
    var narrow: [String] = []

    init() {}
    // Older files lack the newer keys: each falls back to its default.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: Keys.self)
        leads = try c.decodeIfPresent([Int].self, forKey: .leads) ?? [15]
        alarm = try c.decodeIfPresent(String.self, forKey: .alarm) ?? "glim"
        snooze = try c.decodeIfPresent(Int.self, forKey: .snooze) ?? 5
        stay = try c.decodeIfPresent(Int.self, forKey: .stay) ?? 40
        volume = try c.decodeIfPresent(Double.self, forKey: .volume) ?? 0.8
        customLeads = try c.decodeIfPresent([Int].self, forKey: .customLeads) ?? []
        narrow = try c.decodeIfPresent([String].self, forKey: .narrow) ?? []
    }
    private enum Keys: String, CodingKey { case leads, alarm, snooze, stay, volume, customLeads, narrow }
}

final class ReminderCenter: ObservableObject {
    static let shared = ReminderCenter()

    @Published var prefs: ReminderPrefs = Store.loadCodable("reminder-prefs.json", as: ReminderPrefs.self) ?? ReminderPrefs() {
        didSet { Store.saveCodable("reminder-prefs.json", prefs) }
    }
    private var fired: Set<String> = Set(Store.loadCodable("reminders-fired.json", as: [String].self) ?? [])

    /// True the first time a key is asked about, so each reminder is given once.
    func claim(_ key: String) -> Bool {
        guard !fired.contains(key) else { return false }
        fired.insert(key)
        if fired.count > 600 { fired = Set(fired.sorted().suffix(300)) }
        Store.saveCodable("reminders-fired.json", Array(fired))
        return true
    }

    /// Marks something as already told, without telling it (it was too long ago to matter).
    func skip(_ key: String) { _ = claim(key) }
}

// MARK: Tasks' details

struct TaskMeta: Codable, Equatable {
    var deadline: Date?
    /// -1 low, 0 normal, 1 high.
    var priority = 0
    /// Its own "remind me before", in minutes; nil follows the settings.
    var leads: [Int]?
    /// When the deadline was first set: where a task's bar starts on the Calendar's timeline.
    var since: Date?
    /// A to-do planned for a day (no time), so the Calendar shows it there.
    var day: Date?
    /// "deadline" for something added as a deadline that could not go to a calendar: it is shown as one.
    var kind: String?
}

/// What a task carries besides its title: the core's list has none of it, so it is kept beside it, by task id.
final class TaskMetaStore: ObservableObject {
    @Published private(set) var all: [UInt64: TaskMeta] = {
        let saved = Store.loadCodable("task-meta.json", as: [String: TaskMeta].self) ?? [:]
        return Dictionary(uniqueKeysWithValues: saved.compactMap { k, v in UInt64(k).map { ($0, v) } })
    }()

    func meta(_ id: UInt64) -> TaskMeta { all[id] ?? TaskMeta() }

    func set(_ id: UInt64, _ change: (inout TaskMeta) -> Void) {
        var m = meta(id)
        change(&m)
        if m.deadline != nil, m.since == nil { m.since = .now }
        if m.deadline == nil { m.since = nil }
        all[id] = (m.deadline == nil && m.priority == 0 && m.leads == nil && m.day == nil && m.kind == nil) ? nil : m
        save()
    }

    func forget(_ id: UInt64) {
        guard all[id] != nil else { return }
        all[id] = nil
        save()
    }

    private func save() {
        Store.saveCodable("task-meta.json", Dictionary(uniqueKeysWithValues: all.map { (String($0.key), $0.value) }))
    }
}
