// SPDX-License-Identifier: GPL-3.0-or-later
// The Mac's own state: the battery and charging, Bluetooth batteries, the output volume, Caps Lock, the Wi-Fi
// network, the app in front (for screen time, bottles and low tide) and whether it covers the display.

import AppKit
import Combine
import AudioToolbox
import CoreAudio
import CoreWLAN
import IOKit.ps

struct Device: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let percent: Int
    let kind: String
}

final class SystemState: ObservableObject {
    @Published private(set) var battery: Int?
    @Published private(set) var charging = false
    @Published private(set) var devices: [Device] = []
    @Published private(set) var volume: Float = 0
    @Published private(set) var capsLock = false
    @Published private(set) var ssid: String?
    @Published private(set) var frontApp: (id: String, name: String) = ("", "")
    @Published private(set) var sight: [String: Bool] = ["fullscreen": false, "presenting": false, "sharing": false]

    /// Called with what changed that the island announces: "charging", "unplugged", "volume", "caps".
    var onAlert: ((String) -> Void)?
    var onAppChange: ((String, String) -> Void)?
    var onWifiChange: ((String) -> Void)?

    private var timers: [Timer] = []
    private var lastBattery: Double?
    private var warned: Double?
    /// Seconds each app was in front today, by id.
    @Published private(set) var screenTime: [String: (name: String, seconds: Double)] = [:]
    private var frontSince = Date()

    func start() {
        readPower(first: true)
        let loop = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            Unmanaged<SystemState>.fromOpaque(context).takeUnretainedValue().readPower(first: false)
        }, Unmanaged.passUnretained(self).toOpaque())?.takeRetainedValue()
        if let loop { CFRunLoopAddSource(CFRunLoopGetMain(), loop, .defaultMode) }

        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            self?.front(app)
        }
        if let app = NSWorkspace.shared.frontmostApplication { front(app) }

        timers.append(Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.readKeys() })
        timers.append(Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in self?.readSight() })
        timers.append(Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.readDevices()
            self?.readWifi()
        })
        readVolume(announce: false)
        watchVolume()
        readDevices()
        readWifi()
    }

    // MARK: Power

    private func readPower(first: Bool) {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let current = d[kIOPSCurrentCapacityKey] as? Int, let max = d[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            let percent = Int((Double(current) / Double(max) * 100).rounded())
            let plugged = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            if !first, plugged != charging { onAlert?(plugged ? "charging" : "unplugged") }
            if let before = lastBattery, !plugged,
               let level = (try? Core.call("battery.low_level", ["before": before, "now": Double(percent), "warned": warned ?? NSNull()], as: Double?.self)) ?? nil {
                warned = level
                onAlert?("battery-low")
            }
            if plugged { warned = nil }
            lastBattery = Double(percent)
            battery = percent
            charging = plugged
            return
        }
        battery = nil
    }

    // MARK: Keys and volume

    private func readKeys() {
        let caps = NSEvent.modifierFlags.contains(.capsLock)
        if caps != capsLock {
            capsLock = caps
            onAlert?("caps")
        }
    }

    private func outputDevice() -> AudioDeviceID {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id)
        return id
    }

    private var volumeAddress = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)

    private func readVolume(announce: Bool) {
        var value = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        guard AudioObjectGetPropertyData(outputDevice(), &volumeAddress, 0, nil, &size, &value) == noErr else { return }
        let changed = abs(value - volume) > 0.001
        volume = value
        if announce, changed { onAlert?("volume") }
    }

    private func watchVolume() {
        AudioObjectAddPropertyListenerBlock(outputDevice(), &volumeAddress, .main) { [weak self] _, _ in
            self?.readVolume(announce: true)
        }
    }

    // MARK: Bluetooth batteries

    /// Bluetooth devices that tell their battery, read from the I/O registry (AirPods and Magic devices do).
    private func readDevices() {
        DispatchQueue.global(qos: .utility).async {
            var found: [Device] = []
            var iterator = io_iterator_t()
            let matching = IOServiceMatching("AppleDeviceManagementHIDEventService")
            if IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS {
                var service = IOIteratorNext(iterator)
                while service != 0 {
                    let read = { (key: String) in IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
                    if let percent = read("BatteryPercent") as? Int, let name = read("Product") as? String {
                        found.append(Device(name: name, percent: percent, kind: name.lowercased().contains("keyboard") ? "keyboard" : name.lowercased().contains("mouse") || name.lowercased().contains("trackpad") ? "mouse" : "headphones"))
                    }
                    IOObjectRelease(service)
                    service = IOIteratorNext(iterator)
                }
                IOObjectRelease(iterator)
            }
            DispatchQueue.main.async { let sorted = found.sorted { $0.name < $1.name }; if sorted != self.devices { self.devices = sorted } }
        }
    }

    // MARK: Wi-Fi

    /// The network's name. macOS 14 and later only tell it to apps allowed Location; without it this stays nil and
    /// Wi-Fi bottles wait.
    private func readWifi() {
        let name = CWWiFiClient.shared().interface()?.ssid()
        if let name, name != ssid { onWifiChange?(name) }
        // Published only when it changes: the whole island redraws on any change.
        if name != ssid { ssid = name }
    }

    // MARK: The app in front

    private func front(_ app: NSRunningApplication) {
        // Opening the island makes Glim the front app for a moment; what you were using stays the app in front.
        if app.processIdentifier == getpid() { return }
        let now = Date()
        if !frontApp.id.isEmpty {
            // A new day starts the count again.
            if !Calendar.current.isDate(frontSince, inSameDayAs: now) { screenTime = [:]; frontSince = Calendar.current.startOfDay(for: now) }
            var entry = screenTime[frontApp.id] ?? (frontApp.name, 0)
            entry.seconds += now.timeIntervalSince(frontSince)
            screenTime[frontApp.id] = entry
        }
        frontSince = now
        let id = app.bundleIdentifier ?? app.localizedName ?? ""
        let name = app.localizedName ?? id
        frontApp = (id, name)
        onAppChange?(id, name)
    }

    /// Whether the app in front covers the display the island is on, and whether it presents.
    private var settingsWantSight: Bool { Settings.shared.lowTide }

    private func readSight() {
        // Low tide off: nobody needs to know about fullscreen windows, so the window list is not read.
        guard settingsWantSight else { return }
        guard let screen = NSScreen.screens.first, let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier, pid != getpid(),
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return }
        let full = screen.frame.size
        let covers = windows.contains { w in
            guard (w[kCGWindowOwnerPID as String] as? Int32) == pid, (w[kCGWindowLayer as String] as? Int) == 0,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
            return (b["Width"] ?? 0) >= full.width && (b["Height"] ?? 0) >= full.height
        }
        let presenting = settingsWantSight && covers && ((try? Core.call("low_tide.is_presentation_app", ["id": frontApp.id], as: Bool.self)) ?? false)
        let next = ["fullscreen": covers, "presenting": presenting, "sharing": false]
        if next != sight { sight = next }
    }

    /// Today's apps, most used first.
    /// Today's time in each app, most first, with its bundle id for its icon.
    func appsToday(limit: Int = 8) -> [(id: String, name: String, seconds: Double)] {
        var all = screenTime
        if !frontApp.id.isEmpty {
            var entry = all[frontApp.id] ?? (frontApp.name, 0)
            entry.seconds += Date().timeIntervalSince(frontSince)
            all[frontApp.id] = entry
        }
        return all.map { (id: $0.key, name: $0.value.name, seconds: $0.value.seconds) }
            .sorted { $0.seconds > $1.seconds }.prefix(limit).map { $0 }
    }

    var topApps: [(name: String, minutes: Int)] {
        var all = screenTime
        if !frontApp.id.isEmpty {
            var entry = all[frontApp.id] ?? (frontApp.name, 0)
            entry.seconds += Date().timeIntervalSince(frontSince)
            all[frontApp.id] = entry
        }
        return all.values.sorted { $0.seconds > $1.seconds }.prefix(5).map { ($0.name, Int($0.seconds / 60)) }
    }
}
