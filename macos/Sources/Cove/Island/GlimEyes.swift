// SPDX-License-Identifier: GPL-3.0-or-later
// Glim as only her eyes, 8-bit, after Lumi's: two pixel eyes in the black of the closed island that follow the
// pointer, blink, change with her mood, and carry a little pixel icon for what you are doing (chatting, coding,
// watching, music, a meeting) or what the weather is about to do. Every frame is drawn once onto a pixel grid and
// kept; on screen it is one Core Animation layer, so the eyes cost nothing while they rest.

import AppKit
import SwiftUI

/// What you are up to, or what is coming, as a pixel icon beside her eyes.
enum EyeActivity: String, CaseIterable {
    case chat, code, watch, music, design, write, game, meeting, rain, hot, cold, sleep, alert, think, love, coffee, cheer

    var label: String {
        switch self {
        case .chat: "Chatting"
        case .code: "Coding"
        case .watch: "Watching"
        case .music: "Music"
        case .design: "Designing"
        case .write: "Writing"
        case .game: "Playing"
        case .meeting: "In a meeting"
        case .rain: "Rain coming"
        case .hot: "Hot out"
        case .cold: "Cold out"
        case .sleep: "Late"
        case .alert: "Needs you"
        case .think: "Thinking"
        case .love: "Love"
        case .coffee: "Break"
        case .cheer: "Done"
        }
    }

    /// Her face while you do it, when nothing else says more.
    var mood: GlimMood? {
        switch self {
        case .code, .write, .design: .focused
        case .game, .cheer: .joy
        case .chat: .happy
        case .watch: .curious
        case .rain: .rainy
        case .hot: .hot
        case .cold: .cold
        case .sleep: .sleepy
        case .alert: .surprised
        case .think: .curious
        case .love: .love
        case .coffee: .drink
        case .music, .meeting: nil
        }
    }

    /// The app in front, by its bundle id.
    static func of(app id: String) -> EyeActivity? {
        let id = id.lowercased()
        func any(_ keys: [String]) -> Bool { keys.contains { id.contains($0) } }
        if any(["zoom.xos", "microsoft.teams", "facetime", "webex", "skype"]) { return .meeting }
        if any(["mobilesms", "whatsapp", "telegram", "slack", "discord", "line", "signal", "wechat", "messenger", "claudefordesktop", "chatgpt"]) { return .chat }
        if any(["xcode", "vscode", "cursor", "zed", "jetbrains", "sublime", "terminal", "iterm", "warp", "ghostty", "nova", "androidstudio", "kitty", "alacritty"]) { return .code }
        if any(["com.apple.tv", "netflix", "vlc", "iina", "quicktime", "infuse", "plex", "primevideo", "disney"]) { return .watch }
        if any(["figma", "sketch", "affinity", "photoshop", "illustrator", "pixelmator", "canva", "framer", "blender"]) { return .design }
        if any(["iwork.pages", "microsoft.word", "notion", "obsidian", "bear", "ulysses", "textedit", "com.apple.notes", "com.apple.mail", "craft"]) { return .write }
        if any(["steam", "epicgames", "minecraft", "roblox", "battle.net", "gamecenter", "openemu"]) { return .game }
        if any(["spotify", "com.apple.music"]) { return .music }
        return nil
    }

    /// Browsers playing something fullscreen are watching too.
    static let browsers = ["safari", "chrome", "firefox", "arc", "brave", "edge", "opera", "vivaldi", "orion"]
}

enum EyeArt {
    /// Everything that changes the picture: what the settings say and what she is doing this frame.
    struct Look: Hashable {
        var shape = "pill"
        var iris: UInt32 = 0x5ED3B1FF
        var pupil: UInt32 = 0x0B1418FF
        var shine = true
        var brows = true
        var moods = true
        var gap = 4
        var reach = 1
        var mood: GlimMood = .idle
        var lx = 0, ly = 0
        var blink = false
        var activity: EyeActivity?
        var frame = 0
    }

    // MARK: Shapes, as rows of cells: o iris, p pupil, w shine, e white of the eye.

    static func glyph(_ shape: String, lx: Int, ly: Int) -> [String] {
        switch shape {
        case "round":
            // A fish's eye: white, a pupil that moves inside it, a spark on the pupil.
            var g = [".eeeee.", "eeeeeee", "eeeeeee", "eeeeeee", "eeeeeee", "eeeeeee", ".eeeee."].map { Array($0) }
            let px = 2 + lx, py = 2 + ly
            for y in py..<(py + 3) { for x in px..<(px + 3) where g.indices.contains(y) && g[y].indices.contains(x) && g[y][x] != "." { g[y][x] = "p" } }
            if g.indices.contains(py), g[py].indices.contains(px), g[py][px] == "p" { g[py][px] = "w" }
            return g.map { String($0) }
        case "cat":
            var g = [".ooo.", "ooooo", "oopoo", "oopoo", "oopoo", "ooooo", ".ooo."].map { Array($0) }
            if lx != 0 {
                for y in 2...4 { g[y][2] = "o"; g[y][2 + lx] = "p" }
            }
            return g.map { String($0) }
        case "dot": return [".o.", "ooo", "ooo", ".o."]
        case "square": return ["oooo", "owoo", "oooo", "oooo"]
        case "heart": return [".o.o.", "ooooo", "owooo", ".ooo.", "..o.."]
        case "star": return ["..o..", ".ooo.", "ooooo", ".ooo.", "o...o"]
        case "ring": return [".ooo.", "o...o", "o...o", "o...o", ".ooo."]
        default: return [".oo.", "owoo", "oooo", "oooo", "oooo", "oooo", ".oo."]   // pill: Glim's own tall eyes
        }
    }

    /// The eye for a mood: arcs for happy, a line asleep, lids for sleepy and focused, drooping for sad.
    static func eye(_ l: Look, right: Bool) -> [String] {
        var g = glyph(l.shape, lx: l.shape == "round" || l.shape == "cat" ? l.lx : 0, ly: l.shape == "round" ? l.ly : 0)
        if !l.shine { g = g.map { $0.replacingOccurrences(of: "w", with: "o") } }
        let w = g[0].count, h = g.count
        func arc(_ up: Bool) -> [String] {
            let top = "." + String(repeating: "o", count: max(1, w - 2)) + "."
            let side = "o" + String(repeating: ".", count: max(1, w - 2)) + "o"
            let rows = up ? [top, side] : [side, top]
            return Array(repeating: String(repeating: ".", count: w), count: h - 2) + rows
        }
        func keep(bottom n: Int) -> [String] {
            g.enumerated().map { i, row in i < h - n ? String(repeating: ".", count: w) : row }
        }
        if l.blink && ![GlimMood.asleep, .happy, .joy, .cheer, .proud, .love].contains(l.mood) {
            return Array(repeating: String(repeating: ".", count: w), count: h - 1) + [String(repeating: "o", count: w)]
        }
        guard l.moods else { return g }
        switch l.mood {
        case .happy, .joy, .cheer, .proud, .drink, .bubbles: return arc(true)
        case .wink: return right ? arc(true) : g
        case .asleep: return Array(repeating: String(repeating: ".", count: w), count: h - 1) + [String(repeating: "o", count: w)]
        case .sleepy, .shy: return keep(bottom: max(2, h * 2 / 5))
        case .focused, .hot: return keep(bottom: max(2, h * 3 / 5))
        case .love: return [".o.o.", "ooooo", "ooooo", ".ooo.", "..o.."].map { $0.replacingOccurrences(of: "o", with: "h") }
        case .dizzy: return ["o...o", ".o.o.", "..o..", ".o.o.", "o...o"]
        case .sad, .worried, .cold:
            // The outer top corner sags.
            var rows = g.map { Array($0) }
            let corner = right ? w - 1 : 0, next = right ? w - 2 : 1
            rows[0][corner] = "."; rows[0][next] = "."; if h > 2 { rows[1][corner] = "." }
            return rows.map { String($0) }
        default: return g
        }
    }

    /// A brow over an eye for the moods that need one: angry-focused slants in, sad slants out, surprised lifts.
    static func brow(_ l: Look, right: Bool, width w: Int) -> (row: String, lift: Int)? {
        guard l.brows, l.moods else { return nil }
        let line = String(repeating: "b", count: max(2, w - 1))
        switch l.mood {
        case .focused: return (right ? "b" + line : line + "b", 0)
        case .sad, .worried, .cold: return (right ? line + "." : "." + line, 0)
        case .surprised, .storm, .curious: return (line, 1)
        default: return nil
        }
    }

    // MARK: Icons beside her (letters are colours, see palette); two frames where they move.

    static func icon(_ a: EyeActivity, frame f: Int) -> [String] {
        switch a {
        case .chat: return [".WWWWW.", "WWWWWWW", f % 2 == 0 ? "WKWKWKW" : "WWWKWWW", "WWWWWWW", ".WWWWW.", ".W.....", "W......"]
        case .code: return ["LLLLLLL", "LGKKKKL", "LKGKKKL", f % 2 == 0 ? "LGKKGGL" : "LGKKKKL", "LKKKKKL", "LLLLLLL"]
        case .watch: return ["LLLLLLL", "LKRKKKL", "LKRRKKL", "LKRRRKL", "LKRRKKL", "LKRKKKL", "LLLLLLL", "..L.L.."]
        case .music: return f % 2 == 0 ? ["..NNNN", "..N..N", "..N..N", "NNN.NN", "NNN.NN", "......"] : ["......", "..NNNN", "..N..N", "..N..N", "NNN.NN", "NNN.NN"]
        case .design: return ["....PP", "...YPP", "..YYY.", ".YYY..", "LYY...", "KL...."]
        case .write: return ["WWWWW.", "WKKKWW", "WWWWWW", "WKKKKW", "WWWWWW", "WKKKWW", "WWWWWW"]
        case .game: return [".MMMMM.", "MMKMMRM", "MKKKMMM", "MMKMMGM", ".MM.MM."]
        case .meeting: return ["LLLLL..", "LKKKLL.", "LKRKLLL", "LKKKLL.", "LLLLL.."]
        case .rain: return ["..LLL..", ".LLLLL.", "LLLLLLL", ".......", f % 2 == 0 ? ".B..B.." : "...B..B", f % 2 == 0 ? "...B..B" : ".B..B.."]
        case .hot: return ["Y..Y..Y", ".YYYYY.", ".YOOOY.", "YYOOOYY", ".YOOOY.", ".YYYYY.", "Y..Y..Y"]
        case .cold: return ["...S...", ".S.S.S.", "..SSS..", "SSSSSSS", "..SSS..", ".S.S.S.", "...S..."]
        case .sleep: return f % 2 == 0 ? ["...LLL", "....L.", "...LLL", "LL....", ".L....", "LL...."] : ["LLL...", ".L....", "LLL...", "....LL", ".....L", "....LL"]
        case .alert: return ["YY", "YY", "YY", "YY", "..", "YY"]
        case .think: return [".SSS.", "S...S", "...S.", "..S..", ".....", "..S.."]
        case .love: return [".P.P.", "PPPPP", "PPPPP", ".PPP.", "..P.."]
        case .coffee: return ["..L.L.", "...L..", "WWWWW.", "WWWWWW", "WWWWW.", "WWWW.."]
        case .cheer: return f % 2 == 0 ? ["..Y..", ".YYY.", "YYYYY", ".YYY.", "Y...Y"] : ["Y...Y", "..Y..", ".YYY.", "..Y..", "Y...Y"]
        }
    }

    static func animated(_ a: EyeActivity) -> Bool { [.chat, .code, .music, .rain, .sleep, .cheer].contains(a) }

    private static let palette: [Character: UInt32] = [
        "W": 0xEEF6F7FF, "K": 0x0B1418FF, "L": 0x8FA3ADFF, "B": 0x6FB8FFFF, "S": 0xBFEFFFFF, "Y": 0xFFD36BFF,
        "O": 0xFF8E4DFF, "R": 0xFF5A6AFF, "P": 0xFF8FB5FF, "G": 0x5ED3B1FF, "M": 0xA99BFFFF,
        "e": 0xEEF6F7FF, "w": 0xFFFFFFFF, "h": 0xFF6F8EFF, "d": 0x6FB8FFFF,
    ]

    // MARK: Drawing

    struct Picture {
        let image: CGImage
        /// Width and height in pixels, and where the middle of the eyes is (from the left, from the top).
        let width: Int, height: Int, eyesX: Double, eyesY: Double
    }

    private static var cache: [Look: Picture] = [:]

    static func picture(_ l: Look) -> Picture {
        if let hit = cache[l] { return hit }
        if cache.count > 1500 { cache.removeAll(keepingCapacity: true) }
        let left = eye(l, right: false), right = eye(l, right: true)
        let ew = max(left.map(\.count).max() ?? 0, right.map(\.count).max() ?? 0)
        let eh = max(left.count, right.count)
        let icon = l.activity.map { self.icon($0, frame: l.frame) }
        let iw = icon.map { ($0.map(\.count).max() ?? 0) + 2 } ?? 0
        let ih = icon?.count ?? 0
        let pad = l.reach + 1, browRoom = 2
        let width = iw + pad + ew + l.gap + ew + pad + (l.mood == .hot && l.moods ? 2 : 0)
        let height = max(eh + browRoom + pad * 2, ih + 2)
        var px = [UInt32](repeating: 0, count: width * height)
        func put(_ x: Int, _ y: Int, _ c: UInt32) {
            guard x >= 0, y >= 0, x < width, y < height else { return }
            px[y * width + x] = c
        }
        let top = browRoom + pad + (height - (eh + browRoom + pad * 2)) / 2
        let shift = l.shape == "round" || l.shape == "cat" ? 0 : l.lx
        let originL = iw + pad + shift, originR = originL + ew + l.gap
        let dy = l.shape == "round" ? 0 : l.ly
        for (g, ox, isRight) in [(left, originL, false), (right, originR, true)] {
            let gy = top + dy + (eh - g.count)
            for (y, row) in g.enumerated() {
                for (x, ch) in row.enumerated() {
                    let c: UInt32? = switch ch {
                    case "o": l.iris
                    case "p": l.pupil
                    case "b": dim(l.iris)
                    default: palette[ch]
                    }
                    if let c { put(ox + x, gy + y, c) }
                }
            }
            if let b = brow(l, right: isRight, width: g[0].count) {
                for (x, ch) in b.row.enumerated() where ch == "b" { put(ox + x, gy - 2 - b.lift, dim(l.iris)) }
            }
        }
        // A bead of sweat when she is hot.
        if l.mood == .hot, l.moods { put(originR + ew + 1, top + dy, palette["d"]!); put(originR + ew + 1, top + dy + 1, palette["d"]!) }
        if let icon {
            let oy = (height - ih) / 2
            for (y, row) in icon.enumerated() {
                for (x, ch) in row.enumerated() {
                    if ch == "N" { put(x, oy + y, l.iris) } else if let c = palette[ch] { put(x, oy + y, c) }
                }
            }
        }
        let image = px.map { $0.bigEndian }.withUnsafeBytes { raw -> CGImage in
            let data = CFDataCreate(nil, raw.bindMemory(to: UInt8.self).baseAddress, raw.count)!
            return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!,
                           bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                           provider: CGDataProvider(data: data)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        }
        let pic = Picture(image: image, width: width, height: height,
                          eyesX: Double(originL) + Double(ew * 2 + l.gap) / 2 - Double(shift), eyesY: Double(top) + Double(eh) / 2)
        cache[l] = pic
        return pic
    }

    /// A darker shade of a colour, for brows.
    private static func dim(_ c: UInt32) -> UInt32 {
        let r = (c >> 24) & 0xFF, g = (c >> 16) & 0xFF, b = (c >> 8) & 0xFF
        return (r * 7 / 10) << 24 | (g * 7 / 10) << 16 | (b * 7 / 10) << 8 | 0xFF
    }

    static func rgba(_ color: Color) -> UInt32 {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? .white
        func byte(_ v: CGFloat) -> UInt32 { UInt32(max(0, min(255, (v * 255).rounded()))) }
        return byte(ns.redComponent) << 24 | byte(ns.greenComponent) << 16 | byte(ns.blueComponent) << 8 | 0xFF
    }

    /// The eyes' colour for the settings and a mood.
    static func colour(_ s: Settings, mood: GlimMood) -> Color {
        switch s.eyeColor {
        case "accent": Accent.now
        case "white": Color(hex: "#F2FAFB")
        case "aqua": Color(hex: "#7FE7FF")
        case "pink": Color(hex: "#FF97C1")
        case "gold": Color(hex: "#FFD36B")
        case "custom": s.eyeHex.isEmpty ? Accent.now : Color(hex: s.eyeHex)
        default: mood.tint ?? Accent.now
        }
    }

    /// The settings and a moment, as a Look.
    static func look(_ s: Settings, mood: GlimMood, look: CGPoint = .zero, blink: Bool = false, activity: EyeActivity? = nil, frame: Int = 0) -> Look {
        var l = Look()
        l.shape = s.eyeShape.isEmpty ? "pill" : s.eyeShape
        l.iris = rgba(colour(s, mood: mood))
        l.pupil = rgba(Color(hex: s.pupilHex.isEmpty ? "#0B1418" : s.pupilHex))
        l.shine = s.eyeShine
        l.brows = s.eyeBrows
        l.moods = s.eyeMoods
        l.gap = Int(s.eyeGap)
        l.reach = Int(s.eyeLook)
        l.mood = mood
        l.lx = Int((look.x * CGFloat(l.reach)).rounded())
        l.ly = Int((look.y * CGFloat(min(l.reach, 1))).rounded())
        l.blink = blink
        l.activity = s.eyeActivity || activity.map({ [.rain, .hot, .cold].contains($0) }) == true ? activity : nil
        if !s.eyeWeather, let a = l.activity, [.rain, .hot, .cold].contains(a) { l.activity = nil }
        l.frame = frame
        return l
    }

    /// The width in points the eyes need in the island (for the no-notch pill to make room).
    static func width(_ s: Settings) -> CGFloat {
        let p = picture(look(s, mood: .idle, activity: s.eyeActivity ? .chat : nil))
        return CGFloat(p.width) * CGFloat(s.eyeCell)
    }
}

/// The eyes on screen: one layer showing the current picture, scaled up with hard pixel edges, with a soft glow.
final class EyePair {
    let layer = CALayer()
    private var shown: EyeArt.Look?

    init() {
        layer.magnificationFilter = .nearest
        layer.contentsGravity = .resize
        layer.shadowOffset = .zero
    }

    /// Shows a look with its middle of the eyes at `centre` (in the parent layer); does nothing if unchanged.
    func show(_ l: EyeArt.Look, cell: CGFloat, glow: Bool, centre: CGPoint) {
        guard l != shown || layer.position != centre else { return }
        shown = l
        let p = EyeArt.picture(l)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = p.image
        layer.bounds = CGRect(x: 0, y: 0, width: CGFloat(p.width) * cell, height: CGFloat(p.height) * cell)
        layer.anchorPoint = CGPoint(x: p.eyesX / Double(p.width), y: 1 - p.eyesY / Double(p.height))
        layer.position = centre
        let c = l.iris
        layer.shadowColor = CGColor(srgbRed: CGFloat((c >> 24) & 0xFF) / 255, green: CGFloat((c >> 16) & 0xFF) / 255, blue: CGFloat((c >> 8) & 0xFF) / 255, alpha: 1)
        layer.shadowRadius = 3 * cell
        layer.shadowOpacity = glow ? 0.7 : 0
        CATransaction.commit()
    }
}

/// The eyes in SwiftUI (settings and the Glim page): the same picture, as an image.
struct EyesPreview: View {
    @ObservedObject var settings = Settings.shared
    var mood: GlimMood = .idle
    var activity: EyeActivity? = nil
    var cell: CGFloat? = nil
    var blink = false

    var body: some View {
        let l = EyeArt.look(settings, mood: mood, activity: activity, frame: 0)
        let p = EyeArt.picture(EyeArt.Look(shape: l.shape, iris: l.iris, pupil: l.pupil, shine: l.shine, brows: l.brows, moods: l.moods,
                                           gap: l.gap, reach: l.reach, mood: mood, lx: 0, ly: 0, blink: blink, activity: l.activity, frame: 0))
        let c = cell ?? CGFloat(settings.eyeCell) * 1.5
        let tint = EyeArt.colour(settings, mood: mood)
        Image(decorative: p.image, scale: 1)
            .interpolation(.none)
            .resizable()
            .frame(width: CGFloat(p.width) * c, height: CGFloat(p.height) * c)
            .shadow(color: settings.eyeGlow ? tint.opacity(0.7) : .clear, radius: 3 * c)
    }
}
