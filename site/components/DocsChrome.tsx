// SPDX-License-Identifier: GPL-3.0-or-later
'use client';
// The docs' top bar, sidebar and search (⌘K), all from lib/docs.ts.
import Link from 'next/link';
import {usePathname} from 'next/navigation';
import {useEffect, useMemo, useRef, useState} from 'react';
import {DOCS, GROUPS} from '@/lib/docs';
import {REPO} from '@/lib/site';
import {GitHubMark} from './Hero';
import {Eyes} from './Eyes';
import {OsMark, OS_NAMES, osHref, useOs} from './Os';
import {SpecularButton} from './Specular';

export function DocsTop() {
  const os = useOs();
  const path = usePathname();
  const [open, setOpen] = useState(false);
  const [menu, setMenu] = useState(false);
  // On a phone the sidebar is a sheet under the bar; it closes when a page is chosen.
  useEffect(() => { setMenu(false); }, [path]);
  useEffect(() => {
    document.body.classList.toggle('docs-menu', menu);
    return () => document.body.classList.remove('docs-menu');
  }, [menu]);
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); setOpen(o => !o); }
      if (e.key === 'Escape') setOpen(false);
    };
    window.addEventListener('keydown', key);
    return () => window.removeEventListener('keydown', key);
  }, []);
  return (
    <>
      <header className="docs-top">
        <Link className="logo" href="/"><img src="/icon-64.png" width={24} height={24} alt="" />Glim <span className="docs-tag">Docs</span></Link>
        <button className="docs-search" onClick={() => setOpen(true)} aria-label="Search the docs"><Search /><span>Search the docs</span><kbd>⌘K</kbd></button>
        <nav className="docs-links">
          <a href={REPO}><GitHubMark />GitHub</a>
          <button className="tb-burger docs-searchicon" aria-label="Search the docs" onClick={() => setOpen(true)}><Search /></button>
          <SpecularButton href={osHref(os)} className="tb-get" label={`Download Glim for ${OS_NAMES[os]}`}>
            <span className="btn-eyes"><Eyes cell={2} colour="#F2FAFB" glow={false} /></span><span className="tb-get-text">Download</span><OsMark os={os} size={15} />
          </SpecularButton>
          <button className="tb-burger docs-burger" aria-label={menu ? 'Close the pages' : 'Open the pages'} aria-expanded={menu} onClick={() => setMenu(v => !v)}><i /><i /></button>
        </nav>
      </header>
      {open && <SearchDialog close={() => setOpen(false)} />}
    </>
  );
}

export function DocsSidebar() {
  const path = usePathname();
  return (
    <aside className="docs-side">
      {GROUPS.map(g => (
        <div key={g}>
          <b>{g}</b>
          {DOCS.filter(d => d.group === g).map(d => {
            const href = `/docs/${d.slug}/`;
            return <Link key={d.slug} href={href} className={path === href || path === href.slice(0, -1) ? 'on' : ''}>{d.title}</Link>;
          })}
        </div>
      ))}
    </aside>
  );
}

function SearchDialog({close}: {close: () => void}) {
  const [q, setQ] = useState('');
  const [i, setI] = useState(0);
  const input = useRef<HTMLInputElement>(null);
  useEffect(() => input.current?.focus(), []);
  const hits = useMemo(() => {
    const words = q.toLowerCase().split(/\s+/).filter(Boolean);
    const all = DOCS.flatMap(d => [
      {href: `/docs/${d.slug}/`, title: d.title, where: d.group, text: d.summary},
      ...d.sections.map(s => ({href: `/docs/${d.slug}/#${s.id}`, title: s.title, where: d.title,
        text: s.blocks.map(b => (typeof b === 'string' ? b : JSON.stringify(b))).join(' ')})),
    ]);
    if (!words.length) return all.filter(h => !h.href.includes('#')).slice(0, 8);
    return all.filter(h => words.every(w => `${h.title} ${h.where} ${h.text}`.toLowerCase().includes(w))).slice(0, 10);
  }, [q]);
  const go = (href: string) => { close(); location.href = href; };
  return (
    <div className="search-veil" onClick={close}>
      <div className="search-box" role="dialog" aria-label="Search the docs" onClick={e => e.stopPropagation()}>
        <input ref={input} value={q} placeholder="Search" onChange={e => { setQ(e.target.value); setI(0); }}
          onKeyDown={e => {
            if (e.key === 'ArrowDown') { e.preventDefault(); setI(n => Math.min(n + 1, hits.length - 1)); }
            if (e.key === 'ArrowUp') { e.preventDefault(); setI(n => Math.max(n - 1, 0)); }
            if (e.key === 'Enter' && hits[i]) go(hits[i].href);
          }} />
        <div className="search-hits">
          {hits.length === 0 && <p className="search-none">Nothing about that yet</p>}
          {hits.map((h, n) => (
            <button key={h.href} className={n === i ? 'on' : ''} onMouseEnter={() => setI(n)} onClick={() => go(h.href)}>
              <b>{h.title}</b><small>{h.where}</small>
            </button>
          ))}
        </div>
        <p className="search-keys"><kbd>↑</kbd><kbd>↓</kbd> to move <kbd>↵</kbd> to open <kbd>esc</kbd> to close</p>
      </div>
    </div>
  );
}

function Search() {
  return <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" aria-hidden><circle cx="11" cy="11" r="7" /><path d="m20 20-3.5-3.5" /></svg>;
}

export function CopyButton({text, label = 'Copy'}: {text: string; label?: string}) {
  const [done, setDone] = useState(false);
  return <button className="copy" onClick={async () => { await navigator.clipboard.writeText(text); setDone(true); setTimeout(() => setDone(false), 1500); }}>{done ? 'Copied' : label}</button>;
}
