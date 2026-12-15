// SPDX-License-Identifier: GPL-3.0-or-later
'use client';
// Glim's eyes as the Mac app draws them in the closed notch (GlimEyes.swift): 8-bit eyes on a pixel grid, a little
// icon for what you are doing, a blink now and then, and the eyes following your pointer.

import {useEffect, useRef, useState} from 'react';

export type Shape = 'pill' | 'round' | 'dot' | 'square' | 'cat' | 'heart' | 'star' | 'ring';
export type Mood = 'idle' | 'happy' | 'love' | 'sleepy' | 'asleep' | 'surprised' | 'focused' | 'sad' | 'hot' | 'wink';
export type Activity = 'chat' | 'code' | 'watch' | 'music' | 'rain' | 'hot' | 'cold' | 'sleep' | 'cheer' | null;

export const SHAPES: [Shape, string][] = [['pill', 'Jelly'], ['round', 'Fish'], ['dot', 'Minimal'], ['square', 'Block'], ['cat', 'Cat'], ['heart', 'Heart'], ['star', 'Star'], ['ring', 'Ring']];
export const COLOURS = ['#5ED3B1', '#7FE7FF', '#8FB8FF', '#B9A2FF', '#FF97C1', '#FF8E6E', '#FFD36B', '#F2FAFB'];

function glyph(shape: Shape, lx: number, ly: number): string[] {
  switch (shape) {
    case 'round': {
      const g = ['.eeeee.', 'eeeeeee', 'eeeeeee', 'eeeeeee', 'eeeeeee', 'eeeeeee', '.eeeee.'].map(r => r.split(''));
      const px = 2 + lx, py = 2 + ly;
      for (let y = py; y < py + 3; y++) for (let x = px; x < px + 3; x++) if (g[y]?.[x] && g[y][x] !== '.') g[y][x] = 'p';
      if (g[py]?.[px] === 'p') g[py][px] = 'w';
      return g.map(r => r.join(''));
    }
    case 'cat': {
      const g = ['.ooo.', 'ooooo', 'oopoo', 'oopoo', 'oopoo', 'ooooo', '.ooo.'].map(r => r.split(''));
      if (lx) for (let y = 2; y <= 4; y++) { g[y][2] = 'o'; g[y][2 + lx] = 'p'; }
      return g.map(r => r.join(''));
    }
    case 'dot': return ['.o.', 'ooo', 'ooo', '.o.'];
    case 'square': return ['oooo', 'owoo', 'oooo', 'oooo'];
    case 'heart': return ['.o.o.', 'ooooo', 'owooo', '.ooo.', '..o..'];
    case 'star': return ['..o..', '.ooo.', 'ooooo', '.ooo.', 'o...o'];
    case 'ring': return ['.ooo.', 'o...o', 'o...o', 'o...o', '.ooo.'];
    default: return ['.oo.', 'owoo', 'oooo', 'oooo', 'oooo', 'oooo', '.oo.'];
  }
}

function eye(shape: Shape, mood: Mood, blink: boolean, right: boolean, lx: number, ly: number): string[] {
  const g = glyph(shape, shape === 'round' || shape === 'cat' ? lx : 0, shape === 'round' ? ly : 0);
  const w = g[0].length, h = g.length, blank = '.'.repeat(w);
  const arc = () => [...Array(h - 2).fill(blank), '.' + 'o'.repeat(Math.max(1, w - 2)) + '.', 'o' + '.'.repeat(Math.max(1, w - 2)) + 'o'];
  const keep = (n: number) => g.map((row, i) => (i < h - n ? blank : row));
  if (blink && !['happy', 'love', 'asleep'].includes(mood)) return [...Array(h - 1).fill(blank), 'o'.repeat(w)];
  switch (mood) {
    case 'happy': return arc();
    case 'wink': return right ? arc() : g;
    case 'asleep': return [...Array(h - 1).fill(blank), 'o'.repeat(w)];
    case 'sleepy': return keep(Math.max(2, Math.floor((h * 2) / 5)));
    case 'focused': case 'hot': return keep(Math.max(2, Math.floor((h * 3) / 5)));
    case 'love': return ['.h.h.', 'hhhhh', 'hhhhh', '.hhh.', '..h..'];
    case 'sad': {
      const rows = g.map(r => r.split(''));
      const c = right ? w - 1 : 0, n = right ? w - 2 : 1;
      rows[0][c] = '.'; rows[0][n] = '.'; if (h > 2) rows[1][c] = '.';
      return rows.map(r => r.join(''));
    }
    default: return g;
  }
}

function icon(a: Exclude<Activity, null>, f: number): string[] {
  switch (a) {
    case 'chat': return ['.WWWWW.', 'WWWWWWW', f % 2 ? 'WWWKWWW' : 'WKWKWKW', 'WWWWWWW', '.WWWWW.', '.W.....', 'W......'];
    case 'code': return ['LLLLLLL', 'LGKKKKL', 'LKGKKKL', f % 2 ? 'LGKKKKL' : 'LGKKGGL', 'LKKKKKL', 'LLLLLLL'];
    case 'watch': return ['LLLLLLL', 'LKRKKKL', 'LKRRKKL', 'LKRRRKL', 'LKRRKKL', 'LKRKKKL', 'LLLLLLL', '..L.L..'];
    case 'music': return f % 2 ? ['......', '..NNNN', '..N..N', '..N..N', 'NNN.NN', 'NNN.NN'] : ['..NNNN', '..N..N', '..N..N', 'NNN.NN', 'NNN.NN', '......'];
    case 'rain': return ['..LLL..', '.LLLLL.', 'LLLLLLL', '.......', f % 2 ? '...B..B' : '.B..B..', f % 2 ? '.B..B..' : '...B..B'];
    case 'hot': return ['Y..Y..Y', '.YYYYY.', '.YOOOY.', 'YYOOOYY', '.YOOOY.', '.YYYYY.', 'Y..Y..Y'];
    case 'cold': return ['...S...', '.S.S.S.', '..SSS..', 'SSSSSSS', '..SSS..', '.S.S.S.', '...S...'];
    case 'sleep': return f % 2 ? ['LLL...', '.L....', 'LLL...', '....LL', '.....L', '....LL'] : ['...LLL', '....L.', '...LLL', 'LL....', '.L....', 'LL....'];
    case 'cheer': return f % 2 ? ['Y...Y', '..Y..', '.YYY.', '..Y..', 'Y...Y'] : ['..Y..', '.YYY.', 'YYYYY', '.YYY.', 'Y...Y'];
  }
}

const PALETTE: Record<string, string> = {
  W: '#EEF6F7', K: '#0B1418', L: '#8FA3AD', B: '#6FB8FF', S: '#BFEFFF', Y: '#FFD36B', O: '#FF8E4D', R: '#FF5A6A', G: '#5ED3B1',
  e: '#EEF6F7', w: '#FFFFFF', h: '#FF6F8E', p: '#0B1418',
};

/** One picture of the eyes (and the icon), as cells. */
export function cells(o: {shape: Shape; colour: string; mood: Mood; blink: boolean; lx: number; ly: number; activity: Activity; frame: number; gap?: number}) {
  const left = eye(o.shape, o.mood, o.blink, false, o.lx, o.ly), right = eye(o.shape, o.mood, o.blink, true, o.lx, o.ly);
  const ew = Math.max(left[0].length, right[0].length), eh = Math.max(left.length, right.length);
  const ic = o.activity ? icon(o.activity, o.frame) : null;
  const iw = ic ? ic[0].length + 2 : 0, ih = ic ? ic.length : 0;
  const gap = o.gap ?? 4, pad = 2;
  const width = iw + pad + ew + gap + ew + pad, height = Math.max(eh + 4, ih + 2);
  const out: {x: number; y: number; c: string}[] = [];
  const top = Math.floor((height - eh) / 2);
  const shift = o.shape === 'round' || o.shape === 'cat' ? 0 : o.lx;
  const dy = o.shape === 'round' ? 0 : o.ly;
  [left, right].forEach((g, i) => {
    const ox = iw + pad + shift + i * (ew + gap), gy = top + dy + (eh - g.length);
    g.forEach((row, y) => row.split('').forEach((ch, x) => {
      if (ch === '.') return;
      out.push({x: ox + x, y: gy + y, c: ch === 'o' ? o.colour : PALETTE[ch] ?? o.colour});
    }));
  });
  if (ic) {
    const oy = Math.floor((height - ih) / 2);
    ic.forEach((row, y) => row.split('').forEach((ch, x) => {
      if (ch === '.') return;
      out.push({x, y: oy + y, c: ch === 'N' ? o.colour : PALETTE[ch]});
    }));
  }
  return {width, height, cells: out};
}

/** The eyes, drawn as SVG squares, with their glow. Blink and pointer-following are optional. */
export function Eyes({shape = 'pill', colour = '#5ED3B1', mood = 'idle', activity = null, cell = 6, follow = true, alive = true, gap, glow = true}: {
  shape?: Shape; colour?: string; mood?: Mood; activity?: Activity; cell?: number; follow?: boolean; alive?: boolean; gap?: number; glow?: boolean;
}) {
  const ref = useRef<SVGSVGElement>(null);
  const [look, setLook] = useState({x: 0, y: 0});
  const [blink, setBlink] = useState(false);
  const [frame, setFrame] = useState(0);

  useEffect(() => {
    if (!follow) return;
    const move = (e: PointerEvent) => {
      const r = ref.current?.getBoundingClientRect();
      if (!r) return;
      const dx = e.clientX - (r.left + r.width / 2), dy = e.clientY - (r.top + r.height / 2);
      const x = Math.abs(dx) < 60 ? 0 : dx > 0 ? 1 : -1, y = Math.abs(dy) < 80 ? 0 : dy > 0 ? 1 : -1;
      setLook(l => (l.x === x && l.y === y ? l : {x, y}));
    };
    window.addEventListener('pointermove', move, {passive: true});
    return () => window.removeEventListener('pointermove', move);
  }, [follow]);

  useEffect(() => {
    if (!alive || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    let t: ReturnType<typeof setTimeout>;
    const next = () => {
      t = setTimeout(() => { setBlink(true); setTimeout(() => setBlink(false), 130); next(); }, 2200 + Math.random() * 3200);
    };
    next();
    const f = setInterval(() => setFrame(n => n + 1), 500);
    return () => { clearTimeout(t); clearInterval(f); };
  }, [alive]);

  const pic = cells({shape, colour, mood, blink, lx: look.x, ly: look.y, activity, frame, gap});
  return (
    <svg ref={ref} className="eyes" width={pic.width * cell} height={pic.height * cell} viewBox={`0 0 ${pic.width} ${pic.height}`}
         shapeRendering="crispEdges" style={glow ? {filter: `drop-shadow(0 0 ${cell * 1.6}px ${colour}aa)`} : undefined} role="img" aria-label={`Glim's eyes, ${mood}`}>
      {pic.cells.map((c, i) => <rect key={i} x={c.x} y={c.y} width={1} height={1} fill={c.c} />)}
    </svg>
  );
}
