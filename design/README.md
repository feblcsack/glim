# Cove's design system

One source, every platform. `tokens.json` holds the colours, type, sizes, radii, motion and the tide line's
numbers; `node design/build.mjs` writes them out for each place that draws Cove:

| Output | Used by |
|---|---|
| `gnome-extension/src/tokens.js` | the GNOME Shell extension |
| `crates/cove-core/src/tokens.rs` | the Rust crates (Windows draws from these) |
| `macos/Sources/Cove/Design/Tokens.swift` | the Mac app |
| `site/app/tokens.css`, `site/lib/tokens.json` | the website |

Never edit an output by hand; change `tokens.json` and run the script.

## The idea

A small harbour seen through an old handheld screen. The chrome stays quiet ink, the notch stays pure black, and
the character lives in a few places only:

- **Sea glass** `#5ED3B1`, the one accent, with dark ink `#062018` on it. On the light website, text in the accent
  uses `#1D7A63` so it reads on paper.
- **The tide line**, Cove's signature: every progress (a song, a timer, a battery, a download) is a dithered pixel
  wave that fills as it rises. 2 px cells, a 4×4 Bayer matrix at the front. The cells come from
  `cove-core::tide::cells`, so all three platforms draw the same wave.
- **Pip**, a 16×16 hermit crab. `sprites/make_pip.py` draws its moods and writes `pip.json` for every platform.
- **Figures** (clock, timer, percentages, pairing codes) in Departure Mono. Everything else in Geist.

Windows keeps Segoe UI Variable for its text until Cove's layout there is checked with Geist on a real machine.
