// SPDX-License-Identifier: GPL-3.0-or-later
// The tide line, as cove-core's tide::cells (crates/cove-core/src/tide.rs): same cells for the same input.
import tokens from './tokens.json';

const {amplitude, wavelength, bayer} = tokens.tide;
const FRONT = 4;

export function tideCells(columns: number, rows: number, level: number, phase = 0): boolean[] {
  const l = Number.isFinite(level) ? Math.min(1, Math.max(0, level)) : 0;
  const lit = new Array<boolean>(columns * rows).fill(false);
  if (!columns || !rows || l === 0) return lit;
  if (l >= 1) return lit.fill(true);
  const reach = l * columns;
  for (let row = 0; row < rows; row++) {
    const edge = reach + Math.sin((row / wavelength + phase) * Math.PI * 2) * amplitude * 0.5;
    for (let column = 0; column < columns; column++) {
      const x = column + 0.5;
      let on: boolean;
      if (x <= edge - FRONT) on = true;
      else if (x > edge) on = false;
      else on = (edge - x) / FRONT > (bayer[(row % 4) * 4 + (column % 4)] + 0.5) / 16;
      lit[row * columns + column] = on;
    }
  }
  return lit;
}
