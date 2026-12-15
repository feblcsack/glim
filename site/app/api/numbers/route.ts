// SPDX-License-Identifier: GPL-3.0-or-later
// Download and star counts from GitHub, fetched on the server and cached for ten minutes, so visitors never
// run into GitHub's per-address limit.
import {NAME, OWNER} from '@/lib/site';

export const revalidate = 600;

export async function GET() {
  const api = `https://api.github.com/repos/${OWNER}/${NAME}`;
  const headers: HeadersInit = {Accept: 'application/vnd.github+json', 'User-Agent': 'glim-site'};
  if (process.env.GITHUB_TOKEN) headers.Authorization = `Bearer ${process.env.GITHUB_TOKEN}`;
  const get = (url: string) => fetch(url, {headers, next: {revalidate: 600}}).then(r => (r.ok ? r.json() : null)).catch(() => null);
  const [repo, releases] = await Promise.all([get(api), get(`${api}/releases?per_page=100`)]);
  const downloads = Array.isArray(releases)
    ? releases.reduce((sum: number, r: {assets: {download_count: number}[]}) => sum + r.assets.reduce((s, a) => s + a.download_count, 0), 0)
    : null;
  return Response.json(
    {downloads, stars: repo?.stargazers_count ?? null, version: Array.isArray(releases) && releases[0] ? String(releases[0].tag_name).replace(/^v/, '') : null},
    {headers: {'Cache-Control': 'public, s-maxage=600, stale-while-revalidate=3600'}},
  );
}
