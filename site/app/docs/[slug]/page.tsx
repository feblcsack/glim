// SPDX-License-Identifier: GPL-3.0-or-later
import type {Metadata} from 'next';
import Link from 'next/link';
import {notFound} from 'next/navigation';
import {CopyButton} from '@/components/DocsChrome';
import {DOCS, doc, type Block, type Doc} from '@/lib/docs';
import {REPO} from '@/lib/site';

export const dynamicParams = false;
export function generateStaticParams() { return DOCS.map(d => ({slug: d.slug})); }

export async function generateMetadata({params}: {params: Promise<{slug: string}>}): Promise<Metadata> {
  const d = doc((await params).slug);
  return {title: d ? `${d.title} · Glim Docs` : 'Glim Docs', description: d?.summary};
}

function markdown(d: Doc) {
  const line = (b: Block): string =>
    typeof b === 'string' ? b
    : 'list' in b ? b.list.map(x => `- ${x}`).join('\n')
    : 'steps' in b ? b.steps.map((x, i) => `${i + 1}. ${x}`).join('\n')
    : 'code' in b ? '```' + (b.lang ?? '') + '\n' + b.code + '\n```'
    : 'note' in b ? `> ${b.note}`
    : b.table.map((r, i) => `| ${r.join(' | ')} |` + (i === 0 ? '\n|' + r.map(() => ' --- |').join('') : '')).join('\n');
  return [`# ${d.title}`, d.summary, ...d.sections.flatMap(s => [`## ${s.title}`, ...s.blocks.map(line)])].join('\n\n');
}

function Render({b}: {b: Block}) {
  if (typeof b === 'string') return <p>{b}</p>;
  if ('list' in b) return <ul>{b.list.map(x => <li key={x}>{x}</li>)}</ul>;
  if ('steps' in b) return <ol className="steps">{b.steps.map(x => <li key={x}>{x}</li>)}</ol>;
  if ('code' in b) return <div className="code"><pre><code>{b.code}</code></pre><CopyButton text={b.code} /></div>;
  if ('note' in b) return <p className="note">{b.note}</p>;
  const [head, ...rows] = b.table;
  return (
    <div className="table"><table>
      <thead><tr>{head.map(h => <th key={h}>{h}</th>)}</tr></thead>
      <tbody>{rows.map(r => <tr key={r[0]}>{r.map((c, i) => <td key={i}>{c}</td>)}</tr>)}</tbody>
    </table></div>
  );
}

export default async function DocPage({params}: {params: Promise<{slug: string}>}) {
  const d = doc((await params).slug);
  if (!d) notFound();
  const i = DOCS.indexOf(d), prev = DOCS[i - 1], next = DOCS[i + 1];
  return (
    <>
      <main className="docs-main">
        <p className="label">{d.group}</p>
        <h1>{d.title}</h1>
        <p className="lede">{d.summary}</p>
        {d.sections.map(s => (
          <section key={s.id} id={s.id}>
            <h2><a href={`#${s.id}`}>{s.title}</a></h2>
            {s.blocks.map((b, n) => <Render key={n} b={b} />)}
          </section>
        ))}
        <div className="doc-tools">
          <CopyButton text={markdown(d)} label="Copy as Markdown" />
          <a href={`${REPO}/edit/main/site/lib/docs.ts`}>Edit on GitHub</a>
          <a href={`${REPO}/issues/new`}>Ask a question</a>
        </div>
        <nav className="pager">
          {prev ? <Link href={`/docs/${prev.slug}/`}><small>Previous</small><b>{prev.title}</b></Link> : <span />}
          {next ? <Link className="next" href={`/docs/${next.slug}/`}><small>Next</small><b>{next.title}</b></Link> : <span />}
        </nav>
      </main>
      <aside className="docs-toc">
        <b>On this page</b>
        {d.sections.map(s => <a key={s.id} href={`#${s.id}`}>{s.title}</a>)}
      </aside>
    </>
  );
}
