# Apex Karting

A Godot 4 karting simulator prototype.

## Controls
- W / Up: throttle
- S / Down: brake
- A / Left: steer left
- D / Right: steer right
- R: reset

## Current prototype
- CharacterBody-based vehicle movement for predictable, responsive keyboard driving.
- Procedural Senior Rotax-inspired kart, driver, seat, steering wheel, engine and exhaust.
- Procedural fictional club circuit inspired by Whilton Mill, asphalt surface, painted edges, kerbs, grass, trees and paddock buildings.
- Chase camera, speed/RPM/session HUD and four tyre-temperature indicators.

## Run
Use Godot 4.3 or newer. Import `project.godot` and press F6/F5.

## Important limits
This is a playable visual/handling prototype, not a validated Senior Rotax simulator. The circuit is fictional and not a surveyed Whilton Mill replica. Tyre temperatures are illustrative estimates, not a calibrated thermal model. Physics values require validation against measured kart telemetry.

## Automated validation
GitHub Actions runs a headless Godot import/parse check on pushes and pull requests. A clean import verifies project/script loading, not driving feel or simulation accuracy.
