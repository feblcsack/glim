// SPDX-License-Identifier: GPL-3.0-or-later
// Settings after Lumi's: the closed pill, how the island behaves, and Glim's eyes.

import SwiftUI

struct PillSettings: View {
    @ObservedObject var settings = Settings.shared

    var body: some View {
        Form {
            Section("In the closed island") {
                Picker("Shows", selection: $settings.pillInfo) {
                    Text("The time").tag("time")
                    Text("Day and time").tag("timeDate")
                    Text("The weather").tag("weather")
                    Text("Battery").tag("battery")
                    Text("Nothing").tag("none")
                }
                Toggle("What's playing: cover and equalizer", isOn: $settings.pillMusic)
                Toggle("A running timer counts down in it", isOn: $settings.pillTimer)
                Toggle("The line being sung, under it", isOn: $settings.closedLyrics)
            }
            Section {
                Picker("Width", selection: $settings.pillWidth) {
                    Text("Compact").tag("compact"); Text("Regular").tag("regular"); Text("Wide").tag("wide")
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Size")
            } footer: {
                Text("On a Mac with a camera notch the island wraps the notch, so its width follows the notch.")
            }
            Section("Equalizer") {
                Picker("Style", selection: $settings.equalizer) {
                    Text("Bars").tag("bars"); Text("Wave").tag("wave"); Text("Pixels").tag("pixels")
                }
                .pickerStyle(.segmented)
            }
        }
        .formStyle(.grouped)
    }
}

struct BehaviourSettings: View {
    @ObservedObject var settings = Settings.shared

    var body: some View {
        Form {
            Section("Opening") {
                Picker("Opens", selection: $settings.openOn) {
                    Text("When the pointer rests on it").tag("hover")
                    Text("Only when clicked").tag("click")
                }
                .pickerStyle(.radioGroup)
                if settings.openOn == "hover" {
                    Picker("Wait before opening", selection: $settings.hoverDelay) {
                        Text("Hardly").tag(0.08); Text("A moment").tag(0.18); Text("A while").tag(0.4)
                    }
                    .pickerStyle(.segmented)
                }
                Picker("Wait before closing", selection: $settings.closeDelay) {
                    Text("Hardly").tag(0.15); Text("A moment").tag(0.35); Text("A while").tag(0.9)
                }
                .pickerStyle(.segmented)
                Toggle("A tap on the trackpad as it opens and when a swipe lands", isOn: $settings.haptics)
                Text("Two fingers sideways on the open island move between groups. Two fingers down on the closed island open it.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Sound") {
                Text("Each sound has its own switch, so you can keep just the ones you like. Reminder alarms are separate and always on (Settings → Day → Reminders).")
                    .font(.callout).foregroundStyle(.secondary)
                Toggle("The notch opening and closing", isOn: $settings.soundOpen)
                Toggle("Taps, switches and swipes", isOn: $settings.soundTaps)
                Toggle("Glim's chirps", isOn: $settings.soundGlim)
                Toggle("Keyboard sounds while you type in the island", isOn: $settings.keyboardSounds)
                Toggle("Message sound for alerts and notifications", isOn: $settings.messageSound)
                Picker("Sound effects", selection: $settings.soundPack) {
                    Text("Mech").tag("mech"); Text("Basic").tag("basic"); Text("Bubble").tag("bubble"); Text("Press").tag("press")
                }
                .pickerStyle(.segmented)
                .onChange(of: settings.soundPack) { _ in DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { Sounds.play(.tap) } }
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                    Slider(value: $settings.soundVolume, in: 0.05...1) { editing in if !editing { Sounds.play(.hello) } }
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                }
            }
            Section("Page animation") {
                Picker("How a page arrives", selection: $settings.pageAnim) {
                    Text("Fade").tag("fade"); Text("Slide").tag("slide"); Text("Liquid").tag("liquid")
                    Text("Zoom").tag("zoom"); Text("Rise").tag("rise"); Text("Blur").tag("blur")
                }
                .pickerStyle(.segmented)
            }
            Section("Shelf and mirror") {
                Toggle("Keep a copy of files dropped on the island", isOn: $settings.shelfCopy)
                Text(settings.shelfCopy ? "They stay on the shelf even if the original is moved or deleted. Removing one puts Glim's copy in the Trash."
                                        : "Glim keeps a link: nothing is copied, and a file that moves leaves the shelf.")
                    .font(.callout).foregroundStyle(.secondary)
                Toggle("Mirror button in the open island", isOn: $settings.mirrorButton)
            }
            Section {
                Toggle("Save battery: Glim moves less on battery and only shows her eyes in Low Power Mode", isOn: $settings.batterySaver)
                Toggle("Rest when you are away: after two minutes she dozes and nothing moves", isOn: $settings.restWhenIdle)
                Toggle("Calm: no moving glow, no swimming", isOn: $settings.calm)
                Toggle("Say hello while she swims", isOn: $settings.glimGreets)
                Toggle("Welcome me when the island opens", isOn: $settings.welcome)
                TextField("What Glim calls you", text: $settings.callName, prompt: Text(NSFullUserName().split(separator: " ").first.map(String.init) ?? "Your name"))
            } header: {
                Text("Glim")
            }
            Section {
                Toggle("Bring other apps' notifications to Glim", isOn: $settings.glimNotifications)
                if settings.glimNotifications {
                    MuteControls()
                    HStack {
                        Button("Allow Full Disk Access…") { NotificationReader.openFullDiskAccess() }
                        Button("Notification settings…") { NotificationReader.openNotificationSettings() }
                    }
                }
            } header: {
                Text("Notifications")
            } footer: {
                Text("Glim reads them from the notification log macOS keeps, on this Mac only. To stop macOS showing its own banner too, set that app's alert style to None in Notification settings.")
            }
        }
        .formStyle(.grouped)
    }
}

/// Glim's eyes: shape, colours, size and what they do, with a live preview.
struct EyeSettings: View {
    @ObservedObject var settings = Settings.shared
    @State private var mood: GlimMood = .idle
    @State private var activity: EyeActivity? = .code

    var body: some View {
        Section("Her eyes") {
            HStack(spacing: 16) {
                EyesPreview(mood: settings.eyeMoods ? mood : .idle, activity: settings.eyeActivity ? activity : nil, cell: CGFloat(settings.eyeCell) * 1.6)
                    .frame(width: 150, height: 64)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 6) {
                    Picker("Mood", selection: $mood) {
                        ForEach(EyeMoods.all) { Text($0.label).tag($0) }
                    }
                    Picker("Doing", selection: $activity) {
                        Text("Nothing").tag(EyeActivity?.none)
                        ForEach(EyeActivity.allCases, id: \.self) { Text($0.label).tag(EyeActivity?.some($0)) }
                    }
                }
            }
            Picker("Shape", selection: $settings.eyeShape) {
                ForEach(EyeMoods.shapes, id: \.0) { Text($0.1).tag($0.0) }
            }
            Picker("Colour", selection: $settings.eyeColor) {
                Text("Her mood").tag("mood"); Text("Accent").tag("accent"); Text("White").tag("white")
                Text("Aqua").tag("aqua"); Text("Pink").tag("pink"); Text("Gold").tag("gold"); Text("My own").tag("custom")
            }
            if settings.eyeColor == "custom" {
                ColorPicker("Eye colour", selection: Binding(get: { Color(hex: settings.eyeHex.isEmpty ? "#5ED3B1" : settings.eyeHex) },
                                                              set: { settings.eyeHex = $0.hexString }), supportsOpacity: false)
            }
            if settings.eyeShape == "round" || settings.eyeShape == "cat" {
                ColorPicker("Pupil", selection: Binding(get: { Color(hex: settings.pupilHex.isEmpty ? "#0B1418" : settings.pupilHex) },
                                                        set: { settings.pupilHex = $0.hexString }), supportsOpacity: false)
            }
            LabeledContent("Pixel size") { Slider(value: $settings.eyeCell, in: 1.5...3, step: 0.5) }
            LabeledContent("Space between") { Slider(value: $settings.eyeGap, in: 2...8, step: 1) }
            LabeledContent("Follow the pointer") { Slider(value: $settings.eyeLook, in: 0...2, step: 1) }
            Toggle("Shine", isOn: $settings.eyeShine)
            Toggle("Glow", isOn: $settings.eyeGlow)
            Toggle("Blink", isOn: $settings.eyeBlink)
            Toggle("Brows when she feels something", isOn: $settings.eyeBrows)
            Toggle("Show her mood: smile, squint, droop", isOn: $settings.eyeMoods)
            Toggle("Show what you are doing: chatting, coding, watching", isOn: $settings.eyeActivity)
            Toggle("Warn about rain, heat and cold", isOn: $settings.eyeWeather)
        }
    }
}

enum EyeMoods {
    static let all: [GlimMood] = [.idle, .happy, .wink, .love, .sleepy, .asleep, .surprised, .focused, .curious, .sad, .worried, .dizzy, .hot, .cold, .rainy]
    static let shapes: [(String, String)] = [("pill", "Jelly"), ("round", "Fish"), ("dot", "Minimal"), ("square", "Block"),
                                             ("cat", "Cat"), ("heart", "Heart"), ("star", "Star"), ("ring", "Ring")]
}

extension Color {
    /// #RRGGBB, for keeping a picked colour in the settings.
    var hexString: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return String(format: "#%02X%02X%02X", Int(c.redComponent * 255), Int(c.greenComponent * 255), Int(c.blueComponent * 255))
    }
}


/// Mute for a while, mute mail, and which apps are muted, in Settings.
struct MuteControls: View {
    @ObservedObject var mute = NotificationMute.shared

    var body: some View {
        HStack {
            Menu(mute.allMuted ? mute.label : "Mute notifications…") {
                Button("For 30 minutes") { mute.mute(for: 30) }
                Button("For 1 hour") { mute.mute(for: 60) }
                Button("For 3 hours") { mute.mute(for: 180) }
                Button("Until tomorrow morning") { mute.untilTomorrow() }
                Button("Until I unmute") { mute.mute(for: nil) }
                if mute.allMuted { Divider(); Button("Unmute") { mute.unmute() } }
            }
            if mute.allMuted { Button("Unmute") { mute.unmute() } }
        }
        Toggle("Mute email only (it still collects in the Email section)", isOn: $mute.mail)
        ForEach(mute.apps, id: \.self) { bundle in
            HStack {
                Text("Muted: \(NotificationReader.appName(bundle))")
                Spacer()
                Button("Unmute") { mute.toggle(app: bundle) }
            }
        }
        Text("Muted notifications stay in the Inbox. They just do not pop out of the notch or make a sound. Mute one app from its row in the Inbox.")
            .font(.footnote).foregroundStyle(.secondary)
    }
}
