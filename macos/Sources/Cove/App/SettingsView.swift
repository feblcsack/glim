// SPDX-License-Identifier: GPL-3.0-or-later
// Cove's settings window.

import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var model: IslandModel
    @ObservedObject var settings = Settings.shared
    @State private var claudeHooked = Agents.hooked("claude")
    @State private var codexHooked = Agents.hooked("codex")
    @State private var hookError: String?
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        TabView {
            lookTab.tabItem { Label("Look", systemImage: "paintpalette") }
            PillSettings().tabItem { Label("Pill", systemImage: "capsule") }
            BehaviourSettings().tabItem { Label("Behaviour", systemImage: "hand.tap") }
            GlimSettings().tabItem { Label("Glim", systemImage: "drop") }
            DaySettings().environmentObject(model).tabItem { Label("Day", systemImage: "calendar") }
            pagesTab.tabItem { Label("Pages", systemImage: "square.grid.2x2") }
            assistantTab.tabItem { Label("Assistant", systemImage: "terminal") }
            coveTab.tabItem { Label("About", systemImage: "drop") }
        }
        .frame(width: 720, height: 720)
    }

    private var lookTab: some View {
        Form {
            Section("Island") {
                Picker("Style", selection: $settings.look) {
                    Text("Black").tag(Look.black)
                    Text("Glass").tag(Look.glass)
                }
                .pickerStyle(.segmented)
                Toggle("Tint the glass with the accent", isOn: $settings.glassTint).disabled(settings.look != .glass)
                Toggle("Large size", isOn: $settings.large)
            }
            Section("Colour") {
                HStack(spacing: 10) {
                    ForEach(AccentChoice.allCases) { c in
                        Button { settings.accent = c.rawValue } label: {
                            Circle().fill(LinearGradient(colors: [c.color, c.color.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 24, height: 24)
                                .overlay(Circle().strokeBorder(Color.primary.opacity(settings.accent == c.rawValue ? 0.9 : 0.1), lineWidth: settings.accent == c.rawValue ? 2 : 1))
                        }
                        .buttonStyle(.plain).help(c.label)
                    }
                }
                Toggle("Follow the colours of what's playing", isOn: $settings.accentFollowsMusic)
                Text("The accent, the glow and the equalizer take the colours of the cover that is playing.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Glow") {
                Picker("Light behind the open island", selection: $settings.glow) {
                    ForEach(GlowStyle.allCases) { Text($0.label).tag($0.rawValue) }
                }
                Slider(value: $settings.glowStrength, in: 0.3...1.6) { Text("Strength") }
                    .disabled(settings.glow == "off")
                Picker("Equalizer", selection: $settings.equalizer) {
                    Text("Bars").tag("bars")
                    Text("Wave").tag("wave")
                    Text("Pixels").tag("pixels")
                }
                .pickerStyle(.segmented)
                Toggle("Calm: less motion everywhere", isOn: $settings.calm)
            }
            Section("Music") {
                Toggle("Lyrics under the closed island", isOn: $settings.closedLyrics)
            }
        }
        .formStyle(.grouped)
    }

    private var pagesTab: some View {
        Form {
            Section("Pages in the island") {
                ForEach(Page.allCases) { page in
                    Toggle(isOn: Binding(
                        get: { settings.pages.contains(page) },
                        set: { on in
                            if on { settings.pages = Page.allCases.filter { settings.pages.contains($0) || $0 == page } }
                            else if settings.pages.count > 1 { settings.pages.removeAll { $0 == page } }
                        })) { Label(page.title, systemImage: page.symbol) }
                }
            }
            Section("Low tide") {
                Toggle("Draw back while you present or watch full screen", isOn: $settings.lowTide)
                Toggle("Full screen apps", isOn: $settings.lowTideFullscreen).disabled(!settings.lowTide)
                Toggle("Presentations", isOn: $settings.lowTidePresenting).disabled(!settings.lowTide)
                Toggle("Do Not Disturb", isOn: $settings.doNotDisturb)
            }
        }
        .formStyle(.grouped)
    }

    private var assistantTab: some View {
        Form {
            Section("Assistant") {
                BotPicker()
            }
            Section("Agents") {
                Toggle("Claude Code asks in the island", isOn: Binding(get: { claudeHooked }, set: { setHook("claude", $0) }))
                Toggle("Codex asks in the island", isOn: Binding(get: { codexHooked }, set: { setHook("codex", $0) }))
                if let hookError { Text(hookError).foregroundStyle(Tokens.error) }
            }
            Section("AI usage") {
                Toggle("Show my Claude and ChatGPT limits", isOn: $settings.usage)
                Toggle("Claude (Claude Code's sign-in)", isOn: $settings.usageClaude).disabled(!settings.usage)
                Toggle("ChatGPT (Codex's sign-in)", isOn: $settings.usageCodex).disabled(!settings.usage)
                Text("Warns at 80% and 95%. Nothing is sent anywhere but to Anthropic and OpenAI, who already hold these numbers.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private var coveTab: some View {
        Form {
            Section("Glim") {
                Toggle("Open at login", isOn: Binding(get: { launchAtLogin }, set: { on in
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }))
                Text("Glim \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"). Free software under the GPL-3.0; see NOTICE.md for the code it builds on. Weather from Open-Meteo, lyrics from LRCLIB.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func setHook(_ ai: String, _ on: Bool) {
        do {
            try Agents.setHooks(ai, on: on)
            hookError = nil
        } catch {
            hookError = "Couldn't change \(ai == "claude" ? "Claude Code" : "Codex")'s settings: \(error)"
        }
        claudeHooked = Agents.hooked("claude")
        codexHooked = Agents.hooked("codex")
    }
}

/// Isle's "Make it yours": every shape, in its own colours or any of Cove's, the chosen one alive.
struct BotPicker: View {
    @ObservedObject var settings = Settings.shared
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                BotFace(shape: settings.botShape, color: settings.botColor, expression: .happy, size: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text(BotCatalog.shape(settings.botShape)?.label ?? "").font(.headline)
                    Text(settings.botColor == BotCatalog.natural ? "Its own colours" : BotCatalog.color(settings.botColor)?.label ?? settings.botColor)
                        .foregroundStyle(.secondary)
                }
            }
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(BotCatalog.shapes) { shape in
                    let chosen = shape.id == settings.botShape
                    Button {
                        settings.botShape = shape.id
                        // An object comes in its own colours; a round shape keeps the colour picked.
                        if shape.natural != nil, settings.botColor == "cloud" { settings.botColor = BotCatalog.natural }
                        if shape.natural == nil, settings.botColor == BotCatalog.natural { settings.botColor = "cloud" }
                    } label: {
                        VStack(spacing: 4) {
                            BotFace(shape: shape.id, color: shape.natural != nil && settings.botColor == BotCatalog.natural ? BotCatalog.natural
                                    : settings.botColor == BotCatalog.natural ? "cloud" : settings.botColor, size: 40, alive: false)
                            Text(shape.label).font(.caption).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(chosen ? Color.accentColor.opacity(0.18) : .clear))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(shape.label)
                }
            }
            HStack(spacing: 6) {
                Text("Colour").foregroundStyle(.secondary)
                swatch(BotCatalog.natural, label: "Its own colours", fill: AnyShapeStyle(AngularGradient(colors: [.orange, .pink, .purple, .blue, .green, .orange], center: .center)))
                ForEach(BotCatalog.colors) { c in swatch(c.id, label: c.label, fill: AnyShapeStyle(c.body)) }
            }
        }
        .padding(.vertical, 4)
    }

    private func swatch(_ id: String, label: String, fill: AnyShapeStyle) -> some View {
        Button { settings.botColor = id } label: {
            Circle().fill(fill).frame(width: 18, height: 18)
                .overlay(Circle().strokeBorder(Color.primary.opacity(settings.botColor == id ? 0.9 : 0.15), lineWidth: settings.botColor == id ? 2 : 1))
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label)
    }
}

/// Glim: on or off, how lively she is, what she does with your pointer, and every mood to look at.
struct GlimSettings: View {
    @ObservedObject var settings = Settings.shared
    @State private var preview: GlimMood = .happy

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    GlimView(mood: preview, scale: 4)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Glim").font(.title3.weight(.medium))
                        Text("A sea glass jellyfish who lives in the island. She dances to your music, holds an umbrella when it rains, cheers when a timer ends and dozes off late at night.")
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        Toggle("Show Glim", isOn: $settings.companion)
                    }
                }
            }
            Section("With the island closed") {
                Picker("Glim", selection: $settings.glimMode) {
                    Text("Swims round the notch").tag("swim")
                    Text("Only her eyes, in the notch").tag("eyes")
                    Text("Sits in the island").tag("still")
                }
                .pickerStyle(.radioGroup)
                Text(settings.glimMode == "swim"
                     ? "She hides behind the notch with only her eyes showing, swims out along under it, says hello now and then and slips back in on the other side."
                     : settings.glimMode == "eyes"
                     ? "Two eyes in the black that follow your pointer, blink and change with her mood. The lightest on the battery."
                     : "She stays in the island, watches your pointer, perks up when it comes near and answers a pat on the Today page.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            EyeSettings()
            Section("Behaviour") {
                Picker("Energy", selection: $settings.energy) {
                    Text("Chill").tag("chill"); Text("Usual").tag("usual"); Text("Playful").tag("playful")
                }
                .pickerStyle(.segmented)
                Picker("Your pointer", selection: $settings.cursor) {
                    Text("Glance").tag("glance"); Text("Watch").tag("watch"); Text("Ignore").tag("ignore")
                }
                .pickerStyle(.segmented)
                Toggle("Speaks up: greetings, weather, water and stretch reminders", isOn: $settings.speaksUp)
                Toggle("Show the time beside her", isOn: $settings.timeInPill)
            }
            Section("Her moods") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 8) {
                    ForEach(GlimMood.allCases) { mood in
                        Button { preview = mood; GlimVoice.chirp("happy") } label: {
                            VStack(spacing: 2) {
                                GlimView(mood: mood, scale: 1.75, still: true, glow: false)
                                Text(mood.label).font(.caption2).lineLimit(1).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 8).fill(preview == mood ? Color.accentColor.opacity(0.18) : .clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Calendar colours and shapes, the weather's place, focus lengths and the care reminders.
struct DaySettings: View {
    @EnvironmentObject var model: IslandModel
    @ObservedObject var settings = Settings.shared
    @State private var city = ""
    @State private var found: [WeatherService.City] = []

    private var categories: Binding<[EventCategory]> {
        Binding(get: { model.calendar.style.categories }, set: { model.calendar.style.categories = $0 })
    }

    var body: some View {
        Form {
            Section("Calendar colours and shapes") {
                ForEach(categories) { $cat in
                    HStack(spacing: 10) {
                        CategoryMark(category: cat, size: 12).frame(width: 16)
                        TextField("Name", text: $cat.name).textFieldStyle(.plain)
                        ColorPicker("", selection: Binding(get: { Color(hex: cat.color) }, set: { cat.color = $0.hex }), supportsOpacity: false)
                            .labelsHidden()
                        Picker("", selection: $cat.shape) {
                            ForEach(EventCategory.shapes, id: \.self) { Text($0.capitalized).tag($0) }
                        }
                        .labelsHidden().frame(width: 100)
                        Button { model.calendar.style.categories.removeAll { $0.id == cat.id } } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.plain).disabled(model.calendar.style.categories.count <= 1)
                    }
                }
                HStack {
                    Button("Add a category") {
                        model.calendar.style.categories.append(EventCategory(id: UUID().uuidString, name: "New", color: "#7FB4D6", shape: "dot"))
                    }
                    Spacer()
                    Button("Reset") { model.calendar.style.categories = EventCategory.defaults }
                }
            }
            Section {
                Text("Add your Google account to the Mac's Calendar once, and Glim shows its events, colours and Meet links with the rest. Glim reads them from the Mac, so there is nothing to sign in to here.")
                    .font(.callout).foregroundStyle(.secondary)
                ForEach(model.calendar.sources, id: \.name) { source in
                    LabeledContent(source.name) { Text(source.calendars.joined(separator: ", ")).font(.callout).foregroundStyle(.secondary).lineLimit(1) }
                }
                Button("Add a Google account…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!)
                }
                HStack {
                    Button { model.calendar.refresh() } label: { Label(model.calendar.syncing ? "Syncing…" : "Refresh now", systemImage: "arrow.clockwise") }
                        .disabled(model.calendar.syncing || !model.calendar.allowed)
                    Text(model.calendar.lastSynced.map { "Last synced " + $0.formatted(.relative(presentation: .named)) } ?? "Glim refreshes every minute and when Calendar changes.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } header: { Text("Google Calendar") }
            Section("Each calendar shows as") {
                ForEach(model.calendar.calendars, id: \.id) { c in
                    Picker(c.name, selection: Binding(get: { model.calendar.style.calendars[c.id] ?? "" },
                                                      set: { model.calendar.style.calendars[c.id] = $0.isEmpty ? nil : $0 })) {
                        Text("Guess from the title").tag("")
                        ForEach(model.calendar.style.categories) { Text($0.name).tag($0.id) }
                    }
                }
                if model.calendar.calendars.isEmpty {
                    Text("Allow Calendars for Glim in System Settings → Privacy & Security").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("Reminders") {
                Text("The wide card, where Glim stretches the notch and holds the reminder out, can be switched off for each kind. Off: a small alert, and the alarm still sounds.").font(.footnote).foregroundStyle(.secondary)
                ForEach([("calendar", "Events and task deadlines"), ("reminders", "Reminders you set"), ("bottles", "Bottles that wash up"),
                         ("care", "Water, rest, weather"), ("timer", "Focus timer ending")], id: \.0) { group, name in
                    Toggle("Wide card: \(name)", isOn: Binding(
                        get: { !model.remind.prefs.narrow.contains(group) },
                        set: { on in
                            if on { model.remind.prefs.narrow.removeAll { $0 == group } }
                            else if !model.remind.prefs.narrow.contains(group) { model.remind.prefs.narrow.append(group) }
                        }))
                }
                Divider()
                Text("How long before an event or a task's deadline Glim speaks up. Each event can have its own in its details.").font(.footnote).foregroundStyle(.secondary)
                LeadChips(leads: Binding(get: { model.remind.prefs.leads }, set: { model.remind.prefs.leads = $0 }))
                Picker("Sound", selection: Binding(get: { model.remind.prefs.alarm }, set: { model.remind.prefs.alarm = $0 })) {
                    Text("Glim's voice").tag("glim")
                    Text("Alarm bell").tag("chime")
                    Text("Silent").tag("off")
                }
                HStack {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                    Slider(value: Binding(get: { model.remind.prefs.volume }, set: { model.remind.prefs.volume = $0 }), in: 0.3...1)
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                    Button("Hear it") { Sounds.ring("reminder") }
                }
                Text("The alarm sounds even when the interface sounds are off.").font(.footnote).foregroundStyle(.secondary)
                Stepper("Snooze for \(model.remind.prefs.snooze) min", value: Binding(get: { model.remind.prefs.snooze }, set: { model.remind.prefs.snooze = $0 }), in: 1...60)
                Stepper("Stays out for \(model.remind.prefs.stay) s", value: Binding(get: { model.remind.prefs.stay }, set: { model.remind.prefs.stay = $0 }), in: 10...180, step: 10)
            }
            Section("Weather") {
                LabeledContent("Showing", value: settings.weatherCity.isEmpty ? "Not set" : settings.weatherCity)
                HStack {
                    TextField("Find a city, like Jakarta", text: $city).onSubmit { Task { found = await model.weather.search(city) } }
                    Button("Find") { Task { found = await model.weather.search(city) } }
                    Button("Use my location") { settings.weatherLat = 0; settings.weatherLon = 0; model.weather.refresh(force: true) }
                }
                ForEach(found) { c in
                    Button(c.label) { model.weather.choose(c); found = []; city = "" }.buttonStyle(.link)
                }
                Toggle("Fahrenheit", isOn: $settings.fahrenheit).onChange(of: settings.fahrenheit) { _ in model.weather.refresh(force: true) }
            }
            Section("Focus") {
                Stepper("Focus \(settings.focusMinutes) min", value: $settings.focusMinutes, in: 5...120, step: 5)
                Stepper("Break \(settings.breakMinutes) min", value: $settings.breakMinutes, in: 1...30)
            }
            Section("Looking after you") {
                Stepper(settings.careWater == 0 ? "Water: off" : "Water every \(settings.careWater) min", value: $settings.careWater, in: 0...180, step: 15)
                Stepper(settings.careEyes == 0 ? "Rest your eyes: off" : "Rest your eyes every \(settings.careEyes) min", value: $settings.careEyes, in: 0...120, step: 5)
                Stepper(settings.careStretch == 0 ? "Stretch: off" : "Stretch every \(settings.careStretch) min", value: $settings.careStretch, in: 0...240, step: 15)
                Toggle("A word when it's late", isOn: $settings.careLate)
                Text("Counted only while you are at the Mac, and quiet during Do Not Disturb.").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

extension Color {
    /// #rrggbb, for storing a picked colour.
    var hex: String {
        let c = rgb
        return String(format: "#%02X%02X%02X", Int((c.r * 255).rounded()), Int((c.g * 255).rounded()), Int((c.b * 255).rounded()))
    }
}
