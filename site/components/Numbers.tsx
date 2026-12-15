// SPDX-License-Identifier: GPL-3.0-or-later
'use client';
// Live from GitHub, and measured on an Intel MacBook: what Glim costs while she sits in the notch.
import {REPO} from '@/lib/site';
import {count, useRepo} from '@/lib/useRepo';

export function Numbers() {
  const repo = useRepo();
  const rows: {figure: string; label: string; note: string; href?: string}[] = [
    {figure: count(repo.downloads), label: 'Downloads', note: 'Every release, counted by GitHub', href: `${REPO}/releases`},
    {figure: count(repo.stars), label: 'Stars on GitHub', note: 'Free and open source, GPL-3.0', href: REPO},
    {figure: '0.2%', label: 'CPU with her eyes on', note: 'Core Animation draws, Glim only decides'},
    {figure: '20 MB', label: 'Memory', note: 'One universal app, Intel and Apple silicon'},
  ];
  return (
    <section className="numbers" id="numbers">
      <h2>Light enough to forget.</h2>
      <p className="lede">Glim follows your pointer only when it moves, her timers stop when you walk away, and on battery she swims slower. Measured on an Intel MacBook Pro with the island closed.</p>
      <div className="number-grid">
        {rows.map(r => {
          const inner = <><b className="figure">{r.figure}</b><span>{r.label}</span><small>{r.note}</small></>;
          return r.href ? <a key={r.label} className="number" href={r.href}>{inner}</a> : <div key={r.label} className="number">{inner}</div>;
        })}
      </div>
    </section>
  );
}
