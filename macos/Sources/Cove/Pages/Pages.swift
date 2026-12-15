// SPDX-License-Identifier: GPL-3.0-or-later
// Each page of the open island.

import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: Home

struct HomePage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            welcome
            HStack(spacing: 10) {
                GlowCard {
                    Text("Playing").font(CoveType.ui(Tokens.Size.xs, .medium)).mutedText()
                    if let track = model.nowPlaying.track {
                        HStack(spacing: 8) {
                            Artwork(image: track.artwork, size: 32)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(track.shownTitle).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText().lineLimit(1)
                                Text(track.artist).font(CoveType.ui(Tokens.Size.xs)).secondaryText().lineLimit(1)
                            }
                        }
                    } else {
                        Text("Nothing playing").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                    }
                }
                .onTapGesture { model.go(to: .music) }
                Card(title: "Focus") {
                    if let v = model.timer.view, v.phase != "idle" {
                        Text(Duration.milliseconds(v.remaining_ms).formatted(.time(pattern: .minuteSecond)))
                            .font(CoveType.figure(Tokens.Size.lg)).primaryText()
                    } else {
                        HStack {
                            Text("\(model.settings.focusMinutes) min").font(CoveType.figure(Tokens.Size.lg)).mutedText()
                            Spacer(minLength: 0)
                            Button { model.timer.toggle() } label: {
                                Image(systemName: "play.fill").font(.system(size: 10)).foregroundStyle(Tokens.accentInk)
                                    .frame(width: 24, height: 24).background(Circle().fill(Accent.now))
                            }.buttonStyle(.plain).accessibilityLabel("Start focus")
                        }
                    }
                }
                Card(title: nextTitle) {
                    if let e = model.calendar.events.first(where: { $0.end > .now }) {
                        Text(e.title).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText().lineLimit(1)
                        Text(e.allDay ? "All day" : e.start.formatted(date: .omitted, time: .shortened)).font(CoveType.ui(Tokens.Size.xs)).secondaryText()
                    } else {
                        Text(model.calendar.allowed ? "Nothing on" : "Allow Calendar").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                    }
                }
                .onTapGesture { model.go(to: .calendar) }
            }
            .frame(height: 76)
        }
    }

    /// Glim, large for a Home page but small enough to leave room: she says hello, and the sky is beside her.
    private var welcome: some View {
        let name = model.settings.yourName
        let w = model.weather.now
        return HStack(alignment: .center, spacing: 14) {
            if model.settings.companion {
                PettableGlim(mood: model.landed != nil || model.welcoming ? .happy : model.glimMood(), scale: 3, look: model.glimLook())
                    .frame(width: 84, height: 72)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(model.landed?.text ?? (model.welcoming ? (name.isEmpty ? "Hi" : "Hi, \(name)") : greeting(name))).font(CoveType.ui(Tokens.Size.lg, .medium)).primaryText().lineLimit(1)
                if let w {
                    let d = WeatherService.describe(w.code, day: w.isDay)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(Int(w.temperature.rounded()))°").font(CoveType.figure(Tokens.Size.figure)).primaryText()
                        VStack(alignment: .leading, spacing: 1) {
                            Text(d.text).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText()
                            Text("H \(Int(w.high.rounded()))° · L \(Int(w.low.rounded()))°").font(CoveType.ui(Tokens.Size.xs)).secondaryText()
                        }
                    }
                    let s = model.weather.rainSummary
                    Text(s.advice.isEmpty ? s.headline : s.advice).font(CoveType.ui(Tokens.Size.xs)).mutedText().lineLimit(1)
                } else {
                    Text(model.weather.problem ?? "Reading the sky").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                }
            }
            Spacer(minLength: 0)
            if w != nil, !Rendering.snapshot {
                RainChart(hours: Array(model.weather.ahead.prefix(8))).frame(width: 130, height: 64)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: Tokens.Radius.card).fill(Tokens.ink2))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.card).strokeBorder(Tokens.line))
    }

    private func greeting(_ name: String) -> String {
        let h = Calendar.current.component(.hour, from: .now)
        let word = h < 5 ? "Still up" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
        return name.isEmpty ? word : "\(word), \(name)"
    }

    private var nextTitle: String { "Today, " + Date().formatted(.dateTime.weekday(.abbreviated).day()) }
}

struct Artwork: View {
    let image: NSImage?
    var size: CGFloat
    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            } else {
                Rectangle().fill(Tokens.ink3).overlay(Image(systemName: "music.note").mutedText())
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size > 60 ? 12 : 8))
    }
}

// MARK: Music

/// As Isle's: the cover, the song and its controls on the left; its words rolling by on the right.
struct MusicPage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        if let track = model.nowPlaying.track {
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Artwork(image: track.artwork, size: 72)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.shownTitle).font(CoveType.ui(Tokens.Size.lg, .medium)).primaryText().lineLimit(2)
                            Text([track.artist, track.album].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(CoveType.ui(Tokens.Size.sm)).secondaryText().lineLimit(1)
                            if !track.app.isEmpty {
                                Text(track.app).font(CoveType.ui(Tokens.Size.xs)).mutedText().lineLimit(1)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        VStack(spacing: 4) {
                            TideLine(level: track.duration > 0 ? track.position / track.duration : 0, live: track.playing, rows: 3)
                            HStack {
                                Text(time(track.position)); Spacer(); Text("-" + time(max(0, track.duration - track.position)))
                            }
                            .font(CoveType.figure(Tokens.Size.xs)).mutedText()
                        }
                    }
                    HStack(spacing: 8) {
                        Spacer()
                        IconButton(symbol: "backward.fill", label: "Previous") { model.nowPlaying.previous() }
                        IconButton(symbol: track.playing ? "pause.fill" : "play.fill", size: 22, label: track.playing ? "Pause" : "Play") { model.nowPlaying.playPause() }
                        IconButton(symbol: "forward.fill", label: "Next") { model.nowPlaying.next() }
                        Spacer()
                        IconButton(symbol: model.showingLyrics ? "quote.bubble.fill" : "quote.bubble", label: "Lyrics") { model.showingLyrics.toggle() }
                    }
                }
                .frame(width: model.showingLyrics ? 250 : nil)
                if model.showingLyrics {
                    LyricsView(track: track)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
            }
        } else {
            Empty(text: "Play something in Spotify, Music, YouTube or any app")
        }
    }

    private func time(_ s: Double) -> String {
        guard s.isFinite, s > 0 else { return "0:00" }
        return Duration.seconds(s).formatted(.time(pattern: .minuteSecond))
    }
}

/// The words, the line being sung large and bright, the ones around it smaller and dimmer, moving up as it goes.
struct LyricsView: View {
    @EnvironmentObject var model: IslandModel
    let track: Track

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let lines = model.lyrics.lines
            let i = model.lyrics.current(at: track.position)
            VStack(alignment: .leading, spacing: 8) {
                if model.lyrics.loading {
                    Text("Looking for the words").font(CoveType.ui(Tokens.Size.md)).mutedText()
                } else if lines.isEmpty {
                    Text(track.title.isEmpty ? "No words for this one" : "No lyrics found for this song")
                        .font(CoveType.ui(Tokens.Size.md)).secondaryText()
                    Text("From LRCLIB").font(CoveType.ui(Tokens.Size.xs)).mutedText()
                } else if model.lyrics.synced {
                    let first = max(0, (i ?? -1) - 1)
                    ForEach(Array(lines.enumerated().dropFirst(first).prefix(6)), id: \.offset) { index, line in
                        let now = index == i
                        let past = i.map { index < $0 } ?? false
                        Text(line.text.isEmpty ? "♪" : line.text)
                            .font(CoveType.ui(now ? Tokens.Size.xl : Tokens.Size.lg, now ? .semibold : .medium))
                            .foregroundStyle(now ? Tokens.textPrimary : past ? Tokens.textMuted.opacity(0.6) : Tokens.textSecondary.opacity(0.75))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    // Words without times: all of them, quietly.
                    Text(lines.prefix(8).map(\.text).joined(separator: "\n"))
                        .font(CoveType.ui(Tokens.Size.md)).secondaryText()
                }
                Spacer(minLength: 0)
            }
            .animation(.easeOut(duration: Tokens.Motion.enter), value: i)
        }
    }
}

// MARK: Tasks, reminders, bottles

struct TasksPage: View {
    @EnvironmentObject var model: IslandModel
    @State private var tab = 0
    @State private var text = ""
    @State private var newDeadline: Date?
    @State private var picking = false
    @State private var custom = false
    @State private var bottleKind = "app"
    @State private var bottleTarget = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Choice(selection: $tab, options: [(0, "Tasks"), (1, "Reminders"), (2, "Bottles")])
            switch tab {
            case 0: tasks
            case 1: reminders
            default: bottles
            }
        }
    }

    private var tasks: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Field(prompt: "Add a task", text: $text) { addTask() }
                Button { Sounds.play(.tap); picking.toggle() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: newDeadline == nil ? "calendar.badge.clock" : "calendar.badge.checkmark").font(.system(size: 12))
                        if let d = newDeadline { Text(d.formatted(.dateTime.day().month(.abbreviated).hour().minute())).font(CoveType.ui(Tokens.Size.xs, .medium)) }
                    }
                    .padding(.horizontal, 10).frame(height: 32)
                    .foregroundStyle(newDeadline == nil ? Tokens.textMuted : Accent.now)
                    .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink3))
                }
                .buttonStyle(.plain).help("When it has to be done")
                .popover(isPresented: $picking, arrowEdge: .bottom) {
                    DeadlinePicker(date: $newDeadline).environmentObject(model)
                }
            }
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(sortedTasks) { item in TaskRowView(item: item) }
                }
            }
        }
    }

    /// Open tasks by their deadline (no deadline last, in the order added), finished ones at the bottom.
    private var sortedTasks: [TaskItem] {
        model.todo.items.enumerated().sorted { a, b in
            if a.element.done != b.element.done { return !a.element.done }
            let da = model.taskMeta.meta(a.element.id).deadline, db = model.taskMeta.meta(b.element.id).deadline
            switch (da, db) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.offset < b.offset
            }
        }.map(\.element)
    }

    private func addTask() {
        let title = text
        let before = Set(model.todo.items.map(\.id))
        model.todo.run("add", ["title": title])
        if let deadline = newDeadline, let made = model.todo.items.first(where: { !before.contains($0.id) }) {
            model.taskMeta.set(made.id) { $0.deadline = deadline }
        }
        newDeadline = nil
    }

    static func at(hour: Int, daysAhead: Int) -> Date {
        let cal = Calendar.current
        let day = cal.date(byAdding: .day, value: daysAhead, to: .now) ?? .now
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }

    private var reminders: some View {
        VStack(alignment: .leading, spacing: 8) {
            Field(prompt: "Remind me in 20 min to stretch", text: $text) { addReminder(text) }
            HStack(spacing: 6) {
                Text("Remind me in").font(CoveType.ui(Tokens.Size.xs)).mutedText()
                ForEach([5, 10, 15, 30, 60], id: \.self) { m in
                    QuietButton(title: m < 60 ? "\(m) min" : "1 h", primary: false) { quickReminder(m) }
                }
                QuietButton(title: "Custom", symbol: "slider.horizontal.3") { custom.toggle() }
                    .popover(isPresented: $custom, arrowEdge: .bottom) {
                        CustomReminder { minutes in quickReminder(minutes); custom = false }
                            .environmentObject(model)
                    }
                Spacer(minLength: 0)
            }
            ForEach(model.reminders.items) { r in
                Row {
                    Image(systemName: "bell").mutedText()
                    Text(r.text).font(CoveType.ui(Tokens.Size.md)).primaryText()
                    Spacer()
                    Text(Date(timeIntervalSince1970: Double(r.due_ms) / 1000).formatted(date: .omitted, time: .shortened)).font(CoveType.figure(Tokens.Size.sm)).mutedText()
                    IconButton(symbol: "xmark", size: 11, label: "Dismiss") { model.reminders.run("dismiss", ["id": r.id]) }
                }
            }
            Spacer()
        }
    }

    /// A reminder in `minutes`, about what is typed (or just "Reminder"). The chips under the field.
    private func quickReminder(_ minutes: Int) {
        let words = text.trimmingCharacters(in: .whitespaces)
        model.reminders.run("add", ["text": words.isEmpty ? "Reminder" : words, "due": Int64(Date().addingTimeInterval(Double(minutes) * 60).timeIntervalSince1970 * 1000)])
        text = ""
        model.say("Okay, in \(minutes < 60 ? "\(minutes) min" : "1 hour")", mood: .happy)
    }

    /// "in 20 min to stretch" or "at 15:30 call Ana"; anything else is due in an hour.
    private func addReminder(_ text: String) {
        var due = Date().addingTimeInterval(3600)
        var words = text.replacingOccurrences(of: "^remind me ", with: "", options: [.regularExpression, .caseInsensitive])
        if let m = words.range(of: #"^in (\d+) ?(min|minutes|m|hours|hour|h)\b( to)? ?"#, options: .regularExpression) {
            let part = String(words[m])
            let n = Double(part.filter(\.isNumber)) ?? 60
            due = Date().addingTimeInterval(part.contains("h") ? n * 3600 : n * 60)
            words.removeSubrange(m)
        } else if let m = words.range(of: #"^at (\d{1,2})[:.](\d{2}) ?"#, options: .regularExpression) {
            let digits = words[m].split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
            if digits.count == 2, let d = Calendar.current.date(bySettingHour: digits[0], minute: digits[1], second: 0, of: .now) {
                due = d < .now ? d.addingTimeInterval(86400) : d
            }
            words.removeSubrange(m)
        }
        model.reminders.run("add", ["text": words.isEmpty ? text : words, "due": Int64(due.timeIntervalSince1970 * 1000)])
    }

    private var bottles: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Field(prompt: "A note to your future self", text: $text) { throwBottle() }
                Choice(selection: $bottleKind, options: [("app", "App opens"), ("wifi", "Wi-Fi")])
                TextField(bottleKind == "app" ? "Figma" : "Network name", text: $bottleTarget)
                    .textFieldStyle(.plain).font(CoveType.ui(Tokens.Size.md)).padding(.horizontal, 10).frame(width: 120, height: 32)
                    .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink3))
            }
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(model.bottles.items.reversed()) { b in
                        Row {
                            Image(systemName: b.landed_ms == nil ? "water.waves" : "envelope.open").foregroundStyle(b.landed_ms == nil ? Tokens.info : Tokens.textMuted)
                            Text(b.text).font(CoveType.ui(Tokens.Size.md)).primaryText().lineLimit(1)
                            Spacer()
                            Text(b.landed_ms == nil ? b.triggerText : "Washed up").font(CoveType.ui(Tokens.Size.sm)).mutedText()
                            IconButton(symbol: "xmark", size: 11, label: "Remove") { model.bottles.run("remove", ["id": b.id]) }
                        }
                    }
                }
            }
        }
    }

    private func throwBottle() {
        let target = bottleTarget.trimmingCharacters(in: .whitespaces)
        guard !target.isEmpty else { return }
        model.throwBottle(text, trigger: bottleKind == "app" ? ["kind": "app", "app": target] : ["kind": "wifi", "ssid": target])
        bottleTarget = ""
    }
}

struct Row<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var hover = false
    var body: some View {
        HStack(spacing: 10) { content }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(hover ? Tokens.ink3 : .clear))
            .onHover { hover = $0 }
    }
}

// MARK: Clipboard

struct ClipboardPage: View {
    @EnvironmentObject var model: IslandModel
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Field(prompt: "Search", text: $query) {}
            let shown = model.clipboard.clips.filter { query.isEmpty || $0.text.localizedCaseInsensitiveContains(query) }
            if shown.isEmpty {
                Empty(text: "Copy something and it shows up here")
            }
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(shown) { clip in
                        Row {
                            Image(systemName: clip.text.hasPrefix("http") ? "link" : "text.alignleft").mutedText().frame(width: 16)
                            Text(clip.text.replacingOccurrences(of: "\n", with: " ")).font(CoveType.ui(Tokens.Size.md)).primaryText().lineLimit(1)
                            Spacer()
                            IconButton(symbol: clip.pinned ? "pin.fill" : "pin", size: 11, label: clip.pinned ? "Unpin" : "Pin") { model.clipboard.togglePin(clip) }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { model.clipboard.copy(clip.text) }
                    }
                }
            }
        }
    }
}

// MARK: Files

struct FilesPage: View {
    @EnvironmentObject var model: IslandModel
    @State private var targeted = false
    @State private var picked: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(model.tray.isEmpty ? "Shelf" : "\(model.tray.count) on the shelf").font(CoveType.ui(Tokens.Size.sm, .medium)).secondaryText()
                Spacer()
                if !model.tray.isEmpty {
                    QuietButton(title: "Copy all", symbol: "doc.on.doc") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.writeObjects(model.tray as [NSURL])
                    }
                    QuietButton(title: "Clear", symbol: "xmark") { model.tray.forEach(model.removeFromTray) }
                }
            }
            if model.tray.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray.and.arrow.down").font(.system(size: 22)).foregroundStyle(Accent.now)
                    Text("Drop files, pictures or text on the island").font(CoveType.ui(Tokens.Size.md, .medium)).primaryText()
                    Text(model.settings.shelfCopy ? "Glim keeps a copy, so they stay here until you take them out"
                                                  : "Glim keeps a link to each file, ready to drag out again")
                        .font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: Tokens.Radius.card).strokeBorder(Tokens.line, style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(model.tray, id: \.self) { url in item(url) }
                    }
                    .padding(.vertical, 2)
                }
                Text("Drag out to use · double-click to open · right-click for more").font(CoveType.ui(Tokens.Size.xs)).mutedText()
            }
            if model.settings.harbor, !model.harbor.peers.filter(\.trusted).isEmpty {
                Text("Files dropped here also go to your other computers in Harbor").font(CoveType.ui(Tokens.Size.xs)).mutedText()
            }
        }
        .onDrop(of: Shelf.types, isTargeted: $targeted) { model.accept($0) }
    }

    private func item(_ url: URL) -> some View {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).flatMap { $0 }
        return VStack(spacing: 6) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 52, height: 52)
            Text(url.lastPathComponent).font(CoveType.ui(Tokens.Size.xs, .medium)).primaryText().lineLimit(1).truncationMode(.middle)
            Text(size.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) } ?? "Folder")
                .font(CoveType.figure(Tokens.Size.xs)).mutedText()
        }
        .frame(width: 96)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Tokens.Radius.card).fill(picked == url ? Tokens.ink3 : Tokens.ink2))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.card).strokeBorder(picked == url ? Accent.now.opacity(0.5) : Tokens.line))
        .onTapGesture(count: 2) { Sounds.play(.open); NSWorkspace.shared.open(url) }
        .onTapGesture { Sounds.play(.tap); picked = url }
        .onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(url) }
            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            Button("Copy") { NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([url as NSURL]) }
            Divider()
            Button(Shelf.owns(url) ? "Remove (to the Trash)" : "Remove from the shelf") { model.removeFromTray(url) }
        }
        .help(url.path)
    }
}

// MARK: Devices

struct DevicesPage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let b = model.system.battery {
                device(name: Host.current().localizedName ?? "This Mac", symbol: model.system.charging ? "bolt" : "laptopcomputer", percent: b, live: model.system.charging)
            }
            ForEach(model.system.devices) { d in
                device(name: d.name, symbol: d.kind == "keyboard" ? "keyboard" : d.kind == "mouse" ? "computermouse" : "headphones", percent: d.percent, live: false)
            }
            if model.system.devices.isEmpty {
                Text("Bluetooth devices that tell their battery show up here").font(CoveType.ui(Tokens.Size.sm)).mutedText().padding(.top, 8)
            }
            Spacer()
        }
    }

    private func device(name: String, symbol: String, percent: Int, live: Bool) -> some View {
        Row {
            Image(systemName: symbol).secondaryText().frame(width: 20)
            Text(name).font(CoveType.ui(Tokens.Size.md)).primaryText().lineLimit(1)
            Spacer()
            TideLine(level: Double(percent) / 100, live: live, rows: 2, tint: percent <= 20 ? Tokens.error : Accent.now).frame(width: 120)
            Text("\(percent)%").font(CoveType.figure(Tokens.Size.sm)).secondaryText().frame(width: 40, alignment: .trailing)
        }
    }
}

// MARK: Agents and the assistant

struct AgentsPage: View {
    @EnvironmentObject var model: IslandModel
    @State private var question = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let request = model.agents.asking.first {
                Card(title: "\(request.provider == "codex" ? "Codex" : "Claude Code") asks · \(request.project)") {
                    Text(request.tool).font(CoveType.ui(Tokens.Size.sm, .medium)).secondaryText()
                    Text(request.input).font(CoveType.code(Tokens.Size.sm)).primaryText().lineLimit(3).textSelection(.enabled)
                    HStack(spacing: 8) {
                        QuietButton(title: "Allow", primary: true) { model.agents.answer(request, "allow") }
                        if request.always { QuietButton(title: "Always") { model.agents.answer(request, "always") } }
                        QuietButton(title: "Deny") { model.agents.answer(request, "deny") }
                    }
                }
                .frame(maxHeight: 150)
            } else {
                HStack(spacing: 12) {
                    BotFace(expression: model.botExpression, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Assistant").font(CoveType.ui(Tokens.Size.md, .medium)).primaryText()
                        Text(model.assistant.provider.map { "Answers with \($0 == "claude" ? "Claude Code" : "Codex")" } ?? "Sign in to Claude Code or Codex to ask")
                            .font(CoveType.ui(Tokens.Size.xs)).mutedText()
                    }
                }
                Field(prompt: model.assistant.provider == nil ? "Ask (needs Claude Code or Codex)" : "Ask anything, or remind me when I open Figma to …", text: $question) {
                    model.assistant.ask(question)
                }
                assistantAnswer
            }
            Spacer(minLength: 0)
            if let last = model.agents.last {
                Text("\(last.provider == "codex" ? "Codex" : "Claude Code") \(last.kind == "done" ? "finished" : "is waiting") in \(last.project)")
                    .font(CoveType.ui(Tokens.Size.xs)).mutedText()
            }
        }
    }

    @ViewBuilder private var assistantAnswer: some View {
        switch model.assistant.step {
        case .idle:
            EmptyView()
        case .thinking:
            Text("Working on it").font(CoveType.ui(Tokens.Size.md)).secondaryText()
        case let .answer(say, command):
            VStack(alignment: .leading, spacing: 8) {
                Text(say).font(CoveType.ui(Tokens.Size.md)).primaryText().textSelection(.enabled)
                if let command {
                    Text(command).font(CoveType.code(Tokens.Size.sm)).primaryText().padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink0))
                    HStack(spacing: 8) {
                        QuietButton(title: "Run", symbol: "play.fill", primary: true) { model.assistant.run(command) }
                        QuietButton(title: "Deny") { model.assistant.reset() }
                    }
                }
            }
        case let .ran(output, ok):
            VStack(alignment: .leading, spacing: 6) {
                Text(ok ? "Done" : "It stopped with an error").font(CoveType.ui(Tokens.Size.sm, .medium)).foregroundStyle(ok ? Tokens.good : Tokens.error)
                Text(output).font(CoveType.code(Tokens.Size.xs)).secondaryText().lineLimit(6)
            }
        case let .failed(why):
            Text(why).font(CoveType.ui(Tokens.Size.md)).foregroundStyle(Tokens.error)
        }
    }
}

// MARK: Harbor

struct HarborPage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let pairing = model.harbor.pairing {
                Card(title: "Pair with \(pairing.name)") {
                    Text("Check this code shows on \(pairing.name) too").font(CoveType.ui(Tokens.Size.md)).secondaryText()
                    Text(pairing.code ?? "").font(CoveType.figure(Tokens.Size.hero)).foregroundStyle(Accent.now)
                    HStack(spacing: 8) {
                        QuietButton(title: "They match", primary: true) { model.harbor.confirmPairing(true) }
                        QuietButton(title: "Cancel") { model.harbor.confirmPairing(false) }
                    }
                }
                .frame(maxHeight: 170)
            }
            HStack {
                Text("Share the clipboard and files tray with Glim on your other computers on this network").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                Spacer()
                Switch(isOn: Binding(get: { model.settings.harbor }, set: { on in
                    model.settings.harbor = on
                    if on { model.harbor.start() } else { model.harbor.stop() }
                }), label: "Harbor")
            }
            ForEach(model.harbor.peers) { peer in
                Row {
                    Circle().fill(peer.connected ? Tokens.good : Tokens.textMuted).frame(width: 6, height: 6)
                    Image(systemName: peer.os == "windows" ? "pc" : peer.os == "linux" ? "terminal" : "laptopcomputer").secondaryText()
                    Text(peer.name).font(CoveType.ui(Tokens.Size.md)).primaryText()
                    Spacer()
                    Text(peer.trusted ? (peer.connected ? "Paired" : "Away") : "Not paired").font(CoveType.ui(Tokens.Size.sm)).mutedText()
                    if peer.trusted { IconButton(symbol: "xmark", size: 11, label: "Forget") { model.harbor.forget(peer) } }
                }
            }
            if model.settings.harbor, model.harbor.peers.isEmpty {
                Text("Looking for Glim on this network").font(CoveType.ui(Tokens.Size.sm)).mutedText()
            }
            Spacer()
        }
    }
}

// MARK: Apps

/// Where today's time went, app by app (counted while Cove runs, from the app in front).
struct AppsPage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            let apps = model.system.appsToday(limit: 6)
            let total = apps.reduce(0) { $0 + $1.seconds }
            let most = max(1, apps.first?.seconds ?? 1)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Self.duration(total)).font(CoveType.figure(Tokens.Size.figure)).primaryText()
                    Text("in apps today").font(CoveType.ui(Tokens.Size.md)).secondaryText()
                }
                if apps.isEmpty {
                    Empty(text: "Glim counts the time from the app in front, starting now")
                } else {
                    ForEach(apps, id: \.id) { app in
                        HStack(spacing: 10) {
                            AppIcon(bundle: app.id).frame(width: 20, height: 20)
                            Text(app.name).font(CoveType.ui(Tokens.Size.md)).primaryText().lineLimit(1).frame(width: 150, alignment: .leading)
                            TideLine(level: app.seconds / most, rows: 2, tint: app.id == apps.first?.id ? Accent.now : Tokens.ink5)
                            Text(Self.duration(app.seconds)).font(CoveType.figure(Tokens.Size.xs)).mutedText().frame(width: 56, alignment: .trailing)
                        }
                        .frame(height: 24)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    static func duration(_ s: Double) -> String {
        let m = Int(s / 60)
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
    }
}

struct AppIcon: View {
    let bundle: String
    var body: some View {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable()
        } else {
            RoundedRectangle(cornerRadius: 5).fill(Tokens.ink3)
        }
    }
}

// MARK: System

/// CPU, memory, network and disk, sampled only while this page is open.
struct SystemPage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        let m = model.monitor
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Card(title: "CPU") {
                    Text("\(Int((m.cpu * 100).rounded()))%").font(CoveType.figure(Tokens.Size.figure)).primaryText()
                    Spacer(minLength: 0)
                    // The last minute, one column every two seconds.
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(m.history.enumerated()), id: \.offset) { _, v in
                            Rectangle().fill(v > 0.85 ? Tokens.warn : Accent.now).frame(width: 4, height: max(2, 36 * v))
                        }
                    }
                    .frame(height: 36, alignment: .bottomLeading)
                }
                Card(title: "Memory") {
                    Text(Self.bytes(m.memoryUsed)).font(CoveType.figure(Tokens.Size.figure)).primaryText()
                    Text("of \(Self.bytes(m.memoryTotal))").font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                    Spacer(minLength: 0)
                    TideLine(level: m.memoryTotal > 0 ? m.memoryUsed / m.memoryTotal : 0, rows: 3,
                             tint: m.memoryUsed / max(1, m.memoryTotal) > 0.85 ? Tokens.warn : Accent.now)
                }
            }
            HStack(spacing: 12) {
                Card(title: "Network") {
                    HStack(spacing: 16) {
                        Label(Self.bytes(m.down) + "/s", systemImage: "arrow.down").font(CoveType.figure(Tokens.Size.md)).primaryText()
                        Label(Self.bytes(m.up) + "/s", systemImage: "arrow.up").font(CoveType.figure(Tokens.Size.md)).secondaryText()
                    }
                }
                Card(title: "Disk") {
                    Text("\(Self.bytes(m.diskFree)) free").font(CoveType.figure(Tokens.Size.md)).primaryText()
                    TideLine(level: m.diskTotal > 0 ? 1 - m.diskFree / m.diskTotal : 0, rows: 2)
                }
            }
            .frame(height: 78)
        }
    }

    static func bytes(_ b: Double) -> String {
        let f = ByteCountFormatter()
        f.countStyle = .memory
        f.allowsNonnumericFormatting = false
        return f.string(fromByteCount: Int64(max(0, b)))
    }
}

// MARK: AI usage

/// Each AI plan's limits: how much is used and when it starts over.
struct UsagePage: View {
    @EnvironmentObject var model: IslandModel

    var body: some View {
        if !model.settings.usage {
            VStack(alignment: .leading, spacing: 10) {
                Text("See your Claude and ChatGPT limits here").font(CoveType.ui(Tokens.Size.lg, .medium)).primaryText()
                Text("Glim reads them as Claude Code's /usage and Codex's /status do, with the sign-ins already on this Mac. macOS asks once before Glim reads Claude Code's.")
                    .font(CoveType.ui(Tokens.Size.sm)).secondaryText().fixedSize(horizontal: false, vertical: true)
                QuietButton(title: "Turn on", primary: true) { model.settings.usage = true }
                Spacer(minLength: 0)
            }
        } else if model.aiUsage.providers.isEmpty {
            Empty(text: "Sign in to Claude Code or Codex on this Mac to see your limits")
        } else {
            HStack(alignment: .top, spacing: 12) {
                ForEach(model.aiUsage.providers) { p in
                    Card(title: [p.name, p.plan].filter { !$0.isEmpty }.joined(separator: " · ")) {
                        ForEach(p.windows) { w in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(w.label).font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                                    Spacer()
                                    Text("\(Int(w.percent.rounded()))%").font(CoveType.figure(Tokens.Size.sm))
                                        .foregroundStyle(w.percent >= 95 ? Tokens.error : w.percent >= 80 ? Tokens.warn : Tokens.textPrimary)
                                }
                                TideLine(level: w.percent / 100, rows: 3, tint: w.percent >= 95 ? Tokens.error : w.percent >= 80 ? Tokens.warn : Accent.now)
                                if let at = w.resetsAt {
                                    Text("Resets " + at.formatted(.relative(presentation: .named))).font(CoveType.ui(Tokens.Size.xs)).mutedText()
                                }
                            }
                        }
                        if !p.note.isEmpty { Text(p.note).font(CoveType.ui(Tokens.Size.xs)).foregroundStyle(Tokens.warn) }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }
}


/// One task: tick, title with its deadline under it, priority, and a popover for the details.
struct TaskRowView: View {
    @EnvironmentObject var model: IslandModel
    let item: TaskItem
    @State private var detail = false

    var body: some View {
        let meta = model.taskMeta.meta(item.id)
        Row {
            Button { model.todo.run("set_done", ["id": item.id, "done": !item.done, "now": Core.nowMs]) } label: {
                Image(systemName: item.done ? "checkmark.square.fill" : "square").foregroundStyle(item.done ? Accent.now : Tokens.textMuted)
            }.buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.title).font(CoveType.ui(Tokens.Size.md)).foregroundStyle(item.done ? Tokens.textMuted : Tokens.textPrimary).strikethrough(item.done).lineLimit(1)
                if let d = meta.deadline, !item.done {
                    let late = d < .now
                    Text((late ? "Overdue · " : "Due ") + d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                        .font(CoveType.ui(Tokens.Size.xs)).foregroundStyle(late ? Tokens.error : Tokens.textMuted)
                }
            }
            Spacer()
            if meta.priority > 0 { Image(systemName: "flag.fill").font(.system(size: 10)).foregroundStyle(Tokens.warn) }
            IconButton(symbol: meta.deadline == nil ? "calendar.badge.plus" : "calendar", size: 11, label: "Deadline and reminders") { detail.toggle() }
                .popover(isPresented: $detail, arrowEdge: .trailing) { TaskDetail(item: item).environmentObject(model) }
            IconButton(symbol: "xmark", size: 11, label: "Remove") { model.taskMeta.forget(item.id); model.todo.run("remove", ["id": item.id]) }
        }
    }
}

/// A task's details: a deadline, how important it is, and how long before it Glim speaks up.
struct TaskDetail: View {
    @EnvironmentObject var model: IslandModel
    let item: TaskItem

    var body: some View {
        let meta = model.taskMeta.meta(item.id)
        VStack(alignment: .leading, spacing: 10) {
            Text(item.title).font(CoveType.ui(Tokens.Size.md, .medium)).primaryText().lineLimit(2)
            Toggle("Deadline", isOn: Binding(get: { meta.deadline != nil },
                                             set: { on in model.taskMeta.set(item.id) { $0.deadline = on ? Self.suggest() : nil } }))
                .toggleStyle(.switch).font(CoveType.ui(Tokens.Size.sm))
            if let d = meta.deadline {
                DeadlinePicker(date: Binding(get: { d }, set: { v in model.taskMeta.set(item.id) { $0.deadline = v ?? d } }), embedded: true)
                Text("Remind me before").font(CoveType.ui(Tokens.Size.xs)).mutedText()
                LeadChips(leads: Binding(get: { meta.leads ?? model.remind.prefs.leads },
                                         set: { v in model.taskMeta.set(item.id) { $0.leads = v } }))
            }
            Text("Priority").font(CoveType.ui(Tokens.Size.xs)).mutedText()
            Choice(selection: Binding(get: { meta.priority }, set: { v in model.taskMeta.set(item.id) { $0.priority = v } }),
                   options: [(-1, "Low"), (0, "Normal"), (1, "High")])
        }
        .padding(14).frame(width: 320, alignment: .leading)
        .background(Tokens.ink1)
    }

    private static func suggest() -> Date { TasksPage.at(hour: 17, daysAhead: Date() > TasksPage.at(hour: 16, daysAhead: 0) ? 1 : 0) }
}

/// The "remind me before" chips: tap to turn each on or off; "Custom" adds any number of minutes, hours or days.
struct LeadChips: View {
    @EnvironmentObject var model: IslandModel
    @Binding var leads: [Int]
    @State private var adding = false

    private var all: [Int] {
        Array(Set(Lead.choices + model.remind.prefs.customLeads + leads)).filter { $0 > 0 }.sorted()
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), alignment: .leading, spacing: 6) {
            ForEach(all, id: \.self) { m in
                let on = leads.contains(m)
                Button {
                    Sounds.play(on ? .toggleOff : .toggleOn)
                    leads = on ? leads.filter { $0 != m } : (leads + [m]).sorted()
                } label: {
                    Text(Lead.label(m)).font(CoveType.ui(Tokens.Size.sm, .medium)).frame(maxWidth: .infinity).frame(height: 26)
                        .foregroundStyle(on ? Tokens.accentInk : Tokens.textSecondary)
                        .background(RoundedRectangle(cornerRadius: 7).fill(on ? Accent.now : Tokens.ink3))
                }
                .buttonStyle(.plain)
            }
            Button { Sounds.play(.tap); adding.toggle() } label: {
                HStack(spacing: 4) { Image(systemName: "plus").font(.system(size: 10, weight: .semibold)); Text("Custom").font(CoveType.ui(Tokens.Size.sm, .medium)) }
                    .frame(maxWidth: .infinity).frame(height: 26).foregroundStyle(Accent.now)
                    .background(RoundedRectangle(cornerRadius: 7).strokeBorder(Accent.now.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
            }
            .buttonStyle(.plain)
            .popover(isPresented: $adding, arrowEdge: .bottom) {
                CustomReminder(title: "Remind me before", verb: "Add") { minutes in
                    if !model.remind.prefs.customLeads.contains(minutes) && !Lead.choices.contains(minutes) { model.remind.prefs.customLeads.append(minutes) }
                    if !leads.contains(minutes) { leads = (leads + [minutes]).sorted() }
                    adding = false
                }
                .environmentObject(model)
            }
        }
    }
}

/// Any length of time, typed: a number and minutes, hours or days. Used for "remind me in…" and "remind me before…".
struct CustomReminder: View {
    var title = "Remind me in"
    var verb = "Remind me"
    let done: (Int) -> Void
    @State private var amount = ""
    @State private var unit = 1
    @FocusState private var focused: Bool

    private var minutes: Int? {
        guard let n = Double(amount.replacingOccurrences(of: ",", with: ".")), n > 0 else { return nil }
        return min(Int((n * [1.0, 60, 1440][unit]).rounded()), 60 * 24 * 365)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(CoveType.ui(Tokens.Size.md, .medium)).primaryText()
            HStack(spacing: 8) {
                TextField("45", text: $amount).textFieldStyle(.plain).font(CoveType.figure(Tokens.Size.lg)).multilineTextAlignment(.center)
                    .frame(width: 70, height: 34).background(RoundedRectangle(cornerRadius: 8).fill(Tokens.ink3)).focused($focused)
                    .onSubmit { if let m = minutes { done(m) } }
                Choice(selection: $unit, options: [(0, "min"), (1, "hours"), (2, "days")])
            }
            if let m = minutes { Text(Lead.label(m)).font(CoveType.ui(Tokens.Size.xs)).mutedText() }
            QuietButton(title: verb, symbol: "bell", primary: minutes != nil) { if let m = minutes { done(m) } }
        }
        .padding(14).frame(width: 260, alignment: .leading)
        .background(Tokens.ink1)
        .onAppear { unit = 0; focused = true }
    }
}

/// When a task has to be done: quick picks, then the day and the time to the minute.
struct DeadlinePicker: View {
    @EnvironmentObject var model: IslandModel
    @Binding var date: Date?
    var embedded = false
    @State private var picked = Date()

    init(date: Binding<Date?>, embedded: Bool = false) {
        _date = date
        self.embedded = embedded
        _picked = State(initialValue: date.wrappedValue ?? TasksPage.at(hour: 17, daysAhead: Date() > TasksPage.at(hour: 16, daysAhead: 0) ? 1 : 0))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !embedded { Text("Deadline").font(CoveType.ui(Tokens.Size.md, .medium)).primaryText() }
            HStack(spacing: 6) {
                ForEach([("In 1 h", Date().addingTimeInterval(3600)), ("Today 17:00", TasksPage.at(hour: 17, daysAhead: 0)),
                         ("Tomorrow", TasksPage.at(hour: 9, daysAhead: 1)), ("Next week", TasksPage.at(hour: 9, daysAhead: 7))], id: \.0) { label, d in
                    QuietButton(title: label) { picked = d; date = d }
                }
            }
            DatePicker("", selection: $picked, displayedComponents: [.date]).labelsHidden().datePickerStyle(.graphical)
                .onChange(of: picked) { date = $0 }
            HStack(spacing: 8) {
                Image(systemName: "clock").foregroundStyle(Tokens.textMuted)
                DatePicker("", selection: $picked, displayedComponents: [.hourAndMinute]).labelsHidden().datePickerStyle(.field)
                Spacer()
                Text(picked.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())).font(CoveType.ui(Tokens.Size.xs)).mutedText()
            }
            if !embedded {
                HStack {
                    if date != nil { QuietButton(title: "Clear", symbol: "xmark") { date = nil } }
                    Spacer()
                    QuietButton(title: "Set", symbol: "checkmark", primary: true) { date = picked }
                }
            }
        }
        .padding(14).frame(width: 300, alignment: .leading)
        .background(embedded ? Color.clear : Tokens.ink1)
    }
}
