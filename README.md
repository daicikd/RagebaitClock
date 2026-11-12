<div align="center">

<img src="RagebaitClock/Assets.xcassets/AppIcon.appiconset/logo.png" alt="RagebaitClock app icon" width="128" height="128" />

# RagebaitClock

**The alarm clock that actually wakes you UP.**

A complete iOS clock app — alarms, world clock, stopwatch and timers — with a
**Crazy Mode** that won't stop ringing until you beat one of **7 random wake-up
mini-games**.

<p>
  <img alt="iOS 26.5+" src="https://img.shields.io/badge/iOS-26.5%2B-000000?style=for-the-badge&logo=apple&logoColor=white" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-F05138?style=for-the-badge&logo=swift&logoColor=white" />
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-0A84FF?style=for-the-badge&logo=swift&logoColor=white" />
  <img alt="AlarmKit" src="https://img.shields.io/badge/AlarmKit-FF9500?style=for-the-badge&logo=apple&logoColor=white" />
  <img alt="Version 1.1" src="https://img.shields.io/badge/version-1.1-34C759?style=for-the-badge" />
</p>

</div>

---

## Why RagebaitClock?

Snooze buttons are too easy. Half-asleep you will tap *Stop*, roll over, and
wake up an hour late.

RagebaitClock fixes that. Turn on **Crazy Mode** and, when the alarm rings, the
whole app turns into a wake-up challenge. Closing the app, force-quitting it or
flipping the alarm off doesn't work — the **only** way out is to finish the
mission. It might make you a little angry. You'll also be on time.

*Irritating for ten seconds. Awake — and on time — for the rest of the day.*

---

## Features

### Alarms — with Crazy Mode

- Repeat on any days of the week, add labels, and pick from **17 built-in tones**
  or **your own ringtone**
- **Crazy Mode is on by default** for every new alarm, so the app does its job
  out of the box (it can be switched off per alarm)
- Crazy alarms are easy to spot: their switch turns **orange** and carries a
  small 3D **lightning bolt**, while normal alarms keep Apple's green switch
- Rings through Silent mode and Focus using Apple's **AlarmKit**, with a Lock
  Screen and Dynamic Island alert
- One-time alarms switch themselves off after you solve them, and stay in the
  list as history — just like the stock Clock app

### World Clock
- **173 hand-picked cities** — find your actual city, not just one city per
  time zone (e.g. Ahmedabad and Surat, not only "Kolkata")
- Live-updating times for every city you add

### Stopwatch
- Lap tracking with a swipeable **digital ↔ analog** clock face
- Date-based timing, so it stays accurate across tab switches and redraws

### Timers
- Run multiple timers at once, with reusable **Recents**
- Backed by real AlarmKit timers — live countdown in the **Dynamic Island** and
  on the Lock Screen, and they ring even when the app is closed

### Dark mode, done properly
- The entire app — including every crazy-mode game — has its own light and dark
  palette, tuned for readability at 6 a.m.

---

## Wake-up missions

When a Crazy alarm rings, one of **seven missions** is picked **at random**, so
your brain can't memorize the routine. Every mission demands a **perfect
streak** — one mistake and your progress resets.

| Mission | What you have to do | One mistake… |
| :-- | :-- | :-- |
| **Spot the STOP** | Find the one correctly spelled **STOP** among 14 look-alikes (`STPO`, `5TOP`, `SOTP`…) and tap it **10 times in a row**. Every tap reshuffles the board. | Resets the count to 0 |
| **Math Rush** | Solve **3 addition problems in a row** on a keypad whose digits scramble into new positions every time. | Resets the streak and deals a new problem |
| **1 to 9, Three Times** | Tap 1 through 9 in order across a shuffled grid, **three rounds in a row**. | Sends you back to round 1 |
| **Type the Sentence** | Type a random **~30-word sentence** exactly. It's **case-sensitive**, with surprise capitals to catch skimmers. Autocorrect is off and pasting is blocked. | Turns the word red and blocks progress until fixed |
| **Color Trap** | The word "RED" appears in blue ink. Tap the **ink color**, not the word, **10 times in a row**, with **3.5 seconds** per card. After 5, the answer buttons start using misleading colors too. | A wrong tap or a timeout resets the streak |
| **Memory Grid** | Tiles flash on a 4×4 grid; tap the ones that lit up. 3 rounds of 4, 5 and 6 tiles, with the flash shrinking from **1.2 s to 0.8 s**. | Shows what you missed and deals a new pattern |
| **Tilt Maze** | Tilt the phone to roll a ball through a fresh **7×10 maze** into the glowing goal, past **6 trap holes**. | Falling in sends the ball back to the start |

Each game is designed to take roughly 30–90 seconds when you're properly awake —
and a lot longer when you're not.

---

## How Crazy Mode stays inescapable

```mermaid
flowchart TD
    A([Crazy alarm rings]) --> B["Mission marked as owed<br/>(saved to disk)"]
    B --> C{"What does the user do?"}
    C -->|Taps Stop on Lock Screen| D[App opens into the mission]
    C -->|Force-quits the app| E[iOS re-rings every minute<br/>for up to 1 hour]
    C -->|Ignores it| E
    E --> D
    D --> F{Mission solved?}
    F -->|No| G["App stays locked:<br/>no toggle, edit or delete<br/>alarm sound keeps looping"]
    G --> F
    F -->|Yes| H([Alarm stops · nags cancelled<br/>one-time alarm switches off])
```

1. **The debt is saved instantly.** The moment a crazy alarm rings, "mission
   owed" is written to disk — force-quitting, swiping the app away or rebooting
   doesn't clear it.
2. **The app checks the clock on every launch.** Even if the app wasn't running
   when the alarm went off, it works out that a crazy alarm rang and wasn't
   solved, and opens straight into the mission before the alarm list is shown.
3. **The alarm is locked.** While a mission is owed, that alarm can't be
   switched off, edited or deleted.
4. **iOS keeps nagging.** A burst of one-off follow-up alarms (one per minute,
   for up to an hour) is scheduled with AlarmKit, so the phone keeps ringing
   even if the app is killed.
5. **The app itself keeps ringing.** The mission screen loops the alarm sound
   in-app — through the silent switch — until you're done.

---

## Ringtones

| Bold & Loud | Classic | Your own |
| :-- | :-- | :-- |
| SOS · Ambulance · Police · Air Raid · Fire Alarm · Klaxon · Red Alert · Buzzer · Rapid Beeper · Siren | Default · Radar · Beep · Pulse · Chime · Bells · Waves · Cosmic | Import **any audio file** (mp3, m4a, wav…) from Files |

- Tap any tone to preview it for **15 seconds**; switching tones or leaving the
  screen stops it instantly.
- Imported ringtones are converted on-device and trimmed to **30 seconds** —
  the iOS limit for alarm sounds.

> **Known iOS limitation:** AlarmKit currently can't play sounds saved by the
> app at runtime (Apple has acknowledged this as a bug). Until it's fixed, an
> imported ringtone may play as the default tone on the Lock Screen — it still
> plays on the in-app mission screen. Bundled tones aren't affected.

---

## Built with

| | |
| :-- | :-- |
| **UI** | SwiftUI · `@Observable` · `TabView` · `fullScreenCover` |
| **Alarms & timers** | AlarmKit (`AlarmManager`, relative + fixed schedules) |
| **Lock Screen / Dynamic Island** | ActivityKit · WidgetKit Live Activity extension |
| **Tilt Maze** | Core Motion (device motion) · SwiftUI `Canvas` + `TimelineView` at 60 fps |
| **Buttons on the alert** | App Intents (`LiveActivityIntent`) |
| **Audio** | AVFoundation (`AVAudioPlayer`, `AVAudioFile` conversion) |
| **Storage** | `UserDefaults` + `Codable` — no account, no server |
| **Concurrency** | Swift Concurrency, `MainActor`-isolated by default |

---

## Project structure

```
RagebaitClock/
├── RagebaitClock/                    # The app
│   ├── RagebaitClockApp.swift        # Entry point, injects AlarmStore
│   ├── ContentView.swift             # Tabs + crazy-mode takeover
│   │
│   ├── AlarmStore.swift              # Source of truth · AlarmKit scheduling · mission lock
│   ├── WakeAlarm.swift               # Alarm model · next / most-recent fire dates
│   ├── AlarmView.swift               # Alarm list · lightning-bolt crazy switch
│   ├── AddAlarmView.swift            # Create / edit alarm · Crazy Mode card
│   │
│   ├── CrazyMode.swift               # Random mission picker + full-screen mission view
│   ├── CrazyTheme.swift              # Light/dark palette for missions
│   ├── TapMovingButtonMission.swift  # Spot the STOP
│   ├── MathMission.swift             # Math Rush
│   ├── TapInOrderMission.swift       # 1 to 9, Three Times
│   ├── TypeSentenceMission.swift     # Type the Sentence
│   ├── ColorTrapMission.swift        # Color Trap
│   ├── MemoryGridMission.swift       # Memory Grid
│   ├── TiltMazeMission.swift         # Tilt Maze (maze generator, physics, renderer)
│   │
│   ├── AlarmSound.swift              # Tones · custom ringtone import · picker
│   ├── SoundPlayer.swift             # Previews + in-app looping
│   ├── Sounds/                       # Bundled .wav tones
│   │
│   ├── WorldClockView.swift          # World clock
│   ├── WorldCities.swift             # 173-city dataset
│   ├── StopwatchView.swift           # Stopwatch
│   ├── TimersView.swift              # Timers
│   ├── TimeFormatting.swift
│   ├── OpenRagebaitAppIntent.swift   # "Open" button on the alarm alert
│   └── RagebaitAlarmMetadata.swift   # Shared with the widget
│
└── RagebaitClockWidget/              # Live Activity (Lock Screen + Dynamic Island)
```

---

## Getting started

**Requirements:** a Mac with **Xcode 26**, and an **iPhone on iOS 26.5+**.
AlarmKit needs a real device — alarms don't ring properly in the Simulator.

```bash
git clone https://github.com/daicikd/RagebaitClock.git
cd RagebaitClock
open RagebaitClock.xcodeproj
```

1. Select the **RagebaitClock** scheme and your iPhone at the top of Xcode.
2. Under **Signing & Capabilities**, pick your own team for both the app and
   the `RagebaitClockWidgetExtension` target.
3. Press **▶** and allow alarm access when prompted.

**Quick test:** create an alarm 2 minutes ahead (Crazy Mode is on by default),
let it ring, swipe the app away, then reopen it — you should land straight in
the mission. Long-press any crazy alarm in the list → **Preview Crazy Mode** to
try a random mission without waiting (previews have a close button; real alarms
don't).

---

## Extending the app

### Add a new wake-up mission
1. Create a SwiftUI view that takes `let onComplete: () -> Void` and calls it
   when the player wins. Use `CrazyTheme` colors so it works in dark mode.
2. In `CrazyMode.swift`, add a case to `WakeMissionKind`, plus its `title`,
   `systemImage`, `instruction` text and its view in `view(onComplete:)`.

That's it — the random picker includes it automatically.

### Add a bundled ringtone
1. Drop a `.wav` / `.caf` file (**30 seconds or less**) into `RagebaitClock/Sounds/`.
2. Add its file name (without extension) to `AlarmSound.bold` or
   `AlarmSound.classic` — and to `displayName` if it needs spaces.

---

## Roadmap

- [x] Alarms, world clock, stopwatch, timers
- [x] Crazy Mode with 7 random missions
- [x] Perfect-streak rules: one mistake resets progress
- [x] Force-quit-proof mission lock
- [x] Full dark mode support
- [x] Bold ringtones + import your own
- [ ] More missions — Walk It Off (step counter), Scan the Barcode, Simon Sequence…
- [ ] Difficulty levels per alarm
- [ ] Wake-up streaks & stats
- [ ] Home Screen widget for the next alarm

---

## Privacy

RagebaitClock collects **no data**. There are no accounts, no analytics and no
network requests — your alarms, cities, timers and ringtones never leave your
iPhone. Tilt Maze reads the motion sensor only while the game is on screen, and
that data is never stored or sent anywhere.

---

<div align="center">

Built with SwiftUI by **[Daivik Domadiya](https://github.com/daicikd)** — CS @ San Francisco State University.

*Set it. Rage at it. Wake up anyway.*

</div>
