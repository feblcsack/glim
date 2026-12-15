// SPDX-License-Identifier: GPL-3.0-or-later
import {Feature, type Tab} from '@/components/Feature';
import {Hero} from '@/components/Hero';
import {Nav} from '@/components/Nav';
import {Looks} from '@/components/Looks';
import {Faq} from '@/components/Faq';
import {Install} from '@/components/Install';
import {Icon, type IconName} from '@/components/Island';
import {Glim} from '@/components/Pixels';
import {CoveShore} from '@/components/Scenes';
import {Studio} from '@/components/Studio';
import {Numbers} from '@/components/Numbers';
import {Touches} from '@/components/Touches';
import {Reveal} from '@/components/Reveal';
import {Marquee} from '@/components/Marquee';
import {DOWNLOADS, REPO} from '@/lib/site';

const MUSIC: Tab[] = [
  {label: 'Playing', steps: [
    {scene: {kind: 'closed', playing: true}, ms: 1400},
    {scene: {kind: 'alert', icon: 'music', title: 'Low Tide', detail: 'Harbour Lights', pip: 'dance'}, ms: 2400},
    {scene: {kind: 'open', page: 'music'}, ms: 0}]},
  {label: 'Lyrics', steps: [
    {scene: {kind: 'closed', playing: true}, ms: 1200},
    {scene: {kind: 'open', page: 'lyrics'}, ms: 0}]},
  {label: 'Volume', steps: [
    {scene: {kind: 'closed', playing: true}, ms: 1000},
    {scene: {kind: 'alert', icon: 'volume', title: 'Volume', detail: 'AirPods Pro', level: 0.48}, ms: 700},
    {scene: {kind: 'alert', icon: 'volume', title: 'Volume', detail: 'AirPods Pro', level: 0.64}, ms: 700},
    {scene: {kind: 'alert', icon: 'volume', title: 'Volume', detail: 'AirPods Pro', level: 0.8}, ms: 1600},
    {scene: {kind: 'closed', playing: true}, ms: 0}]},
];

const FOCUS: Tab[] = [
  {label: 'Timer', steps: [
    {scene: {kind: 'closed', timer: '24:59'}, ms: 1600},
    {scene: {kind: 'open', page: 'focus'}, ms: 3200},
    {scene: {kind: 'alert', icon: 'timer', title: 'Focus is done', detail: 'Take five, then round 3', pip: 'cheer'}, ms: 0}]},
  {label: 'Tasks', steps: [
    {scene: {kind: 'closed'}, ms: 1000},
    {scene: {kind: 'open', page: 'tasks'}, ms: 0}]},
  {label: 'Bottles', steps: [
    {scene: {kind: 'closed'}, ms: 1400},
    {scene: {kind: 'alert', icon: 'mail', title: 'A bottle washed up', detail: 'Export the app icons · you opened Figma', pip: 'bottle'}, ms: 2800},
    {scene: {kind: 'open', page: 'bottles'}, ms: 0}]},
];

const AGENTS: Tab[] = [
  {label: 'Asks', steps: [
    {scene: {kind: 'closed'}, ms: 1200},
    {scene: {kind: 'alert', icon: 'terminal', title: 'Claude Code asks', detail: 'git push origin main', pip: 'peek'}, ms: 2200},
    {scene: {kind: 'open', page: 'agents'}, ms: 0}]},
  {label: 'Assistant', steps: [
    {scene: {kind: 'closed'}, ms: 1000},
    {scene: {kind: 'open', page: 'assistant'}, ms: 0}]},
  {label: 'Done', steps: [
    {scene: {kind: 'closed'}, ms: 1200},
    {scene: {kind: 'alert', icon: 'terminal', title: 'Codex is done', detail: 'Tests pass in shop · 4 min', pip: 'cheer'}, ms: 0}]},
];

const HARBOR: Tab[] = [
  {label: 'Pair', steps: [
    {scene: {kind: 'closed'}, ms: 1000},
    {scene: {kind: 'open', page: 'harbor'}, ms: 0}]},
  {label: 'Clipboard', steps: [
    {scene: {kind: 'closed'}, ms: 1200},
    {scene: {kind: 'alert', icon: 'copy', title: 'Copied on ThinkPad', detail: 'figma.com/file/k3Lw9 · paste it here'}, ms: 0}]},
  {label: 'Files', steps: [
    {scene: {kind: 'closed'}, ms: 1000},
    {scene: {kind: 'alert', icon: 'pc', title: 'From ThinkPad', detail: 'launch-plan.pdf · 2.4 MB', level: 0.25, live: true}, ms: 1100},
    {scene: {kind: 'alert', icon: 'pc', title: 'From ThinkPad', detail: 'launch-plan.pdf · 2.4 MB', level: 0.7, live: true}, ms: 1100},
    {scene: {kind: 'alert', icon: 'pc', title: 'In your Files tray', detail: 'launch-plan.pdf · 2.4 MB', level: 1}, ms: 0}]},
];

const LOW: Tab[] = [
  {label: 'Fullscreen', steps: [
    {scene: {kind: 'closed', playing: true}, ms: 1600},
    {scene: {kind: 'low'}, ms: 0}]},
  {label: 'Breaks through', steps: [
    {scene: {kind: 'low'}, ms: 1600},
    {scene: {kind: 'alert', icon: 'terminal', title: 'Claude Code asks', detail: 'rm -rf build/', pip: 'peek'}, ms: 2600},
    {scene: {kind: 'low'}, ms: 0}]},
  {label: 'Battery', steps: [
    {scene: {kind: 'low'}, ms: 1400},
    {scene: {kind: 'alert', icon: 'bolt', title: 'Battery at 5%', detail: 'About 12 minutes left', level: 0.05, tone: '#E5766B'}, ms: 2600},
    {scene: {kind: 'low'}, ms: 0}]},
];

const DEVICES: Tab[] = [
  {label: 'Batteries', steps: [
    {scene: {kind: 'closed'}, ms: 1000},
    {scene: {kind: 'open', page: 'devices'}, ms: 0}]},
  {label: 'Charging', steps: [
    {scene: {kind: 'closed'}, ms: 1200},
    {scene: {kind: 'alert', icon: 'bolt', title: 'Charging', detail: '82% · full by 10:40', level: 0.82, live: true}, ms: 0}]},
  {label: 'Earbuds', steps: [
    {scene: {kind: 'closed'}, ms: 1200},
    {scene: {kind: 'alert', icon: 'headphones', title: 'AirPods Pro', detail: 'Connected', level: 0.64}, ms: 0}]},
];

const PAGES: {icon: IconName; name: string; what: string; fresh?: boolean}[] = [
  {icon: 'home', name: 'Home', what: 'What’s playing, your timer and your next event on one page'},
  {icon: 'sun', name: 'Today', what: 'A hello from Glim, the day as an arc, what’s due and your habits', fresh: true},
  {icon: 'cloud', name: 'Weather', what: 'Rain hour by hour from six forecasts, and whether to bring an umbrella', fresh: true},
  {icon: 'music', name: 'Music', what: 'Cover, controls and synced lyrics from LRCLIB'},
  {icon: 'timer', name: 'Focus', what: 'Pomodoro, timer and stopwatch, with waves or rain'},
  {icon: 'list', name: 'Tasks', what: 'To-dos and reminders that pop up on time'},
  {icon: 'mail', name: 'Bottles', what: 'Notes that wash up at a time, in an app or on a Wi-Fi', fresh: true},
  {icon: 'calendar', name: 'Calendar', what: 'Your calendars in your own colours and shapes, with quick add', fresh: true},
  {icon: 'note', name: 'Notes', what: 'Quick notes that float on the desktop like sticky notes', fresh: true},
  {icon: 'prompter', name: 'Prompter', what: 'Your script scrolls past under the camera while you talk', fresh: true},
  {icon: 'copy', name: 'Clipboard', what: 'What you copied lately, without passwords'},
  {icon: 'laptop', name: 'Shelf', what: 'Drop files on the notch, they stay until you drag them out', fresh: true},
  {icon: 'headphones', name: 'Devices', what: 'Battery for your laptop, earbuds and mouse'},
  {icon: 'terminal', name: 'Agents', what: 'Claude Code and Codex ask and finish here'},
  {icon: 'bolt', name: 'Assistant', what: 'Ask for something in plain words, approve each command'},
  {icon: 'harbor', name: 'Harbor', what: 'Clipboard and files between your own computers', fresh: true},
];

const FAQ: {q: string; a: string}[] = [
  {q: 'Is Glim free?', a: 'Yes. Glim is open source under the GPL-3.0. No account, no subscription, nothing to unlock.'},
  {q: 'Does it work on a Mac without a notch?', a: 'Yes. On Intel Macs and external displays Glim draws her own pill at the top of the screen. On a MacBook with a notch she wraps around the real one.'},
  {q: 'Why does macOS say it can’t check Glim?', a: 'Glim isn’t notarized by Apple yet. Right-click Glim in Applications and choose Open, or allow it under System Settings → Privacy & Security. You only do this once.'},
  {q: 'How does she know I’m coding or watching?', a: 'From the app in front and what’s playing, read on your Mac and never sent anywhere. Xcode or a terminal is coding, Messages or Slack is chatting, a playing video is watching. You can turn the icons off in the Eyes page.'},
  {q: 'Where does the weather come from?', a: 'From Open-Meteo, free and without an account. Glim asks six forecast models about rain, so she can say how sure she is, and warns you once a day when it gets very hot or cold.'},
  {q: 'Does it work on Windows?', a: 'Yes. Download Glim-Setup.exe for Windows 11 (x64) and run it. The setup isn’t signed yet, so SmartScreen may ask once: choose More info, then Run anyway. Some Mac-only pages, like Harbor sync and Today, come to Windows later.'},
  {q: 'Does it drain my battery?', a: 'No. With only her eyes on, Glim uses about 0.2% of one core. On battery she swims slower, in Low Power Mode she only shows her eyes, and after two minutes away every timer stops.'},
  {q: 'What happens to files I drop on the notch?', a: 'They go on the Shelf. Glim keeps a copy in her own folder, so they stay there between launches until you drag them out or remove them. Removing one moves Glim’s copy to the Trash.'},
  {q: 'Can Glim show my WhatsApp and other notifications?', a: 'Yes. macOS doesn’t pass other apps’ notifications to apps, so Glim reads the notification log the system keeps, which needs Full Disk Access once. It stays on your Mac. Set an app’s alert style to None in System Settings if you don’t want macOS to show its own banner as well.'},
  {q: 'Does it work with Google Calendar?', a: 'Yes, through the Mac. Add your Google account under System Settings → Internet Accounts with Calendars on, and Glim shows its events, colours and Meet links with the rest.'},
];

export default function Home() {
  return (
    <>
      <Nav />
      <Reveal />

      <main>
        <Hero />

        <Marquee />

        <Looks />

        <Studio />

        <section className="intro">
          <h2>She waits at the top, so you don&apos;t go looking.</h2>
          <p className="lede">
            Glim sits in the notch as a thin black pill with the time and what&apos;s playing. It speaks up only when
            something needs you, and opens when you point at it. What you see below is the island as the app draws it,
            so click through the tabs.
          </p>
        </section>

        <Feature id="music" pos="20% 55%" label="Music" tabs={MUSIC} title={<>Every song, with its words.</>}>
          Spotify, Apple Music, a browser tab: whatever plays shows up with its cover, and the lyrics roll by in time.
          The progress is a tide line that fills as the song goes. Glim dances along, and the colours follow the cover.
        </Feature>

        <Feature flip pos="75% 40%" label="Focus" tabs={FOCUS} title={<>Keep the clock in sight.</>}>
          Start a Pomodoro and the minutes stay in the notch while you work, with waves or rain if you want them.
          Your to-dos and reminders live a hover away, and bottles wash up when they matter: the moment you open
          Figma, or join the studio Wi-Fi.
        </Feature>

        <Feature pos="45% 70%" label="Agents" tabs={AGENTS} title={<>Answer Claude Code without switching windows.</>}>
          When Claude Code or Codex wants to run a command, the question drops out of the notch. Allow it, always allow
          it or deny it right there. Or ask the assistant for something in plain words and approve each step it takes.
        </Feature>

        <Feature flip pos="10% 30%" label="Harbor" tabs={HARBOR} title={<>Your computers, one clipboard.</>}>
          Pair your Mac and your PC once with a 6-digit code. After that, what you copy on one is ready to paste on
          the other, and files you drop on the island land in the other&apos;s tray. It stays on your network and
          it&apos;s encrypted end to end.
        </Feature>

        <Feature pos="90% 60%" label="Low tide" tabs={LOW} title={<>Out of the way when you present.</>}>
          When a video goes fullscreen, a slideshow starts or you share your screen, the island ebbs to a thin line.
          Push the pointer to the top, or drag a file up there, and it comes straight back. Only what can&apos;t wait
          breaks through on its own: an agent&apos;s question, a call or a battery about to die.
        </Feature>

        <Feature flip pos="55% 20%" label="Devices" tabs={DEVICES} title={<>Every battery, one glance.</>}>
          Your laptop, your earbuds, your mouse. Plug in and the island tells you when it&apos;ll be full. Connect your
          earbuds and their charge shows up before the music does.
        </Feature>

        <Touches />

        <section className="pages" id="pages">
          <h2>Every page, one hover away.</h2>
          <p className="lede">Grouped like Lumi&apos;s categories: swipe sideways with two fingers to move between them. Turn off the pages you don&apos;t need.</p>
          <div className="page-grid">
            {PAGES.map(p => (
              <div key={p.name} className="page-cell">
                <Icon name={p.icon} size={18} />
                <div><b>{p.name}{p.fresh && <span className="fresh">new</span>}</b><small>{p.what}</small></div>
              </div>
            ))}
          </div>
        </section>

        <Numbers />

        <Install />

        <section className="faq" id="faq">
          <h2>Questions people ask.</h2>
          <Faq items={FAQ} />
        </section>
      </main>

      <footer className="footer">
        <section className="cta" id="get">
          <div className="cta-glim"><Glim mood="happy" scale={6} label="Glim" /></div>
          <div className="cta-words">
            <h2>Put her in your notch.</h2>
            <p>Free, open source and light enough to forget she is there: about 0.4% of one core while she waits.</p>
            <div className="actions">
              <a className="btn-primary" href={DOWNLOADS.macos}>Download for macOS</a>
              <a className="btn-quiet" href={DOWNLOADS.windows}>Download for Windows</a>
              <a className="btn-quiet" href="/docs/">Read the docs</a>
            </div>
          </div>
        </section>
        <div className="footer-top">
          <div className="footer-brand">
            <a className="logo" href="#top"><img src="/icon-64.png" width={24} height={24} alt="" />Glim</a>
            <p>A jellyfish in your notch. Free software for Mac and Windows, by <a href="https://github.com/feblcsack">Alifian Abdiel</a>.</p>
          </div>
          <div className="footer-links">
            <div><b>Glim</b><a href="#music">Features</a><a href="#eyes">Eyes</a><a href="#faq">FAQ</a></div>
            <div><b>Get it</b><a href="#install">Download</a><a href="/docs/">Docs</a><a href={`${REPO}/releases`}>Releases</a><a href={`${REPO}/blob/main/CHANGELOG.md`}>Changelog</a></div>
            <div><b>Source</b><a href={REPO}>GitHub</a><a href={`${REPO}/issues`}>Issues</a><a href={`${REPO}/blob/main/NOTICE.md`}>Notice</a><a href={`${REPO}/blob/main/LICENSE`}>GPL-3.0</a></div>
          </div>
        </div>
        <div className="footer-bottom">
          <span>© 2026 Alifian Abdiel and Glim contributors</span>
          <span className="made">Made with <i aria-label="love">❤️</i> from Universitas Indonesia</span>
          <a className="to-top" href="#top">Back to top <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" aria-hidden><path d="M12 19V5M5 12l7-7 7 7" /></svg></a>
        </div>
        <div className="footer-mark" aria-hidden>Glim</div>
        <CoveShore />
      </footer>
    </>
  );
}

function Chevron() {
  return <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.8} strokeLinecap="round" strokeLinejoin="round" aria-hidden><path d="M6 9l6 6 6-6" /></svg>;
}
