# Glim

A jellyfish that lives in your Mac's notch.

Glim turns the top centre of the screen into a small black island. At rest it shows the time and what is going on: a song, a timer, a call. Rest the pointer on it and it opens into pages for music, your day, focus, notifications and the apps you use. Between those, Glim herself swims around it, a sea glass jellyfish drawn in 8-bit pixels, and her eyes tell you what she sees you doing.

Free software for macOS 13 and later, on Apple silicon and Intel. On a MacBook with a notch it wraps the real one. Elsewhere it draws its own.

**[Download](https://github.com/feblcsack/glim/releases/latest/download/Glim.dmg)** · **[Site and docs](https://glim-notch.vercel.app)**

<p>
<img src="docs/images/open-home.png" alt="The open island on Home: what plays, the focus timer and today's event" width="49%">
<img src="docs/images/open-inbox.png" alt="The Inbox page, asking to bring notifications to Glim" width="49%">
</p>

## What it does

- **Eyes.** Shrink Glim to a pair of pixel eyes in the closed notch. Eight shapes, any colour, brows, shine and how far they follow your pointer. A small icon beside them shows what you are doing: a terminal for VS Code, a chat bubble for WhatsApp, a play button for video. The weather only speaks when no app of yours does.
- **Notifications.** Messages from WhatsApp, Slack, Mail and other apps come to a small row under the notch and an Inbox page, instead of the corner of the screen.
- **Music and lyrics.** Cover, controls and synced lyrics that run along the top of the pill, so they never cover your tabs.
- **Day.** Calendar with colours, Google Calendar through your Mac's accounts, reminders, habits, weather hour by hour from six forecast models, and a Pomodoro, timer and stopwatch.
- **Shelf and mirror.** Drop files on the notch to keep them, drag them out later. Open a mirror before a call; the camera runs only while it shows.
- **Low tide.** In fullscreen video or a presentation the island thins to a line. Push the pointer to the top edge, or drag a file there, and it comes back.
- **Claude Code and Codex.** Questions and finished tasks from your agents, and how much of your plan you have used.
- **Yours to change.** Glim's colour, style (sea glass, 8-bit, clear) and what she wears, the eyes, the pill and its size, all from the sliders button in the notch with a live preview. Her hello while she swims can be switched off.

## Install

1. Download `Glim.dmg` and drag Glim to Applications.
2. The build is signed ad hoc, so the first time, right-click Glim and choose Open.
3. Allow what you want when macOS asks: Calendars, Location for weather, Camera for the mirror, Automation for Music and Spotify.

Glim needs one more permission for notifications, and it is the only one you give by hand: Full Disk Access in System Settings → Privacy & Security. macOS gives apps no other way to read other apps' notifications. The log it keeps is read on your Mac and goes nowhere. In System Settings → Notifications, set each app you want in Glim to the alert style None, so macOS doesn't show its own banner too.

### Build it

```sh
cd macos
swift build -c release
```

`scripts/package-macos.sh` builds the universal app and the disk image into `dist/`. It needs the Command Line Tools and Rust (for the shared core).

### Linux and Windows

The repository also holds a GNOME Shell extension with a daemon (`gnome-extension/`, `install.sh`) and a Windows 11 app (`crates/`). Windows has a setup (`Glim-Setup.exe`, Windows 11 x64) on the [releases page](https://github.com/feblcsack/glim/releases/latest); GNOME is built with `install.sh`. See [the docs](https://glim-notch.vercel.app/docs/install).

## How light it is

Eyes mode with an icon uses about 0.3% of one core and 20 MB. Glim follows the pointer with event monitors instead of polling, animates with Core Animation, and watches files instead of re-reading them. Battery saver and calm mode in Settings → Behaviour stop the moving parts.

## Privacy

Nothing is sent anywhere except weather requests (to Open-Meteo), lyrics (to LRCLIB) and what you choose to talk to an assistant with. Camera, calendars and notifications are read on your Mac when you allow them.

## Layout

| Path | What |
| --- | --- |
| `macos/` | The Mac app, a Swift package (SwiftUI and AppKit) |
| `site/` | The website and docs, Next.js on Vercel |
| `crates/` | Shared Rust core and the Windows app |
| `gnome-extension/` | The GNOME Shell extension |
| `design/` | Colour and type tokens |
| `scripts/`, `packaging/` | Icon, packaging and installers |

## Contributing

Issues and pull requests are welcome. Run `swift build` in `macos/` before sending one. See [CHANGELOG.md](CHANGELOG.md) for what changed and when.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). [NOTICE.md](NOTICE.md) lists the code Glim builds on.
