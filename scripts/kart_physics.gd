extends RigidBody3D
class_name ApexKartPhysics

## Early Senior Rotax-style prototype. Parameters are estimates, not validated data.

@export_group("Vehicle")
@export var vehicle_mass_kg: float = 165.0
@export var wheelbase_m: float = 1.04
@export var cg_height_m: float = 0.24

@export_group("Tyres")
@export var front_cornering_stiffness: float = 1850.0
@export var rear_cornering_stiffness: float = 2250.0
@export var friction_coefficient: float = 1.25
@export var front_static_load_fraction: float = 0.42
@export var max_lateral_force_per_axle_n: float = 2600.0

@export_group("Drivetrain")
@export var max_drive_force_n: float = 520.0
@export var max_brake_force_n: float = 1900.0
@export var max_speed_mps: float = 38.0

@export_group("Steering and resistance")
@export var max_steering_angle_rad: float = 0.34
@export var steering_speed_reduction: float = 0.012
@export var rolling_resistance_n: float = 18.0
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
var _last_forward_speed: float = 0.0

func _ready() -> void:
	mass = vehicle_mass_kg
	can_sleep = false
	continuous_cd = true
	linear_damp = 0.0
	angular_damp = 0.12

func _physics_process(_delta: float) -> void:
	throttle_input = Input.get_action_strength("throttle")
	brake_input = Input.get_action_strength("brake")
	steer_input = Input.get_axis("steer_right", "steer_left")
	handbrake_input = Input.get_action_strength("handbrake")

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var delta_time: float = state.step
	var body_basis: Basis = state.transform.basis
	var local_velocity: Vector3 = body_basis.inverse() * state.linear_velocity
	var forward_speed: float = -local_velocity.z
	var lateral_speed: float = local_velocity.x
	speed_mps = state.linear_velocity.length()

	var steering_angle: float = steer_input * max_steering_angle_rad / (1.0 + speed_mps * steering_speed_reduction)
	var front_lateral_velocity: float = lateral_speed + state.angular_velocity.y * wheelbase_m * 0.5
	var rear_lateral_velocity: float = lateral_speed - state.angular_velocity.y * wheelbase_m * 0.5
	var front_slip_angle: float = atan2(front_lateral_velocity, max(absf(forward_speed), 1.5)) - steering_angle
	var rear_slip_angle: float = atan2(rear_lateral_velocity, max(absf(forward_speed), 1.5))

	var front_load: float = mass * 9.81 * front_static_load_fraction
	var rear_load: float = mass * 9.81 * (1.0 - front_static_load_fraction)
	var load_transfer: float = mass * longitudinal_g * cg_height_m / maxf(wheelbase_m, 0.1)
	load_transfer = clampf(load_transfer, -front_load * 0.6, rear_load * 0.6)
	front_load = maxf(front_load - load_transfer, 100.0)
	rear_load = maxf(rear_load + load_transfer, 100.0)

	var front_limit: float = minf(max_lateral_force_per_axle_n, front_load * friction_coefficient)
	var rear_limit: float = minf(max_lateral_force_per_axle_n, rear_load * friction_coefficient)
	var front_force: float = clampf(-front_cornering_stiffness * front_slip_angle, -front_limit, front_limit)
	var rear_force: float = clampf(-rear_cornering_stiffness * rear_slip_angle, -rear_limit, rear_limit)
	if handbrake_input > 0.1:
		rear_force *= 1.0 - 0.35 * handbrake_input

	var drive_force: float = throttle_input * max_drive_force_n
	if absf(forward_speed) > max_speed_mps:
		drive_force = 0.0
	var brake_force: float = brake_input * max_brake_force_n * signf(forward_speed)
	var drag_force: float = 0.5 * air_density * aero_drag_coefficient * forward_speed * absf(forward_speed)
	var rolling_force: float = rolling_resistance_n * signf(forward_speed) if absf(forward_speed) > 0.1 else 0.0
	var longitudinal_force: float = drive_force - brake_force - drag_force - rolling_force

	# Axle forces are applied at their offsets; do not add a second yaw torque.
	var front_force_local := Vector3(front_force, 0.0, -longitudinal_force * 0.5)
	var rear_force_local := Vector3(rear_force, 0.0, -longitudinal_force * 0.5)
	state.apply_force(body_basis * front_force_local, body_basis * Vector3(0.0, 0.0, -wheelbase_m * 0.5))
	state.apply_force(body_basis * rear_force_local, body_basis * Vector3(0.0, 0.0, wheelbase_m * 0.5))

	longitudinal_g = (forward_speed - _last_forward_speed) / maxf(delta_time, 0.0001) / 9.81
	lateral_g = (front_force + rear_force) / maxf(mass, 1.0) / 9.81
	_last_forward_speed = forward_speed
	engine_rpm = clampf(1800.0 + absf(forward_speed) * 310.0, 1800.0, 14000.0)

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
	_last_forward_speed = 0.0
