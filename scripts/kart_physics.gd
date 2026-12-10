extends CharacterBody3D
class_name ApexKartPhysics

## Prototype Senior Rotax-style single-speed kart model.
## Parameters are provisional; calibrate against measured kart telemetry before claiming simulation accuracy.

@export_group("Powertrain")
@export var max_forward_speed: float = 34.0
@export var acceleration: float = 8.2
@export var service_braking: float = 10.5
@export var rolling_drag: float = 0.24
@export var aero_drag: float = 0.008
@export var idle_rpm: float = 1800.0
@export var rpm_per_mps: float = 355.0

@export_group("Chassis")
@export var max_steer_angle: float = 0.52
@export var steering_response: float = 10.0
@export var wheelbase: float = 1.04
@export var max_lateral_g: float = 1.55
@export var lateral_grip: float = 21.0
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
var rear_wheel_spin := 0.0
var rear_lockup := 0.0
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
		rear_lockup = move_toward(rear_lockup, 0.0, 5.0 * delta)
		var drive_factor := 1.0 - 0.22 * clampf(absf(forward_speed) / max_forward_speed, 0.0, 1.0)
		forward_speed = move_toward(forward_speed, max_forward_speed, acceleration * drive_factor * throttle_input * delta)
	elif brake_input > 0.0:
		# Senior Rotax braking acts on the rear axle only. Exceeding the rear
		# tyre's available longitudinal grip produces a visible lock-up.
		var requested_brake := service_braking * brake_input
		var rear_brake_limit := 7.6
		rear_lockup = clampf((requested_brake - rear_brake_limit) / 3.0, 0.0, 1.0)
		var effective_brake := minf(requested_brake, rear_brake_limit + 0.8 * (1.0 - rear_lockup))
		forward_speed = move_toward(forward_speed, 0.0, effective_brake * delta)
	else:
		rear_lockup = move_toward(rear_lockup, 0.0, 5.0 * delta)
		var resistance := rolling_drag + aero_drag * forward_speed * forward_speed
		forward_speed = move_toward(forward_speed, 0.0, resistance * delta)

	# Steering ratio progressively reduces lock at speed, as on a direct-link kart
	# where a small steering input produces a large response at high velocity.
	var speed_ratio := clampf(absf(forward_speed) / 30.0, 0.0, 1.0)
	var steering_ratio := lerpf(1.0, 0.78, speed_ratio)
	var target_steer := steer_input * max_steer_angle * steering_ratio
	_steer_angle = move_toward(_steer_angle, target_steer, steering_response * delta)
	steering_visual = _steer_angle
	wheel_spin += (forward_speed / 0.28) * delta
	rear_wheel_spin += (forward_speed / 0.28) * (1.0 - rear_lockup) * delta

	# Approximate a friction circle: braking consumes grip that is no longer
	# available for cornering. This is still a simplified tyre model, not Pacejka.
	var longitudinal_accel_now := (forward_speed - previous_forward_speed) / maxf(delta, 0.0001)
	var longitudinal_g_now := absf(longitudinal_accel_now) / gravity
	var friction_share := clampf(longitudinal_g_now / maxf(max_lateral_g, 0.1), 0.0, 0.98)
	var available_lateral_g := max_lateral_g * sqrt(1.0 - friction_share * friction_share)
	var lateral_accel_limit := available_lateral_g * gravity

	# Progressive slip-angle response: lateral tyre force builds with slip and
	# is capped by the remaining grip envelope instead of snapping velocity away.
	var slip_angle := atan2(lateral_speed, maxf(absf(forward_speed), 1.0))
	var lateral_accel := clampf(-slip_angle * lateral_grip * maxf(absf(forward_speed), 1.0), -lateral_accel_limit, lateral_accel_limit)
	lateral_speed += lateral_accel * delta

	# Bicycle-model yaw is also bounded by the remaining combined grip.
	var yaw_rate := 0.0
	if absf(forward_speed) > 0.25:
		yaw_rate = forward_speed * tan(_steer_angle) / wheelbase
		var grip_limited_rate := lateral_accel_limit / maxf(absf(forward_speed), 0.25)
		yaw_rate = clampf(yaw_rate, -grip_limited_rate, grip_limited_rate)
		rotate_y(-yaw_rate * delta)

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
	rear_wheel_spin = 0.0
	rear_lockup = 0.0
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
