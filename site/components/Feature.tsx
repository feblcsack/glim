// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// A feature section in seelumi's shape: a small label, a headline, a paragraph, tab chips with prev/next and replay,
// and the island playing that tab's steps on a stage beside it.

import {useEffect, useRef, useState, type ReactNode} from 'react';
import {Island, type IslandScene, type Page} from './Island';
import {useReducedMotion} from './Pixels';
import {OsMark} from './Hero';

export type Step = {scene: IslandScene; ms: number};
export type Tab = {label: string; steps: Step[]};

export function Feature({id, label, title, children, tabs, flip = false, pos = 'center'}: {
  id?: string; label: string; title: ReactNode; children: ReactNode; tabs: Tab[]; flip?: boolean; pos?: string;
}) {
  // Pointing at the island opens it, and its page tabs work, like in the app. Leaving hands it back to the story.
  const [manual, setManual] = useState<Page | null>(null);
  const [tab, setTab] = useState(0);
  const [step, setStep] = useState(0);
  const [run, setRun] = useState(0);
  const [seen, setSeen] = useState(false);
  const root = useRef<HTMLElement>(null);
  const stageEl = useRef<HTMLDivElement>(null);
  const [fit, setFit] = useState(1);
  const reduced = useReducedMotion();

  // The island is drawn at 600 px: on a narrow stage it shrinks to fit, whole, instead of being cut off.
  useEffect(() => {
    const el = stageEl.current;
    if (!el) return;
    const ro = new ResizeObserver(([e]) => setFit(Math.min(1, Math.max(0.4, (e.contentRect.width - 16) / 600))));
    ro.observe(el);
    return () => ro.disconnect();
  }, []);

  // Play only once the section is on screen, so each visitor sees the start of the story.
  useEffect(() => {
    const el = root.current;
    if (!el) return;
    const io = new IntersectionObserver(([e]) => e.isIntersecting && setSeen(true), {threshold: 0.35});
    io.observe(el);
    return () => io.disconnect();
  }, []);

  useEffect(() => {
    const steps = tabs[tab].steps;
    if (!seen) return;
    if (reduced) { setStep(steps.length - 1); return; }
    setStep(0);
    let i = 0;
    let t: ReturnType<typeof setTimeout>;
    const next = () => {
      if (i >= steps.length - 1) return;
      t = setTimeout(() => { i += 1; setStep(i); next(); }, steps[i].ms);
    };
    next();
    return () => clearTimeout(t);
  }, [tab, run, seen, reduced, tabs]);

  const go = (n: number) => { setManual(null); setTab((n + tabs.length) % tabs.length); setStep(0); setRun(r => r + 1); };
  // Switching tabs renders once before the effect resets the step, so keep it inside this tab's steps.
  const steps = tabs[tab].steps;
  const played = steps[seen ? Math.min(step, steps.length - 1) : 0].scene;
  const firstOpen = steps.find(x => x.scene.kind === 'open')?.scene as Extract<IslandScene, {kind: 'open'}> | undefined;
  const scene: IslandScene = manual ? {kind: 'open', page: manual} : played;

  return (
    <section id={id} ref={root} className={`feature ${flip ? 'flip' : ''}`}>
      <div className="feature-words">
        <p className="label">{label}</p>
        <h3>{title}</h3>
        <p className="lede">{children}</p>
        <div className="chips-row">
          <button className="round" onClick={() => go(tab - 1)} aria-label="Previous"><Chevron dir="left" /></button>
          <div className="chips" role="tablist">
            {tabs.map((t, i) => (
              <button key={t.label} role="tab" aria-selected={i === tab} className={i === tab ? 'on' : ''} onClick={() => go(i)}>{t.label}</button>
            ))}
          </div>
          <button className="round" onClick={() => go(tab + 1)} aria-label="Next"><Chevron dir="right" /></button>
        </div>
        <button className="replay" onClick={() => setRun(r => r + 1)}><ReplayIcon />Replay</button>
      </div>
      <div className="stage" ref={stageEl} style={{['--wall-pos' as string]: pos, height: Math.round(Math.max(250, 62 + 312 * fit))}}>
        <div className="stage-bar" aria-hidden><OsMark os="macos" /><b>Glim</b><span>File</span><span>Edit</span><span>View</span><span className="grow" /><span className="figure">Tue 15 Dec 9:41</span></div>
        <Island scene={scene} scale={fit} onPage={setManual}
          onEnter={() => { if (played.kind !== 'open') setManual(firstOpen?.page ?? 'home'); }}
          onLeave={() => setManual(null)} />
        <p className="stage-hint" aria-hidden>{manual ? 'Tap the icons to move between pages' : <><span className="hint-hover">Point at</span><span className="hint-touch">Tap</span> the notch</>}</p>
      </div>
    </section>
  );
}

function Chevron({dir}: {dir: 'left' | 'right'}) {
  return (
    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d={dir === 'left' ? 'M15 18l-6-6 6-6' : 'M9 18l6-6-6-6'} />
    </svg>
  );
}

function ReplayIcon() {
  return (
    <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d="M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5" />
    </svg>
  );
}
