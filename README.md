# Natya

Natya is a Mac app that teaches the first basics of Bharatanatyam. It watches you through the laptop camera and tells you, live, when your hand, face or body is in the right position.

It is made for beginners, and for people coming back to dance, who want some confidence before they join a class. It doesn't replace a guru. The aim is to make the basics feel small and doable, so learners finish them and go find a teacher.

The style taught is Kalakshetra. The coach's tone is encouraging, never strict.

## What's inside

| Module | What you practise |
|---|---|
| Hastas | 9 hand gestures (5 single hand, 4 double hand), with live finger tracking |
| Bhedas | 9 head, neck and eye movements |
| Stances | Samapadam, Aramandi and Muzhumandi, each with a timed hold |
| Adavus | Tattadavu and Natadavu, step by step, then to the beat at three speeds |
| Namaskaram | An 11 step guided salutation |
| Warm-up | A short warm-up with a countdown and a speaking coach |
| Hasta Rush | A one minute card game: the screen names a hasta, you show it to the camera |

There is also an onboarding flow, a practice log, a glossary, a "First Class Ready" progress page and settings. A recorded coach voice speaks throughout. All progress stays on the Mac, and no video leaves it.

## How it works

- **The camera is the screen.** The camera feed fills the window, and every panel floats on top of it like glass.
- **Apple Vision, on device.** Hand pose for hastas, body pose for stances and adavus, and face landmarks for bhedas. Each check is a simple rule, for example a knee angle for Aramandi.
- **SwiftUI**, built as a Swift package for macOS 14 and later.
- **Fonts:** Eczar for headings, Mukta for everything else.
- **Art:** hand-drawn illustrations of every hasta, stance, adavu and Namaskaram step, cut out on a paisley ground.

## Design first

Every screen the learner sees is designed in [Paper](https://paper.design) before it is built. The Paper file is the source of truth, and the app is kept matching it screen by screen.

## Project layout

```
App/                  The Mac app (Swift package)
  Sources/Natya/
    Views/            Screens
    Design/           Colours, type, spacing, the coach character
    Vision/           Hand, body and face checks
    Camera/ Audio/    Camera feed, coach voice and beats
    Content/          Hastas, bhedas, stances, adavus, glossary
    Store/            Progress and practice log
    Resources/        Fonts, images, voice lines
  scripts/package.sh  Builds Natya.app
  scripts/release.sh  Publishes a new version as a GitHub release
```

## Build and run

You need a Mac with macOS 14 or later and the Xcode command line tools.

```
cd App
scripts/package.sh
open build/Natya.app
```

The first time it opens, the app asks for camera access.

## Updates

Natya updates itself with [Sparkle](https://sparkle-project.org). Each new version is a GitHub release with a signed zip and an `appcast.xml`. Installed copies check for it, download it in the background, and the coach offers a restart on Home. Settings has Check Now.

## Status

This is a personal and portfolio project. It isn't on the App Store.
