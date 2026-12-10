extends RigidBody3D
class_name ApexKartPhysics

## Playable prototype physics. Tune against measured kart telemetry before claiming accuracy.

@export_group("Vehicle")
@export var vehicle_mass_kg: float = 165.0
@export var wheelbase_m: float = 1.04
@export var cg_height_m: float = 0.24

@export_group("Tyres")
@export var front_cornering_stiffness: float = 2200.0
@export var rear_cornering_stiffness: float = 2500.0
@export var friction_coefficient: float = 1.35
@export var front_static_load_fraction: float = 0.42
@export var max_lateral_force_per_axle_n: float = 2700.0

@export_group("Drive")
@export var max_drive_force_n: float = 760.0
@export var max_brake_force_n: float = 1500.0
@export var max_speed_mps: float = 36.0

@export_group("Steering and resistance")
@export var max_steering_angle_rad: float = 0.38
@export var steering_speed_reduction: float = 0.018
@export var rolling_resistance_n: float = 15.0
@export var aero_drag_coefficient: float = 0.72
@export var air_density: float = 1.225

var throttle_input: float = 0.0
var brake_input: float = 0.0
var steer_input: float = 0.0
var handbrake_input: float = 0.0
var speed_mps: float = 0.0
var engine_rpm: float = 1800.0
var lateral_g: float = 0.0
var longitudinal_g: float = 0.0
var tyre_fl_temp: float = 25.0
var tyre_fr_temp: float = 25.0
var tyre_rl_temp: float = 25.0
var tyre_rr_temp: float = 25.0
var _last_forward_speed: float = 0.0

func _ready() -> void:
	mass = vehicle_mass_kg
	can_sleep = false
	continuous_cd = true
	linear_damp = 0.02
	angular_damp = 1.1
	gravity_scale = 1.0

func _physics_process(_delta: float) -> void:
	# Read both mapped actions and physical keys so keyboard input still works
	# if the project input map has not refreshed after importing the project.
	var throttle_key := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake_key := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var left_key := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right_key := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	throttle_input = 1.0 if throttle_key else Input.get_action_strength("throttle")
	brake_input = 1.0 if brake_key else Input.get_action_strength("brake")
	var left_amount := 1.0 if left_key else Input.get_action_strength("steer_left")
	var right_amount := 1.0 if right_key else Input.get_action_strength("steer_right")
	steer_input = right_amount - left_amount
	handbrake_input = 1.0 if Input.is_key_pressed(KEY_SPACE) else Input.get_action_strength("handbrake")

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt: float = state.step
	var basis: Basis = state.transform.basis
	var local_velocity: Vector3 = basis.inverse() * state.linear_velocity
	var forward_speed: float = -local_velocity.z
	var lateral_speed: float = local_velocity.x
	speed_mps = state.linear_velocity.length()

	# Positive steer_input means right. Negative steering angle turns the
	# kart's -Z forward axis toward +X for a right-hand corner.
	var steer_angle: float = -steer_input * max_steering_angle_rad / (1.0 + speed_mps * steering_speed_reduction)
	var front_lateral_velocity: float = lateral_speed + state.angular_velocity.y * wheelbase_m * 0.5
	var rear_lateral_velocity: float = lateral_speed - state.angular_velocity.y * wheelbase_m * 0.5
	var front_slip: float = atan2(front_lateral_velocity, maxf(absf(forward_speed), 1.5)) - steer_angle
	var rear_slip: float = atan2(rear_lateral_velocity, maxf(absf(forward_speed), 1.5))

	var front_load: float = mass * 9.81 * front_static_load_fraction
	var rear_load: float = mass * 9.81 * (1.0 - front_static_load_fraction)
	var transfer: float = mass * longitudinal_g * cg_height_m / maxf(wheelbase_m, 0.1)
	transfer = clampf(transfer, -front_load * 0.55, rear_load * 0.55)
	front_load = maxf(front_load - transfer, 100.0)
	rear_load = maxf(rear_load + transfer, 100.0)

	var front_limit: float = minf(max_lateral_force_per_axle_n, front_load * friction_coefficient)
	var rear_limit: float = minf(max_lateral_force_per_axle_n, rear_load * friction_coefficient)
	var front_force: float = clampf(-front_cornering_stiffness * front_slip, -front_limit, front_limit)
	var rear_force: float = clampf(-rear_cornering_stiffness * rear_slip, -rear_limit, rear_limit)
	if handbrake_input > 0.1:
		rear_force *= 1.0 - 0.45 * handbrake_input

	var drive_force: float = throttle_input * max_drive_force_n
	if absf(forward_speed) >= max_speed_mps:
		drive_force = 0.0
	var brake_force: float = brake_input * max_brake_force_n * signf(forward_speed)
	var drag_force: float = 0.5 * air_density * aero_drag_coefficient * forward_speed * absf(forward_speed)
	var rolling_force: float = rolling_resistance_n * signf(forward_speed) if absf(forward_speed) > 0.1 else 0.0
	var longitudinal_force: float = drive_force - brake_force - drag_force - rolling_force

	# Apply propulsion through the rear axle, with lateral tyre forces at each axle.
	state.apply_central_force(basis * Vector3(0.0, 0.0, -longitudinal_force))
	state.apply_force(basis * Vector3(front_force, 0.0, 0.0), basis * Vector3(0.0, 0.0, -wheelbase_m * 0.5))
	state.apply_force(basis * Vector3(rear_force, 0.0, 0.0), basis * Vector3(0.0, 0.0, wheelbase_m * 0.5))

	longitudinal_g = (forward_speed - _last_forward_speed) / maxf(dt, 0.0001) / 9.81
	lateral_g = (front_force + rear_force) / maxf(mass, 1.0) / 9.81
	_last_forward_speed = forward_speed
	engine_rpm = clampf(1800.0 + absf(forward_speed) * 330.0, 1800.0, 14000.0)

	# Approximate tread temperature model for the HUD only; not a tyre simulation.
	var slip_heat_front: float = absf(front_slip) * absf(forward_speed) * 0.10
	var slip_heat_rear: float = absf(rear_slip) * absf(forward_speed) * 0.10
	var cooling: float = (0.012 + absf(forward_speed) * 0.0007)
	tyre_fl_temp = clampf(tyre_fl_temp + slip_heat_front * dt - (tyre_fl_temp - 25.0) * cooling * dt, 20.0, 125.0)
	tyre_fr_temp = clampf(tyre_fr_temp + slip_heat_front * dt - (tyre_fr_temp - 25.0) * cooling * dt, 20.0, 125.0)
	tyre_rl_temp = clampf(tyre_rl_temp + slip_heat_rear * dt - (tyre_rl_temp - 25.0) * cooling * dt, 20.0, 125.0)
	tyre_rr_temp = clampf(tyre_rr_temp + slip_heat_rear * dt - (tyre_rr_temp - 25.0) * cooling * dt, 20.0, 125.0)

func reset_vehicle(new_transform: Transform3D) -> void:
	global_transform = new_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	handbrake_input = 0.0
	speed_mps = 0.0
	engine_rpm = 1800.0
	lateral_g = 0.0
	longitudinal_g = 0.0
	tyre_fl_temp = 25.0
	tyre_fr_temp = 25.0
	tyre_rl_temp = 25.0
	tyre_rr_temp = 25.0
	_last_forward_speed = 0.0
