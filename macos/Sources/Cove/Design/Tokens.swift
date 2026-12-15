// SPDX-License-Identifier: GPL-3.0-or-later
// Generated from design/tokens.json by design/build.mjs. Do not edit by hand.

import SwiftUI

enum Tokens {
    static let notch = Color(red: 0, green: 0, blue: 0)
    static let ink0 = Color(red: 0.0275, green: 0.0353, blue: 0.0431)
    static let ink1 = Color(red: 0.0431, green: 0.0588, blue: 0.0706)
    static let ink2 = Color(red: 0.0706, green: 0.0941, blue: 0.1098)
    static let ink3 = Color(red: 0.102, green: 0.1294, blue: 0.149)
    static let ink4 = Color(red: 0.1412, green: 0.1725, blue: 0.1961)
    static let ink5 = Color(red: 0.2039, green: 0.251, blue: 0.2902)
    static let ink6 = Color(red: 0.298, green: 0.3529, blue: 0.3922)
    static let textPrimary = Color(red: 0.9098, green: 0.9333, blue: 0.9412)
    static let textSecondary = Color(red: 0.6039, green: 0.6549, blue: 0.6784)
    static let textMuted = Color(red: 0.3922, green: 0.4431, blue: 0.4784)
    static let accent = Color(red: 0.3686, green: 0.8275, blue: 0.6941)
    static let accentInk = Color(red: 0.0235, green: 0.1255, blue: 0.0941)
    static let accentDeep = Color(red: 0.1804, green: 0.5608, blue: 0.4627)
    static let good = Color(red: 0.4863, green: 0.7961, blue: 0.5412)
    static let warn = Color(red: 0.902, green: 0.7137, blue: 0.3608)
    static let error = Color(red: 0.898, green: 0.4627, blue: 0.4196)
    static let info = Color(red: 0.498, green: 0.7059, blue: 0.8392)
    static let line = Color(red: 0.9098, green: 0.9333, blue: 0.9412).opacity(0.08)
    static let aiClaude = Color(red: 0.851, green: 0.4667, blue: 0.3412)
    static let aiCodex = Color(red: 0.0627, green: 0.6392, blue: 0.498)
    static let aiGrok = Color(red: 0.9294, green: 0.9412, blue: 0.9608)
    static let aiAgy = Color(red: 0.1922, green: 0.5255, blue: 1)
    static let aiOpencode = Color(red: 0.9451, green: 0.9255, blue: 0.9255)
    static let aiQwen = Color(red: 0.4118, green: 0.3137, blue: 0.9373)

    enum Size {
        static let xs: CGFloat = 11
        static let sm: CGFloat = 12
        static let md: CGFloat = 13
        static let lg: CGFloat = 15
        static let xl: CGFloat = 20
        static let figure: CGFloat = 28
        static let hero: CGFloat = 44
    }
    enum Radius {
        static let control: CGFloat = 8
        static let card: CGFloat = 14
        static let panel: CGFloat = 20
        static let pill: CGFloat = 999
    }
    enum Space {
        static let s0: CGFloat = 0
        static let s1: CGFloat = 4
        static let s2: CGFloat = 8
        static let s3: CGFloat = 12
        static let s4: CGFloat = 16
        static let s5: CGFloat = 20
        static let s6: CGFloat = 24
        static let s7: CGFloat = 32
        static let s8: CGFloat = 40
        static let s9: CGFloat = 48
        static let s10: CGFloat = 64
    }
    enum Tide {
        static let cell: CGFloat = 2
        static let amplitude: CGFloat = 2
        static let wavelength: CGFloat = 24
        static let bayer: [Int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    }
    enum Motion {
        static let fast = 0.12
        static let base = 0.2
        static let enter = 0.32
        static let curve = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.2)
    }
    enum Font {
        static let ui = "Geist"
        static let figure = "Departure Mono"
        static let code = "Geist Mono"
    }
}

/// Rendering sample pictures (`--snapshot`): layer-backed views draw a still SwiftUI stand-in, since ImageRenderer
/// cannot draw AppKit views.
enum Rendering {
    static let snapshot = CommandLine.arguments.contains("--snapshot")
}
