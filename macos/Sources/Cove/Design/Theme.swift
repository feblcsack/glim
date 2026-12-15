// SPDX-License-Identifier: GPL-3.0-or-later
// The island's colour of the moment: the accent picked in Settings, or the colour of the cover that is playing,
// and the glow and gradient it lights the open island with.

import AppKit
import Combine
import SwiftUI

/// The accents to pick from: Cove's sea glass first, then the harbour's other colours.
enum AccentChoice: String, CaseIterable, Identifiable {
    case seaGlass, lagoon, coral, amber, rose, lavender, sky, kelp
    var id: String { rawValue }

    var label: String {
        switch self {
        case .seaGlass: "Sea glass"
        case .lagoon: "Lagoon"
        case .coral: "Coral"
        case .amber: "Lantern"
        case .rose: "Shell"
        case .lavender: "Dusk"
        case .sky: "Sky"
        case .kelp: "Kelp"
        }
    }

    var color: Color {
        switch self {
        case .seaGlass: Tokens.accent
        case .lagoon: Color(hex: "#3FC1D9")
        case .coral: Color(hex: "#FF8A6B")
        case .amber: Color(hex: "#FFC65C")
        case .rose: Color(hex: "#FF8FB8")
        case .lavender: Color(hex: "#A993FF")
        case .sky: Color(hex: "#6FB2FF")
        case .kelp: Color(hex: "#9BD66B")
        }
    }
}

/// How the open island is lit behind its pages.
enum GlowStyle: String, CaseIterable, Identifiable {
    case off, top, corner, aurora
    var id: String { rawValue }
    var label: String {
        switch self {
        case .off: "None"
        case .top: "From the top"
        case .corner: "From a corner"
        case .aurora: "Aurora"
        }
    }
}

final class Theme: ObservableObject {
    static let shared = Theme()

    /// The accent now, as every view draws it.
    @Published private(set) var accent: Color = Tokens.accent
    /// A second colour from the same cover (or the accent's neighbour), for gradients.
    @Published private(set) var second: Color = AccentChoice.lagoon.color

    private var bag = Set<AnyCancellable>()
    private var cover: (Color, Color)?

    private init() {
        Settings.shared.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in
            DispatchQueue.main.async { self?.update() }
        }.store(in: &bag)
        update()
    }

    /// The cover that is playing, or nil: its colours lead when the setting says so.
    func follow(artwork: NSImage?) {
        cover = artwork.flatMap(Theme.colours(of:))
        update()
    }

    private func update() {
        let s = Settings.shared
        let chosen = AccentChoice(rawValue: s.accent) ?? .seaGlass
        var next = (chosen.color, Theme.neighbour(of: chosen))
        if s.accentFollowsMusic, let cover { next = cover }
        if next.0 != accent { accent = next.0 }
        if next.1 != second { second = next.1 }
    }

    private static func neighbour(of choice: AccentChoice) -> Color {
        let all = AccentChoice.allCases
        let i = all.firstIndex(of: choice) ?? 0
        return all[(i + 1) % all.count].color
    }

    /// The cover's liveliest colour and a second one well apart from it, both lifted to read on black.
    static func colours(of image: NSImage) -> (Color, Color)? {
        let side = 24
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let ctx = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = ctx.data else { return nil }
        let px = data.bindMemory(to: UInt8.self, capacity: side * side * 4)
        // Buckets of hue (12) weighted by saturation and brightness, so a small bright patch beats a big grey sky.
        var weight = [Double](repeating: 0, count: 12)
        var sum = [(h: Double, s: Double, b: Double)](repeating: (0, 0, 0), count: 12)
        for i in 0..<(side * side) {
            let r = Double(px[i * 4]) / 255, g = Double(px[i * 4 + 1]) / 255, b = Double(px[i * 4 + 2]) / 255
            let ns = NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
            let h = Double(ns.hueComponent), s = Double(ns.saturationComponent), v = Double(ns.brightnessComponent)
            guard s > 0.2, v > 0.18 else { continue }
            let bucket = min(11, Int(h * 12))
            let w = s * s * v
            weight[bucket] += w
            sum[bucket].h += h * w; sum[bucket].s += s * w; sum[bucket].b += v * w
        }
        let ranked = weight.indices.sorted { weight[$0] > weight[$1] }
        guard let first = ranked.first, weight[first] > 0.6 else { return nil }
        func colour(_ i: Int) -> Color {
            let w = weight[i]
            // Lifted: bright enough on black, not neon.
            return Color(hue: sum[i].h / w, saturation: min(0.72, max(0.42, sum[i].s / w)), brightness: max(0.82, sum[i].b / w))
        }
        let apart = ranked.dropFirst().first { j in
            let d = abs(j - first)
            return weight[j] > 0.25 && min(d, 12 - d) >= 2
        }
        let main = colour(first)
        let other = apart.map(colour) ?? Color(hue: (sum[first].h / weight[first] + 0.12).truncatingRemainder(dividingBy: 1),
                                               saturation: 0.5, brightness: 0.85)
        return (main, other)
    }
}

/// What views draw with: the theme's accent, read where `Tokens.accent` was.
enum Accent {
    static var now: Color { Theme.shared.accent }
    static var second: Color { Theme.shared.second }
}

/// The light behind the open island's pages: a soft wash of the accent, and with Aurora its second colour too.
struct IslandGlow: View {
    @ObservedObject var theme = Theme.shared
    @ObservedObject var settings = Settings.shared

    var body: some View {
        let style = GlowStyle(rawValue: settings.glow) ?? .top
        let strength = settings.glowStrength
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                switch style {
                case .off:
                    Color.clear
                case .top:
                    RadialGradient(colors: [theme.accent.opacity(0.42 * strength), .clear],
                                   center: UnitPoint(x: 0.5, y: -0.25), startRadius: 0, endRadius: max(w, h) * 0.62)
                        .scaleEffect(x: 1.6, y: 1, anchor: .top)
                case .corner:
                    RadialGradient(colors: [theme.accent.opacity(0.5 * strength), .clear],
                                   center: UnitPoint(x: 0.04, y: 0), startRadius: 0, endRadius: max(w, h) * 0.7)
                case .aurora:
                    if Rendering.snapshot {
                        ZStack {
                            RadialGradient(colors: [theme.accent.opacity(0.45 * strength), .clear], center: UnitPoint(x: 0.25, y: -0.1), startRadius: 0, endRadius: w * 0.55)
                            RadialGradient(colors: [theme.second.opacity(0.38 * strength), .clear], center: UnitPoint(x: 0.78, y: 0.05), startRadius: 0, endRadius: w * 0.5)
                        }
                    } else {
                        Aurora(first: theme.accent.opacity(0.45 * strength), second: theme.second.opacity(0.38 * strength), moving: !settings.calm)
                    }
                }
            }
            .frame(width: w, height: h)
        }
        .allowsHitTesting(false)
        .animation(.easeInOut(duration: 0.8), value: theme.accent)
    }
}


/// The aurora: two soft lights drifting across the top of the open island. The drift is a Core Animation
/// animation, played by the window server, so Cove itself does no work for it frame by frame.
struct Aurora: NSViewRepresentable {
    var first: Color
    var second: Color
    var moving: Bool

    func makeNSView(context: Context) -> AuroraView { AuroraView() }

    func updateNSView(_ v: AuroraView, context: Context) {
        v.set(first: NSColor(first), second: NSColor(second), moving: moving)
    }

    final class AuroraView: NSView {
        private let a = CAGradientLayer(), b = CAGradientLayer()
        private var moving: Bool?

        override init(frame: NSRect) {
            super.init(frame: frame)
            wantsLayer = true
            for g in [a, b] {
                g.type = .radial
                g.startPoint = CGPoint(x: 0.5, y: 0.5)
                g.endPoint = CGPoint(x: 1, y: 1)
                layer?.addSublayer(g)
            }
        }

        required init?(coder: NSCoder) { fatalError() }

        func set(first: NSColor, second: NSColor, moving: Bool) {
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.8)
            a.colors = [first.cgColor, first.withAlphaComponent(0).cgColor]
            b.colors = [second.cgColor, second.withAlphaComponent(0).cgColor]
            CATransaction.commit()
            if moving != self.moving { self.moving = moving; drift() }
        }

        override func layout() {
            super.layout()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let w = bounds.width, h = bounds.height
            a.bounds = CGRect(x: 0, y: 0, width: w * 1.1, height: w * 1.1)
            b.bounds = CGRect(x: 0, y: 0, width: w, height: w)
            a.position = CGPoint(x: w * 0.25, y: h + h * 0.1)
            b.position = CGPoint(x: w * 0.78, y: h - h * 0.05)
            CATransaction.commit()
            drift()
        }

        private func drift() {
            a.removeAllAnimations(); b.removeAllAnimations()
            guard moving == true, bounds.width > 0 else { return }
            let w = bounds.width
            for (layer, by, time) in [(a, w * 0.15, 9.0), (b, -w * 0.12, 7.0)] {
                let anim = CABasicAnimation(keyPath: "position.x")
                anim.byValue = by
                anim.duration = time
                anim.autoreverses = true
                anim.repeatCount = .infinity
                anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                layer.add(anim, forKey: "drift")
            }
        }
    }
}
