# RagebaitClock

**The alarm that actually wakes you.**

RagebaitClock is an iOS clock app built in SwiftUI. It does everything a normal clock app does, and it adds **Crazy Mode**: an alarm you can only turn off by winning a random mini-game.

[Download on the App Store](https://apps.apple.com/us/app/ragebaitclock-wake-up-alarm/id6815958242)

CSC 680 Final Project, San Francisco State University, Fall 2026

---

## Team

| Name | Role |
| :-- | :-- |
| Daivik Domadiya | Solo developer: design, development, testing, App Store release |

---

## Why I built this

I kept seeing the same thing in myself and the people around me. People who oversleep don't miss their alarm. They turn it off half asleep and go back to bed. Every alarm app makes that one tap too easy.

As a student, Resident Assistant and Student Lead at the campus rec center, I have early classes, early shifts and late nights, and being late has real consequences. I wanted an alarm that makes you prove you're awake before it goes quiet.

The idea is simple:

- **It shouldn't be hard, it should be awake-hard.** Each game takes under a minute and needs no skill, only an awake brain.
- **You don't get to choose.** The game is random every time, so half-asleep muscle memory can't learn a routine.
- **No escape hatches.** No snooze, and no closing the app to stop it.

It might be irritating for ten seconds. After that you're awake and on time, and that's the point.

This was also my first time using Swift, SwiftUI and Xcode. I wanted to take one idea all the way from a blank project to a real app on the App Store that strangers can download.

---

## Proposal

**Problem:** Standard alarms are too easy to dismiss while half asleep, so heavy sleepers turn them off without waking up.

**Solution:** A full replacement for the built-in Clock app, with an optional Crazy Mode. When a Crazy alarm rings, the screen is taken over by a random mini-game. The alarm only stops after you win it.

### Must-have features

| Feature | Description | Status |
| :-- | :-- | :-- |
| Alarms | Create, edit, delete and toggle alarms, with repeat days and labels | Done |
| Crazy Mode | Per-alarm switch. A ringing Crazy alarm opens a full-screen mission with no close button | Done |
| Random wake-up games | A random game is picked every time the alarm rings | Done (7 games) |
| Escape-proof alarms | Force-quitting or restarting the phone does not cancel a Crazy alarm. It keeps ringing until the game is won | Done |
| Timer | Countdown timer with Lock Screen and Dynamic Island Live Activity | Done |
| Stopwatch | Start, stop, laps, reset | Done |
| World Clock | Add cities and see their local time (173 cities) | Done |
| Alarm sounds | Bundled loud ringtones, plus importing your own | Done |
| Dark mode | Full light and dark mode support, including every game | Done |

### Nice-to-have features

| Feature | Status |
| :-- | :-- |
| Practice mode: preview any game from the alarm list without waiting for an alarm | Done |
| Custom lightning-bolt toggle for Crazy alarms | Done |
| Redesigned Dynamic Island and Live Activity | Planned |
| Timer and stopwatch that survive force-quit, like Apple Clock | Planned |
| Alarm list sorted by time regardless of on/off | Planned |
| Physical games: Walk It Off (step counter), Scan the Barcode (camera) | Planned |
| Simon Sequence memory game | Planned |

---

## The wake-up games

Every game requires a perfect streak. One mistake resets your progress, so you can't stumble through it half asleep.

| Game | What you do |
| :-- | :-- |
| Spot the STOP | Tap the real STOP button while it jumps to a new spot after every tap, surrounded by decoys |
| Math Rush | Solve a run of quick arithmetic problems |
| 1 to 9, Three Times | Tap scattered numbers 1 through 9 in order, three times |
| Type the Sentence | Type a long sentence exactly, with no typos |
| Color Trap | A color word is shown in a different ink color. Tap the ink, not the word, ten in a row |
| Memory Grid | Memorize a pattern of tiles, then repeat it |
| Tilt Maze | Tilt your phone to roll a ball through a maze while avoiding holes |

---

## Wireframes

Main flow: Crazy Mode

```mermaid
flowchart LR
    A[Alarm list] --> B[Add alarm<br/>Crazy Mode on]
    B --> C[Alarm rings]
    C --> D[Full-screen<br/>random game]
    D -->|Mistake| D
    D -->|Win| E[Alarm stops]
    C -->|Force-quit app| C
```

Wireframes for every must-have screen, designed in Figma.

### Clock screens

<table>
  <tr>
    <td align="center"><img src="docs/wireframes/01-alarms.png" width="200"><br>Alarms</td>
    <td align="center"><img src="docs/wireframes/02-edit-alarm.png" width="200"><br>Edit Alarm (Crazy Mode)</td>
    <td align="center"><img src="docs/wireframes/03-world-clock.png" width="200"><br>World Clock</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/wireframes/04-stopwatch.png" width="200"><br>Stopwatch</td>
    <td align="center"><img src="docs/wireframes/05-timers.png" width="200"><br>Timers</td>
    <td align="center"><img src="docs/wireframes/06-new-timer.png" width="200"><br>New Timer</td>
  </tr>
</table>

### Crazy Mode games

<table>
  <tr>
    <td align="center"><img src="docs/wireframes/07-spot-the-stop.png" width="200"><br>Spot the STOP</td>
    <td align="center"><img src="docs/wireframes/08-math-rush.png" width="200"><br>Math Rush</td>
    <td align="center"><img src="docs/wireframes/09-one-to-nine.png" width="200"><br>1 to 9, Three Times</td>
    <td align="center"><img src="docs/wireframes/10-type-the-sentence.png" width="200"><br>Type the Sentence</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/wireframes/11-color-trap.png" width="200"><br>Color Trap</td>
    <td align="center"><img src="docs/wireframes/12-memory-grid.png" width="200"><br>Memory Grid</td>
    <td align="center"><img src="docs/wireframes/13-tilt-maze.png" width="200"><br>Tilt Maze</td>
    <td></td>
  </tr>
</table>

---

## Work estimates and ownership

Solo project, so every feature is owned by Daivik Domadiya.

| Feature | Estimate (hours) |
| :-- | --: |
| Project setup, Git, learning SwiftUI and Xcode | 10 |
| Alarm list, add/edit alarm, persistence | 12 |
| Alarm scheduling with AlarmKit | 10 |
| Crazy Mode takeover and random game picker | 6 |
| Seven wake-up games | 24 |
| Escape-proof lock (force-quit and restart) | 8 |
| Timer, stopwatch, world clock | 12 |
| Live Activity and Dynamic Island | 6 |
| Sounds and ringtone import | 5 |
| Dark mode and UI polish | 6 |
| Testing, bug fixing, App Store submission | 12 |
| **Total** | **111** |

---

## Key decisions and thought process

- **Random games, not user-picked.** If you can choose, you'll pick the easiest one and learn to do it asleep. Randomness keeps your brain guessing.
- **Simple games, strict rules.** The games are easy but need a perfect streak. The goal is to wake you up, not to frustrate you.
- **Closing every loophole.** Beta testers found that force-quitting the app stopped the alarm. I added a "mission owed" lock. If the app is killed, follow-up alarms keep firing every minute until the game is won. These are capped at 60 to stay within the system's alarm limit.
- **Crazy Mode on by default.** That's the reason the app exists, but it can still be turned off for any alarm.
- **Every maze is solvable.** Tilt Maze places its trap holes randomly and then runs a breadth-first search to guarantee a path still exists.
- **Privacy first.** No accounts, no server, no ads, no analytics. Everything is stored on the device. The motion sensor is only used while Tilt Maze is on screen.
- **Ship early, then iterate.** Version 1.0 went to the App Store with the core idea. Version 1.1 added four new games, dark mode and the escape-proof lock, based on real feedback from friends who tried to break it.

---

## Built with

| Area | Technology |
| :-- | :-- |
| UI | SwiftUI, `@Observable`, Canvas and TimelineView for Tilt Maze |
| Alarms and timers | AlarmKit |
| Lock Screen and Dynamic Island | ActivityKit, WidgetKit Live Activity extension |
| Alarm buttons | App Intents |
| Audio | AVFoundation |
| Motion | Core Motion |
| Storage | UserDefaults with Codable, on-device only |
| Design | Figma (wireframes and App Store assets) |

Apple frameworks only. No third-party packages.

---

## Timeline

| When | Milestone |
| :-- | :-- |
| Fall 2026 | First time opening Xcode. Project set up on GitHub |
| October 2026 | Version 1.0 submitted, through Apple's review questions and an age-rating fix, then approved on the App Store |
| November 2026 | Version 1.1: four new games, dark mode, escape-proof lock, new ringtones. Approved November 13 |
| Next | Dynamic Island redesign, timer fixes, more games |

---

## Running the project

Requirements: a Mac with Xcode 26 and an iPhone on iOS 26.5 or later. AlarmKit alarms need a real device and don't ring properly in the Simulator.

```bash
git clone https://github.com/daicikd/RagebaitClock.git
cd RagebaitClock
open RagebaitClock.xcodeproj
```

Select the RagebaitClock scheme and your iPhone, then press Run. To try a game without waiting for an alarm, long-press any Crazy alarm and choose Preview Crazy Mode.

---

## What I learned

- **Users always find the shortcut.** Building something people can't cheat taught me more about edge cases than anything else.
- **An alarm that fails once is useless.** Reliability matters more than features.
- **Shipping is its own skill.** Signing, App Store review, privacy labels and age ratings were as much work as some features.

---

## Attribution

Designed and built by Daivik Domadiya. I used Claude (Anthropic) as an assistant for brainstorming, debugging and code review. I applied, tested and committed every change myself in Xcode. No tutorials were followed as the basis for the app.
