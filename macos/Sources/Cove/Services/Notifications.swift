// SPDX-License-Identifier: GPL-3.0-or-later
// Other apps' notifications, brought to Glim. macOS does not hand them to apps, so Glim reads the notification
// database the system keeps (it needs Full Disk Access, which the user gives once). The file is watched, not
// polled: nothing runs until the system writes a new notification. Reading stays on this Mac.

import AppKit
import SQLite3

struct InboxItem: Identifiable, Equatable {
    let id: Int64
    let bundle: String
    let app: String
    let title: String
    let body: String
    let date: Date

    /// From a mail app (or a Gmail/Outlook web app), so it can be read in the Email section.
    var isMail: Bool { NotificationReader.isMail(bundle: bundle, app: app) }
}

/// Silencing the notch for other apps' notifications: everything for a while, or one app for good. Muted ones still
/// land in the Inbox, they only stop popping out of the notch and making a sound.
final class NotificationMute: ObservableObject {
    static let shared = NotificationMute()
    private let defaults = UserDefaults.standard

    /// Everything is muted until this moment (distantFuture: until unmuted).
    @Published private(set) var until: Date? {
        didSet { defaults.set(until?.timeIntervalSince1970 ?? 0, forKey: "muteUntil") }
    }
    @Published private(set) var apps: [String] {
        didSet { defaults.set(apps, forKey: "mutedApps") }
    }
    /// Mail alone, for when the rest should still come through.
    @Published var mail: Bool {
        didSet { defaults.set(mail, forKey: "muteMail") }
    }

    private init() {
        let t = defaults.double(forKey: "muteUntil")
        until = t > Date().timeIntervalSince1970 ? Date(timeIntervalSince1970: t) : nil
        apps = defaults.stringArray(forKey: "mutedApps") ?? []
        mail = defaults.bool(forKey: "muteMail")
    }

    var allMuted: Bool {
        if let until, until > .now { return true }
        return false
    }

    func isMuted(_ item: InboxItem) -> Bool {
        allMuted || apps.contains(item.bundle) || (mail && item.isMail)
    }

    func mute(for minutes: Int?) {
        until = minutes.map { Date().addingTimeInterval(Double($0) * 60) } ?? .distantFuture
    }

    func untilTomorrow() {
        until = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Calendar.current.date(byAdding: .day, value: 1, to: .now)!)
    }

    func unmute() { until = nil }

    func toggle(app bundle: String) {
        if apps.contains(bundle) { apps.removeAll { $0 == bundle } } else { apps.append(bundle) }
    }

    var label: String {
        guard let until, until > .now else { return "" }
        return until == .distantFuture ? "Muted until you unmute" : "Muted until " + until.formatted(date: .omitted, time: .shortened)
    }
}

final class NotificationReader: ObservableObject {
    @Published private(set) var items: [InboxItem] = []
    /// nil until tried; false when the system refuses the file.
    @Published private(set) var access: Bool?
    var onNew: ((InboxItem) -> Void)?

    private var watch: DispatchSourceFileSystemObject?
    private var fallback: Timer?
    private var lastId: Int64 = -1
    private var pending = false
    private let queue = DispatchQueue(label: "glim.notifications", qos: .utility)

    private static var folder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Group Containers/group.com.apple.usernoted/db2", isDirectory: true)
    }

    func apply() {
        if Settings.shared.glimNotifications { start() } else { stop() }
    }

    private func start() {
        guard watch == nil, fallback == nil else { return }
        read(first: true)
        let fd = open(Self.folder.appendingPathComponent("db-wal").path, O_EVTONLY)
        if fd >= 0 {
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .extend], queue: queue)
            source.setEventHandler { [weak self] in self?.changed() }
            source.setCancelHandler { close(fd) }
            source.resume()
            watch = source
        } else {
            // No readable log to watch (no access yet): look again every half minute until there is.
            fallback = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                guard let self else { return }
                self.fallback?.invalidate(); self.fallback = nil
                self.start()
            }
        }
    }

    func stop() {
        watch?.cancel(); watch = nil
        fallback?.invalidate(); fallback = nil
    }

    /// Writes come in bursts; one read a moment after the last.
    private func changed() {
        guard !pending else { return }
        pending = true
        queue.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.pending = false
            self?.read(first: false)
        }
    }

    private func read(first: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            // A copy, so reading never fights the system's own writes (the log is in WAL mode).
            let temp = FileManager.default.temporaryDirectory.appendingPathComponent("glim-notes-\(getpid())", isDirectory: true)
            try? FileManager.default.removeItem(at: temp)
            do {
                try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
                for name in ["db", "db-wal", "db-shm"] {
                    let src = Self.folder.appendingPathComponent(name)
                    if FileManager.default.fileExists(atPath: src.path) || name == "db" {
                        try FileManager.default.copyItem(at: src, to: temp.appendingPathComponent(name))
                    }
                }
            } catch {
                DispatchQueue.main.async { self.access = false }
                return
            }
            defer { try? FileManager.default.removeItem(at: temp) }
            var db: OpaquePointer?
            guard sqlite3_open_v2(temp.appendingPathComponent("db").path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { sqlite3_close(db); return }
            defer { sqlite3_close(db) }
            var found: [InboxItem] = []
            var statement: OpaquePointer?
            let sql = "SELECT r.rec_id, a.identifier, r.data, r.delivered_date FROM record r JOIN app a ON a.app_id = r.app_id ORDER BY r.rec_id DESC LIMIT 60"
            if sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK {
                while sqlite3_step(statement) == SQLITE_ROW {
                    let id = sqlite3_column_int64(statement, 0)
                    let bundle = sqlite3_column_text(statement, 1).map { String(cString: $0) } ?? ""
                    guard let blob = sqlite3_column_blob(statement, 2) else { continue }
                    let data = Data(bytes: blob, count: Int(sqlite3_column_bytes(statement, 2)))
                    guard let item = Self.item(id: id, bundle: bundle, data: data, delivered: sqlite3_column_double(statement, 3)) else { continue }
                    found.append(item)
                }
            }
            sqlite3_finalize(statement)
            DispatchQueue.main.async {
                self.access = true
                let newest = found.map(\.id).max() ?? 0
                if self.lastId < 0 {
                    self.lastId = newest   // what was already there stays quiet
                } else {
                    let fresh = found.filter { $0.id > self.lastId && $0.bundle != Bundle.main.bundleIdentifier }.sorted { $0.id < $1.id }
                    self.lastId = max(self.lastId, newest)
                    for item in fresh { self.onNew?(item) }
                }
                if self.items.map(\.id) != found.map(\.id) { self.items = found.filter { $0.bundle != Bundle.main.bundleIdentifier } }
            }
        }
    }

    /// One row of the log: a binary plist whose `req` holds the title, subtitle and body.
    private static func item(id: Int64, bundle: String, data: Data, delivered: Double) -> InboxItem? {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let req = plist["req"] as? [String: Any] else { return nil }
        let title = (req["titl"] as? String) ?? ""
        let subtitle = (req["subt"] as? String) ?? ""
        let body = (req["body"] as? String) ?? ""
        guard !(title.isEmpty && body.isEmpty) else { return nil }
        let heading = [title, subtitle].filter { !$0.isEmpty }.joined(separator: " · ")
        return InboxItem(id: id, bundle: bundle, app: appName(bundle), title: heading, body: body,
                         date: Date(timeIntervalSinceReferenceDate: delivered))
    }

    private static let mailBundles: Set<String> = [
        "com.apple.mail", "com.microsoft.Outlook", "com.readdle.smartemail-Mac", "com.airmailapp.airmail2", "it.bloop.airmail2",
        "ch.protonmail.desktop", "com.superhuman.electron", "com.freron.MailMate", "com.mimestream.Mimestream", "com.google.Gmail",
    ]

    static func isMail(bundle: String, app: String) -> Bool {
        if mailBundles.contains(bundle) { return true }
        let name = app.lowercased()
        return name.contains("mail") || name.contains("outlook") || name.contains("superhuman")
    }

    static func appName(_ bundle: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundle.split(separator: ".").last.map(String.init)?.capitalized ?? bundle
    }

    static func icon(_ bundle: String) -> NSImage? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    static func openFullDiskAccess() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }

    static func openNotificationSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
    }
}
