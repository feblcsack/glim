// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

import {useEffect, useState} from 'react';
import {DOWNLOADS, LINUX_INSTALL, RELEASES, VERSION, detectOs, type Os} from '@/lib/site';
import {OsMark} from './Os';

const PLATFORMS: {os: Os; name: string; needs: string; href: string; button: string; after: string}[] = [
  {os: 'macos', name: 'macOS', needs: 'macOS 13 or later, Intel and Apple silicon', href: DOWNLOADS.macos, button: 'Download Glim.dmg',
    after: 'Open the disk image and drag Glim to Applications. The first time, right-click Glim and choose Open: it isn’t notarized yet.'},
  {os: 'windows', name: 'Windows', needs: 'Windows 11, x64', href: DOWNLOADS.windows, button: 'Download Glim-Setup.exe',
    after: 'Run the setup. Windows may show SmartScreen because the setup isn’t signed yet: choose More info, then Run anyway.'},
  {os: 'linux', name: 'Linux', needs: 'GNOME Shell 46 to 51', href: '/docs/install/#linux', button: 'Install on GNOME',
    after: 'Run the one line below. It installs the daemon and the Shell extension for you.'},
];

export function Install() {
  const [os, setOs] = useState<Os | null>(null);
  const [copied, setCopied] = useState(false);
  useEffect(() => setOs(detectOs()), []);
  const copy = async () => {
    await navigator.clipboard.writeText(LINUX_INSTALL);
    setCopied(true);
    setTimeout(() => setCopied(false), 1600);
  };
  return (
    <section className="install" id="install">
      <h2>Bring Glim home.</h2>
      <p className="lede">One universal app for every Mac since 2017, a setup for Windows 11 and a GNOME extension. Version {VERSION}, from GitHub Releases.</p>
      <div className="platforms">
        {PLATFORMS.map(p => (
          <div key={p.os} className={`platform ${os === p.os ? 'yours' : ''}`}>
            <div className="platform-head">
              <OsMark os={p.os} />
              <div><b>{p.name}</b><small>{p.needs}</small></div>
              {os === p.os && <span className="yours-tag">Your computer</span>}
            </div>
            <a className="btn-primary small" href={p.href}>{p.button}<Arrow /></a>
            <p>{p.after}</p>
          </div>
        ))}
      </div>
      <div className="command">
        <code>{LINUX_INSTALL}</code>
        <button onClick={copy}>{copied ? 'Copied' : 'Copy'}</button>
      </div>
    </section>
  );
}

function Arrow() {
  return <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" aria-hidden><path d="M7 17 17 7M8 7h9v9" /></svg>;
}
