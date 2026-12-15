// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// Small interface pieces in the manner of React Bits' micro components (call chip, bell toggle, jelly radio,
// status mark, thought line, branched menu, lattice loader), written for Glim: no dependency, sea glass colours.

import {useEffect, useState} from 'react';

/** A pill that opens to its action: who is calling, when, and a button. */
export function CallChip({title, when, action = 'Join'}: {title: string; when: string; action?: string}) {
  const [joined, setJoined] = useState(false);
  return (
    <div className={`m-call ${joined ? 'on' : ''}`}>
      <span className="m-call-dot" aria-hidden />
      <span className="m-call-text"><b>{title}</b><small>{joined ? 'Connected' : when}</small></span>
      <button onClick={() => setJoined(v => !v)}>{joined ? 'Leave' : action}</button>
    </div>
  );
}

/** A switch with a bell: it rings when it turns on. */
export function BellToggle({label, defaultOn = true}: {label: string; defaultOn?: boolean}) {
  const [on, setOn] = useState(defaultOn);
  const [ring, setRing] = useState(0);
  return (
    <button className={`m-bell ${on ? 'on' : ''}`} role="switch" aria-checked={on} onClick={() => { setOn(v => !v); setRing(r => r + 1); }}>
      <svg key={ring} className={on ? 'ring' : ''} width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.7} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
        <path d="M6 9a6 6 0 0 1 12 0c0 6 2 7 2 7H4s2-1 2-7M10 20a2 2 0 0 0 4 0" />
      </svg>
      <span>{label}</span>
      <i className="m-bell-track"><i /></i>
    </button>
  );
}

/** A radio whose mark is a jelly: it squashes and springs to the chosen option. */
export function JellyRadio<T extends string>({options, value, onChange, label}: {options: {id: T; label: string}[]; value: T; onChange: (v: T) => void; label: string}) {
  const idx = Math.max(0, options.findIndex(o => o.id === value));
  const [moving, setMoving] = useState(false);
  return (
    <div className="m-jelly" role="radiogroup" aria-label={label} style={{['--n' as string]: options.length, ['--i' as string]: idx}}>
      <span className={`m-jelly-blob ${moving ? 'moving' : ''}`} aria-hidden />
      {options.map(o => (
        <button key={o.id} role="radio" aria-checked={o.id === value} className={o.id === value ? 'on' : ''}
          onClick={() => { if (o.id !== value) { setMoving(true); setTimeout(() => setMoving(false), 320); onChange(o.id); } }}>{o.label}</button>
      ))}
    </div>
  );
}

/** A mark that says something is alive: a still dot with a slow ring. */
export function StatusMark({label, tone = 'good'}: {label: string; tone?: 'good' | 'warn'}) {
  return <span className={`m-status ${tone}`}><i aria-hidden />{label}</span>;
}

/** A thought bubble that types a line, holds it, and thinks the next. */
export function ThoughtLine({thoughts}: {thoughts: string[]}) {
  const [n, setN] = useState(0);
  const [len, setLen] = useState(0);
  useEffect(() => {
    if (typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches) { setLen(thoughts[n].length); return; }
    if (len < thoughts[n].length) { const t = setTimeout(() => setLen(len + 1), 38); return () => clearTimeout(t); }
    const t = setTimeout(() => { setN((n + 1) % thoughts.length); setLen(0); }, 2200);
    return () => clearTimeout(t);
  }, [len, n, thoughts]);
  return (
    <div className="m-thought" aria-live="polite">
      <p>{thoughts[n].slice(0, len)}<i className="m-caret" aria-hidden /></p>
      <span className="m-tail" aria-hidden><i /><i /></span>
    </div>
  );
}

/** A menu drawn as a branch: a trunk down the left with a twig to every item. */
export function BranchedMenu<T extends string>({items, value, onChange, title}: {items: {id: T; label: string}[]; value: T; onChange: (v: T) => void; title: string}) {
  return (
    <div className="m-branch">
      <small>{title}</small>
      <ul role="listbox" aria-label={title}>
        {items.map(it => (
          <li key={it.id}>
            <button role="option" aria-selected={it.id === value} className={it.id === value ? 'on' : ''} onClick={() => onChange(it.id)}>
              <svg width="22" height="22" viewBox="0 0 22 22" aria-hidden><path d="M2 0v11q0 4 4 4h10" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" /></svg>
              <span>{it.label}</span>
            </button>
          </li>
        ))}
      </ul>
    </div>
  );
}

/** A grid of dots with a wave of light moving through it. */
export function LatticeLoader({size = 7, cell = 12}: {size?: number; cell?: number}) {
  return (
    <div className="m-lattice" role="status" aria-label="Loading" style={{['--size' as string]: size, ['--cell' as string]: `${cell}px`}}>
      {Array.from({length: size * size}, (_, i) => {
        const x = i % size, y = Math.floor(i / size);
        const d = Math.hypot(x - (size - 1) / 2, y - (size - 1) / 2);
        return <i key={i} style={{animationDelay: `${d * 110}ms`}} />;
      })}
    </div>
  );
}
