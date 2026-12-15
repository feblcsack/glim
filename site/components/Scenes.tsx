// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The site's two pixel scenes, drawn on canvas in 6 px cells with a 4×4 Bayer dither:
// the hero's tide arc (a wave of sea glass rising round Glim) and the footer's cove at the water's edge.

import {useEffect, useRef} from 'react';
import tokens from '@/lib/tokens.json';
import {useReducedMotion} from './Pixels';

const BAYER = tokens.tide.bayer;
const dither = (x: number, y: number) => (BAYER[(y % 4) * 4 + (x % 4)] + 0.5) / 16;
type Rgb = [number, number, number];
const hex = (h: string): Rgb => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16)) as Rgb;
const css = ([r, g, b]: Rgb, a = 1) => `rgba(${r},${g},${b},${a})`;

const SKY = hex('#CFE6EE');
const FOAM = hex('#D7F3EA');
const SEA = hex('#5ED3B1');
const DEEP = hex('#2E8F76');
const SAND = hex('#EBDDBF');
const SAND_DARK = hex('#D9C49A');
const SUN = hex('#E6B65C');
const CORAL = hex('#E5766B');

function setup(canvas: HTMLCanvasElement) {
  const dpr = window.devicePixelRatio || 1;
  const w = canvas.clientWidth, h = canvas.clientHeight;
  canvas.width = w * dpr;
  canvas.height = h * dpr;
  const ctx = canvas.getContext('2d')!;
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  ctx.clearRect(0, 0, w, h);
  return {ctx, w, h};
}

/** The hero: a wide arc of dithered sea glass, thickest at its crest, sparkles off its edge, water at its foot. */
export function TideArc() {
  const ref = useRef<HTMLCanvasElement>(null);
  const reduced = useReducedMotion();
  useEffect(() => {
    const canvas = ref.current;
    if (!canvas) return;
    const C = 6;
    let raf = 0, last = 0;
    const draw = (now: number) => {
      const {ctx, w, h} = setup(canvas);
      const cols = Math.ceil(w / C), rows = Math.ceil(h / C);
      // The arc spans the width and crests at 36% of the height, whatever the box's proportions.
      const cx = cols * 0.5, cy = rows * 1.08, radius = cols * 0.47, k = radius / (cy - rows * 0.36);
      const t = now / 1000;
      for (let y = 0; y < rows; y++) for (let x = 0; x < cols; x++) {
        const d = Math.hypot(x - cx, (y - cy) * k);
        const band = Math.abs(d - radius);
        // The arc: a thick band of colour across the sky, dithered away at its edges.
        let color: Rgb | null = null, alpha = 1;
        if (band < 7) {
          const k = 1 - band / 7;
          if (k > dither(x, y) * 0.9) {
            const inner = d < radius;
            color = inner ? (k > 0.7 ? DEEP : SEA) : k > 0.75 ? SEA : FOAM;
            if (band < 1.2) color = (x + y) % 9 === 0 ? CORAL : SEA;
          }
        } else if (d < radius - 7) {
          // Inside the arc, a faint sky in two dithered steps.
          const k = (radius - 7 - d) / radius;
          if (k * 1.6 > dither(x, y) + 0.55) { color = SKY; alpha = 0.55; }
        } else if (band < 18 && (x * 7 + y * 13) % 97 === 0) {
          color = (x + y) % 2 ? SEA : SUN; alpha = 0.9;
        }
        // Water at the foot, lapping slowly.
        const surface = rows - 9 + Math.sin(x / 7 + t * 0.6) * 1.2;
        if (y > surface) {
          const depth = (y - surface) / 9;
          color = depth > 0.55 ? DEEP : depth > dither(x, y) * 0.6 ? SEA : FOAM;
          alpha = 1;
        }
        if (color) {
          ctx.fillStyle = css(color, alpha);
          ctx.fillRect(x * C, y * C, C - 1, C - 1);
        }
      }
      // A little sand island for Glim, in the middle of the water.
      const ix = Math.floor(cx), iy = rows - 11;
      for (let dy = 0; dy < 4; dy++) for (let dx = -9 + dy * 2; dx <= 9 - dy * 2; dx++) {
        ctx.fillStyle = css(dy === 0 && Math.abs(dx) % 3 === 0 ? SAND_DARK : SAND);
        ctx.fillRect((ix + dx) * C, (iy - dy + 3) * C, C - 1, C - 1);
      }
    };
    const loop = (now: number) => {
      if (now - last > 120) { draw(now); last = now; }
      raf = requestAnimationFrame(loop);
    };
    if (reduced) draw(0); else raf = requestAnimationFrame(loop);
    const resize = () => draw(performance.now());
    window.addEventListener('resize', resize);
    return () => { cancelAnimationFrame(raf); window.removeEventListener('resize', resize); };
  }, [reduced]);
  return <canvas ref={ref} className="scene-canvas" aria-hidden />;
}

/** The footer: the cove itself, sand in front, the sea, a lighthouse on the far point, all in dithered cells. */
export function CoveShore() {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    const canvas = ref.current;
    if (!canvas) return;
    const NSKY = hex('#0E1A21'), NFOAM = hex('#2A5A58'), NSEA = hex('#1B5E50'), NDEEP = hex('#0F3A33');
    const NSAND = hex('#2C3B38'), NSAND_DARK = hex('#212D2B'), STAR = hex('#CFE6EE'), LAMP = hex('#FFD36B');
    const draw = () => {
      const {ctx, w, h} = setup(canvas);
      const C = 8;
      const cols = Math.ceil(w / C), rows = Math.ceil(h / C);
      for (let y = 0; y < rows; y++) for (let x = 0; x < cols; x++) {
        const fy = y / rows;
        // The far point: a round hill whose top is where the lighthouse stands.
        const u = (x - cols * 0.86) / (cols * 0.16);
        const point = rows * 0.4 + u * u * rows * 0.32;
        const shore = rows * (0.72 + 0.08 * Math.sin(x / 11));
        let color: Rgb | null;
        if (y > shore) color = (y - shore) / (rows - shore) > dither(x, y) * 0.8 ? NSAND : NSAND_DARK;
        else if (x > cols * 0.68 && y > point) color = (y - point) / rows > dither(x, y) * 0.25 ? NDEEP : NSEA;
        else if (fy > 0.45) color = fy - 0.45 > dither(x, y) * 0.35 ? (fy > 0.62 ? NDEEP : NSEA) : NFOAM;
        else color = fy * 2.6 > dither(x, y) ? NSKY : (x * 31 + y * 17) % 53 === 0 ? STAR : null;
        if (color) {
          ctx.fillStyle = css(color, color === NSKY ? 0.8 : color === STAR ? 0.7 : 1);
          ctx.fillRect(x * C, y * C, C - 1, C - 1);
        }
      }
      // The lighthouse on the point.
      const lx = Math.floor(cols * 0.86) - 1, ly = Math.ceil(rows * 0.4) + 1;
      for (let i = 0; i < 7; i++) {
        ctx.fillStyle = css(i % 2 ? hex('#8A4A47') : hex('#9AA7AD'));
        ctx.fillRect(lx * C, (ly - i - 1) * C, C * 2 - 1, C - 1);
      }
      ctx.fillStyle = css(LAMP);
      ctx.fillRect(lx * C, (ly - 8) * C, C * 2 - 1, C - 1);
      // Its light, a few cells of amber thinning out over the water.
      for (let k = 1; k < 7; k++) for (let j = -1; j <= 1; j++) {
        if (k * 0.16 + Math.abs(j) * 0.25 > dither(k, j + 4) + 0.35) continue;
        ctx.fillStyle = css(LAMP, 0.55 - k * 0.07);
        ctx.fillRect((lx - 1 - k) * C, (ly - 8 + j) * C, C - 1, C - 1);
      }
    };
    draw();
    window.addEventListener('resize', draw);
    return () => window.removeEventListener('resize', draw);
  }, []);
  return <canvas ref={ref} className="shore-canvas" aria-hidden />;
}
