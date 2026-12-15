// SPDX-License-Identifier: GPL-3.0-or-later
// Everything the island shows, in one place: the services, whether it is open and on which page, the alert
// growing out of it, low tide and Pip's mood.

import AppKit
import Combine
import SwiftUI

/// One line of the "while you were away" card.
struct DigestLine: Equatable, Identifiable {
    let id = UUID()
    let symbol: String
    let text: String
    var detail = ""
    var tone: Color = Tokens.textSecondary
}

struct IslandAlert: Equatable, Identifiable {
    let id = UUID()
    /// cove-core low_tide::Alert, for what breaks through at low tide.
    let kind: String
    let symbol: String
    let title: String
    var detail: String = ""
    /// A level 0...1 shown as a tide line (volume, battery).
    var level: Double?
    var tone: Color = Tokens.textPrimary
    var live = false
    /// Glim brings this one herself, in this mood (care reminders, weather, greetings).
    var glim: GlimMood?
    /// The app a notification came from (its icon shows, a tap opens it).
    var bundle: String?
    /// For a notification: the app's name, shown small above the sender.
    var source = ""
    /// A reminder Glim holds out herself: the island opens a little, she is big, and it has Done and Snooze.
    var big = false
    /// What to remind about again when Snooze is pressed (nil: no Snooze button).
    var snoozeText: String?
    /// How long it stays out, when it is not the usual few seconds.
    var stay: TimeInterval?
    /// How it sounds: "reminder" (the alarm or her voice), "warning" (the same, for what needs care), or the usual pop.
    var ring = ""
    /// Which kind of reminder it is ("care", "calendar", "reminders", "bottles", "timer"), for its wide card's switch.
    var group = ""
    /// For the "while you were away" card: what was missed, what is next and what to do.
    var lines: [DigestLine] = []
}

final class IslandModel: ObservableObject {
    let settings = Settings.shared
    let nowPlaying = NowPlaying()
    let lyrics = Lyrics()
    let system = SystemState()
    let timer = FocusTimer()
    let todo = CoreList<TaskItem>("todo")
    let reminders = CoreList<ReminderItem>("reminders")
    let bottles = CoreList<BottleItem>("bottles")
    let calendar = CalendarService()
    let notifications = NotificationReader()
    let clipboard = ClipboardWatcher()
    let agents = Agents()
    let harbor = Harbor()
    let assistant = Assistant()
    let monitor = SystemMonitor()
    let aiUsage = AIUsage()
    let weather = WeatherService()
    let quick = QuickTimer()
    let stopwatch = Stopwatch()
    let notes = NotesStore()
    let habits = HabitsStore()
    let theme = Theme.shared
    let remind = ReminderCenter.shared
    let taskMeta = TaskMetaStore()
    private let care = CareService()
    private let ambient = Ambient()

    @Published var open = false
    @Published var page: Page = .home
    @Published private(set) var alert: IslandAlert?
    @Published private(set) var lowTide = false
    /// In low tide, the pointer at the top of the screen (or a file dragged there) brings the island back for a
    /// while, so it stays reachable over fullscreen apps.
    @Published var peeking = false
    /// Low tide, unless you reached for the island.
    var tideLow: Bool { lowTide && !peeking }
    /// The shelf: what was dropped on the island, kept between launches.
    @Published var tray: [URL] = Shelf.load() { didSet { Shelf.save(tray) } }
    /// The mirror is showing (only while the island is open).
    @Published var mirror = false
    /// Keeps the island open when the pointer leaves, from the pin in the bar.
    @Published var pinned = false
    /// For a few seconds after the island opens, Glim says hello by name.
    @Published var welcoming = false
    /// Something is being dragged over the island.
    @Published var dropping = false
    /// A bottle that washed up and is not read yet.
    @Published var landed: BottleItem?
    @Published var showingLyrics = true
    /// The lyric being sung now, for the closed island; nil without synced lyrics or with the setting off.
    @Published private(set) var lyricLine: String?
    /// Keeps the island open while the pointer is away: typing, dragging a file, answering an agent.
    @Published var holdOpen = false
    /// When Cove started: Glim's swim is timed from it.
    var born = Date()
    /// The pointer has not moved for a while (Glance: Glim stops looking at it).
    var pointerResting: Bool { Date().timeIntervalSince(pointerMoved) > 1.6 }
    /// The pointer is close to the island (set by the window as it tracks the pointer).
    @Published var pointerNear = false
    /// A short answer to a pat, while it lasts.
    @Published private(set) var pettedMood: GlimMood?
    private var lastHello = Date.distantPast

    /// The page last open in each group, so coming back to a group lands where you were.
    private var lastPage: [PageGroup: Page] = [:]

    func go(to page: Page) {
        guard page != self.page else { return }
        Sounds.play(.tap)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { self.page = page }
        lastPage[PageGroup.of(page)] = page
    }

    func go(to group: PageGroup, sound: Sound = .tap) {
        let on = group.pages.filter { settings.pages.contains($0) }
        guard let target = lastPage[group].flatMap({ on.contains($0) ? $0 : nil }) ?? on.first, target != page else { return }
        Sounds.play(sound)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { page = target }
        lastPage[group] = target
    }

    /// Two fingers sideways: the next or the previous group, round the ends.
    func swipe(_ step: Int) {
        let groups = PageGroup.allCases.filter { g in g.pages.contains { settings.pages.contains($0) } }
        guard groups.count > 1, let i = groups.firstIndex(of: PageGroup.of(page)) else { return }
        go(to: groups[(i + step + groups.count) % groups.count], sound: .swipe)
    }

    /// Glim sits inside the closed island (Still, or Calm), rather than swimming round it.
    var glimSits: Bool { settings.companion && (settings.glimMode == "still" || settings.calm) }

    /// A pat: she answers with a happy face and a chirp, then goes back to what she was doing.
    func pet() {
        let mood = [GlimMood.love, .joy, .happy, .shy, .wink].randomElement()!
        pettedMood = mood
        Sounds.play(mood == .shy ? .pop : .happy)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            if self?.pettedMood == mood { self?.pettedMood = nil }
        }
    }

    /// The pointer came close or went away: in Still mode she notices, with a hello now and then.
    func setPointerNear(_ near: Bool) {
        guard near != pointerNear else { return }
        pointerNear = near
        if near, glimSits || settings.companion && settings.glimMode == "eyes", !open, Date().timeIntervalSince(lastHello) > 30 {
            lastHello = .now
            pettedMood = .happy
            Sounds.play(.hello)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
                if self?.pettedMood == .happy { self?.pettedMood = nil }
            }
        }
    }

    private var bag = Set<AnyCancellable>()
    private var alertTimer: Timer?
    private var pip: (mood: String, since: Date)?

    func start() {
        CoveType.register()
        nowPlaying.start()
        system.start()
        timer.start()
        calendar.start()
        clipboard.start()
        agents.start()
        assistant.detect()
        if settings.harbor { harbor.start() }
        weather.start()
        care.start()

        // Forward every service's changes, so views that read through the model redraw.
        let services: [AnyPublisher<Void, Never>] = [
            nowPlaying.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            lyrics.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            system.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            timer.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            todo.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            reminders.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            bottles.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            calendar.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            clipboard.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            agents.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            harbor.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            assistant.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            monitor.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            aiUsage.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            settings.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            weather.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            quick.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            stopwatch.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            notes.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            habits.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            theme.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            remind.objectWillChange.map { _ in }.eraseToAnyPublisher(),
            taskMeta.objectWillChange.map { _ in }.eraseToAnyPublisher(),
        ]
        Publishers.MergeMany(services).receive(on: RunLoop.main)
            .sink { [weak self] in self?.objectWillChange.send() }.store(in: &bag)

        nowPlaying.$track.sink { [weak self] in self?.lyrics.load(for: $0) }.store(in: &bag)
        // The accent follows the cover that is playing (when the setting says so).
        nowPlaying.$track.map { $0?.artwork }.removeDuplicates { $0 === $1 }
            .sink { [weak self] art in self?.theme.follow(artwork: art) }.store(in: &bag)
        quick.$finished.compactMap { $0 }.sink { [weak self] done in
            self?.say(done.goal.isEmpty ? "Time's up" : "Time's up: \(done.goal)", "That was a solid one", mood: .proud, big: true, ring: "reminder", group: "timer")
        }.store(in: &bag)
        care.onCare = { [weak self] title, detail, mood in self?.say(title, detail, mood: mood, big: true, snooze: title, group: "care") }
        weather.$rain.sink { [weak self] _ in DispatchQueue.main.async { self?.rainHeadsUp() } }.store(in: &bag)
        notifications.onNew = { [weak self] item in
            guard let self, !self.settings.doNotDisturb, !NotificationMute.shared.isMuted(item) else { return }
            self.show(IslandAlert(kind: "notification", symbol: "bell", title: item.title.isEmpty ? item.app : item.title,
                                  detail: item.body, bundle: item.bundle, source: item.app))
            Sounds.play(.pop)
        }
        $open.removeDuplicates().sink { [weak self] opened in
            guard let self, opened, self.settings.welcome, !self.settings.calm else { return }
            self.welcoming = true
            Sounds.play(.hello)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) { [weak self] in self?.welcoming = false }
        }.store(in: &bag)
        settings.$glimNotifications.removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.notifications.apply() } }.store(in: &bag)
        weather.$now.sink { [weak self] _ in DispatchQueue.main.async { self?.heatHeadsUp() } }.store(in: &bag)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.holdTicks = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.comeBack() }
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.markActive(force: true) }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            self?.markActive(force: true)
        }
        // On launch too: what happened while Glim was closed.
        holdTicks = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in self?.comeBack() }
        system.$sight.sink { [weak self] in self?.updateTide(sight: $0) }.store(in: &bag)
        agents.$asking.sink { [weak self] asking in
            guard let self, let first = asking.last else { return }
            self.show(IslandAlert(kind: "agent_asks", symbol: "terminal", title: "\(first.provider == "codex" ? "Codex" : "Claude Code") asks",
                                  detail: first.tool + " · " + first.project, tone: Tokens.warn))
        }.store(in: &bag)
        timer.$view.sink { [weak self] view in
            guard let self else { return }
            self.ambient.set(self.settings.ambient, playing: view?.running == true && view?.phase == "focus")
        }.store(in: &bag)

        system.onAlert = { [weak self] kind in self?.systemAlert(kind) }
        // The mirror closes with the island, so the camera never runs unseen.
        $open.removeDuplicates().sink { [weak self] open in if !open { self?.mirror = false } }.store(in: &bag)
        // The monitor samples only while its numbers are on screen; usage is asked as the page opens.
        Publishers.CombineLatest($open, $page).sink { [weak self] open, page in
            guard let self else { return }
            self.monitor.sampling = open && (page == .system || page == .home && self.settings.pages.contains(.system))
            if open && page == .usage { self.aiUsage.refresh(force: true) }
        }.store(in: &bag)
        settings.$usage.removeDuplicates().sink { [weak self] on in
            DispatchQueue.main.async { on ? self?.aiUsage.start() : self?.aiUsage.stop() }
        }.store(in: &bag)
        aiUsage.onWarn = { [weak self] provider, window in
            self?.show(IslandAlert(kind: "other", symbol: "gauge.with.dots.needle.67percent", title: "\(provider.name) at \(Int(window.percent))%",
                                   detail: window.label + (window.resetsAt.map { " · resets " + $0.formatted(date: .omitted, time: .shortened) } ?? ""),
                                   level: window.percent / 100, tone: window.percent >= 95 ? Tokens.error : Tokens.warn))
        }
        system.onAppChange = { [weak self] id, name in
            self?.landBottles(["kind": "app", "id": id, "name": name, "now_ms": Core.nowMs])
        }
        system.onWifiChange = { [weak self] ssid in
            self?.landBottles(["kind": "wifi", "ssid": ssid, "now_ms": Core.nowMs])
        }
        clipboard.onCopy = { [weak self] text in self?.harbor.share(clip: text) }
        harbor.onClip = { [weak self] text, from in
            self?.clipboard.copy(text, fromHarbor: true)
            self?.show(IslandAlert(kind: "other", symbol: "doc.on.clipboard", title: "Copied on \(from)", detail: String(text.prefix(60))))
        }
        harbor.onFile = { [weak self] from, url in
            self?.tray.insert(url, at: 0)
            self?.show(IslandAlert(kind: "other", symbol: "tray.and.arrow.down", title: "From \(from)", detail: url.lastPathComponent))
        }
        assistant.onBottle = { [weak self] text, trigger in self?.throwBottle(text, trigger: trigger) }

        Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in self?.everyFewSeconds() }
        Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.followLyrics() }
        everyFewSeconds()
    }

    /// The assistant's face for what it is doing, as bot.js's forms.
    var botExpression: BotExpression {
        if !agents.asking.isEmpty { return .surprised }
        switch assistant.step {
        case .idle: return .attentive
        case .thinking: return .curious
        case .answer(_, let command): return command == nil ? .happy : .focused
        case .ran(_, let ok): return ok ? .joy : .sad
        case .failed: return .confused
        }
    }

    /// Moves the closed island's lyric on as the song plays; publishes only when the line changes.
    func followLyrics() {
        var line: String?
        if settings.closedLyrics, let track = nowPlaying.track, track.playing, let i = lyrics.current(at: track.position) {
            let text = lyrics.lines[i].text.trimmingCharacters(in: .whitespaces)
            line = text.isEmpty ? nil : text
        }
        if line != lyricLine { lyricLine = line }
    }

    // MARK: Alerts

    func show(_ next: IslandAlert) {
        if lowTide {
            let through = (try? Core.call("low_tide.breaks_through", ["alert": next.kind, "sight": system.sight], as: Bool.self)) ?? false
            guard through else { return }
        }
        if settings.doNotDisturb, !["call", "agent_asks", "battery_critical"].contains(next.kind) { return }
        var next = next
        // A reminder kind with its wide card switched off is a small alert, still with its alarm.
        if next.big, !next.group.isEmpty, remind.prefs.narrow.contains(next.group) {
            next.big = false
            next.stay = 6
        }
        alert = next
        alertTimer?.invalidate()
        // A reminder stays out long enough to read and answer; the others are a glance.
        let stay: TimeInterval = next.stay ?? (next.big ? 12 : next.kind == "agent_asks" ? 8 : next.kind == "notification" ? 4.5 : 2.6)
        let id = next.id
        alertDeadline = Date().addingTimeInterval(stay)
        alertPaused = false
        // Checked a few times a second so a reminder can wait while the pointer is on it, and show how long is left.
        alertTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] t in
            guard let self, self.alert?.id == id else { t.invalidate(); return }
            if self.alertPaused { self.alertDeadline.addTimeInterval(0.25) }
            else if Date() >= self.alertDeadline { self.alert = nil; t.invalidate() }
        }
        if next.ring == "reminder" || next.ring == "warning" { Sounds.ring(next.ring) }
    }

    /// Snooze on a reminder: it comes back in a few minutes, and Glim says so.
    func snooze(_ alert: IslandAlert, minutes: Int? = nil) {
        let m = minutes ?? remind.prefs.snooze
        if let text = alert.snoozeText {
            reminders.run("add", ["text": text, "due": Int64(Date().addingTimeInterval(Double(m) * 60).timeIntervalSince1970 * 1000)])
        }
        dismissAlert()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.show(IslandAlert(kind: "glim", symbol: "bell.badge", title: "Okay, in \(Lead.label(m))", glim: .happy))
        }
    }

    /// When the alert on show folds away, and whether it waits (the pointer is on it).
    var alertDeadline = Date()
    var alertPaused = false

    func dismissAlert() { alert = nil; alertPaused = false }

    /// Snooze until a time: a reminder comes back then.
    func snooze(_ alert: IslandAlert, until date: Date) {
        let minutes = max(1, Int(date.timeIntervalSinceNow / 60))
        snooze(alert, minutes: minutes)
    }

    func setAlertForPreview(_ next: IslandAlert) { alert = next }

    /// Sample data for `--snapshot`: a plausible afternoon.
    func previewData() {
        todo.run("add", ["title": "Record the Harbor demo"])
        todo.run("add", ["title": "Reply to Rani about the icons"])
        if todo.items.count >= 2 {
            let cal = Calendar.current
            taskMeta.set(todo.items[0].id) { $0.deadline = cal.date(byAdding: .day, value: 4, to: .now); $0.since = cal.date(byAdding: .day, value: -2, to: .now) }
            taskMeta.set(todo.items[1].id) { $0.day = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: .now)!) }
        }
        throwBottle("Export the app icons before standup", trigger: ["kind": "app", "app": "Figma"])
        harbor.previewPeers()
        weather.preview()
        calendar.preview()
        notes.add("Harbor demo\n- pair the two Macs\n- drop a file in the tray\n- copy on one, paste on the other")
    }

    private func systemAlert(_ kind: String) {
        switch kind {
        case "volume":
            show(IslandAlert(kind: "volume", symbol: system.volume == 0 ? "speaker.slash" : "speaker.wave.2", title: "Volume", level: Double(system.volume)))
        case "caps":
            show(IslandAlert(kind: "caps_lock", symbol: "capslock", title: system.capsLock ? "Caps Lock on" : "Caps Lock off"))
        case "charging":
            show(IslandAlert(kind: "charging", symbol: "bolt", title: "Charging", detail: system.battery.map { "\($0)%" } ?? "",
                             level: system.battery.map { Double($0) / 100 }, tone: Tokens.good, live: true))
        case "unplugged":
            show(IslandAlert(kind: "charging", symbol: "battery.50", title: "On battery", detail: system.battery.map { "\($0)%" } ?? ""))
        case "battery-low":
            let p = system.battery ?? 0
            show(IslandAlert(kind: p <= 5 ? "battery_critical" : "other", symbol: "battery.25", title: "Battery low",
                             detail: "\(p)% left", level: Double(p) / 100, tone: Tokens.error))
        default: break
        }
    }

    // MARK: Low tide

    private func updateTide(sight: [String: Bool]) {
        let low = (try? Core.call("low_tide.is_low", ["sight": sight, "rules": settings.lowTideRules], as: Bool.self)) ?? false
        guard low != lowTide else { return }
        lowTide = low
        if low { open = false }
    }

    // MARK: Bottles and reminders

    func throwBottle(_ text: String, trigger: [String: Any]) {
        bottles.run("add", ["text": text, "trigger": trigger, "now": Core.nowMs])
    }

    private func landBottles(_ happening: [String: Any]) {
        guard let ids = bottles.run("due", ["happening": happening]) as? [Any], !ids.isEmpty else { return }
        let numbers = Set(ids.compactMap { ($0 as? NSNumber)?.uint64Value })
        guard let first = bottles.items.first(where: { numbers.contains($0.id) }) else { return }
        landed = first
        // Held out like a reminder: Glim, big, with the note itself and Done / Snooze, and the alarm.
        show(IslandAlert(kind: "bottle", symbol: "envelope", title: first.text, detail: "A bottle washed up · from you, earlier", tone: Tokens.info,
                         glim: .curious, big: true, snoozeText: first.text, stay: Double(remind.prefs.stay), ring: "reminder", group: "bottles"))
    }

    private func everyFewSeconds() {
        markActive()
        // Just back from sleep or a launch: the card for what was missed comes first, and it holds the rest.
        if holdTicks { return }
        landBottles(["kind": "tick", "now_ms": Core.nowMs])
        for reminder in reminders.items where reminder.due_ms <= Core.nowMs {
            show(IslandAlert(kind: "reminder", symbol: "bell", title: reminder.text, detail: "Reminder · " + Date(timeIntervalSince1970: Double(reminder.due_ms) / 1000).formatted(date: .omitted, time: .shortened),
                             glim: .surprised, big: true, snoozeText: reminder.text, stay: Double(remind.prefs.stay), ring: "reminder", group: "reminders"))
            reminders.run("dismiss", ["id": reminder.id])
        }
        checkLeads()
        if let meeting = calendar.upcoming(within: 5), alert == nil {
            let minutes = max(1, Int(meeting.start.timeIntervalSinceNow / 60))
            show(IslandAlert(kind: "meeting", symbol: "video", title: "\(meeting.title) in \(minutes) min", detail: meeting.link == nil ? "" : "Join"))
        }
    }

    // MARK: Glim

    /// What Glim feels now, most pressing first: an agent asking, then what you are doing, then the weather and
    /// the hour, then one of her own moments.
    func glimMood(at date: Date = .now) -> GlimMood {
        if let pettedMood { return pettedMood }
        if let alert, let mood = alert.glim { return mood }
        if !agents.asking.isEmpty { return .surprised }
        if let b = system.battery, b <= 10, !system.charging { return .worried }
        if assistant.step == .thinking { return .curious }
        if let done = [timer.finishedAt, agents.finishedAt, quick.finished?.at].compactMap({ $0 }).max(), date.timeIntervalSince(done) < 8 { return .cheer }
        if landed != nil { return .curious }
        if settings.doNotDisturb { return .asleep }
        if timer.focusing || quick.running { return .focused }
        // What you are doing wins over the weather: an app in front keeps her face (and her icon) its own.
        if let front = EyeActivity.of(app: system.frontApp.id), front != .music { return front.mood ?? .idle }
        if let weatherMood = weather.mood, [.storm, .rainy, .hot, .cold].contains(weatherMood) { return weatherMood }
        if rainComing { return .rainy }
        if let mood = glimActivity()?.mood { return mood }
        if nowPlaying.track?.playing == true { return .dance }
        if let weatherMood = weather.mood { return weatherMood }
        let hour = Calendar.current.component(.hour, from: date)
        if (1...5).contains(hour) { return .sleepy }
        if !settings.calm, let moment = GlimMoments.now(energy: settings.energy, t: date.timeIntervalSinceReferenceDate) { return moment }
        return .idle
    }

    /// Rain likely within the next two hours.
    var rainComing: Bool {
        weather.ahead.prefix(2).contains { $0.models > 0 && $0.wet * 2 >= $0.models }
    }

    /// What you are doing, or what is coming, as a little icon beside her eyes: an alert first, then the weather
    /// worth a warning, then the app in front (a browser playing video counts as watching), music, the hour.
    func glimActivity(at date: Date = .now) -> EyeActivity? {
        if alert != nil || !agents.asking.isEmpty { return .alert }
        if assistant.step == .thinking { return .think }
        if let done = [timer.finishedAt, agents.finishedAt, quick.finished?.at].compactMap({ $0 }).max(), date.timeIntervalSince(done) < 8 { return .cheer }
        if calendar.events.contains(where: { $0.start <= date && $0.end > date && $0.link != nil }) { return .meeting }
        let front = system.frontApp.id
        // The app in front decides her icon; the weather only has a say when nothing you use does.
        if let a = EyeActivity.of(app: front), a != .music { return a }
        if settings.eyeWeather {
            if let m = weather.mood {
                if m == .storm || m == .rainy { return .rain }
                if m == .hot { return .hot }
                if m == .cold { return .cold }
            }
            if rainComing { return .rain }
        }
        if let track = nowPlaying.track, track.playing {
            let player = track.app.lowercased()
            if EyeActivity.browsers.contains(where: { player.contains($0) }) || EyeActivity.of(app: player) == .watch { return .watch }
            return .music
        }
        if EyeActivity.browsers.contains(where: { front.lowercased().contains($0) }) { return nil }
        let hour = Calendar.current.component(.hour, from: date)
        if (0...4).contains(hour) { return .sleep }
        return nil
    }

    /// Where Glim looks: toward the pointer when it is near (Watch) or just moved (Glance).
    private var pointerMoved = Date.distantPast
    private var lastPointer = CGPoint.zero

    /// The window tells the model where the pointer went, so Glance knows when it stopped.
    func notePointer() {
        let p = NSEvent.mouseLocation
        if hypot(p.x - lastPointer.x, p.y - lastPointer.y) > 4 { pointerMoved = .now; lastPointer = p }
    }
    func glimLook() -> CGPoint {
        guard settings.cursor != "ignore", let screen = NSScreen.main else { return .zero }
        let p = NSEvent.mouseLocation
        if hypot(p.x - lastPointer.x, p.y - lastPointer.y) > 4 { pointerMoved = .now; lastPointer = p }
        if settings.cursor == "glance", Date().timeIntervalSince(pointerMoved) > 1.6 { return .zero }
        let dx = p.x - screen.frame.midX, dy = screen.frame.maxY - 20 - p.y
        let x: CGFloat = abs(dx) < 60 ? 0 : dx > 0 ? 1 : -1
        let y: CGFloat = dy > 160 ? 1 : 0
        return CGPoint(x: x, y: y)
    }

    /// Glim says something in the island: a care reminder, the weather, a greeting.
    func say(_ title: String, _ detail: String = "", mood: GlimMood = .happy, big: Bool = false, snooze: String? = nil, ring: String = "", group: String = "") {
        guard settings.speaksUp || mood == .proud else { return }
        show(IslandAlert(kind: big ? "reminder" : "glim", symbol: "sparkles", title: title, detail: detail, glim: mood, big: big,
                         snoozeText: snooze, stay: big ? Double(remind.prefs.stay) : nil, ring: big && ring.isEmpty ? "reminder" : ring, group: group))
        if !big { GlimVoice.chirp([.sad, .worried, .storm].contains(mood) ? "sad" : "happy") }
    }

    // MARK: Before an event, before a deadline

    /// Tells about what is coming, at each "remind me before" you chose: for events (their own, or the default)
    /// and for tasks with a deadline. Each is told once.
    private func checkLeads() {
        let now = Date()
        for e in calendar.events where !e.allDay && e.start > now {
            // A deadline is also told at its moment.
            let isDeadline = calendar.category(for: e).id == "deadline"
            let leads = (calendar.style.leads?[e.id] ?? remind.prefs.leads) + (isDeadline ? [0] : [])
            for lead in leads {
                let at = e.start.addingTimeInterval(-Double(lead) * 60)
                guard now >= at else { continue }
                let key = "event|\(e.id)|\(Int(e.start.timeIntervalSince1970))|\(lead)"
                guard remind.claim(key) else { continue }
                let mins = max(1, Int(e.start.timeIntervalSince(now) / 60))
                let left = mins >= 1440 ? "tomorrow" : mins >= 60 ? "in \(mins / 60) h" + (mins % 60 > 5 ? " \(mins % 60) min" : "") : "in \(mins) min"
                show(IslandAlert(kind: "reminder", symbol: "calendar", title: e.title, detail: "Starts \(left) · " + e.start.formatted(date: .omitted, time: .shortened)
                                 + (e.location.isEmpty ? "" : " · " + e.location), glim: .surprised, big: true,
                                 snoozeText: "\(e.title) at " + e.start.formatted(date: .omitted, time: .shortened), stay: Double(remind.prefs.stay), ring: "reminder", group: "calendar"))
            }
        }
        // To-dos in Apple Reminders with a due date.
        for item in calendar.due {
            for lead in remind.prefs.leads + [0] {
                let at = item.due.addingTimeInterval(-Double(lead) * 60)
                guard now >= at else { continue }
                let key = "due|\(item.id)|\(Int(item.due.timeIntervalSince1970))|\(lead)"
                guard remind.claim(key) else { continue }
                if now.timeIntervalSince(item.due) > 30 * 60 { continue }
                let detail = lead == 0 ? (now > item.due ? "Overdue since " : "Due ") + item.due.formatted(date: .omitted, time: .shortened)
                    : "Due \(Lead.phrase(lead)) · " + item.due.formatted(date: .omitted, time: .shortened)
                show(IslandAlert(kind: "reminder", symbol: "checklist", title: item.title, detail: detail, glim: lead == 0 ? .worried : .curious, big: true,
                                 snoozeText: item.title, stay: Double(remind.prefs.stay), ring: lead == 0 ? "warning" : "reminder", group: "calendar"))
            }
        }
        for t in todo.items where !t.done {
            let m = taskMeta.meta(t.id)
            guard let deadline = m.deadline else { continue }
            for lead in (m.leads ?? remind.prefs.leads) + [0] {
                let at = deadline.addingTimeInterval(-Double(lead) * 60)
                guard now >= at else { continue }
                let key = "task|\(t.id)|\(Int(deadline.timeIntervalSince1970))|\(lead)"
                guard remind.claim(key) else { continue }
                // Too late to be useful (the Mac was asleep): not told.
                if now.timeIntervalSince(deadline) > 30 * 60 { continue }
                let detail = lead == 0 ? (now > deadline ? "Overdue since " : "Due ") + deadline.formatted(date: .omitted, time: .shortened)
                    : "Due \(Lead.phrase(lead)) · " + deadline.formatted(date: .omitted, time: .shortened)
                show(IslandAlert(kind: "reminder", symbol: "checklist", title: t.title, detail: detail, glim: lead == 0 ? .worried : .curious, big: true,
                                 snoozeText: t.title, stay: Double(remind.prefs.stay), ring: lead == 0 ? "warning" : "reminder", group: "calendar"))
            }
        }
    }

    // MARK: While you were away

    private var holdTicks = false
    private var lastMarked = Date.distantPast

    /// Remembers when Glim last saw you at the Mac, so the next launch or wake knows how long it was.
    func markActive(force: Bool = false) {
        guard force || Date().timeIntervalSince(lastMarked) > 30 else { return }
        lastMarked = .now
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "lastActive")
    }

    /// Back from a launch or from sleep: a card with what was missed, what is next and what to do, or a plain hello.
    private func comeBack() {
        defer { holdTicks = false; markActive(force: true) }
        let saved = UserDefaults.standard.double(forKey: "lastActive")
        guard saved > 0, settings.speaksUp else { greet(); return }
        let last = Date(timeIntervalSince1970: saved)
        let away = Date().timeIntervalSince(last)
        let lines = away < 150 ? [] : awayLines(since: last)
        guard !lines.isEmpty else { greet(); return }
        greeted = .now
        let spent = away >= 3600 ? "\(Int(away / 3600)) h" + (Int(away / 60) % 60 > 4 ? " \(Int(away / 60) % 60) min" : "") : "\(max(1, Int(away / 60))) min"
        let hello = Calendar.current.component(.hour, from: .now) < 12 ? "Good morning" : "Welcome back"
        show(IslandAlert(kind: "digest", symbol: "sparkles", title: hello, detail: "You were away \(spent)", glim: .curious, big: true,
                         stay: 40, lines: lines))
        Sounds.play(.hello)
    }

    /// What happened since `last`, and what is coming: the first line is what to do now.
    private func awayLines(since last: Date) -> [DigestLine] {
        let now = Date()
        let cal = Calendar.current
        func clock(_ d: Date) -> String { d.formatted(date: cal.isDateInToday(d) ? .omitted : .abbreviated, time: .shortened) }
        func inMinutes(_ d: Date) -> String {
            let m = max(1, Int(d.timeIntervalSince(now) / 60))
            return m >= 60 ? "in \(m / 60) h" + (m % 60 > 5 ? " \(m % 60) min" : "") : "in \(m) min"
        }
        var next: [DigestLine] = [], late: [DigestLine] = [], missed: [DigestLine] = [], rest: [DigestLine] = []
        let warn = Tokens.warn, bad = Tokens.error
        // Coming up within the next 90 minutes.
        for e in calendar.span where !e.allDay && e.start > now && e.start.timeIntervalSince(now) < 90 * 60 {
            next.append(DigestLine(symbol: "calendar", text: e.title, detail: "Starts \(inMinutes(e.start)) · " + clock(e.start), tone: Accent.now))
        }
        let all = marks
        for m in all where m.end >= now && m.end.timeIntervalSince(now) < 3 * 3600 && m.kind != .todo {
            next.append(DigestLine(symbol: "flag.fill", text: m.title, detail: "\(m.kindName) due \(inMinutes(m.end)) · " + clock(m.end), tone: warn))
        }
        // Overdue and not done.
        for m in all where m.end < now && m.kind != .todo {
            late.append(DigestLine(symbol: "exclamationmark.circle.fill", text: m.title, detail: "\(m.kindName) was due " + clock(m.end), tone: bad))
        }
        // Events that came and went while away.
        for e in calendar.span where !e.allDay && e.end > last && e.end <= now && e.start >= last.addingTimeInterval(-3600) {
            let isDeadline = calendar.category(for: e).id == "deadline"
            missed.append(DigestLine(symbol: "calendar.badge.clock", text: e.title,
                                     detail: (isDeadline ? "Deadline passed " : "Missed · ") + clock(e.start), tone: warn))
        }
        // Reminders that fell due.
        for r in reminders.items where r.due_ms <= Core.nowMs {
            missed.append(DigestLine(symbol: "bell.fill", text: r.text, detail: "Reminder · " + clock(Date(timeIntervalSince1970: Double(r.due_ms) / 1000)), tone: warn))
            reminders.run("dismiss", ["id": r.id])
        }
        // What arrived.
        let fresh = notifications.items.filter { $0.date > last && !NotificationMute.shared.isMuted($0) }
        if !fresh.isEmpty {
            let apps = Array(Set(fresh.map(\.app))).sorted().prefix(3).joined(separator: ", ")
            let mail = fresh.filter(\.isMail).count
            rest.append(DigestLine(symbol: "bell", text: "\(fresh.count) new notification\(fresh.count == 1 ? "" : "s")",
                                   detail: apps + (mail > 0 ? " · \(mail) email" : "")))
        }
        let open = todo.items.filter { !$0.done }.count
        if open > 0 { rest.append(DigestLine(symbol: "checklist", text: "\(open) to-do\(open == 1 ? "" : "s") open")) }

        var lines: [DigestLine] = []
        // What to do now: the first thing that is late, else the next thing coming.
        if let first = late.first {
            lines.append(DigestLine(symbol: "arrow.right.circle.fill", text: "Start with: " + first.text, detail: first.detail, tone: Accent.now))
            late.removeFirst()
        } else if let first = next.first {
            lines.append(DigestLine(symbol: "arrow.right.circle.fill", text: "Next: " + first.text, detail: first.detail, tone: Accent.now))
            next.removeFirst()
        }
        lines += next + late + missed + rest
        return Array(lines.prefix(6))
    }

    private var greeted: Date?
    private func greet() {
        guard settings.speaksUp, greeted.map({ Date().timeIntervalSince($0) > 3 * 3600 }) ?? true else { return }
        greeted = .now
        let hour = Calendar.current.component(.hour, from: .now)
        let hello = hour < 5 ? "Still up?" : hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"
        let next = calendar.events.first { $0.start > .now && Calendar.current.isDateInToday($0.start) }
        let detail = next.map { "\($0.title) at \($0.start.formatted(date: .omitted, time: .shortened))" }
            ?? (weather.rainSummary.advice.isEmpty ? "Here is the day, ready when you are" : weather.rainSummary.advice)
        say(hello, detail, mood: hour < 5 ? .sleepy : .happy)
    }

    /// A word when it gets very hot or cold out, once a day each.
    private var heatWarned: (day: Int, kind: GlimMood)?
    func heatHeadsUp() {
        guard settings.eyeWeather, let mood = weather.mood, mood == .hot || mood == .cold, let now = weather.now else { return }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        if let w = heatWarned, w.day == day, w.kind == mood { return }
        heatWarned = (day, mood)
        let t = "\(Int(now.feelsLike.rounded()))°"
        if mood == .hot { say("It feels like \(t) out", "Drink some water, and keep to the shade", mood: .hot, big: true, ring: "warning", group: "care") }
        else { say("It feels like \(t) out", "Take a warm layer", mood: .cold, big: true, ring: "warning", group: "care") }
    }

    private var rainWarnedFor: Date?
    private func rainHeadsUp() {
        guard let wet = weather.ahead.prefix(2).first(where: { $0.models > 0 && $0.wet * 2 >= $0.models }) else { return }
        if let warned = rainWarnedFor, wet.time.timeIntervalSince(warned) < 4 * 3600 { return }
        rainWarnedFor = wet.time
        let summary = weather.rainSummary
        say(summary.advice.isEmpty ? "Rain on the way" : summary.advice, summary.headline, mood: .rainy, big: true, ring: "warning", group: "care")
    }

    // MARK: Pip

    struct Pose { let row: Int; let frame: Int }

    func pipPose(at date: Date) -> Pose {
        let finished = [timer.finishedAt, agents.finishedAt].compactMap { $0 }.max()
        let hour = Calendar.current.component(.hour, from: date)
        let scene: [String: Any] = [
            "do_not_disturb": settings.doNotDisturb, "low_tide": lowTide,
            "playing": nowPlaying.track?.playing == true, "focusing": timer.focusing,
            "asked": !agents.asking.isEmpty, "bottle": landed != nil,
            "finished_at_ms": finished.map { Int64($0.timeIntervalSince1970 * 1000) } ?? NSNull(), "hour": hour,
        ]
        let now = Int64(date.timeIntervalSince1970 * 1000)
        // Ask for the mood first, then the frame for how long it has lasted.
        struct Mood: Decodable { let mood: String; let row: Int; let frame: Int }
        guard let mood = try? Core.call("companion.mood", ["scene": scene, "now": now, "elapsed": 0], as: Mood.self) else { return Pose(row: 0, frame: 0) }
        if pip?.mood != mood.mood { pip = (mood.mood, date) }
        let elapsed = Int64(date.timeIntervalSince(pip?.since ?? date) * 1000)
        let framed = (try? Core.call("companion.mood", ["scene": scene, "now": now, "elapsed": elapsed], as: Mood.self)) ?? mood
        return Pose(row: framed.row, frame: framed.frame)
    }

    // MARK: Files tray

}
