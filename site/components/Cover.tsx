// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The album cover in the demos. Drop the real artwork at site/public/cover.jpg and it is used; until then a small
// pixel cover in Glim's colours stands in, so nothing breaks and no one else's artwork ships by accident.

import {useEffect, useState} from 'react';

export function Cover({className = ''}: {className?: string}) {
  const [real, setReal] = useState(false);
  useEffect(() => {
    const img = new Image();
    img.onload = () => setReal(true);
    img.src = '/cover.jpg';
  }, []);
  return (
    <div className={`cover ${className}`} aria-hidden>
      {real
        ? <img src="/cover.jpg" alt="" style={{width: '100%', height: '100%', objectFit: 'cover', display: 'block'}} />
        : <svg viewBox="0 0 16 16" shapeRendering="crispEdges">
            <rect width="16" height="16" fill="#1A3B4A" />
            <rect y="9" width="16" height="7" fill="#2E8F76" />
            <rect y="11" width="16" height="5" fill="#5ED3B1" />
            <rect x="10" y="3" width="3" height="3" fill="#E6B65C" />
            <rect x="2" y="12" width="2" height="1" fill="#D7F3EA" /><rect x="7" y="13" width="3" height="1" fill="#D7F3EA" />
          </svg>}
    </div>
  );
}
