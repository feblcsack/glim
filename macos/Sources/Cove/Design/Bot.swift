// SPDX-License-Identifier: GPL-3.0-or-later
// The assistant's face on macOS, drawn as gnome-extension/src/bot.js draws it on Linux and Windows: a soft lit body
// in one of 25 shapes (bot.json, written by design/export-bot.sh), two eyes on a head that turns a little, blinks,
// and an expression for what the assistant is doing. Shapes and expressions after bloub (MIT, Jérémy Perret); the
// object shapes after open-bot-avatar (MIT, Dominik Scholz).

import SwiftUI

struct BotShape: Identifiable {
    let id: String
    let label: String
    let eyes: (x: Double, y: Double, size: Double)
    let outline: [CGPoint]
    /// An object's own colours: its face's, then each part's closed paths (in body radii).
    let natural: (face: Color, parts: [(color: Color, paths: [[CGPoint]])])?
}

struct BotColor: Identifiable {
    let id: String
    let label: String
    let body: Color
}

enum BotCatalog {
    static let natural = "natural"
    static let (shapes, colors): ([BotShape], [BotColor]) = load()

    static func shape(_ id: String) -> BotShape? { shapes.first { $0.id == id } ?? shapes.first }
    static func color(_ id: String) -> BotColor? { colors.first { $0.id == id } }

    private static func load() -> ([BotShape], [BotColor]) {
        guard let url = Resources.url("bot.json"), let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return ([], []) }
        let points = { (flat: [Double]) -> [CGPoint] in
            stride(from: 0, to: flat.count - 1, by: 2).map { CGPoint(x: flat[$0], y: flat[$0 + 1]) }
        }
        let shapes = (json["shapes"] as? [[String: Any]] ?? []).compactMap { s -> BotShape? in
            guard let id = s["id"] as? String, let outline = s["outline"] as? [Double] else { return nil }
            let e = s["eyes"] as? [String: Double] ?? [:]
            var natural: (Color, [(Color, [[CGPoint]])])?
            if let n = s["natural"] as? [String: Any], let face = n["face"] as? String {
                let parts = (n["parts"] as? [[String: Any]] ?? []).map { part in
                    (Color(hex: part["color"] as? String ?? "#ffffff"), (part["paths"] as? [[Double]] ?? []).map(points))
                }
                natural = (Color(hex: face), parts)
            }
            return BotShape(id: id, label: s["label"] as? String ?? id, eyes: (e["x"] ?? 0, e["y"] ?? 0, e["size"] ?? 1),
                            outline: points(outline), natural: natural.map { (face: $0.0, parts: $0.1.map { (color: $0.0, paths: $0.1) }) })
        }
        let colors = (json["colors"] as? [[String: Any]] ?? []).compactMap { c -> BotColor? in
            guard let id = c["id"] as? String, let body = c["body"] as? String else { return nil }
            return BotColor(id: id, label: c["label"] as? String ?? id, body: Color(hex: body))
        }
        return (shapes, colors)
    }
}

/// What the face shows; as bot.js's EXPRESSIONS.
enum BotExpression: String, CaseIterable {
    case attentive, surprised, curious, happy, joy, focused, confused, sad, sleepy

    struct Eye { var w, h, tilt, open, curve: Double }
    struct Pose { var yaw, pitch, roll, split: Double; var eyes: [Eye] }

    var pose: Pose {
        func pair(_ w: Double, _ h: Double, _ tilt: Double = 0, _ open: Double = 1, _ curve: Double = 0) -> [Eye] {
            [Eye(w: w, h: h, tilt: tilt, open: open, curve: curve), Eye(w: w, h: h, tilt: -tilt, open: open, curve: curve)]
        }
        switch self {
        case .attentive: return Pose(yaw: 3, pitch: 4, roll: 0, split: 16, eyes: pair(0.22, 0.44))
        case .surprised: return Pose(yaw: 0, pitch: -2, roll: 0, split: 17.5, eyes: pair(0.32, 0.5))
        case .curious: return Pose(yaw: 8, pitch: -5, roll: -5, split: 16, eyes: pair(0.22, 0.42))
        case .happy: return Pose(yaw: 2, pitch: 7, roll: 0, split: 17, eyes: pair(0.3, 0.27, 0, 1, 1))
        case .joy: return Pose(yaw: 0, pitch: 8, roll: 0, split: 17.5, eyes: pair(0.34, 0.3, 0, 1, 1))
        case .focused: return Pose(yaw: 0, pitch: -4, roll: 0, split: 15.5, eyes: pair(0.23, 0.42, 0, 0.64))
        case .confused: return Pose(yaw: -6, pitch: 2, roll: 7, split: 16, eyes: [Eye(w: 0.22, h: 0.44, tilt: 0, open: 1, curve: 0), Eye(w: 0.22, h: 0.44, tilt: 0, open: 0.66, curve: 0)])
        case .sad: return Pose(yaw: 2, pitch: -9, roll: 0, split: 15.5, eyes: pair(0.22, 0.42, 0, 0.6))
        case .sleepy: return Pose(yaw: 3, pitch: -7, roll: -2, split: 16, eyes: pair(0.22, 0.42, 0, 0.4))
        }
    }
}

/// The face, `size` points square. `alive` lets it breathe, sway and blink; otherwise it holds still (no frames).
struct BotFace: View {
    var shape: String = Settings.shared.botShape
    var color: String = Settings.shared.botColor
    var expression: BotExpression = .attentive
    var size: CGFloat = 48
    var alive = true

    var body: some View {
        if alive {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                canvas(time: context.date.timeIntervalSinceReferenceDate)
            }
            .frame(width: size, height: size)
        } else {
            canvas(time: 0).frame(width: size, height: size)
        }
    }

    private func canvas(time t: Double) -> some View {
        Canvas { ctx, box in
            guard let shape = BotCatalog.shape(shape) else { return }
            BotPainter(shape: shape, colorID: color, expression: expression, time: alive ? t : nil).paint(&ctx, size: box.width)
        }
    }
}

private struct BotPainter {
    let shape: BotShape
    let colorID: String
    let expression: BotExpression
    /// nil: still, eyes open, head at the expression's own turn.
    let time: Double?

    static let head = 15.0 / 36, eyeBall = 17.3 / 15, eyeUnit = 20.3 / 15, foreshorten = 0.3, eyeRoll = 0.4

    func paint(_ ctx: inout GraphicsContext, size: CGFloat) {
        let r = size * Self.head
        let pose = expression.pose
        var yaw = pose.yaw, pitch = pose.pitch, roll = pose.roll
        var stretch = 1.0
        if let time {
            let tau = time * 2 * .pi
            yaw += 2.2 * sin(tau / 11.3 + 0.4) + 0.7 * sin(tau / 3.7 + 2.1)
            pitch += 1.7 * sin(tau / 9.1 + 1.3) + 0.5 * sin(tau / 4.3 + 0.7)
            roll += 0.9 * sin(tau / 13.7 + 3.2)
            stretch += 0.006 * sin(tau / 3.4)
        }
        ctx.translateBy(x: size / 2, y: size / 2)
        ctx.scaleBy(x: 0.94 * (1 - 0.5 * (stretch - 1)), y: 0.94 * stretch)
        paintBody(&ctx, r)
        paintEyes(&ctx, r, yaw: yaw, pitch: pitch, roll: roll, split: pose.split, eyes: pose.eyes)
    }

    // MARK: Body

    private var natural: Bool { colorID == BotCatalog.natural && shape.natural != nil }

    private var base: Color {
        if natural, let face = shape.natural?.face { return face }
        if let preset = BotCatalog.color(colorID) { return preset.body }
        if colorID.hasPrefix("#") { return Color(hex: colorID) }
        return BotCatalog.color("cloud")?.body ?? .white
    }

    private func trace(_ r: CGFloat) -> Path {
        // A smooth curve through the outline's points (Catmull-Rom as Bézier), as bot.js traces it.
        let p = shape.outline.map { CGPoint(x: $0.x * r, y: $0.y * r) }
        var path = Path()
        guard p.count > 3 else { return path }
        let n = p.count
        path.move(to: p[0])
        for i in 0..<n {
            let a = p[(i + n - 1) % n], b = p[i], c = p[(i + 1) % n], d = p[(i + 2) % n]
            path.addCurve(to: c,
                          control1: CGPoint(x: b.x + (c.x - a.x) / 6, y: b.y + (c.y - a.y) / 6),
                          control2: CGPoint(x: c.x - (d.x - b.x) / 6, y: c.y - (d.y - b.y) / 6))
        }
        path.closeSubpath()
        return path
    }

    private func lit(_ color: Color, _ r: CGFloat) -> GraphicsContext.Shading {
        let (light, shade) = shades(color)
        return .radialGradient(Gradient(stops: [.init(color: light, location: 0), .init(color: color, location: 0.45), .init(color: shade, location: 1)]),
                               center: CGPoint(x: -0.3 * r, y: -0.34 * r), startRadius: 0, endRadius: 1.4 * r)
    }

    private func shades(_ c: Color) -> (Color, Color) {
        let rgb = c.rgb
        let lum = 0.2126 * rgb.r + 0.7152 * rgb.g + 0.0722 * rgb.b
        let dark = lum < 0.42
        let white = rgb.r > 0.9 && rgb.g > 0.9 && rgb.b > 0.9
        let light = Color(red: rgb.r + (1 - rgb.r) * (dark ? 0.22 : 0.55), green: rgb.g + (1 - rgb.g) * (dark ? 0.22 : 0.55), blue: rgb.b + (1 - rgb.b) * (dark ? 0.22 : 0.55))
        let k = dark ? 0.35 : 0.3
        let shade = white ? Color(red: 0.74, green: 0.76, blue: 0.84) : Color(red: rgb.r * (1 - k), green: rgb.g * (1 - k), blue: rgb.b * (1 - k) + 0.04 * k)
        return (light, shade)
    }

    private var dark: Bool { let c = base.rgb; return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b < 0.42 }

    private func paintBody(_ ctx: inout GraphicsContext, _ r: CGFloat) {
        let body = trace(r)
        ctx.fill(body, with: lit(base, r))
        ctx.drawLayer { layer in
            layer.clip(to: body)
            if natural, let parts = shape.natural?.parts {
                for part in parts {
                    var path = Path()
                    for poly in part.paths where !poly.isEmpty {
                        path.move(to: CGPoint(x: poly[0].x * r, y: poly[0].y * r))
                        for q in poly.dropFirst() { path.addLine(to: CGPoint(x: q.x * r, y: q.y * r)) }
                        path.closeSubpath()
                    }
                    layer.fill(path, with: lit(part.color, r))
                }
            }
            // Cove's sea glass caught along the lower edge, and a glint on the top left.
            let box = CGRect(x: -1.3 * r, y: -1.3 * r, width: 2.6 * r, height: 2.6 * r)
            layer.fill(Path(box), with: .linearGradient(Gradient(colors: [Accent.now.opacity(0), Accent.now.opacity(dark ? 0.45 : 0.22)]),
                                                         startPoint: CGPoint(x: 0, y: 0.35 * r), endPoint: CGPoint(x: 0, y: 1.15 * r)))
            layer.fill(Path(ellipseIn: CGRect(x: -0.84 * r, y: -0.92 * r, width: 0.84 * r, height: 0.84 * r)),
                       with: .radialGradient(Gradient(colors: [.white.opacity(dark ? 0.32 : 0.6), .white.opacity(0)]),
                                             center: CGPoint(x: -0.42 * r, y: -0.5 * r), startRadius: 0, endRadius: 0.42 * r))
        }
        ctx.stroke(body, with: .linearGradient(Gradient(stops: [
            .init(color: .white.opacity(dark ? 0.35 : 0.5), location: 0),
            .init(color: .white.opacity(dark ? 0.08 : 0), location: 0.5),
            .init(color: Accent.now.opacity(dark ? 0.6 : 0.25), location: 1),
        ]), startPoint: CGPoint(x: 0, y: -r), endPoint: CGPoint(x: 0, y: r)), lineWidth: max(0.8, r / 15))
    }

    // MARK: Eyes

    private typealias V = SIMD3<Double>

    private func rotate(_ u: inout V, _ v: inout V, _ angle: Double) {
        let c = cos(angle), s = sin(angle)
        let x = u, y = v
        u = x * c + y * s
        v = y * c - x * s
    }

    private var eyeColor: Color { dark ? Color(red: 0.96, green: 0.96, blue: 0.98) : Color(red: 0.07, green: 0.07, blue: 0.09) }

    private func paintEyes(_ ctx: inout GraphicsContext, _ r: CGFloat, yaw: Double, pitch: Double, roll: Double, split: Double, eyes: [BotExpression.Eye]) {
        let rad = Double.pi / 180
        var forward = V(0, 0, 1), across = V(1, 0, 0), up = V(0, 1, 0)
        rotate(&forward, &across, yaw * rad)
        rotate(&up, &forward, pitch * rad)
        rotate(&across, &up, roll * rad)
        let fit = shape.eyes
        let ball = Double(r) * Self.eyeBall * fit.size
        let lid = blinkLid()
        for index in 0..<2 {
            var at = forward, side = across
            rotate(&at, &side, split * (index == 1 ? 1 : -1) * rad)
            let x = at.x * ball + Double(r) * fit.x, y = at.y * ball + Double(r) * fit.y
            eye(&ctx, r, x: x, y: y, across: side, up: up, eye: eyes[index], lid: lid)
        }
    }

    /// 1 open, 0 shut: a blink every few seconds while alive.
    private func blinkLid() -> Double {
        guard let time else { return 1 }
        let period = 4.3, length = 0.18
        let since = time.truncatingRemainder(dividingBy: period)
        guard since < length else { return 1 }
        let at = since / length
        return at < 0.45 ? 1 - at / 0.45 : (at - 0.45) / 0.55
    }

    private func eye(_ ctx: inout GraphicsContext, _ r: CGFloat, x: Double, y: Double, across: V, up: V, eye: BotExpression.Eye, lid: Double) {
        let unit = Double(r) * Self.eyeUnit * shape.eyes.size
        let w = unit * eye.w
        let h = unit * eye.h * (0.08 + 0.92 * lid)
        let angle = atan2(across.y, across.x)
        var c = ctx
        c.translateBy(x: x, y: y)
        c.rotate(by: .radians(angle * Self.eyeRoll))
        let across1 = hypot(across.x, across.y)
        let up1 = abs(-sin(angle) * up.x + cos(angle) * up.y)
        c.scaleBy(x: 1 - Self.foreshorten * (1 - across1), y: 1 - Self.foreshorten * (1 - up1))
        c.rotate(by: .degrees(eye.tilt))
        let open = max(0.12, min(1, eye.open))
        if open < 0.99 { c.clip(to: Path(CGRect(x: -w, y: h / 2 - h * open, width: 2 * w, height: h * open + 1))) }
        if eye.curve < 0.98 {
            c.fill(Path(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: min(w, h) / 2), with: .color(eyeColor))
        }
        if eye.curve > 0.02 {
            // ^ : a thick arc with round ends, a smiling eye.
            let arc = w / 2
            var p = Path()
            p.addArc(center: CGPoint(x: 0, y: arc * 0.55 + (1 - lid) * arc * 0.3), radius: arc,
                     startAngle: .radians(.pi * 1.18), endAngle: .radians(.pi * 1.82), clockwise: false)
            c.stroke(p, with: .color(eyeColor), style: StrokeStyle(lineWidth: max(1, w * 0.42), lineCap: .round))
        }
    }
}

extension Color {
    /// Its sRGB components, 0...1.
    var rgb: (r: Double, g: Double, b: Double) {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return (Double(ns.redComponent), Double(ns.greenComponent), Double(ns.blueComponent))
    }
}
