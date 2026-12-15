// SPDX-License-Identifier: GPL-3.0-or-later
// The tide line, Cove's signature progress: square cells with a dithered front, from cove-core's tide::cells.
// Used for every progress in Cove and nowhere else.

import SwiftUI

struct TideLine: View {
    /// 0...1.
    var level: Double
    /// Whether the value is live (charging, playing, a running timer): only then does the front move.
    var live: Bool = false
    var rows: Int = 3
    var tint: Color = Accent.now

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 12.0, paused: !live)) { context in
                let cell = Tokens.Tide.cell
                let columns = max(1, Int(geo.size.width / cell))
                let phase = live ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 4) / 4 : 0
                let lit = TideCache.cells(columns: columns, rows: rows, level: level, phase: phase)
                Canvas { ctx, _ in
                    for row in 0..<rows {
                        for column in 0..<columns {
                            let on = lit.indices.contains(row * columns + column) && lit[row * columns + column]
                            let rect = CGRect(x: CGFloat(column) * cell, y: CGFloat(row) * cell, width: cell, height: cell)
                            ctx.fill(Path(rect), with: .color(on ? tint : Tokens.textPrimary.opacity(0.10)))
                        }
                    }
                }
            }
        }
        .frame(height: CGFloat(rows) * Tokens.Tide.cell)
        .accessibilityElement()
        .accessibilityValue("\(Int((level * 100).rounded())) percent")
    }
}

/// The core's answer for the same bar, kept: a still value asks once.
enum TideCache {
    private static var last: (key: String, cells: [Bool])?

    static func cells(columns: Int, rows: Int, level: Double, phase: Double) -> [Bool] {
        let key = "\(columns)x\(rows)@\((level * 1000).rounded())/\((phase * 24).rounded())"
        if let last, last.key == key { return last.cells }
        let cells = (try? Core.call("tide.cells", ["columns": columns, "rows": rows, "level": level, "phase": phase], as: [Bool].self)) ?? []
        last = (key, cells)
        return cells
    }
}
