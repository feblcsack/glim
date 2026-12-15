// SPDX-License-Identifier: GPL-3.0-or-later
'use client';

// The visitor's system: its mark, its name and where its download is. Server render says macOS, the browser then
// corrects it, so the first paint never shifts layout (the marks are the same size).

import {useEffect, useState} from 'react';
import {DOWNLOADS, detectOs, type Os} from '@/lib/site';

export const OS_NAMES: Record<Os, string> = {macos: 'macOS', windows: 'Windows', linux: 'Linux'};

export function useOs(): Os {
  const [os, setOs] = useState<Os>('macos');
  useEffect(() => setOs(detectOs()), []);
  return os;
}

/** Where this system's download is: the disk image, the setup, or the docs for GNOME. */
export function osHref(os: Os): string {
  return os === 'macos' ? DOWNLOADS.macos : os === 'windows' ? DOWNLOADS.windows : '/docs/install/#linux';
}

export function OsMark({os, size = 16}: {os: Os; size?: number}) {
  if (os === 'windows') return <svg width={size} height={size} viewBox="0 0 24 24" fill="currentColor" aria-hidden><path d="M3 5.5 10.5 4.5v7H3zM11.5 4.4 21 3v8.5h-9.5zM3 12.5h7.5v7L3 18.5zM11.5 12.5H21V21l-9.5-1.4z" /></svg>;
  if (os === 'linux') return <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" aria-hidden><path d="M4 17l6-6-6-6M12 19h8" /></svg>;
  return <svg width={size} height={size} viewBox="0 0 24 24" fill="currentColor" aria-hidden><path d="M16.4 12.6c0-2.4 2-3.6 2.1-3.7-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9-.8 0-1.9-.9-3.2-.8-1.6 0-3.1 1-4 2.4-1.7 3-.4 7.4 1.2 9.8.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.1-.8s1.9.8 3.2.8c1.3 0 2.1-1.2 2.9-2.4.9-1.3 1.3-2.7 1.3-2.8 0 0-2.5-1-2.5-3.9zM14 5.5c.7-.8 1.1-1.9 1-3-1 0-2.1.7-2.8 1.5-.6.7-1.2 1.8-1 2.9 1 .1 2.1-.6 2.8-1.4z" /></svg>;
}
