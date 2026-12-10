extends CharacterBody3D
class_name ApexKartPhysics

## Stable, controllable prototype vehicle model.
## Values are provisional and must be calibrated against real kart telemetry.

@export var max_forward_speed: float = 34.0
@export var acceleration: float = 5.2
@export var service_braking: float = 10.5
@export var rolling_drag: float = 0.18
@export var aero_drag: float = 0.006
@export var max_steer_angle: float = 0.48
@export var steering_response: float = 5.0
@export var lateral_grip: float = 8.5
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
var _vertical_speed := 0.0
var _last_speed := 0.0
var _steer_angle := 0.0

func _physics_process(delta: float) -> void:
	_read_controls()
	var local_velocity := global_basis.inverse() * velocity
	var forward_speed := -local_velocity.z
	var lateral_speed := local_velocity.x

	# A direct longitudinal speed integrator avoids the zero-force/stuck-body
	# failure of the previous RigidBody force implementation.
	if throttle_input > 0.0:
		forward_speed = move_toward(forward_speed, max_forward_speed, acceleration * throttle_input * delta)
	elif brake_input > 0.0:
		forward_speed = move_toward(forward_speed, 0.0, service_braking * brake_input * delta)
	else:
		var resistance := rolling_drag + aero_drag * forward_speed * forward_speed
		forward_speed = move_toward(forward_speed, 0.0, resistance * delta)

	_steer_angle = move_toward(_steer_angle, steer_input * max_steer_angle, steering_response * delta)
	var speed_factor := clampf(absf(forward_speed) / 5.0, 0.0, 1.0)
	# At very low speed the kart turns gently; at speed, yaw scales with velocity.
	if absf(forward_speed) > 0.15:
		rotate_y(-_steer_angle * (absf(forward_speed) / 3.2) * delta * (1.0 if forward_speed >= 0.0 else -1.0))
	lateral_speed = move_toward(lateral_speed, 0.0, lateral_grip * (0.25 + speed_factor) * delta)

	_vertical_speed -= gravity * delta
	velocity = global_basis * Vector3(lateral_speed, 0.0, -forward_speed)
	velocity.y = _vertical_speed
	move_and_slide()
	if is_on_floor() and _vertical_speed < 0.0:
		_vertical_speed = 0.0

	speed_mps = absf(forward_speed)
	longitudinal_g = (forward_speed - _last_speed) / maxf(delta, 0.0001) / 9.81
	lateral_g = absf(_steer_angle * forward_speed / 3.2) / 9.81
	_last_speed = forward_speed
	engine_rpm = clampf(1800.0 + speed_mps * 330.0, 1800.0, 14000.0)
	_update_tyre_temperatures(delta, speed_mps, _steer_angle)

func _read_controls() -> void:
	throttle_input = 1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0
	brake_input = 1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0
	var left := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	steer_input = float(right) - float(left)

func _update_tyre_temperatures(delta: float, speed: float, steering: float) -> void:
	var heat := absf(steering) * speed * 0.018
	var cooling := 0.018 + speed * 0.00035
	tyre_fl_temp = clampf(tyre_fl_temp + heat * delta - (tyre_fl_temp - 25.0) * cooling * delta, 20.0, 125.0)
	tyre_fr_temp = clampf(tyre_fr_temp + heat * delta - (tyre_fr_temp - 25.0) * cooling * delta, 20.0, 125.0)
	tyre_rl_temp = clampf(tyre_rl_temp + heat * 0.8 * delta - (tyre_rl_temp - 25.0) * cooling * delta, 20.0, 125.0)
	tyre_rr_temp = clampf(tyre_rr_temp + heat * 0.8 * delta - (tyre_rr_temp - 25.0) * cooling * delta, 20.0, 125.0)

func reset_vehicle(new_transform: Transform3D) -> void:
	global_transform = new_transform
	velocity = Vector3.ZERO
	_vertical_speed = 0.0
	_last_speed = 0.0
	_steer_angle = 0.0
	speed_mps = 0.0
	engine_rpm = 1800.0
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	lateral_g = 0.0
	longitudinal_g = 0.0
	tyre_fl_temp = 25.0
	tyre_fr_temp = 25.0
	tyre_rl_temp = 25.0
	tyre_rr_temp = 25.0
