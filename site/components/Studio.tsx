// SPDX-License-Identifier: GPL-3.0-or-later
'use client';
// "Make her yours": the same choices as the Eyes page in the notch, with the eyes changing as you pick.
import {useState} from 'react';
import {COLOURS, Eyes, SHAPES, type Mood, type Shape} from './Eyes';

const MOODS: [Mood, string][] = [['idle', 'Floating'], ['happy', 'Happy'], ['wink', 'Wink'], ['love', 'In love'], ['sleepy', 'Sleepy'], ['surprised', 'Surprised'], ['focused', 'Focused'], ['sad', 'Sad']];
const GAPS: [number, string][] = [[2, 'Close'], [4, 'Usual'], [6, 'Wide']];

export function Studio() {
  const [shape, setShape] = useState<Shape>('pill');
  const [colour, setColour] = useState(COLOURS[0]);
  const [mood, setMood] = useState<Mood>('idle');
  const [gap, setGap] = useState(4);
  return (
    <section className="studio" id="eyes">
      <div className="studio-words">
        <p className="label">Make her yours</p>
        <h2>Eight eyes, any colour, every mood.</h2>
        <p className="lede">
          Pick her eyes in the notch itself: jelly pills, a fish&apos;s round eyes with a pupil that follows you, a
          cat&apos;s slits, hearts, stars, or two quiet dots. Then her colour, how far apart, how much she follows your
          pointer, and whether she glows, blinks and frowns. Glim herself takes a colour, a style and a hat too.
        </p>
      </div>
      <div className="studio-box">
        <div className="studio-stage">
          <Eyes shape={shape} colour={colour} mood={mood} cell={10} gap={gap} />
        </div>
        <div className="studio-rows">
          <Row label="Shape">{SHAPES.map(([v, l]) => <Chip key={v} on={shape === v} onClick={() => setShape(v)}>{l}</Chip>)}</Row>
          <Row label="Colour">{COLOURS.map(c => (
            <button key={c} className={`swatch ${colour === c ? 'on' : ''}`} style={{background: c}} onClick={() => setColour(c)} aria-label={`Colour ${c}`} />
          ))}</Row>
          <Row label="Mood">{MOODS.map(([v, l]) => <Chip key={v} on={mood === v} onClick={() => setMood(v)}>{l}</Chip>)}</Row>
          <Row label="Spacing">{GAPS.map(([v, l]) => <Chip key={v} on={gap === v} onClick={() => setGap(v)}>{l}</Chip>)}</Row>
        </div>
      </div>
    </section>
  );
}

function Row({label, children}: {label: string; children: React.ReactNode}) {
  return <div className="studio-row"><span>{label}</span><div>{children}</div></div>;
}
function Chip({on, onClick, children}: {on: boolean; onClick: () => void; children: React.ReactNode}) {
  return <button className={`chip ${on ? 'on' : ''}`} onClick={onClick}>{children}</button>;
}
