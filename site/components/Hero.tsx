// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

import {REPO, VERSION} from '@/lib/site';
import {count, useRepo} from '@/lib/useRepo';
import {Demo} from './Demo';
import {Pond} from './Pond';
import {OsMark, OS_NAMES, osHref, useOs} from './Os';
import './micro.css';

export function Hero() {
  const os = useOs();
  const repo = useRepo();

  return (
    <header className="hero" id="top">
      <div className="hero-words">
        <h1>A jellyfish lives in your notch.</h1>
        <p className="lede">
          Glim turns the top of your screen into a little island: music with its lyrics, your timer, your day, a shelf
          for files and Claude Code&apos;s questions. When it&apos;s closed, only her 8-bit eyes are left, and they
          show what you&apos;re up to: coding, chatting, watching, or rain on the way.
        </p>
        <div className="actions">
          <a className="btn-primary btn-os" href={osHref(os)} aria-label={`Download Glim for ${OS_NAMES[os]}`} title={`Download for ${OS_NAMES[os]}`}><OsMark os={os} size={26} /></a>
          <a className="btn-quiet" href={REPO}><GitHubMark />Star on GitHub{repo.stars !== null && <span className="figure">{count(repo.stars)}</span>}</a>
        </div>
        <p className="meta">
          <span className="figure">{count(repo.downloads)}</span> downloads · version {repo.version ?? VERSION} · macOS 13 or later, Windows 11, GNOME
        </p>
      </div>

      <Pond />
      <div className="hero-demo">
        <Demo />
      </div>
    </header>
  );
}

export {OsMark};

export function GitHubMark() {
  return <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden><path d="M12 2a10 10 0 0 0-3.2 19.5c.5.1.7-.2.7-.5v-1.7c-2.8.6-3.4-1.3-3.4-1.3-.5-1.2-1.1-1.5-1.1-1.5-.9-.6.1-.6.1-.6 1 .1 1.5 1 1.5 1 .9 1.6 2.4 1.1 3 .9.1-.7.4-1.1.6-1.4-2.2-.3-4.6-1.1-4.6-5 0-1.1.4-2 1-2.7-.1-.3-.4-1.3.1-2.7 0 0 .8-.3 2.8 1a9.6 9.6 0 0 1 5 0c1.9-1.3 2.8-1 2.8-1 .5 1.4.2 2.4.1 2.7.6.7 1 1.6 1 2.7 0 3.9-2.3 4.7-4.6 4.9.4.3.7.9.7 1.9V21c0 .3.2.6.7.5A10 10 0 0 0 12 2z" /></svg>;
}
