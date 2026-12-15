// SPDX-License-Identifier: GPL-3.0-or-later
import Link from 'next/link';
import {DOCS} from '@/lib/docs';
import {DOWNLOADS} from '@/lib/site';

export default function DocsHome() {
  return (
    <main className="docs-main docs-home">
      <p className="label">Documentation</p>
      <h1>Everything Glim does, and how to set it.</h1>
      <p className="lede">Start with the install, then make her yours. Press ⌘K to search.</p>
      <div className="actions">
        <Link className="btn-primary" href="/docs/install/">Install Glim</Link>
        <a className="btn-quiet" href={DOWNLOADS.macos}>Download Glim.dmg</a>
        <a className="btn-quiet" href={DOWNLOADS.windows}>Glim-Setup.exe</a>
      </div>
      <div className="doc-cards">
        {DOCS.map(d => (
          <Link key={d.slug} className="doc-card" href={`/docs/${d.slug}/`}>
            <small>{d.group}</small><b>{d.title}</b><span>{d.summary}</span>
          </Link>
        ))}
      </div>
    </main>
  );
}
