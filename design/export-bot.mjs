import {SHAPES, COLORS, CLASSIC_GLOW} from './bot.mjs';
import fs from 'node:fs';
const r = n => Math.round(n * 1000) / 1000;
const shapes = Object.entries(SHAPES).map(([id, s]) => ({
  id, label: s.label, eyes: {x: r(s.eyes.x), y: r(s.eyes.y), size: r(s.eyes.size)},
  outline: Array.from(s.outline, r),
  natural: s.natural ? {face: s.natural.face, parts: s.natural.parts.map(p => ({color: p.color, paths: p.paths.map(q => q.map(r))}))} : null,
}));
const colors = Object.entries(COLORS).map(([id, c]) => ({id, label: c.label, body: c.body}));
fs.writeFileSync(process.argv[2], JSON.stringify({
  $comment: "The assistant's shapes and colours, from Isle's gnome-extension/src/bot.js and botMascots.js by design/export-bot.sh. Outlines after open-bot-avatar (MIT, Dominik Scholz); expressions after bloub (MIT, Jeremy Perret).",
  shapes, colors}) + '\n');
console.log(shapes.length, 'shapes,', colors.length, 'colours:', shapes.map(s => s.id).join(' '));
