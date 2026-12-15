// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// One listener for every glass button: it tells the button under the pointer where the light is (--sx, --sy), which
// the CSS turns into the specular highlight and the lit edge. Touch gets it too, where the finger lands.

import {useEffect} from 'react';

const GLASS = '.btn-primary, .btn-quiet, .tb-star, .glass';

export function Glass() {
  useEffect(() => {
    let last: HTMLElement | null = null;
    const move = (e: PointerEvent) => {
      const el = (e.target as Element | null)?.closest?.(GLASS) as HTMLElement | null;
      if (last && last !== el) { last.style.removeProperty('--sx'); last.style.removeProperty('--sy'); }
      last = el;
      if (!el) return;
      const r = el.getBoundingClientRect();
      el.style.setProperty('--sx', `${e.clientX - r.left}px`);
      el.style.setProperty('--sy', `${e.clientY - r.top}px`);
    };
    document.addEventListener('pointermove', move, {passive: true});
    document.addEventListener('pointerdown', move, {passive: true});
    return () => { document.removeEventListener('pointermove', move); document.removeEventListener('pointerdown', move); };
  }, []);
  return null;
}
