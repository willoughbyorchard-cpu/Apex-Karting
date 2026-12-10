# Physics model: prototype 0.1

## Intent

The first build is a test harness for a direct-drive Senior Rotax-style kart. It is designed to make the main force paths inspectable and tunable. It is **not** a validated physical replica.

## Current model

- Rigid-body chassis with a provisional combined kart/driver mass.
- Front and rear lateral forces generated from axle slip angles.
- Lateral force saturation using a friction coefficient and axle normal load.
- Approximate longitudinal load transfer.
- Single-ratio drive-force approximation, service braking, rolling resistance and quadratic aerodynamic drag.
- Speed-sensitive steering input scaling.

## Known simplifications

1. The tyre model is a linear cornering-stiffness model with a hard force cap, not a measured tyre curve.
2. Front/rear loads are static fractions plus a crude longitudinal transfer estimate; lateral load transfer and chassis jacking are not yet represented.
3. The rigid-body collision box is not a kart chassis/driver collision model.
4. The drivetrain is not a real Rotax powertrain model. RPM is currently an indicated estimate from speed.
5. There is no tyre temperature, wear, pressure, track temperature, rubbering-in, wet grip or surface evolution.
6. The test circuit is procedural and visual; it has no surveyed geometry, kerbs collision, elevation or timing sectors.
7. No force-feedback output or calibrated wheel input exists yet.

## Calibration data required

For a defensible simulation, collect:
- Kart and driver mass; front/rear axle weights.
- Wheelbase, front/rear track, ride height and centre-of-gravity estimates.
- Tyre make, compound, size, pressure and temperature.
- Engine dyno curve and sprocket ratio.
- GPS speed, steering angle, throttle/brake traces and IMU acceleration.
- Repeatable lap data from a known driver and setup.

Record the source, units, conditions and uncertainty for every measured parameter. Do not tune solely to subjective feel.

## Next model iterations

### 0.2 — tyres and load transfer
- Replace the hard-capped linear curve with a smooth load-sensitive tyre curve.
- Add lateral load transfer and combined longitudinal/lateral friction limits.
- Add front/rear axle force telemetry and yaw-rate logging.

### 0.3 — powertrain
- Add measured Rotax torque/power curve and realistic engine RPM constraints.
- Model chain/sprocket ratio, rolling radius and drivetrain losses.
- Separate engine braking and service braking.

### 0.4 — track and validation
- Import a surveyed track centreline and width.
- Add elevation, cambers, kerbs, barriers and track surface properties.
- Build telemetry CSV export and replay overlays.

## Design rule

Every realism claim must be backed by either a measurement, a documented engineering reference, or a clearly labelled assumption.
