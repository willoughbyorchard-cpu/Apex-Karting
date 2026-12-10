extends RigidBody3D
class_name ApexKartPhysics

## First-pass Senior Rotax-style kart model.
## All values are provisional. Calibrate against measured data before release.

@export_group("Vehicle")
@export var vehicle_mass_kg: float = 165.0 # kart + driver
@export var wheelbase_m: float = 1.04
@export var front_track_m: float = 1.18
@export var rear_track_m: float = 1.16
@export var cg_height_m: float = 0.24
@export var yaw_inertia_kg_m2: float = 28.0

@export_group("Tyres - simplified brush approximation")
@export var front_cornering_stiffness: float = 1850.0
@export var rear_cornering_stiffness: float = 2250.0
@export var friction_coefficient: float = 1.25
@export var front_static_load_fraction: float = 0.42
@export var max_lateral_force_per_axle_n: float = 2600.0

@export_group("Senior Rotax-style drivetrain")
@export var peak_power_w: float = 21500.0
@export var peak_power_rpm: float = 11800.0
@export var max_drive_force_n: float = 520.0
@export var max_brake_force_n: float = 1900.0
@export var max_speed_mps: float = 38.0

@export_group("Steering and resistance")
@export var max_steering_angle_rad: float = 0.34
@export var steering_speed_reduction: float = 0.012
@export var rolling_resistance_n: float = 18.0
@export var aero_drag_coefficient: float = 0.72
@export var air_density: float = 1.225

var throttle_input := 0.0
var brake_input := 0.0
var steer_input := 0.0
var handbrake_input := 0.0
var speed_mps := 0.0
var engine_rpm := 1800.0
var lateral_g := 0.0
var longitudinal_g := 0.0
var _last_forward_speed := 0.0

func _ready() -> void:
	mass = vehicle_mass_kg
	can_sleep = false
	continuous_cd = true
	linear_damp = 0.0
	angular_damp = 0.12
	_last_forward_speed = 0.0

func _physics_process(_delta: float) -> void:
	throttle_input = Input.get_action_strength("throttle")
	brake_input = Input.get_action_strength("brake")
	steer_input = Input.get_axis("steer_right", "steer_left")
	handbrake_input = Input.get_action_strength("handbrake")

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var basis := state.transform.basis
	var local_velocity := basis.inverse() * state.linear_velocity
	var forward_speed := -local_velocity.z
	var lateral_speed := local_velocity.x
	speed_mps = state.linear_velocity.length()

	var steer_angle := steer_input * max_steering_angle_rad / (1.0 + speed_mps * steering_speed_reduction)
	var front_vx := lateral_speed + state.angular_velocity.y * wheelbase_m * 0.5
	var rear_vx := lateral_speed - state.angular_velocity.y * wheelbase_m * 0.5
	var safe_front_speed := max(abs(forward_speed), 1.5)
	var safe_rear_speed := max(abs(forward_speed), 1.5)
	var front_slip := atan2(front_vx, safe_front_speed) - steer_angle
	var rear_slip := atan2(rear_vx, safe_rear_speed)

	var front_load := mass * 9.81 * front_static_load_fraction
	var rear_load := mass * 9.81 * (1.0 - front_static_load_fraction)
	var transfer := clamp(mass * longitudinal_g * cg_height_m / max(wheelbase_m, 0.1), -front_load * 0.6, rear_load * 0.6)
	front_load = max(front_load - transfer, 100.0)
	rear_load = max(rear_load + transfer, 100.0)

	var front_force := clamp(-front_cornering_stiffness * front_slip, -min(max_lateral_force_per_axle_n, front_load * friction_coefficient), min(max_lateral_force_per_axle_n, front_load * friction_coefficient))
	var rear_force := clamp(-rear_cornering_stiffness * rear_slip, -min(max_lateral_force_per_axle_n, rear_load * friction_coefficient), min(max_lateral_force_per_axle_n, rear_load * friction_coefficient))
	if handbrake_input > 0.1:
		rear_force *= 1.0 - 0.35 * handbrake_input

	var drive_force := throttle_input * max_drive_force_n
	if abs(forward_speed) > max_speed_mps:
		drive_force = 0.0
	var brake_force := brake_input * max_brake_force_n * sign(forward_speed)
	var drag_force := 0.5 * air_density * aero_drag_coefficient * forward_speed * abs(forward_speed)
	var rolling_force := rolling_resistance_n * sign(forward_speed) if abs(forward_speed) > 0.1 else 0.0
	var longitudinal_force := drive_force - brake_force - drag_force - rolling_force

	var front_local := Vector3(front_force, 0.0, -longitudinal_force * 0.5)
	var rear_local := Vector3(rear_force, 0.0, -longitudinal_force * 0.5)
	state.apply_force(basis * front_local, basis * Vector3(0.0, 0.0, -wheelbase_m * 0.5))
	state.apply_force(basis * rear_local, basis * Vector3(0.0, 0.0, wheelbase_m * 0.5))

	var yaw_moment := (front_force - rear_force) * wheelbase_m * 0.5
	state.apply_torque(Vector3(0.0, yaw_moment, 0.0))

	longitudinal_g = (forward_speed - _last_forward_speed) / max(dt, 0.0001) / 9.81
	lateral_g = (front_force + rear_force) / max(mass, 1.0) / 9.81
	_last_forward_speed = forward_speed
	engine_rpm = clamp(1800.0 + abs(forward_speed) * 310.0, 1800.0, 14000.0)

func reset_vehicle(at_transform: Transform3D) -> void:
	global_transform = at_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	handbrake_input = 0.0
