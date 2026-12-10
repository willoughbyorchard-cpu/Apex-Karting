extends CharacterBody3D
class_name ApexKartPhysics

## Prototype Senior Rotax-style single-speed kart model.
## Parameters are provisional; calibrate against measured kart telemetry before claiming simulation accuracy.

@export_group("Powertrain")
@export var max_forward_speed: float = 34.0
@export var acceleration: float = 5.0
@export var service_braking: float = 13.0
@export var rolling_drag: float = 0.24
@export var aero_drag: float = 0.008
@export var idle_rpm: float = 1800.0
@export var rpm_per_mps: float = 355.0

@export_group("Chassis")
@export var max_steer_angle: float = 0.42
@export var steering_response: float = 7.0
@export var wheelbase: float = 1.04
@export var max_lateral_g: float = 1.35
@export var lateral_grip: float = 15.0
@export var gravity: float = 9.81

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
var _vertical_speed := 0.0
var _last_speed := 0.0
var _steer_angle := 0.0
var _previous_lateral_speed := 0.0

func _physics_process(delta: float) -> void:
	_read_controls()
	var local_velocity := global_basis.inverse() * velocity
	var forward_speed := -local_velocity.z
	var lateral_speed := local_velocity.x
	var previous_forward_speed := forward_speed

	# A single-speed Rotax has no gear changes. Drive and brake forces are
	# integrated separately from steering so the model remains controllable.
	if throttle_input > 0.0 and brake_input <= 0.0:
		var drive_factor := 1.0 - 0.22 * clampf(absf(forward_speed) / max_forward_speed, 0.0, 1.0)
		forward_speed = move_toward(forward_speed, max_forward_speed, acceleration * drive_factor * throttle_input * delta)
	elif brake_input > 0.0:
		forward_speed = move_toward(forward_speed, 0.0, service_braking * brake_input * delta)
	else:
		var resistance := rolling_drag + aero_drag * forward_speed * forward_speed
		forward_speed = move_toward(forward_speed, 0.0, resistance * delta)

	_steer_angle = move_toward(_steer_angle, steer_input * max_steer_angle, steering_response * delta)
	steering_visual = _steer_angle
	wheel_spin += (forward_speed / 0.28) * delta

	# Kinematic bicycle approximation, limited by available lateral grip.
	# This prevents the old model's yaw rate from increasing without limit.
	var yaw_rate := 0.0
	if absf(forward_speed) > 0.25:
		yaw_rate = forward_speed * tan(_steer_angle) / wheelbase
		var grip_limited_rate := max_lateral_g * gravity / maxf(absf(forward_speed), 0.25)
		yaw_rate = clampf(yaw_rate, -grip_limited_rate, grip_limited_rate)
		rotate_y(-yaw_rate * delta)

	# Lateral velocity decays through tyre force. The force is capped to the
	# approximate grip envelope instead of snapping the kart sideways to zero.
	var lateral_accel_needed := lateral_speed / maxf(delta, 0.0001)
	var lateral_accel_limit := max_lateral_g * gravity
	var lateral_accel := clampf(lateral_accel_needed, -lateral_accel_limit, lateral_accel_limit)
	lateral_speed = move_toward(lateral_speed, 0.0, minf(lateral_grip * delta, absf(lateral_speed)) )
	if absf(lateral_accel_needed) > lateral_accel_limit:
		lateral_speed += signf(lateral_accel_needed) * lateral_accel_limit * delta * 0.12

	_vertical_speed -= gravity * delta
	velocity = global_basis * Vector3(lateral_speed, 0.0, -forward_speed)
	velocity.y = _vertical_speed
	move_and_slide()
	if is_on_floor() and _vertical_speed < 0.0:
		_vertical_speed = 0.0

	speed_mps = absf(forward_speed)
	longitudinal_g = (forward_speed - previous_forward_speed) / maxf(delta, 0.0001) / gravity
	lateral_g = absf(yaw_rate * forward_speed) / gravity
	_last_speed = forward_speed
	_previous_lateral_speed = lateral_speed
	engine_rpm = clampf(idle_rpm + speed_mps * rpm_per_mps, idle_rpm, 14000.0)
	_update_tyre_temperatures(delta, speed_mps, _steer_angle, lateral_g)

func _read_controls() -> void:
	throttle_input = 1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0
	brake_input = 1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0
	var left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	steer_input = float(right) - float(left)

func _update_tyre_temperatures(delta: float, speed: float, steering: float, cornering_g: float) -> void:
	var slip_work := absf(steering) * speed * 0.025 + maxf(cornering_g - 0.25, 0.0) * 0.16
	var cooling := 0.025 + speed * 0.00045
	tyre_fl_temp = clampf(tyre_fl_temp + slip_work * delta - (tyre_fl_temp - 25.0) * cooling * delta, 20.0, 125.0)
	tyre_fr_temp = clampf(tyre_fr_temp + slip_work * delta - (tyre_fr_temp - 25.0) * cooling * delta, 20.0, 125.0)
	tyre_rl_temp = clampf(tyre_rl_temp + slip_work * 0.85 * delta - (tyre_rl_temp - 25.0) * cooling * delta, 20.0, 125.0)
	tyre_rr_temp = clampf(tyre_rr_temp + slip_work * 0.85 * delta - (tyre_rr_temp - 25.0) * cooling * delta, 20.0, 125.0)

func reset_vehicle(new_transform: Transform3D) -> void:
	global_transform = new_transform
	velocity = Vector3.ZERO
	_vertical_speed = 0.0
	_last_speed = 0.0
	_previous_lateral_speed = 0.0
	_steer_angle = 0.0
	steering_visual = 0.0
	wheel_spin = 0.0
	speed_mps = 0.0
	engine_rpm = idle_rpm
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	lateral_g = 0.0
	longitudinal_g = 0.0
	tyre_fl_temp = 25.0
	tyre_fr_temp = 25.0
	tyre_rl_temp = 25.0
	tyre_rr_temp = 25.0
