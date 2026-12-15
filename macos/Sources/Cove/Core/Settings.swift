// SPDX-License-Identifier: GPL-3.0-or-later
// The user's choices, kept in UserDefaults (io.github.feblcsack.cove).

import Combine
import Foundation

enum Page: String, CaseIterable, Identifiable, Codable {
    case home, today, music, weather, timer, tasks, notes, prompter, calendar, clipboard, files, devices, apps, system, usage, agents, harbor, glim, eyes, pill, inbox
    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: "Home"
        case .today: "Today"
        case .weather: "Weather"
        case .notes: "Notes"
        case .prompter: "Prompter"
        case .music: "Music"
        case .timer: "Focus"
        case .tasks: "Tasks"
        case .calendar: "Calendar"
        case .clipboard: "Clipboard"
        case .files: "Shelf"
        case .devices: "Devices"
        case .apps: "Apps"
        case .system: "System"
        case .usage: "AI usage"
        case .agents: "Agents"
        case .harbor: "Harbor"
        case .glim: "Glim"
        case .eyes: "Eyes"
        case .pill: "Pill"
        case .inbox: "Inbox"
        }
    }

    /// SF Symbols at one weight, the island's line icons on macOS.
    var symbol: String {
        switch self {
        case .home: "house"
        case .today: "sun.horizon"
        case .weather: "cloud.sun"
        case .notes: "note.text"
        case .prompter: "text.line.first.and.arrowtriangle.forward"
        case .music: "music.note"
        case .timer: "timer"
        case .tasks: "checklist"
        case .calendar: "calendar"
        case .clipboard: "doc.on.clipboard"
        case .files: "tray"
        case .devices: "headphones"
        case .apps: "hourglass"
        case .system: "cpu"
        case .usage: "gauge.with.dots.needle.50percent"
        case .agents: "terminal"
        case .harbor: "point.3.connected.trianglepath.dotted"
        case .glim: "drop"
        case .eyes: "eyes"
        case .pill: "capsule"
        case .inbox: "bell"
        }
    }
}

/// Pages come in a few groups, as Lumi's categories: the open island shows the groups as icons and the pages of
/// the chosen group as words, so seventeen pages never crowd one row. Two fingers sideways move between groups.
enum PageGroup: String, CaseIterable, Identifiable {
    case day, media, focus, shelf, mac, ai, glim
    var id: String { rawValue }

    var title: String {
        switch self {
        case .day: "Day"
        case .media: "Music"
        case .focus: "Focus"
        case .shelf: "Shelf"
        case .mac: "Mac"
        case .ai: "Agents"
        case .glim: "Glim"
        }
    }

    var symbol: String {
        switch self {
        case .day: "sun.horizon"
        case .media: "music.note"
        case .focus: "timer"
        case .shelf: "tray"
        case .mac: "laptopcomputer"
        case .ai: "terminal"
        case .glim: "drop"
        }
    }

    var pages: [Page] {
        switch self {
        case .day: [.home, .today, .weather, .inbox]
        case .media: [.music]
        case .focus: [.timer, .tasks, .calendar, .notes, .prompter]
        case .shelf: [.clipboard, .files, .harbor]
        case .mac: [.devices, .apps, .system]
        case .ai: [.agents, .usage]
        case .glim: [.glim, .eyes, .pill]
        }
    }

    static func of(_ page: Page) -> PageGroup { allCases.first { $0.pages.contains(page) } ?? .day }
}

extension Page {
    /// Isle's defaults: the System monitor and AI usage are turned on in Settings.
    var onByDefault: Bool { ![.system, .usage, .prompter].contains(self) }
}

enum Look: String, CaseIterable, Identifiable {
    case black, glass
    var id: String { rawValue }
}

final class Settings: ObservableObject {
    static let shared = Settings()
    private let defaults = UserDefaults.standard

    @Published var look: Look { didSet { defaults.set(look.rawValue, forKey: "look") } }
    @Published var pages: [Page] { didSet { defaults.set(pages.map(\.rawValue), forKey: "pages") } }
    @Published var large: Bool { didSet { defaults.set(large, forKey: "large") } }
    @Published var companion: Bool { didSet { defaults.set(companion, forKey: "companion") } }
    @Published var lowTide: Bool { didSet { defaults.set(lowTide, forKey: "lowTide") } }
    @Published var lowTideFullscreen: Bool { didSet { defaults.set(lowTideFullscreen, forKey: "lowTideFullscreen") } }
    @Published var lowTidePresenting: Bool { didSet { defaults.set(lowTidePresenting, forKey: "lowTidePresenting") } }
    @Published var harbor: Bool { didSet { defaults.set(harbor, forKey: "harbor") } }
    @Published var ambient: String { didSet { defaults.set(ambient, forKey: "ambient") } }
    @Published var doNotDisturb: Bool { didSet { defaults.set(doNotDisturb, forKey: "doNotDisturb") } }
    @Published var focusMinutes: Int { didSet { defaults.set(focusMinutes, forKey: "focusMinutes") } }
    @Published var breakMinutes: Int { didSet { defaults.set(breakMinutes, forKey: "breakMinutes") } }
    @Published var showDate: Bool { didSet { defaults.set(showDate, forKey: "showDate") } }
    /// The assistant's shape and colour (bot.json; a colour id, #rrggbb or "natural").
    @Published var botShape: String { didSet { defaults.set(botShape, forKey: "botShape") } }
    @Published var botColor: String { didSet { defaults.set(botColor, forKey: "botColor") } }
    /// AI plan limits (Usage page): off until turned on, then Claude and ChatGPT each.
    @Published var usage: Bool { didSet { defaults.set(usage, forKey: "usage") } }
    @Published var usageClaude: Bool { didSet { defaults.set(usageClaude, forKey: "usageClaude") } }
    @Published var usageCodex: Bool { didSet { defaults.set(usageCodex, forKey: "usageCodex") } }
    // Look, the mascot's behaviour, weather and care (after Lumi's settings).
    @Published var accent: String { didSet { defaults.set(accent, forKey: "accent") } }
    @Published var accentFollowsMusic: Bool { didSet { defaults.set(accentFollowsMusic, forKey: "accentFollowsMusic") } }
    @Published var glow: String { didSet { defaults.set(glow, forKey: "glow") } }
    @Published var glowStrength: Double { didSet { defaults.set(glowStrength, forKey: "glowStrength") } }
    @Published var glassTint: Bool { didSet { defaults.set(glassTint, forKey: "glassTint") } }
    @Published var equalizer: String { didSet { defaults.set(equalizer, forKey: "equalizer") } }
    @Published var calm: Bool { didSet { defaults.set(calm, forKey: "calm") } }
    @Published var energy: String { didSet { defaults.set(energy, forKey: "energy") } }
    @Published var cursor: String { didSet { defaults.set(cursor, forKey: "cursor") } }
    @Published var wanders: Bool { didSet { defaults.set(wanders, forKey: "wanders") } }
    @Published var speaksUp: Bool { didSet { defaults.set(speaksUp, forKey: "speaksUp") } }
    @Published var sounds: Bool { didSet { defaults.set(sounds, forKey: "sounds") } }
    /// The interface sounds, each on its own: the notch opening and closing, taps and swipes, Glim's chirps. (Typing
    /// and message sounds have theirs.) The alarm for reminders is none of these: it always sounds, see ReminderPrefs.
    @Published var soundOpen: Bool { didSet { defaults.set(soundOpen, forKey: "soundOpen") } }
    @Published var soundTaps: Bool { didSet { defaults.set(soundTaps, forKey: "soundTaps") } }
    @Published var soundGlim: Bool { didSet { defaults.set(soundGlim, forKey: "soundGlim") } }
    /// All the interface sounds at once, for the one switch.
    var allSounds: Bool {
        get { soundOpen || soundTaps || soundGlim || keyboardSounds || messageSound }
        set { soundOpen = newValue; soundTaps = newValue; soundGlim = newValue; keyboardSounds = newValue; messageSound = newValue; sounds = newValue }
    }
    @Published var timeInPill: Bool { didSet { defaults.set(timeInPill, forKey: "timeInPill") } }
    /// How Glim keeps you company with the island closed: "swim" round the notch, or "still" inside it.
    @Published var glimMode: String { didSet { defaults.set(glimMode, forKey: "glimMode") } }
    /// How her eyes look when she is only eyes: jelly (tall glowing pills), fish (round with a pupil) or minimal.
    @Published var eyeStyle: String { didSet { defaults.set(eyeStyle, forKey: "eyeStyle") } }
    /// mood, accent, white, aqua, pink or gold.
    @Published var eyeColor: String { didSet { defaults.set(eyeColor, forKey: "eyeColor") } }
    @Published var eyeSize: Double { didSet { defaults.set(eyeSize, forKey: "eyeSize") } }
    @Published var eyeGlow: Bool { didSet { defaults.set(eyeGlow, forKey: "eyeGlow") } }
    @Published var eyeBlink: Bool { didSet { defaults.set(eyeBlink, forKey: "eyeBlink") } }
    /// Eyes that smile, squint and droop with her mood.
    @Published var eyeMoods: Bool { didSet { defaults.set(eyeMoods, forKey: "eyeMoods") } }
    /// What the closed island shows: time, timeDate, weather, battery or none.
    @Published var pillInfo: String { didSet { defaults.set(pillInfo, forKey: "pillInfo") } }
    /// compact, regular or wide (without a hardware notch).
    @Published var pillWidth: String { didSet { defaults.set(pillWidth, forKey: "pillWidth") } }
    @Published var pillMusic: Bool { didSet { defaults.set(pillMusic, forKey: "pillMusic") } }
    @Published var pillTimer: Bool { didSet { defaults.set(pillTimer, forKey: "pillTimer") } }
    /// hover or click.
    @Published var openOn: String { didSet { defaults.set(openOn, forKey: "openOn") } }
    @Published var hoverDelay: Double { didSet { defaults.set(hoverDelay, forKey: "hoverDelay") } }
    @Published var closeDelay: Double { didSet { defaults.set(closeDelay, forKey: "closeDelay") } }
    @Published var haptics: Bool { didSet { defaults.set(haptics, forKey: "haptics") } }
    /// On battery Glim moves less; in Low Power Mode she only shows her eyes.
    @Published var batterySaver: Bool { didSet { defaults.set(batterySaver, forKey: "batterySaver") } }
    /// Away from the Mac two minutes: she dozes and nothing animates.
    @Published var restWhenIdle: Bool { didSet { defaults.set(restWhenIdle, forKey: "restWhenIdle") } }
    /// Files dropped on the island are copied into Cove, so they stay even if the original moves.
    @Published var shelfCopy: Bool { didSet { defaults.set(shelfCopy, forKey: "shelfCopy") } }
    @Published var mirrorButton: Bool { didSet { defaults.set(mirrorButton, forKey: "mirrorButton") } }
    /// Her eyes' shape: pill, round, dot, square, cat, heart, star or ring (8-bit, drawn on a pixel grid).
    @Published var eyeShape: String { didSet { defaults.set(eyeShape, forKey: "eyeShape") } }
    /// A colour of the user's own for the eyes (#RRGGBB), used when eyeColor is custom.
    @Published var eyeHex: String { didSet { defaults.set(eyeHex, forKey: "eyeHex") } }
    @Published var pupilHex: String { didSet { defaults.set(pupilHex, forKey: "pupilHex") } }
    /// Points per pixel of the eyes: 1.5 (fine) to 3 (chunky).
    @Published var eyeCell: Double { didSet { defaults.set(eyeCell, forKey: "eyeCell") } }
    /// Pixels between the eyes.
    @Published var eyeGap: Double { didSet { defaults.set(eyeGap, forKey: "eyeGap") } }
    @Published var eyeShine: Bool { didSet { defaults.set(eyeShine, forKey: "eyeShine") } }
    @Published var eyeBrows: Bool { didSet { defaults.set(eyeBrows, forKey: "eyeBrows") } }
    /// How far the eyes follow the pointer, in pixels.
    @Published var eyeLook: Double { didSet { defaults.set(eyeLook, forKey: "eyeLook") } }
    /// A little icon for what you are doing: chatting, coding, watching, music, a meeting.
    @Published var eyeActivity: Bool { didSet { defaults.set(eyeActivity, forKey: "eyeActivity") } }
    /// Rain coming, heat or cold show on her eyes and as a warning.
    @Published var eyeWeather: Bool { didSet { defaults.set(eyeWeather, forKey: "eyeWeather") } }
    /// Her body: mood, accent or #RRGGBB.
    @Published var glimColor: String { didSet { defaults.set(glimColor, forKey: "glimColor") } }
    /// classic (dithered sea glass), flat (8-bit, no dither) or glass (see-through).
    @Published var glimStyle: String { didSet { defaults.set(glimStyle, forKey: "glimStyle") } }
    /// none, bow, crown, headphones, leaf, cap or flower.
    @Published var glimHat: String { didSet { defaults.set(glimHat, forKey: "glimHat") } }
    /// Her size while swimming: 1, 1.5 or 2.
    /// In low tide, the pointer at the top edge brings the island back over fullscreen apps.
    @Published var revealInFullscreen: Bool { didSet { defaults.set(revealInFullscreen, forKey: "revealInFullscreen") } }
    /// While she swims, Glim greets you now and then; off keeps her quiet for focus.
    /// What Glim calls you; empty uses the Mac's first name.
    @Published var callName: String { didSet { defaults.set(callName, forKey: "callName") } }
    /// Glim greets you each time the island opens.
    @Published var welcome: Bool { didSet { defaults.set(welcome, forKey: "welcome") } }
    /// mech, basic, bubble or press.
    @Published var soundPack: String { didSet { defaults.set(soundPack, forKey: "soundPack"); Sounds.prepare() } }
    @Published var keyboardSounds: Bool { didSet { defaults.set(keyboardSounds, forKey: "keyboardSounds") } }
    @Published var messageSound: Bool { didSet { defaults.set(messageSound, forKey: "messageSound") } }
    /// How a page arrives: fade, slide, zoom, rise or liquid.
    @Published var pageAnim: String { didSet { defaults.set(pageAnim, forKey: "pageAnim") } }
    @Published var glimGreets: Bool { didSet { defaults.set(glimGreets, forKey: "glimGreets") } }
    /// Other apps' notifications come to Glim (read from the notification database; needs Full Disk Access).
    @Published var glimNotifications: Bool { didSet { defaults.set(glimNotifications, forKey: "glimNotifications") } }
    @Published var glimSize: Double { didSet { defaults.set(glimSize, forKey: "glimSize") } }
    /// How loud the interface sounds are, 0...1.
    @Published var soundVolume: Double { didSet { defaults.set(soundVolume, forKey: "soundVolume") } }
    @Published var weatherCity: String { didSet { defaults.set(weatherCity, forKey: "weatherCity") } }
    @Published var weatherLat: Double { didSet { defaults.set(weatherLat, forKey: "weatherLat") } }
    @Published var weatherLon: Double { didSet { defaults.set(weatherLon, forKey: "weatherLon") } }
    @Published var fahrenheit: Bool { didSet { defaults.set(fahrenheit, forKey: "fahrenheit") } }
    @Published var careWater: Int { didSet { defaults.set(careWater, forKey: "careWater") } }
    @Published var careEyes: Int { didSet { defaults.set(careEyes, forKey: "careEyes") } }
    @Published var careStretch: Int { didSet { defaults.set(careStretch, forKey: "careStretch") } }
    @Published var careLate: Bool { didSet { defaults.set(careLate, forKey: "careLate") } }
    /// The line being sung, under the closed island.
    @Published var closedLyrics: Bool { didSet { defaults.set(closedLyrics, forKey: "closedLyrics") } }

    private init() {
        // Before 1.1.2 one switch ("sounds") decided every sound. Each now has its own, which start as that switch was.
        if defaults.object(forKey: "soundsSplit") == nil {
            let old = defaults.object(forKey: "sounds") as? Bool ?? true
            for key in ["soundOpen", "soundTaps", "soundGlim"] { defaults.set(old, forKey: key) }
            if !old { defaults.set(false, forKey: "keyboardSounds"); defaults.set(false, forKey: "messageSound") }
            defaults.set(true, forKey: "soundsSplit")
        }
        defaults.register(defaults: [
            "look": Look.black.rawValue,
            "pages": Page.allCases.filter(\.onByDefault).map(\.rawValue), "usage": false, "usageClaude": true, "usageCodex": true,
            "large": false, "companion": true, "lowTide": true, "lowTideFullscreen": true,
            "lowTidePresenting": true, "harbor": false, "ambient": "off", "doNotDisturb": false,
            "focusMinutes": 25, "breakMinutes": 5, "showDate": false, "closedLyrics": true, "botShape": "circle", "botColor": "cloud",
            "accent": "seaGlass", "accentFollowsMusic": true, "glow": "aurora", "glowStrength": 1.0, "glassTint": true, "equalizer": "bars", "calm": false, "energy": "usual", "cursor": "glance", "wanders": true, "speaksUp": true, "sounds": true, "soundOpen": true, "soundTaps": true, "soundGlim": true, "eyeShape": "pill", "eyeHex": "", "pupilHex": "#0B1418", "eyeCell": 2.0, "eyeGap": 4.0, "eyeShine": true, "eyeBrows": true, "eyeLook": 1.0, "eyeActivity": true, "eyeWeather": true, "glimColor": "mood", "glimStyle": "classic", "glimHat": "none", "glimSize": 1.0, "glimGreets": true, "callName": "", "welcome": true, "soundPack": "mech", "keyboardSounds": true, "messageSound": true, "pageAnim": "liquid", "glimNotifications": false, "revealInFullscreen": true, "glimMode": "swim", "soundVolume": 0.5, "eyeStyle": "jelly", "eyeColor": "mood", "eyeSize": 1.0, "eyeGlow": true, "eyeBlink": true, "eyeMoods": true, "pillInfo": "time", "pillWidth": "regular", "pillMusic": true, "pillTimer": true, "openOn": "hover", "hoverDelay": 0.18, "closeDelay": 0.35, "haptics": true, "batterySaver": true, "restWhenIdle": true, "shelfCopy": true, "mirrorButton": true, "timeInPill": true, "weatherCity": "", "weatherLat": 0.0, "weatherLon": 0.0, "fahrenheit": false, "careWater": 60, "careEyes": 20, "careStretch": 90, "careLate": true, 
        ])
        look = Look(rawValue: defaults.string(forKey: "look") ?? "") ?? .black
        pages = (defaults.stringArray(forKey: "pages") ?? []).compactMap(Page.init(rawValue:))
        large = defaults.bool(forKey: "large")
        companion = defaults.bool(forKey: "companion")
        lowTide = defaults.bool(forKey: "lowTide")
        lowTideFullscreen = defaults.bool(forKey: "lowTideFullscreen")
        lowTidePresenting = defaults.bool(forKey: "lowTidePresenting")
        harbor = defaults.bool(forKey: "harbor")
        ambient = defaults.string(forKey: "ambient") ?? "off"
        doNotDisturb = defaults.bool(forKey: "doNotDisturb")
        focusMinutes = defaults.integer(forKey: "focusMinutes")
        breakMinutes = defaults.integer(forKey: "breakMinutes")
        showDate = defaults.bool(forKey: "showDate")
        closedLyrics = defaults.bool(forKey: "closedLyrics")
        botShape = defaults.string(forKey: "botShape") ?? "circle"
        botColor = defaults.string(forKey: "botColor") ?? "cloud"
        usage = defaults.bool(forKey: "usage")
        usageClaude = defaults.bool(forKey: "usageClaude")
        usageCodex = defaults.bool(forKey: "usageCodex")
        accent = defaults.string(forKey: "accent") ?? ""
        accentFollowsMusic = defaults.bool(forKey: "accentFollowsMusic")
        glow = defaults.string(forKey: "glow") ?? ""
        glowStrength = defaults.double(forKey: "glowStrength")
        glassTint = defaults.bool(forKey: "glassTint")
        equalizer = defaults.string(forKey: "equalizer") ?? ""
        calm = defaults.bool(forKey: "calm")
        energy = defaults.string(forKey: "energy") ?? ""
        cursor = defaults.string(forKey: "cursor") ?? ""
        wanders = defaults.bool(forKey: "wanders")
        speaksUp = defaults.bool(forKey: "speaksUp")
        sounds = defaults.bool(forKey: "sounds")
        soundOpen = defaults.bool(forKey: "soundOpen")
        soundTaps = defaults.bool(forKey: "soundTaps")
        soundGlim = defaults.bool(forKey: "soundGlim")
        timeInPill = defaults.bool(forKey: "timeInPill")
        glimMode = defaults.string(forKey: "glimMode") ?? "swim"
        eyeShape = defaults.string(forKey: "eyeShape") ?? ""
        eyeHex = defaults.string(forKey: "eyeHex") ?? ""
        pupilHex = defaults.string(forKey: "pupilHex") ?? ""
        eyeCell = defaults.double(forKey: "eyeCell")
        eyeGap = defaults.double(forKey: "eyeGap")
        eyeShine = defaults.bool(forKey: "eyeShine")
        eyeBrows = defaults.bool(forKey: "eyeBrows")
        eyeLook = defaults.double(forKey: "eyeLook")
        eyeActivity = defaults.bool(forKey: "eyeActivity")
        eyeWeather = defaults.bool(forKey: "eyeWeather")
        glimColor = defaults.string(forKey: "glimColor") ?? ""
        glimStyle = defaults.string(forKey: "glimStyle") ?? ""
        glimHat = defaults.string(forKey: "glimHat") ?? ""
        glimSize = defaults.double(forKey: "glimSize")
        callName = defaults.string(forKey: "callName") ?? ""
        welcome = defaults.bool(forKey: "welcome")
        soundPack = defaults.string(forKey: "soundPack") ?? "mech"
        keyboardSounds = defaults.bool(forKey: "keyboardSounds")
        messageSound = defaults.bool(forKey: "messageSound")
        pageAnim = defaults.string(forKey: "pageAnim") ?? "liquid"
        glimGreets = defaults.bool(forKey: "glimGreets")
        glimNotifications = defaults.bool(forKey: "glimNotifications")
        revealInFullscreen = defaults.bool(forKey: "revealInFullscreen")
        eyeStyle = defaults.string(forKey: "eyeStyle") ?? ""
        eyeColor = defaults.string(forKey: "eyeColor") ?? ""
        eyeSize = defaults.double(forKey: "eyeSize")
        eyeGlow = defaults.bool(forKey: "eyeGlow")
        eyeBlink = defaults.bool(forKey: "eyeBlink")
        eyeMoods = defaults.bool(forKey: "eyeMoods")
        pillInfo = defaults.string(forKey: "pillInfo") ?? ""
        pillWidth = defaults.string(forKey: "pillWidth") ?? ""
        pillMusic = defaults.bool(forKey: "pillMusic")
        pillTimer = defaults.bool(forKey: "pillTimer")
        openOn = defaults.string(forKey: "openOn") ?? ""
        hoverDelay = defaults.double(forKey: "hoverDelay")
        closeDelay = defaults.double(forKey: "closeDelay")
        haptics = defaults.bool(forKey: "haptics")
        batterySaver = defaults.bool(forKey: "batterySaver")
        restWhenIdle = defaults.bool(forKey: "restWhenIdle")
        shelfCopy = defaults.bool(forKey: "shelfCopy")
        mirrorButton = defaults.bool(forKey: "mirrorButton")
        soundVolume = defaults.double(forKey: "soundVolume")
        weatherCity = defaults.string(forKey: "weatherCity") ?? ""
        weatherLat = defaults.double(forKey: "weatherLat")
        weatherLon = defaults.double(forKey: "weatherLon")
        fahrenheit = defaults.bool(forKey: "fahrenheit")
        careWater = defaults.integer(forKey: "careWater")
        careEyes = defaults.integer(forKey: "careEyes")
        careStretch = defaults.integer(forKey: "careStretch")
        careLate = defaults.bool(forKey: "careLate")
        if pages.isEmpty { pages = [.home] }
        // Pages new in this version join the ones chosen before, in their place, if they are on by default.
        let seen = Set(defaults.stringArray(forKey: "pagesSeen") ?? pages.map(\.rawValue))
        let added = Page.allCases.filter { !seen.contains($0.rawValue) && $0.onByDefault }
        if !added.isEmpty { pages = Page.allCases.filter { pages.contains($0) || added.contains($0) } }
        defaults.set(Page.allCases.map(\.rawValue), forKey: "pagesSeen")
    }

    var lowTideRules: [String: Any] {
        ["enabled": lowTide, "on_fullscreen": lowTideFullscreen, "on_presenting": lowTidePresenting, "on_sharing": true]
    }
}

extension Settings {
    /// The name Glim uses: what you set, else the Mac's first name.
    var yourName: String {
        let set = callName.trimmingCharacters(in: .whitespaces)
        if !set.isEmpty { return set }
        return NSFullUserName().split(separator: " ").first.map(String.init) ?? ""
    }
}
