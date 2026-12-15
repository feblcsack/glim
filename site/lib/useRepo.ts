// SPDX-License-Identifier: GPL-3.0-or-later
'use client';
// Live numbers from GitHub's public API: how many times every release asset was downloaded, and the stars.
// Kept in sessionStorage for ten minutes so moving between pages doesn't spend the 60-an-hour limit.
import {useEffect, useState} from 'react';
import {NAME, OWNER} from './site';

export type RepoNumbers = {downloads: number | null; stars: number | null; version: string | null};
const KEY = 'glim-repo-numbers';

export function useRepo(): RepoNumbers {
  const [n, setN] = useState<RepoNumbers>({downloads: null, stars: null, version: null});
  useEffect(() => {
    try {
      const kept = JSON.parse(sessionStorage.getItem(KEY) ?? 'null');
      if (kept && Date.now() - kept.at < 600_000) { setN(kept.n); return; }
    } catch {}
    const save = (next: RepoNumbers) => {
      setN(next);
      try { sessionStorage.setItem(KEY, JSON.stringify({at: Date.now(), n: next})); } catch {}
    };
    fetch('/api/numbers/').then(r => (r.ok ? r.json() : null)).then(next => {
      if (next && next.downloads !== null) { save(next); return; }
      // The server could not reach GitHub: ask from here instead.
      const api = `https://api.github.com/repos/${OWNER}/${NAME}`;
      return Promise.all([
        fetch(api).then(r => (r.ok ? r.json() : null)).catch(() => null),
        fetch(`${api}/releases?per_page=100`).then(r => (r.ok ? r.json() : null)).catch(() => null),
      ]).then(([repo, releases]) => {
        const downloads = Array.isArray(releases)
          ? releases.reduce((sum: number, r: {assets: {download_count: number}[]}) => sum + r.assets.reduce((s, a) => s + a.download_count, 0), 0)
          : null;
        save({downloads, stars: repo?.stargazers_count ?? null, version: Array.isArray(releases) && releases[0] ? String(releases[0].tag_name).replace(/^v/, '') : null});
      });
    }).catch(() => {});
  }, []);
  return n;
}

export const count = (v: number | null) => (v === null ? '—' : new Intl.NumberFormat('en').format(v));
