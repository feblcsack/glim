// SPDX-License-Identifier: GPL-3.0-or-later
// Customizing in the notch, as Lumi's: Glim, her eyes and the pill, each a page with a live preview on the left
// and the choices on the right. Every change shows at once, in the preview and in the island itself.

import SwiftUI

/// The black stage on the left of each studio page: what you are changing, large, on the island's own black.
private struct Stage<Content: View>: View {
    var caption: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: Tokens.Radius.card).fill(Color.black)
                RoundedRectangle(cornerRadius: Tokens.Radius.card).strokeBorder(Tokens.line)
                content
            }
            Text(caption).font(CoveType.ui(Tokens.Size.xs)).mutedText().lineLimit(1)
        }
        .frame(width: 176)
    }
}

/// A labelled row of the studio.
private struct StudioRow<Content: View>: View {
    let label: String
    @ViewBuilder var content: Content
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).font(CoveType.ui(Tokens.Size.sm)).secondaryText().frame(width: 76, alignment: .leading)
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 28)
    }
}

/// Chips that wrap less than a segmented control: for longer lists (shapes, hats).
private struct Chips<T: Hashable>: View {
    @Binding var selection: T
    let options: [(T, String)]
    var body: some View {
        Flow(spacing: 4) {
            ForEach(options, id: \.0) { value, title in
                Button { if selection != value { Sounds.play(.tap) }; selection = value } label: {
                    Text(title).font(CoveType.ui(Tokens.Size.sm, .medium)).lineLimit(1).fixedSize()
                        .foregroundStyle(selection == value ? Tokens.textPrimary : Tokens.textMuted)
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(RoundedRectangle(cornerRadius: 6).fill(selection == value ? Tokens.ink4 : Tokens.ink2))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(selection == value ? Accent.now.opacity(0.5) : Tokens.line))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Lays its children in rows, wrapping to the next row when one is full.
struct Flow: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            row = max(row, size.height)
        }
        return CGSize(width: width.isFinite ? width : widest, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let size = v.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}

/// Colour swatches: named ones (her mood, the accent) as words, the rest as dots, and a picker for your own.
private struct Swatches: View {
    @Binding var selection: String
    let named: [(String, String)]
    let colours: [String]
    var custom: Binding<String>? = nil

    var body: some View {
        Flow(spacing: 6) {
            ForEach(named, id: \.0) { value, title in
                Button { Sounds.play(.tap); selection = value } label: {
                    Text(title).font(CoveType.ui(Tokens.Size.xs, .medium)).lineLimit(1).fixedSize()
                        .foregroundStyle(selection == value ? Tokens.textPrimary : Tokens.textMuted)
                        .padding(.horizontal, 8).frame(height: 22)
                        .background(Capsule().fill(selection == value ? Tokens.ink4 : Tokens.ink2))
                        .overlay(Capsule().strokeBorder(selection == value ? Accent.now.opacity(0.5) : Tokens.line))
                }
                .buttonStyle(.plain)
            }
            ForEach(colours, id: \.self) { hex in
                Button { Sounds.play(.tap); selection = hex } label: {
                    Circle().fill(Color(hex: hex)).frame(width: 18, height: 18)
                        .overlay(Circle().strokeBorder(Color.white.opacity(selection.uppercased() == hex.uppercased() ? 0.9 : 0), lineWidth: 2))
                        .padding(2)
                }
                .buttonStyle(.plain)
                .help(hex)
            }
            if let custom, !Rendering.snapshot {
                ColorPicker("", selection: Binding(get: { Color(hex: custom.wrappedValue.isEmpty ? "#5ED3B1" : custom.wrappedValue) },
                                                   set: { custom.wrappedValue = $0.hexString; selection = "custom" }), supportsOpacity: false)
                    .labelsHidden().frame(width: 24)
                    .help("Your own colour")
            }
        }
    }
}

private let palette = ["#5ED3B1", "#7FE7FF", "#8FB8FF", "#B9A2FF", "#FF97C1", "#FF8E6E", "#FFD36B", "#F2FAFB"]

/// Moods to try in the previews, a tap on the stage moving to the next.
private let trial: [GlimMood] = [.idle, .happy, .wink, .love, .curious, .focused, .sleepy, .surprised, .sad, .hot, .rainy, .dance]

// MARK: Glim

struct GlimStudio: View {
    @EnvironmentObject var model: IslandModel
    @ObservedObject var settings = Settings.shared
    @State private var mood = 0

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Stage(caption: "Tap her to change her mood") {
                GlimView(mood: trial[mood % trial.count], scale: 4)
                    .contentShape(Rectangle())
                    .onTapGesture { Sounds.play(.happy); mood += 1 }
            }
            StudioScroll {
                VStack(alignment: .leading, spacing: 8) {
                    StudioRow(label: "Glim") {
                        Choice(selection: Binding(get: { settings.companion ? settings.glimMode : "off" },
                                                  set: { v in
                                                      if v == "off" { settings.companion = false } else { settings.companion = true; settings.glimMode = v }
                                                  }),
                               options: [("swim", "Swims"), ("eyes", "Eyes"), ("still", "Sits"), ("off", "Off")])
                    }
                    StudioRow(label: "Colour") {
                        Swatches(selection: $settings.glimColor, named: [("mood", "Mood"), ("accent", "Accent")], colours: palette)
                    }
                    StudioRow(label: "Style") {
                        Choice(selection: $settings.glimStyle, options: [("classic", "Sea glass"), ("flat", "8-bit"), ("glass", "Clear")])
                    }
                    StudioRow(label: "Wears") { Chips(selection: $settings.glimHat, options: GlimLook.names) }
                    StudioRow(label: "Energy") {
                        Choice(selection: $settings.energy, options: [("chill", "Calm"), ("usual", "Usual"), ("playful", "Playful")])
                    }
                    StudioRow(label: "Swim") {
                        Toggles(items: [("Say hello", $settings.glimGreets), ("Notifications", $settings.glimNotifications)])
                    }
                    StudioRow(label: "Talks") {
                        HStack(spacing: 8) {
                            Switch(isOn: $settings.speaksUp, label: "Glim speaks up")
                            Text("Greetings, rain, heat and care").font(CoveType.ui(Tokens.Size.xs)).mutedText()
                        }
                    }
                    StudioRow(label: "Name") {
                        if !Rendering.snapshot { TextField("Your name", text: $settings.callName).textFieldStyle(.roundedBorder).frame(width: 140) }
                        else { Text(settings.yourName).primaryText() }
                    }
                    StudioRow(label: "Pack") {
                        Chips(selection: $settings.soundPack, options: [("mech", "Mech"), ("basic", "Basic"), ("bubble", "Bubble"), ("press", "Press")])
                    }
                    StudioRow(label: "Sounds") {
                        HStack(spacing: 8) {
                            Switch(isOn: Binding(get: { settings.allSounds }, set: { settings.allSounds = $0 }), label: "Sounds")
                            if !Rendering.snapshot { Slider(value: $settings.soundVolume, in: 0...1).frame(width: 120).disabled(!settings.allSounds) }
                        }
                    }
                    HStack {
                        Spacer()
                        Button("All settings") { Sounds.play(.tap); AppDelegate.shared?.showSettings() }
                            .buttonStyle(.plain).font(CoveType.ui(Tokens.Size.xs)).foregroundStyle(Accent.now)
                    }
                }
            }
        }
    }
}

// MARK: Eyes

struct EyeStudio: View {
    @EnvironmentObject var model: IslandModel
    @ObservedObject var settings = Settings.shared
    @State private var mood = 0
    @State private var activity: EyeActivity? = .code

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Stage(caption: activity.map { "\(trial[mood % trial.count].label) · \($0.label)" } ?? trial[mood % trial.count].label) {
                EyesPreview(mood: trial[mood % trial.count], activity: settings.eyeActivity ? activity : nil, cell: min(5, CGFloat(settings.eyeCell) * 2))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        Sounds.play(.pop)
                        mood += 1
                        if mood % 2 == 0 { activity = EyeActivity.allCases.randomElement() }
                    }
            }
            StudioScroll {
                VStack(alignment: .leading, spacing: 8) {
                    if !(settings.companion && settings.glimMode == "eyes") {
                        HStack(spacing: 8) {
                            Text("Her eyes show in the closed island in Eyes mode").font(CoveType.ui(Tokens.Size.xs)).secondaryText()
                            QuietButton(title: "Use Eyes") { settings.companion = true; settings.glimMode = "eyes" }
                        }
                    }
                    StudioRow(label: "Shape") { Chips(selection: $settings.eyeShape, options: EyeMoods.shapes) }
                    StudioRow(label: "Colour") {
                        Swatches(selection: $settings.eyeColor, named: [("mood", "Mood"), ("accent", "Accent")],
                                 colours: palette, custom: $settings.eyeHex)
                    }
                    if settings.eyeShape == "round" || settings.eyeShape == "cat" {
                        StudioRow(label: "Pupil") {
                            Swatches(selection: $settings.pupilHex, named: [], colours: ["#0B1418", "#3557C4", "#6B3FA0", "#B23A48", "#2E7D5B"])
                        }
                    }
                    StudioRow(label: "Pixel") {
                        Choice(selection: $settings.eyeCell, options: [(1.5, "Fine"), (2.0, "Usual"), (2.5, "Big"), (3.0, "Chunky")])
                    }
                    StudioRow(label: "Spacing") {
                        Choice(selection: $settings.eyeGap, options: [(2.0, "Close"), (4.0, "Usual"), (6.0, "Wide")])
                    }
                    StudioRow(label: "Follow") {
                        Choice(selection: $settings.eyeLook, options: [(0.0, "Still"), (1.0, "A little"), (2.0, "Lots")])
                    }
                    StudioRow(label: "Details") {
                        Toggles(items: [("Shine", $settings.eyeShine), ("Glow", $settings.eyeGlow), ("Blink", $settings.eyeBlink), ("Brows", $settings.eyeBrows)])
                    }
                    StudioRow(label: "Shows") {
                        Toggles(items: [("Moods", $settings.eyeMoods), ("What you do", $settings.eyeActivity), ("Weather", $settings.eyeWeather)])
                    }
                }
            }
        }
        .onChange(of: settings.eyeColor) { v in if v.hasPrefix("#") { settings.eyeHex = v; settings.eyeColor = "custom" } }
    }
}

/// On/off chips in a row.
private struct Toggles: View {
    let items: [(String, Binding<Bool>)]
    var body: some View {
        Flow(spacing: 4) {
            ForEach(items.indices, id: \.self) { i in
                let (title, on) = items[i]
                Button { Sounds.play(on.wrappedValue ? .toggleOff : .toggleOn); on.wrappedValue.toggle() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: on.wrappedValue ? "checkmark" : "plus").font(.system(size: 9, weight: .semibold))
                        Text(title).font(CoveType.ui(Tokens.Size.sm, .medium)).lineLimit(1).fixedSize()
                    }
                    .foregroundStyle(on.wrappedValue ? Tokens.textPrimary : Tokens.textMuted)
                    .padding(.horizontal, 8).frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).fill(on.wrappedValue ? Tokens.ink4 : Tokens.ink2))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(on.wrappedValue ? Accent.now.opacity(0.5) : Tokens.line))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: Pill

struct PillStudio: View {
    @EnvironmentObject var model: IslandModel
    @ObservedObject var settings = Settings.shared

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Stage(caption: "The closed island") {
                HStack(spacing: 8) {
                    Text(Date().formatted(date: .omitted, time: .shortened)).font(CoveType.figure(Tokens.Size.sm)).primaryText()
                    if settings.companion && settings.glimMode == "eyes" {
                        EyesPreview(mood: .idle, activity: nil, cell: 1.5)
                    }
                }
                .padding(.horizontal, 14).frame(height: 28)
                .background(Capsule().fill(Color.black))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12)))
            }
            StudioScroll {
                VStack(alignment: .leading, spacing: 8) {
                    StudioRow(label: "Shows") {
                        Choice(selection: $settings.pillInfo, options: [("time", "Time"), ("timeDate", "Day"), ("weather", "Weather"), ("battery", "Battery"), ("none", "Nothing")])
                    }
                    StudioRow(label: "Width") {
                        Choice(selection: $settings.pillWidth, options: [("compact", "Narrow"), ("regular", "Usual"), ("wide", "Wide")])
                    }
                    StudioRow(label: "In it") {
                        Toggles(items: [("Music", $settings.pillMusic), ("Lyrics", $settings.closedLyrics), ("Timer", $settings.pillTimer)])
                    }
                    StudioRow(label: "Opens") {
                        Choice(selection: $settings.openOn, options: [("hover", "On hover"), ("click", "On click")])
                    }
                    StudioRow(label: "Wait") {
                        Choice(selection: $settings.hoverDelay, options: [(0.08, "Quick"), (0.18, "Usual"), (0.4, "Patient")])
                    }
                    StudioRow(label: "Feel") {
                        Toggles(items: [("Haptics", $settings.haptics), ("Mirror", $settings.mirrorButton), ("Save battery", $settings.batterySaver)])
                    }
                    StudioRow(label: "Fullscreen") {
                        Toggles(items: [("Peek on hover", $settings.revealInFullscreen)])
                    }
                }
            }
        }
    }
}

/// The choices scroll; sample pictures draw them flat, since ImageRenderer cannot draw a scroll view.
private struct StudioScroll<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        if Rendering.snapshot { content.fixedSize(horizontal: false, vertical: true).frame(maxHeight: .infinity, alignment: .top).clipped() } else { ScrollView(.vertical, showsIndicators: false) { content } }
    }
}
