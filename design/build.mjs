// SPDX-License-Identifier: GPL-3.0-or-later
// Writes design/tokens.json into each platform's own form. Run: node design/build.mjs
// GNOME's stylesheet has no variables, so its hex values follow the same tokens by hand (see design/README.md).

import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import {dirname, join} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const t = JSON.parse(readFileSync(join(root, 'design/tokens.json'), 'utf8'));
const HEAD = 'Generated from design/tokens.json by design/build.mjs. Do not edit by hand.';

const hex = h => h.replace('#', '').toLowerCase();
const unit = h => [0, 2, 4].map(i => +(parseInt(hex(h).slice(i, i + 2), 16) / 255).toFixed(4));
const rgbaParts = s => s.match(/[\d.]+/g).map(Number);
const flat = {
    notch: t.color.notch,
    ...Object.fromEntries(Object.entries(t.color.ink).map(([k, v]) => [`ink${k}`, v])),
    textPrimary: t.color.text.primary, textSecondary: t.color.text.secondary, textMuted: t.color.text.muted,
    accent: t.color.accent, accentInk: t.color.accentInk, accentDeep: t.color.accentDeep,
    good: t.color.good, warn: t.color.warn, error: t.color.error, info: t.color.info,
};
const line = rgbaParts(t.color.line);
const snake = k => k.replace(/[A-Z0-9]+/g, m => `_${m}`).toUpperCase().replace(/^_/, '');
const kebab = k => k.replace(/([a-z])([A-Z0-9])/g, '$1-$2').toLowerCase();

function write(rel, text) {
    const p = join(root, rel);
    mkdirSync(dirname(p), {recursive: true});
    writeFileSync(p, text);
    console.log('wrote', rel);
}

// GNOME Shell extension (GJS): colours as RGB 0..1, as palette.js has them.
write('gnome-extension/src/tokens.js', `// SPDX-License-Identifier: GPL-3.0-or-later
// ${HEAD}

${Object.entries(flat).map(([k, v]) => `export const ${snake(k)} = [${unit(v).join(', ')}];`).join('\n')}
export const LINE = [${line.slice(0, 3).map(c => +(c / 255).toFixed(4)).join(', ')}, ${line[3]}];
export const TIDE = ${JSON.stringify({cell: t.tide.cell, amplitude: t.tide.amplitude, wavelength: t.tide.wavelength, bayer: t.tide.bayer})};
export const EASE = [${t.motion.ease.join(', ')}];
export const DURATION = {fast: ${t.motion.fast}, base: ${t.motion.base}, enter: ${t.motion.enter}};
`);

// Rust (cove-core): used by Windows and, through the FFI, by macOS.
write('crates/cove-core/src/tokens.rs', `// SPDX-License-Identifier: GPL-3.0-or-later
//! ${HEAD}

/// RGB in 0..1.
pub type Rgb = [f64; 3];

${Object.entries(flat).map(([k, v]) => `pub const ${snake(k)}: Rgb = [${unit(v).map(n => n.toFixed(4)).join(', ')}];`).join('\n')}
/// Hairlines: the primary text colour at this alpha.
pub const LINE_ALPHA: f64 = ${line[3]};

/// The tide line (the signature progress): cell size in px, wave amplitude and length in cells, 4×4 Bayer matrix.
pub const TIDE_CELL: f64 = ${t.tide.cell}.0;
pub const TIDE_AMPLITUDE: f64 = ${t.tide.amplitude}.0;
pub const TIDE_WAVELENGTH: f64 = ${t.tide.wavelength}.0;
pub const TIDE_BAYER: [u8; 16] = [${t.tide.bayer.join(', ')}];

/// One easing curve (cubic Bézier control points) and three durations in milliseconds.
pub const EASE: [f64; 4] = [${t.motion.ease.map(n => n.toFixed(2)).join(', ')}];
pub const DURATION_FAST: u32 = ${t.motion.fast};
pub const DURATION_BASE: u32 = ${t.motion.base};
pub const DURATION_ENTER: u32 = ${t.motion.enter};
`);

// macOS (SwiftUI).
write('macos/Sources/Cove/Design/Tokens.swift', `// SPDX-License-Identifier: GPL-3.0-or-later
// ${HEAD}

import SwiftUI

enum Tokens {
${Object.entries(flat).map(([k, v]) => `    static let ${k} = Color(red: ${unit(v)[0]}, green: ${unit(v)[1]}, blue: ${unit(v)[2]})`).join('\n')}
    static let line = Color(red: ${(line[0] / 255).toFixed(4)}, green: ${(line[1] / 255).toFixed(4)}, blue: ${(line[2] / 255).toFixed(4)}).opacity(${line[3]})
${Object.entries(t.color.ai).map(([k, v]) => `    static let ai${k[0].toUpperCase()}${k.slice(1)} = Color(red: ${unit(v)[0]}, green: ${unit(v)[1]}, blue: ${unit(v)[2]})`).join('\n')}

    enum Size {
${Object.entries(t.size).map(([k, v]) => `        static let ${k}: CGFloat = ${v}`).join('\n')}
    }
    enum Radius {
${Object.entries(t.radius).map(([k, v]) => `        static let ${k}: CGFloat = ${v}`).join('\n')}
    }
    enum Space {
${t.space.map((v, i) => `        static let s${i}: CGFloat = ${v}`).join('\n')}
    }
    enum Tide {
        static let cell: CGFloat = ${t.tide.cell}
        static let amplitude: CGFloat = ${t.tide.amplitude}
        static let wavelength: CGFloat = ${t.tide.wavelength}
        static let bayer: [Int] = [${t.tide.bayer.join(', ')}]
    }
    enum Motion {
        static let fast = ${t.motion.fast / 1000}
        static let base = ${t.motion.base / 1000}
        static let enter = ${t.motion.enter / 1000}
        static let curve = Animation.timingCurve(${t.motion.ease.join(', ')}, duration: ${t.motion.base / 1000})
    }
    enum Font {
        static let ui = "${t.font.ui}"
        static let figure = "${t.font.figure}"
        static let code = "${t.font.code}"
    }
}
`);

// The website.
write('site/app/tokens.css', `/* ${HEAD} */
:root {
${Object.entries(t.web).filter(([k]) => !k.startsWith('$')).map(([k, v]) => `  --web-${kebab(k)}: ${v};`).join('\n')}
${Object.entries(flat).map(([k, v]) => `  --${kebab(k)}: ${v};`).join('\n')}
  --line: ${t.color.line};
${Object.entries(t.size).map(([k, v]) => `  --size-${k}: ${v}px;`).join('\n')}
${t.space.map((v, i) => `  --s${i}: ${v}px;`).join('\n')}
${Object.entries(t.radius).map(([k, v]) => `  --radius-${k}: ${v}px;`).join('\n')}
  --ease: cubic-bezier(${t.motion.ease.join(', ')});
  --fast: ${t.motion.fast}ms;
  --base: ${t.motion.base}ms;
  --enter: ${t.motion.enter}ms;
  --font-ui: "${t.font.ui}", ui-sans-serif, system-ui, sans-serif;
  --font-figure: "${t.font.figure}", ui-monospace, monospace;
  --font-code: "${t.font.code}", ui-monospace, monospace;
}
`);

// The site reads the tokens directly (the tide line's numbers); Next only bundles files inside site/.
write('site/lib/tokens.json', JSON.stringify(t, null, 2) + '\n');
