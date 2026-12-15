// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The wait between pages: a still sea, a lattice of light and Glim rising through it. Shown when a link to another
// page of the site is followed, and for a moment as the next page arrives, so the cut is never bare.

import {useEffect, useState} from 'react';
import {Glim} from './Pixels';
import {LatticeLoader} from './Micro';

const KEY = 'glim-nav';

export function Transition() {
  const [shown, setShown] = useState(false);
  const [leaving, setLeaving] = useState(false);

  useEffect(() => {
    if (sessionStorage.getItem(KEY)) {
      sessionStorage.removeItem(KEY);
      setShown(true);
      const t = setTimeout(() => { setLeaving(true); setTimeout(() => { setShown(false); setLeaving(false); }, 420); }, 650);
      return () => clearTimeout(t);
    }
  }, []);

  useEffect(() => {
    const click = (e: MouseEvent) => {
      if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
      const a = (e.target as Element).closest?.('a');
      if (!a || a.target === '_blank' || a.hasAttribute('download')) return;
      const url = new URL(a.href, location.href);
      if (url.origin !== location.origin || (url.pathname === location.pathname && url.search === location.search)) return;
      if (url.pathname.match(/\.[a-z0-9]+$/i)) return;
      e.preventDefault();
      sessionStorage.setItem(KEY, '1');
      setLeaving(false);
      setShown(true);
      setTimeout(() => { location.href = url.href; }, 520);
    };
    document.addEventListener('click', click);
    return () => document.removeEventListener('click', click);
  }, []);

  if (!shown) return null;
  return (
    <div className={`transition ${leaving ? 'leaving' : ''}`} role="status" aria-label="Loading the next page">
      <div className="transition-sea" aria-hidden>
        {Array.from({length: 10}, (_, i) => <b key={i} style={{left: `${(i * 29 + 7) % 100}%`, animationDelay: `${(i * 0.37) % 2}s`, width: 3 + (i % 3) * 2, height: 3 + (i % 3) * 2}} />)}
      </div>
      <div className="transition-core">
        <div className="transition-glim"><Glim mood="dance" scale={6} label="" /></div>
        <LatticeLoader size={7} cell={10} />
        <small>Surfacing</small>
      </div>
    </div>
  );
}
