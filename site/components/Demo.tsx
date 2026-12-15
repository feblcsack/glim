// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The hero's demo: a Mac desktop with Glim's island as the app draws it. It opens with a spring, has the same bottom
// bar and pages, and plays the small alerts (volume, Caps Lock, a message) in the bar itself. Sample data only.

import {useEffect, useRef, useState} from 'react';
import {Eyes} from './Eyes';
import {Cover} from './Cover';
import {Glim, TideLine} from './Pixels';
import './demo.css';

type Page = 'home' | 'music' | 'focus' | 'weather' | 'inbox';
type Alert = {kind: 'volume' | 'caps' | 'message'; label: string; detail?: string; level?: number} | null;

const PAGES: {id: Page; label: string}[] = [
  {id: 'home', label: 'Home'}, {id: 'music', label: 'Music'}, {id: 'focus', label: 'Focus'}, {id: 'weather', label: 'Weather'}, {id: 'inbox', label: 'Inbox'},
];
const ALERTS: {label: string; alert: NonNullable<Alert>}[] = [
  {label: 'Volume', alert: {kind: 'volume', label: 'Volume', level: 0.62, detail: '62%'}},
  {label: 'Caps Lock', alert: {kind: 'caps', label: 'Caps Lock on'}},
  {label: 'A message', alert: {kind: 'message', label: 'Rani', detail: 'are we still on for 3?'}},
];

export function Demo() {
  const [open, setOpen] = useState(false);
  const [page, setPage] = useState<Page>('home');
  const [alert, setAlert] = useState<Alert>(null);
  const [pinned, setPinned] = useState(false);
  const [welcome, setWelcome] = useState(false);
  const [now, setNow] = useState(new Date());
  const idle = useRef(true);
  const timer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);

  useEffect(() => {
    const t = setInterval(() => setNow(new Date()), 15_000);
    return () => clearInterval(t);
  }, []);

  // Until someone touches it, it plays itself: open, look around, close, an alert.
  useEffect(() => {
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const script: (() => void)[] = [
      () => show(ALERTS[2].alert), () => setOpen(true), () => setPage('weather'), () => setPage('music'), () => setPage('inbox'),
      () => { setPage('home'); setOpen(false); }, () => show(ALERTS[0].alert),
    ];
    let i = 0;
    const t = setInterval(() => { if (idle.current) script[i++ % script.length](); }, 2800);
    return () => clearInterval(t);
  }, []);

  function show(a: NonNullable<Alert>) {
    setAlert(a);
    clearTimeout(timer.current);
    timer.current = setTimeout(() => setAlert(null), 2400);
  }
  function touch() { idle.current = false; }
  function openIt() { setOpen(true); setWelcome(true); setTimeout(() => setWelcome(false), 3000); }

  const clock = now.toLocaleTimeString([], {hour: 'numeric', minute: '2-digit', hour12: false});
  const day = now.toLocaleDateString('en', {weekday: 'short', day: 'numeric', month: 'short'});
  const hour = now.getHours();
  const greet = hour < 5 ? 'Still up' : hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';
  const state = open ? 'open' : alert ? 'alert' : 'closed';

  return (
    <div className="desk" onPointerDown={touch} onClick={e => { if (!pinned && open && !(e.target as Element).closest('.gi, .desk-try')) setOpen(false); }}>
      <div className="desk-sea" aria-hidden />
      <div className="desk-bar">
        <span className="desk-apple" aria-hidden><svg width="13" height="13" viewBox="0 0 24 24" fill="currentColor"><path d="M16.4 12.6c0-2.4 2-3.6 2.1-3.7-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9-.8 0-1.9-.9-3.2-.8-1.6 0-3.1 1-4 2.4-1.7 3-.4 7.4 1.2 9.8.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.1-.8s1.9.8 3.2.8c1.3 0 2.1-1.2 2.9-2.4.9-1.3 1.3-2.7 1.3-2.8 0 0-2.5-1-2.5-3.9zM14 5.5c.7-.8 1.1-1.9 1-3-1 0-2.1.7-2.8 1.5-.6.7-1.2 1.8-1 2.9 1 .1 2.1-.6 2.8-1.4z" /></svg></span>
        <b>Glim</b><span>File</span><span>Edit</span><span>View</span><span>Window</span>
        <span className="desk-right">{day} {clock}</span>
      </div>

      <div className={`gi ${state}`}
        onPointerEnter={e => { if (e.pointerType !== 'mouse') return; touch(); openIt(); }}
        onPointerLeave={e => { if (e.pointerType === 'mouse' && !pinned) setOpen(false); }}
        onClick={() => { if (!open) { touch(); openIt(); } }}>
        <div className="gi-closed" aria-hidden={state !== 'closed'}>
          <span className="figure">{clock}</span>
          <Eyes activity={null} mood="idle" cell={3} />
        </div>
        <div className="gi-alert" aria-hidden={state !== 'alert'}>
          {alert && <AlertRow a={alert} />}
        </div>
        <div className="gi-open" aria-hidden={state !== 'open'}>
          <div className="gi-top"><span>{day}</span><span className="figure">{clock}</span></div>
          <div className="gi-page" key={page}>
            {page === 'home' && <Home greet={greet} welcome={welcome} />}
            {page === 'music' && <Music />}
            {page === 'focus' && <Focus />}
            {page === 'weather' && <Weather />}
            {page === 'inbox' && <Inbox />}
          </div>
          <div className="gi-barrow">
            <div className="gi-bar">
              {PAGES.map(p => (
                <button key={p.id} className={p.id === page ? 'on' : ''} onClick={() => { touch(); setPage(p.id); }}>{p.label}</button>
              ))}
            </div>
            <button className={`gi-pin ${pinned ? 'on' : ''}`} aria-label="Pin" onClick={() => { touch(); setPinned(v => !v); }}>
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.6} strokeLinecap="round" strokeLinejoin="round"><path d="M12 17v5M8 3h8l-1 7 3 3v2H6v-2l3-3z" /></svg>
            </button>
          </div>
        </div>
      </div>

      <div className="desk-dock" aria-hidden>
        {['#6BA8FF', '#5ED3B1', '#FF8A5C', '#F4C95D', '#B692F6', '#FF7AA2', '#E8EEF0'].map(c => <i key={c} style={{background: `linear-gradient(160deg, ${c}, ${c}99)`}} />)}
      </div>
      <div className="desk-try" role="group" aria-label="Try an alert">
        <span>Try</span>
        {ALERTS.map(a => <button key={a.label} onClick={() => { touch(); setOpen(false); show(a.alert); }}>{a.label}</button>)}
        <button onClick={() => { touch(); openIt(); }}>Open</button>
      </div>
    </div>
  );
}

function AlertRow({a}: {a: NonNullable<Alert>}) {
  return (
    <div className="ga-row">
      <span className="ga-icon">
        {a.kind === 'volume' && <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.7} strokeLinecap="round" strokeLinejoin="round"><path d="M11 5 6 9H3v6h3l5 4zM15.5 8.5a5 5 0 0 1 0 7M18 6a8.5 8.5 0 0 1 0 12" /></svg>}
        {a.kind === 'caps' && <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.7} strokeLinecap="round" strokeLinejoin="round"><path d="M12 4 4 13h4v4h8v-4h4zM8 20h8" /></svg>}
        {a.kind === 'message' && <i className="ga-wa">W</i>}
      </span>
      <b>{a.label}</b>
      {a.kind === 'message' && <span className="ga-detail">{a.detail}</span>}
      <span className="ga-grow" />
      {a.level !== undefined && <><span className="ga-tide"><TideLine level={a.level} rows={2} cell={2} /></span><span className="figure ga-detail">{a.detail}</span></>}
    </div>
  );
}

export function Home({greet, welcome}: {greet: string; welcome: boolean}) {
  return (
    <div className="gh">
      <div className="gh-hero">
        <div className="gh-glim"><Glim mood={welcome ? 'happy' : 'idle'} scale={3} label="Glim" /></div>
        <div className="gh-words">
          <b>{welcome ? 'Hi, Alifian' : `${greet}, Alifian`}</b>
          <div className="gh-temp"><span className="figure">28°</span><span><i>Partly cloudy</i><small>H 31° · L 25°</small></span></div>
          <small>Only 1 of 6 forecasts have rain: fine to go.</small>
        </div>
        <Spark />
      </div>
      <div className="gh-cards">
        <div className="gh-card play"><small>Playing</small><i>Nothing playing</i></div>
        <div className="gh-card"><small>Focus</small><span className="figure muted">25 min</span><em className="gh-go"><svg width="9" height="9" viewBox="0 0 10 10" fill="currentColor"><path d="M2 1l7 4-7 4z" /></svg></em></div>
        <div className="gh-card"><small>Today, Tue 15</small><i>Deep work: Harbor</i><small>14:00</small></div>
      </div>
    </div>
  );
}

function Spark() {
  const pts = [31, 32, 32, 32, 32, 31, 30, 30];
  const d = pts.map((v, i) => `${i ? 'L' : 'M'}${i * 17 + 4} ${46 - (v - 29) * 9}`).join(' ');
  return (
    <svg className="gh-spark" viewBox="0 0 126 64" aria-hidden>
      <path d={d} fill="none" stroke="#7FB4D6" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
      {pts.map((v, i) => <circle key={i} cx={i * 17 + 4} cy={46 - (v - 29) * 9} r={i === 2 ? 3 : 1.6} fill="#E8EEF0" />)}
    </svg>
  );
}

export function Music() {
  return (
    <div className="gm">
      <Cover className="gm-cover" />
      <div className="gm-words">
        <b>The Feeling</b><span>Steve Lacy</span>
        <div className="gm-line"><TideLine level={0.4} live rows={2} cell={2} /></div>
        <p className="gm-lyric"><s>Synced lyrics come from LRCLIB</s><br />and the line that plays is lit</p>
      </div>
    </div>
  );
}

export function Focus() {
  const [run, setRun] = useState(false);
  const [left, setLeft] = useState(25 * 60);
  useEffect(() => {
    if (!run) return;
    const t = setInterval(() => setLeft(v => Math.max(0, v - 1)), 1000);
    return () => clearInterval(t);
  }, [run]);
  const f = (n: number) => `${String(Math.floor(n / 60)).padStart(2, '0')}:${String(n % 60).padStart(2, '0')}`;
  const frac = left / (25 * 60);
  return (
    <div className="gf">
      <svg width="96" height="96" viewBox="0 0 96 96" aria-hidden>
        <circle cx="48" cy="48" r="42" fill="none" stroke="#1A2126" strokeWidth="6" />
        <circle cx="48" cy="48" r="42" fill="none" stroke="#5ED3B1" strokeWidth="6" strokeLinecap="round" strokeDasharray={`${frac * 264} 264`} transform="rotate(-90 48 48)" style={{transition: 'stroke-dasharray 1s linear'}} />
      </svg>
      <span className="gf-time figure">{f(left)}</span>
      <div className="gf-side">
        <div className="gf-seg"><b>Pomodoro</b><span>Timer</span><span>Stopwatch</span></div>
        <div className="gf-btns">
          <button className="go" onClick={() => setRun(r => !r)}>{run ? 'Pause' : 'Start focus'}</button>
          <button onClick={() => { setRun(false); setLeft(25 * 60); }}>Stop</button>
        </div>
        <small>Focus 25 min · break 5 min</small>
      </div>
    </div>
  );
}

export function Weather() {
  const pts = [31, 32, 32, 32, 32, 31, 30, 30, 29, 29];
  const d = pts.map((v, i) => `${i ? 'L' : 'M'}${i * 42 + 10} ${70 - (v - 28) * 14}`).join(' ');
  return (
    <div className="gw">
      <div className="gw-top"><span className="figure gw-big">32°</span><div><b>Overcast</b><small>H 32° · L 27° · Feels 36°</small><small>64% · 11 km/h</small></div><span className="gw-loc">Jakarta · °C</span></div>
      <div className="gw-note">No rain expected for the next 12 hours</div>
      <svg viewBox="0 0 430 90" className="gw-line" aria-hidden>
        <path d={d} fill="none" stroke="#7FB4D6" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
        {pts.map((v, i) => <g key={i}><circle cx={i * 42 + 10} cy={70 - (v - 28) * 14} r="2.4" fill="#E8EEF0" /><text x={i * 42 + 10} y={70 - (v - 28) * 14 - 9} textAnchor="middle" fontSize="10" fill="#9AA7AD">{v}°</text></g>)}
      </svg>
    </div>
  );
}

export function Inbox() {
  const rows = [
    {c: '#25D366', t: 'W', a: 'Rani', b: 'are we still on for 3?', w: 'now'},
    {c: '#E5766B', t: 'M', a: 'Mail', b: 'Your invoice for December', w: '4m'},
    {c: '#7FB4D6', t: 'S', a: 'Slack', b: 'Dewi: the build is green', w: '12m'},
  ];
  return (
    <div className="gi-inbox">
      {rows.map(r => (
        <div key={r.a} className="gi-row"><i style={{background: r.c}}>{r.t}</i><span><b>{r.a}</b><small>{r.b}</small></span><small>{r.w}</small></div>
      ))}
    </div>
  );
}

/** A message as Glim brings it: she holds it out with the app, the sender and all of the text. */
export function MessageCard() {
  return (
    <div className="gmsg">
      <div className="gmsg-glim"><Glim mood="curious" scale={2.6} label="Glim" /><i>W</i></div>
      <div className="gmsg-words">
        <small>WhatsApp</small>
        <b>Rani</b>
        <p>are we still on for 3? I can move it to 4 if you need more time, just tell me and I will book the room.</p>
      </div>
    </div>
  );
}

/** Calendar with the day summarised and one event opened. */
export function CalendarView() {
  const days = [['Sun', 13], ['Mon', 14], ['Tue', 15], ['Wed', 16], ['Thu', 17], ['Fri', 18], ['Sat', 19]] as const;
  return (
    <div className="gcal">
      <div className="gcal-chips"><span>3 events</span><span>3.5 h booked</span><span>2 due this week</span><span>Deep work in 40 min</span></div>
      <div className="gcal-week">{days.map(([d, n]) => <div key={d} className={n === 15 ? 'on' : ''}><small>{d}</small><b className="figure">{n}</b><i /></div>)}</div>
      <div className="gcal-list">
        <div className="gcal-ev"><i style={{background: '#7FB4D6'}} /><span><b>Standup</b><small>10:00 – 10:15</small></span><button>Join</button></div>
        <div className="gcal-ev sel"><i style={{background: '#FF7AA2'}} /><span><b>Deep work: Harbor</b><small>14:00 – 16:00 · 2 h · Studio calendar</small></span></div>
        <div className="gcal-ev"><i style={{background: '#B692F6'}} /><span><b>Design review</b><small>16:30 – 17:00</small></span></div>
      </div>
    </div>
  );
}
