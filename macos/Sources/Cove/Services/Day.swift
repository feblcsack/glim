// SPDX-License-Identifier: GPL-3.0-or-later
// The day: the focus timer, tasks, reminders and messages in a bottle (all kept by cove-core's rules), the
// calendar (EventKit) and the clipboard.

import AppKit
import Combine
import EventKit

// MARK: Focus timer

struct TimerView: Decodable, Equatable {
    let phase: String
    let running: Bool
    let remaining_ms: Int64
    let duration_ms: Int64
    let completed_sessions: Int
    let sessions_before_long_break: Int
}

final class FocusTimer: ObservableObject {
    @Published private(set) var view: TimerView?
    /// When a focus session last ended, for Pip's cheer.
    @Published private(set) var finishedAt: Date?
    private var state: Any = Store.load("timer.json") ?? NSNull()
    private var tick: Timer?

    var config: [String: Any] {
        let s = Settings.shared
        return ["focus_minutes": s.focusMinutes, "short_break_minutes": s.breakMinutes, "long_break_minutes": 15,
                "sessions_before_long_break": 4, "auto_start_breaks": true, "auto_start_focus": false]
    }

    func start() {
        run("view")
    }

    func toggle() { run(view?.running == true ? "pause" : "start") }
    func stop() { run("stop") }
    func skip() { run("skip") }

    private struct Answer: Decodable {
        let view: TimerView
        let finished: String?
    }

    private func run(_ method: String) {
        guard let raw = try? Core.callAny("pomodoro.\(method)", ["config": config, "state": state, "now": Core.nowMs]) as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: raw),
              let answer = try? JSONDecoder().decode(Answer.self, from: data) else { return }
        if let next = raw["state"] {
            state = next
            if method != "tick" || answer.finished != nil { Store.save("timer.json", next) }
        }
        if answer.finished == "focus" { finishedAt = .now }
        if answer.view != view { view = answer.view }
        // The core is asked every half second only while the timer runs; stopped, nothing ticks.
        if answer.view.running, tick == nil {
            tick = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.run("tick") }
        } else if !answer.view.running, let t = tick {
            t.invalidate()
            tick = nil
        }
    }

    var focusing: Bool { view?.running == true && view?.phase == "focus" }
    var level: Double {
        guard let v = view, v.duration_ms > 0 else { return 0 }
        return 1 - Double(v.remaining_ms) / Double(v.duration_ms)
    }
}

// MARK: Tasks, reminders, bottles

struct TaskItem: Decodable, Identifiable, Equatable {
    let id: UInt64
    let title: String
    let done: Bool
}

struct ReminderItem: Decodable, Identifiable, Equatable {
    let id: UInt64
    let text: String
    let due_ms: Int64
}

struct BottleItem: Decodable, Identifiable, Equatable {
    struct Trigger: Decodable, Equatable {
        let kind: String
        let ms: Int64?
        let app: String?
        let ssid: String?
    }
    let id: UInt64
    let text: String
    let trigger: Trigger
    let landed_ms: Int64?

    var triggerText: String {
        switch trigger.kind {
        case "app": "When \(trigger.app ?? "the app") opens"
        case "wifi": "On \(trigger.ssid ?? "Wi-Fi")"
        default:
            Date(timeIntervalSince1970: Double(trigger.ms ?? 0) / 1000).formatted(date: .abbreviated, time: .shortened)
        }
    }
}

/// A list the core keeps: `todo`, `reminders` or `bottles`, stored as `<kind>.json`.
final class CoreList<Item: Decodable>: ObservableObject {
    @Published private(set) var items: [Item] = []
    private let kind: String
    private var raw: Any

    init(_ kind: String) {
        self.kind = kind
        raw = Store.load("\(kind).json") ?? NSNull()
        decode()
    }

    @discardableResult
    func run(_ method: String, _ args: [String: Any] = [:]) -> Any? {
        var args = args
        args["list"] = raw
        guard let answer = try? Core.callAny("\(kind).\(method)", args) as? [String: Any], let list = answer["list"] else { return nil }
        raw = list
        Store.save("\(kind).json", list)
        decode()
        return answer["result"]
    }

    private func decode() {
        guard let dict = raw as? [String: Any], let arr = dict["items"],
              let data = try? JSONSerialization.data(withJSONObject: arr) else { items = []; return }
        items = (try? JSONDecoder().decode([Item].self, from: data)) ?? []
    }
}

// MARK: Calendar

struct DayEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool
    let link: URL?
    let color: CGColor?
    let calendarID: String
    let calendarName: String
    var location: String = ""
}

/// A reminder from Apple Reminders with a due date, for "Due this week".
struct DueItem: Identifiable, Equatable {
    let id: String
    let title: String
    let due: Date
    let list: String
}

/// A kind of event, with the colour and the shape its mark takes on the calendar: the user's own, after Lumi's
/// "Your calendar, your colours".
struct EventCategory: Codable, Identifiable, Equatable, Hashable {
    var id: String
    var name: String
    var color: String
    var shape: String

    static let shapes = ["dot", "ring", "square", "diamond", "triangle", "star"]

    static let defaults: [EventCategory] = [
        EventCategory(id: "event", name: "Event", color: "#5ED3B1", shape: "dot"),
        EventCategory(id: "meeting", name: "Meeting", color: "#6FB2FF", shape: "ring"),
        EventCategory(id: "deadline", name: "Deadline", color: "#FF8A6B", shape: "triangle"),
        EventCategory(id: "focus", name: "Focus", color: "#A993FF", shape: "square"),
        EventCategory(id: "personal", name: "Personal", color: "#FF8FB8", shape: "dot"),
        EventCategory(id: "travel", name: "Travel", color: "#FFC65C", shape: "diamond"),
        EventCategory(id: "todo", name: "To-do", color: "#9BD66B", shape: "star"),
    ]
}

/// The user's categories and which calendar or event belongs to which, kept in calendar-style.json.
struct CalendarStyle: Codable, Equatable {
    var categories = EventCategory.defaults
    /// A Mac calendar's identifier → category id.
    var calendars: [String: String] = [:]
    /// An event's identifier → category id (set when Cove adds the event, or picked on it).
    var events: [String: String] = [:]
    /// An event's identifier → minutes before it to be reminded, when it has its own (else the settings' apply).
    var leads: [String: [Int]]? = nil
}

final class CalendarService: ObservableObject {
    /// Today and tomorrow, for alerts and Home.
    @Published private(set) var events: [DayEvent] = []
    /// The weeks around the day being looked at, for the Calendar page.
    @Published private(set) var span: [DayEvent] = []
    @Published private(set) var due: [DueItem] = []
    @Published private(set) var allowed = false
    /// When the calendars were last asked to sync, for the Refresh button.
    @Published private(set) var lastSynced: Date?
    @Published private(set) var syncing = false
    /// Which view the Calendar page shows: day, month or timeline.
    @Published var viewMode = "day"
    @Published private(set) var remindersAllowed = false
    @Published var style: CalendarStyle = Store.loadCodable("calendar-style.json", as: CalendarStyle.self) ?? CalendarStyle() {
        didSet { Store.saveCodable("calendar-style.json", style) }
    }
    /// The day the Calendar page is on.
    @Published var focus = Calendar.current.startOfDay(for: .now) { didSet { loadSpan() } }
    private let store = EKEventStore()

    func start() {
        let done: (Bool, Error?) -> Void = { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.allowed = granted
                self?.reload()
            }
        }
        let reminders: (Bool, Error?) -> Void = { [weak self] granted, _ in
            DispatchQueue.main.async {
                self?.remindersAllowed = granted
                self?.loadDue()
            }
        }
        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents(completion: done)
            store.requestFullAccessToReminders(completion: reminders)
        } else {
            store.requestAccess(to: .event, completion: done)
            store.requestAccess(to: .reminder, completion: reminders)
        }
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in self?.reload() }
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.reload() }
    }

    /// Asks the accounts (Google, iCloud, Exchange…) to sync now, then reads the calendars again. Calendar.app does
    /// the syncing; Glim only nudges it and picks up the change.
    func refresh() {
        guard allowed, !syncing else { return }
        syncing = true
        store.refreshSourcesIfNecessary()
        // The sources answer by changing the store (EKEventStoreChanged); read now too, and once more a moment later.
        reload()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.reload()
            self?.lastSynced = .now
            self?.syncing = false
        }
    }

    /// Deletes an event from its calendar. `future`: this one and the ones after it, for a repeating event.
    /// Returns a reason when it could not (a read-only calendar, or no event any more).
    @discardableResult
    func remove(_ e: DayEvent, future: Bool = false) -> String? {
        guard allowed, let event = store.event(withIdentifier: e.id) else { return "That event is not in a calendar Glim can change" }
        guard event.calendar.allowsContentModifications else { return "\(e.calendarName) is read-only, so Glim can't delete from it" }
        do {
            try store.remove(event, span: future ? .futureEvents : .thisEvent, commit: true)
        } catch {
            return error.localizedDescription
        }
        style.events[e.id] = nil
        style.leads?[e.id] = nil
        events.removeAll { $0.id == e.id }
        span.removeAll { $0.id == e.id }
        reload()
        return nil
    }

    /// Whether the event repeats, so the delete can ask about the ones after it.
    func repeats(_ e: DayEvent) -> Bool {
        store.event(withIdentifier: e.id)?.hasRecurrenceRules == true
    }

    /// Deletes a to-do from Reminders (a "deadline").
    @discardableResult
    func remove(_ item: DueItem) -> String? {
        guard let r = store.calendarItem(withIdentifier: item.id) as? EKReminder else { due.removeAll { $0.id == item.id }; return nil }
        do { try store.remove(r, commit: true) } catch { return error.localizedDescription }
        due.removeAll { $0.id == item.id }
        return nil
    }

    func reload() {
        guard allowed else { return }
        let start = Calendar.current.startOfDay(for: .now)
        let end = Calendar.current.date(byAdding: .day, value: 2, to: start)!
        events = fetch(start, end)
        loadSpan()
        loadDue()
    }

    private func fetch(_ start: Date, _ end: Date) -> [DayEvent] {
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate).map { e in
            DayEvent(id: e.eventIdentifier ?? UUID().uuidString, title: e.title ?? "Busy", start: e.startDate, end: e.endDate,
                     allDay: e.isAllDay, link: CalendarService.meetingLink(e), color: e.calendar?.cgColor,
                     calendarID: e.calendar?.calendarIdentifier ?? "", calendarName: e.calendar?.title ?? "", location: e.location ?? "")
        }.sorted { $0.start < $1.start }
    }

    /// Six weeks around the focused day: enough for the month view and the week strip either side.
    private func loadSpan() {
        guard allowed else { return }
        let cal = Calendar.current
        let month = cal.date(from: cal.dateComponents([.year, .month], from: focus))!
        let start = cal.date(byAdding: .day, value: -7, to: month)!
        let end = cal.date(byAdding: .day, value: 45, to: month)!
        span = fetch(start, end)
    }

    private func loadDue() {
        guard remindersAllowed else { return }
        let end = Calendar.current.date(byAdding: .day, value: 120, to: .now)!
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: end, calendars: nil)
        store.fetchReminders(matching: predicate) { [weak self] found in
            let items = (found ?? []).compactMap { r -> DueItem? in
                guard let comps = r.dueDateComponents, let date = Calendar.current.date(from: comps) else { return nil }
                return DueItem(id: r.calendarItemIdentifier, title: r.title ?? "Reminder", due: date, list: r.calendar?.title ?? "")
            }.sorted { $0.due < $1.due }
            DispatchQueue.main.async { self?.due = items }
        }
    }

    func complete(_ item: DueItem) {
        guard let r = store.calendarItem(withIdentifier: item.id) as? EKReminder else { return }
        r.isCompleted = true
        try? store.save(r, commit: true)
        due.removeAll { $0.id == item.id }
    }

    /// For --snapshot only.
    func preview() {
        let cal = Calendar.current
        func at(_ day: Int, _ h: Int, _ m: Int = 0) -> Date { cal.date(bySettingHour: h, minute: m, second: 0, of: cal.date(byAdding: .day, value: day, to: .now)!)! }
        let made: [(String, Int, Int, Int, String)] = [
            ("Design review", 0, 10, 60, "meeting"), ("Lunch with Rani", 0, 12, 60, "personal"), ("Deep work: Harbor", 0, 14, 90, "focus"),
            ("Ship the beta", 1, 17, 30, "deadline"), ("Standup", 1, 9, 15, "meeting"), ("Train to Bandung", 3, 7, 180, "travel"),
        ]
        span = made.enumerated().map { i, e in
            DayEvent(id: "p\(i)", title: e.0, start: at(e.1, e.2), end: at(e.1, e.2).addingTimeInterval(Double(e.3) * 60), allDay: false,
                     link: nil, color: nil, calendarID: "", calendarName: "Work")
        }
        for (i, e) in made.enumerated() { style.events["p\(i)"] = e.4 }
        events = span.filter { cal.isDateInToday($0.start) || cal.isDateInTomorrow($0.start) }
        due = [DueItem(id: "d1", title: "Send the invoice", due: at(1, 17), list: "Work"), DueItem(id: "d2", title: "Renew the domain", due: at(4, 9), list: "Home")]
        allowed = true
        remindersAllowed = true
    }

    func events(on day: Date) -> [DayEvent] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day), end = cal.date(byAdding: .day, value: 1, to: start)!
        return span.filter { $0.start < end && $0.end > start }
    }

    /// The category an event is shown as: its own, its calendar's, or a guess from its title.
    func category(for e: DayEvent) -> EventCategory {
        let id = style.events[e.id] ?? style.calendars[e.calendarID] ?? guess(e)
        return style.categories.first { $0.id == id } ?? style.categories.first ?? EventCategory.defaults[0]
    }

    private func guess(_ e: DayEvent) -> String {
        let t = e.title.lowercased()
        if e.link != nil || ["meeting", "sync", "standup", "call", "1:1", "interview"].contains(where: t.contains) { return "meeting" }
        if ["deadline", "due", "submit", "exam", "ujian", "uts", "uas"].contains(where: t.contains) { return "deadline" }
        if ["focus", "study", "belajar", "deep work"].contains(where: t.contains) { return "focus" }
        if ["flight", "train", "trip", "travel"].contains(where: t.contains) { return "travel" }
        return "event"
    }

    /// Adds an event to the default calendar; false without access to write.
    @discardableResult
    func add(title: String, start: Date, end: Date, category: String) -> Bool {
        guard allowed, let calendar = store.defaultCalendarForNewEvents else { return false }
        let e = EKEvent(eventStore: store)
        e.title = title
        e.startDate = start
        e.endDate = max(end, start.addingTimeInterval(15 * 60))
        e.calendar = calendar
        do {
            try store.save(e, span: .thisEvent, commit: true)
            if let id = e.eventIdentifier { style.events[id] = category }
            reload()
            return true
        } catch {
            return false
        }
    }

    /// A deadline as an event in the default calendar, at its moment: it shows on the Calendar page, syncs to Google or
    /// iCloud with the rest, and Glim reminds about it like any event. Returns the calendar's name, or nil when it
    /// could not be written.
    func addDeadlineEvent(title: String, due date: Date, lead: [Int]) -> String? {
        guard allowed, let calendar = store.defaultCalendarForNewEvents, calendar.allowsContentModifications else { return nil }
        let e = EKEvent(eventStore: store)
        e.title = title
        e.startDate = date
        e.endDate = date.addingTimeInterval(15 * 60)
        e.calendar = calendar
        for minutes in Set(lead + [0]) { e.addAlarm(EKAlarm(relativeOffset: -Double(minutes) * 60)) }
        do {
            try store.save(e, span: .thisEvent, commit: true)
            if let id = e.eventIdentifier { style.events[id] = "deadline" }
            reload()
            return calendar.title
        } catch {
            return nil
        }
    }

    /// Adds a to-do with a due date to Apple Reminders (which Google and iCloud lists sync); false without access.
    @discardableResult
    func addDeadline(title: String, due date: Date) -> Bool {
        guard remindersAllowed, let list = store.defaultCalendarForNewReminders() else { return false }
        let r = EKReminder(eventStore: store)
        r.title = title
        r.calendar = list
        r.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        r.addAlarm(EKAlarm(absoluteDate: date))
        do { try store.save(r, commit: true) } catch { return false }
        due.append(DueItem(id: r.calendarItemIdentifier, title: title, due: date, list: list.title))
        due.sort { $0.due < $1.due }
        reload()
        return true
    }

    /// The accounts calendars come from (iCloud, Google, Exchange…) and the calendars in each.
    var sources: [(name: String, calendars: [String])] {
        Dictionary(grouping: store.calendars(for: .event), by: { $0.source?.title ?? "On this Mac" })
            .map { ($0.key, $0.value.map(\.title).sorted()) }.sorted { $0.0 < $1.0 }
    }

    /// All calendars, for assigning them a category in Settings.
    var calendars: [(id: String, name: String)] {
        store.calendars(for: .event).map { ($0.calendarIdentifier, $0.title) }.sorted { $0.name < $1.name }
    }

    /// A video call's link in the event's URL, location or notes (Meet, Zoom, Teams).
    static func meetingLink(_ e: EKEvent) -> URL? {
        if let url = e.url, ["meet.google.com", "zoom.us", "teams.microsoft.com"].contains(where: { url.host?.hasSuffix($0) == true }) { return url }
        let text = [e.location, e.notes].compactMap { $0 }.joined(separator: " ")
        let pattern = #"https://(meet\.google\.com|[\w.]*zoom\.us|teams\.microsoft\.com)/[^\s<>"]+"#
        guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
        return URL(string: String(text[range]))
    }

    /// The next timed event within `minutes`, for "Meeting in 5".
    func upcoming(within minutes: Double) -> DayEvent? {
        events.first { !$0.allDay && $0.start > .now && $0.start.timeIntervalSinceNow < minutes * 60 }
    }
}

// MARK: Clipboard

struct Clip: Identifiable, Equatable {
    let id = UUID()
    let text: String
    var pinned = false
    let at = Date()
}

final class ClipboardWatcher: ObservableObject {
    @Published var clips: [Clip] = []
    /// Called with text copied here, for Harbor.
    var onCopy: ((String) -> Void)?
    private var count = NSPasteboard.general.changeCount
    private var ignoreNext = false

    func start() {
        Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in self?.poll() }
    }

    private func poll() {
        let board = NSPasteboard.general
        guard board.changeCount != count else { return }
        count = board.changeCount
        // Passwords from password managers mark themselves concealed: never kept.
        if board.types?.contains(NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) == true { return }
        guard let text = board.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        add(text)
        if ignoreNext { ignoreNext = false } else { onCopy?(text) }
    }

    func add(_ text: String) {
        clips.removeAll { $0.text == text && !$0.pinned }
        clips.insert(Clip(text: String(text.prefix(512 * 1024))), at: 0)
        let pinned = clips.filter(\.pinned)
        let rest = clips.filter { !$0.pinned }.prefix(20)
        clips = pinned + rest
    }

    /// Puts text on the clipboard without sending it on to Harbor again.
    func copy(_ text: String, fromHarbor: Bool = false) {
        ignoreNext = fromHarbor
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func togglePin(_ clip: Clip) {
        guard let i = clips.firstIndex(of: clip) else { return }
        clips[i].pinned.toggle()
    }
}
