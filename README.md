# APEX KARTING

A Godot 4.4 kart-racing simulator prototype, now with a dedicated front-end, a Senior Rotax practice session and an early Whilton Mill International training-layout reconstruction.

## Current build
- Professional-style title screen with practice launch, circuit selection, kart garage and settings pages.
- Senior Rotax 125 is the currently available kart; future kart classes are displayed as planned slots.
- Whilton Mill International is the currently available circuit; other layouts are planned slots.
- Practice scene includes a chase camera, lap timing, tyre temperature display and early Rotax-inspired handling model.
- Procedural kart/driver model with a refined steering wheel and helmet assembly.

## Track reference and limitations
The Whilton Mill International route is being reconstructed from the 2026 Motorsport UK track licence plan. The licence identifies the International configuration as clockwise, 1,054 m and 8 m reference width. The in-game centreline is manually approximated to that length; it is not survey-grade or laser-scanned data. Do not use it for real-world safety, navigation or competition purposes.

## Running
Open `project.godot` in Godot 4.4 or later and press Run. The project opens at the menu; select Start Practice to enter the driving scene.

## Steam status
This repository is not yet a Steam release. A Steam release will require final gameplay/content, platform export testing, store assets, a Steamworks partner account, Steam Direct onboarding and a release build. Steamworks API integration is optional for a basic Steam release but recommended for achievements, leaderboards, cloud saves and other platform features.
