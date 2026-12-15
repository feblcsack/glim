// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

import {useState} from 'react';

export type FaqItem = {q: string; a: string};

/** Questions as cards: a number, the question, a plus that turns to a cross, and an answer that grows open. */
export function Faq({items}: {items: FaqItem[]}) {
  const [open, setOpen] = useState<number | null>(0);
  return (
    <div className="faq-list">
      {items.map((f, i) => {
        const on = open === i;
        return (
          <div key={f.q} className={`faq-item ${on ? 'on' : ''}`}>
            <h3>
              <button aria-expanded={on} aria-controls={`faq-${i}`} onClick={() => setOpen(on ? null : i)}>
                <span className="faq-n figure">{String(i + 1).padStart(2, '0')}</span>
                <span className="faq-q">{f.q}</span>
                <span className="faq-x" aria-hidden><i /><i /></span>
              </button>
            </h3>
            <div id={`faq-${i}`} className="faq-a" role="region"><div><p>{f.a}</p></div></div>
          </div>
        );
      })}
    </div>
  );
}
