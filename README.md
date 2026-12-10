# Apex Karting

A physics-first kart racing simulator foundation, beginning with a **Senior Rotax-style direct-drive kart**.

> Status: prototype foundation. This is not yet a validated racing simulator or a Steam-ready product. Physics values are initial tunable estimates and must be calibrated against measured kart data.

## Goals

- Build a believable, learnable kart handling model before polishing visuals.
- Keep the vehicle model modular and expose tuning parameters.
- Add repeatable test circuits, telemetry and input-device support.
- Eventually support wheel/pedal hardware, force feedback, race sessions, multiplayer and Steam distribution.

## Current prototype

The first playable Godot 4 project creates a simple test circuit and a driveable kart. It includes:
- A rigid-body kart with separate front/rear lateral tyre-force approximations.
- Engine drive force, braking, rolling resistance and aerodynamic drag.
- Steering response that varies with speed.
- Keyboard controls and a chase camera.
- A basic HUD showing speed, RPM estimate, gear label and lap timer placeholder.

The model is deliberately a starting point, not a claim of exact Rotax 125 performance. There is no clutch, gearbox or torque-converter simulation: a Senior Rotax is direct drive, so the current drivetrain is a single-ratio approximation.

## Run it

1. Install Godot 4.3 or newer.
2. Clone this repository.
3. Open the repository folder in Godot.
4. Press **F6** with `scenes/main.tscn` open, or run the project with **F5**.

### Controls

| Input | Action |
|---|---|
| W / Up | Throttle |
| S / Down | Brake |
| A / Left | Steer left |
| D / Right | Steer right |
| Space | Handbrake / rear-axle lock test |
| R | Reset kart |

## Project layout

- `scenes/main.tscn` — project entry scene
- `scripts/main.gd` — procedural test environment, kart setup, camera and HUD
- `scripts/kart_physics.gd` — vehicle dynamics prototype
- `docs/PHYSICS_MODEL.md` — assumptions, limitations and calibration plan

## Physics development priorities

1. Validate mass, wheelbase, track width, centre-of-gravity height and axle loads.
2. Replace the simplified tyre model with a load-sensitive combined-slip model.
3. Add tyre temperature, wear and surface-state effects.
4. Calibrate engine power curve and gearing against dyno / GPS data.
5. Add measured telemetry replay and lap-to-lap comparison.
6. Validate against real Senior Rotax data before describing the simulation as realistic.

## Contributing

Open an issue with reproducible steps, hardware details, telemetry and expected behaviour. Keep physics changes measurable: document the parameter changed and the evidence supporting it.

## Licence

MIT. See [LICENSE](LICENSE).
