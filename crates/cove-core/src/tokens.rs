// SPDX-License-Identifier: GPL-3.0-or-later
//! Generated from design/tokens.json by design/build.mjs. Do not edit by hand.

/// RGB in 0..1.
pub type Rgb = [f64; 3];

pub const NOTCH: Rgb = [0.0000, 0.0000, 0.0000];
pub const INK_0: Rgb = [0.0275, 0.0353, 0.0431];
pub const INK_1: Rgb = [0.0431, 0.0588, 0.0706];
pub const INK_2: Rgb = [0.0706, 0.0941, 0.1098];
pub const INK_3: Rgb = [0.1020, 0.1294, 0.1490];
pub const INK_4: Rgb = [0.1412, 0.1725, 0.1961];
pub const INK_5: Rgb = [0.2039, 0.2510, 0.2902];
pub const INK_6: Rgb = [0.2980, 0.3529, 0.3922];
pub const TEXT_PRIMARY: Rgb = [0.9098, 0.9333, 0.9412];
pub const TEXT_SECONDARY: Rgb = [0.6039, 0.6549, 0.6784];
pub const TEXT_MUTED: Rgb = [0.3922, 0.4431, 0.4784];
pub const ACCENT: Rgb = [0.3686, 0.8275, 0.6941];
pub const ACCENT_INK: Rgb = [0.0235, 0.1255, 0.0941];
pub const ACCENT_DEEP: Rgb = [0.1804, 0.5608, 0.4627];
pub const GOOD: Rgb = [0.4863, 0.7961, 0.5412];
pub const WARN: Rgb = [0.9020, 0.7137, 0.3608];
pub const ERROR: Rgb = [0.8980, 0.4627, 0.4196];
pub const INFO: Rgb = [0.4980, 0.7059, 0.8392];
/// Hairlines: the primary text colour at this alpha.
pub const LINE_ALPHA: f64 = 0.08;

/// The tide line (the signature progress): cell size in px, wave amplitude and length in cells, 4×4 Bayer matrix.
pub const TIDE_CELL: f64 = 2.0;
pub const TIDE_AMPLITUDE: f64 = 2.0;
pub const TIDE_WAVELENGTH: f64 = 24.0;
pub const TIDE_BAYER: [u8; 16] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

/// One easing curve (cubic Bézier control points) and three durations in milliseconds.
pub const EASE: [f64; 4] = [0.20, 0.80, 0.20, 1.00];
pub const DURATION_FAST: u32 = 120;
pub const DURATION_BASE: u32 = 200;
pub const DURATION_ENTER: u32 = 320;
