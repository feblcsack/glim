// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The hero's right side: Glim herself, thinking, with a closed notch whose eyes follow what she is told you are doing.

import {useState} from 'react';
import {Eyes, type Activity, type Mood} from './Eyes';
import {Glim} from './Pixels';
import {BellToggle, BranchedMenu, CallChip, JellyRadio, StatusMark, ThoughtLine} from './Micro';

type Doing = 'code' | 'chat' | 'watch' | 'rain';
const DOING: {id: Doing; label: string; a: Activity; mood: Mood; glim: string; thought: string}[] = [
  {id: 'code', label: 'Coding', a: 'code', mood: 'focused', glim: 'idle', thought: 'VS Code is open, so the terminal it is.'},
  {id: 'chat', label: 'Chatting', a: 'chat', mood: 'happy', glim: 'happy', thought: 'Rani wrote back. Want me to read it?'},
  {id: 'watch', label: 'Watching', a: 'watch', mood: 'idle', glim: 'idle', thought: 'Shh. Low tide while the film plays.'},
  {id: 'rain', label: 'Rain coming', a: 'rain', mood: 'sad', glim: 'rainy', thought: 'Rain at 4. Take the umbrella.'},
];
type Look = 'eyes' | 'glim' | 'both';

export function Pond() {
  const [doing, setDoing] = useState<Doing>('code');
  const [look, setLook] = useState<Look>('both');
  const d = DOING.find(x => x.id === doing)!;
  return (
    <aside className="pond" aria-label="Glim, thinking">
      <div className="pond-top">
        <StatusMark label="Awake" />
        <CallChip title="Standup" when="in 4 min" />
      </div>
      <div className="pond-stage">
        <div className="pond-notch" aria-hidden>
          <span className="figure">9:41</span>
          {look !== 'glim' && <Eyes activity={d.a} mood={d.mood} cell={3} />}
        </div>
        <ThoughtLine key={doing} thoughts={[d.thought]} />
        {look !== 'eyes' && <div className="pond-glim"><Glim mood={d.glim} scale={7} label="Glim" /></div>}
      </div>
      <div className="pond-controls">
        <BranchedMenu title="Glim sees you" items={DOING.map(x => ({id: x.id, label: x.label}))} value={doing} onChange={setDoing} />
        <div className="pond-side">
          <small>Closed notch shows</small>
          <JellyRadio label="Closed notch shows" value={look} onChange={setLook}
            options={[{id: 'eyes', label: 'Eyes'}, {id: 'both', label: 'Both'}, {id: 'glim', label: 'Glim'}]} />
          <BellToggle label="Messages come to Glim" />
        </div>
      </div>
    </aside>
  );
}
