// SPDX-License-Identifier: GPL-3.0-or-later
// Cove for macOS. A menu bar app with no Dock icon; the island is its window. Run as `Cove --agent-hook <ai>` it is
// Claude Code's or Codex's hook instead, and exits.

import AppKit
import ServiceManagement
import SwiftUI

let arguments = CommandLine.arguments
// Glim was called Cove: settings saved under Cove's id come over once.
if Bundle.main.bundleIdentifier == "io.github.feblcsack.glim", !UserDefaults.standard.bool(forKey: "movedFromCove"),
   let old = UserDefaults.standard.persistentDomain(forName: "io.github.feblcsack.cove") {
    for (key, value) in old where UserDefaults.standard.object(forKey: key) == nil { UserDefaults.standard.set(value, forKey: key) }
    UserDefaults.standard.set(true, forKey: "movedFromCove")
}
if let i = arguments.firstIndex(of: "--agent-hook"), i + 1 < arguments.count {
    HookClient.run(ai: arguments[i + 1])
}
if let i = arguments.firstIndex(of: "--export-glim"), i + 1 < arguments.count {
    GlimLook.exporting = true
    GlimExport.run(to: arguments[i + 1])
}
if let i = arguments.firstIndex(of: "--snapshot"), i + 1 < arguments.count {
    if ProcessInfo.processInfo.environment["COVE_HOME"] == nil {
        // Start again with sample data kept apart from the user's own.
        let home = NSTemporaryDirectory() + "cove-snapshot-\(getpid())"
        setenv("COVE_HOME", home, 1)
        let exe = Bundle.main.executableURL!.path
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = Array(arguments.dropFirst())
        try? p.run()
        p.waitUntilExit()
        try? FileManager.default.removeItem(atPath: home)
        exit(p.terminationStatus)
    }
    MainActor.assumeIsolated { Snapshot.run(to: arguments[i + 1]) }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?
    let model = IslandModel()
    private var island: IslandController?
    private var status: NSStatusItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        Sounds.prepare()
        model.start()
        island = IslandController(model: model)
        island?.show()

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status?.button?.image = NSImage(systemSymbolName: "water.waves", accessibilityDescription: "Glim")
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Glim", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        status?.menu = menu
    }

    @objc private func openSettings() { showSettings() }

    func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 560), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Glim Settings"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: SettingsView().environmentObject(model))
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
