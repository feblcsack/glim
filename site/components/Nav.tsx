// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The top bar: the mark, a pill of links with a jelly that slides to the one you point at or are reading, the star
// count and the download.

import {useEffect, useRef, useState} from 'react';
import {REPO} from '@/lib/site';
import {Eyes} from './Eyes';
import {OsMark, OS_NAMES, osHref, useOs} from './Os';
import {SpecularButton} from './Specular';
import {count, useRepo} from '@/lib/useRepo';

const LINKS = [
  {href: '#looks', label: 'Look', id: 'looks'}, {href: '#eyes', label: 'Eyes', id: 'eyes'}, {href: '#music', label: 'Features', id: 'music'}, {href: '#touches', label: 'Details', id: 'touches'},
  {href: '/docs/', label: 'Docs', id: ''}, {href: '#install', label: 'Install', id: 'install'}, {href: '#faq', label: 'FAQ', id: 'faq'},
];

export function Nav() {
  const repo = useRepo();
  const os = useOs();
  const [menu, setMenu] = useState(false);
  const [active, setActive] = useState<string>('');
  const [hover, setHover] = useState<number | null>(null);
  const [blob, setBlob] = useState({x: 0, w: 0, on: false});
  const [scrolled, setScrolled] = useState(false);
  const pill = useRef<HTMLDivElement>(null);
  const links = useRef<(HTMLAnchorElement | null)[]>([]);

  useEffect(() => {
    const onScroll = () => {
      setScrolled(window.scrollY > 8);
      let cur = '';
      for (const l of LINKS) { const el = l.id && document.getElementById(l.id); if (el && el.getBoundingClientRect().top < window.innerHeight * 0.4) cur = l.id; }
      setActive(cur);
    };
    onScroll();
    window.addEventListener('scroll', onScroll, {passive: true});
    return () => window.removeEventListener('scroll', onScroll);
  }, []);

  useEffect(() => {
    document.body.style.overflow = menu ? 'hidden' : '';
    const esc = (e: KeyboardEvent) => e.key === 'Escape' && setMenu(false);
    window.addEventListener('keydown', esc);
    return () => { window.removeEventListener('keydown', esc); document.body.style.overflow = ''; };
  }, [menu]);

  const target = hover ?? LINKS.findIndex(l => l.id && l.id === active);
  useEffect(() => {
    const el = target >= 0 ? links.current[target] : null;
    if (!el || !pill.current) return setBlob(b => ({...b, on: false}));
    setBlob({x: el.offsetLeft, w: el.offsetWidth, on: true});
  }, [target]);

  return (
    <header className={`topbar ${scrolled || menu ? 'scrolled' : ''} ${menu ? 'menu-open' : ''}`}>
      <a className="logo" href="#top" onClick={() => setMenu(false)}><img src="/icon-64.png" width={24} height={24} alt="" />Glim</a>
      <nav className="tb-pill" ref={pill} aria-label="Main" onMouseLeave={() => setHover(null)}>
        <span className="tb-blob" style={{transform: `translateX(${blob.x}px)`, width: blob.w, opacity: blob.on ? 1 : 0}} aria-hidden />
        {LINKS.map((l, i) => (
          <a key={l.label} href={l.href} ref={el => { links.current[i] = el; }} className={i === target ? 'on' : ''} onMouseEnter={() => setHover(i)}>{l.label}</a>
        ))}
      </nav>
      <div className="tb-right">
        <a className="tb-star" href={REPO} aria-label="Star Glim on GitHub">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden><path d="M12 2a10 10 0 0 0-3.2 19.5c.5.1.7-.2.7-.5v-1.7c-2.8.6-3.4-1.3-3.4-1.3-.5-1.2-1.1-1.5-1.1-1.5-.9-.6.1-.6.1-.6 1 .1 1.5 1 1.5 1 .9 1.6 2.4 1.1 3 .9.1-.7.4-1.1.6-1.4-2.2-.3-4.6-1.1-4.6-5 0-1.1.4-2 1-2.7-.1-.3-.4-1.3.1-2.7 0 0 .8-.3 2.8 1a9.6 9.6 0 0 1 5 0c1.9-1.3 2.8-1 2.8-1 .5 1.4.2 2.4.1 2.7.6.7 1 1.6 1 2.7 0 3.9-2.3 4.7-4.6 4.9.4.3.7.9.7 1.9V21c0 .3.2.6.7.5A10 10 0 0 0 12 2z" /></svg>
          Star{repo.stars !== null && <span className="figure">{count(repo.stars)}</span>}
        </a>
        <SpecularButton href={osHref(os)} className="tb-get" label={`Download Glim for ${OS_NAMES[os]}`}>
          <span className="btn-eyes"><Eyes cell={2} colour="#F2FAFB" glow={false} /></span>
          <span className="tb-get-text">Download</span><OsMark os={os} size={15} />
        </SpecularButton>
        <button className="tb-burger" aria-label={menu ? 'Close the menu' : 'Open the menu'} aria-expanded={menu} aria-controls="mobile-menu" onClick={() => setMenu(v => !v)}><i /><i /></button>
      </div>
      <nav id="mobile-menu" className={`tb-sheet ${menu ? 'open' : ''}`} aria-label="Menu" aria-hidden={!menu} inert={!menu}>
        {LINKS.map(l => <a key={l.label} href={l.href} onClick={() => setMenu(false)}>{l.label}</a>)}
        <a href={REPO} onClick={() => setMenu(false)}>GitHub{repo.stars !== null && <span className="figure">{count(repo.stars)}</span>}</a>
      </nav>
    </header>
  );
}
