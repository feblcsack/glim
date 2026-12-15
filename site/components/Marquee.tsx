// SPDX-License-Identifier: GPL-3.0-or-later
// A slow strip of what Glim works with, under the hero. Pure CSS; the list is doubled so it loops.

const ITEMS = ['Spotify', 'Apple Music', 'Claude Code', 'Codex', 'LRCLIB', 'Open-Meteo', 'Google Calendar', 'Xcode', 'VS Code', 'Slack', 'WhatsApp', 'Figma'];

export function Marquee() {
  return (
    <section className="marquee" aria-label="Works with">
      <small>Works with</small>
      <div className="marquee-track" aria-hidden>
        {[0, 1].map(k => <ul key={k}>{ITEMS.map(i => <li key={i}>{i}</li>)}</ul>)}
      </div>
      <ul className="sr-only">{ITEMS.map(i => <li key={i}>{i}</li>)}</ul>
    </section>
  );
}
