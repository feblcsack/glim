// SPDX-License-Identifier: GPL-3.0-or-later
// What the app looks like: four cards, each a real page of the island over the wallpaper.

import {CalendarView, Home, Inbox, MessageCard} from './Demo';
import {Shot} from './Shot';

export function Looks() {
  return (
    <section className="looks" id="looks">
      <h2>What it looks like.</h2>
      <p className="lede">Four pages of the island as the app draws them, on an ordinary desktop.</p>
      <div className="looks-grid">
        <article className="look wide">
          <div className="look-words"><h3>A hello when it opens</h3><p>Glim greets you by name, with the weather beside her and your music, timer and next event underneath.</p></div>
          <Shot tab="Home" pos="30% 60%"><Home greet="Good afternoon" welcome={false} /></Shot>
        </article>
        <article className="look">
          <div className="look-words"><h3>A message, held out</h3><p>WhatsApp, Slack and Mail come to the notch with the sender and every line, so you don’t have to look away.</p></div>
          <Shot card pos="80% 40%"><MessageCard /></Shot>
        </article>
        <article className="look">
          <div className="look-words"><h3>Your day, summarised</h3><p>Events, hours booked and what is due. Tap an event for its place, length and a Join button.</p></div>
          <Shot tab="Focus" pos="60% 50%"><CalendarView /></Shot>
        </article>
        <article className="look wide">
          <div className="look-words"><h3>Notifications in one place</h3><p>Everything that arrived, with the app’s own icon, kept in the Inbox until you clear it.</p></div>
          <Shot tab="Inbox" pos="50% 75%"><Inbox /></Shot>
        </article>
      </div>
    </section>
  );
}
