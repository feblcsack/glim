// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// Cove's island as the Mac app draws it (macos/Sources/Cove/Island, Pages): the same sizes, type and colours, with
// plausible sample data. The shape grows by animating its clip, not its size.

import type {ReactNode} from 'react';
import {Glim, TideLine} from './Pixels';

export type IslandScene =
  | {kind: 'closed'; playing?: boolean; timer?: string; time?: string}
  | {kind: 'alert'; icon: IconName; title: string; detail?: string; level?: number; tone?: string; live?: boolean; pip?: string}
  | {kind: 'open'; page: Page}
  | {kind: 'low'};

export type Page = 'home' | 'music' | 'lyrics' | 'focus' | 'tasks' | 'bottles' | 'agents' | 'assistant' | 'harbor' | 'devices';

const OPEN = {w: 600, h: 312};
const SIZES = {closed: {w: 300, h: 34}, alert: {w: 400, h: 84}, open: OPEN, low: {w: 180, h: 5}};

export function Island({scene, onEnter, onLeave, onPage, scale = 1}: {scene: IslandScene; onEnter?: () => void; onLeave?: () => void; onPage?: (p: Page) => void; scale?: number}) {
  const size = SIZES[scene.kind];
  const radius = scene.kind === 'open' ? 22 : scene.kind === 'low' ? 3 : 14;
  const side = (OPEN.w - size.w) / 2;
  const clip = `inset(0px ${side}px ${OPEN.h - size.h}px ${side}px round 0 0 ${radius}px ${radius}px)`;
  return (
    <div className="island-frame" style={{width: OPEN.w * scale, height: OPEN.h * scale}}>
      <div className="island" style={{clipPath: clip, WebkitClipPath: clip, transform: `scale(${scale})`}}
        onMouseEnter={onEnter} onMouseLeave={onLeave}>
        <div className={`island-layer ${scene.kind === 'closed' ? 'shown' : ''}`} style={{width: SIZES.closed.w, height: SIZES.closed.h}}>
          {scene.kind === 'closed' && <Closed scene={scene} />}
        </div>
        <div className={`island-layer ${scene.kind === 'alert' ? 'shown' : ''}`} style={{width: SIZES.alert.w, height: SIZES.alert.h}}>
          {scene.kind === 'alert' && <Alert scene={scene} />}
        </div>
        <div className={`island-layer ${scene.kind === 'open' ? 'shown' : ''}`} style={{width: OPEN.w, height: OPEN.h}}>
          {scene.kind === 'open' && <Open page={scene.page} onPage={onPage} />}
        </div>
      </div>
    </div>
  );
}

function Closed({scene}: {scene: Extract<IslandScene, {kind: 'closed'}>}) {
  return (
    <div className="closed">
      <span className="figure">{scene.time ?? '9:41'}</span>
      {scene.timer ? <span className="figure accent">{scene.timer}</span> : scene.playing ? <Bars /> : <Glim mood="idle" scale={0.9} />}
    </div>
  );
}

function Bars() {
  return <span className="bars" aria-label="Playing"><i /><i /><i /></span>;
}

function Alert({scene}: {scene: Extract<IslandScene, {kind: 'alert'}>}) {
  return (
    <div className="alert">
      <span className="alert-icon" style={{color: scene.tone ?? '#E8EEF0'}}><Icon name={scene.icon} size={18} /></span>
      <span className="alert-words">
        <b>{scene.title}</b>
        {scene.detail && <small>{scene.detail}</small>}
      </span>
      {scene.level !== undefined
        ? <span className="alert-level"><TideLine level={scene.level} live={scene.live} fill={scene.tone ?? '#5ED3B1'} /></span>
        : <Glim mood={scene.pip ?? 'idle'} scale={1.1} />}
    </div>
  );
}

const TABS: {page: Page; icon: IconName}[] = [
  {page: 'home', icon: 'home'}, {page: 'music', icon: 'music'}, {page: 'focus', icon: 'timer'}, {page: 'tasks', icon: 'list'},
  {page: 'agents', icon: 'terminal'}, {page: 'devices', icon: 'headphones'}, {page: 'harbor', icon: 'harbor'},
];

function Open({page, onPage}: {page: Page; onPage?: (p: Page) => void}) {
  const tab = page === 'lyrics' ? 'music' : page === 'bottles' ? 'tasks' : page === 'assistant' ? 'agents' : page;
  return (
    <div className="open">
      <div className="open-head">
        {TABS.map(t => <button key={t.page} type="button" aria-label={t.page} aria-pressed={t.page === tab} disabled={!onPage} onClick={() => onPage?.(t.page)} className={`tab ${t.page === tab ? 'on' : ''}`}><Icon name={t.icon} size={14} /></button>)}
        <span className="grow" />
        <span className="figure">9:41</span>
      </div>
      <div className="open-body">{PAGES[page]}</div>
    </div>
  );
}

function Card({title, children}: {title: string; children: ReactNode}) {
  return <div className="card"><small>{title}</small>{children}</div>;
}

function Row({children}: {children: ReactNode}) {
  return <div className="row">{children}</div>;
}

const COVER = (
  <div className="cover" aria-hidden>
    <svg viewBox="0 0 16 16" shapeRendering="crispEdges">
      <rect width="16" height="16" fill="#1A3B4A" />
      <rect y="9" width="16" height="7" fill="#2E8F76" />
      <rect y="11" width="16" height="5" fill="#5ED3B1" />
      <rect x="10" y="3" width="3" height="3" fill="#E6B65C" />
      <rect x="2" y="12" width="2" height="1" fill="#D7F3EA" /><rect x="7" y="13" width="3" height="1" fill="#D7F3EA" />
    </svg>
  </div>
);

const PAGES: Record<Page, ReactNode> = {
  home: (
    <div className="grid3">
      <Card title="Playing">
        <div className="media">{COVER}<div><b>Low Tide</b><small>Harbour Lights</small></div></div>
        <TideLine level={0.42} live rows={2} />
      </Card>
      <Card title="Focus"><span className="figure big">18:24</span><TideLine level={0.26} live rows={2} /></Card>
      <Card title="Today, Tue 15"><b>Design review</b><small>14:00 · Meet</small><span className="spacer" /><div className="inline"><span className="figure dim">82%</span><TideLine level={0.82} rows={2} /></div></Card>
    </div>
  ),
  music: (
    <div className="music">
      <div className="cover big-cover">{COVER}</div>
      <div className="music-side">
        <b className="title">Low Tide</b>
        <small>Harbour Lights · Night Ferry</small>
        <span className="spacer" />
        <TideLine level={0.38} live rows={3} />
        <div className="times figure"><span>1:24</span><span>3:41</span></div>
        <div className="controls"><Icon name="back" size={16} /><Icon name="pause" size={20} /><Icon name="forward" size={16} /></div>
      </div>
    </div>
  ),
  lyrics: (
    <div className="music">
      <div className="cover big-cover">{COVER}</div>
      <div className="music-side lyrics">
        <small className="past">Lanterns on the water</small>
        <b className="now">We drift where the harbour sleeps</b>
        <small>Count the boats till morning</small>
        <span className="spacer" />
        <TideLine level={0.55} live rows={3} />
      </div>
    </div>
  ),
  focus: (
    <div className="focus">
      <div className="inline baseline"><span className="figure hero">18:24</span><small>Focus · 2 of 4</small></div>
      <TideLine level={0.26} live rows={4} />
      <div className="inline">
        <span className="btn primary">Pause</span><span className="btn">Skip</span><span className="grow" />
        <span className="choice"><span>Silence</span><span className="on">Waves</span><span>Rain</span></span>
      </div>
    </div>
  ),
  tasks: (
    <div className="list">
      <span className="choice"><span className="on">Tasks</span><span>Reminders</span><span>Bottles</span></span>
      <Row><span className="box on" />Record the Harbor demo</Row>
      <Row><span className="box" />Reply to Rani about the icons</Row>
      <Row><span className="box" />Book the ferry for Saturday</Row>
    </div>
  ),
  bottles: (
    <div className="list">
      <span className="choice"><span>Tasks</span><span>Reminders</span><span className="on">Bottles</span></span>
      <Row><Icon name="waves" size={14} />Export the app icons<span className="grow" /><small>When Figma opens</small></Row>
      <Row><Icon name="waves" size={14} />Water the plant<span className="grow" /><small>On Studio 5G</small></Row>
      <Row><Icon name="mail" size={14} />Call the bank before 3<span className="grow" /><small>Washed up</small></Row>
    </div>
  ),
  agents: (
    <div className="ask">
      <Card title="Claude Code asks · shop">
        <small>Bash</small>
        <code>git push origin main</code>
        <div className="inline"><span className="btn primary">Allow</span><span className="btn">Always</span><span className="btn">Deny</span></div>
      </Card>
    </div>
  ),
  assistant: (
    <div className="ask">
      <div className="field">Install VLC for me</div>
      <p>VLC isn&apos;t installed. This puts it in Applications with Homebrew.</p>
      <code>brew install --cask vlc</code>
      <div className="inline"><span className="btn primary">Run</span><span className="btn">Deny</span></div>
    </div>
  ),
  harbor: (
    <div className="list">
      <div className="pair"><small>Pair with Studio PC</small><span className="figure code">482 913</span><div className="inline"><span className="btn primary">They match</span><span className="btn">Cancel</span></div></div>
      <Row><span className="dot good" /><Icon name="pc" size={14} />ThinkPad<span className="grow" /><small>Paired</small></Row>
    </div>
  ),
  devices: (
    <div className="list">
      {[['laptop', 'MacBook Air', 0.82], ['headphones', 'AirPods Pro', 0.64], ['mouse', 'MX Master 3S', 0.18]].map(([icon, name, level]) => (
        <Row key={name as string}><Icon name={icon as IconName} size={14} />{name}<span className="grow" />
          <span className="row-tide"><TideLine level={level as number} rows={2} fill={(level as number) < 0.2 ? '#E5766B' : '#5ED3B1'} /></span>
          <span className="figure dim">{Math.round((level as number) * 100)}%</span></Row>
      ))}
    </div>
  ),
};

// Line icons at one stroke, as the app's (lucide-like on the site).
export type IconName = 'home' | 'music' | 'timer' | 'list' | 'terminal' | 'headphones' | 'harbor' | 'bolt' | 'volume' | 'mail' | 'waves' | 'back' | 'forward' | 'pause' | 'pc' | 'laptop' | 'mouse' | 'video' | 'moon' | 'copy' | 'calendar' | 'sun' | 'cloud' | 'note' | 'prompter';

const PATHS: Record<IconName, string> = {
  home: 'M3 10.5 12 3l9 7.5V21h-6v-6H9v6H3z',
  music: 'M9 18V5l11-2v13M9 18a3 3 0 1 1-6 0 3 3 0 0 1 6 0zm11-2a3 3 0 1 1-6 0 3 3 0 0 1 6 0z',
  timer: 'M10 2h4M12 14l3-3M12 22a8 8 0 1 0 0-16 8 8 0 0 0 0 16z',
  list: 'M9 6h12M9 12h12M9 18h12M4 6h.01M4 12h.01M4 18h.01',
  terminal: 'M4 17l6-6-6-6M12 19h8',
  headphones: 'M3 18v-6a9 9 0 0 1 18 0v6M21 19a2 2 0 0 1-2 2h-1v-6h3zM3 19a2 2 0 0 0 2 2h1v-6H3z',
  harbor: 'M12 3v4M5 21h14M8 21l1-11h6l1 11M9 10V7h6v3',
  bolt: 'M13 2 4 14h7l-1 8 9-12h-7z',
  volume: 'M11 5 6 9H2v6h4l5 4zM15.5 8.5a5 5 0 0 1 0 7M19 5a10 10 0 0 1 0 14',
  mail: 'M3 7l9 6 9-6M3 6h18v12H3z',
  waves: 'M2 8c2 0 2-2 5-2s3 2 5 2 2-2 5-2 3 2 5 2M2 14c2 0 2-2 5-2s3 2 5 2 2-2 5-2 3 2 5 2',
  back: 'M19 20 9 12l10-8zM5 19V5',
  forward: 'M5 4l10 8-10 8zM19 5v14',
  pause: 'M7 4h3v16H7zM14 4h3v16h-3z',
  pc: 'M3 4h18v12H3zM8 20h8M12 16v4',
  laptop: 'M4 5h16v11H4zM2 19h20',
  mouse: 'M12 2a6 6 0 0 1 6 6v8a6 6 0 0 1-12 0V8a6 6 0 0 1 6-6zM12 6v4',
  video: 'M3 6h13v12H3zM16 10l5-3v10l-5-3',
  moon: 'M21 12.8A9 9 0 1 1 11.2 3 7 7 0 0 0 21 12.8z',
  copy: 'M8 8h12v12H8zM4 16V4h12',
  calendar: 'M4 6h16v15H4zM4 10h16M8 3v4M16 3v4',
  sun: 'M12 17a5 5 0 1 0 0-10 5 5 0 0 0 0 10zM12 1v2M12 21v2M4.2 4.2l1.4 1.4M18.4 18.4l1.4 1.4M1 12h2M21 12h2M4.2 19.8l1.4-1.4M18.4 5.6l1.4-1.4',
  cloud: 'M17.5 19H7a5 5 0 1 1 1-9.9A6 6 0 0 1 19.5 11a4 4 0 0 1-2 8z',
  note: 'M5 3h14v14l-4 4H5zM15 21v-4h4M9 8h6M9 12h4',
  prompter: 'M4 5h16M4 10h10M4 15h16M4 20h8',
};

export function Icon({name, size = 16}: {name: IconName; size?: number}) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.6}
      strokeLinecap="round" strokeLinejoin="round" aria-hidden>
      <path d={PATHS[name]} />
    </svg>
  );
}
