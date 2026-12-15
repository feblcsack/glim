// SPDX-License-Identifier: GPL-3.0-or-later
// Glim, Cove's sea glass jellyfish: 24×24 pixels, drawn here cell by cell so every face, pose and little effect
// stays on one grid. The bell is dithered like the tide line and lit from the top left; the tentacles drift; a soft
// glow of her colour sits behind her. What she feels comes from IslandModel.glimMood, what she does on her own
// from her moments.

import AppKit
import SwiftUI

// MARK: Moods

enum GlimMood: String, CaseIterable, Identifiable {
    case idle, happy, joy, love, wink, sleepy, asleep, focused, dance, surprised, curious, sad, worried, hot, cold,
         rainy, storm, sunny, proud, drink, bubbles, dizzy, shy, cheer
    var id: String { rawValue }

    var label: String {
        switch self {
        case .idle: "Floating"
        case .happy: "Happy"
        case .joy: "Over the moon"
        case .love: "In love"
        case .wink: "Wink"
        case .sleepy: "Sleepy"
        case .asleep: "Asleep"
        case .focused: "Focused"
        case .dance: "Dancing"
        case .surprised: "Surprised"
        case .curious: "Curious"
        case .sad: "Sad"
        case .worried: "Worried"
        case .hot: "Too hot"
        case .cold: "Chilly"
        case .rainy: "Rainy day"
        case .storm: "Thunderstorm"
        case .sunny: "Strong sun"
        case .proud: "Proud of you"
        case .drink: "Sip of water"
        case .bubbles: "Blowing bubbles"
        case .dizzy: "Dizzy"
        case .shy: "Shy"
        case .cheer: "Cheering"
        }
    }

    /// Her colour for the mood; nil keeps the accent.
    var tint: Color? {
        switch self {
        case .joy, .cheer, .proud, .sunny: Color(hex: "#FFD36B")
        case .love, .shy: Color(hex: "#FF97C1")
        case .sad, .rainy: Color(hex: "#86B8F2")
        case .sleepy, .asleep: Color(hex: "#A99BFF")
        case .hot: Color(hex: "#FF8E6E")
        case .cold: Color(hex: "#A9E8FF")
        case .storm: Color(hex: "#9C9EF0")
        default: nil
        }
    }
}

// MARK: The view

struct GlimView: View {
    var mood: GlimMood = .idle
    /// Pixels on screen per sprite cell.
    var scale: CGFloat = 1
    /// Where she looks: -1...1 each way.
    var look: CGPoint = .zero
    /// Still: no breathing, no blinking (settings previews, Calm).
    var still = false
    var glow = true
    /// Frames a second. Eight reads as a sprite and costs next to nothing, since each frame is drawn once and kept.
    var fps: Double = 8
    /// Mirrored, for swimming the other way.
    var flipped = false

    var body: some View {
        let size = CGFloat(GlimArt.side) * scale
        let tint = GlimLook.tint(mood)
        ZStack {
            if glow {
                // Her glow: a soft gradient, not a blur, so it costs nothing per frame.
                Ellipse()
                    .fill(RadialGradient(colors: [tint.opacity(mood == .asleep ? 0.22 : 0.4), tint.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: 11 * scale))
                    .frame(width: 24 * scale, height: 20 * scale)
                    .offset(y: -1 * scale)
            }
            if still || Rendering.snapshot {
                sprite(t: 1.3, tint: tint)
            } else {
                // Frames change in a layer of its own, so SwiftUI never lays the page out again for her.
                GlimLayer(mood: mood, look: look, tint: tint, fps: fps)
                    .scaleEffect(x: flipped ? -1 : 1, y: 1)
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel("Glim, \(mood.label.lowercased())")
    }

    private func sprite(t: Double, tint: Color) -> some View {
        Image(decorative: GlimSprites.image(mood: mood, t: t, look: look, tint: tint), scale: 1)
            .interpolation(.none)
            .resizable()
            .scaleEffect(x: flipped ? -1 : 1, y: 1)
    }
}

/// Every frame of Glim drawn once into a 24×24 bitmap and kept: after the first loop, showing her is a lookup.
/// Time is folded into a 12 second loop of eighth-second frames, the look into whole cells.
enum GlimSprites {
    private struct Key: Hashable {
        let mood: GlimMood, frame: Int, lx: Int, ly: Int, tint: UInt32, style: String, hat: String
    }
    private static var cache: [Key: CGImage] = [:]
    private static var colours: [Color: UInt32] = [:]

    static func image(mood: GlimMood, t: Double, look: CGPoint, tint: Color) -> CGImage {
        let frame = Int((t * 8).rounded(.down)) % 96
        let lx = max(-1, min(1, Int(look.x.rounded()))), ly = max(-1, min(1, Int(look.y.rounded())))
        let key = Key(mood: mood, frame: frame, lx: lx, ly: ly, tint: rgba(tint), style: GlimLook.style, hat: GlimLook.hat)
        if let hit = cache[key] { return hit }
        if cache.count > 2400 { cache.removeAll(keepingCapacity: true) }
        let side = GlimArt.side
        var pixels = [UInt32](repeating: 0, count: side * side)
        for c in GlimArt.cells(mood: mood, t: 1000 + Double(frame) / 8, look: CGPoint(x: lx, y: ly), tint: tint) {
            guard c.x >= 0, c.y >= 0, c.x < side, c.y < side else { continue }
            let i = c.y * side + c.x
            pixels[i] = over(rgba(c.color), pixels[i])
        }
        let image = pixels.withUnsafeMutableBytes { buffer -> CGImage in
            let ctx = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)!
            return ctx.makeImage()!
        }
        cache[key] = image
        return image
    }

    /// A colour as premultiplied RGBA bytes (R in the high byte).
    private static func rgba(_ color: Color) -> UInt32 {
        if let known = colours[color] { return known }
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? .clear
        let a = ns.alphaComponent
        func byte(_ v: CGFloat) -> UInt32 { UInt32(max(0, min(255, (v * 255).rounded()))) }
        let value = byte(ns.redComponent * a) << 24 | byte(ns.greenComponent * a) << 16 | byte(ns.blueComponent * a) << 8 | byte(a)
        if colours.count > 512 { colours.removeAll() }
        colours[color] = value
        return value
    }

    /// Source over destination, both premultiplied, stored big-endian RGBA.
    private static func over(_ src: UInt32, _ dst: UInt32) -> UInt32 {
        let sa = src & 0xFF
        if sa == 255 || dst == 0 { return src.bigEndian }
        let d = UInt32(bigEndian: dst)
        func ch(_ shift: UInt32) -> UInt32 {
            let s = (src >> shift) & 0xFF, dd = (d >> shift) & 0xFF
            return min(255, s + dd * (255 - sa) / 255)
        }
        return (ch(24) << 24 | ch(16) << 16 | ch(8) << 8 | ch(0)).bigEndian
    }
}

/// Glim's frames in a Core Animation layer, moved on by a timer of the view's own that stops when the view
/// leaves its window or the window is hidden.
struct GlimLayer: NSViewRepresentable {
    var mood: GlimMood
    var look: CGPoint
    var tint: Color
    var fps: Double

    func makeNSView(context: Context) -> GlimLayerView { GlimLayerView() }

    func updateNSView(_ v: GlimLayerView, context: Context) {
        v.mood = mood; v.look = look; v.tint = tint
        if v.fps != fps { v.fps = fps; v.restart() }
        v.draw()
    }

    final class GlimLayerView: NSView {
        var mood: GlimMood = .idle
        var look: CGPoint = .zero
        var tint: Color = .white
        var fps = 8.0
        private var timer: Timer?
        private var shown: CGImage?

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            layer?.magnificationFilter = .nearest
            layer?.contentsGravity = .resize
        }

        required init?(coder: NSCoder) { fatalError() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            if let window {
                NotificationCenter.default.addObserver(self, selector: #selector(occlusion), name: NSWindow.didChangeOcclusionStateNotification, object: window)
            }
            restart()
        }

        @objc private func occlusion() { restart() }

        func restart() {
            timer?.invalidate()
            timer = nil
            guard let window, window.occlusionState.contains(.visible) else { return }
            let t = Timer(timeInterval: 1 / fps, repeats: true) { [weak self] _ in self?.draw() }
            t.tolerance = 0.03
            RunLoop.main.add(t, forMode: .common)
            timer = t
            draw()
        }

        func draw() {
            let image = GlimSprites.image(mood: mood, t: Date().timeIntervalSinceReferenceDate, look: look, tint: tint)
            guard image !== shown else { return }
            shown = image
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer?.contents = image
            CATransaction.commit()
        }

        deinit { timer?.invalidate(); NotificationCenter.default.removeObserver(self) }
    }
}

// MARK: The art

enum GlimArt {
    static let side = 24
    /// The bell's centre and size, in cells.
    static let cx = 11.5, cy = 10.5, rx = 9.6, ry = 8.8

    /// The cells of the bell: a dome with a scalloped hem.
    static let bell: [[Bool]] = {
        var grid = Array(repeating: Array(repeating: false, count: side), count: side)
        for y in 0..<side {
            for x in 0..<side {
                let dx = (Double(x) + 0.5 - cx) / rx, dy = (Double(y) + 0.5 - cy) / ry
                var inside = dx * dx + dy * dy <= 1 && y <= 12
                // The hem: scallops below row 12.
                if y == 13 || y == 14, abs(Double(x) + 0.5 - cx) < rx - 0.8 {
                    let scallop = (x + 1) % 4
                    inside = y == 13 ? scallop != 0 : (scallop == 1 || scallop == 2)
                }
                grid[y][x] = inside
            }
        }
        return grid
    }()

    static let bayer: [Double] = Tokens.Tide.bayer.map { (Double($0) + 0.5) / 16 }

    struct Palette {
        let outline, shade, base, light, shine, tentacle, frill, eye, cheek: Color
        init(_ tint: Color) {
            let c = tint.rgb
            func mix(_ to: (Double, Double, Double), _ k: Double) -> Color {
                Color(red: c.r + (to.0 - c.r) * k, green: c.g + (to.1 - c.g) * k, blue: c.b + (to.2 - c.b) * k)
            }
            outline = mix((0.02, 0.08, 0.12), 0.62)
            shade = mix((0.04, 0.16, 0.24), 0.32)
            base = tint
            light = mix((1, 1, 1), 0.42)
            shine = Color(red: 0.97, green: 1, blue: 0.99)
            tentacle = mix((0.04, 0.16, 0.24), 0.18).opacity(0.92)
            frill = mix((1, 1, 1), 0.25).opacity(0.85)
            eye = Color(red: 0.05, green: 0.10, blue: 0.13)
            cheek = Color(hex: "#FF8FA3")
        }
    }

    static func draw(_ ctx: inout GraphicsContext, mood: GlimMood, t: Double, scale s: CGFloat, look: CGPoint, tint: Color, glow: Bool) {
        let motion = Motion(mood: mood, t: t)
        // The glow behind her.
        if glow {
            var g = ctx
            g.addFilter(.blur(radius: 4 * s))
            let r = CGRect(x: 2 * s, y: (3 + motion.dy) * s, width: 20 * s, height: 16 * s)
            g.fill(Path(ellipseIn: r), with: .color(tint.opacity(mood == .asleep ? 0.18 : 0.34)))
        }
        for c in cells(mood: mood, t: t, look: look, tint: tint) {
            ctx.fill(Path(CGRect(x: CGFloat(c.x) * s, y: CGFloat(c.y) * s, width: s, height: s)), with: .color(c.color))
        }
    }

    /// Every lit cell of one frame, in sprite coordinates, already moved for the mood: what draw() paints and what
    /// `Cove --export-glim` writes for the website.
    static func cells(mood: GlimMood, t: Double, look: CGPoint, tint: Color) -> [(x: Int, y: Int, color: Color)] {
        let p = Palette(tint)
        let style = GlimLook.style, hat = GlimLook.hat
        let motion = Motion(mood: mood, t: t)
        let mx = Int(motion.dx), my = Int(motion.dy)
        var out: [(x: Int, y: Int, color: Color)] = []
        func cell(_ x: Int, _ y: Int, _ c: Color) { out.append((x + mx, y + my, c)) }

        // Tentacles first, behind the bell's hem.
        let wave = t * (mood == .dance ? 5.5 : mood == .asleep ? 1.2 : 2.6)
        let strands: [(x: Int, length: Int, frill: Bool)] = [(5, 6, false), (8, 8, false), (11, 6, true), (12, 6, true), (15, 8, false), (18, 6, false)]
        for (i, strand) in strands.enumerated() {
            for k in 0..<strand.length {
                let y = 14 + k
                guard y < side else { break }
                let sway = sin(wave + Double(k) * 0.75 + Double(i) * 1.4) * Double(k) / 5
                cell(strand.x + Int(sway.rounded()), y, strand.frill ? p.frill : p.tentacle)
            }
        }

        // The bell, dithered from light (top left) to shade (bottom right).
        for y in 0..<side {
            for x in 0..<side where bell[y][x] {
                let edge = [(0, -1), (0, 1), (-1, 0), (1, 0)].contains { dx, dy in
                    let nx = x + dx, ny = y + dy
                    return nx < 0 || ny < 0 || nx >= side || ny >= side || !bell[ny][nx]
                }
                if edge { cell(x, y, style == "glass" ? p.light.opacity(0.9) : p.outline); continue }
                if style == "glass" { cell(x, y, (y < 8 ? p.light : p.base).opacity(y < 8 ? 0.35 : 0.5)); continue }
                if style == "flat" { cell(x, y, Double(y) > cy + 4 ? p.shade : p.base); continue }
                let nx = (Double(x) + 0.5 - cx) / rx, ny = (Double(y) + 0.5 - cy) / ry
                let lit = 0.55 - 0.38 * nx - 0.5 * ny
                let threshold = bayer[(y % 4) * 4 + x % 4]
                let colour: Color
                if lit > 0.95 + 0.25 * (threshold - 0.5) { colour = p.light }
                else if lit < 0.28 + 0.25 * (threshold - 0.5) { colour = p.shade }
                else { colour = p.base }
                cell(x, y, colour)
            }
        }
        // The shine on the dome.
        for (x, y) in [(6, 4), (7, 4), (5, 5), (6, 5), (9, 3)] { cell(x, y, p.shine) }

        // The face.
        for (dx, dy, kind) in Face(mood: mood, t: t, look: look).cells {
            let colour: Color = switch kind {
            case "w": p.shine
            case "k": p.cheek
            case "r": Color(hex: "#E0485E")
            case "y": Color(hex: "#FFD36B")
            case "g": Color(hex: "#1A2228")
            case "p": Color(hex: "#FF7A93")
            default: p.eye
            }
            cell(dx, dy, colour)
        }

        // What she wears, on the top of her bell, moving with her.
        if let wear = GlimLook.hats[hat] {
            for (y, row) in wear.rows.enumerated() {
                for (x, ch) in row.enumerated() where ch != "." {
                    let colour: Color = switch ch {
                    case "y": Color(hex: "#FFD36B")
                    case "o": Color(hex: "#E09A2C")
                    case "r": Color(hex: "#E0485E")
                    case "p": Color(hex: "#FF8FB5")
                    case "P": Color(hex: "#D9577F")
                    case "g": Color(hex: "#1A2228")
                    case "G": Color(hex: "#3A4A54")
                    case "t": Color(hex: "#6FCF7F")
                    case "T": Color(hex: "#3F9A55")
                    case "b": Color(hex: "#5B8CFF")
                    case "B": Color(hex: "#3557C4")
                    case "w": Color(hex: "#F4F8FA")
                    case "n": Accent.now
                    default: p.light
                    }
                    cell(wear.x + x, wear.y + y, colour)
                }
            }
        }

        // What happens around her: stays put unless it is held (the umbrella, the cup).
        for (x, y, c) in Effects.cells(mood: mood, t: t) {
            let colour: Color = switch c {
            case "z": p.light
            case "n": Accent.now
            case "h": Color(hex: "#FF6F8E")
            case "s": Color(hex: "#FFE38A")
            case "b": Color(hex: "#BFF3FF").opacity(0.85)
            case "d": Color(hex: "#7CC4FF")
            case "c": Color(hex: "#D7E3EA")
            case "u": Color(hex: "#FF8E6E")
            case "U": Color(hex: "#FFD36B")
            case "!": Color(hex: "#FFD36B")
            case "?": Color(hex: "#BFF3FF")
            case "m": Color(hex: "#E6EEF2")
            case "q": Color(hex: "#8BD3FF")
            case "t": Tokens.good
            default: p.light
            }
            out.append((x, y + (motion.fxFollow ? my : 0), colour))
        }
        return out
    }

    /// How her whole body moves for a mood: breathing, hops, sways and shivers, in whole cells like a real sprite.
    struct Motion {
        var dx: CGFloat = 0, dy: CGFloat = 0
        var fxFollow = false
        init(mood: GlimMood, t: Double) {
            let breathe = sin(t * 1.7)
            dy = breathe > 0.4 ? -1 : 0
            switch mood {
            case .joy, .cheer:
                let hop = abs(sin(t * 4.2))
                dy = hop > 0.7 ? -3 : hop > 0.35 ? -1 : 0
            case .dance:
                dx = sin(t * 3.2) > 0 ? 1 : -1
                dy = abs(sin(t * 6.4)) > 0.6 ? -1 : 0
            case .cold, .storm:
                dx = Int(t * 18) % 2 == 0 ? 0 : 1
            case .asleep:
                dy = sin(t * 0.9) > 0 ? 1 : 0
            case .surprised:
                dy = -1
            case .sad:
                dy = 1
            case .dizzy:
                dx = CGFloat((sin(t * 3) * 1.4).rounded())
            default: break
            }
            fxFollow = mood == .rainy || mood == .sunny || mood == .drink
        }
    }

    /// Eyes, brows, cheeks and mouth: (x, y, colour key) cells.
    struct Face {
        var cells: [(Int, Int, Character)] = []

        init(mood: GlimMood, t: Double, look: CGPoint) {
            // A blink every few seconds, a little uneven.
            let cycle = (t + 0.37 * sin(t * 0.21)).truncatingRemainder(dividingBy: 4.1)
            let blinking = cycle < 0.14 && ![.asleep, .happy, .joy, .love, .dizzy].contains(mood)
            let lx = Int(look.x.rounded()), ly = Int(look.y.rounded())
            let left = (x: 7 + lx, y: 8 + ly), right = (x: 14 + lx, y: 8 + ly)

            func put(_ origin: (x: Int, y: Int), _ rows: [String]) {
                for (dy, row) in rows.enumerated() {
                    for (dx, ch) in row.enumerated() where ch != "." { cells.append((origin.x + dx, origin.y + dy, ch)) }
                }
            }
            let open = ["we", "ee", "ee"], blink = ["..", "..", "ee"], happy = ["...", ".e.", "e.e"]
            let eyes: (l: [String], r: [String])
            switch mood {
            case _ where blinking: eyes = (blink, blink)
            case .happy, .proud, .drink: eyes = (happy, happy)
            case .joy, .cheer: eyes = (["e..", ".e.", "e.."], ["..e", ".e.", "..e"])
            case .love: eyes = (["r.r", "rrr", ".r."], ["r.r", "rrr", ".r."])
            case .wink: eyes = (open, ["...", "...", "eee"])
            case .sleepy: eyes = (["..", "ee", "ee"], ["..", "ee", "ee"])
            case .asleep: eyes = (["...", "...", "eee"], ["...", "...", "eee"])
            case .focused: eyes = (["ee", "we", "ee"], ["ee", "ew", "ee"])
            case .surprised, .storm: eyes = (["wee", "eee", "eee"], ["wee", "eee", "eee"])
            case .curious: eyes = (open, ["wee", "eee", "eee"])
            case .sad, .worried, .cold: eyes = (["..", "we", "ee"], ["..", "we", "ee"])
            case .hot: eyes = (["...", "eee", "..."], ["...", "eee", "..."])
            case .sunny: eyes = (["ggg", "ggg", "..."], ["ggg", "ggg", "..."])
            case .dizzy: eyes = (["e.e", ".e.", "e.e"], ["e.e", ".e.", "e.e"])
            case .shy: eyes = (["..", "..", "ee"], ["..", "..", "ee"])
            default: eyes = (open, open)
            }
            put(left, eyes.l)
            put(right, eyes.r)

            // Brows for the moods that need them.
            switch mood {
            case .focused: put((left.x - 1, left.y - 2), ["ee."]); put((right.x, right.y - 2), [".ee"])
            case .worried, .sad: put((left.x, left.y - 2), [".e"]); put((right.x, right.y - 2), ["e."])
            case .curious: put((right.x, right.y - 2), ["ee."])
            case .sunny: put((left.x + 3, left.y), ["gggg"])
            default: break
            }

            // Cheeks.
            if [.happy, .joy, .love, .shy, .proud, .cheer, .hot, .wink].contains(mood) {
                put((5, 11), ["k"]); put((18, 11), ["k"])
                if mood == .shy || mood == .hot { put((4, 11), ["k"]); put((19, 11), ["k"]) }
            }

            // The mouth, centred under the eyes.
            let mouth: [String]
            switch mood {
            case .happy, .love, .wink, .proud: mouth = ["e..e", ".ee."]
            case .joy, .cheer: mouth = ["eeee", "eppe", ".ee."]
            case .dance: mouth = Int(t * 3) % 2 == 0 ? [".ee.", "e..e", ".ee."] : ["e..e", ".ee."]
            case .surprised, .storm: mouth = [".ee.", "e..e", ".ee."]
            case .curious, .bubbles: mouth = [".e.", "e.e", ".e."]
            case .sad: mouth = [".ee.", "e..e"]
            case .worried, .cold: mouth = ["e.e.", ".e.e"]
            case .hot: mouth = ["eeee", ".pp."]
            case .sleepy, .asleep, .focused: mouth = [".ee."]
            case .drink: mouth = [".e."]
            case .dizzy: mouth = ["e.e.e", ".e.e."]
            case .shy: mouth = [".ee."]
            default: mouth = ["e..e", ".ee."]
            }
            let width = mouth.first?.count ?? 0
            put((12 - width / 2, 11), mouth)
        }
    }

    /// What floats around her, in sprite cells (some outside the bell): z's, notes, hearts, rain, an umbrella…
    enum Effects {
        static func cells(mood: GlimMood, t: Double) -> [(Int, Int, Character)] {
            var out: [(Int, Int, Character)] = []
            func put(_ x: Int, _ y: Int, _ rows: [String]) {
                for (dy, row) in rows.enumerated() {
                    for (dx, ch) in row.enumerated() where ch != "." {
                        let cx = x + dx, cy = y + dy
                        if cx >= 0, cy >= 0, cx < side, cy < side { out.append((cx, cy, ch)) }
                    }
                }
            }
            let rise = Int((t * 3).truncatingRemainder(dividingBy: 6))
            switch mood {
            case .asleep, .sleepy:
                if mood == .asleep || Int(t) % 3 == 0 {
                    put(19, 4 - rise / 2, ["zzz", ".z.", "zzz"])
                }
            case .dance:
                let up = Int((t * 2).truncatingRemainder(dividingBy: 4))
                put(0, 6 - up, [".nn", ".n.", "nn."])
                put(21, 9 - (up + 2) % 4, ["nn", "n.", "n."])
            case .love:
                put(19, 3 - rise / 2, ["h.h", "hhh", ".h."])
            case .joy, .cheer, .proud:
                let on = Int(t * 4) % 2 == 0
                put(on ? 1 : 2, on ? 2 : 4, [".s.", "sss", ".s."])
                put(on ? 20 : 19, on ? 5 : 2, [".s.", "sss", ".s."])
                if mood == .proud { put(19, 14, ["..t", ".t.", "t.."]) }
            case .surprised:
                put(21, 1, ["!", "!", "!", ".", "!"])
            case .curious:
                put(20, 0, ["??.", "..?", ".?.", "...", ".?."])
            case .worried, .hot:
                put(19, 6 + rise / 3, [".d", "dd", "dd"])
            case .rainy:
                // An umbrella held out to her side by a tentacle, and the rain running off it.
                put(16, 4, ["..uuuu..", ".uuUuUu.", "uuuuuuuu", "....m...", "....m...", "....m...", "....m...", "...mm..."])
                for i in 0..<3 {
                    let y = (Int(t * 8) + i * 3) % 6
                    put(15 + i * 4, 8 + y, ["d"])
                }
            case .storm:
                put(15, 0, [".mmm.mm.", "mmmmmmmm", ".mmmmmm."])
                if Int(t * 2) % 3 == 0 { put(18, 3, ["UU", ".U", "U."]) }
                put(16, 4 + Int(t * 9) % 5, ["d"]); put(22, 4 + Int(t * 7) % 5, ["d"])
            case .cold:
                put(0, 2, [".q.", "qqq", ".q."]); put(21, 0, [".q.", "qqq", ".q."])
            case .sunny:
                let on = Int(t * 2) % 2 == 0
                put(19, 0, on ? ["s.s", ".s.", "s.s"] : [".s.", "sss", ".s."])
            case .drink:
                put(17, 9, ["ccc", "c.c", "ccc", "cc."])
            case .bubbles:
                let a = Int((t * 2.5).truncatingRemainder(dividingBy: 8))
                put(14, 9 - a, [".b.", "b.b", ".b."])
                put(18, 6 - a / 2, ["b"])
            case .dizzy:
                let a = Int(t * 6) % 4
                let ring = [(3, 1), (11, 0), (20, 1), (11, 2)]
                put(ring[a].0, ring[a].1, [".s.", "sss", ".s."])
            default:
                break
            }
            return out
        }
    }
}

// MARK: Her moments

/// Something she does on her own now and then, picked from the clock so every view agrees: how often comes
/// from Energy (Chill, Usual, Playful).
enum GlimMoments {
    static let all: [GlimMood] = [.wink, .bubbles, .happy, .dizzy, .curious, .shy, .dance, .sleepy, .cheer]

    static func now(energy: String, t: Double = Date().timeIntervalSinceReferenceDate) -> GlimMood? {
        let every: Double = energy == "chill" ? 120 : energy == "playful" ? 22 : 55
        let slot = floor(t / every)
        guard t - slot * every < 3.2 else { return nil }
        var h = UInt64(slot) &* 0x9E3779B97F4A7C15
        h ^= h >> 29
        return all[Int(h % UInt64(all.count))]
    }
}

// MARK: Her voice

/// Little chirps, made here (no sound files): a rising blip for happy things, a falling one for sad, two for alerts.
enum GlimVoice {
    static func chirp(_ kind: String) {
        Sounds.play(Sound(rawValue: kind) ?? .tap)
    }
}


/// How Glim looks, from the settings: her colour, her style and what she wears.
enum GlimLook {
    /// Her body's colour: her mood's, the accent, or one of the user's own.
    static func tint(_ mood: GlimMood) -> Color {
        let c = Settings.shared.glimColor
        switch c {
        case "accent": return Accent.now
        case "mood", "": return mood.tint ?? Accent.now
        default: return c.hasPrefix("#") ? Color(hex: c) : (mood.tint ?? Accent.now)
        }
    }

    /// classic (dithered sea glass), flat (8-bit, two tones) or glass (see-through). The website's export is classic.
    static var style: String { exporting ? "classic" : Settings.shared.glimStyle }
    static var hat: String { exporting ? "none" : Settings.shared.glimHat }
    static var exporting = false

    struct Wear { let x: Int, y: Int, rows: [String] }

    /// Little 8-bit things to wear, drawn over the top of the bell (which starts on row 2).
    static let hats: [String: Wear] = [
        "bow": Wear(x: 14, y: 0, rows: ["PP.PP", "PpPpP", "PP.PP"]),
        "crown": Wear(x: 9, y: 0, rows: ["y.y.y", "yyyyy", "yryoy"]),
        "headphones": Wear(x: 3, y: 0, rows: [
            "....GGGGGGGGGG....", "..GG..........GG..", ".G..............G.", ".G..............G.", "G................G",
            "G................G", "nG..............Gn", "nG..............Gn", "nG..............Gn", "GG..............GG"]),
        "leaf": Wear(x: 11, y: 0, rows: [".TTt", "Ttt.", "T..."]),
        "cap": Wear(x: 6, y: 0, rows: ["...BBBBBB...", "..BbbbbbbB..", ".BbbbwbbbbB.", "BBBBBBBBBBBBBB"]),
        "flower": Wear(x: 15, y: 0, rows: [".p.", "pyp", ".p."]),
        "halo": Wear(x: 7, y: 0, rows: ["..yyyyyy..", ".y......y.", "..yyyyyy.."]),
    ]
    static let names: [(String, String)] = [("none", "Nothing"), ("bow", "Bow"), ("crown", "Crown"), ("headphones", "Headphones"),
                                            ("leaf", "Sprout"), ("cap", "Cap"), ("flower", "Flower"), ("halo", "Halo")]
}
