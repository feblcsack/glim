// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// A button with a specular highlight, in the manner of React Bits' Specular Button: a glass pill whose edge and
// surface catch a light that follows the pointer (and drifts on its own when nothing points at it). Written for
// Glim: ink glass, a sea glass rim, no dependency.

import {useRef, type ReactNode, type PointerEvent} from 'react';

export function SpecularButton({href, children, className = '', label}: {href: string; children: ReactNode; className?: string; label?: string}) {
  const ref = useRef<HTMLAnchorElement>(null);
  const move = (e: PointerEvent<HTMLAnchorElement>) => {
    const el = ref.current;
    if (!el) return;
    const r = el.getBoundingClientRect();
    el.style.setProperty('--sx', `${e.clientX - r.left}px`);
    el.style.setProperty('--sy', `${e.clientY - r.top}px`);
  };
  return (
    <a ref={ref} href={href} aria-label={label} className={`specular ${className}`} onPointerMove={move}
       onPointerLeave={() => { ref.current?.style.removeProperty('--sx'); ref.current?.style.removeProperty('--sy'); }}>
      <span className="specular-rim" aria-hidden />
      <span className="specular-sheen" aria-hidden />
      <span className="specular-in">{children}</span>
    </a>
  );
}
