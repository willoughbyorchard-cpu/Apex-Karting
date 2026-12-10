# Prototype vehicle physics

Apex Karting currently uses a kinematic single-speed kart model intended as a controllable development prototype.

## Model components

- Longitudinal acceleration with a speed-dependent drive factor.
- Service braking and rolling/aerodynamic resistance.
- A kinematic bicycle approximation using a provisional 1.04 m wheelbase.
- A lateral-grip envelope to limit yaw acceleration in corners.
- Estimated engine RPM and illustrative tyre-temperature values.

## Important limitations

This is **not yet a validated Senior Rotax simulation**. The current model is not a full Pacejka tyre model, does not simulate a clutch/gearbox transient, does not yet calculate tyre carcass temperatures from contact-patch energy, and has not been calibrated against logged track telemetry. Values are provisional and must not be presented as measured Rotax data.

## Validation still required

1. Run in Godot and confirm acceleration, braking, steering, reset and collision behaviour.
2. Compare GPS speed, RPM, braking distances and cornering data from a real kart.
3. Tune tyre force curves and chassis response against repeatable telemetry.
4. Add wheel/steering animation and configurable physical wheel input.
