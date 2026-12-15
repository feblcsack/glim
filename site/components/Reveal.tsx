// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// Anything marked data-reveal fades up the first time it scrolls into view. Without JS or with reduced motion it is simply there.

import {useEffect} from 'react';

export function Reveal() {
  useEffect(() => {
    const els = Array.from(document.querySelectorAll<HTMLElement>('[data-reveal]'));
    if (matchMedia('(prefers-reduced-motion: reduce)').matches || !('IntersectionObserver' in window)) return;
    els.forEach((el, i) => { el.classList.add('rv'); el.style.setProperty('--rv-d', `${(i % 4) * 70}ms`); });
    const io = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { e.target.classList.add('rv-in'); io.unobserve(e.target); } }), {rootMargin: '0px 0px -8% 0px'});
    els.forEach(el => io.observe(el));
    return () => io.disconnect();
  }, []);
  return null;
}
