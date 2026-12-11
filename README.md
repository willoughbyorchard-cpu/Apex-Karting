# APEX KARTING

A Godot 4.4 kart-racing simulator prototype with a dedicated sim-racing-style home screen, a Senior Rotax practice session and a map-derived Whilton Mill International circuit.

## Current build
- Full-screen launcher with practice session, circuit map preview, garage and settings pages.
- Senior Rotax 125 practice kart, separate driver and kart visuals, animated steering wheel, full-face helmet and rounded nose cone.
- Whilton Mill International centreline traced from a published full-circuit vector map and scaled to the 2026 Motorsport UK licensed length.
- 8 m road width, start/finish line and grid, circuit edges, subtle rubber line and corner kerbs.
- Single-speed Rotax-style powertrain, centrifugal clutch behaviour, rear-only braking, load transfer, front/rear tyre slip and rear lock-up behaviour.
- Optional 20 Hz CSV telemetry recorder (F8) for collecting driving data during practice.

## Circuit accuracy
The current route is a map-derived centreline, not a laser scan or survey-grade recreation. The 2026 Motorsport UK licence confirms the International configuration is clockwise, 1,054 m and 8 m reference width. Elevation, kerbs, barriers and runoff still need detailed survey-based refinement.

## Physics accuracy
The engine's published peak targets are 22 kW / 30 hp at 11,500 rpm and 21 Nm at 9,000 rpm. The torque curve between those points and the chassis/tyre parameters are approximations. Proper calibration requires telemetry from the real kart. See `docs/PHYSICS_MODEL.md` and `docs/TELEMETRY.md` for the recorder workflow.

## Running
Open `project.godot` in Godot 4.4 or later and press Run. The project opens at the home screen; choose Enter Practice.

## Steam status
This is not yet a Steam release. It still needs final art, audio, race/session features, controller and platform testing, optimisation, store assets and release QA. Steamworks features can be added when the core game is ready.


## Map attribution
Circuit centreline derived from OpenStreetMap contributors (ODbL), using the Whilton Mill full-circuit vector map published by Kart Directory and checked against aerial imagery.
