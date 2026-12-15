// SPDX-License-Identifier: GPL-3.0-or-later
// `Cove --snapshot <folder>`: renders the island in each state to PNG files, for checking the design and for the
// website's pictures, without opening a window or needing Screen Recording. Uses plausible sample data.

import AppKit
import SwiftUI

enum Snapshot {
    @MainActor
    static func run(to folder: String) -> Never {
        let out = URL(fileURLWithPath: folder, isDirectory: true)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        CoveType.register()
        let geometry = IslandGeometry()
        geometry.notch = NotchMetrics(width: 200, height: 32, hardware: true)
        let states: [(String, (IslandModel) -> Void)] = [
            ("closed", { _ in }),
            ("alert-volume", { $0.preview(alert: IslandAlert(kind: "volume", symbol: "speaker.wave.2", title: "Volume", level: 0.62)) }),
            ("alert-charging", { $0.preview(alert: IslandAlert(kind: "charging", symbol: "bolt", title: "Charging", detail: "57%", level: 0.57, tone: Tokens.good)) }),
            ("alert-bottle", { $0.preview(alert: IslandAlert(kind: "bottle", symbol: "envelope", title: "Export the app icons before standup", detail: "A bottle washed up · from you, earlier", tone: Tokens.info, glim: .curious, big: true, snoozeText: "x")) }),
            ("open-home", { $0.open = true; $0.page = .home }),
            ("open-focus", { $0.open = true; $0.page = .timer }),
            ("open-tasks", { $0.open = true; $0.page = .tasks }),
            ("open-calendar", { $0.open = true; $0.page = .calendar }),
            ("open-timeline", { $0.open = true; $0.page = .calendar; $0.calendar.viewMode = "timeline" }),
            ("open-calendar-marks", { $0.open = true; $0.page = .calendar; $0.calendar.focus = Calendar.current.startOfDay(for: .now.addingTimeInterval(86400)) }),
            ("open-devices", { $0.open = true; $0.page = .devices }),
            ("open-harbor", { $0.open = true; $0.page = .harbor }),
            ("open-agents", { $0.open = true; $0.page = .agents }),
            ("open-system", { $0.open = true; $0.page = .system }),
            ("open-apps", { $0.open = true; $0.page = .apps }),
            ("open-usage", { $0.open = true; $0.page = .usage }),
            ("open-today", { $0.open = true; $0.page = .today }),
            ("open-weather", { $0.open = true; $0.page = .weather }),
            ("open-notes", { $0.open = true; $0.page = .notes }),
            ("open-shelf", { $0.open = true; $0.page = .files }),
            ("open-glim", { $0.open = true; $0.page = .glim }),
            ("open-eyes", { $0.open = true; $0.page = .eyes }),
            ("open-pill", { $0.open = true; $0.page = .pill }),
            ("open-shelf-full", { $0.tray = [URL(fileURLWithPath: "/System/Applications/Notes.app"), URL(fileURLWithPath: "/etc/hosts")]; $0.open = true; $0.page = .files }),
            ("alert-notification", { $0.preview(alert: IslandAlert(kind: "notification", symbol: "bell", title: "Rani", detail: "are we still on for 3? I can move it to 4 if you need more time, just tell me and I will book the room.", bundle: "net.whatsapp.WhatsApp", source: "WhatsApp")) }),
            ("open-inbox", { $0.open = true; $0.page = .inbox }),
            ("open-prompter", { $0.open = true; $0.page = .prompter }),
            ("alert-glim", { $0.preview(alert: IslandAlert(kind: "glim", symbol: "sparkles", title: "Bring an umbrella", detail: "Moderate rain likely from 20:00 (4 of 6 forecasts)", glim: .rainy)) }),
            ("open-music", { $0.previewSong(); $0.open = true; $0.page = .music }),
            ("closed-lyrics", { $0.previewSong(); $0.followLyrics() }),
            ("alert-digest", { $0.preview(alert: IslandAlert(kind: "digest", symbol: "sparkles", title: "Welcome back", detail: "You were away 2 h 10 min", glim: .curious, big: true, lines: [
                DigestLine(symbol: "arrow.right.circle.fill", text: "Start with: Send the invoice", detail: "Deadline was due 17:00", tone: Accent.now),
                DigestLine(symbol: "calendar", text: "Design review", detail: "Starts in 12 min · 10:00", tone: Accent.now),
                DigestLine(symbol: "calendar.badge.clock", text: "Standup", detail: "Missed · 09:00", tone: Tokens.warn),
                DigestLine(symbol: "bell", text: "5 new notifications", detail: "Mail, WhatsApp · 2 email"),
                DigestLine(symbol: "checklist", text: "3 to-dos open"),
            ])) }),
            ("alert-reminder", { $0.preview(alert: IslandAlert(kind: "reminder", symbol: "bell", title: "Drink some water", detail: "Reminder · 15:30", glim: .drink, big: true, snoozeText: "Drink some water")) }),
            ("alert-agent", { $0.preview(alert: IslandAlert(kind: "agent_asks", symbol: "terminal", title: "Claude Code asks", detail: "Bash · shop", tone: Tokens.warn)) }),
        ]
        for (name, setup) in states {
            let model = IslandModel()
            model.previewData()
            setup(model)
            let view = IslandRoot().environmentObject(model).environmentObject(geometry)
                .frame(width: IslandController.canvas.width, height: IslandController.canvas.height)
                .background(Color(hex: "#3A4A55"))
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? png.write(to: out.appendingPathComponent("\(name).png"))
                print("wrote \(name).png")
            }
        }
        // Glim in every mood.
        let sheet = VStack(alignment: .leading, spacing: 16) {
            ForEach(0..<4, id: \.self) { row in
                HStack(spacing: 16) {
                    ForEach(GlimMood.allCases.dropFirst(row * 6).prefix(6)) { mood in
                        VStack(spacing: 6) {
                            GlimView(mood: mood, scale: 5, still: true)
                            Text(mood.label).font(CoveType.ui(Tokens.Size.sm)).foregroundStyle(Tokens.textSecondary)
                        }
                        .frame(width: 136)
                    }
                }
            }
        }
        .padding(24).background(Color.black)
        let sheetRenderer = ImageRenderer(content: sheet)
        sheetRenderer.scale = 2
        if let image = sheetRenderer.nsImage, let tiff = image.tiffRepresentation,
           let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: out.appendingPathComponent("glim.png"))
            print("wrote glim.png")
        }
        // Every shape, in its own colours and in Cove's.
        for (name, color) in [("bots-natural", BotCatalog.natural), ("bots-cloud", "cloud"), ("bots-teal", "teal")] {
            let grid = VStack(spacing: 12) {
                ForEach(0..<5, id: \.self) { row in
                    HStack(spacing: 12) {
                        ForEach(BotCatalog.shapes.dropFirst(row * 5).prefix(5)) { shape in
                            VStack(spacing: 4) {
                                BotFace(shape: shape.id, color: shape.natural == nil && color == BotCatalog.natural ? "cloud" : color,
                                        expression: row % 2 == 0 ? .attentive : .happy, size: 64, alive: false)
                                Text(shape.label).font(CoveType.ui(Tokens.Size.sm)).foregroundStyle(Tokens.textSecondary)
                            }
                            .frame(width: 96)
                        }
                    }
                }
            }
            .padding(24).background(Color.black)
            let renderer = ImageRenderer(content: grid)
            renderer.scale = 2
            if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
               let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                try? png.write(to: out.appendingPathComponent("\(name).png"))
                print("wrote \(name).png")
            }
        }
        exit(0)
    }
}

enum GlimExport {
    /// `Cove --export-glim <file>`: every mood as 12 frames a sixth of a second apart, in the website's sprite format
    /// (one letter a colour, "." for empty), so the site draws the very same Glim.
    static func run(to path: String) -> Never {
        var palette: [String: String] = [:]
        var letters: [String: Character] = [:]
        let alphabet = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        var moods: [[String: Any]] = []
        for mood in GlimMood.allCases {
            var frames: [[String]] = []
            for i in 0..<12 {
                var grid = Array(repeating: Array(repeating: Character("."), count: GlimArt.side), count: GlimArt.side)
                for c in GlimArt.cells(mood: mood, t: 1.0 + Double(i) / 6, look: .zero, tint: mood.tint ?? Tokens.accent) {
                    guard c.x >= 0, c.y >= 0, c.x < GlimArt.side, c.y < GlimArt.side else { continue }
                    let hex = c.color.hex
                    let letter = letters[hex] ?? {
                        let l = alphabet[letters.count % alphabet.count]
                        letters[hex] = l
                        palette[String(l)] = hex
                        return l
                    }()
                    grid[c.y][c.x] = letter
                }
                frames.append(grid.map { String($0) })
            }
            moods.append(["name": mood.rawValue, "label": mood.label, "frames": frames])
        }
        let json: [String: Any] = ["$comment": "Written by `Cove --export-glim` from macos/Sources/Cove/Design/Glim.swift. Do not edit by hand.",
                                   "size": GlimArt.side, "palette": palette, "moods": moods]
        let data = try! JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        try! data.write(to: URL(fileURLWithPath: path))
        print("wrote \(path): \(moods.count) moods, \(palette.count) colours")
        exit(0)
    }
}

extension IslandModel {
    func preview(alert: IslandAlert) { setAlertForPreview(alert) }

    /// A made-up song 1:24 in, with made-up synced words.
    func previewSong() {
        nowPlaying.preview(Track(title: "Low Tide", artist: "Harbour Lights", album: "Night Ferry", duration: 221, elapsed: 84,
                                 playing: true, app: "Spotify", artwork: nil, readAt: .now))
        let words = ["Lanterns on the water", "We drift where the harbour sleeps", "Count the boats till morning",
                     "Salt in the evening air", "Nobody calls us home", "So we stay a little longer"]
        lyrics.preview(words.enumerated().map { LyricLine(time_ms: Int64(70_000 + $0.offset * 8_000), text: $0.element) })
    }
}
