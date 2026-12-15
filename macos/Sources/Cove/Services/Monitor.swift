// SPDX-License-Identifier: GPL-3.0-or-later
// The System page's numbers (CPU, memory, network, disk) and the Usage page's AI plan limits, as Isle reads them
// on Linux and Windows (crates/cove-daemon/src/usage.rs, crates/cove-windows/src/usage.rs).

import Combine
import Darwin
import Foundation
import Security

// MARK: System monitor

/// Samples only while asked to (the System page or Home is open), every two seconds.
final class SystemMonitor: ObservableObject {
    @Published private(set) var cpu: Double = 0
    @Published private(set) var memoryUsed: Double = 0
    @Published private(set) var memoryTotal: Double = Double(ProcessInfo.processInfo.physicalMemory)
    @Published private(set) var down: Double = 0
    @Published private(set) var up: Double = 0
    @Published private(set) var diskFree: Double = 0
    @Published private(set) var diskTotal: Double = 0
    /// The last minute of CPU load, oldest first.
    @Published private(set) var history: [Double] = []

    private var timer: Timer?
    private var lastTicks: (busy: UInt64, total: UInt64)?
    private var lastBytes: (rx: UInt64, tx: UInt64, at: Date)?

    var sampling = false {
        didSet {
            guard sampling != oldValue else { return }
            timer?.invalidate()
            timer = nil
            if sampling {
                sample()
                timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.sample() }
            }
        }
    }

    private func sample() {
        if let ticks = cpuTicks() {
            if let last = lastTicks, ticks.total > last.total {
                cpu = Double(ticks.busy - last.busy) / Double(ticks.total - last.total)
                history = Array((history + [cpu]).suffix(30))
            }
            lastTicks = ticks
        }
        memoryUsed = usedMemory()
        let now = Date()
        if let bytes = networkBytes() {
            if let last = lastBytes {
                let dt = max(0.5, now.timeIntervalSince(last.at))
                down = Double(bytes.rx &- last.rx) / dt
                up = Double(bytes.tx &- last.tx) / dt
            }
            lastBytes = (bytes.rx, bytes.tx, now)
        }
        if let v = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]) {
            diskFree = Double(v.volumeAvailableCapacityForImportantUsage ?? 0)
            diskTotal = Double(v.volumeTotalCapacity ?? 0)
        }
    }

    private func cpuTicks() -> (busy: UInt64, total: UInt64)? {
        var count: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &count, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        defer { vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), vm_size_t(Int(infoCount) * MemoryLayout<integer_t>.stride)) }
        var busy: UInt64 = 0, total: UInt64 = 0
        for cpu in 0..<Int(count) {
            let base = cpu * Int(CPU_STATE_MAX)
            let user = UInt64(info[base + Int(CPU_STATE_USER)]), system = UInt64(info[base + Int(CPU_STATE_SYSTEM)])
            let nice = UInt64(info[base + Int(CPU_STATE_NICE)]), idle = UInt64(info[base + Int(CPU_STATE_IDLE)])
            busy += user + system + nice
            total += user + system + nice + idle
        }
        return (busy, total)
    }

    /// As Activity Monitor's "Memory Used": app memory, wired and compressed.
    private func usedMemory() -> Double {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let page = Double(vm_kernel_page_size)
        let app = Double(stats.internal_page_count) - Double(stats.purgeable_count)
        return (app + Double(stats.wire_count) + Double(stats.compressor_page_count)) * page
    }

    private func networkBytes() -> (rx: UInt64, tx: UInt64)? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }
        var rx: UInt64 = 0, tx: UInt64 = 0
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let a = p.pointee
            guard let addr = a.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK), let data = a.ifa_data else { continue }
            let name = String(cString: a.ifa_name)
            guard !name.hasPrefix("lo"), (a.ifa_flags & UInt32(IFF_UP)) != 0 else { continue }
            let d = data.assumingMemoryBound(to: if_data.self).pointee
            rx += UInt64(d.ifi_ibytes)
            tx += UInt64(d.ifi_obytes)
        }
        return (rx, tx)
    }
}

// MARK: AI usage

struct UsageWindow: Identifiable, Equatable {
    var id: String { label }
    let label: String
    let percent: Double
    let resetsAt: Date?
}

struct UsageProvider: Identifiable, Equatable {
    let id: String
    let name: String
    var plan: String
    var windows: [UsageWindow]
    var note: String = ""
    var updated: Date?
}

/// Claude's limits as Claude Code's /usage reads them, ChatGPT's as Codex's /status does. Neither is a documented
/// API. Asked every ten minutes, at most every two while the page is open, and never with usage off.
final class AIUsage: ObservableObject {
    @Published private(set) var providers: [UsageProvider] = []
    private var timer: Timer?
    private var asked: Date?
    private let queue = DispatchQueue(label: "cove.usage")
    private let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 10
        c.httpAdditionalHeaders = ["User-Agent": "Glim/0.1"]
        return URLSession(configuration: c)
    }()

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { [weak self] _ in self?.refresh(force: false) }
        refresh(force: false)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        providers = []
    }

    /// `force`: the page opened; then at most every two minutes.
    func refresh(force: Bool) {
        guard Settings.shared.usage else { return }
        if force, let asked, Date().timeIntervalSince(asked) < 120 { return }
        asked = Date()
        Task {
            async let claude = readClaude()
            async let codex = readCodex()
            let found = await [claude, codex].compactMap { $0 }
            await MainActor.run { self.providers = found }
            await MainActor.run { self.warnIfNeeded(found) }
        }
    }

    var onWarn: ((UsageProvider, UsageWindow) -> Void)?
    private var warned: Set<String> = []

    private func warnIfNeeded(_ found: [UsageProvider]) {
        for p in found {
            for w in p.windows {
                let key = "\(p.id)\(w.label)\(w.percent >= 95 ? 95 : 80)\(w.resetsAt?.timeIntervalSince1970 ?? 0)"
                if w.percent >= 80, !warned.contains(key) {
                    warned.insert(key)
                    onWarn?(p, w)
                }
            }
        }
    }

    // MARK: Claude

    /// Claude Code keeps its sign-in in the Keychain on macOS ("Claude Code-credentials"); older versions in
    /// ~/.claude/.credentials.json. macOS asks once whether Cove may read it.
    private func claudeSignIn() -> [String: Any]? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "Claude Code-credentials",
                                    kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] { return json }
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/.credentials.json")
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private func readClaude() async -> UsageProvider? {
        guard Settings.shared.usageClaude, let signIn = claudeSignIn(), let oauth = signIn["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String else { return nil }
        var p = UsageProvider(id: "claude", name: "Claude", plan: Self.claudePlan(oauth["subscriptionType"] as? String ?? ""), windows: [])
        if let expires = oauth["expiresAt"] as? Double, expires / 1000 < Date().timeIntervalSince1970 {
            p.note = "Open Claude Code to refresh its sign-in"
            return p
        }
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        guard let (data, response) = try? await session.data(for: request) else { p.note = "Offline"; return p }
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            p.note = (response as? HTTPURLResponse)?.statusCode == 401 ? "Sign in again with Claude Code" : "Claude didn't answer"
            return p
        }
        p.windows = Self.claudeWindows(json)
        p.updated = Date()
        return p
    }

    static func claudePlan(_ kind: String) -> String {
        switch kind.lowercased() {
        case "pro": "Pro"
        case "max": "Max"
        case "team": "Team"
        case "enterprise": "Enterprise"
        default: kind.capitalized
        }
    }

    static func claudeWindows(_ json: [String: Any]) -> [UsageWindow] {
        if let limits = json["limits"] as? [[String: Any]] {
            return limits.compactMap { l in
                guard let percent = l["percent"] as? Double else { return nil }
                let kind = l["group"] as? String ?? l["kind"] as? String ?? ""
                var label = kind == "session" ? "5 hours" : kind.hasPrefix("weekly") ? "Week" : kind.capitalized
                if let model = ((l["scope"] as? [String: Any])?["model"] as? [String: Any])?["display_name"] as? String, !model.isEmpty {
                    label += " · \(model)"
                }
                return UsageWindow(label: label, percent: percent, resetsAt: (l["resets_at"] as? String).flatMap(iso))
            }
        }
        return [("five_hour", "5 hours"), ("seven_day", "Week"), ("seven_day_opus", "Week · Opus")].compactMap { key, label in
            guard let w = json[key] as? [String: Any], let percent = w["utilization"] as? Double else { return nil }
            return UsageWindow(label: label, percent: percent, resetsAt: (w["resets_at"] as? String).flatMap(iso))
        }
    }

    private static func iso(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.date(from: s) ?? ISO8601DateFormatter().date(from: s)
    }

    // MARK: ChatGPT (Codex)

    private func readCodex() async -> UsageProvider? {
        let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex/auth.json")
        guard Settings.shared.usageCodex, let data = try? Data(contentsOf: file),
              let auth = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tokens = auth["tokens"] as? [String: Any], let token = tokens["access_token"] as? String else { return nil }
        var p = UsageProvider(id: "codex", name: "ChatGPT", plan: "", windows: [])
        var request = URLRequest(url: URL(string: "https://chatgpt.com/backend-api/wham/usage")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let account = tokens["account_id"] as? String { request.setValue(account, forHTTPHeaderField: "ChatGPT-Account-Id") }
        guard let (body, response) = try? await session.data(for: request) else { p.note = "Offline"; return p }
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] else {
            p.note = "Open Codex to refresh its sign-in"
            return p
        }
        p.plan = Self.codexPlan(json["plan_type"] as? String ?? "")
        let limits = json["rate_limit"] as? [String: Any] ?? [:]
        p.windows = ["primary_window", "secondary_window"].compactMap { key in
            guard let w = limits[key] as? [String: Any], let percent = w["used_percent"] as? Double else { return nil }
            let minutes = (w["limit_window_seconds"] as? Double ?? 0) / 60
            let label = minutes >= 10_000 ? "Week" : minutes >= 60 ? "\(Int(minutes / 60)) hours" : "\(Int(minutes)) min"
            return UsageWindow(label: label, percent: percent, resetsAt: (w["reset_at"] as? Double).map { Date(timeIntervalSince1970: $0) })
        }
        p.updated = Date()
        return p
    }

    static func codexPlan(_ plan: String) -> String {
        switch plan.lowercased() {
        case "prolite", "pro_lite": "Pro"
        case "pro": "Pro (More)"
        case "promax", "pro_max": "Pro (Max)"
        case "": ""
        default: plan.capitalized
        }
    }
}
