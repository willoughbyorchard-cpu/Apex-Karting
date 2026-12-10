extends Node3D

const KartPhysics = preload("res://scripts/kart_physics.gd")

var kart: ApexKartPhysics
var camera: Camera3D
var hud: Label

func _ready() -> void:
	_setup_input()
	_create_environment()
	_create_kart()
	_create_camera()
	_create_hud()

func _process(delta: float) -> void:
	if is_instance_valid(kart):
		_update_camera(delta)
		_update_hud()
	if Input.is_action_just_pressed("reset_kart") and is_instance_valid(kart):
		kart.reset_vehicle(Transform3D(Basis.IDENTITY, Vector3(26.0, 0.65, 0.0)))

func _setup_input() -> void:
	_add_key_action("throttle", KEY_W)
	_add_key_action("throttle", KEY_UP)
	_add_key_action("brake", KEY_S)
	_add_key_action("brake", KEY_DOWN)
	_add_key_action("steer_left", KEY_A)
	_add_key_action("steer_left", KEY_LEFT)
	_add_key_action("steer_right", KEY_D)
	_add_key_action("steer_right", KEY_RIGHT)
	_add_key_action("handbrake", KEY_SPACE)
	_add_key_action("reset_kart", KEY_R)

func _add_key_action(action_name: String, key_code: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var key_event := InputEventKey.new()
	key_event.physical_keycode = key_code
	InputMap.action_add_event(action_name, key_event)

func _create_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.055, 0.075, 0.09)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.76, 0.82)
	environment.ambient_light_energy = 0.7
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sun.light_energy = 1.25
	add_child(sun)

	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(260.0, 260.0)
	ground.mesh = ground_mesh
	ground.position.y = -0.12
	ground.material_override = _make_material(Color(0.13, 0.25, 0.16))
	add_child(ground)

	var ground_body := StaticBody3D.new()
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(260.0, 0.2, 260.0)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.12
	ground_body.add_child(ground_collision)
	add_child(ground_body)

	_create_oval_track()

func _create_oval_track() -> void:
	var track := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var segments := 96
	var outer_radius := Vector2(31.0, 19.0)
	var inner_radius := Vector2(22.0, 10.0)

	for i in range(segments):
		var angle := TAU * float(i) / float(segments)
		var cosine := cos(angle)
		var sine := sin(angle)
		vertices.append(Vector3(cosine * outer_radius.x, 0.015, sine * outer_radius.y))
		vertices.append(Vector3(cosine * inner_radius.x, 0.015, sine * inner_radius.y))

	for i in range(segments):
		var a := i * 2
		var b := a + 1
		var c := ((i + 1) % segments) * 2
		var d := c + 1
		indices.append_array(PackedInt32Array([a, c, b, b, c, d]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	track.mesh = mesh
	track.material_override = _make_material(Color(0.105, 0.11, 0.12))
	add_child(track)

	for i in range(48):
		var angle := TAU * float(i) / 48.0
		var kerb := MeshInstance3D.new()
		var kerb_mesh := BoxMesh.new()
		kerb_mesh.size = Vector3(2.0, 0.12, 0.75)
		kerb.mesh = kerb_mesh
		kerb.position = Vector3(cos(angle) * 32.0, 0.08, sin(angle) * 20.0)
		kerb.rotation.y = -angle
		kerb.material_override = _make_material(Color(0.85, 0.18, 0.13) if i % 2 == 0 else Color(0.92, 0.92, 0.88))
		add_child(kerb)

func _create_kart() -> void:
	kart = KartPhysics.new() as ApexKartPhysics
	kart.position = Vector3(26.0, 0.65, 0.0)

	var collision := CollisionShape3D.new()
	var collision_box := BoxShape3D.new()
	collision_box.size = Vector3(0.9, 0.32, 1.55)
	collision.shape = collision_box
	collision.position.y = 0.05
	kart.add_child(collision)

	var chassis := MeshInstance3D.new()
	var chassis_mesh := BoxMesh.new()
	chassis_mesh.size = Vector3(0.9, 0.22, 1.5)
	chassis.mesh = chassis_mesh
	chassis.position.y = 0.05
	chassis.material_override = _make_material(Color(0.78, 0.12, 0.07))
	kart.add_child(chassis)

	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.72, 0.12, 0.42)
	nose.mesh = nose_mesh
	nose.position = Vector3(0.0, 0.12, -0.92)
	nose.material_override = _make_material(Color(0.9, 0.9, 0.88))
	kart.add_child(nose)

	for x_position in [-0.56, 0.56]:
		for z_position in [-0.52, 0.52]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.19
			wheel_mesh.bottom_radius = 0.19
			wheel_mesh.height = 0.14
			wheel.mesh = wheel_mesh
			wheel.rotation.z = PI / 2.0
			wheel.position = Vector3(x_position, -0.08, z_position)
			wheel.material_override = _make_material(Color(0.035, 0.035, 0.04))
			kart.add_child(wheel)

	add_child(kart)

func _create_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 78.0
	add_child(camera)
	camera.global_position = Vector3(26.0, 5.0, 7.0)

func _update_camera(delta: float) -> void:
	var target := kart.global_position + kart.global_basis * Vector3(0.0, 3.2, 7.0)
	var smoothing := 1.0 - exp(-4.5 * delta)
	camera.global_position = camera.global_position.lerp(target, smoothing)
	camera.look_at(kart.global_position + Vector3(0.0, 0.5, 0.0), Vector3.UP)

func _create_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = Label.new()
	hud.position = Vector2(24.0, 22.0)
	hud.add_theme_font_size_override("font_size", 22)
	hud.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	canvas.add_child(hud)

func _update_hud() -> void:
	var speed_kph := kart.speed_mps * 3.6
	hud.text = "APEX KARTING | SENIOR ROTAX PROTOTYPE\nSPEED %05.1f km/h\nENGINE %05.0f rpm\nLATERAL %+.2f g\n\nWASD / ARROWS DRIVE    SPACE REAR LOCK    R RESET" % [speed_kph, kart.engine_rpm, kart.lateral_g]

func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	return material
