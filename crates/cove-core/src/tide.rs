// SPDX-License-Identifier: GPL-3.0-or-later

//! The tide line, Cove's signature: a progress bar made of square cells whose front edge is a dithered wave, like
//! water running up a beach. Every platform draws the cells this returns as small squares (`tokens::TIDE_CELL` px),
//! lit ones in the fill colour and the rest in the empty one. It is used for every progress in Cove (timer, battery,
//! AI usage, the track's scrubber, charging) and nowhere else.

use crate::tokens::{TIDE_AMPLITUDE, TIDE_BAYER, TIDE_WAVELENGTH};

/// How many cells wide the dithered front is.
const FRONT: f64 = 4.0;

/// Which cells of a `columns` × `rows` bar are lit at `level` (0..1), row by row from the top. `phase` (0..1) moves
/// the wave along its length: platforms advance it only while the value is live (charging, playing, a running
/// timer), so a still value is a still line.
pub fn cells(columns: usize, rows: usize, level: f64, phase: f64) -> Vec<bool> {
    let level = if level.is_finite() { level.clamp(0.0, 1.0) } else { 0.0 };
    let mut lit = vec![false; columns * rows];
    if columns == 0 || rows == 0 || level == 0.0 {
        return lit;
    }
    if level >= 1.0 {
        lit.fill(true);
        return lit;
    }
    let reach = level * columns as f64;
    for row in 0..rows {
        // The front leans with the wave: each row sits a little further on or back.
        let angle = (row as f64 / TIDE_WAVELENGTH + phase) * std::f64::consts::TAU;
        let edge = reach + angle.sin() * TIDE_AMPLITUDE * 0.5;
        for column in 0..columns {
            let x = column as f64 + 0.5;
            let on = if x <= edge - FRONT {
                true
            } else if x > edge {
                false
            } else {
                // Inside the front: denser near the water, thinning out, ordered by the Bayer matrix.
                let density = (edge - x) / FRONT;
                let threshold = (f64::from(TIDE_BAYER[(row % 4) * 4 + column % 4]) + 0.5) / 16.0;
                density > threshold
            };
            lit[row * columns + column] = on;
        }
    }
    lit
}

/// How many cells fit in `length` px, at least one.
pub fn count(length: f64, cell: f64) -> usize {
    if !(length.is_finite() && cell > 0.0) {
        return 1;
    }
    ((length / cell).floor() as usize).max(1)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn lit(v: &[bool]) -> usize {
        v.iter().filter(|c| **c).count()
    }

    #[test]
    fn empty_and_full() {
        assert_eq!(lit(&cells(40, 3, 0.0, 0.0)), 0);
        assert_eq!(lit(&cells(40, 3, 1.0, 0.3)), 120);
        assert_eq!(lit(&cells(40, 3, f64::NAN, 0.0)), 0);
        assert!(cells(0, 3, 0.5, 0.0).is_empty());
    }

    #[test]
    fn rises_with_the_level() {
        let mut last = 0;
        for step in 0..=20 {
            let n = lit(&cells(60, 3, f64::from(step) / 20.0, 0.0));
            assert!(n >= last, "{n} after {last} at step {step}");
            last = n;
        }
    }

    #[test]
    fn roughly_the_share_asked() {
        let n = lit(&cells(100, 4, 0.5, 0.0)) as f64 / 400.0;
        assert!((0.4..=0.55).contains(&n), "{n}");
    }

    #[test]
    fn behind_the_front_is_solid() {
        let v = cells(100, 3, 0.6, 0.25);
        for row in 0..3 {
            assert!(v[row * 100..row * 100 + 50].iter().all(|c| *c));
            assert!(v[row * 100 + 64..row * 100 + 100].iter().all(|c| !*c));
        }
    }

    #[test]
    fn counts_cells() {
        assert_eq!(count(41.0, 2.0), 20);
        assert_eq!(count(0.0, 2.0), 1);
        assert_eq!(count(10.0, 0.0), 1);
    }
}
