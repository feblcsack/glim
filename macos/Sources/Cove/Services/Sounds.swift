// SPDX-License-Identifier: GPL-3.0-or-later
// Cove's little sounds, after Lumi's: a tick for a tap, a soft click per key typed in the island, a whoosh for a
// swipe, a rise as the island opens and a fall as it closes, Glim's chirps. All made here as short WAVs at launch
// (no sound files), kept in a few prepared players each so fast typing never waits, and silent when Sounds is off.

import AVFoundation
import Foundation

enum Sound: String, CaseIterable {
    case tap, toggleOn, toggleOff, type, swipe, open, close, pop, success, hello, happy, sad, alert, alarm, glimCall
}

enum Sounds {
    private static let rate = 44_100.0
    private static var players: [Sound: [AVAudioPlayer]] = [:]
    private static var next: [Sound: Int] = [:]
    private static var lastType = Date.distantPast

    /// Makes every sound once, off the main thread; play() before then is simply quiet.
    static func prepare() {
        let pack = Settings.shared.soundPack
        DispatchQueue.global(qos: .utility).async {
            var made: [Sound: [AVAudioPlayer]] = [:]
            for sound in Sound.allCases {
                let copies = sound == .type ? 4 : 2
                made[sound] = (0..<copies).compactMap { i in
                    let p = try? AVAudioPlayer(data: wav(room(samples(sound, variant: i, pack: pack), wet: sound == .type || sound == .tap ? 0.0 : 0.22)))
                    p?.prepareToPlay()
                    return p
                }
            }
            DispatchQueue.main.async { players = made }
        }
    }

    static func play(_ sound: Sound) {
        let settings = Settings.shared
        guard let list = players[sound], !list.isEmpty else { return }
        // Each kind has its own switch; the alarm and Glim's call have none here: they sound for reminders always.
        switch sound {
        case .type: guard settings.keyboardSounds else { return }
        case .pop, .alert: guard settings.messageSound else { return }
        case .open, .close: guard settings.soundOpen else { return }
        case .hello, .happy, .sad: guard settings.soundGlim else { return }
        case .alarm, .glimCall: break
        default: guard settings.soundTaps else { return }
        }
        if sound == .type {
            // A key held down repeats faster than a sound can be heard: one click per 35 ms at most.
            guard Date().timeIntervalSince(lastType) > 0.035 else { return }
            lastType = .now
        }
        let i = (next[sound] ?? 0) % list.count
        next[sound] = i + 1
        let player = list[sound == .type ? Int.random(in: 0..<list.count) : i]
        // The alarm and her call are meant to be heard: never quieter than half volume.
        let loud = sound == .alarm || sound == .glimCall
        player.volume = Float(loud ? max(ReminderCenter.shared.prefs.volume, 0.3) : settings.soundVolume) * level(sound)
        player.currentTime = 0
        player.play()
    }

    /// The sound for a reminder or a warning, as the Reminders setting says: her voice, a repeating bell, or none.
    static func ring(_ kind: String) {
        // Not behind the interface sounds' switches: a reminder you cannot hear is no reminder.
        switch ReminderCenter.shared.prefs.alarm {
        case "chime": play(.alarm)
        case "off": break
        default: play(.glimCall)
        }
    }

    private static func level(_ sound: Sound) -> Float {
        switch sound {
        case .type: 0.35
        case .tap, .toggleOn, .toggleOff: 0.45
        case .swipe: 0.5
        case .alarm, .glimCall: 0.9
        default: 0.6
        }
    }

    // MARK: Making them

    private static func samples(_ sound: Sound, variant: Int, pack: String) -> [Double] {
        switch (sound, pack) {
        case (.type, "mech"):
            // A switch: a tick on the way down and a lower thock under it.
            let v = variant % 4
            return mix(click(length: 0.012, cutoff: [3800, 4400, 3400, 4100][v], seed: UInt64(v + 7)), thock(freq: [150, 165, 140, 158][v]), 0.7)
        case (.type, "bubble"): return glide(from: 700 + Double(variant % 4) * 90, to: 1300 + Double(variant % 4) * 110, length: 0.05)
        case (.type, "press"): return thock(freq: [110, 120, 104, 116][variant % 4])
        case (.tap, "mech"): return mix(click(length: 0.012, cutoff: 3600, seed: 3), thock(freq: 170), 0.6)
        case (.tap, "bubble"): return glide(from: 640, to: 1180, length: 0.06)
        case (.tap, "press"): return thock(freq: 125)
        default: break
        }
        switch sound {
        case .tap: return tone([(1760, 0.028)], shape: .pluck)
        case .toggleOn: return tone([(1320, 0.03), (1760, 0.035)], shape: .pluck)
        case .toggleOff: return tone([(1320, 0.03), (990, 0.035)], shape: .pluck)
        case .type:
            // Four keys, each a hair different, so typing does not sound like a machine gun.
            return click(length: 0.016, cutoff: [2600, 3200, 2200, 2900][variant % 4], seed: UInt64(variant + 1))
        case .swipe: return whoosh(length: 0.16)
        case .open: return tone([(660, 0.05), (990, 0.09)], shape: .bell)
        case .close: return tone([(880, 0.05), (587, 0.08)], shape: .bell)
        case .pop: return glide(from: 520, to: 980, length: 0.07)
        case .success: return tone([(784, 0.06), (988, 0.06), (1319, 0.12)], shape: .bell)
        case .hello: return chirp([(988, 0.05), (1319, 0.05), (1175, 0.09)])
        case .happy: return chirp([(880, 0.06), (1320, 0.08)])
        case .sad: return chirp([(660, 0.08), (440, 0.12)])
        case .alert: return chirp([(990, 0.05), (0, 0.03), (990, 0.05)])
        case .alarm:
            // A bell phrase, three times: ding-ding-dong, easy to hear from across the room.
            var one: [Double] = []
            for _ in 0..<3 { one += tone([(1047, 0.16), (1319, 0.16), (1568, 0.34)], shape: .bell) + [Double](repeating: 0, count: Int(rate * 0.18)) }
            return one
        case .glimCall:
            // Glim calling you: a rising 8-bit "hey, hey, heeey".
            return chirp([(988, 0.07), (1319, 0.07), (1760, 0.10), (0, 0.07), (988, 0.07), (1319, 0.07), (1760, 0.10), (0, 0.07), (1319, 0.08), (1760, 0.08), (2093, 0.22)])
        }
    }

    /// A low, short body: a key bottoming out.
    private static func thock(freq: Double) -> [Double] {
        let n = Int(rate * 0.075)
        var out = [Double](repeating: 0, count: n)
        for i in 0..<n {
            let t: Double = Double(i) / rate
            let bend: Double = 1.0 - 1.5 * t
            let wave: Double = sin(2.0 * Double.pi * freq * t * bend)
            let fall: Double = exp(-t * 60.0)
            let rise: Double = min(1.0, Double(i) / 30.0)
            out[i] = wave * fall * rise * 0.9
        }
        return out
    }

    private static func mix(_ a: [Double], _ b: [Double], _ bGain: Double) -> [Double] {
        let n = max(a.count, b.count)
        var out = [Double](repeating: 0, count: n)
        for i in 0..<n {
            let x: Double = i < a.count ? a[i] : 0
            let y: Double = i < b.count ? b[i] * bGain : 0
            out[i] = x + y
        }
        return out
    }

    /// A small room: three soft echoes, so a chime has a tail instead of stopping dead.
    private static func room(_ dry: [Double], wet: Double) -> [Double] {
        guard wet > 0 else { return dry }
        let taps: [(Int, Double)] = [(Int(rate * 0.043), 0.5), (Int(rate * 0.071), 0.35), (Int(rate * 0.113), 0.22), (Int(rate * 0.167), 0.12)]
        var out = dry + [Double](repeating: 0, count: Int(rate * 0.25))
        var low = 0.0
        for (i, x) in dry.enumerated() {
            low += 0.35 * (x - low)
            for (d, g) in taps { out[i + d] += low * g * wet }
        }
        return out
    }

    private enum Shape { case pluck, bell }

    /// Sine notes with a quick attack and an exponential fall: a pluck dies fast, a bell rings a little.
    private static func tone(_ notes: [(Double, Double)], shape: Shape) -> [Double] {
        var out: [Double] = []
        for (freq, length) in notes {
            let n = Int(rate * length)
            let fall = shape == .pluck ? 90.0 : 28.0
            for i in 0..<n {
                let t = Double(i) / rate
                let env = min(1, Double(i) / 80) * exp(-t * fall) * min(1, Double(n - i) / 60)
                let fundamental: Double = sin(2 * .pi * freq * t)
                let octave: Double = 0.25 * sin(4 * .pi * freq * t)
                let shimmer: Double = shape == .bell ? 0.12 * sin(2 * .pi * freq * 2.76 * t) * exp(-t * 20) : 0
                out.append((fundamental + octave + shimmer) * env * 0.6)
            }
        }
        return out
    }

    /// Glim's 8-bit voice: square-ish blips.
    private static func chirp(_ notes: [(Double, Double)]) -> [Double] {
        var out: [Double] = []
        for (freq, length) in notes {
            let n = Int(rate * length)
            for i in 0..<n {
                let t = Double(i) / rate
                let env = min(1, Double(i) / 200) * min(1, Double(n - i) / 600)
                let s = sin(2 * .pi * freq * t)
                out.append(freq == 0 ? 0 : ((s > 0 ? 1.0 : -1.0) * 0.35 + s * 0.65) * env * 0.4)
            }
        }
        return out
    }

    private static func glide(from a: Double, to b: Double, length: Double) -> [Double] {
        let n = Int(rate * length)
        var phase = 0.0
        return (0..<n).map { i in
            let k = Double(i) / Double(n)
            phase += 2 * .pi * (a + (b - a) * k) / rate
            return sin(phase) * sin(.pi * k) * 0.55
        }
    }

    /// Noise through a soft low-pass with a sharp start: a key.
    private static func click(length: Double, cutoff: Double, seed: UInt64) -> [Double] {
        var rng = seed &* 0x9E3779B97F4A7C15
        let n = Int(rate * length)
        let a = 1 - exp(-2 * .pi * cutoff / rate)
        var y = 0.0
        return (0..<n).map { i in
            rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17
            let noise = Double(rng % 2000) / 1000 - 1
            y += a * (noise - y)
            return y * exp(-Double(i) / rate * 260) * 1.6
        }
    }

    /// Noise whose low-pass opens and closes again: air moving past.
    private static func whoosh(length: Double) -> [Double] {
        var rng: UInt64 = 0xC0FFEE
        let n = Int(rate * length)
        var y = 0.0
        return (0..<n).map { i in
            let k = Double(i) / Double(n)
            let cutoff = 300 + 2600 * sin(.pi * k)
            let a = 1 - exp(-2 * .pi * cutoff / rate)
            rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17
            let noise = Double(rng % 2000) / 1000 - 1
            y += a * (noise - y)
            return y * sin(.pi * k) * 0.9
        }
    }

    private static func wav(_ samples: [Double]) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + samples.count * 2)); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate) * 2); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(UInt32(samples.count * 2))
        for s in samples { u16(UInt16(bitPattern: Int16(max(-1, min(1, s)) * 30_000))) }
        return d
    }
}
