// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// Little interface pieces in the manner of React Bits' micro components (source stack, agent gate, ghost complete,
// mention deck, pin cluster, fold send, paper crumple, thought line), written for Glim: what the app does, drawn the
// way the app would draw it. No dependency, sea glass on ink.

import {useEffect, useRef, useState, type ReactNode} from 'react';
import {ThoughtLine} from './Micro';
import {Glim} from './Pixels';
import './touches.css';

/** Where an answer came from: round chips that overlap, and fan out when you point at them. */
const SOURCES = [
  {id: 'lrclib', label: 'LRCLIB', tone: '#5ED3B1', mark: 'L'}, {id: 'meteo', label: 'Open-Meteo', tone: '#7FB4D6', mark: 'M'},
  {id: 'eventkit', label: 'Calendar', tone: '#FF8E6E', mark: 'C'}, {id: 'music', label: 'Now Playing', tone: '#B9A2FF', mark: 'N'},
];
export function SourceStack({onMood}: {onMood?: (m: string) => void}) {
  const [open, setOpen] = useState(false);
  return (
    <div className="t-sources" onPointerEnter={e => e.pointerType === 'mouse' && setOpen(true)} onPointerLeave={e => e.pointerType === 'mouse' && setOpen(false)}>
      <button className={`t-stack ${open ? 'open' : ''}`} aria-expanded={open} onClick={() => { setOpen(v => { onMood?.(v ? 'idle' : 'happy'); return !v; }); }} aria-label="Sources">
        {SOURCES.map((s, i) => <i key={s.id} style={{['--i' as string]: i, ['--c' as string]: s.tone}} title={s.label}>{s.mark}</i>)}
      </button>
      <p><b>{SOURCES.length} sources</b><small>{open ? SOURCES.map(s => s.label).join(', ') : 'Tap to see where it came from'}</small></p>
    </div>
  );
}

/** A gate in front of a command: hold the button until the ring closes to allow it, or turn it down. */
export function AgentGate({onMood}: {onMood?: (m: string) => void}) {
  const [p, setP] = useState(0);
  const [state, setState] = useState<'ask' | 'allowed' | 'denied'>('ask');
  const raf = useRef(0);
  const start = useRef(0);
  const tick = (t: number) => {
    const v = Math.min(1, (t - start.current) / 900);
    setP(v);
    if (v >= 1) { setState('allowed'); onMood?.('cheer'); return; }
    raf.current = requestAnimationFrame(tick);
  };
  const press = () => { if (state !== 'ask') return; start.current = performance.now(); raf.current = requestAnimationFrame(tick); };
  const release = () => { cancelAnimationFrame(raf.current); if (state === 'ask') setP(0); };
  useEffect(() => () => cancelAnimationFrame(raf.current), []);
  const reset = () => { setState('ask'); setP(0); onMood?.('idle'); };
  const C = 2 * Math.PI * 15;
  return (
    <div className={`t-gate ${state}`}>
      <div className="t-gate-cmd"><small>Claude Code asks</small><code>git push origin main</code></div>
      {state === 'ask' ? (
        <div className="t-gate-act">
          <button className="t-deny" onClick={() => { setState('denied'); onMood?.('peek'); }}>Deny</button>
          <button className="t-hold" onPointerDown={press} onPointerUp={release} onPointerLeave={release} onPointerCancel={release}
            onKeyDown={e => { if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) press(); }} onKeyUp={e => { if (e.key === ' ' || e.key === 'Enter') release(); }}>
            <svg width="36" height="36" viewBox="0 0 36 36" aria-hidden><circle cx="18" cy="18" r="15" fill="none" stroke="rgba(232,238,240,.14)" strokeWidth="3" />
              <circle cx="18" cy="18" r="15" fill="none" stroke="#5ED3B1" strokeWidth="3" strokeLinecap="round" strokeDasharray={C} strokeDashoffset={C * (1 - p)} transform="rotate(-90 18 18)" /></svg>
            <span>Hold to allow</span>
          </button>
        </div>
      ) : (
        <button className="t-gate-done" onClick={reset}>{state === 'allowed' ? 'Allowed. Ran in 1.2 s' : 'Denied'}<small>Again</small></button>
      )}
    </div>
  );
}

/** A suggestion that waits in grey after what you typed: Tab, or a tap on the chip, takes it. */
const GHOSTS = ['Remind me to call Rani at 3', 'Remind me to drink water', 'Remind me to stretch', 'Set a focus timer for 25 minutes'];
export function GhostComplete({onMood}: {onMood?: (m: string) => void}) {
  const [text, setText] = useState('Remind');
  const match = text.length > 0 ? GHOSTS.find(g => g.toLowerCase().startsWith(text.toLowerCase()) && g.length > text.length) : undefined;
  const ghost = match ? match.slice(text.length) : '';
  const take = () => { if (match) { setText(match); onMood?.('happy'); setTimeout(() => onMood?.('idle'), 1600); } };
  return (
    <div className="t-ghost">
      <div className="t-ghost-field">
        <span aria-hidden className="t-ghost-mirror"><i>{text}</i><em>{ghost}</em></span>
        <input value={text} aria-label="Ask Glim" placeholder="Ask Glim for something" onChange={e => setText(e.target.value)}
          onKeyDown={e => { if ((e.key === 'Tab' || e.key === 'ArrowRight') && ghost) { e.preventDefault(); take(); } }} />
      </div>
      <button className={`t-key ${ghost ? 'on' : ''}`} onClick={take} disabled={!ghost} aria-label="Accept the suggestion">Tab</button>
    </div>
  );
}

/** A deck of cards for @: they sit stacked and spread when you reach for them; one pulled out becomes a mention. */
const DECK = [{id: 'shelf', label: 'Shelf', tone: '#8FB8FF'}, {id: 'harbor', label: 'Harbor', tone: '#5ED3B1'}, {id: 'weather', label: 'Weather', tone: '#FFD36B'}, {id: 'calendar', label: 'Calendar', tone: '#FF97C1'}];
export function MentionDeck({onMood}: {onMood?: (m: string) => void}) {
  const [picked, setPicked] = useState<string | null>('harbor');
  const [spread, setSpread] = useState(false);
  const p = DECK.find(d => d.id === picked);
  return (
    <div className="t-mention">
      <div className="t-mention-line">Send it to {p ? <span className="t-chip" style={{['--c' as string]: p.tone}}>@{p.label}<button aria-label="Remove" onClick={() => setPicked(null)}>×</button></span> : <span className="t-at">@…</span>}</div>
      <div className={`t-deck ${spread ? 'spread' : ''}`} onPointerEnter={e => e.pointerType === 'mouse' && setSpread(true)} onPointerLeave={e => e.pointerType === 'mouse' && setSpread(false)}>
        {DECK.map((d, i) => (
          <button key={d.id} className={d.id === picked ? 'on' : ''} style={{['--i' as string]: i, ['--c' as string]: d.tone}}
            onClick={() => { setSpread(s => !s || d.id === picked ? true : false); setPicked(d.id); onMood?.('happy'); }}>{d.label}</button>
        ))}
      </div>
    </div>
  );
}

/** Pins that pile up in a cluster; open it and each one is yours to unpin. */
const PINS = [{id: 'a', label: 'Launch plan.pdf', tone: '#8FB8FF'}, {id: 'b', label: 'Standup 10:00', tone: '#FF97C1'}, {id: 'c', label: 'Rain at 4', tone: '#7FE7FF'}, {id: 'd', label: 'Call Rani', tone: '#FFD36B'}];
export function PinCluster({onMood}: {onMood?: (m: string) => void}) {
  const [pins, setPins] = useState(PINS);
  const [open, setOpen] = useState(false);
  return (
    <div className="t-pins">
      <button className={`t-cluster ${open ? 'open' : ''}`} aria-expanded={open} onClick={() => { setOpen(v => !v); onMood?.('peek'); }}>
        {pins.map((p, i) => <i key={p.id} style={{['--i' as string]: i, ['--c' as string]: p.tone}} />)}
        <b>{pins.length}</b>
      </button>
      <ul className={open ? 'open' : ''}>
        {pins.map((p, i) => (
          <li key={p.id} style={{['--i' as string]: i}}><i style={{background: p.tone}} /><span>{p.label}</span><button aria-label={`Unpin ${p.label}`} onClick={() => setPins(a => a.filter(x => x.id !== p.id))}>×</button></li>
        ))}
        {pins.length === 0 && <li className="none" onClick={() => setPins(PINS)}><span>Nothing pinned. Tap to pin again.</span></li>}
      </ul>
    </div>
  );
}

/** A note that folds in three, tucks into an envelope and sails off: the way a bottle is sent. */
export function FoldSend({onMood}: {onMood?: (m: string) => void}) {
  const [s, setS] = useState<'idle' | 'fold' | 'tuck' | 'fly' | 'done'>('idle');
  const go = () => {
    if (s !== 'idle' && s !== 'done') return;
    setS('fold'); onMood?.('peek');
    setTimeout(() => setS('tuck'), 520); setTimeout(() => setS('fly'), 1020); setTimeout(() => { setS('done'); onMood?.('cheer'); }, 1900);
  };
  return (
    <div className={`t-fold ${s}`}>
      <div className="t-fold-stage" aria-hidden>
        <div className="t-env"><span className="t-flap" /></div>
        <div className="t-paper"><i /><i /><i /></div>
      </div>
      <button onClick={go}>{s === 'done' ? 'Washed up. Send another' : s === 'idle' ? 'Send the bottle' : 'Sending…'}</button>
    </div>
  );
}

/** A note you no longer want: it crumples into a ball and drops in the bin. */
export function PaperCrumple({onMood}: {onMood?: (m: string) => void}) {
  const [gone, setGone] = useState(false);
  const [crumpling, setCrumpling] = useState(false);
  const go = () => {
    if (crumpling) return;
    if (gone) { setGone(false); onMood?.('idle'); return; }
    setCrumpling(true); onMood?.('peek');
    setTimeout(() => { setCrumpling(false); setGone(true); onMood?.('happy'); }, 1100);
  };
  return (
    <div className={`t-crumple ${crumpling ? 'going' : ''} ${gone ? 'gone' : ''}`}>
      <div className="t-crumple-stage" aria-hidden>
        <div className="t-note"><b>Buy milk</b><span /><span /><span /></div>
        <div className="t-bin"><i /></div>
      </div>
      <button onClick={go}>{gone ? 'Bring it back' : crumpling ? 'Crumpling…' : 'Throw it away'}</button>
    </div>
  );
}

const THOUGHTS = ['Rain at 4. I will tell you at 3:30.', 'Rani wrote back, shall I read it?', 'Low tide: your film has started.', 'Battery at 12%. Plug in soon.'];

type Card = {title: string; text: string; mood: string; node: (m: (x: string) => void) => ReactNode};
const CARDS: Card[] = [
  {title: 'Source stack', text: 'Everything Glim shows says where it came from.', mood: 'idle', node: m => <SourceStack onMood={m} />},
  {title: 'Agent gate', text: 'Hold to let an agent run a command.', mood: 'peek', node: m => <AgentGate onMood={m} />},
  {title: 'Ghost complete', text: 'Ask in plain words; Tab takes the rest.', mood: 'idle', node: m => <GhostComplete onMood={m} />},
  {title: 'Mention deck', text: 'Point a note at a page with @.', mood: 'idle', node: m => <MentionDeck onMood={m} />},
  {title: 'Pin cluster', text: 'Pins pile up; open the pile to unpin.', mood: 'idle', node: m => <PinCluster onMood={m} />},
  {title: 'Fold and send', text: 'A bottle folds itself and sails off.', mood: 'bottle', node: m => <FoldSend onMood={m} />},
  {title: 'Crumple', text: 'Delete a note and it crumples.', mood: 'idle', node: m => <PaperCrumple onMood={m} />},
  {title: 'Thought line', text: 'What Glim is thinking about.', mood: 'rainy', node: () => <ThoughtLine thoughts={THOUGHTS} />},
];

function TouchCard({c}: {c: Card}) {
  const [mood, setMood] = useState(c.mood);
  return (
    <article className="touch" data-reveal>
      <div className="touch-demo">
        <span className="touch-glim"><Glim mood={mood} scale={2} label="" glow={false} /></span>
        {c.node(setMood)}
      </div>
      <h3>{c.title}</h3>
      <p>{c.text}</p>
    </article>
  );
}

export function Touches() {
  return (
    <section className="touches" id="touches">
      <h2>Small things, done with care.</h2>
      <p className="lede">The island is made of little parts like these, and Glim reacts to each one. Poke them.</p>
      <div className="touch-grid">
        {CARDS.map(c => <TouchCard key={c.title} c={c} />)}
      </div>
    </section>
  );
}
