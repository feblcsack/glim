// SPDX-License-Identifier: GPL-3.0-or-later
// What is due on the Calendar besides events: deadlines (Reminders), tasks with a deadline and to-dos planned for a
// day, and the timeline that lays all of it, events included, out from when to when.

import SwiftUI

/// Something that is not an event but belongs on the calendar.
struct Mark: Identifiable, Equatable {
    enum Kind { case deadline, task, todo }
    let id: String
    let title: String
    let kind: Kind
    /// Where it begins (a task: when its deadline was set) and where it is due.
    let start: Date
    let end: Date
    /// False for a to-do planned for a day, which has no hour.
    let timed: Bool
    var reminder: DueItem?
    var taskID: UInt64?

    var symbol: String { kind == .deadline ? "flag.fill" : kind == .task ? "checklist" : "circle" }
    var kindName: String { kind == .deadline ? "Deadline" : kind == .task ? "Task" : "To-do" }
}

extension IslandModel {
    /// Every deadline, task and planned to-do that is not done.
    var marks: [Mark] {
        var all: [Mark] = calendar.due.map {
            Mark(id: "d-" + $0.id, title: $0.title, kind: .deadline, start: $0.due, end: $0.due, timed: true, reminder: $0)
        }
        for t in todo.items where !t.done {
            let m = taskMeta.meta(t.id)
            if let due = m.deadline {
                all.append(Mark(id: "t-\(t.id)", title: t.title, kind: m.kind == "deadline" ? .deadline : .task, start: min(m.since ?? due, due), end: due, timed: true, taskID: t.id))
            } else if let day = m.day {
                all.append(Mark(id: "t-\(t.id)", title: t.title, kind: .todo, start: day, end: day, timed: false, taskID: t.id))
            }
        }
        return all.sorted { $0.end < $1.end }
    }

    /// The ones due on `day`, or still running on it (a task between being set and being due).
    func marks(on day: Date) -> [Mark] {
        let cal = Calendar.current
        let from = cal.startOfDay(for: day), to = cal.date(byAdding: .day, value: 1, to: from)!
        return marks.filter { $0.start < to && $0.end >= from }
    }

    func category(for mark: Mark) -> EventCategory {
        let id = mark.kind == .deadline ? "deadline" : mark.kind == .task ? "focus" : "todo"
        return calendar.style.categories.first { $0.id == id } ?? EventCategory.defaults.first { $0.id == id } ?? EventCategory.defaults[0]
    }

    func complete(_ mark: Mark) {
        if let item = mark.reminder { calendar.complete(item) }
        if let id = mark.taskID { todo.run("set_done", ["id": id, "done": true, "now": Core.nowMs]) }
    }

    func remove(_ mark: Mark) {
        if let item = mark.reminder { calendar.remove(item) }
        if let id = mark.taskID { taskMeta.forget(id); todo.run("remove", ["id": id]) }
    }
}

/// A deadline, task or to-do in the day's list: its mark, when it is due and a tick to finish it.
struct MarkRow: View {
    @EnvironmentObject var model: IslandModel
    let mark: Mark
    let day: Date

    var body: some View {
        let c = model.category(for: mark)
        let overdue = mark.end < .now
        HStack(spacing: 8) {
            Button { Sounds.play(.tap); model.complete(mark) } label: {
                Image(systemName: "circle").font(.system(size: 13)).foregroundStyle(Color(hex: c.color))
            }
            .buttonStyle(.plain).help("Mark done")
            VStack(alignment: .leading, spacing: 0) {
                Text(mark.title).font(CoveType.ui(Tokens.Size.md)).primaryText().lineLimit(1)
                Text(detail).font(CoveType.ui(Tokens.Size.xs)).foregroundStyle(overdue ? Tokens.error : Tokens.textMuted).lineLimit(1)
            }
            Spacer()
            Text(mark.kindName.uppercased()).font(CoveType.ui(9, .medium)).foregroundStyle(Color(hex: c.color))
        }
        .padding(.horizontal, 8).frame(height: 34)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: c.color).opacity(0.08)))
        .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 1).fill(Color(hex: c.color)).frame(width: 2, height: 18) }
        .contextMenu {
            Button("Mark done") { model.complete(mark) }
            Button("Delete", role: .destructive) { model.remove(mark) }
        }
    }

    private var detail: String {
        let cal = Calendar.current
        switch mark.kind {
        case .todo: return "Planned for the day"
        case .deadline:
            return (mark.end < .now ? "Overdue · " : "Due ") + mark.end.formatted(date: .abbreviated, time: .shortened)
        case .task:
            let due = cal.isDate(mark.end, inSameDayAs: day)
            let when = mark.end.formatted(date: due ? .omitted : .abbreviated, time: .shortened)
            return due ? "Done by \(when)" : "Running · due \(when)"
        }
    }
}

/// Everything on the calendar over two weeks, from when to when: an event is a bar from its start to its end, a task
/// a bar from the day its deadline was set to the deadline, a deadline a flag at its moment, a to-do a dot on its day.
struct RangeTimeline: View {
    @EnvironmentObject var model: IslandModel
    var onPick: (Date) -> Void = { _ in }

    private struct Row: Identifiable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let category: EventCategory
        let kind: Int // 0 event, 1 deadline, 2 task, 3 to-do
    }

    private let days = 14
    private let rowHeight: CGFloat = 24

    var body: some View {
        let cal = Calendar.current
        let focus = model.calendar.focus
        let first = cal.dateInterval(of: .weekOfYear, for: focus)?.start ?? cal.startOfDay(for: focus)
        let last = cal.date(byAdding: .day, value: days, to: first)!
        let rows = rows(first, last)
        VStack(spacing: 4) {
            GeometryReader { geo in
                let cell = geo.size.width / CGFloat(days)
                HStack(spacing: 0) {
                    ForEach(0..<days, id: \.self) { i in
                        let day = cal.date(byAdding: .day, value: i, to: first)!
                        let today = cal.isDateInToday(day)
                        VStack(spacing: 1) {
                            Text(day.formatted(.dateTime.weekday(.narrow))).font(CoveType.ui(8, .medium)).mutedText()
                            Text(day.formatted(.dateTime.day())).font(CoveType.figure(Tokens.Size.xs))
                                .foregroundStyle(today ? Tokens.accentInk : Tokens.textSecondary)
                                .frame(width: 18, height: 14).background(Capsule().fill(today ? Accent.now : .clear))
                        }
                        .frame(width: cell)
                    }
                }
            }
            .frame(height: 28)
            Scroller(on: rows.count > 6) {
                GeometryReader { geo in
                    let w = geo.size.width
                    let span = last.timeIntervalSince(first)
                    let x = { (d: Date) -> CGFloat in w * CGFloat(min(max(d.timeIntervalSince(first) / span, 0), 1)) }
                    ZStack(alignment: .topLeading) {
                        // The days as columns, weekends a shade darker, today a line.
                        ForEach(0..<days, id: \.self) { i in
                            let day = cal.date(byAdding: .day, value: i, to: first)!
                            Rectangle().fill(cal.isDateInWeekend(day) ? Tokens.ink2 : Color.clear)
                                .frame(width: w / CGFloat(days), height: max(CGFloat(rows.count) * rowHeight, 60))
                                .offset(x: w / CGFloat(days) * CGFloat(i))
                            Rectangle().fill(Tokens.line).frame(width: 1, height: max(CGFloat(rows.count) * rowHeight, 60))
                                .offset(x: w / CGFloat(days) * CGFloat(i))
                        }
                        if rows.isEmpty {
                            Text("Nothing in these two weeks").font(CoveType.ui(Tokens.Size.sm)).mutedText()
                                .frame(width: w, height: 60)
                        }
                        ForEach(Array(rows.enumerated()), id: \.element.id) { i, row in
                            bar(row, y: CGFloat(i) * rowHeight, width: w, x: x, first: first, last: last)
                        }
                        if first <= .now, .now < last {
                            Rectangle().fill(Accent.now).frame(width: 1.5, height: max(CGFloat(rows.count) * rowHeight, 60)).offset(x: x(.now))
                        }
                    }
                }
                .frame(height: max(CGFloat(rows.count) * rowHeight, 60))
            }
            .frame(maxHeight: 156, alignment: .top)
            .background(RoundedRectangle(cornerRadius: 8).fill(Tokens.ink1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func rows(_ first: Date, _ last: Date) -> [Row] {
        var out: [Row] = []
        for e in model.calendar.span where e.start < last && e.end > first {
            out.append(Row(id: "e-" + e.id, title: e.title, start: e.start, end: max(e.end, e.start.addingTimeInterval(1800)),
                           category: model.calendar.category(for: e), kind: 0))
        }
        for m in model.marks where m.start < last && m.end >= first {
            out.append(Row(id: m.id, title: m.title, start: m.start, end: m.end, category: model.category(for: m),
                           kind: m.kind == .deadline ? 1 : m.kind == .task ? 2 : 3))
        }
        return out.sorted { ($0.start, $0.end) < ($1.start, $1.end) }
    }

    @ViewBuilder
    private func bar(_ row: Row, y: CGFloat, width w: CGFloat, x: (Date) -> CGFloat, first: Date, last: Date) -> some View {
        let color = Color(hex: row.category.color)
        let x0 = x(row.start), x1 = x(row.end)
        let cell = w / CGFloat(days)
        let isPoint = row.kind == 1 || row.kind == 3
        // A to-do or a deadline is a point; its label sits beside it, on the side with room.
        let width = isPoint ? 0 : max(x1 - x0, 14)
        let left = isPoint ? x1 : x0
        let labelWidth = CGFloat(row.title.count) * 5.6 + 8
        let roomRight = w - (isPoint ? x1 + 8 : x0 + width + 4)
        Group {
            if isPoint {
                CategoryMark(category: row.category, size: 9).position(x: min(max(left, 6), w - 6), y: rowHeight / 2)
                let right = roomRight > labelWidth
                Text(row.title).font(CoveType.ui(Tokens.Size.xs)).secondaryText().lineLimit(1)
                    .frame(width: labelWidth, alignment: right ? .leading : .trailing)
                    .offset(x: right ? left + 8 : max(0, left - 8 - labelWidth))
                    .frame(height: rowHeight)
                    .allowsHitTesting(false)
            } else {
                RoundedRectangle(cornerRadius: 5)
                    .fill(color.opacity(row.kind == 2 ? 0.28 : 0.38))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(color.opacity(0.8), lineWidth: row.kind == 2 ? 1 : 0))
                    .frame(width: width, height: rowHeight - 8)
                    .offset(x: x0, y: 4)
                if row.kind == 2 {
                    Image(systemName: "flag.fill").font(.system(size: 9)).foregroundStyle(color)
                        .position(x: min(x1, w - 6), y: rowHeight / 2)
                }
                let inside = width > labelWidth + 8
                Text(row.title).font(CoveType.ui(Tokens.Size.xs, .medium)).primaryText().lineLimit(1)
                    .offset(x: inside ? x0 + 6 : (roomRight > labelWidth ? x0 + width + 6 : max(0, x0 - labelWidth - 2)),
                            y: 0)
                    .frame(height: rowHeight, alignment: .center)
                    .frame(width: w, alignment: .leading)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: w, height: rowHeight, alignment: .topLeading)
        .offset(y: y)
        .contentShape(Rectangle().inset(by: 0))
        .onTapGesture { onPick(row.start < first ? first : row.start) }
        .help("\(row.title) · \(row.start.formatted(date: .abbreviated, time: .shortened)) → \(row.end.formatted(date: .abbreviated, time: .shortened))")
        .opacity(cell > 0 ? 1 : 0)
    }
}


/// A scroll view only when there is more than fits, so a short timeline is a plain view.
private struct Scroller<Content: View>: View {
    let on: Bool
    @ViewBuilder let content: Content

    var body: some View {
        if on { ScrollView { content } } else { content }
    }
}
