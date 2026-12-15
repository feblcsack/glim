// SPDX-License-Identifier: GPL-3.0-or-later
// Cove's type: Geist for the interface, Departure Mono for big figures (the clock, the timer, percentages).
// Both are bundled when scripts/fetch-fonts.sh has run; without them, the system's own faces stand in.

import AppKit
import CoreText
import SwiftUI

enum CoveType {
    /// Registers the bundled fonts once, at launch.
    static func register() {
        guard let folder = Resources.url("Fonts"),
              let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return }
        for file in files where ["ttf", "otf"].contains(file.pathExtension.lowercased()) {
            CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
        }
    }

    private static func has(_ family: String) -> Bool {
        NSFontManager.shared.availableMembers(ofFontFamily: family) != nil
    }

    /// Interface text. 400 or 500 only; hierarchy comes from size and colour.
    static func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        has(Tokens.Font.ui) ? .custom(Tokens.Font.ui, size: size).weight(weight) : .system(size: size, weight: weight)
    }

    /// Figures set in the pixel face: the clock, the timer, a battery or a plan's percent. Tabular by nature.
    static func figure(_ size: CGFloat) -> Font {
        has(Tokens.Font.figure) ? .custom(Tokens.Font.figure, size: size) : .system(size: size, weight: .medium, design: .monospaced)
    }

    static func code(_ size: CGFloat) -> Font {
        has(Tokens.Font.code) ? .custom(Tokens.Font.code, size: size) : .system(size: size, design: .monospaced)
    }
}

extension View {
    /// Primary, secondary and muted: the only three text colours.
    func primaryText() -> some View { foregroundStyle(Tokens.textPrimary) }
    func secondaryText() -> some View { foregroundStyle(Tokens.textSecondary) }
    func mutedText() -> some View { foregroundStyle(Tokens.textMuted) }
}
