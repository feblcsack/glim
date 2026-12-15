// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

import {useEffect, useState} from 'react';
import {DOWNLOADS, REPO, VERSION, detectOs, type Os} from '@/lib/site';
import {count, useRepo} from '@/lib/useRepo';
import {Demo} from './Demo';
import {Pond} from './Pond';
import './micro.css';

const NAMES: Record<Os, string> = {macos: 'macOS', windows: 'Windows', linux: 'Linux'};

export function Hero() {
  const [os, setOs] = useState<Os>('macos');
  const repo = useRepo();
  useEffect(() => {
    setOs(detectOs());
  }, []);

  return (
    <header className="hero" id="top">
      <div className="hero-words">
        <p className="label">Free for Mac · open source</p>
        <h1>A jellyfish lives in your notch.</h1>
        <p className="lede">
          Glim turns the top of your screen into a little island: music with its lyrics, your timer, your day, a shelf
          for files and Claude Code&apos;s questions. When it&apos;s closed, only her 8-bit eyes are left, and they
          show what you&apos;re up to: coding, chatting, watching, or rain on the way.
        </p>
        <div className="actions">
          {os === 'macos'
            ? <a className="btn-primary" href={DOWNLOADS.macos}><OsMark os="macos" />Download for macOS</a>
            : <a className="btn-primary" href="/docs/install/"><OsMark os={os} />Get it for {NAMES[os]}</a>}
          <a className="btn-quiet" href={REPO}><GitHubMark />Star on GitHub{repo.stars !== null && <span className="figure">{count(repo.stars)}</span>}</a>
        </div>
        <p className="meta">
          <span className="figure">{count(repo.downloads)}</span> downloads · version {repo.version ?? VERSION} · macOS 13 or later, Intel and Apple silicon
        </p>
      </div>

      <Pond />
      <div className="hero-demo">
        <span className="sticker s1">free forever</span><span className="sticker s2">~0.4% cpu</span><span className="sticker s3">open source</span>
        <Demo />
      </div>
      <svg className="wave" viewBox="0 0 1200 36" preserveAspectRatio="none" aria-hidden><path d="M0 18 Q 50 0 100 18 T 200 18 T 300 18 T 400 18 T 500 18 T 600 18 T 700 18 T 800 18 T 900 18 T 1000 18 T 1100 18 T 1200 18" fill="none" stroke="#5ED3B1" strokeOpacity=".35" strokeWidth="2" /></svg>
    </header>
  );
}

export function OsMark({os}: {os: Os}) {
  if (os === 'windows') return <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden><path d="M3 5.5 10.5 4.5v7H3zM11.5 4.4 21 3v8.5h-9.5zM3 12.5h7.5v7L3 18.5zM11.5 12.5H21V21l-9.5-1.4z" /></svg>;
  if (os === 'linux') return <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" aria-hidden><path d="M4 17l6-6-6-6M12 19h8" /></svg>;
  return <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden><path d="M16.4 12.6c0-2.4 2-3.6 2.1-3.7-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9-.8 0-1.9-.9-3.2-.8-1.6 0-3.1 1-4 2.4-1.7 3-.4 7.4 1.2 9.8.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.1-.8s1.9.8 3.2.8c1.3 0 2.1-1.2 2.9-2.4.9-1.3 1.3-2.7 1.3-2.8 0 0-2.5-1-2.5-3.9zM14 5.5c.7-.8 1.1-1.9 1-3-1 0-2.1.7-2.8 1.5-.6.7-1.2 1.8-1 2.9 1 .1 2.1-.6 2.8-1.4z" /></svg>;
}

export function GitHubMark() {
  return <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden><path d="M12 2a10 10 0 0 0-3.2 19.5c.5.1.7-.2.7-.5v-1.7c-2.8.6-3.4-1.3-3.4-1.3-.5-1.2-1.1-1.5-1.1-1.5-.9-.6.1-.6.1-.6 1 .1 1.5 1 1.5 1 .9 1.6 2.4 1.1 3 .9.1-.7.4-1.1.6-1.4-2.2-.3-4.6-1.1-4.6-5 0-1.1.4-2 1-2.7-.1-.3-.4-1.3.1-2.7 0 0 .8-.3 2.8 1a9.6 9.6 0 0 1 5 0c1.9-1.3 2.8-1 2.8-1 .5 1.4.2 2.4.1 2.7.6.7 1 1.6 1 2.7 0 3.9-2.3 4.7-4.6 4.9.4.3.7.9.7 1.9V21c0 .3.2.6.7.5A10 10 0 0 0 12 2z" /></svg>;
}
