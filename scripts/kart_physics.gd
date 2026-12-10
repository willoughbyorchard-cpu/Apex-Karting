extends CharacterBody3D
class_name ApexKartPhysics

## Senior Rotax MAX single-speed kart model.
## Engine targets are based on BRP-Rotax's published Senior MAX evo data.
## Chassis, tyre and aerodynamic parameters remain tunable approximations until
## calibrated against GPS/engine telemetry from the user's actual kart.

@export_group("Vehicle")
@export var total_mass_kg: float = 160.0
@export var yaw_inertia_kg_m2: float = 27.5
@export var wheelbase_m: float = 1.04
@export var cg_height_m: float = 0.235
@export var front_weight_fraction: float = 0.46

@export_group("Rotax MAX powertrain")
@export var peak_power_kw: float = 22.0
@export var peak_power_rpm: float = 11500.0
@export var peak_torque_nm: float = 21.0
@export var peak_torque_rpm: float = 9000.0
@export var clutch_engagement_rpm: float = 4000.0
@export var chain_ratio: float = 6.0
@export var rear_tyre_circumference_m: float = 0.85
@export var drivetrain_efficiency: float = 0.91
@export var engine_limit_rpm: float = 14000.0
@export var ignition_power_drop_rpm: float = 13800.0

@export_group("Tyres and chassis")
@export var dry_tyre_mu: float = 1.48
@export var front_cornering_stiffness: float = 21500.0
@export var rear_cornering_stiffness: float = 24500.0
@export var max_steer_angle_rad: float = 0.39
@export var steering_rate_rad_s: float = 4.8
@export var rolling_resistance_n: float = 19.0
@export var aero_drag_coefficient_area: float = 0.62
@export var air_density_kg_m3: float = 1.225
@export var brake_pedal_force_n: float = 2600.0
@export var sliding_mu_factor: float = 0.72

var throttle_input := 0.0
var brake_input := 0.0
var steer_input := 0.0
var speed_mps := 0.0
var engine_rpm := 1800.0
var lateral_g := 0.0
var longitudinal_g := 0.0
var tyre_fl_temp := 25.0
var tyre_fr_temp := 25.0
var tyre_rl_temp := 25.0
var tyre_rr_temp := 25.0
var steering_visual := 0.0
var wheel_spin := 0.0
var rear_wheel_spin := 0.0
var rear_lockup := 0.0
var front_slip_angle := 0.0
var rear_slip_angle := 0.0
var understeer_amount := 0.0
var oversteer_amount := 0.0
var _yaw_rate := 0.0
var _steer_angle := 0.0
var _vertical_speed := 0.0
var _last_forward_speed := 0.0
var _engine_torque := 0.0
var _drive_force := 0.0
var _brake_force := 0.0

const GRAVITY := 9.81
const FRONT_AXLE_DISTANCE := 0.56
const REAR_AXLE_DISTANCE := 0.48

func _physics_process(delta: float) -> void:
	_read_controls()
	var dt := maxf(delta, 0.0001)
	var local_velocity: Vector3 = global_basis.inverse() * velocity
	var forward_speed := -local_velocity.z
	var lateral_speed := local_velocity.x
	var abs_speed := absf(forward_speed)
	var previous_forward_speed := forward_speed
	var previous_yaw_rate := _yaw_rate

	# Engine speed is coupled to road speed through the fixed chain ratio.
	# Below clutch engagement the engine can rev while the kart is still slow.
	var wheel_rpm := abs_speed * 60.0 / rear_tyre_circumference_m
	var coupled_rpm := wheel_rpm * chain_ratio
	var free_rev_rpm := lerpf(1800.0, 11500.0, throttle_input)
	# The centrifugal clutch slips while the engine is on the pipe, then the
	# engine speed progressively couples to road speed instead of snapping down.
	var coupling := smoothstep(clutch_engagement_rpm, 6500.0, coupled_rpm)
	engine_rpm = clampf(lerpf(free_rev_rpm, maxf(coupled_rpm, 1800.0), coupling), 1800.0, engine_limit_rpm)
	_engine_torque = _rotax_torque_at(engine_rpm)
	var clutch_engagement := smoothstep(2500.0, clutch_engagement_rpm, engine_rpm) if throttle_input > 0.0 else 0.0
	_drive_force = _engine_torque * chain_ratio * drivetrain_efficiency / maxf(rear_tyre_circumference_m / TAU, 0.01) * clutch_engagement * throttle_input
	_drive_force = minf(_drive_force, dry_tyre_mu * total_mass_kg * GRAVITY * (1.0 - front_weight_fraction))
	var drag_force := 0.5 * air_density_kg_m3 * aero_drag_coefficient_area * forward_speed * absf(forward_speed) + signf(forward_speed) * rolling_resistance_n
	var longitudinal_force := _drive_force - drag_force

	# Senior MAX uses a single rear hydraulic disc. Braking transfers load
	# forward, reducing the rear axle's available braking force and allowing
	# the rear tyres to lock if the pedal demand exceeds their grip.
	var static_front_load := total_mass_kg * GRAVITY * front_weight_fraction
	var static_rear_load := total_mass_kg * GRAVITY * (1.0 - front_weight_fraction)
	var requested_brake := brake_input * brake_pedal_force_n
	var rear_load := static_rear_load
	var rear_brake_capacity := dry_tyre_mu * rear_load
	# Iterate because rear-only braking unloads the rear axle, which in turn
	# lowers the brake force the rear tyres can transmit without locking.
	for iteration in range(4):
		rear_brake_capacity = dry_tyre_mu * rear_load
		_brake_force = minf(requested_brake, rear_brake_capacity)
		var trial_ax := (longitudinal_force - signf(forward_speed) * _brake_force) / total_mass_kg
		rear_load = clampf(static_rear_load + total_mass_kg * trial_ax * cg_height_m / wheelbase_m, static_rear_load * 0.16, total_mass_kg * GRAVITY * 0.82)
	rear_brake_capacity = dry_tyre_mu * rear_load
	rear_lockup = move_toward(rear_lockup, 1.0 if requested_brake > rear_brake_capacity else 0.0, 8.0 * dt)
	if rear_lockup > 0.02:
		_brake_force = minf(requested_brake, rear_brake_capacity * lerpf(1.0, sliding_mu_factor, rear_lockup))
	longitudinal_force -= signf(forward_speed) * _brake_force
	var longitudinal_accel := longitudinal_force / total_mass_kg
	forward_speed += longitudinal_accel * dt
	if absf(forward_speed) < 0.025 and throttle_input <= 0.0:
		forward_speed = 0.0

	# Load transfer is recomputed from actual acceleration for tyre force limits.
	var front_load := static_front_load - total_mass_kg * longitudinal_accel * cg_height_m / wheelbase_m
	rear_load = total_mass_kg * GRAVITY - front_load
	front_load = clampf(front_load, total_mass_kg * GRAVITY * 0.18, total_mass_kg * GRAVITY * 0.82)
	rear_load = maxf(total_mass_kg * GRAVITY - front_load, total_mass_kg * GRAVITY * 0.12)

	# Direct steering response with a small speed-sensitive reduction in lock.
	var speed_factor := clampf(abs_speed / 30.0, 0.0, 1.0)
	var speed_steer_scale := lerpf(1.0, 0.84, speed_factor)
	var target_steer := steer_input * max_steer_angle_rad * speed_steer_scale
	_steer_angle = move_toward(_steer_angle, target_steer, steering_rate_rad_s * dt)
	steering_visual = _steer_angle

	# Two-axle bicycle dynamics with independent front and rear slip angles.
	# Tyre forces build progressively, saturate at the friction limit, and
	# therefore naturally transition into understeer or power/braking oversteer.
	var safe_forward := maxf(abs_speed, 1.0)
	var front_velocity_lateral := lateral_speed + _yaw_rate * FRONT_AXLE_DISTANCE
	var rear_velocity_lateral := lateral_speed - _yaw_rate * REAR_AXLE_DISTANCE
	front_slip_angle = atan2(front_velocity_lateral, safe_forward) - _steer_angle
	rear_slip_angle = atan2(rear_velocity_lateral, safe_forward)
	var front_fy := -front_cornering_stiffness * front_slip_angle
	var rear_fy := -rear_cornering_stiffness * rear_slip_angle
	var front_limit := dry_tyre_mu * front_load
	var rear_lateral_mu := lerpf(dry_tyre_mu, dry_tyre_mu * sliding_mu_factor, rear_lockup)
	var rear_limit := rear_lateral_mu * rear_load
	# The rear axle cannot use full braking and full lateral grip simultaneously.
	var rear_brake_usage := clampf(_brake_force / maxf(rear_limit, 1.0), 0.0, 0.98)
	var rear_lateral_limit := rear_limit * sqrt(1.0 - rear_brake_usage * rear_brake_usage)
	front_fy = clampf(front_fy, -front_limit, front_limit)
	rear_fy = clampf(rear_fy, -rear_lateral_limit, rear_lateral_limit)
	var lateral_accel := (front_fy + rear_fy) / total_mass_kg
	var yaw_moment := FRONT_AXLE_DISTANCE * front_fy - REAR_AXLE_DISTANCE * rear_fy
	var yaw_accel := yaw_moment / yaw_inertia_kg_m2
	_yaw_rate += yaw_accel * dt
	# A kart cannot sustain a yaw rate that demands more lateral acceleration
	# than the available tyre grip. This is a physical envelope, not a fixed cap.
	var max_yaw_rate := dry_tyre_mu * GRAVITY / maxf(abs_speed, 2.0)
	_yaw_rate = clampf(_yaw_rate, -max_yaw_rate, max_yaw_rate)
	if abs_speed > 0.5:
		rotate_y(-_yaw_rate * dt)

	# Body-frame velocity must include the transport term from chassis yaw.
	# Without -r*v the local lateral velocity grows while the chassis rotates,
	# which creates an artificial spin unrelated to tyre forces.
	lateral_speed += (lateral_accel - _yaw_rate * forward_speed) * dt
	var lateral_damping := exp(-0.035 * dt)
	lateral_speed *= lateral_damping
	velocity = global_basis * Vector3(lateral_speed, 0.0, -forward_speed)
	_vertical_speed -= GRAVITY * dt
	velocity.y = _vertical_speed
	move_and_slide()
	if is_on_floor() and _vertical_speed < 0.0:
		_vertical_speed = 0.0

	speed_mps = absf(forward_speed)
	longitudinal_g = longitudinal_accel / GRAVITY
	lateral_g = absf(lateral_accel) / GRAVITY
	understeer_amount = clampf((absf(front_slip_angle) - absf(rear_slip_angle) - 0.025) * 5.0, 0.0, 1.0)
	oversteer_amount = clampf(maxf(absf(rear_slip_angle) - 0.08, 0.0) * 2.0 + rear_lockup * 0.45, 0.0, 1.0)
	wheel_spin += (forward_speed / 0.135) * dt
	rear_wheel_spin += (forward_speed / 0.135) * (1.0 - rear_lockup) * dt
	_last_forward_speed = forward_speed
	_update_tyre_temperatures(dt, speed_mps, front_slip_angle, rear_slip_angle, lateral_g, rear_lockup)

func _rotax_torque_at(rpm: float) -> float:
	# Curve approximates the published 21 Nm at 9,000 rpm and 22 kW at 11,500 rpm.
	var curve := PackedFloat32Array([1800.0, 5.0, 4000.0, 10.0, 6000.0, 15.0, 7500.0, 19.0, 9000.0, 21.0, 10500.0, 20.0, 11500.0, 18.25, 12500.0, 16.5, 13500.0, 14.0, 13800.0, 10.0, 14000.0, 0.0])
	for i in range(0, curve.size() - 2, 2):
		if rpm <= curve[i + 2]:
			return lerpf(curve[i + 1], curve[i + 3], inverse_lerp(curve[i], curve[i + 2], rpm))
	return 0.0

func _read_controls() -> void:
	var keyboard_throttle: float = 1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0
	var keyboard_brake: float = 1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0
	var left: bool = Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right: bool = Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var keyboard_steer: float = float(right) - float(left)
	var pad_steer: float = 0.0
	var pad_throttle: float = 0.0
	var pad_brake: float = 0.0
	var pads: Array[int] = Input.get_connected_joypads()
	if not pads.is_empty():
		var device: int = pads[0]
		pad_steer = Input.get_joy_axis(device, JOY_AXIS_LEFT_X)
		pad_throttle = clampf((Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) + 1.0) * 0.5, 0.0, 1.0)
		pad_brake = clampf((Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT) + 1.0) * 0.5, 0.0, 1.0)
	if absf(pad_steer) < 0.12:
		pad_steer = 0.0
	else:
		pad_steer = signf(pad_steer) * inverse_lerp(0.12, 1.0, absf(pad_steer))
	throttle_input = maxf(keyboard_throttle, pad_throttle)
	brake_input = maxf(keyboard_brake, pad_brake)
	steer_input = keyboard_steer if keyboard_steer != 0.0 else pad_steer

func _update_tyre_temperatures(dt: float, speed: float, front_slip: float, rear_slip: float, cornering_g: float, lockup: float) -> void:
	var front_work := absf(front_slip) * speed * 0.20 + maxf(cornering_g - 0.25, 0.0) * 0.30
	var rear_work := absf(rear_slip) * speed * 0.18 + maxf(cornering_g - 0.25, 0.0) * 0.27 + lockup * 0.55
	var cooling := 0.035 + speed * 0.00055
	tyre_fl_temp = clampf(tyre_fl_temp + front_work * dt - (tyre_fl_temp - 25.0) * cooling * dt, 20.0, 125.0)
	tyre_fr_temp = clampf(tyre_fr_temp + front_work * dt - (tyre_fr_temp - 25.0) * cooling * dt, 20.0, 125.0)
	tyre_rl_temp = clampf(tyre_rl_temp + rear_work * dt - (tyre_rl_temp - 25.0) * cooling * dt, 20.0, 125.0)
	tyre_rr_temp = clampf(tyre_rr_temp + rear_work * dt - (tyre_rr_temp - 25.0) * cooling * dt, 20.0, 125.0)

func reset_vehicle(new_transform: Transform3D) -> void:
	global_transform = new_transform
	velocity = Vector3.ZERO
	_vertical_speed = 0.0
	_last_forward_speed = 0.0
	_yaw_rate = 0.0
	_steer_angle = 0.0
	steering_visual = 0.0
	wheel_spin = 0.0
	rear_wheel_spin = 0.0
	rear_lockup = 0.0
	speed_mps = 0.0
	engine_rpm = 1800.0
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	lateral_g = 0.0
	longitudinal_g = 0.0
	front_slip_angle = 0.0
	rear_slip_angle = 0.0
	understeer_amount = 0.0
	oversteer_amount = 0.0
	tyre_fl_temp = 25.0
	tyre_fr_temp = 25.0
	tyre_rl_temp = 25.0
	tyre_rr_temp = 25.0
