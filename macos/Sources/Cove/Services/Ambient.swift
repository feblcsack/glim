// SPDX-License-Identifier: GPL-3.0-or-later
// Ambient sound for focus sessions, made on the fly (nothing downloaded): waves are filtered noise that swells and
// draws back every eight seconds or so; rain is brighter noise with a little crackle. Plays only while focusing.

import AVFoundation

final class Ambient {
    private let engine = AVAudioEngine()
    private var node: AVAudioSourceNode?
    private var kind = "off"

    func set(_ kind: String, playing: Bool) {
        let want = playing ? kind : "off"
        guard want != self.kind else { return }
        self.kind = want
        stop()
        guard want != "off" else { return }
        let rate = engine.outputNode.outputFormat(forBus: 0).sampleRate
        var t = 0.0
        var low = 0.0, lowB = 0.0
        let waves = want == "waves"
        let source = AVAudioSourceNode { _, _, frames, buffers -> OSStatus in
            let list = UnsafeMutableAudioBufferListPointer(buffers)
            for frame in 0..<Int(frames) {
                let white = Double.random(in: -1...1)
                // Two one-pole low-passes: deep rumble for waves, a lighter hiss for rain.
                low += (white - low) * (waves ? 0.02 : 0.25)
                lowB += (low - lowB) * (waves ? 0.05 : 0.6)
                var sample: Double
                if waves {
                    let swell = 0.55 + 0.45 * sin(t * 2 * .pi / 8.5) * sin(t * 2 * .pi / 23)
                    sample = lowB * 3.2 * max(0.15, swell)
                } else {
                    sample = (white - lowB) * 0.12 + (Double.random(in: 0...1) > 0.9996 ? Double.random(in: -0.4...0.4) : 0)
                }
                t += 1 / rate
                for buffer in list {
                    buffer.mData?.assumingMemoryBound(to: Float.self)[frame] = Float(sample * 0.35)
                }
            }
            return noErr
        }
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        node = source
        try? engine.start()
    }

    private func stop() {
        engine.stop()
        if let node { engine.detach(node) }
        node = nil
    }
}
