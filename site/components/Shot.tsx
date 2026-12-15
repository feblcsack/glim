// SPDX-License-Identifier: GPL-3.0-or-later
// A still of the island over the wallpaper, the way the app really looks, for the "what it looks like" cards.

import type {ReactNode} from 'react';

const TABS = ['Home', 'Music', 'Focus', 'Weather', 'Inbox'];

export function Shot({children, tab, card = false, pos = 'center'}: {children: ReactNode; tab?: string; card?: boolean; pos?: string}) {
  return (
    <figure className="shot">
      <div className="shot-wall" style={{backgroundPosition: pos}} aria-hidden />
      {card ? (
        <div className="gi static cardsize">{children}</div>
      ) : (
        <div className="gi static opensize">
          <div className="gi-top"><span>Tue, 15 Dec</span><span className="figure">15:30</span></div>
          <div className="gi-page">{children}</div>
          <div className="gi-barrow">
            <div className="gi-bar">{TABS.map(t => <button key={t} className={t === tab ? 'on' : ''} tabIndex={-1}>{t}</button>)}</div>
            <span className="gi-pin" aria-hidden><svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.6} strokeLinecap="round" strokeLinejoin="round"><path d="M12 17v5M8 3h8l-1 7 3 3v2H6v-2l3-3z" /></svg></span>
          </div>
        </div>
      )}
    </figure>
  );
}
