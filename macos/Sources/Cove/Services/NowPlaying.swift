// SPDX-License-Identifier: GPL-3.0-or-later
// What is playing, from any player. macOS has no public API for it. Three sources, best first:
// 1. MediaRemote through /usr/bin/perl (Helper/CoveMedia.m): every app, browsers too, on every macOS Cove runs on.
//    From macOS 15.4 MediaRemote answers only processes Apple entitles, and perl is one.
// 2. Spotify's and Music's own announcements (distributed notifications): no permission needed.
// 3. AppleScript to Spotify and Music, for the position and the cover (Automation, asked once by macOS).

import AppKit
import Combine
import Foundation

struct Track: Equatable {
    var title: String
    var artist: String
    var album: String
    var duration: Double
    var elapsed: Double
    var playing: Bool
    /// The player's name, as the island says it ("Spotify", "Safari").
    var app: String
    var artwork: NSImage?
    /// When `elapsed` was read, so the position moves on between reads.
    var readAt: Date = .now

    var position: Double {
        guard playing else { return elapsed }
        return min(duration > 0 ? duration : .infinity, elapsed + Date().timeIntervalSince(readAt))
    }

    /// The title to show: a video in a browser may have none.
    var shownTitle: String { title.isEmpty ? "Playing in \(app.isEmpty ? "the browser" : app)" : title }

    static func == (a: Track, b: Track) -> Bool {
        a.title == b.title && a.artist == b.artist && a.playing == b.playing && Int(a.elapsed) == Int(b.elapsed)
            && a.app == b.app && (a.artwork == nil) == (b.artwork == nil)
    }
}

final class NowPlaying: ObservableObject {
    @Published private(set) var track: Track?

    private let helper = MediaHelper()
    private var announced: Track?
    private var timer: Timer?
    private let scriptQueue = DispatchQueue(label: "cove.applescript")
    private var scripting = false

    func start() {
        helper.onTrack = { [weak self] _ in self?.choose() }
        helper.start()
        listenToPlayers()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.poll() }
        poll()
    }

    /// The helper's answer while it runs; otherwise what Spotify or Music last said.
    private func choose() {
        let fromHelper = helper.running ? helper.track : nil
        var next: Track?
        if let h = fromHelper, h.playing { next = h }
        else if let a = announced, a.playing { next = a }
        else { next = fromHelper ?? announced }
        if var n = next, n.artwork == nil, let current = track, current.title == n.title, current.artist == n.artist {
            n.artwork = current.artwork
            next = n
        }
        if next != track { track = next }
    }

    // Spotify and Music announce every change, with no permission asked.
    private func listenToPlayers() {
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: Notification.Name("com.spotify.client.PlaybackStateChanged"), object: nil, queue: .main) { [weak self] note in
            self?.announce(note.userInfo, app: "Spotify", durationInMs: true)
        }
        center.addObserver(forName: Notification.Name("com.apple.Music.playerInfo"), object: nil, queue: .main) { [weak self] note in
            self?.announce(note.userInfo, app: "Music", durationInMs: true)
        }
    }

    private func announce(_ info: [AnyHashable: Any]?, app: String, durationInMs: Bool) {
        guard let info else { return }
        let state = info["Player State"] as? String ?? ""
        if state == "Stopped" {
            if announced?.app == app { announced = nil }
            choose()
            return
        }
        let duration = (info["Duration"] as? Double ?? info["Total Time"] as? Double ?? 0) / (durationInMs ? 1000 : 1)
        var next = Track(title: info["Name"] as? String ?? "", artist: info["Artist"] as? String ?? "",
                         album: info["Album"] as? String ?? "", duration: duration,
                         elapsed: info["Playback Position"] as? Double ?? announced?.position ?? 0,
                         playing: state == "Playing", app: app, artwork: nil)
        if let old = announced, old.title == next.title, old.artist == next.artist { next.artwork = old.artwork }
        announced = next
        choose()
        if next.artwork == nil { fetchArtwork(for: next, trackID: info["Track ID"] as? String) }
    }

    /// Asks Spotify or Music for the exact position (and a missing cover) now and then; AppleScript is slow-ish, so
    /// one question at a time, off the main thread.
    private func poll() {
        guard !scripting else { return }
        // With the helper running, AppleScript is only for a cover Spotify or Music announced without one.
        guard !helper.running || (announced != nil && announced?.artwork == nil) else { return }
        scripting = true
        scriptQueue.async { [weak self] in
            let read = Scripted.read()
            DispatchQueue.main.async {
                guard let self else { return }
                self.scripting = false
                if let read {
                    var read = read
                    if read.artwork == nil, let old = self.announced, old.title == read.title { read.artwork = old.artwork }
                    self.announced = read
                } else if let a = self.announced, Scripted.running(a.app) == false {
                    self.announced = nil
                }
                self.choose()
            }
        }
    }

    // Spotify's cover from its public oEmbed page when AppleScript is not allowed.
    private func fetchArtwork(for track: Track, trackID: String?) {
        guard track.app == "Spotify", let trackID,
              let url = URL(string: "https://open.spotify.com/oembed?url=\(trackID)") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data, let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let thumb = (json["thumbnail_url"] as? String).flatMap(URL.init(string:)),
                  let image = (try? Data(contentsOf: thumb)).flatMap(NSImage.init(data:)) else { return }
            DispatchQueue.main.async {
                guard let self, self.announced?.title == track.title else { return }
                self.announced?.artwork = image
                self.choose()
            }
        }.resume()
    }

    /// For --snapshot only.
    func preview(_ track: Track) { self.track = track }

    func playPause() { command(.togglePlayPause) }
    func next() { command(.next) }
    func previous() { command(.previous) }

    private func command(_ c: MediaHelper.Command) {
        let app = track?.app
        if let app, Scripted.running(app) == true {
            scriptQueue.async { Scripted.send(c, app: app) }
        } else if !helper.send(c) {
            scriptQueue.async { Scripted.send(c, app: nil) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.poll() }
    }
}

/// /usr/bin/perl running Helper/CoveMedia.dylib's cove_stream: one JSON line per change.
final class MediaHelper {
    enum Command: Int { case play = 0, pause = 1, togglePlayPause = 2, next = 4, previous = 5 }

    private(set) var track: Track?
    private(set) var running = false
    var onTrack: ((Track?) -> Void)?
    private var process: Process?
    private var buffer = Data()
    private var artwork: (key: String, image: NSImage)?
    private var failures = 0

    private static let loader = """
    use DynaLoader; my $l = DynaLoader::dl_load_file($ARGV[0], 0) or die DynaLoader::dl_error(); \
    my $s = DynaLoader::dl_find_symbol($l, $ARGV[1]) or die DynaLoader::dl_error(); \
    DynaLoader::dl_install_xsub("main::f", $s); f();
    """

    static var library: URL? {
        if let path = ProcessInfo.processInfo.environment["COVE_MEDIA_HELPER"] { return URL(fileURLWithPath: path) }
        let inApp = Bundle.main.bundleURL.appendingPathComponent("Contents/Frameworks/CoveMedia.dylib")
        return FileManager.default.fileExists(atPath: inApp.path) ? inApp : nil
    }

    func start() {
        guard let library = MediaHelper.library, FileManager.default.isExecutableFile(atPath: "/usr/bin/perl") else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = ["-e", MediaHelper.loader, library.path, "cove_stream"]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        out.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            DispatchQueue.main.async { self?.receive(data) }
        }
        p.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.running = false
                self.track = nil
                self.onTrack?(nil)
                // Back again after a pause, less often each time it fails.
                self.failures += 1
                guard self.failures < 8 else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(self.failures * 3)) { self.start() }
            }
        }
        do {
            try p.run()
            process = p
            running = true
        } catch {
            running = false
        }
    }

    private func receive(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 0x0a) {
            let line = buffer[buffer.startIndex..<end]
            buffer.removeSubrange(buffer.startIndex...end)
            guard let json = try? JSONSerialization.jsonObject(with: line) as? [String: Any], json["error"] == nil else { continue }
            failures = 0
            track = parse(json)
            onTrack?(track)
        }
    }

    private func parse(_ j: [String: Any]) -> Track? {
        guard let title = j["title"] as? String else { return nil }
        let artist = j["artist"] as? String ?? ""
        if let b64 = j["artwork"] as? String, let data = Data(base64Encoded: b64), let image = NSImage(data: data) {
            artwork = (title + "\u{1f}" + artist, image)
        }
        let art = artwork?.key == title + "\u{1f}" + artist ? artwork?.image : nil
        let stamp = (j["timestamp"] as? Double).map { Date(timeIntervalSince1970: $0) } ?? .now
        return Track(title: title, artist: artist, album: j["album"] as? String ?? "",
                     duration: j["duration"] as? Double ?? 0, elapsed: j["elapsed"] as? Double ?? 0,
                     playing: (j["rate"] as? Double ?? 0) > 0, app: MediaHelper.appName(j["bundle"] as? String ?? ""),
                     artwork: art, readAt: stamp)
    }

    /// The app a bundle belongs to: a browser's media helper ("com.apple.WebKit.GPU") is its browser.
    static func appName(_ bundle: String) -> String {
        if bundle.hasPrefix("com.apple.WebKit") { return "Safari" }
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        if let app = apps.first(where: { $0.bundleIdentifier == bundle }) ?? apps.first(where: { bundle.hasPrefix(($0.bundleIdentifier ?? "\u{0}") + ".") }) {
            return app.localizedName ?? ""
        }
        return ""
    }

    /// Whether the command went this way.
    func send(_ command: Command) -> Bool {
        guard running, let library = MediaHelper.library else { return false }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = ["-e", MediaHelper.loader, library.path, "cove_send"]
        p.environment = ["COVE_MEDIA_COMMAND": String(command.rawValue)]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        return (try? p.run()) != nil
    }

    func stop() { process?.terminate() }
}

/// Music and Spotify asked with AppleScript (Automation permission, asked once by macOS). Called on one queue only.
enum Scripted {
    private static let players = ["Spotify": "com.spotify.client", "Music": "com.apple.Music"]

    /// Whether the player named `app` runs; nil for an app Cove does not script.
    static func running(_ app: String) -> Bool? {
        guard let bundle = players[app] else { return nil }
        return !NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty
    }

    static func read() -> Track? {
        var paused: Track?
        for app in ["Spotify", "Music"] where running(app) == true {
            let durationScale = app == "Spotify" ? "/ 1000" : ""
            // AppleScript has no \u escapes: the fields are split by the character with code 31.
            let source = """
            tell application "\(app)"
                if player state is stopped then return ""
                set sep to character id 31
                set t to current track
                return (name of t) & sep & (artist of t) & sep & (album of t) & sep & ((duration of t) \(durationScale) as text) & sep & (player position as text) & sep & ((player state is playing) as text)
            end tell
            """
            guard let out = run(source), !out.isEmpty else { continue }
            let p = out.components(separatedBy: "\u{1f}")
            guard p.count == 6 else { continue }
            let number = { (s: String) in Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }
            var track = Track(title: p[0], artist: p[1], album: p[2], duration: number(p[3]), elapsed: number(p[4]),
                              playing: p[5] == "true", app: app, artwork: nil)
            track.artwork = artwork(app)
            if track.playing { return track }
            paused = paused ?? track
        }
        return paused
    }

    private static var artCache: (key: String, image: NSImage?)?

    private static func artwork(_ app: String) -> NSImage? {
        if app == "Spotify" {
            guard let link = run("tell application \"Spotify\" to return artwork url of current track"),
                  let url = URL(string: link), url.scheme == "https" else { return nil }
            if let artCache, artCache.key == link { return artCache.image }
            let image = (try? Data(contentsOf: url)).flatMap(NSImage.init(data:))
            artCache = (link, image)
            return image
        }
        let script = NSAppleScript(source: "tell application \"Music\" to return raw data of artwork 1 of current track")
        var error: NSDictionary?
        let data = script?.executeAndReturnError(&error).data
        return data.flatMap(NSImage.init(data:))
    }

    static func send(_ command: MediaHelper.Command, app: String?) {
        let app = app ?? players.keys.first { running($0) == true }
        guard let app else { return }
        let verb = switch command {
        case .play: "play"
        case .pause: "pause"
        case .togglePlayPause: "playpause"
        case .next: "next track"
        case .previous: "previous track"
        }
        _ = run("tell application \"\(app)\" to \(verb)")
    }

    @discardableResult
    static func run(_ source: String) -> String? {
        var error: NSDictionary?
        return NSAppleScript(source: source)?.executeAndReturnError(&error).stringValue
    }
}
