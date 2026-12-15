#!/usr/bin/env node
// SPDX-License-Identifier: GPL-3.0-or-later
// Concept art for Glim through OpenRouter: asks an image model for pixel-art sheets of a sea glass jellyfish, to
// draw the real 24×24 sprite from (macos/Sources/Cove/Design/Glim.swift). The images are references only; nothing
// generated here ships in the app.
//
//   node design/glim-concept.mjs [count]
//
// The key is read from OPENROUTER_API_KEY or ~/.config/cove/openrouter-key, and never printed or saved elsewhere.

import {readFileSync, mkdirSync, writeFileSync} from 'node:fs';
import {homedir} from 'node:os';
import {join, dirname} from 'node:path';
import {fileURLToPath} from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, 'concepts');
const count = Number(process.argv[2] ?? 3);

let key = process.env.OPENROUTER_API_KEY?.trim();
if (!key) {
    try {
        key = readFileSync(join(homedir(), '.config/cove/openrouter-key'), 'utf8').trim();
    } catch {
        console.error('No key: put it in ~/.config/cove/openrouter-key (chmod 600) or OPENROUTER_API_KEY.');
        process.exit(1);
    }
}
const headers = {Authorization: `Bearer ${key}`, 'Content-Type': 'application/json', 'X-Title': 'Cove design'};

// An image model OpenRouter offers now: Gemini's image model first, else any that returns images.
const models = (await (await fetch('https://openrouter.ai/api/v1/models', {headers})).json()).data ?? [];
const imaging = models.filter(m => m.architecture?.output_modalities?.includes('image'));
const model = (imaging.find(m => /gemini.*image/i.test(m.id)) ?? imaging[0])?.id;
if (!model) {
    console.error('OpenRouter lists no model that makes images right now.');
    process.exit(1);
}
console.log(`Asking ${model}`);

const prompt = `Pixel art character sheet, 8-bit, on a plain black background. A small cute jellyfish mascot called Glim
made of sea glass: a round translucent dome bell in soft mint green (#5ED3B1) with a lighter top-left highlight and
dithered shading, a dark teal one-pixel outline, a simple face on the bell (two tall dark pill eyes with a white shine
pixel, a tiny smile, pink cheeks), and six short wavy tentacles, the middle two lighter and frilly. A soft glow around
her. Show her in a 4 by 3 grid of moods, each 24 by 24 pixels scaled up crisply with no blur: idle, happy with closed
^^ eyes, joyful hopping with sparkles, in love with heart eyes, sleepy with a z, focused with brows, dancing with music
notes, surprised with an exclamation mark, curious with a question mark, sad tinted blue, holding a small umbrella in
the rain, cheering with stars. Clean limited palette, readable silhouettes, no text labels.`;

mkdirSync(out, {recursive: true});
for (let i = 0; i < count; i++) {
    const res = await fetch('https://openrouter.ai/api/v1/chat/completions', {
        method: 'POST',
        headers,
        body: JSON.stringify({model, modalities: ['image', 'text'], messages: [{role: 'user', content: prompt}]}),
    });
    const body = await res.json();
    if (!res.ok) {
        console.error(`Request ${i + 1} failed: ${res.status} ${body.error?.message ?? ''}`);
        continue;
    }
    const images = body.choices?.[0]?.message?.images ?? [];
    images.forEach((img, j) => {
        const url = img.image_url?.url ?? '';
        const data = url.split(',')[1];
        if (!data) return;
        const file = join(out, `glim-${Date.now()}-${i}-${j}.png`);
        writeFileSync(file, Buffer.from(data, 'base64'));
        console.log(`Wrote ${file}`);
    });
    if (!images.length) console.error(`Request ${i + 1}: no image in the answer`);
}
