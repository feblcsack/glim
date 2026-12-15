// SPDX-License-Identifier: GPL-3.0-or-later
// Today, Weather, Calendar, Focus and Notes: the day's pages, after Lumi's, in Cove's harbour.

import AppKit
import SwiftUI

// MARK: Shared pieces

/// The day as an arc from 06 to 18 (or sunrise to sunset): the sun (or the moon) where the hour is, and a mark for
/// each event in its category's colour and shape.
struct DayArc: View {
    var day: Date = .now
    var events: [DayEvent] = []
    var category: (DayEvent) -> EventCategory = { _ in EventCategory.defaults[0] }
    var marks: [Mark] = []
    var markCategory: (Mark) -> EventCategory = { _ in EventCategory.defaults[2] }
    var sunrise: Date?
    var sunset: Date?

    var body: some View {
        TimelineView(.everyMinute) { context in
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                let cal = Calendar.current
                let start = sunrise ?? cal.date(bySettingHour: 6, minute: 0, second: 0, of: day)!
                let end = sunset ?? cal.date(bySettingHour: 18, minute: 0, second: 0, of: day)!
                let span = max(1, end.timeIntervalSince(start))
                let point = { (date: Date) -> CGPoint in
                    let f = min(1, max(0, date.timeIntervalSince(start) / span))
                    let x = 16 + (w - 32) * f
                    let y = h - 18 - (h - 34) * sin(.pi * f)
                    return CGPoint(x: x, y: y)
                }
                ZStack {
                    Path { p in
                        for i in 0...60 {
                            let pt = point(start.addingTimeInterval(span * Double(i) / 60))
                            i == 0 ? p.move(to: pt) : p.addLine(to: pt)
                        }
                    }
                    .stroke(Tokens.textMuted.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    // Hours under the arc.
                    ForEach([0.0, 0.5, 1.0], id: \.self) { f in
                        let at = start.addingTimeInterval(span * f)
                        Text(at.formatted(.dateTime.hour(.twoDigits(amPM: .omitted))))
                            .font(CoveType.figure(Tokens.Size.xs)).mutedText()
                            .position(x: 16 + (w - 32) * f, y: h - 6)
                    }
                    ForEach(events.filter { !$0.allDay }) { e in
                        let c = category(e)
                        CategoryMark(category: c, size: 8).position(point(e.start))
                    }
                    // A deadline sits on the arc at its hour, lifted so it does not hide an event; a to-do has no hour.
                    ForEach(marks.filter { $0.timed && cal.isDate($0.end, inSameDayAs: day) }) { m in
                        let p = point(m.end)
                        ZStack {
                            Circle().fill(Tokens.ink1).frame(width: 15, height: 15)
                            Image(systemName: m.kind == .deadline ? "flag.fill" : "checklist").font(.system(size: 8))
                                .foregroundStyle(Color(hex: markCategory(m).color))
                        }
                        .position(x: p.x, y: p.y - 11)
                    }
                    let now = context.date
                    let isToday = cal.isDate(day, inSameDayAs: now)
                    if isToday {
                        let up = now >= start && now <= end
                        Image(systemName: up ? "sun.max.fill" : "moon.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(up ? Color(hex: "#FFD36B") : Color(hex: "#CFE0FF"))
                            .shadow(color: (up ? Color(hex: "#FFD36B") : Color(hex: "#CFE0FF")).opacity(0.6), radius: 6)
                            .position(up ? point(now) : CGPoint(x: now < start ? 16 : w - 16, y: h - 26))
                    }
                }
            }
        }
    }
}

/// An event's mark: its category's shape in its colour.
struct CategoryMark: View {
    let category: EventCategory
    var size: CGFloat = 8

    var body: some View {
        let c = Color(hex: category.color)
        Group {
            switch category.shape {
            case "ring": Circle().strokeBorder(c, lineWidth: max(1.5, size / 4))
            case "square": RoundedRectangle(cornerRadius: size / 5).fill(c)
            case "diamond": Rectangle().fill(c).rotationEffect(.degrees(45)).scaleEffect(0.75)
            case "triangle": Triangle().fill(c)
            case "star": Image(systemName: "star.fill").resizable().foregroundStyle(c)
            default: Circle().fill(c)
            }
        }
        .frame(width: size, height: size)
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

/// A card lit from one corner with the colour of the moment: the pages' bright moments.
struct GlowCard<Content: View>: View {
    var tint: Color = Accent.now
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(14)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: Tokens.Radius.card).fill(Tokens.ink2)
                    RoundedRectangle(cornerRadius: Tokens.Radius.card)
                        .fill(RadialGradient(colors: [tint.opacity(0.28), .clear], center: .topLeading, startRadius: 0, endRadius: 260))
                }
            )
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.card).strokeBorder(
                LinearGradient(colors: [tint.opacity(0.35), Tokens.line], startPoint: .topLeading, endPoint: .bottomTrailing)))
    }
}

// MARK: Today

struct TodayPage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        let hour = Calendar.current.component(.hour, from: .now)
        let hello = hour < 5 ? "Still up" : hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"
        let today = model.calendar.events.filter { Calendar.current.isDateInToday($0.start) && $0.end > .now }
        HStack(alignment: .top, spacing: 12) {
            GlowCard {
                HStack(alignment: .top, spacing: 12) {
                    PettableGlim(mood: model.glimMood(), scale: 2, look: model.glimLook())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hello).font(CoveType.ui(Tokens.Size.xl, .medium)).primaryText()
                        Text(summary(today: today)).font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                DayArc(day: .now, events: today, category: model.calendar.category(for:),
                       sunrise: model.weather.now?.sunrise, sunset: model.weather.now?.sunset)
                    .frame(height: 72)
                if let next = today.first {
                    HStack(spacing: 8) {
                        CategoryMark(category: model.calendar.category(for: next), size: 9)
                        Text(next.title).font(CoveType.ui(Tokens.Size.md, .medium)).primaryText().lineLimit(1)
                        Spacer()
                        Text(next.start.formatted(date: .omitted, time: .shortened)).font(CoveType.figure(Tokens.Size.sm)).secondaryText()
                    }
                }
                HabitChips()
            }
            .frame(width: 320)
            VStack(spacing: 12) {
                Card(title: "Weather") {
                    if let w = model.weather.now {
                        let d = WeatherService.describe(w.code, day: w.isDay)
                        HStack(spacing: 10) {
                            Image(systemName: d.symbol).symbolRenderingMode(.multicolor).font(.system(size: 22))
                            Text("\(Int(w.temperature.rounded()))°").font(CoveType.figure(Tokens.Size.figure)).primaryText()
                            VStack(alignment: .leading, spacing: 0) {
                                Text(d.text).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText()
                                Text("H \(Int(w.high.rounded()))° · L \(Int(w.low.rounded()))°").font(CoveType.ui(Tokens.Size.xs)).mutedText()
                            }
                        }
                    } else {
                        Text(model.weather.problem ?? "Looking at the sky").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                    }
                }
                .onTapGesture { model.go(to: .weather) }
                Card(title: "Due this week") {
                    let due = model.calendar.due.filter { $0.due < .now.addingTimeInterval(7 * 86400) }.prefix(3)
                    if due.isEmpty {
                        Text(model.calendar.remindersAllowed ? "Nothing due. Lean back, but not too far" : "Allow Reminders to see what is due")
                            .font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                    }
                    ForEach(Array(due)) { item in
                        HStack(spacing: 8) {
                            Circle().fill(item.due < .now ? Tokens.error : Tokens.warn).frame(width: 6, height: 6)
                            Text(item.title).font(CoveType.ui(Tokens.Size.sm)).primaryText().lineLimit(1)
                            Spacer()
                            Text(item.due.formatted(.relative(presentation: .named))).font(CoveType.ui(Tokens.Size.xs)).mutedText()
                        }
                        .contextMenu {
                            Button("Mark done") { model.calendar.complete(item) }
                            Button("Delete", role: .destructive) { model.calendar.remove(item) }
                        }
                    }
                }
            }
        }
    }

    private func summary(today: [DayEvent]) -> String {
        var parts: [String] = []
        parts.append(today.isEmpty ? "Nothing on today" : today.count == 1 ? "One thing on today" : "\(today.count) things on today")
        let left = model.todo.items.filter { !$0.done }.count
        if left > 0 { parts.append("\(left) to-do\(left == 1 ? "" : "s") open") }
        let rain = model.weather.rainSummary.advice
        if !rain.isEmpty { parts.append(rain.lowercased()) }
        if let sunset = model.weather.now?.sunset, sunset > .now {
            let h = Int(sunset.timeIntervalSinceNow / 3600)
            if h > 0 { parts.append("\(h)h of daylight left") }
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: Weather

struct WeatherPage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        if let w = model.weather.now {
            let d = WeatherService.describe(w.code, day: w.isDay)
            let unit = model.settings.fahrenheit ? "°F" : "°C"
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 16) {
                    Text("\(Int(w.temperature.rounded()))°").font(CoveType.figure(Tokens.Size.hero + 8)).primaryText()
                    VStack(alignment: .leading, spacing: 3) {
                        Text(d.text).font(CoveType.ui(Tokens.Size.lg, .medium)).primaryText()
                        Text("H \(Int(w.high.rounded()))° · L \(Int(w.low.rounded()))° · Feels \(Int(w.feelsLike.rounded()))°")
                            .font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                        HStack(spacing: 12) {
                            Label("\(Int(w.humidity))%", systemImage: "humidity")
                            Label("\(Int(w.wind.rounded())) km/h", systemImage: "wind")
                            Label("UV \(Int(w.uv.rounded()))", systemImage: "sun.max")
                        }
                        .font(CoveType.ui(Tokens.Size.xs)).mutedText()
                    }
                    Spacer()
                    Button { model.settings.weatherLat = 0; model.settings.weatherLon = 0; model.weather.refresh(force: true) } label: {
                        Label("\(model.weather.place.isEmpty ? "Here" : model.weather.place) · \(unit)", systemImage: "location")
                            .font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText()
                            .padding(.horizontal, 10).frame(height: 26)
                            .background(Capsule().fill(Tokens.ink3))
                    }
                    .buttonStyle(.plain).help("Use my location again")
                }
                GlowCard(tint: model.weather.rainingNow ? Color(hex: "#7CC4FF") : Accent.now) {
                    HStack(alignment: .top, spacing: 12) {
                        GlimView(mood: model.weather.mood ?? .happy, scale: 1.75)
                        VStack(alignment: .leading, spacing: 4) {
                            let s = model.weather.rainSummary
                            Text(s.headline.isEmpty ? "Reading six forecasts" : s.headline).font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                            if !s.advice.isEmpty { Text(s.advice).font(CoveType.ui(Tokens.Size.md, .medium)).primaryText() }
                        }
                    }
                    Spacer(minLength: 6)
                    RainChart(hours: Array(model.weather.ahead.prefix(12)))
                }
            }
        } else {
            VStack(spacing: 12) {
                GlimView(mood: model.weather.problem == nil ? .curious : .sad, scale: 2.5)
                Text(model.weather.problem ?? "Reading the sky").font(CoveType.ui(Tokens.Size.md)).secondaryText()
                if model.weather.problem != nil {
                    QuietButton(title: "Pick a city", symbol: "magnifyingglass", primary: true) { AppDelegate.shared?.showSettings() }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Rain over the next hours: one column an hour, its height how many models agree, its colour how heavy.
struct RainChart: View {
    let hours: [RainHour]

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(hours) { h in
                VStack(spacing: 3) {
                    let share = h.models > 0 ? Double(h.wet) / Double(h.models) : 0
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 2).fill(Tokens.ink3).frame(height: 30)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(LinearGradient(colors: [Color(hex: "#7CC4FF"), Color(hex: h.millimetres >= 4 ? "#5B7CFF" : "#9FE3FF")],
                                                 startPoint: .bottom, endPoint: .top))
                            .frame(height: max(2, 30 * share))
                            .opacity(share == 0 ? 0 : 1)
                    }
                    Text(h.time.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)))).font(CoveType.figure(9)).mutedText()
                }
                .help("\(h.wet) of \(h.models) forecasts · \(String(format: "%.1f", h.millimetres)) mm")
            }
        }
        .frame(height: 44)
    }
}

// MARK: Calendar

struct CalendarPage: View {
    @EnvironmentObject var model: IslandModel
    @State private var legend = false
    @State private var title = ""
    @State private var start = Calendar.current.nextDate(after: .now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? .now
    @State private var minutes = 60
    @State private var categoryID = "event"
    @State private var adding: AddKind?
    @State private var due = Date()

    enum Mode: String, CaseIterable { case day, month, timeline }
    private var mode: Mode {
        get { Mode(rawValue: model.calendar.viewMode) ?? .day }
        nonmutating set { model.calendar.viewMode = newValue.rawValue }
    }
    private var month: Bool { mode == .month }

    var body: some View {
        let cal = Calendar.current
        let focus = model.calendar.focus
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(focus.formatted(.dateTime.month(.wide))).font(CoveType.ui(Tokens.Size.xl, .medium)).primaryText()
                Text(focus.formatted(.dateTime.year())).font(CoveType.ui(Tokens.Size.xl)).mutedText()
                Spacer()
                IconButton(symbol: "chevron.left", size: 12, label: "Earlier") { shift(-1) }
                IconButton(symbol: "chevron.right", size: 12, label: "Later") { shift(1) }
                if !cal.isDateInToday(focus) {
                    QuietButton(title: "Today") { model.calendar.focus = cal.startOfDay(for: .now) }
                }
                RefreshButton()
                IconButton(symbol: "info.circle", size: 13, label: "What the colours mean") { legend.toggle() }
                    .popover(isPresented: $legend, arrowEdge: .bottom) { Legend().environmentObject(model) }
                HStack(spacing: 2) {
                    ForEach([(Mode.day, "sun.max", "The day"), (.month, "calendar", "The month"), (.timeline, "chart.bar.xaxis", "Timeline, from when to when")], id: \.0) { m, symbol, label in
                        Button { Sounds.play(.tap); mode = m } label: {
                            Image(systemName: symbol).font(.system(size: 11))
                                .foregroundStyle(mode == m ? Tokens.accentInk : Tokens.textSecondary)
                                .frame(width: 26, height: 24)
                                .background(RoundedRectangle(cornerRadius: 7).fill(mode == m ? Accent.now : .clear))
                        }
                        .buttonStyle(.plain).help(label)
                    }
                }
                .padding(2).background(RoundedRectangle(cornerRadius: 9).fill(Tokens.ink2))
            }
            if !model.calendar.allowed {
                Empty(text: "Allow Glim to see your calendars in System Settings → Privacy & Security → Calendars")
            } else if month {
                MonthView()
            } else if mode == .timeline {
                RangeTimeline { day in model.calendar.focus = Calendar.current.startOfDay(for: day); mode = .day }
                adder
            } else {
                DaySummary(day: focus)
                WeekStrip()
                HStack(alignment: .top, spacing: 12) {
                    let events = model.calendar.events(on: focus)
                    let marks = model.marks(on: focus)
                    ZStack {
                        DayArc(day: focus, events: events, category: model.calendar.category(for:),
                               marks: marks, markCategory: model.category(for:),
                               sunrise: cal.isDateInToday(focus) ? model.weather.now?.sunrise : nil,
                               sunset: cal.isDateInToday(focus) ? model.weather.now?.sunset : nil)
                        if events.isEmpty && marks.isEmpty {
                            VStack(spacing: 2) {
                                Text(cal.isDateInToday(focus) ? "Nothing on today" : "\(focus.formatted(.dateTime.weekday(.wide))) is wide open")
                                    .font(CoveType.ui(Tokens.Size.md, .medium)).primaryText()
                                Text("Nothing planned yet").font(CoveType.ui(Tokens.Size.sm)).mutedText()
                            }
                            .offset(y: 18)
                        }
                    }
                    .frame(width: 300, height: 96)
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(marks) { m in MarkRow(mark: m, day: focus) }
                            ForEach(events) { e in EventRow(event: e) }
                        }
                    }
                    .frame(maxHeight: 110)
                }
                adder
            }
        }
    }

    /// What can be added: asked first, because an event (it has a start and an end), a deadline (a moment), a task
    /// and a to-do (neither is on the clock) are not the same, and a 1 h length makes no sense for most of them.
    enum AddKind: String, CaseIterable, Identifiable {
        case event, deadline, task, todo
        var id: String { rawValue }
        var name: String { ["event": "Event", "deadline": "Deadline", "task": "Task", "todo": "To-do"][rawValue]! }
        var symbol: String { ["event": "calendar", "deadline": "flag.checkered", "task": "checklist", "todo": "circle"][rawValue]! }
        var hint: String {
            ["event": "Starts and ends", "deadline": "Due at a moment", "task": "Done by a day and time", "todo": "No time, just do it"][rawValue]!
        }
    }

    private var adder: some View {
        Group {
            if let kind = adding {
                HStack(spacing: 6) {
                    IconButton(symbol: "chevron.left", size: 12, label: "Back") { adding = nil }
                    Image(systemName: kind.symbol).font(.system(size: 12)).foregroundStyle(Accent.now)
                    if kind == .event {
                        Menu {
                            ForEach(model.calendar.style.categories) { c in Button(c.name) { categoryID = c.id } }
                        } label: {
                            CategoryMark(category: model.calendar.style.categories.first { $0.id == categoryID } ?? EventCategory.defaults[0], size: 10)
                                .frame(width: 24, height: 28)
                        }
                        .menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width: 28)
                    }
                    Field(prompt: prompt(kind), text: $title) { add(kind) }
                    switch kind {
                    case .event:
                        DatePicker("", selection: $start, displayedComponents: .hourAndMinute).labelsHidden().frame(width: 84)
                        Picker("", selection: $minutes) {
                            ForEach([15, 30, 45, 60, 90, 120, 180], id: \.self) { Text($0 < 60 ? "\($0) min" : "\(Double($0) / 60, specifier: "%g") h").tag($0) }
                        }
                        .labelsHidden().frame(width: 80)
                    case .deadline, .task:
                        DatePicker("", selection: $due, displayedComponents: [.date, .hourAndMinute]).labelsHidden().frame(width: 176)
                    case .todo:
                        EmptyView()
                    }
                    QuietButton(title: "Add", primary: !title.isEmpty) { add(kind) }
                }
            } else {
                HStack(spacing: 6) {
                    Text("Add to \(model.calendar.focus.formatted(.dateTime.weekday(.wide)))").font(CoveType.ui(Tokens.Size.sm)).mutedText()
                    Spacer(minLength: 4)
                    ForEach(AddKind.allCases) { kind in
                        Button { Sounds.play(.tap); choose(kind) } label: {
                            HStack(spacing: 5) {
                                Image(systemName: kind.symbol).font(.system(size: 11))
                                Text(kind.name).font(CoveType.ui(Tokens.Size.sm, .medium))
                            }
                            .padding(.horizontal, 10).frame(height: 30)
                            .foregroundStyle(Tokens.textPrimary)
                            .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink3))
                        }
                        .buttonStyle(.plain).help(kind.hint)
                    }
                }
            }
        }
    }

    private func prompt(_ kind: AddKind) -> String {
        switch kind {
        case .event: "Event on \(model.calendar.focus.formatted(.dateTime.weekday(.wide)))"
        case .deadline: "What is due"
        case .task: "What needs doing"
        case .todo: "A to-do"
        }
    }

    private func choose(_ kind: AddKind) {
        let cal = Calendar.current
        // The time starts on the focused day, at the next hour for something timed or 17:00 for something due.
        let base = cal.startOfDay(for: model.calendar.focus)
        due = cal.date(bySettingHour: 17, minute: 0, second: 0, of: base) ?? base
        if cal.isDateInToday(base), due < .now { due = Calendar.current.nextDate(after: .now, matching: DateComponents(minute: 0), matchingPolicy: .nextTime) ?? .now }
        adding = kind
    }

    private func add(_ kind: AddKind) {
        let t = title.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        let cal = Calendar.current
        switch kind {
        case .event:
            let parts = cal.dateComponents([.hour, .minute], from: start)
            let at = cal.date(bySettingHour: parts.hour ?? 9, minute: parts.minute ?? 0, second: 0, of: model.calendar.focus) ?? start
            if model.calendar.add(title: t, start: at, end: at.addingTimeInterval(Double(minutes) * 60), category: categoryID) {
                title = ""
                model.say("Added", "\(t), \(at.formatted(date: .abbreviated, time: .shortened))", mood: .happy)
            } else {
                model.say("Couldn't add it", "Glim can't write to a calendar. Allow it in System Settings → Privacy & Security → Calendars", mood: .worried)
            }
        case .deadline:
            // First as an event in the calendar, so it shows with the rest and syncs (Google, iCloud) and is reminded
            // like an event; else in Reminders; else a task of Glim's own, still shown as a deadline.
            let leads = model.remind.prefs.leads
            if let name = model.calendar.addDeadlineEvent(title: t, due: due, lead: leads) {
                title = ""
                model.say("Deadline set", "\(t), \(due.formatted(date: .abbreviated, time: .shortened)) · in \(name)", mood: .focused)
            } else if model.calendar.addDeadline(title: t, due: due) {
                title = ""
                model.say("Deadline set", "\(t), \(due.formatted(date: .abbreviated, time: .shortened)) · in Reminders", mood: .focused)
            } else {
                addTask(t, due: due, kind: "deadline")
            }
        case .task:
            addTask(t, due: due)
        case .todo:
            let before = Set(model.todo.items.map(\.id))
            model.todo.run("add", ["title": t])
            if let made = model.todo.items.first(where: { !before.contains($0.id) }) {
                model.taskMeta.set(made.id) { $0.day = cal.startOfDay(for: model.calendar.focus) }
            }
            title = ""
            model.say("Added to your to-dos", "\(t), on \(model.calendar.focus.formatted(.dateTime.weekday(.wide).day().month()))", mood: .happy)
        }
    }

    private func addTask(_ t: String, due: Date, kind: String? = nil) {
        let before = Set(model.todo.items.map(\.id))
        model.todo.run("add", ["title": t])
        if let made = model.todo.items.first(where: { !before.contains($0.id) }) { model.taskMeta.set(made.id) { $0.deadline = due; $0.kind = kind } }
        title = ""
        model.say(kind == "deadline" ? "Deadline set" : "Task added", "\(t), by \(due.formatted(date: .abbreviated, time: .shortened))", mood: .happy)
    }

    private func shift(_ n: Int) {
        let cal = Calendar.current
        model.calendar.focus = cal.date(byAdding: month ? .month : .weekOfYear, value: n, to: model.calendar.focus) ?? model.calendar.focus
    }
}

/// The focused week: a cell a day with its date and a mark per event, the focused day picked out.
struct WeekStrip: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        let cal = Calendar.current
        let focus = model.calendar.focus
        let weekStart = cal.dateInterval(of: .weekOfYear, for: focus)?.start ?? focus
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let day = cal.date(byAdding: .day, value: i, to: weekStart)!
                let picked = cal.isDate(day, inSameDayAs: focus)
                let today = cal.isDateInToday(day)
                let events = model.calendar.events(on: day)
                Button { model.calendar.focus = day } label: {
                    VStack(spacing: 3) {
                        Text(day.formatted(.dateTime.weekday(.abbreviated)).uppercased()).font(CoveType.ui(9, .medium)).mutedText()
                        Text(day.formatted(.dateTime.day()))
                            .font(CoveType.figure(Tokens.Size.lg))
                            .foregroundStyle(today ? Tokens.accentInk : Tokens.textPrimary)
                            .frame(width: 26, height: 22)
                            .background(Capsule().fill(today ? Accent.now : .clear))
                        HStack(spacing: 2) {
                            ForEach(Array(events.prefix(3))) { e in CategoryMark(category: model.calendar.category(for: e), size: 5) }
                            ForEach(Array(model.marks(on: day).prefix(2))) { m in CategoryMark(category: model.category(for: m), size: 5) }
                        }
                        .frame(height: 5)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 10).fill(picked ? Tokens.ink3 : Tokens.ink1))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(picked ? Accent.now.opacity(0.7) : Tokens.line))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct EventRow: View {
    @EnvironmentObject var model: IslandModel
    let event: DayEvent
    @State private var showing = false

    var body: some View {
        let c = model.calendar.category(for: event)
        HStack(spacing: 8) {
            CategoryMark(category: c, size: 8)
            VStack(alignment: .leading, spacing: 0) {
                Text(event.title).font(CoveType.ui(Tokens.Size.md)).primaryText().lineLimit(1)
                Text(event.allDay ? "All day" : "\(event.start.formatted(date: .omitted, time: .shortened)) – \(event.end.formatted(date: .omitted, time: .shortened))"
                     + (event.location.isEmpty ? "" : " · \(event.location)"))
                    .font(CoveType.ui(Tokens.Size.xs)).mutedText().lineLimit(1)
            }
            Spacer()
            if let link = event.link, event.end > .now {
                QuietButton(title: "Join", primary: event.start.timeIntervalSinceNow < 600) { NSWorkspace.shared.open(link) }
            }
        }
        .padding(.horizontal, 8).frame(height: 34)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: c.color).opacity(showing ? 0.18 : 0.08)))
        .contentShape(Rectangle())
        .onTapGesture { showing.toggle() }
        .popover(isPresented: $showing, arrowEdge: .trailing) { EventDetail(event: event, category: c).environmentObject(model) }
        .contextMenu {
            ForEach(model.calendar.style.categories) { cat in
                Button("Show as \(cat.name)") { model.calendar.style.events[event.id] = cat.id }
            }
            Divider()
            Button("Delete event", role: .destructive) {
                if let why = model.calendar.remove(event) { model.say("Couldn't delete", why, mood: .worried) } else { Sounds.play(.close) }
            }
        }
    }
}

/// The month, each day with its marks; a day opens the week view on it.
struct MonthView: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        let cal = Calendar.current
        let focus = model.calendar.focus
        let first = cal.date(from: cal.dateComponents([.year, .month], from: focus))!
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let days = cal.range(of: .day, in: .month, for: focus)!.count
        let symbols = cal.shortStandaloneWeekdaySymbols
        let ordered = Array(symbols[(cal.firstWeekday - 1)...] + symbols[..<(cal.firstWeekday - 1)])
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        LazyVGrid(columns: columns, spacing: 3) {
            ForEach(ordered, id: \.self) { Text($0.uppercased()).font(CoveType.ui(9, .medium)).mutedText() }
            ForEach(0..<lead, id: \.self) { _ in Color.clear.frame(height: 26) }
            ForEach(1...days, id: \.self) { d in
                let day = cal.date(byAdding: .day, value: d - 1, to: first)!
                let events = model.calendar.events(on: day)
                Button { model.calendar.focus = day } label: {
                    HStack(spacing: 4) {
                        Text("\(d)").font(CoveType.figure(Tokens.Size.sm))
                            .foregroundStyle(cal.isDateInToday(day) ? Tokens.accentInk : Tokens.textPrimary)
                            .frame(width: 22, height: 18)
                            .background(Capsule().fill(cal.isDateInToday(day) ? Accent.now : .clear))
                        HStack(spacing: 2) {
                            ForEach(Array(events.prefix(2))) { e in CategoryMark(category: model.calendar.category(for: e), size: 5) }
                            ForEach(Array(model.marks(on: day).prefix(2))) { m in CategoryMark(category: model.category(for: m), size: 5) }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 4).frame(height: 26)
                    .background(RoundedRectangle(cornerRadius: 6).fill(cal.isDate(day, inSameDayAs: focus) ? Tokens.ink3 : Tokens.ink1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// What the colours and shapes mean, and the way to change them.
struct Legend: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What the colours mean").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                ForEach(model.calendar.style.categories) { c in
                    HStack(spacing: 6) { CategoryMark(category: c, size: 9); Text(c.name).font(.system(size: 12)) }
                }
            }
            Divider()
            Button { AppDelegate.shared?.showSettings() } label: { Label("Change colours and shapes", systemImage: "paintpalette") }
                .buttonStyle(.plain).font(.system(size: 12))
        }
        .padding(14).frame(width: 260)
    }
}

// MARK: Focus

struct FocusPage: View {
    @EnvironmentObject var model: IslandModel
    @State private var mode = "pomodoro"
    @State private var goal = ""
    @State private var minutes = ""
    @State private var seconds = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Choice(selection: $mode, options: [("pomodoro", "Pomodoro"), ("timer", "Timer"), ("stopwatch", "Stopwatch")])
                Spacer()
                Choice(selection: Binding(get: { model.settings.ambient }, set: { model.settings.ambient = $0 }),
                       options: [("off", "Silence"), ("waves", "Waves"), ("rain", "Rain")])
            }
            switch mode {
            case "timer": timerView
            case "stopwatch":
                TimelineView(.animation(minimumInterval: 0.1, paused: !model.stopwatch.running)) { _ in stopwatchView }
            default: pomodoroView
            }
        }
    }

    private func ring(_ level: Double, _ text: String, _ caption: String, tint: Color = Accent.now) -> some View {
        ZStack {
            Circle().stroke(Tokens.ink3, lineWidth: 6)
            Circle().trim(from: 0, to: max(0.001, level))
                .stroke(AngularGradient(colors: [Accent.second, tint, tint], center: .center), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                
            VStack(spacing: 2) {
                Text(text).font(CoveType.figure(Tokens.Size.lg)).primaryText().lineLimit(1).minimumScaleFactor(0.7)
                Text(caption).font(CoveType.ui(Tokens.Size.xs)).mutedText().lineLimit(1)
            }
            .padding(.horizontal, 6)
        }
        .frame(width: 92, height: 92)
        .animation(.easeOut(duration: 0.4), value: level)
    }

    private var pomodoroView: some View {
        let v = model.timer.view
        let idle = v?.phase == "idle" || v == nil
        let left = idle ? Int64(model.settings.focusMinutes) * 60_000 : v!.remaining_ms
        return HStack(alignment: .center, spacing: 14) {
            ring(model.timer.level, Duration.milliseconds(left).formatted(.time(pattern: .minuteSecond)), phaseName(v?.phase),
                 tint: v?.phase == "focus" || idle ? Accent.now : Tokens.good)
            VStack(alignment: .leading, spacing: 8) {
                if let v {
                    Text("Session \(v.completed_sessions % max(1, v.sessions_before_long_break) + 1) of \(v.sessions_before_long_break)")
                        .font(CoveType.ui(Tokens.Size.md)).secondaryText()
                }
                HStack(spacing: 8) {
                    QuietButton(title: v?.running == true ? "Pause" : "Start focus", symbol: v?.running == true ? "pause.fill" : "play.fill", primary: true) { model.timer.toggle() }
                    QuietButton(title: "Skip", symbol: "forward.end") { model.timer.skip() }
                    QuietButton(title: "Stop", symbol: "stop") { model.timer.stop() }
                }
                Stepper("Focus \(model.settings.focusMinutes) min · break \(model.settings.breakMinutes) min",
                        value: Binding(get: { model.settings.focusMinutes }, set: { model.settings.focusMinutes = $0 }), in: 5...120, step: 5)
                    .font(CoveType.ui(Tokens.Size.sm)).foregroundStyle(Tokens.textSecondary)
            }
            Spacer()
        }
    }

    private var timerView: some View {
        let q = model.quick
        return HStack(alignment: .center, spacing: 14) {
            ring(q.level, Duration.seconds(q.active ? q.left.rounded(.up) : 0).formatted(.time(pattern: .minuteSecond)),
                 q.active ? (q.goal.isEmpty ? (q.running ? "Running" : "Paused") : q.goal) : "Pick a time")
            if q.active {
                VStack(alignment: .leading, spacing: 8) {
                    if !q.goal.isEmpty { Text(q.goal).font(CoveType.ui(Tokens.Size.lg, .medium)).primaryText() }
                    HStack(spacing: 8) {
                        QuietButton(title: q.running ? "Pause" : "Resume", symbol: q.running ? "pause.fill" : "play.fill", primary: true) { q.toggle() }
                        QuietButton(title: "+1 min") { q.add(minutes: 1) }
                        QuietButton(title: "+5 min") { q.add(minutes: 5) }
                        QuietButton(title: "Stop", symbol: "stop") { q.stop() }
                    }
                }
            } else {
                VStack(spacing: 8) {
                    Field(prompt: "Goal for this timer (optional)", text: $goal) {}
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach([1, 5, 10, 25], id: \.self) { m in
                            Button { startQuick(Double(m) * 60) } label: {
                                Text("\(m) min").font(CoveType.ui(Tokens.Size.md, .medium)).primaryText()
                                    .frame(maxWidth: .infinity).frame(height: 34)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(Tokens.ink2))
                                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Tokens.line))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack(spacing: 6) {
                        TextField("0", text: $minutes).textFieldStyle(.roundedBorder).frame(width: 56)
                        Text("min").font(CoveType.ui(Tokens.Size.sm)).mutedText()
                        TextField("0", text: $seconds).textFieldStyle(.roundedBorder).frame(width: 56)
                        Text("sec").font(CoveType.ui(Tokens.Size.sm)).mutedText()
                        Spacer()
                        QuietButton(title: "Start", primary: true) {
                            startQuick((Double(minutes) ?? 0) * 60 + (Double(seconds) ?? 0))
                        }
                    }
                }
            }
        }
    }

    private func startQuick(_ s: Double) {
        model.quick.goal = goal.trimmingCharacters(in: .whitespaces)
        model.quick.start(seconds: s)
        goal = ""; minutes = ""; seconds = ""
    }

    private var stopwatchView: some View {
        let w = model.stopwatch
        let fmt = { (t: TimeInterval) -> String in
            let cs = Int((t * 100).rounded()) % 100, s = Int(t) % 60, m = Int(t) / 60
            return String(format: "%02d:%02d.%02d", m, s, cs)
        }
        return HStack(alignment: .center, spacing: 14) {
            ring((w.elapsed.truncatingRemainder(dividingBy: 60)) / 60, fmt(w.elapsed), w.running ? "Running" : "Stopwatch")
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    QuietButton(title: w.running ? "Pause" : "Start", symbol: w.running ? "pause.fill" : "play.fill", primary: true) { w.toggle() }
                    QuietButton(title: "Lap", symbol: "flag") { w.lap() }
                    QuietButton(title: "Reset", symbol: "arrow.counterclockwise") { w.reset() }
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(w.laps.enumerated()), id: \.offset) { i, lap in
                            HStack {
                                Text("Lap \(w.laps.count - i)").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                                Spacer()
                                Text(fmt(lap)).font(CoveType.figure(Tokens.Size.sm)).primaryText()
                            }
                        }
                    }
                }
                .frame(maxHeight: 44)
            }
            Spacer()
        }
    }

    private func phaseName(_ p: String?) -> String {
        switch p {
        case "focus": "Focus"
        case "short_break": "Short break"
        case "long_break": "Long break"
        default: "Ready"
        }
    }
}

// MARK: Notes

struct NotesPage: View {
    @EnvironmentObject var model: IslandModel
    @State private var picked: UUID?
    @State private var text = ""

    var body: some View {
        let notes = model.notes.notes
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 6) {
                Button {
                    let n = model.notes.add()
                    picked = n.id
                    text = ""
                } label: {
                    Label("New note", systemImage: "square.and.pencil").font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText()
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 10).frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Tokens.ink3))
                }
                .buttonStyle(.plain)
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(notes) { n in
                            Button { picked = n.id; text = n.text } label: {
                                HStack(spacing: 8) {
                                    RoundedRectangle(cornerRadius: 2).fill(Color(hex: n.color)).frame(width: 4, height: 26)
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(n.title).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText().lineLimit(1)
                                        Text(n.updated.formatted(.relative(presentation: .named))).font(CoveType.ui(Tokens.Size.xs)).mutedText()
                                    }
                                    Spacer(minLength: 0)
                                    if model.notes.isFloating(n.id) { Image(systemName: "pin.fill").font(.system(size: 9)).mutedText() }
                                }
                                .padding(.horizontal, 8).frame(height: 38)
                                .background(RoundedRectangle(cornerRadius: 8).fill(picked == n.id ? Tokens.ink3 : .clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .frame(width: 190)
            if let id = picked, let note = notes.first(where: { $0.id == id }) {
                VStack(alignment: .leading, spacing: 8) {
                    TextEditor(text: $text)
                        .font(CoveType.ui(Tokens.Size.md))
                        .scrollContentBackground(.hidden)
                        .foregroundStyle(Tokens.textPrimary)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: note.color).opacity(0.10)))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: note.color).opacity(0.35)))
                        .onChange(of: text) { model.notes.update(id, text: $0); Sounds.play(.type) }
                        .onHover { model.holdOpen = $0 }
                        .onDisappear { model.holdOpen = false }
                    HStack(spacing: 8) {
                        QuietButton(title: model.notes.isFloating(id) ? "Fold back" : "Float on desktop", symbol: "pin") { model.notes.toggleFloat(id) }
                        QuietButton(title: "Colour", symbol: "paintpalette") { model.notes.recolour(id) }
                        Spacer()
                        QuietButton(title: "Delete", symbol: "trash") { model.notes.delete(id); picked = nil }
                    }
                }
            } else {
                Empty(text: notes.isEmpty ? "Quick notes, kept on this Mac" : "Pick a note, or start a new one")
            }
        }
        .onAppear {
            if picked == nil, let first = notes.first { picked = first.id; text = first.text }
        }
    }
}

// MARK: Habits

/// The day's habits as chips: tap to tick, with the streak beside each.
struct HabitChips: View {
    @EnvironmentObject var model: IslandModel
    @State private var adding = false
    @State private var name = ""

    var body: some View {
        HStack(spacing: 6) {
            ForEach(model.habits.habits) { h in
                let done = model.habits.doneToday(h)
                let streak = model.habits.streak(h)
                Button {
                    model.habits.toggle(h)
                    if !done { GlimVoice.chirp("happy") }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 11))
                        Text(h.name).font(CoveType.ui(Tokens.Size.sm, .medium)).lineLimit(1)
                        if streak > 1 { Text("\(streak)").font(CoveType.figure(Tokens.Size.xs)).foregroundStyle(Tokens.warn) }
                    }
                    .padding(.horizontal, 8).frame(height: 24)
                    .foregroundStyle(done ? Tokens.accentInk : Tokens.textSecondary)
                    .background(Capsule().fill(done ? Accent.now : Tokens.ink3))
                }
                .buttonStyle(.plain)
                .contextMenu { Button("Remove \(h.name)") { model.habits.remove(h) } }
                .help(streak > 0 ? "\(streak) day\(streak == 1 ? "" : "s") in a row" : "Tick it when it's done")
            }
            if adding {
                TextField("Habit", text: $name).textFieldStyle(.plain).font(CoveType.ui(Tokens.Size.sm)).frame(width: 80)
                    .onSubmit {
                        if !name.trimmingCharacters(in: .whitespaces).isEmpty { model.habits.add(name) }
                        name = ""; adding = false; model.holdOpen = false
                    }
                    .onDisappear { model.holdOpen = false }
            } else {
                Button { adding = true; model.holdOpen = true } label: {
                    Image(systemName: "plus").font(.system(size: 10, weight: .medium)).mutedText().frame(width: 24, height: 24)
                        .background(Circle().fill(Tokens.ink3))
                }
                .buttonStyle(.plain).help("Add a habit")
            }
        }
    }
}

// MARK: Prompter

/// A teleprompter in the island: your script scrolls past at the speed you set, the line to read lit in the
/// middle. It can mirror for a glass prompter, and the island stays open while it runs.
struct PrompterPage: View {
    @EnvironmentObject var model: IslandModel
    @AppStorage("prompterScript") private var script = "Paste your script here.\n\nGlim scrolls it past while you talk, the line to read lit in the middle.\n\nSet the speed, press play, and look at the camera."
    @AppStorage("prompterSpeed") private var speed = 28.0
    @AppStorage("prompterMirror") private var mirror = false
    @State private var playing = false
    @State private var editing = false
    @State private var offset: CGFloat = 0
    @State private var startedAt: Date?
    @State private var startOffset: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if editing {
                TextEditor(text: $script)
                    .font(CoveType.ui(Tokens.Size.md)).scrollContentBackground(.hidden)
                    .padding(8).background(RoundedRectangle(cornerRadius: 10).fill(Tokens.ink2))
                    .onChange(of: script) { _ in Sounds.play(.type) }
            } else {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !playing)) { context in
                    let y = playing ? startOffset + CGFloat(context.date.timeIntervalSince(startedAt ?? context.date)) * speed : offset
                    GeometryReader { geo in
                        Text(script)
                            .font(CoveType.ui(Tokens.Size.xl + 2, .medium))
                            .foregroundStyle(Tokens.textPrimary)
                            .lineSpacing(8)
                            .frame(width: geo.size.width, alignment: .leading)
                            .offset(y: geo.size.height / 2 - y)
                            .scaleEffect(x: mirror ? -1 : 1, y: 1)
                            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black.opacity(0.35), location: 0.25),
                                                         .init(color: .black, location: 0.45), .init(color: .black, location: 0.55),
                                                         .init(color: .black.opacity(0.35), location: 0.75), .init(color: .clear, location: 1)],
                                                  startPoint: .top, endPoint: .bottom))
                    }
                    .clipped()
                }
                .overlay(alignment: .leading) { Rectangle().fill(Accent.now).frame(width: 3, height: 26) }
            }
            HStack(spacing: 8) {
                QuietButton(title: playing ? "Pause" : "Play", symbol: playing ? "pause.fill" : "play.fill", primary: true) { toggle() }
                QuietButton(title: "Restart", symbol: "arrow.up.to.line") { playing = false; offset = 0 }
                QuietButton(title: editing ? "Done" : "Edit script", symbol: "pencil") { playing = false; editing.toggle(); model.holdOpen = editing }
                Spacer()
                Image(systemName: "tortoise").mutedText()
                Slider(value: $speed, in: 8...80).frame(width: 120)
                Image(systemName: "hare").mutedText()
                Toggle("Mirror", isOn: $mirror).toggleStyle(.checkbox).font(CoveType.ui(Tokens.Size.sm))
            }
        }
    }

    private func toggle() {
        if playing {
            offset = startOffset + CGFloat(Date().timeIntervalSince(startedAt ?? .now)) * speed
            playing = false
            model.holdOpen = false
        } else {
            editing = false
            startOffset = offset
            startedAt = .now
            playing = true
            model.holdOpen = true
        }
    }
}


/// What an event holds: when, how long, where, which calendar, and the buttons that matter (join, open in Calendar).
struct EventDetail: View {
    @EnvironmentObject var model: IslandModel
    let event: DayEvent
    let category: EventCategory
    @State private var confirming = false
    @State private var problem: String?

    private func delete(future: Bool) {
        if let why = model.calendar.remove(event, future: future) { problem = why; return }
        Sounds.play(.close)
        model.say("Deleted", event.title, mood: .happy)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                CategoryMark(category: category, size: 10)
                Text(event.title).font(CoveType.ui(Tokens.Size.lg, .medium)).primaryText().lineLimit(3)
            }
            row("clock", when)
            if !event.location.isEmpty { row("mappin.and.ellipse", event.location) }
            row("calendar", event.calendarName + " · " + category.name)
            if let left = untilText { row("hourglass", left) }
            if event.end > .now && !event.allDay {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Remind me before").font(CoveType.ui(Tokens.Size.xs)).mutedText()
                        Spacer()
                        if model.calendar.style.leads?[event.id] != nil {
                            Button("Use default") { model.calendar.style.leads?[event.id] = nil }
                                .buttonStyle(.plain).font(CoveType.ui(Tokens.Size.xs)).foregroundStyle(Accent.now)
                        }
                    }
                    LeadChips(leads: Binding(get: { model.calendar.style.leads?[event.id] ?? model.remind.prefs.leads },
                                             set: { v in
                        var all = model.calendar.style.leads ?? [:]
                        all[event.id] = v
                        model.calendar.style.leads = all
                    }))
                }
            }
            HStack(spacing: 8) {
                if let link = event.link, event.end > .now {
                    QuietButton(title: "Join", symbol: "video", primary: true) { NSWorkspace.shared.open(link) }
                }
                QuietButton(title: "Open in Calendar", symbol: "arrow.up.right") {
                    if let url = URL(string: "ical://") { NSWorkspace.shared.open(url) }
                }
                Spacer(minLength: 0)
                QuietButton(title: "Delete", symbol: "trash") { confirming = true }
            }
            if confirming {
                VStack(alignment: .leading, spacing: 6) {
                    Text(model.calendar.repeats(event) ? "This event repeats." : "Delete this event?").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                    HStack(spacing: 6) {
                        QuietButton(title: model.calendar.repeats(event) ? "Only this one" : "Delete", symbol: "trash", primary: true) { delete(future: false) }
                        if model.calendar.repeats(event) { QuietButton(title: "This and later") { delete(future: true) } }
                        QuietButton(title: "Keep") { confirming = false }
                    }
                    if let problem { Text(problem).font(CoveType.ui(Tokens.Size.xs)).foregroundStyle(Tokens.error) }
                }
            }
        }
        .padding(14).frame(width: 300, alignment: .leading)
        .background(Tokens.ink1)
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(Tokens.textMuted).frame(width: 14)
            Text(text).font(CoveType.ui(Tokens.Size.sm)).secondaryText().fixedSize(horizontal: false, vertical: true)
        }
    }

    private var when: String {
        if event.allDay { return event.start.formatted(.dateTime.weekday(.wide).day().month(.wide)) + " · all day" }
        let mins = Int(event.end.timeIntervalSince(event.start) / 60)
        let length = mins >= 60 ? "\(mins / 60) h" + (mins % 60 == 0 ? "" : " \(mins % 60) min") : "\(mins) min"
        return event.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + " · "
            + event.start.formatted(date: .omitted, time: .shortened) + " – " + event.end.formatted(date: .omitted, time: .shortened) + " (\(length))"
    }

    private var untilText: String? {
        if event.allDay || event.end < .now { return nil }
        let s = event.start.timeIntervalSinceNow
        if s <= 0 { return "Happening now, ends in \(Int(event.end.timeIntervalSinceNow / 60)) min" }
        let m = Int(s / 60)
        return m >= 60 ? "Starts in \(m / 60) h \(m % 60) min" : "Starts in \(m) min"
    }
}

/// The day at a glance, over the Calendar: how many events, what is next, how long you are free, what is due.
struct DaySummary: View {
    @EnvironmentObject var model: IslandModel
    let day: Date

    var body: some View {
        let cal = Calendar.current
        let events = model.calendar.events(on: day).filter { !$0.allDay }
        let upcoming = events.filter { $0.end > .now || !cal.isDateInToday(day) }
        let due = model.marks.filter { cal.isDate($0.end, inSameDayAs: day) && $0.kind != .todo }
        let week = model.marks.filter { $0.kind != .todo && $0.end > .now && $0.end < .now.addingTimeInterval(7 * 86400) }
        let busy = events.reduce(0.0) { $0 + $1.end.timeIntervalSince($1.start) } / 3600
        HStack(spacing: 6) {
            chip("calendar", "\(events.count) event\(events.count == 1 ? "" : "s")", Accent.now)
            chip("clock", busy < 0.1 ? "Free all day" : String(format: "%.1f h booked", busy), Tokens.info)
            chip("flag", due.isEmpty ? "\(week.count) due this week" : "\(due.count) due today", due.isEmpty ? Tokens.textMuted : Tokens.warn)
            if cal.isDateInToday(day), let next = upcoming.first(where: { $0.start > .now }) {
                let m = Int(next.start.timeIntervalSinceNow / 60)
                chip("arrow.right", "\(next.title) in " + (m >= 60 ? "\(m / 60) h" : "\(m) min"), Tokens.textSecondary)
            }
            Spacer(minLength: 0)
        }
    }

    private func chip(_ symbol: String, _ text: String, _ tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 10)).foregroundStyle(tint)
            Text(text).font(CoveType.ui(Tokens.Size.xs, .medium)).secondaryText().lineLimit(1)
        }
        .padding(.horizontal, 8).frame(height: 22)
        .background(Capsule().fill(Tokens.ink2))
        .overlay(Capsule().strokeBorder(Tokens.line))
    }
}


/// Refresh the calendars now (Google, iCloud…): spins while the accounts sync, and says when it last did.
struct RefreshButton: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        Button { Sounds.play(.tap); model.calendar.refresh() } label: {
            Image(systemName: "arrow.clockwise").font(.system(size: 12)).primaryText().frame(width: 28, height: 28)
                .rotationEffect(.degrees(model.calendar.syncing ? 360 : 0))
                .animation(model.calendar.syncing ? .linear(duration: 0.9).repeatForever(autoreverses: false) : .default, value: model.calendar.syncing)
        }
        .buttonStyle(.plain)
        .help(model.calendar.lastSynced.map { "Refresh from Google Calendar. Synced " + $0.formatted(.relative(presentation: .named)) } ?? "Refresh from Google Calendar")
        .accessibilityLabel("Refresh the calendar")
    }
}
