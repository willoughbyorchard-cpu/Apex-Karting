# Apex Karting — vehicle and circuit reference notes

## Whilton Mill International

The route data in `data/whilton_international_centerline.csv` is derived from the full-circuit vector centreline published by Kart Directory on its Whilton Mill circuit page. That page describes the map as traced from OpenStreetMap and checked against aerial imagery and gives a 1,054 m lap. The point sequence has been converted to metres and resampled at approximately 1.5 m spacing. The underlying OpenStreetMap data is © OpenStreetMap contributors and is available under the ODbL; Kart Directory publishes the derived circuit map. The 2026 Motorsport UK track licence independently confirms the International configuration is clockwise, 1,054 m long and 8 m reference width.

The vector trace is a much stronger basis than the previous hand-authored coordinate loop, and its sampled polyline has been checked for non-adjacent segment intersections. It is still a map-derived centreline, not a millimetre-accurate survey or a substitute for the venue's licensed drawing. Elevation and exact kerb/runoff placement remain future work.

## Rotax Senior MAX reference targets

BRP-Rotax publishes the 125 Senior MAX evo at 22 kW / 30 hp at 11,500 rpm and 21 Nm at 9,000 rpm. The engine is single-speed, uses a centrifugal clutch and has an electronically controlled exhaust valve. The operator's manual explains that gearing changes the speed/RPM relationship and that gearing should be selected for the circuit and conditions.

The current model uses those published peak targets, a 6.0:1 example chain ratio and 0.85 m rear tyre circumference as a tunable baseline. The engine torque curve between published points is approximated. The clutch engagement, kart mass, centre-of-gravity height, tyre friction, cornering stiffness, aerodynamic drag and yaw inertia are provisional chassis parameters, not claimed factory specifications.

Senior MAX has rear-only braking; front brakes are not permitted in the fixed-gear Senior MAX class. The model therefore transfers load forward under braking and limits rear braking and rear cornering force using the rear tyre's available grip. Rear lock-up reduces rear lateral capacity and can produce instability/oversteer.

## Calibration status

The code is a physically structured, tunable kart model, not a validated professional-grade simulator. It has been smoke-tested under scripted acceleration, steering and braking inputs. Accurate lap-time and handling calibration still requires telemetry from the actual kart: GPS speed, engine RPM, throttle/brake traces, steering angle (or a reliable proxy), tyre specification/pressures/temperatures and known gearing. Do not treat its output as a real-world setup or safety reference.

## References

- Motorsport UK, Whilton Mill 2026 Track Licence, International Circuit: https://www.apex-timing.com/goracing/results_download.php?pdf=results%2Fsports-timing-uk%2F2026%2F46145%2F2026_track_license_13.pdf
- Kart Directory, Whilton Mill full circuit survey map: https://www.kartdirectory.co.uk/circuits/whilton-mill/
- BRP-Rotax, 125 Senior MAX evo technical data: https://www.rotax-racing.com/en/Products/MAX-Engines/1-125-Senior-MAX-evo
- BRP-Rotax, 125 MAX operating manual: https://www.rotax-racing.com/assets/uploads/Engines/125-MAX_Operating-Manual.pdf
- Motorsport UK, Karting regulations (Senior MAX brake rules): https://www.motorsportuk.org/
