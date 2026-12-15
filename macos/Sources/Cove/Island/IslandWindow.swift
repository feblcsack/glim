// SPDX-License-Identifier: GPL-3.0-or-later
// The island's window: a borderless panel above the menu bar on every Space, as wide as the open island, letting
// clicks through everywhere but the island itself. On a MacBook with a notch the island wraps the notch; on an
// Intel Mac or an external display it draws its own.

import AppKit
import Combine
import SwiftUI

/// The notch the island grows from, in points.
struct NotchMetrics: Equatable {
    let width: CGFloat
    let height: CGFloat
    /// Whether the display has a camera notch of its own.
    let hardware: Bool

    static func of(_ screen: NSScreen) -> NotchMetrics {
        if #available(macOS 12.0, *), screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            return NotchMetrics(width: screen.frame.width - left.width - right.width, height: screen.safeAreaInsets.top, hardware: true)
        }
        let menuBar = max(24, screen.frame.maxY - screen.visibleFrame.maxY)
        return NotchMetrics(width: 184, height: min(32, menuBar), hardware: false)
    }
}

final class IslandPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class IslandController {
    let model: IslandModel
    private var panel: IslandPanel!
    private var poll: Timer?
    private var hoverSince: Date?
    private var leftAt: Date?
    private var bag = Set<AnyCancellable>()
    private var monitors: [Any] = []
    private var glim: GlimSwimWindow?
    /// Sideways travel of the two-finger swipe going on, and whether it already turned a page.
    private var swipeX: CGFloat = 0
    private var swipeY: CGFloat = 0
    private var swipeUsed = false
    let geometry = IslandGeometry()

    static let canvas = CGSize(width: 880, height: 520)

    init(model: IslandModel) {
        self.model = model
    }

    func show() {
        panel = IslandPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar + 1
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true
        let root = IslandRoot().environmentObject(model).environmentObject(geometry)
        panel.contentView = NSHostingView(rootView: root)
        place()
        panel.orderFrontRegardless()
        glim = GlimSwimWindow(model: model, geometry: geometry, island: panel)

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.place() }
        // The pointer is followed from its own movements, not a clock: nothing runs while it is far away. A short
        // timer only lives while the pointer rests on the island or it is open, for the delays.
        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in self?.moved() } as Any)
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] e in self?.moved(); return e } as Any)
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
            guard let self else { return e }
            return self.scrolled(e) ? nil : e
        } as Any)
        model.$open.removeDuplicates().dropFirst().sink { [weak self] open in
            guard let self else { return }
            Sounds.play(open ? .open : .close)
            if open { self.panel.makeKey() } else { self.panel.resignKey() }
        }.store(in: &bag)
        model.$alert.map { $0?.id }.removeDuplicates().sink { id in
            if id != nil { Sounds.play(.pop) }
        }.store(in: &bag)
    }

    /// Puts the window at the top centre of the display with the menu bar (the built-in one first).
    private func place() {
        let screen = NSScreen.screens.first { NotchMetrics.of($0).hardware } ?? NSScreen.main ?? NSScreen.screens[0]
        geometry.notch = NotchMetrics.of(screen)
        let size = Self.canvas
        let frame = NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.maxY - size.height, width: size.width, height: size.height)
        panel.setFrame(frame, display: true)
    }

    private func moved() {
        track()
        model.notePointer()
        glim?.pointerMoved()
        if poll == nil, model.open || panel.ignoresMouseEvents == false {
            poll = Timer.scheduledTimer(withTimeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in self?.tick() }
        }
    }

    private func tick() {
        track()
        // Closed, and the pointer gone: nothing left to time.
        if !model.open, panel.ignoresMouseEvents, hoverSince == nil, !model.peeking {
            poll?.invalidate()
            poll = nil
        }
    }

    /// Two fingers on the trackpad over the island: sideways moves between groups while it is open, down opens it.
    /// Returns whether the swipe was used (then the page under it does not scroll too).
    private func scrolled(_ e: NSEvent) -> Bool {
        guard e.hasPreciseScrollingDeltas, !panel.ignoresMouseEvents else { return false }
        if e.phase == .began { swipeX = 0; swipeY = 0; swipeUsed = false }
        if e.phase == .ended || e.phase == .cancelled { swipeX = 0; swipeY = 0; return false }
        if !e.momentumPhase.isEmpty { return swipeUsed }
        swipeX += e.scrollingDeltaX
        swipeY += e.scrollingDeltaY
        if swipeUsed { return true }
        if model.open, abs(swipeX) > 70, abs(swipeX) > abs(swipeY) * 1.6 {
            swipeUsed = true
            model.swipe(swipeX < 0 ? 1 : -1)
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            return true
        }
        if !model.open, !model.tideLow, swipeY < -30, abs(swipeY) > abs(swipeX) {
            swipeUsed = true
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { model.open = true }
            return true
        }
        // Sideways on an open island is ours from the start, so a page does not slide under the swipe.
        return model.open && abs(swipeX) > abs(swipeY) * 1.6 && abs(swipeX) > 8
    }

    private var peekLeft: Date?
    private var peekArmed = true
    /// Low tide hides the island over fullscreen apps; the pointer pushed to the top edge near it, or a drag there,
    /// brings it back until the pointer has been away a moment.
    private func peek(mouse: NSPoint, near: Bool) {
        guard model.settings.revealInFullscreen, model.lowTide, let screen = panel.screen else {
            if model.peeking { model.peeking = false }
            return
        }
        let top = mouse.y >= screen.frame.maxY - 3 && abs(mouse.x - screen.frame.midX) < 260
        let dragging = NSEvent.pressedMouseButtons & 1 == 1 && mouse.y >= screen.frame.maxY - 40 && abs(mouse.x - screen.frame.midX) < 300
        // Once per arrival: a pointer left parked at the top edge must not bring the island back again and again.
        if mouse.y < screen.frame.maxY - 40 || abs(mouse.x - screen.frame.midX) >= 320 { peekArmed = true }
        if !model.peeking, peekArmed, top || dragging {
            peekArmed = false
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) { model.peeking = true }
            if model.settings.haptics { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }
            peekLeft = nil
            if poll == nil { poll = Timer.scheduledTimer(withTimeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in self?.tick() } }
            return
        }
        guard model.peeking else { return }
        if near || model.open || model.dropping || top { peekLeft = nil; return }
        if peekLeft == nil { peekLeft = .now }
        if let left = peekLeft, Date().timeIntervalSince(left) > 0.8 {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) { model.peeking = false }
            peekLeft = nil
        }
    }

    private var hoverLock = false

    /// A popover, a date picker or a menu opened from the island (editing a date, a deadline, a custom time). It sits
    /// outside the island's rectangle, so the pointer on it must not count as leaving.
    private var popupOpen: Bool {
        NSApp.windows.contains { w in
            guard w !== panel, w.isVisible, w.frame.intersects(panel.frame.insetBy(dx: -200, dy: -200)) else { return false }
            let name = w.className
            return w.parent === panel || name.contains("Popover") || name.contains("MenuWindow") || name.contains("Menu")
        }
    }

    private func left0(_ d: Date?) -> Date { d ?? .now }

    /// Opens on a resting pointer, closes when it leaves, and lets clicks through outside the island.
    private func track() {
        let mouse = NSEvent.mouseLocation
        let frame = panel.frame
        let island = geometry.size(for: model)
        let rect = NSRect(x: frame.midX - island.width / 2, y: frame.maxY - island.height, width: island.width, height: island.height)
        // A little slack below the closed island, so it is easy to reach.
        let inside = rect.insetBy(dx: -4, dy: model.open ? -8 : -6).contains(mouse)
        peek(mouse: mouse, near: rect.insetBy(dx: -40, dy: -24).contains(mouse))
        if panel.ignoresMouseEvents == inside { panel.ignoresMouseEvents = !inside }
        model.setPointerNear(rect.insetBy(dx: -90, dy: -60).contains(mouse))
        if inside {
            leftAt = nil
            // A reminder held out for you to answer is not a notch to open: the pointer reaching Done must not open it.
            // Nor does it open under a pointer that was on the card when it went away: only after leaving and coming back.
            if model.alert?.big == true { hoverLock = true }
            if !model.open, !model.tideLow, !hoverLock {
                if hoverSince == nil { hoverSince = .now }
                // Resting, not passing over on the way elsewhere.
                if model.settings.openOn == "hover", let since = hoverSince, Date().timeIntervalSince(since) > model.settings.hoverDelay {
                    if model.settings.haptics { NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now) }
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) { model.open = true }
                }
            }
        } else {
            hoverSince = nil
            hoverLock = false
            if model.open {
                // Editing in a popup: the island stays, and its grace starts again once the popup is gone.
                if popupOpen { leftAt = nil; return }
                if leftAt == nil { leftAt = .now }
                // Something typed can hold the island open, but not forever: after 20 s away it folds up anyway
                // (the prompter, which plays on purpose, is the exception).
                let held = model.holdOpen && !(model.page == .prompter ? false : Date().timeIntervalSince(left0(leftAt)) > 20)
                if let left = leftAt, Date().timeIntervalSince(left) > model.settings.closeDelay, !held, !model.pinned, !model.dropping {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.9)) { model.open = false }
                }
            }
        }
    }
}

/// Sizes of the island in each state, shared by the window (for clicks) and the view (for drawing).
final class IslandGeometry: ObservableObject {
    @Published var notch = NotchMetrics(width: 184, height: 32, hardware: false)

    func size(for model: IslandModel) -> CGSize {
        if model.tideLow {
            return notch.hardware ? CGSize(width: notch.width, height: notch.height) : CGSize(width: 120, height: 4)
        }
        if model.open {
            // Compact, as Lumi's: just big enough for a page, which scrolls when it has more to show.
            let extra = notch.hardware ? notch.height - 24 : 0
            return CGSize(width: model.settings.large ? 600 : 500, height: (model.settings.large ? 350 : 316) + extra)
        }
        if let a = model.alert, a.kind == "digest" {
            // What was missed while away: a row for each line, under Glim and the greeting.
            return CGSize(width: max(notch.width + 270, 500), height: notch.height + 132 + CGFloat(a.lines.count) * 36)
        }
        if model.alert?.big == true {
            // A reminder: the island opens a little, Glim big on the left, the words, and Done and Snooze under them.
            return CGSize(width: max(notch.width + 250, 460), height: notch.height + 172)
        }
        if model.alert != nil {
            // A small bar under the notch: one row, never a panel.
            // In the bar itself, as Lumi's: the alert widens the pill sideways instead of hanging below it.
            if model.alert?.kind == "notification" {
                // Glim brings a message herself: room for who it is from and what it says.
                return CGSize(width: max(notch.width + 200, 420), height: notch.height + 78)
            }
            return CGSize(width: max(notch.width + 170, 330), height: notch.height)
        }
        if let line = model.lyricLine, model.settings.pillMusic {
            // Lyrics run along the top of the screen, as Lumi's: the island grows sideways, never down over the
            // tabs and toolbars under it.
            let text = min(Self.lyricWidth(line), notch.hardware ? 300 : 420)
            if notch.hardware { return CGSize(width: notch.width + 2 * (wing(model) + text + 8), height: notch.height) }
            return CGSize(width: max(pillWidth(model), text + 60 + eyesRoom(model)), height: notch.height)
        }
        return CGSize(width: notch.hardware ? notch.width + 2 * wing(model) : pillWidth(model), height: notch.height)
    }

    /// Without a hardware notch the closed island is all ours: as wide as the setting, with room for Glim's eyes.
    func pillWidth(_ model: IslandModel) -> CGFloat {
        let s = model.settings
        // The same small pill whether Glim swims around it or sits in it as her eyes.
        return s.pillWidth == "compact" ? 156 : s.pillWidth == "wide" ? 224 : 188
    }

    /// Room on the right of the pill for Glim's eyes and her little icon.
    func eyesRoom(_ model: IslandModel) -> CGFloat {
        let s = model.settings
        guard s.companion, s.glimMode == "eyes" || s.calm && s.glimMode == "swim" else { return 0 }
        return EyeArt.width(s) + 8
    }

    private static var measured: [String: CGFloat] = [:]
    /// How wide a line of lyrics sets in the pill's type.
    static func lyricWidth(_ line: String) -> CGFloat {
        if let w = measured[line] { return w }
        if measured.count > 200 { measured.removeAll() }
        let font = NSFont(name: "Geist-Medium", size: Tokens.Size.sm) ?? .systemFont(ofSize: Tokens.Size.sm, weight: .medium)
        let w = ceil((line as NSString).size(withAttributes: [.font: font]).width) + 6
        measured[line] = w
        return w
    }

    /// The width of each side of the closed island: room for the time and for what is going on.
    func wing(_ model: IslandModel) -> CGFloat {
        notch.hardware ? 76 : 0
    }
}
