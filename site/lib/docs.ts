// SPDX-License-Identifier: GPL-3.0-or-later
// Glim's documentation: every page as data, so the sidebar, the search, the table of contents and the pager all
// come from one list. Blocks: a string is a paragraph, {list}, {steps}, {code} and {note} are what they say.

export type Block = string | {list: string[]} | {steps: string[]} | {code: string; lang?: string} | {note: string} | {table: string[][]};
export type Section = {id: string; title: string; blocks: Block[]};
export type Doc = {slug: string; group: string; title: string; summary: string; sections: Section[]};

export const DOCS: Doc[] = [
  {
    slug: 'overview', group: 'Getting started', title: 'What Glim is',
    summary: 'A notch app for Mac with a sea glass jellyfish in it: what it does and how it is laid out.',
    sections: [
      {id: 'island', title: 'The island', blocks: [
        'Glim lives at the top of your screen. Closed, it is a thin black pill with the time, what is playing or your timer. Point at it and it opens into the island, a panel of pages for your music, your day, focus, the shelf, your Mac and your AI agents.',
        'On a MacBook with a notch the island wraps around the real one. On Intel Macs and external displays Glim draws her own pill.',
      ]},
      {id: 'glim', title: 'Glim herself', blocks: [
        'Glim is an 8-bit jellyfish. She can swim around the island and greet you, sit in it, or show only her eyes in the closed pill. Her face follows what is going on: she dances to music, frowns at rain, squints while you focus and dozes when you are away.',
      ]},
      {id: 'groups', title: 'Pages and groups', blocks: [
        'Pages come in groups, shown as icons on the left of the open island. The pages of the group you are in show as words on the right.',
        {table: [['Group', 'Pages'], ['Day', 'Home, Today, Weather'], ['Music', 'Music and lyrics'], ['Focus', 'Focus, Tasks, Calendar, Notes, Prompter'], ['Shelf', 'Clipboard, Shelf, Harbor'], ['Mac', 'Devices, Apps, System'], ['Agents', 'Agents, AI usage'], ['Glim', 'Glim, Eyes, Pill (the settings, behind the sliders button)']]},
        {note: 'Swipe sideways with two fingers on the open island to move between groups. Swipe down on the closed pill to open it.'},
      ]},
    ],
  },
  {
    slug: 'install', group: 'Getting started', title: 'Install',
    summary: 'Download Glim for Mac or Windows, open it the first time, and build it for Linux.',
    sections: [
      {id: 'mac', title: 'Mac', blocks: [
        {steps: [
          'Download Glim.dmg from the website or from GitHub Releases. It is one universal app for Intel and Apple silicon, macOS 13 or later.',
          'Open the disk image and drag Glim to Applications.',
          'The first time, right-click Glim in Applications and choose Open, then Open again. Glim is signed but not notarized yet, so macOS asks once.',
          'Glim appears at the top of the screen and as a wave in the menu bar. There is no Dock icon.',
        ]},
        {note: 'If macOS still refuses, open System Settings → Privacy & Security and press Open Anyway next to Glim.'},
      ]},
      {id: 'permissions', title: 'Permissions', blocks: [
        'Glim asks only when you use something that needs it:',
        {list: ['Calendars and Reminders, for your day and meeting alerts', 'Location, for the weather (only rough coordinates go to Open-Meteo)', 'Automation of Music and Spotify, to read and control what plays', 'Camera, only for the mirror, only while it shows', 'Local network, for Harbor']},
      ]},
      {id: 'linux', title: 'Linux (GNOME)', blocks: [
        'The Linux version is a GNOME Shell extension with a small daemon. It predates the Mac app and isn’t packaged for Glim yet. Install both with one line:',
        {code: 'curl -fsSL https://raw.githubusercontent.com/feblcsack/glim/main/get.sh | bash', lang: 'sh'},
        'Log out and back in once so GNOME Shell loads the extension.',
      ]},
      {id: 'windows', title: 'Windows', blocks: [
        'Download Glim-Setup.exe from the website or GitHub Releases and run it. It is for Windows 11 on 64-bit PCs.',
        {note: 'The setup isn’t signed yet, so SmartScreen may warn once: choose More info, then Run anyway.'},
        'To build it yourself you need Rust and the Windows SDK:',
        {code: 'git clone https://github.com/feblcsack/glim\ncd glim\ncargo build --release -p cove-windows', lang: 'sh'},
      ]},
      {id: 'build-mac', title: 'Build the Mac app yourself', blocks: [
        'You need Rust with the two Apple targets and Swift 5.9 or later (the Command Line Tools are enough):',
        {code: 'rustup target add aarch64-apple-darwin x86_64-apple-darwin\nscripts/package-macos.sh\nopen dist/Glim.app', lang: 'sh'},
      ]},
    ],
  },
  {
    slug: 'first-steps', group: 'Getting started', title: 'First steps',
    summary: 'Open the island, move around it, and find the settings.',
    sections: [
      {id: 'open', title: 'Opening and closing', blocks: [
        'Rest the pointer on the pill and the island opens; move away and it closes. If you would rather click, choose Opens: On click in the Pill page. You can also tap the pill or swipe down on it with two fingers.',
      ]},
      {id: 'customize', title: 'Customize in the notch', blocks: [
        'Press the sliders button at the top right of the open island. It opens three pages, each with a live preview on the left:',
        {list: ['Glim: swim, eyes, sit or off; her colour, style and what she wears; her energy, voice and sounds', 'Eyes: shape, colour, pixel size, spacing, how far they follow you, and what they show', 'Pill: what the closed pill shows, its width, music, lyrics and timer in it, how it opens']},
        'Everything else is in Settings: right-click the menu bar wave, or press All settings in the Glim page.',
      ]},
    ],
  },
  {
    slug: 'eyes', group: 'Glim', title: 'Her eyes',
    summary: 'Eyes mode: eight eye shapes, colours, moods, and the icons for what you are doing.',
    sections: [
      {id: 'mode', title: 'Eyes mode', blocks: [
        'Set Glim to Eyes and, while the island is closed, only her eyes show at the right of the pill. They blink, follow your pointer, and turn to you with a smile when you come close.',
      ]},
      {id: 'shapes', title: 'Shapes', blocks: [
        {table: [['Shape', 'Looks like'], ['Jelly', 'Tall glowing pills with a shine, Glim’s own'], ['Fish', 'Round and white, with a pupil that moves inside'], ['Minimal', 'Two quiet dots'], ['Block', 'Square 8-bit eyes'], ['Cat', 'Slits that look left and right'], ['Heart, Star, Ring', 'For when she is in a mood']]},
      ]},
      {id: 'doing', title: 'What she sees you doing', blocks: [
        'With Shows → What you do on, a small pixel icon sits beside her eyes:',
        {table: [['Icon', 'When'], ['Chat bubble with typing dots', 'Messages, WhatsApp, Telegram, Slack, Discord, Claude, ChatGPT in front'], ['Terminal with a blinking cursor', 'Xcode, VS Code, Cursor, Zed, a terminal'], ['Screen with play', 'A video playing in a browser, TV, IINA, VLC'], ['Notes', 'Music or Spotify playing'], ['Camera', 'A meeting in your calendar right now, or Zoom, Teams, FaceTime'], ['Pen', 'Figma, Sketch, Photoshop'], ['Page', 'Pages, Word, Notion, Notes, Mail'], ['Controller', 'Steam and games'], ['Z z', 'After midnight, or when she dozes']]},
        'Her mood follows the icon: she squints while you code, smiles while you chat, and looks on curiously while you watch.',
        {note: 'This is read on your Mac from the app in front and what plays. Nothing leaves it.'},
      ]},
      {id: 'weather', title: 'Rain, heat and cold', blocks: [
        'The app in front wins: with VS Code open she shows the terminal even when rain is coming. With Shows → Weather on, and no app she has an icon for in front, a rain cloud with falling drops appears when rain is likely in the next two hours, a sun when it feels very hot, a snowflake when it is cold. Her eyes droop for rain and squint, with a drop of sweat, in the heat. Once a day Glim also says it out loud in the island: bring an umbrella, drink some water, take a warm layer.',
      ]},
    ],
  },
  {
    slug: 'glim', group: 'Glim', title: 'Glim’s look and behaviour',
    summary: 'Swim, sit or eyes; colours, styles and hats; energy, sounds and petting.',
    sections: [
      {id: 'modes', title: 'Modes', blocks: [
        {table: [['Mode', 'What she does'], ['Swims', 'Swims around the island, hides, peeks out with her eyes and greets you'], ['Eyes', 'Only her eyes in the closed pill'], ['Sits', 'Sits in the pill and reacts when you come close or pat her'], ['Off', 'No Glim at all']]},
      ]},
      {id: 'look', title: 'Colour, style and hats', blocks: [
        'Her colour can follow her mood, follow the accent (which follows the cover art of what plays), or be one you pick. Styles: Sea glass (dithered light and shade), 8-bit (two flat tones) and Clear (see-through). She can wear a bow, a crown, headphones, a sprout, a cap, a flower or a halo.',
      ]},
      {id: 'play', title: 'Playing with her', blocks: [
        {list: ['Tap her on the Home or Today page and she reacts', 'Come close to the pill and she says hello', 'Energy sets how often she does something on her own: Calm, Usual or Playful', 'Sounds are short synthesized chirps; set their volume in the Glim page']},
      ]},
    ],
  },
  {
    slug: 'pill', group: 'Island', title: 'The pill and lyrics',
    summary: 'What the closed pill shows, and lyrics along the top of the screen.',
    sections: [
      {id: 'shows', title: 'What it shows', blocks: [
        'Choose the time, the day and time, the weather, the battery or nothing. A running timer and the music playing take its place when they matter; turn either off in the Pill page.',
      ]},
      {id: 'lyrics', title: 'Lyrics', blocks: [
        'While a song with synced lyrics plays, the current line runs along the top of the screen inside the pill, which grows sideways to fit it. It never grows down over your tabs and toolbars. Lyrics come from LRCLIB.',
      ]},
      {id: 'fullscreen', title: 'Fullscreen apps', blocks: [
        'When an app is fullscreen, a slideshow runs or you share your screen, the island ebbs to a thin line (Low tide, in Settings). Push the pointer to the very top of the screen near the middle, or drag a file up there, and it comes back at once, ready to open and to take a drop. It ebbs again a moment after you leave.',
      ]},
    ],
  },
  {
    slug: 'shelf', group: 'Island', title: 'Shelf and mirror',
    summary: 'Keep files on the notch, and look at yourself before a call.',
    sections: [
      {id: 'shelf', title: 'Shelf', blocks: [
        {steps: ['Drag files, pictures or text onto the pill. It opens on the Shelf with a dashed outline.', 'Drop. Glim keeps a copy in her own folder, so the original can move.', 'Later, drag a card out to any app, double-click to open it, or right-click to show it in Finder, copy or remove it.']},
        'The shelf stays between launches. Removing an item moves Glim’s copy to the Trash, never deletes it outright. In Settings → Behaviour you can keep links instead of copies.',
      ]},
      {id: 'mirror', title: 'Mirror', blocks: [
        'Press the person button at the top of the open island. The mirror opens at once and the camera runs only while it shows: press the button again, the cross on the mirror, or let the island close, and the camera turns off. Nothing is recorded.',
        'macOS asks for the camera the first time. Glim is signed by its bundle id, so the answer is kept when you update. If you said no, the mirror shows a button to Allow it in System Settings.',
      ]},
    ],
  },
  {
    slug: 'battery', group: 'Island', title: 'Battery and performance',
    summary: 'What Glim does to stay light, and what you can switch.',
    sections: [
      {id: 'numbers', title: 'Numbers', blocks: [
        {table: [['State', 'CPU (one core)', 'Memory'], ['Eyes mode, idle', 'about 0.2%', '20 MB'], ['Swimming', 'about 2%', '20 MB'], ['Away from the Mac', 'about 0%', '20 MB']]},
        'Measured on an Intel MacBook Pro with the island closed.',
      ]},
      {id: 'how', title: 'How', blocks: [
        {list: ['Glim, her eyes, the equalizer and the moving glow are Core Animation layers: macOS draws them, Glim only changes them', 'The pointer is followed from its own movements, not by a clock', 'On battery she swims at 8 frames a second instead of 12; in Low Power Mode she shows only her eyes', 'After two minutes without you, or when the screen sleeps, she dozes and every timer stops']},
      ]},
    ],
  },
  {
    slug: 'agents', group: 'Features', title: 'Claude Code and Codex',
    summary: 'Answer your agents from the notch.',
    sections: [
      {id: 'hooks', title: 'Connecting', blocks: [
        'In Settings → Assistant, turn on Claude Code or Codex. Glim adds its hook to the agent’s settings. When the agent wants to run a command, the question drops out of the notch: allow it, always allow it, or deny it.',
      ]},
      {id: 'usage', title: 'AI usage', blocks: ['The AI usage page shows how much of your Claude and ChatGPT plan limits you have used, read the way Claude Code’s /usage and Codex’s /status read them.']},
    ],
  },
  {
    slug: 'music-weather', group: 'Features', title: 'Music, weather and your day',
    summary: 'What plays, the sky, your calendar and your habits.',
    sections: [
      {id: 'music', title: 'Music', blocks: ['Spotify, Apple Music or a browser tab: whatever plays shows with its cover and controls, and the island’s colours follow the cover.']},
      {id: 'weather', title: 'Weather', blocks: ['Hour-by-hour rain from six forecast models, with how many agree, and whether to take an umbrella. Set your city in Settings → Day, or let Glim use your location.']},
      {id: 'google', title: 'Google Calendar', blocks: [
        {steps: ['Open System Settings → Internet Accounts and add your Google account with Calendars on.', 'In Glim, open Settings → Day. Your Google calendars are listed under the account, each with its colour.', 'Pick the ones to show. Events, Meet links and the next-meeting countdown work as for any calendar.']},
        {note: 'Glim reads Google through the Mac, so it never asks for your Google password and has no key of its own.'},
      ]},
      {id: 'inbox', title: 'Notifications', blocks: [
        'Turn on Inbox in Settings → Behaviour. Messages from WhatsApp, Slack, Mail and the rest then show as a small row under the notch, with the app’s icon, and stay on the Inbox page. Click one to open its app.',
        {steps: ['Press Allow Full Disk Access and switch Glim on in the list. macOS offers no other way to read other apps’ notifications, and the log it keeps never leaves your Mac.', 'In System Settings → Notifications, set each app you want in Glim to the alert style None, so the banner at the top right doesn’t appear twice.']},
      ]},
      {id: 'day', title: 'Today', blocks: ['The day as an arc, what is due, your habits, and care reminders to drink water, rest your eyes and stretch.']},
    ],
  },
  {
    slug: 'troubleshooting', group: 'Help', title: 'Troubleshooting',
    summary: 'When something does not show up.',
    sections: [
      {id: 'nothing', title: 'Nothing at the top of the screen', blocks: ['Check the menu bar for the wave icon. If it is missing, open Glim from Applications again. If your menu bar hides automatically, push the pointer to the top.']},
      {id: 'music', title: 'Music does not show', blocks: ['Allow Glim to control Music or Spotify in System Settings → Privacy & Security → Automation.']},
      {id: 'weather', title: 'No weather', blocks: ['Allow Location for Glim, or type your city in Settings → Day.']},
      {id: 'uninstall', title: 'Uninstall', blocks: ['Quit Glim from the menu bar, drag it from Applications to the Trash, and if you want, delete ~/Library/Application Support/Glim.']},
      {id: 'help', title: 'Still stuck', blocks: ['Open an issue on GitHub with your macOS version and what you see.']},
    ],
  },
];

export const GROUPS = [...new Set(DOCS.map(d => d.group))];
export const doc = (slug: string) => DOCS.find(d => d.slug === slug);
