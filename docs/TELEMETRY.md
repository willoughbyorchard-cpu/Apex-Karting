# Practice telemetry recorder

Apex Karting includes an opt-in CSV recorder for collecting repeatable practice data. It is intended to make later comparisons and handling calibration possible; the current physics model is still provisional and the recorder does not validate it automatically.

## Controls

- Press **F8** during a practice session to start recording.
- Press **F8** again to stop and close the file safely.
- The HUD shows `TELEMETRY REC` while recording is active.

Recording is off by default. The game writes to Godot's per-user data directory, under `user://telemetry/`, rather than modifying the project folder. Each recording gets a date/time-based filename. In the Godot editor, use **Project → Open User Data Folder** to find the folder for the running project; open its `telemetry` subfolder.

## CSV fields

| Field | Meaning |
|---|---|
| `elapsed_s` | Seconds since recording began |
| `lap` | Current lap number for samples; completed lap number for lap events |
| `event` | `SAMPLE` at the target 20 Hz rate, or `LAP_COMPLETE` when the start/finish line is crossed |
| `x_m`, `y_m`, `z_m` | Kart world position in metres |
| `speed_kmh` | Forward speed magnitude in km/h |
| `engine_rpm` | Modelled engine speed |
| `throttle_pct`, `brake_pct` | Driver input from 0 to 100 percent |
| `steer_input` | Normalised steering input from -1 to +1 |
| `lateral_g`, `longitudinal_g` | Modelled lateral and longitudinal acceleration in g |
| `front_slip_deg`, `rear_slip_deg` | Modelled axle slip angles in degrees |
| `rear_lockup` | Modelled rear lock-up amount from 0 to 1 |
| `tyre_fl_c`, `tyre_fr_c`, `tyre_rl_c`, `tyre_rr_c` | Modelled tyre temperatures in °C |

The recorder targets 20 samples per second using the rendered frame loop, so samples may be less evenly spaced if the game stutters. The G values, slip angles and tyre temperatures are outputs of the current approximate simulation, not measured physical sensors. Lap events depend on the current map-derived start/finish crossing detector.

## Useful comparisons

For meaningful calibration, record a full session in the simulator and, separately, obtain real-kart data with matching units and timestamps where possible: GPS speed/position, engine RPM, throttle/brake, lap crossings, tyre specification and pressures. Compare speed traces and braking points first; do not tune several unrelated parameters at once.
