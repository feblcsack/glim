// SPDX-License-Identifier: GPL-3.0-or-later
// Pip, the pixel hermit crab at the edge of the notch, drawn from design/sprites/pip.json. Which mood and frame
// comes from cove-core's companion module, so Pip acts the same on every system.

import SwiftUI

struct PipSprite: Decodable {
    struct Mood: Decodable { let name: String; let frames: [[String]] }
    let size: Int
    let palette: [String: String]
    let moods: [Mood]

    static let shared: PipSprite? = {
        guard let url = Resources.url("pip.json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(PipSprite.self, from: data)
    }()
}

struct PipView: View {
    @EnvironmentObject var model: IslandModel
    /// Pixel size of one sprite cell.
    var scale: CGFloat = 1.25

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.12)) { context in
            let pose = model.pipPose(at: context.date)
            Canvas { ctx, _ in
                guard let sprite = PipSprite.shared, sprite.moods.indices.contains(pose.row) else { return }
                let frames = sprite.moods[pose.row].frames
                let frame = frames[min(pose.frame, frames.count - 1)]
                for (y, line) in frame.enumerated() {
                    for (x, ch) in line.enumerated() where ch != "." {
                        guard let hex = sprite.palette[String(ch)] else { continue }
                        let rect = CGRect(x: CGFloat(x) * scale, y: CGFloat(y) * scale, width: scale, height: scale)
                        ctx.fill(Path(rect), with: .color(Color(hex: hex)))
                    }
                }
            }
        }
        .frame(width: 16 * scale, height: 16 * scale)
        .accessibilityLabel("Pip")
    }
}

extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt32(h, radix: 16) ?? 0
        self.init(red: Double(v >> 16 & 0xff) / 255, green: Double(v >> 8 & 0xff) / 255, blue: Double(v & 0xff) / 255)
    }
}
