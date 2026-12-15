// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The hero's right side: Glim and what she says. One thing to touch, what she sees you doing.

import {useState} from 'react';
import {Glim} from './Pixels';

type Doing = 'code' | 'chat' | 'watch' | 'rain';
const DOING: {id: Doing; label: string; glim: string; said: string}[] = [
  {id: 'code', label: 'Coding', glim: 'idle', said: 'VS Code is in front, so I show the terminal.'},
  {id: 'chat', label: 'Chatting', glim: 'happy', said: 'Rani wrote back. Want me to read it?'},
  {id: 'watch', label: 'Watching', glim: 'idle', said: 'Shh. Low tide while the film plays.'},
  {id: 'rain', label: 'Rain', glim: 'rainy', said: 'Rain at 4. Take the umbrella.'},
];

export function Pond() {
  const [doing, setDoing] = useState<Doing>('code');
  const d = DOING.find(x => x.id === doing)!;
  return (
    <aside className="pond" aria-label="Glim, talking">
      <div className="pond-stage">
        <div className="pond-glim"><Glim mood={d.glim} scale={7} label="Glim" /></div>
        <p className="pond-bubble" key={doing} aria-live="polite">{d.said}</p>
      </div>
      <div className="pond-pick" role="radiogroup" aria-label="What Glim sees you doing">
        {DOING.map(x => (
          <button key={x.id} role="radio" aria-checked={x.id === doing} className={x.id === doing ? 'on' : ''} onClick={() => setDoing(x.id)}>{x.label}</button>
        ))}
      </div>
    </aside>
  );
}
