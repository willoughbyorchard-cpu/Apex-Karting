# Apex Karting

A Godot 4 Senior Rotax-style karting simulator prototype.

## Current build
- Keyboard driving: W/Up throttle, S/Down brake, A/Left and D/Right steering, Space rear-lock test, R reset.
- Procedurally modelled kart with chassis, seat, driver, helmet, steering wheel, engine, exhaust, chain guard and tyres.
- A bespoke technical club circuit inspired by the character of Whilton Mill, with kerbs, track markings, paddock buildings, grass and trees. It is not a surveyed or dimensionally accurate Whilton Mill recreation.
- Chase camera, speed/RPM/session HUD and four live tyre-temperature indicators.

## Run
1. Install Godot 4.3 or newer (standard build, not .NET).
2. Download or clone this repository.
3. Import `project.godot` in Godot 4 and press F5.

## Important simulation limits
This is an evolving prototype, not a validated Senior Rotax simulator. The kart geometry is assembled from simple 3D primitives. Tyre temperatures are illustrative estimates driven by slip and speed, not a thermodynamic tyre model. Vehicle parameters and handling need calibration against real telemetry. The circuit is fictional and Whilton-inspired, not a scan or accurate replica.

## Next priorities
- Accurate surveyed Whilton Mill layout and elevation data, subject to permission/licensing.
- Proper kart chassis/driver assets and materials.
- Load-sensitive combined-slip tyres, Rotax engine curve, sprocket ratio and drivetrain calibration.
- Telemetry logging, wheel/pedal support and force feedback.
