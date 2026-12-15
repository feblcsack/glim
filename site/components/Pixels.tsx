// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

import {useEffect, useRef, useState} from 'react';
import {GLIM, ICONS, ICON_PALETTE, glimFrames, type Sprite} from '@/lib/pixels';
import {tideCells} from '@/lib/tide';

function useReducedMotion() {
  const [reduced, setReduced] = useState(false);
  useEffect(() => {
    const q = window.matchMedia('(prefers-reduced-motion: reduce)');
    setReduced(q.matches);
    const on = () => setReduced(q.matches);
    q.addEventListener('change', on);
    return () => q.removeEventListener('change', on);
  }, []);
  return reduced;
}

function drawSprite(canvas: HTMLCanvasElement | null, sprite: Sprite, palette: Record<string, string>, scale: number) {
  if (!canvas) return;
  const size = sprite.length;
  const dpr = window.devicePixelRatio || 1;
  canvas.width = size * scale * dpr;
  canvas.height = size * scale * dpr;
  const ctx = canvas.getContext('2d');
  if (!ctx) return;
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  ctx.clearRect(0, 0, size * scale, size * scale);
  sprite.forEach((line, y) => [...line].forEach((ch, x) => {
    const color = palette[ch];
    if (!color) return;
    ctx.fillStyle = color;
    ctx.fillRect(x * scale, y * scale, scale, scale);
  }));
}

/** Glim, the sea glass jellyfish, in a mood: a sixth of a second a frame, with her soft glow. Still for reduced motion. */
export function Glim({mood = 'idle', scale = 4, label = 'Glim the jellyfish', glow = true}: {mood?: string; scale?: number; label?: string; glow?: boolean}) {
  const ref = useRef<HTMLCanvasElement>(null);
  const reduced = useReducedMotion();
  useEffect(() => {
    const frames = glimFrames(mood);
    let i = 0;
    drawSprite(ref.current, frames[0], GLIM.palette, scale);
    if (reduced || frames.length < 2) return;
    const t = setInterval(() => {
      i = (i + 1) % frames.length;
      drawSprite(ref.current, frames[i], GLIM.palette, scale);
    }, 166);
    return () => clearInterval(t);
  }, [mood, scale, reduced]);
  const size = GLIM.size * scale;
  return <canvas ref={ref} role="img" aria-label={label} className={glow ? 'glim glow' : 'glim'}
    style={{width: size, height: size, imageRendering: 'pixelated'}} />;
}

export function PixelIcon({name, scale = 3}: {name: keyof typeof ICONS; scale?: number}) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => drawSprite(ref.current, ICONS[name], ICON_PALETTE, scale), [name, scale]);
  return <canvas ref={ref} aria-hidden style={{width: 12 * scale, height: 12 * scale, imageRendering: 'pixelated'}} />;
}

/** Cove's signature progress: square cells, a dithered front. `live` lets the front lap gently. */
export function TideLine({level, live = false, rows = 3, cell = 2, fill = '#5ED3B1', empty = 'rgba(232,238,240,0.12)'}: {
  level: number; live?: boolean; rows?: number; cell?: number; fill?: string; empty?: string;
}) {
  const ref = useRef<HTMLCanvasElement>(null);
  const reduced = useReducedMotion();
  useEffect(() => {
    const canvas = ref.current;
    if (!canvas) return;
    let raf = 0;
    let last = 0;
    const draw = (now: number) => {
      const width = canvas.clientWidth;
      const columns = Math.max(1, Math.floor(width / cell));
      const dpr = window.devicePixelRatio || 1;
      canvas.width = columns * cell * dpr;
      canvas.height = rows * cell * dpr;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const phase = live && !reduced ? (now / 4000) % 1 : 0;
      const lit = tideCells(columns, rows, level, phase);
      for (let r = 0; r < rows; r++) for (let c = 0; c < columns; c++) {
        ctx.fillStyle = lit[r * columns + c] ? fill : empty;
        ctx.fillRect(c * cell, r * cell, cell, cell);
      }
    };
    const loop = (now: number) => {
      if (now - last > 80) { draw(now); last = now; }
      raf = requestAnimationFrame(loop);
    };
    if (live && !reduced) raf = requestAnimationFrame(loop);
    else draw(0);
    return () => cancelAnimationFrame(raf);
  }, [level, live, rows, cell, fill, empty, reduced]);
  return <canvas ref={ref} role="progressbar" aria-valuenow={Math.round(level * 100)} aria-valuemin={0} aria-valuemax={100}
    style={{width: '100%', height: rows * cell, imageRendering: 'pixelated', display: 'block'}} />;
}

export {useReducedMotion};
