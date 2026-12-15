# Changelog

Glim's releases (Glim was called Cove until 1.0.0).


## 1.1.5 · 16 Dec 2026

- Deadlines are added as events in your calendar (they sync to Google or iCloud), reminded before and at their moment. Deadlines kept in Reminders are reminded too. If no calendar can be written, they fall back to Reminders, then to a Glim task shown as a deadline.
- Back from sleep, or Glim opened again: a "Welcome back" card says how long you were away, what to do first, what is coming within 90 minutes, what is overdue or missed, how many notifications came in (and how many are email), and how many to-dos are open.
- The notch no longer folds while a date picker, popover or menu opened from it is still open.

## 1.1.4 · 15 Dec 2026

- Calendar: deadlines, tasks and to-dos now show. They were saved but never drawn, so only events appeared. They are on the day's list, the week strip, the month and the day's arc (a flag at the hour), with a tick to finish them. A to-do added from the Calendar is planned for that day. Deadlines are read 120 days ahead.
- Calendar: a Timeline view (the chart button, top right) lays out two weeks from when to when: events as bars, tasks as bars from when the deadline was set to the deadline, deadlines as flags, to-dos as dots, and a line for now.
- Reminders: the wide card can be switched off for each kind (events and tasks, reminders, bottles, care, timer) in Settings → Day → Reminders. Off gives a small alert; the alarm still sounds.
- Notifications: mute everything for 30 min, 1 h, 3 h, until tomorrow or until you unmute; mute one app from its row; mute email alone. Muted ones stay in the Inbox.
- Inbox: an Email section for notifications from mail apps (Mail, Outlook, Spark, Gmail and the like), with a reader that shows the sender, subject and the start of the message as the notification carries it.

## 1.1.3 · 15 Dec 2026

- A bottle that washes up is held out like a reminder: Glim big, the note you left yourself, Done and Snooze, and the alarm.

## 1.1.2 · 15 Dec 2026

- A reminder no longer opens the notch when the pointer reaches Done: the card waits while the pointer is on it, and the notch only opens again after the pointer has left and come back.
- Reminder alarms always sound, with the interface sounds off or on, at a volume of their own (Settings → Day → Reminders). Each interface sound has its own switch now: the notch opening and closing, taps and swipes, Glim's chirps, typing and messages.
- Remind me in any time you type (minutes, hours or days), and the same for "remind me before" on events and tasks. The Later menu on a reminder adds 15 min, 30 min, 1 h, 2 h and tomorrow at 9:00.
- A task's deadline is a date and a time to the minute, set when you add it or later in its details.
- Adding on Calendar asks first: an Event (start and length), a Deadline (a moment, in Reminders), a Task (a day and time) or a To-do (no time), so a deadline no longer asks for a length.
- The reminder card: Glim is bigger and moves, a tap makes her cheer, and a line shows how long the card will stay.

## 1.1.1 · 15 Dec 2026

- The island folds up again after you type something (a timer, a task, a reminder). It used to stay open until you went fullscreen and back.
- Reminders are no longer a flash: Glim opens the notch, big, with what to remember and Done and Snooze buttons, and stays out for 40 seconds (Settings → Day → Reminders). Water, eyes and stretch, the end of a timer, heat, cold and rain use the same card.
- Remind me before: each event can have its own (5 min, 15 min, 30 min, 1 h, 5 h, 1 day, any mix), and Settings sets the default. Tasks can have a deadline, a priority and their own reminders, and show as overdue in red.
- Reminders have "in 5, 10, 15, 30 min or 1 h" buttons, and Glim sounds off with her voice or an alarm bell (or stays silent) for anything that needs you.
- Events can be deleted (a repeating one, only this or this and later), and so can deadlines from Reminders.
- A Refresh button on Calendar and in Settings asks Google Calendar and the other accounts to sync now.

## 1.1.0 · 15 Dec 2026

- Notifications from other apps come to Glim: a small row in the notch with the app's icon, and an Inbox page that keeps the last thirty. macOS doesn't hand them to apps, so Glim reads the log the system keeps; that needs Full Disk Access, once, and stays on the Mac.
- In Eyes mode the pill is as small as it is while Glim swims around it.
- Her icon follows the app in front, and the weather no longer takes it over: with VS Code open she shows the terminal, rain or not. The weather speaks only when nothing you use does.
- Volume, Caps Lock, charging and the other alerts are one small row under the notch instead of a panel.
- The open island is compact (540 by 264) and its pages scroll when they have more to show. The Focus page is tighter, and the group icons drop their label.
- A switch for Glim's hello while she swims, in the Glim page and in Settings, so focus isn't interrupted.
- The mirror starts the moment you tap its button and stops when you tap it again; it has a larger preview with a Mirror label. The app is now signed by its bundle id, so macOS keeps the camera choice across updates instead of asking after every build.
- Settings → Day lists the accounts your calendars come from, with a shortcut to add a Google account to the Mac.
- The open island follows Lumi's layout: the day and time on top, the page, and a bottom bar with one icon per group and the open group spelled out. A pin keeps it open. Home opens on a large Glim who greets you by name, with the weather and an hourly forecast beside her.
- Volume, Caps Lock and charging alerts sit in the bar itself, widening the pill. A message from another app is a card: Glim holds it, with the app, the sender and all the text.
- The pill is a little wider, and Calendar shows a summary of the day (events, hours booked, what is due and what is next). Tap an event for its time, place, calendar and a Join button.
- Sound effects have four packs (Mech, Basic, Bubble, Press) with a small room around each, keyboard and message sounds can be switched off, and pages can arrive six ways.
- A README written for Glim, and a NOTICE for the code it builds on.

## 1.0.0 · 15 Dec 2026

Cove is now Glim. Settings and files move over by themselves the first time Glim opens.

- Glim's eyes in the closed notch are drawn on a pixel grid: eight shapes, any colour, pupil colour, pixel size, spacing, how far they follow you, shine, glow, blink, brows and moods.
- A pixel icon beside her eyes for what you are doing (chatting, coding, watching, music, a meeting, designing, writing, gaming, up late) and what the weather is about to do; once a day she warns about heat and cold.
- Customizing lives in the notch: the sliders button opens the Glim, Eyes and Pill pages, each with a live preview.
- Glim's colour, style (sea glass, 8-bit, clear) and something to wear (bow, crown, headphones, sprout, cap, flower, halo).
- Lyrics run along the top of the screen in the pill, which grows sideways instead of down over your tabs.
- In low tide, pushing the pointer to the top of the screen or dragging a file there brings the island back.
- A new icon, and the app, disk image and folders are called Glim.

## [0.1.0] - 2026-12-15

The first release, as Cove: a new look, and a native Mac app.

- A native Mac app for macOS 13 and later, one universal build for Apple silicon and Intel. On a MacBook with a notch it wraps the real one; elsewhere it draws its own.
- A new look on every system: the Sea glass palette, Geist for the interface and Departure Mono for figures. Progress of every kind is a tide line, a dithered pixel wave that fills as it rises.
- Glim, a sea glass jellyfish in 24×24 pixels with 24 moods: she dances to music, holds an umbrella before rain, sweats in the heat, dozes at night, cheers when focus ends and follows your pointer. Energy, pointer, wandering, chirps and the clock beside her are in Settings → Glim; she can be turned off.
- Colour: eight accents or the colours of the song's cover, a glow behind the open island (top, corner or aurora), and equalizer bars, wave or pixels. Calm stops the moving parts.
- Today: a hello from Glim, the day as an arc with your events, what's due this week from Reminders and daily habits with streaks.
- Weather from Open-Meteo, with rain hour by hour from six forecast models and how many agree ("3 of 6 forecasts"). Glim says when to bring an umbrella.
- The calendar in your colours: categories with a colour and a shape for each calendar or event, week and month views, and quick add from the island.
- Glim has two ways to keep you company with the island closed: she swims round the notch, hides behind it with only her eyes showing and stops now and then to say hello; or she sits in the island, watches your pointer and answers a pat.
- The open island groups its pages (Day, Music, Focus, Shelf, Mac, Agents): icons for the groups, words for the pages in one. Two fingers sideways move between groups, two fingers down on the closed island open it.
- Sounds after Lumi's: a tick for taps, soft clicks as you type, a whoosh for swipes, a rise and fall as the island opens and closes. Volume in Settings → Glim.
- Glim as only her eyes in the closed island, as Lumi's: jelly (tall glowing pills), fish (round, with a pupil) or minimal, in her mood's colour or one you pick, any size, with blinking, glow and expressions. The same eyes peek out while she hides in Swim.
- Settings after Lumi's: a Pill tab (what the closed island shows: time, day and time, weather, battery or nothing; width; music, timer and lyrics in it) and a Behaviour tab (open on hover or click, how long it waits to open and close, haptics, sounds, battery saving).
- The shelf: drop files, pictures or text on the island and Cove keeps them, between launches, to drag out again. Files are copied into Cove by default (or kept as links); removing Cove's copy puts it in the Trash.
- A mirror: tap the mirror button in the open island for a small look at yourself. The camera runs only while the mirror shows.
- Battery: on battery Glim swims at a slower frame rate, in Low Power Mode she only shows her eyes, and after two minutes away from the Mac she dozes and every timer stops. The moving glow, the equalizer and Glim's frames now animate in Core Animation, so Cove does no work per frame for them.
- Lighter: the pointer is followed from its own movements instead of 30 checks a second, the focus timer ticks only while it runs, Glim's frames are drawn once and kept, and services publish only real changes. At rest Cove uses well under 1% of a core.
- Notes that float on the desktop, a timer with a goal, a stopwatch with laps, a prompter for talks, and nudges to drink, rest your eyes and stretch.
- Message in a bottle: notes that wash up in the notch at a time, when you open an app or when you join a Wi-Fi.
- Low tide: the island ebbs to a thin line for fullscreen video, slideshows and screen sharing. Only agent questions, calls and a dying battery come through.
- Harbor: pair two computers on your network with a 6-digit code, then share the clipboard and the Files tray between them, encrypted end to end.
- Ambient waves or rain during a focus session.
- On the Mac, the assistant's face: all 25 shapes, in their own colours or any of the 11, chosen in Settings → Assistant. It looks curious while it thinks, happy with an answer and surprised when an agent asks.
- On the Mac, Now Playing reads any app again on macOS 15.4 and later (Spotify, Music, browsers), and lyrics follow the song on the Music page and in one line under the closed island.
- On the Mac, the Apps, System and AI usage pages.

Glim, Today, Weather, Notes, Prompter, the coloured calendar, bottles, low tide, Harbor and the ambient sound are in the Mac app in this release; GNOME and Windows get the new colours and type now, and these next.
