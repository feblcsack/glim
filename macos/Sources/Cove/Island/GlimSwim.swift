// SPDX-License-Identifier: GPL-3.0-or-later
// Glim's two ways of keeping you company with the island closed.
//
// Swim: she lives round the notch. She hides behind it with only her eyes showing in the black (as Lumi's eyes),
// slips out of one side, swims along under the island with slow jellyfish pulses, now and then stops in the middle
// to say hello, and slips back in on the other side. Next time round she goes the other way.
//
// Still: she sits in the island and answers you instead: she looks at your pointer, perks up when it comes near
// and is happy to be petted.
//
// Both are a cached sprite moved about at 12 frames a second (4 while she hides), and stop altogether while the
// island is open, an alert is up, low tide is in or Calm is on.

import AppKit
import Combine
import IOKit.ps
import SwiftUI

/// Where she is in her round, worked out from the clock alone (no timers, no state to go stale).
struct SwimPlan {
    enum Phase: Equatable { case hiding, swimming, greeting }

    let phase: Phase
    /// 0...1 along the path; the path's start is the side she hides on this round.
    let along: Double
    let forward: Bool
    /// Seconds into the phase.
    let into: Double
    /// Which round this is: greetings change with it.
    let round: Int

    static let hide = 6.0, greet = 3.6

    static func at(_ t: Double, length: CGFloat, speed: CGFloat, greets hello: Bool = true) -> SwimPlan {
        let travel = Double(length / max(speed, 1))
        // Two rounds make a period: out to the right with a hello (unless greetings are off), then back without.
        let greetTime = hello ? greet : 0
        let first = hide + travel + greetTime, period = first + hide + travel
        let round = Int(floor(t / period)) * 2
        var u = t.truncatingRemainder(dividingBy: period)
        let forward = u < first
        let greets = forward && hello
        if !forward { u -= first }
        let n = forward ? round : round + 1
        if u < hide { return SwimPlan(phase: .hiding, along: 0, forward: forward, into: u, round: n) }
        u -= hide
        let half = travel / 2
        if greets {
            if u < half { return SwimPlan(phase: .swimming, along: pulse(u, travel), forward: forward, into: u, round: n) }
            if u < half + greet { return SwimPlan(phase: .greeting, along: 0.5, forward: forward, into: u - half, round: n) }
            u -= greet
        }
        return SwimPlan(phase: .swimming, along: pulse(u, travel), forward: forward, into: u, round: n)
    }

    /// Jellyfish don't glide: they push, coast and push again. Progress with a pulse in it, never going back.
    private static func pulse(_ u: Double, _ travel: Double) -> Double {
        let f = 0.75, k = 0.55
        let x = u - k * sin(2 * .pi * f * u) / (2 * .pi * f)
        return min(1, max(0, x / travel))
    }
}

/// The path round the closed island, in the island window's coordinates (top left origin): in from behind one
/// side, down, along under it and up the other side, back behind.
struct SwimPath {
    let points: [CGPoint]
    let lengths: [CGFloat]
    let total: CGFloat

    init(island: CGRect, gap: CGFloat) {
        let mid = max(island.height * 0.5, 10)
        let below = island.maxY + gap
        let side: CGFloat = gap + 1
        let r: CGFloat = 10
        var p: [CGPoint] = [
            CGPoint(x: island.minX + 18, y: mid),
            CGPoint(x: island.minX - side, y: mid),
            CGPoint(x: island.minX - side, y: below - r),
        ]
        // A rounded corner from the side to the bottom, then the long run, then the other corner.
        for k in 1...4 {
            let a = Double(k) / 4 * .pi / 2
            p.append(CGPoint(x: island.minX - side + r * (1 - cos(a)), y: below - r + r * sin(a)))
        }
        p.append(CGPoint(x: island.maxX + side - r, y: below))
        for k in 1...4 {
            let a = Double(k) / 4 * .pi / 2
            p.append(CGPoint(x: island.maxX + side - r + r * sin(a), y: below - r * (1 - cos(a))))
        }
        p.append(CGPoint(x: island.maxX + side, y: mid))
        p.append(CGPoint(x: island.maxX - 18, y: mid))
        points = p
        var l: [CGFloat] = [0]
        for i in 1..<p.count { l.append(l[i - 1] + hypot(p[i].x - p[i - 1].x, p[i].y - p[i - 1].y)) }
        lengths = l
        total = l.last ?? 1
    }

    /// The point a fraction of the way along, and which way she is heading there.
    func at(_ f: Double, forward: Bool) -> (point: CGPoint, heading: CGVector) {
        let d = CGFloat(forward ? f : 1 - f) * total
        var i = 1
        while i < lengths.count - 1, lengths[i] < d { i += 1 }
        let a = points[i - 1], b = points[i]
        let seg = max(lengths[i] - lengths[i - 1], 0.001)
        let k = (d - lengths[i - 1]) / seg
        let point = CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
        let dir = CGVector(dx: (b.x - a.x) / seg, dy: (b.y - a.y) / seg)
        return (point, forward ? dir : CGVector(dx: -dir.dx, dy: -dir.dy))
    }
}

/// Glim on the closed island, in a small window of her own that is moved about: the island's big window is never
/// redrawn for her, and moving a window costs the app next to nothing.
///
/// Swim: a 12 Hz timer (8 on battery) moves her round the island; she sits below the island window, so the black
/// hides her as she slips in, and while she hides the window rises above it to show her eyes.
/// Eyes: only her eyes in the black, as Lumi's. No timer at all: they move when the pointer does, change when her
/// mood does, and blink from a slow two-second tick.
/// Resting: away from the Mac for two minutes (or in Low Power Mode with the battery saver), she closes her eyes and
/// every timer stops until the pointer moves again.
final class GlimSwimWindow {
    private let panel: NSPanel
    private let sprite = CALayer()
    private let glow = CAGradientLayer()
    private let bubble = CATextLayer()
    private let eyes = EyePair()
    private let model: IslandModel
    private let geometry: IslandGeometry
    private weak var island: NSWindow?
    private var timer: Timer?
    private var slow: Timer?
    private var lastImage: CGImage?
    private var lastPhase: SwimPlan.Phase?
    private var above = false
    private var path: (box: CGRect, path: SwimPath)?
    private var colour: (mood: GlimMood, accent: Color, setting: String, tint: Color, ns: NSColor)?
    private var origin = CGPoint(x: -1, y: -1)
    private var lastGlow: NSColor?
    private var resting = false
    private var ticks = 0
    private var power = (checked: Date.distantPast, battery: false, low: false)
    private var bag = Set<AnyCancellable>()

    private static let size = CGSize(width: 200, height: 80)
    /// Where her centre sits in the window, from its bottom left.
    private static let centre = CGPoint(x: 120, y: 54)

    enum Mode { case off, swim, eyes }

    init(model: IslandModel, geometry: IslandGeometry, island: NSWindow) {
        self.model = model
        self.geometry = geometry
        self.island = island
        panel = NSPanel(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = island.level
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        let view = NSView(frame: NSRect(origin: .zero, size: Self.size))
        view.wantsLayer = true
        panel.contentView = view
        let root = view.layer!

        glow.type = .radial
        glow.frame = CGRect(x: Self.centre.x - 16, y: Self.centre.y - 14, width: 32, height: 28)
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        root.addSublayer(glow)

        sprite.frame = CGRect(x: Self.centre.x - 12, y: Self.centre.y - 12, width: 24, height: 24)
        sprite.magnificationFilter = .nearest
        sprite.contentsGravity = .resize
        root.addSublayer(sprite)

        bubble.fontSize = 10
        bubble.font = NSFont.monospacedSystemFont(ofSize: 10, weight: .medium)
        bubble.alignmentMode = .center
        bubble.cornerRadius = 8
        bubble.contentsScale = NSScreen.main?.backingScaleFactor ?? 2
        bubble.isHidden = true
        root.addSublayer(bubble)

        eyes.layer.isHidden = true
        root.addSublayer(eyes.layer)

        // What she should be doing, looked at whenever the island or the settings change.
        model.objectWillChange.receive(on: RunLoop.main).sink { [weak self] _ in
            DispatchQueue.main.async { self?.check() }
        }.store(in: &bag)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.rest()
        }
        check()
    }

    // MARK: What she does

    private var onBattery: Bool {
        if Date().timeIntervalSince(power.checked) > 30 {
            let source = IOPSGetProvidingPowerSourceType(nil)?.takeUnretainedValue() as String?
            power = (.now, source == kIOPMBatteryPowerKey, ProcessInfo.processInfo.isLowPowerModeEnabled)
        }
        return power.battery
    }

    private var mode: Mode {
        let s = model.settings
        guard s.companion, !model.open, model.alert == nil, !model.tideLow else { return .off }
        if s.glimMode == "eyes" { return trailingBusy ? .off : .eyes }
        guard s.glimMode == "swim" else { return .off }
        // Calm, or Low Power Mode with the battery saver: she keeps still, as eyes.
        if s.calm || (s.batterySaver && onBattery && power.low) { return trailingBusy ? .off : .eyes }
        return .swim
    }

    /// With a hardware notch the eyes live in the right wing, which music, a timer or the assistant may be using.
    private var trailingBusy: Bool {
        guard geometry.notch.hardware else { return false }
        return model.assistant.step == .thinking || !model.agents.asking.isEmpty || model.timer.view?.running == true
            || (model.settings.pillMusic && model.nowPlaying.track?.playing == true)
    }

    private var current: Mode = .off

    private func check() {
        let next = mode
        if next != current {
            current = next
            stopTimers()
            resting = false
            switch next {
            case .off:
                panel.orderOut(nil)
                lastPhase = nil
                origin = CGPoint(x: -1, y: -1)
            case .swim:
                startSwim()
            case .eyes:
                panel.orderFrontRegardless()
                order(above: true)
                startSlow()
                placeEyes()
            }
        } else if current == .eyes {
            placeEyes()
        }
    }

    private func stopTimers() {
        timer?.invalidate(); timer = nil
        slow?.invalidate(); slow = nil
        animator?.invalidate(); animator = nil
    }

    private func startSwim() {
        timer?.invalidate()
        let every = model.settings.batterySaver && onBattery ? 1.0 / 8 : 1.0 / 12
        let t = Timer(timeInterval: every, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = every / 3
        RunLoop.main.add(t, forMode: .common)
        timer = t
        panel.orderFrontRegardless()
        order(above: false)
        tick()
    }

    /// The two-second tick of the eyes: a blink now and then, her mood, whether she has been left alone.
    private func startSlow() {
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.slowTick() }
        t.tolerance = 0.5
        RunLoop.main.add(t, forMode: .common)
        slow = t
    }

    private func slowTick() {
        if current == .eyes {
            if model.settings.restWhenIdle, Self.idle > 120 { rest(); return }
            if Double.random(in: 0...1) < 0.4 { blink() }
            placeEyes()
        }
    }

    /// Away from the Mac: eyes closed, nothing ticking. The pointer wakes her.
    private func rest() {
        guard current != .off, !resting else { return }
        resting = true
        stopTimers()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sprite.isHidden = true; glow.isHidden = true; bubble.isHidden = true
        CATransaction.commit()
        if current == .swim {
            // Home behind the island, eyes closed at its edge.
            showEyes(at: eyeSpot(left: true), mood: .asleep, look: .zero)
            order(above: true)
        } else {
            placeEyes(mood: .asleep)
        }
    }

    /// Called by the island window whenever the pointer moves.
    func pointerMoved() {
        if resting {
            resting = false
            if current == .swim { model.born = .now; startSwim() } else if current == .eyes { startSlow(); placeEyes() }
            return
        }
        if current == .eyes { placeEyes() }
    }

    private static var idle: Double {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }

    private func order(above: Bool) {
        guard let island else { return }
        self.above = above
        panel.order(above ? .above : .below, relativeTo: island.windowNumber)
    }

    // MARK: Eyes

    private var box: CGRect {
        let canvas = IslandController.canvas
        let size = geometry.size(for: model)
        return CGRect(x: (canvas.width - size.width) / 2, y: 0, width: size.width, height: size.height)
    }

    private func onScreen(_ p: CGPoint) -> CGPoint {
        let screen = island?.screen ?? NSScreen.main
        let canvas = IslandController.canvas
        return CGPoint(x: (screen?.frame.midX ?? 0) - canvas.width / 2 + p.x, y: (screen?.frame.maxY ?? 0) - p.y)
    }

    /// Where her eyes sit while she hides in swim mode, at one edge of the black.
    private func eyeSpot(left: Bool) -> CGPoint {
        let inset: CGFloat = geometry.notch.hardware ? 9 : 18
        return onScreen(CGPoint(x: left ? box.minX + inset : box.maxX - inset, y: geometry.notch.height / 2))
    }

    /// Eyes mode: her eyes on the right of the island (the right wing with a hardware notch).
    private func placeEyes(mood forced: GlimMood? = nil) {
        let s = model.settings
        let mood = forced ?? (resting ? .asleep : model.glimMood())
        let activity = resting ? EyeActivity.sleep : model.glimActivity()
        // The eyes' right edge sits 12 points in from the island's right end.
        let p = EyeArt.picture(EyeArt.look(s, mood: mood, activity: activity))
        let right = CGFloat(Double(p.width) - p.eyesX) * CGFloat(s.eyeCell)
        let x = box.maxX - 12 - right
        let at = onScreen(CGPoint(x: x, y: geometry.notch.height / 2))
        showEyes(at: at, mood: mood, look: look(from: at, wide: true), activity: activity)
    }

    private var blinking = false
    private var frame = 0
    private var animator: Timer?

    private func showEyes(at: CGPoint, mood: GlimMood, look: CGPoint, activity: EyeActivity? = nil) {
        let s = model.settings
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        eyes.layer.isHidden = false
        sprite.isHidden = true
        glow.isHidden = true
        bubble.isHidden = true
        CATransaction.commit()
        let l = EyeArt.look(s, mood: mood, look: look, blink: blinking, activity: activity, frame: frame)
        eyes.show(l, cell: CGFloat(s.eyeCell), glow: s.eyeGlow, centre: Self.centre)
        move(to: CGPoint(x: (at.x - Self.centre.x).rounded(), y: (at.y - Self.centre.y).rounded()))
        // A moving icon (typing dots, rain, a blinking cursor) turns over twice a second, only while it shows.
        let moving = l.activity.map(EyeArt.animated) ?? false
        if moving, animator == nil {
            let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.frame += 1
                if self.current == .eyes { self.placeEyes() }
            }
            t.tolerance = 0.1
            RunLoop.main.add(t, forMode: .common)
            animator = t
        } else if !moving || current != .eyes, let t = animator {
            t.invalidate()
            animator = nil
        }
    }

    /// A blink: the closed frame for an eighth of a second.
    private func blink() {
        guard model.settings.eyeBlink, !blinking else { return }
        blinking = true
        if current == .eyes { placeEyes() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { [weak self] in
            self?.blinking = false
            if self?.current == .eyes { self?.placeEyes() }
        }
    }

    // MARK: Swimming

    private func tick() {
        let box = self.box
        let speed: CGFloat = model.settings.energy == "chill" ? 12 : model.settings.energy == "playful" ? 26 : 18
        // The path and her colours are worked out again only when the island or her mood changes.
        if path?.box != box { path = (box, SwimPath(island: box, gap: 16)) }
        let path = self.path!.path
        let now = Date()
        let t = now.timeIntervalSince(model.born)
        let plan = SwimPlan.at(t, length: path.total, speed: speed, greets: model.settings.glimGreets)
        ticks += 1
        if ticks % 12 == 0, model.settings.restWhenIdle, plan.phase == .hiding, Self.idle > 120 { rest(); return }
        if plan.phase != lastPhase {
            if plan.phase == .greeting { Sounds.play(.hello) }
            lastPhase = plan.phase
        }
        let mood: GlimMood = plan.phase == .greeting ? (plan.into < 0.5 ? .surprised : .happy) : model.glimMood(at: now)
        let accent = Accent.now
        if colour?.mood != mood || colour?.accent != accent || colour?.setting != model.settings.glimColor {
            let tint = GlimLook.tint(mood)
            colour = (mood, accent, model.settings.glimColor, tint, NSColor(tint))
        }
        let tint = colour!.tint, ns = colour!.ns

        if plan.phase == .hiding {
            let peeking = plan.into > 0.6 && plan.into < SwimPlan.hide - 0.4
            if peeking {
                let at = eyeSpot(left: plan.forward)
                showEyes(at: at, mood: mood, look: look(from: at, wide: true))
                if !above { order(above: true) }
            } else {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                sprite.isHidden = true; glow.isHidden = true; bubble.isHidden = true; eyes.layer.isHidden = true
                CATransaction.commit()
            }
            return
        }
        if above { order(above: false) }
        let spot = path.at(plan.along, forward: plan.forward)
        let bob = (sin(t * 2.2) * 1.5).rounded()
        let at = onScreen(CGPoint(x: spot.point.x, y: spot.point.y + bob))
        move(to: CGPoint(x: (at.x - Self.centre.x).rounded(), y: (at.y - Self.centre.y).rounded()))
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        eyes.layer.isHidden = true
        let image = GlimSprites.image(mood: mood, t: now.timeIntervalSinceReferenceDate, look: look(from: at, wide: false), tint: tint)
        if image !== lastImage { sprite.contents = image; lastImage = image }
        sprite.isHidden = false
        let flip: CGFloat = spot.heading.dx < -0.3 ? -1 : 1
        let tilt = plan.phase == .swimming ? -spot.heading.dx * 8 * .pi / 180 : 0
        sprite.setAffineTransform(CGAffineTransform(rotationAngle: tilt).scaledBy(x: flip, y: 1))
        glow.isHidden = false
        if lastGlow !== ns {
            glow.colors = [ns.withAlphaComponent(mood == .asleep ? 0.22 : 0.4).cgColor, ns.withAlphaComponent(0).cgColor]
            lastGlow = ns
        }
        if plan.phase == .greeting {
            let text = GlimSwimmer.hello(round: plan.round)
            let width = (text as NSString).size(withAttributes: [.font: bubble.font as! NSFont]).width + 14
            bubble.string = text
            bubble.foregroundColor = NSColor(Tokens.accentInk).cgColor
            bubble.backgroundColor = NSColor(Accent.now).cgColor
            bubble.frame = CGRect(x: Self.centre.x - width / 2, y: Self.centre.y - 40, width: width, height: 16)
            bubble.isHidden = false
        } else {
            bubble.isHidden = true
        }
        CATransaction.commit()
    }

    /// Moves the window only when she has really moved a point: a still Glim costs the window server nothing.
    private func move(to p: CGPoint) {
        guard p != origin else { return }
        origin = p
        panel.setFrameOrigin(p)
    }

    /// Where she looks, from her place on screen to the pointer (wide: the eyes look further, as Lumi's do).
    private func look(from at: CGPoint, wide: Bool) -> CGPoint {
        let s = model.settings.cursor
        guard s != "ignore" else { return .zero }
        if s == "glance", model.pointerResting { return .zero }
        let p = NSEvent.mouseLocation
        let dx = p.x - at.x, dy = at.y - p.y
        let near: CGFloat = wide ? 60 : 30
        let x: CGFloat = abs(dx) < near ? 0 : dx > 0 ? (abs(dx) > 400 ? 1 : 0.6) : (abs(dx) > 400 ? -1 : -0.6)
        let y: CGFloat = dy > 40 ? 1 : dy < -10 ? -1 : 0
        return CGPoint(x: wide ? x : x.rounded(), y: y)
    }
}

enum GlimSwimmer {
    static func hello(round: Int) -> String {
        let hour = Calendar.current.component(.hour, from: .now)
        let byHour = hour < 5 ? "still up?" : hour < 11 ? "morning" : hour < 15 ? "hi there" : hour < 19 ? "hey" : "evening"
        let words = [byHour, "hi", "hello", "boop", "hey you", "blub"]
        return words[(round / 2) % words.count]
    }
}

/// A small word bubble under her when she says hello.
struct Hello: View {
    let text: String
    var body: some View {
        Text(text)
            .font(CoveType.figure(Tokens.Size.xs))
            .foregroundStyle(Tokens.accentInk)
            .padding(.horizontal, 6).frame(height: 16)
            .background(Capsule().fill(Accent.now))
            .fixedSize()
    }
}

/// Glim sitting in the island (Still mode): she watches your pointer, perks up when it comes near and answers a pat.
struct GlimPill: View {
    @EnvironmentObject var model: IslandModel
    var scale: CGFloat = 1

    var body: some View {
        // Her frames move by themselves (GlimLayer); this only looks again at her mood and the pointer each second.
        TimelineView(.periodic(from: .now, by: 1)) { context in
            GlimView(mood: model.glimMood(at: context.date), scale: scale, look: model.glimLook(), still: model.settings.calm)
        }
        .frame(width: 24 * scale + 4, height: 24 * scale)
    }
}

/// Any big Glim on a page: tap her and she answers.
struct PettableGlim: View {
    @EnvironmentObject var model: IslandModel
    var mood: GlimMood
    var scale: CGFloat
    var look: CGPoint = .zero

    var body: some View {
        GlimView(mood: model.pettedMood ?? mood, scale: scale, look: look)
            .contentShape(Rectangle())
            .onTapGesture { model.pet() }
            .help("Pat Glim")
    }
}
