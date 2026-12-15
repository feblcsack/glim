// SPDX-License-Identifier: GPL-3.0-or-later
// The island: closed (the time, what is playing or counting, Pip), an alert growing out of it, low tide, or open
// with a page for each thing it keeps.

import SwiftUI

/// The notch's outline: the top corners curve outward into the menu bar like a camera notch, the bottom ones round.
struct NotchShape: Shape {
    var bottom: CGFloat
    var top: CGFloat = 6

    var animatableData: CGFloat {
        get { bottom }
        set { bottom = newValue }
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        let b = min(bottom, r.height / 2, r.width / 2)
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX + top, y: r.minY + top), control: CGPoint(x: r.minX + top, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + top, y: r.maxY - b))
        p.addQuadCurve(to: CGPoint(x: r.minX + top + b, y: r.maxY), control: CGPoint(x: r.minX + top, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - top - b, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX - top, y: r.maxY - b), control: CGPoint(x: r.maxX - top, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - top, y: r.minY + top))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.maxX - top, y: r.minY))
        p.closeSubpath()
        return p
    }
}

struct IslandRoot: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var geometry: IslandGeometry

    var body: some View {
        let size = geometry.size(for: model)
        let radius: CGFloat = model.open ? Tokens.Radius.panel : model.tideLow ? 2 : 12
        // Swimming, Glim lives in a small window of her own (GlimSwimWindow), so this one is never redrawn for her.
        shape(size: size, radius: radius)
    }

    private func shape(size: CGSize, radius: CGFloat) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                NotchShape(bottom: radius)
                    .fill(model.settings.look == .glass ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Color.black))
                    .overlay(
                        NotchShape(bottom: radius).fill(Tokens.ink0.opacity(model.settings.look == .glass ? 0.55 : 0))
                    )
                    .overlay(
                        // Glass takes on the colour of the moment.
                        NotchShape(bottom: radius).fill(Accent.now.opacity(model.settings.look == .glass && model.settings.glassTint ? 0.10 : 0))
                    )
                if model.open {
                    IslandGlow().clipShape(NotchShape(bottom: radius)).transition(.opacity)
                }
                content(size)
                    .padding(.horizontal, 6)
                    .clipShape(NotchShape(bottom: radius))
            }
            .frame(width: size.width + 12, height: size.height)
            .overlay {
                // A drag over the island: a dashed edge says it will be kept.
                if model.dropping {
                    NotchShape(bottom: radius).stroke(Accent.now, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).padding(1)
                }
            }
            .onDrop(of: Shelf.types, isTargeted: Binding(get: { model.dropping }, set: { on in
                model.dropping = on
                if on, !model.open {
                    model.page = .files
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { model.open = true }
                }
            })) { providers in
                if model.page != .files { model.go(to: .files) }
                return model.accept(providers)
            }
            .environment(\.colorScheme, .dark)
            Spacer(minLength: 0)
        }
        .frame(width: IslandController.canvas.width, height: IslandController.canvas.height, alignment: .top)
        .animation(.spring(response: 0.36, dampingFraction: 0.88), value: size)
        .animation(.easeOut(duration: Tokens.Motion.base), value: model.alert)
    }

    @ViewBuilder
    private func content(_ size: CGSize) -> some View {
        if model.tideLow {
            Color.clear
        } else if model.open {
            OpenIsland()
                .transition(.opacity.combined(with: .offset(y: -4)))
        } else if let alert = model.alert {
            AlertView(alert: alert)
                .transition(.opacity)
        } else {
            ClosedIsland()
                .transition(.opacity)
        }
    }
}

// MARK: Closed

struct ClosedIsland: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var geometry: IslandGeometry

    var body: some View {
        Group {
            if geometry.notch.hardware {
                HStack(spacing: 0) {
                    HStack(spacing: 8) {
                        leading
                        if let line = lyric { LyricText(line: line) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Spacer(minLength: geometry.notch.width)
                    trailing
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, 12)
            } else {
                // Without a hardware notch the whole closed island is ours: the time in the middle.
                centre
            }
        }
        .frame(height: geometry.notch.height)
        .animation(.easeOut(duration: Tokens.Motion.base), value: model.lyricLine)
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { model.open = true }
        }
    }

    private var lyric: String? { model.settings.pillMusic ? model.lyricLine : nil }

    @ViewBuilder private var leading: some View {
        if model.settings.pillMusic, let track = model.nowPlaying.track, track.playing, let art = track.artwork {
            Image(nsImage: art).resizable().aspectRatio(contentMode: .fill)
                .frame(width: 20, height: 20).clipShape(RoundedRectangle(cornerRadius: 5))
        } else {
            PillInfo()
        }
    }

    @ViewBuilder private var trailing: some View {
        if model.assistant.step == .thinking || !model.agents.asking.isEmpty {
            BotFace(expression: model.botExpression, size: 22)
        } else if model.settings.pillTimer, let v = model.timer.view, v.running {
            Text(Duration.milliseconds(v.remaining_ms).formatted(.time(pattern: .minuteSecond)))
                .font(CoveType.figure(Tokens.Size.sm)).foregroundStyle(v.phase == "focus" ? Accent.now : Tokens.good)
        } else if model.settings.pillMusic, model.nowPlaying.track?.playing == true {
            Bars()
        } else if model.glimSits {
            GlimPill(scale: 1)
        }
    }

    /// Without a hardware notch: what is going on, or the info you chose, in the middle; room on the right for
    /// Glim's eyes when she is only eyes.
    private var centre: some View {
        let eyes = model.settings.companion && !model.glimSits && (model.settings.glimMode == "eyes" || model.settings.calm)
        return HStack(spacing: 8) {
            if model.settings.pillTimer, let v = model.timer.view, v.running {
                Image(systemName: v.phase == "focus" ? "timer" : "cup.and.saucer").font(.system(size: 11)).foregroundStyle(Accent.now)
                Text(Duration.milliseconds(v.remaining_ms).formatted(.time(pattern: .minuteSecond)))
                    .font(CoveType.figure(Tokens.Size.sm)).foregroundStyle(v.phase == "focus" ? Accent.now : Tokens.good)
            } else if model.settings.pillMusic, let track = model.nowPlaying.track, track.playing {
                Bars()
                if let line = lyric {
                    LyricText(line: line)
                } else {
                    Text(track.shownTitle).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText().lineLimit(1)
                }
            } else {
                if model.glimSits { GlimPill(scale: 1) }
                PillInfo()
            }
        }
        .padding(.horizontal, 12)
        .padding(.trailing, eyes ? geometry.eyesRoom(model) : 0)
    }
}

/// A line of lyrics in the pill: one row along the top of the screen, rolling in as the song moves on.
struct LyricText: View {
    let line: String
    var body: some View {
        Text(line)
            .font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText()
            .lineLimit(1).truncationMode(.tail)
            .id(line)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 5)), removal: .opacity.combined(with: .offset(y: -5))))
    }
}

/// The closed island's own line: the time, the time and date, the weather, the battery or nothing, as chosen.
struct PillInfo: View {
    @EnvironmentObject var model: IslandModel
    var body: some View {
        switch model.settings.pillInfo {
        case "timeDate":
            TimelineView(.everyMinute) { context in
                Text(context.date.formatted(.dateTime.weekday(.abbreviated).day().hour().minute()))
                    .font(CoveType.figure(Tokens.Size.sm)).monospacedDigit().primaryText().lineLimit(1)
            }
        case "weather":
            if let now = model.weather.now {
                HStack(spacing: 5) {
                    Image(systemName: WeatherService.describe(now.code, day: now.isDay).symbol).font(.system(size: 11)).symbolRenderingMode(.multicolor)
                    Text("\(Int(now.temperature.rounded()))°").font(CoveType.figure(Tokens.Size.sm)).primaryText()
                }
            } else {
                Clock(size: Tokens.Size.sm)
            }
        case "battery":
            if let b = model.system.battery {
                HStack(spacing: 4) {
                    Image(systemName: model.system.charging ? "battery.100.bolt" : b <= 20 ? "battery.25" : "battery.75")
                        .font(.system(size: 12)).foregroundStyle(b <= 20 && !model.system.charging ? Tokens.error : Tokens.textSecondary)
                    Text("\(b)%").font(CoveType.figure(Tokens.Size.sm)).primaryText()
                }
            } else {
                Clock(size: Tokens.Size.sm)
            }
        case "none":
            EmptyView()
        default:
            Clock(size: Tokens.Size.sm)
        }
    }
}

struct Clock: View {
    var size: CGFloat
    var body: some View {
        TimelineView(.everyMinute) { context in
            Text(context.date.formatted(date: .omitted, time: .shortened))
                .font(CoveType.figure(size)).monospacedDigit().primaryText()
        }
    }
}

/// The equalizer for music playing, in the style picked (bars, wave or pixels) and the colour of the moment.
/// Still when paused: it only moves because the music does.
struct Bars: View {
    @EnvironmentObject var model: IslandModel
    var body: some View {
        let playing = model.nowPlaying.track?.playing == true
        switch model.settings.equalizer {
        case "pixels":
            // Pixels step, so they are drawn here, six times a second, only while music plays.
            TimelineView(.animation(minimumInterval: 1 / 6, paused: !playing)) { context in
                PixelBars(t: context.date.timeIntervalSinceReferenceDate, playing: playing)
            }
        default:
            if Rendering.snapshot {
                PixelBars(t: 1, playing: playing)
            } else {
                EqualizerBars(wave: model.settings.equalizer == "wave", playing: playing, top: NSColor(Accent.second), bottom: NSColor(Accent.now))
                .frame(width: model.settings.equalizer == "wave" ? 20 : 12, height: 14)
            }
        }
    }
}

struct PixelBars: View {
    let t: Double
    let playing: Bool

    private func lit(_ i: Int) -> Int {
        guard playing else { return 1 }
        let v = abs(sin(t * (2.4 + Double(i) * 0.9) + Double(i) * 1.7))
        return max(1, Int((v * 5).rounded()))
    }

    private func colour(row r: Int, lit n: Int) -> Color {
        guard 5 - r <= n else { return Color.white.opacity(0.06) }
        return r == 0 ? Accent.second : Accent.now
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 1) {
            ForEach(0..<4, id: \.self) { i in
                let n = lit(i)
                VStack(spacing: 1) {
                    ForEach(0..<5, id: \.self) { r in
                        Rectangle().fill(colour(row: r, lit: n)).frame(width: 2, height: 2)
                    }
                }
            }
        }
    }
}

/// Bars that bounce while music plays, as Core Animation animations: the window server moves them, Cove does
/// no work per frame.
struct EqualizerBars: NSViewRepresentable {
    var wave: Bool
    var playing: Bool
    var top: NSColor
    var bottom: NSColor

    func makeNSView(context: Context) -> BarsView { BarsView() }
    func updateNSView(_ v: BarsView, context: Context) { v.set(wave: wave, playing: playing, top: top, bottom: bottom) }

    final class BarsView: NSView {
        private var bars: [CAGradientLayer] = []
        private var state: (wave: Bool, playing: Bool)?

        override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true }
        required init?(coder: NSCoder) { fatalError() }

        func set(wave: Bool, playing: Bool, top: NSColor, bottom: NSColor) {
            if state?.wave != wave || bars.isEmpty {
                bars.forEach { $0.removeFromSuperlayer() }
                bars = (0..<(wave ? 6 : 3)).map { _ in CAGradientLayer() }
                bars.forEach { layer?.addSublayer($0) }
                state = nil
                needsLayout = true
            }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for b in bars { b.colors = [top.cgColor, bottom.cgColor] }
            CATransaction.commit()
            if state?.playing != playing || state?.wave != wave {
                state = (wave, playing)
                bounce()
            }
        }

        override func layout() {
            super.layout()
            guard let wave = state?.wave ?? Optional(bars.count == 6) else { return }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let w: CGFloat = wave ? 2 : 2.5, gap: CGFloat = wave ? 1.5 : 2
            for (i, b) in bars.enumerated() {
                b.cornerRadius = w / 2
                b.anchorPoint = CGPoint(x: 0.5, y: wave ? 0.5 : 0)
                b.bounds = CGRect(x: 0, y: 0, width: w, height: bounds.height)
                b.position = CGPoint(x: CGFloat(i) * (w + gap) + w / 2, y: wave ? bounds.midY : 0)
            }
            CATransaction.commit()
            bounce()
        }

        private func bounce() {
            let playing = state?.playing ?? false
            for (i, b) in bars.enumerated() {
                b.removeAllAnimations()
                b.transform = CATransform3DMakeScale(1, playing ? 0.6 : 0.2, 1)
                guard playing else { continue }
                let a = CABasicAnimation(keyPath: "transform.scale.y")
                a.fromValue = 0.25
                a.toValue = 1
                a.duration = 0.32 + Double(i % 3) * 0.11 + Double(i) * 0.03
                a.autoreverses = true
                a.repeatCount = .infinity
                a.timeOffset = Double(i) * 0.17
                a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                b.add(a, forKey: "bounce")
            }
        }
    }
}

// MARK: Alert

struct AlertView: View {
    @EnvironmentObject var model: IslandModel
    @EnvironmentObject var geometry: IslandGeometry
    let alert: IslandAlert

    var body: some View {
        Group {
            if alert.kind == "digest" { digestCard } else if alert.big { reminderCard } else if alert.kind == "notification" { message } else { bar }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if alert.big { return }
            if alert.kind == "agent_asks" { model.page = .agents; model.open = true }
            if alert.kind == "bottle" { model.page = .tasks; model.open = true }
            if alert.kind == "notification", let b = alert.bundle, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: b) {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
            model.dismissAlert()
        }
    }

    /// A reminder: Glim, big and alive, with what to remember; Done folds it away, Snooze brings it back later.
    /// It waits while the pointer is on it, and a thin line shows how long it will stay.
    private var reminderCard: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: geometry.notch.height)
            HStack(alignment: .center, spacing: 16) {
                ReminderGlim(mood: alert.glim ?? .surprised, level: alert.ring == "warning")
                VStack(alignment: .leading, spacing: 4) {
                    Text(alert.title).font(CoveType.ui(Tokens.Size.xl, .medium)).primaryText().lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if !alert.detail.isEmpty {
                        Text(alert.detail).font(CoveType.ui(Tokens.Size.sm)).secondaryText().lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20).padding(.top, 8)
            Spacer(minLength: 6)
            HStack(spacing: 8) {
                QuietButton(title: "Done", symbol: "checkmark", primary: true) { model.dismissAlert() }
                if alert.snoozeText != nil {
                    let m = model.remind.prefs.snooze
                    QuietButton(title: "In \(Lead.label(m))", symbol: "clock.arrow.circlepath") { model.snooze(alert) }
                    Menu {
                        ForEach([15, 30, 60, 120], id: \.self) { n in
                            if n != m { Button("In \(Lead.label(n))") { model.snooze(alert, minutes: n) } }
                        }
                        Button("Tomorrow, 9:00") { model.snooze(alert, until: TasksPage.at(hour: 9, daysAhead: 1)) }
                    } label: {
                        HStack(spacing: 4) {
                            Text("Later").font(CoveType.ui(Tokens.Size.sm, .medium))
                            Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                        }
                        .padding(.horizontal, 12).frame(height: 28)
                        .foregroundStyle(Tokens.textPrimary)
                        .background(RoundedRectangle(cornerRadius: Tokens.Radius.control).fill(Tokens.ink3))
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            // How long is left: it holds still while the pointer is on the card.
            TimelineView(.animation(minimumInterval: 0.1)) { _ in
                let total = max(1, alert.stay ?? 40)
                let left = max(0, min(1, model.alertDeadline.timeIntervalSinceNow / total))
                GeometryReader { g in
                    Capsule().fill(Accent.now.opacity(0.55)).frame(width: g.size.width * left, height: 3)
                }
                .frame(height: 3)
            }
            .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 12)
        }
        .onHover { model.alertPaused = $0 }
    }

    /// Back after being away: Glim says how long, then what to do first, what is coming, what was missed.
    private var digestCard: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: geometry.notch.height)
            HStack(alignment: .center, spacing: 14) {
                ReminderGlim(mood: alert.glim ?? .curious, level: false)
                VStack(alignment: .leading, spacing: 2) {
                    Text(alert.title).font(CoveType.ui(Tokens.Size.xl, .medium)).primaryText()
                    Text(alert.detail).font(CoveType.ui(Tokens.Size.sm)).secondaryText()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20).padding(.top, 4)
            VStack(spacing: 4) {
                ForEach(alert.lines) { line in
                    HStack(spacing: 10) {
                        Image(systemName: line.symbol).font(.system(size: 12)).foregroundStyle(line.tone).frame(width: 18)
                        Text(line.text).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText().lineLimit(1)
                        Spacer(minLength: 6)
                        Text(line.detail).font(CoveType.ui(Tokens.Size.xs)).mutedText().lineLimit(1)
                    }
                    .padding(.horizontal, 10).frame(height: 32)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Tokens.ink2))
                }
            }
            .padding(.horizontal, 16).padding(.top, 10)
            Spacer(minLength: 6)
            HStack(spacing: 8) {
                QuietButton(title: "Got it", symbol: "checkmark", primary: true) { model.dismissAlert() }
                QuietButton(title: "Open calendar", symbol: "calendar") { model.dismissAlert(); model.page = .calendar; model.open = true }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
        .onHover { model.alertPaused = $0 }
    }

    /// A message: Glim holds it out, with the app, who it is from and all it says.
    private var message: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: geometry.notch.height)
            HStack(alignment: .top, spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    GlimView(mood: .curious, scale: 1.6, look: .zero).frame(width: 44, height: 44)
                    if let bundle = alert.bundle, let icon = NotificationReader.icon(bundle) {
                        Image(nsImage: icon).resizable().frame(width: 20, height: 20)
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.black, lineWidth: 1.5))
                            .offset(x: 6, y: 4)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    if !alert.source.isEmpty {
                        Text(alert.source).font(CoveType.ui(Tokens.Size.xs, .medium)).foregroundStyle(Accent.now).lineLimit(1)
                    }
                    Text(alert.title).font(CoveType.ui(Tokens.Size.md, .medium)).primaryText().lineLimit(1)
                    if !alert.detail.isEmpty {
                        Text(alert.detail).font(CoveType.ui(Tokens.Size.sm)).secondaryText().lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.top, 8)
            Spacer(minLength: 0)
        }
    }

    private var bar: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                if let mood = alert.glim {
                    GlimView(mood: mood, scale: 1, look: .zero).frame(width: 24, height: 24)
                } else if let bundle = alert.bundle, let icon = NotificationReader.icon(bundle) {
                    Image(nsImage: icon).resizable().frame(width: 18, height: 18)
                } else if alert.kind == "agent_asks" {
                    BotFace(expression: .surprised, size: 20).frame(width: 20)
                } else {
                    Image(systemName: alert.symbol).font(.system(size: 13)).foregroundStyle(alert.tone).frame(width: 18)
                }
                Text(alert.title).font(CoveType.ui(Tokens.Size.sm, .medium)).primaryText().lineLimit(1).fixedSize()
                if !alert.detail.isEmpty && alert.level == nil {
                    Text(alert.detail).font(CoveType.ui(Tokens.Size.sm)).secondaryText().lineLimit(1).truncationMode(.tail)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 14)
            // A hardware notch sits in the middle: the words go left of it, the level right.
            if geometry.notch.hardware { Spacer().frame(width: geometry.notch.width) }
            else { Spacer(minLength: 10) }
            if let level = alert.level {
                HStack(spacing: 8) {
                    TideLine(level: level, live: alert.live, rows: 2, tint: alert.tone == Tokens.textPrimary ? Accent.now : alert.tone)
                        .frame(maxWidth: geometry.notch.hardware ? .infinity : 96)
                    if !alert.detail.isEmpty {
                        Text(alert.detail).font(CoveType.figure(Tokens.Size.sm)).secondaryText().lineLimit(1).fixedSize()
                    }
                }
                .padding(.trailing, 14)
                .frame(maxWidth: geometry.notch.hardware ? .infinity : nil)
            } else if geometry.notch.hardware {
                Spacer(minLength: 0).frame(maxWidth: .infinity)
            }
        }
        .frame(height: geometry.notch.height)
    }
}


/// Glim on a reminder: she bobs, a soft ring breathes behind her, and a tap makes her cheer.
struct ReminderGlim: View {
    let mood: GlimMood
    /// A warning (a deadline passed) rocks her a little faster.
    var level = false
    @State private var cheer = false

    var body: some View {
        TimelineView(.animation) { t in
            let time = t.date.timeIntervalSinceReferenceDate
            let bob = sin(time * (level ? 5 : 3)) * 3
            let tilt = sin(time * (level ? 7 : 2)) * (level ? 5 : 2)
            ZStack {
                Circle().fill(RadialGradient(colors: [Accent.now.opacity(0.35), .clear], center: .center, startRadius: 4, endRadius: 54))
                    .frame(width: 108, height: 108).scaleEffect(1 + 0.06 * sin(time * 2))
                GlimView(mood: cheer ? .joy : mood, scale: 3.4, look: .zero).frame(width: 92, height: 92)
                    .rotationEffect(.degrees(tilt)).offset(y: bob)
            }
        }
        .frame(width: 100, height: 100)
        .contentShape(Rectangle())
        .onTapGesture {
            Sounds.play(.happy)
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { cheer = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { cheer = false }
        }
        .help("Pat Glim")
    }
}
