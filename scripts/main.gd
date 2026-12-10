extends Node3D

const KartPhysics = preload("res://scripts/kart_physics.gd")

var kart: ApexKartPhysics
var camera: Camera3D
var speed_label: Label
var rpm_label: Label
var gear_label: Label
var lap_label: Label
var tire_labels: Array[Label] = []
var tire_bars: Array[ProgressBar] = []
var track_points: Array[Vector3] = []
var track_width: float = 9.0
var race_time: float = 0.0

func _ready() -> void:
	_setup_input()
	_create_environment()
	_create_track()
	_create_kart()
	_create_camera()
	_create_hud()

func _process(delta: float) -> void:
	if is_instance_valid(kart):
		race_time += delta
		_update_camera(delta)
		_update_hud()
	if Input.is_action_just_pressed("reset_kart") and is_instance_valid(kart):
		kart.reset_vehicle(_starting_transform())

func _setup_input() -> void:
	for action in ["throttle", "brake", "steer_left", "steer_right", "handbrake", "reset_kart"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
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
	var event := InputEventKey.new()
	event.keycode = key_code
	event.physical_keycode = key_code
	if not InputMap.action_has_event(action_name, event):
		InputMap.action_add_event(action_name, event)

func _create_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.20, 0.38, 0.62)
	sky_material.sky_horizon_color = Color(0.72, 0.80, 0.88)
	sky_material.ground_bottom_color = Color(0.12, 0.16, 0.12)
	sky_material.ground_horizon_color = Color(0.48, 0.55, 0.43)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260.0, 260.0)
	ground.mesh = plane
	ground.position.y = -0.16
	ground.material_override = _material(Color(0.19, 0.32, 0.16), 1.0)
	add_child(ground)

	var ground_body := StaticBody3D.new()
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(260.0, 0.3, 260.0)
	shape_node.shape = shape
	shape_node.position.y = -0.16
	ground_body.add_child(shape_node)
	add_child(ground_body)

func _create_track() -> void:
	# A fictional club circuit inspired by the flowing, technical character of Whilton Mill.
	# It is not surveyed Whilton Mill geometry.
	var raw_points: Array[Vector3] = [
		Vector3(-31, 0, 22), Vector3(-13, 0, 22), Vector3(1, 0, 21),
		Vector3(13, 0, 17), Vector3(22, 0, 8), Vector3(23, 0, -2),
		Vector3(17, 0, -11), Vector3(5, 0, -14), Vector3(-5, 0, -11),
		Vector3(-10, 0, -3), Vector3(-18, 0, -2), Vector3(-25, 0, -8),
		Vector3(-31, 0, -4), Vector3(-34, 0, 7), Vector3(-31, 0, 22)
	]
	track_points = _smooth_loop(raw_points, 5)
	var road_vertices := PackedVector3Array()
	var road_indices := PackedInt32Array()
	var edge_left := PackedVector3Array()
	var edge_right := PackedVector3Array()

	for i in range(track_points.size()):
		var point := track_points[i]
		var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var left := point + side * track_width * 0.5
		var right := point - side * track_width * 0.5
		left.y = 0.015
		right.y = 0.015
		edge_left.append(left)
		edge_right.append(right)
		road_vertices.append(left)
		road_vertices.append(right)

	for i in range(track_points.size()):
		var a := i * 2
		var b := a + 1
		var c := ((i + 1) % track_points.size()) * 2
		var d := c + 1
		road_indices.append_array(PackedInt32Array([a, b, c, b, d, c]))

	var road_mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = road_vertices
	arrays[Mesh.ARRAY_INDEX] = road_indices
	road_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var road := MeshInstance3D.new()
	road.mesh = road_mesh
	road.material_override = _material(Color(0.075, 0.082, 0.09), 0.94)
	add_child(road)

	var line_left := _make_line(edge_left, 0.09, Color(0.92, 0.92, 0.86))
	var line_right := _make_line(edge_right, 0.09, Color(0.92, 0.92, 0.86))
	add_child(line_left)
	add_child(line_right)

	for i in range(0, track_points.size(), 3):
		_add_kerb(edge_left[i], track_points[i], Color(0.86, 0.13, 0.10))
		_add_kerb(edge_right[i], track_points[i], Color(0.86, 0.13, 0.10))

	_add_track_markings()
	_add_paddock_buildings()
	_add_trees()

func _smooth_loop(points: Array[Vector3], subdivisions: int) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var count := points.size()
	for i in range(count):
		var p0 := points[(i - 1 + count) % count]
		var p1 := points[i]
		var p2 := points[(i + 1) % count]
		var p3 := points[(i + 2) % count]
		for step in range(subdivisions):
			var t := float(step) / float(subdivisions)
			var t2 := t * t
			var t3 := t2 * t
			var point := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			result.append(point)
	return result

func _make_line(points: PackedVector3Array, width: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var line := ImmediateMesh.new()
	line.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point in points:
		line.surface_add_vertex(point + Vector3.UP * 0.025)
	line.surface_end()
	mesh_instance.mesh = line
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = false
	mesh_instance.material_override = mat
	return mesh_instance

func _add_kerb(edge_point: Vector3, centre: Vector3, color: Color) -> void:
	var kerb := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.7, 0.12, 0.65)
	kerb.mesh = box
	kerb.position = edge_point + Vector3.UP * 0.07
	var direction := Vector2(centre.x - edge_point.x, centre.z - edge_point.z)
	kerb.rotation.y = atan2(direction.x, direction.y)
	kerb.material_override = _material(color, 0.8)
	add_child(kerb)

func _add_track_markings() -> void:
	var start := MeshInstance3D.new()
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.22, 0.025, track_width - 0.8)
	start.mesh = stripe
	start.position = Vector3(-25.0, 0.045, 22.0)
	start.material_override = _material(Color(0.95, 0.95, 0.9), 0.8)
	add_child(start)

func _add_paddock_buildings() -> void:
	_add_building(Vector3(-25, 0, 34), Vector3(18, 4.5, 7), Color(0.22, 0.25, 0.29))
	_add_building(Vector3(4, 0, 34), Vector3(12, 3.5, 6), Color(0.72, 0.73, 0.70))
	_add_building(Vector3(28, 0, 25), Vector3(10, 3, 8), Color(0.18, 0.22, 0.27))

func _add_building(position: Vector3, dimensions: Vector3, color: Color) -> void:
	var building := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	building.mesh = mesh
	building.position = position + Vector3.UP * dimensions.y * 0.5
	building.material_override = _material(color, 0.9)
	add_child(building)

func _add_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 82741
	for i in range(95):
		var x := rng.randf_range(-62.0, 62.0)
		var z := rng.randf_range(-48.0, 52.0)
		var candidate := Vector3(x, 0.0, z)
		if _distance_to_track(candidate) < 11.0:
			continue
		_add_tree(candidate, rng.randf_range(0.75, 1.35))

func _distance_to_track(point: Vector3) -> float:
	var best := 9999.0
	for track_point in track_points:
		best = minf(best, Vector2(point.x - track_point.x, point.z - track_point.z).length())
	return best

func _add_tree(position: Vector3, scale_factor: float) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16 * scale_factor
	trunk_mesh.bottom_radius = 0.24 * scale_factor
	trunk_mesh.height = 2.0 * scale_factor
	trunk.mesh = trunk_mesh
	trunk.position = position + Vector3.UP * scale_factor
	trunk.material_override = _material(Color(0.25, 0.15, 0.08))
	add_child(trunk)

	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.25 * scale_factor
	crown_mesh.height = 2.5 * scale_factor
	crown.mesh = crown_mesh
	crown.position = position + Vector3.UP * 2.4 * scale_factor
	crown.material_override = _material(Color(0.12, 0.28 + randf() * 0.08, 0.12))
	add_child(crown)

func _starting_transform() -> Transform3D:
	var direction := (track_points[1] - track_points[0]).normalized()
	var yaw := atan2(-direction.x, -direction.z)
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(-27.0, 0.68, 22.0))

func _create_kart() -> void:
	kart = KartPhysics.new() as ApexKartPhysics
	kart.mass = 165.0
	kart.position = Vector3(-27.0, 0.68, 22.0)
	kart.rotation.y = 0.0
	kart.continuous_cd = true
	kart.linear_damp = 0.02
	kart.angular_damp = 1.1

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.05, 0.42, 1.85)
	collision.shape = shape
	collision.position.y = 0.16
	kart.add_child(collision)

	_add_kart_meshes()
	add_child(kart)

func _add_kart_meshes() -> void:
	_add_box(kart, Vector3(0, 0.02, 0.05), Vector3(0.72, 0.12, 1.42), Color(0.78, 0.035, 0.025))
	_add_box(kart, Vector3(0, 0.10, -0.80), Vector3(0.72, 0.10, 0.42), Color(0.92, 0.92, 0.88))
	_add_box(kart, Vector3(0, 0.08, 0.93), Vector3(0.9, 0.11, 0.22), Color(0.78, 0.035, 0.025))

	# Main chassis rails and cross-members.
	for side in [-1.0, 1.0]:
		_add_cylinder(kart, Vector3(side * 0.37, -0.03, 0.0), Vector3(0.07, 0.07, 1.72), Color(0.72, 0.74, 0.76))
		_add_cylinder(kart, Vector3(side * 0.51, 0.02, -0.57), Vector3(0.08, 0.08, 0.12), Color(0.76, 0.78, 0.8))
		_add_tire(kart, side * 0.59, -0.62, true)
		_add_tire(kart, side * 0.59, 0.67, false)

	# Seat, driver torso, arms, gloves and helmet.
	_add_box(kart, Vector3(0, 0.36, 0.31), Vector3(0.48, 0.12, 0.56), Color(0.045, 0.055, 0.065))
	_add_box(kart, Vector3(0, 0.58, 0.52), Vector3(0.46, 0.58, 0.14), Color(0.055, 0.065, 0.075))
	_add_sphere(kart, Vector3(0, 0.82, 0.02), Vector3(0.32, 0.42, 0.25), Color(0.92, 0.12, 0.055))
	_add_sphere(kart, Vector3(0, 1.13, -0.04), Vector3(0.22, 0.23, 0.22), Color(0.94, 0.70, 0.48))
	_add_sphere(kart, Vector3(0, 1.39, -0.08), Vector3(0.27, 0.28, 0.27), Color(0.94, 0.12, 0.025))
	_add_box(kart, Vector3(0, 1.36, -0.31), Vector3(0.36, 0.12, 0.06), Color(0.07, 0.12, 0.16))
	for side in [-1.0, 1.0]:
		_add_cylinder(kart, Vector3(side * 0.24, 0.78, -0.12), Vector3(0.10, 0.10, 0.53), Color(0.92, 0.12, 0.055))
		_add_sphere(kart, Vector3(side * 0.25, 0.65, -0.39), Vector3(0.09, 0.09, 0.09), Color(0.08, 0.08, 0.09))

	# Steering column and wheel.
	_add_cylinder(kart, Vector3(0, 0.62, -0.48), Vector3(0.045, 0.045, 0.42), Color(0.16, 0.17, 0.18))
	_add_torus(kart, Vector3(0, 0.73, -0.68), 0.22, 0.035, Color(0.08, 0.08, 0.09))

	# Rear-mounted direct-drive engine, exhaust and chain guard.
	_add_box(kart, Vector3(0.42, 0.30, 0.63), Vector3(0.38, 0.38, 0.48), Color(0.55, 0.57, 0.59))
	_add_cylinder(kart, Vector3(0.42, 0.30, 0.40), Vector3(0.28, 0.28, 0.16), Color(0.28, 0.30, 0.32))
	_add_cylinder(kart, Vector3(0.62, 0.18, 0.70), Vector3(0.10, 0.10, 0.58), Color(0.62, 0.64, 0.66))
	_add_cylinder(kart, Vector3(0.20, 0.16, 0.69), Vector3(0.05, 0.05, 0.58), Color(0.78, 0.66, 0.20))
	_add_box(kart, Vector3(0.42, 0.53, 0.64), Vector3(0.18, 0.08, 0.20), Color(0.08, 0.09, 0.10))

func _add_tire(parent: Node3D, x: float, z: float, front: bool) -> void:
	var tire := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.235 if front else 0.255
	mesh.bottom_radius = mesh.top_radius
	mesh.height = 0.17 if front else 0.22
	tire.mesh = mesh
	tire.rotation.z = PI / 2.0
	tire.position = Vector3(x, -0.12, z)
	tire.material_override = _material(Color(0.035, 0.038, 0.04), 0.98)
	parent.add_child(tire)
	var hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.075
	hub_mesh.bottom_radius = 0.075
	hub_mesh.height = 0.185
	hub.mesh = hub_mesh
	hub.rotation.z = PI / 2.0
	hub.position = tire.position
	hub.material_override = _material(Color(0.48, 0.50, 0.52), 0.55)
	parent.add_child(hub)

func _add_box(parent: Node3D, position: Vector3, dimensions: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	node.mesh = mesh
	node.position = position
	node.material_override = _material(color, 0.68)
	parent.add_child(node)

func _add_sphere(parent: Node3D, position: Vector3, dimensions: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	node.mesh = mesh
	node.scale = dimensions
	node.position = position
	node.material_override = _material(color, 0.65)
	parent.add_child(node)

func _add_cylinder(parent: Node3D, position: Vector3, dimensions: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	node.mesh = mesh
	node.scale = dimensions
	node.position = position
	node.material_override = _material(color, 0.55)
	parent.add_child(node)

func _add_torus(parent: Node3D, position: Vector3, radius: float, thickness: float, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	node.mesh = mesh
	node.position = position
	node.rotation.x = PI / 2.0
	node.material_override = _material(color, 0.6)
	parent.add_child(node)

func _create_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 76.0
	camera.position = Vector3(0, 4.0, 8.5)
	add_child(camera)

func _update_camera(delta: float) -> void:
	var forward := -kart.global_basis.z
	var target := kart.global_position - forward * 7.0 + Vector3.UP * 3.0
	var blend := 1.0 - exp(-3.8 * delta)
	camera.global_position = camera.global_position.lerp(target, blend)
	camera.look_at(kart.global_position + Vector3.UP * 0.55, Vector3.UP)

func _create_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 20)
	panel.custom_minimum_size = Vector2(270, 125)
	layer.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var title := Label.new()
	title.text = "APEX  /  ROTAX 125"
	title.add_theme_font_size_override("font_size", 19)
	column.add_child(title)
	speed_label = _new_hud_label("SPEED  0 km/h", column, 24)
	rpm_label = _new_hud_label("ENGINE  1,800 rpm", column, 16)
	gear_label = _new_hud_label("THROTTLE  0%   BRAKE  0%", column, 14)
	lap_label = _new_hud_label("LAP  00:00.000", column, 14)

	var tire_panel := PanelContainer.new()
	tire_panel.position = Vector2(-310, 20)
	tire_panel.anchor_left = 1.0
	tire_panel.anchor_right = 1.0
	tire_panel.custom_minimum_size = Vector2(285, 205)
	layer.add_child(tire_panel)
	var tire_column := VBoxContainer.new()
	tire_panel.add_child(tire_column)
	var tire_title := Label.new()
	tire_title.text = "TYRE TEMPERATURE  /  °C"
	tire_title.add_theme_font_size_override("font_size", 16)
	tire_column.add_child(tire_title)
	for label_text in ["FRONT LEFT", "FRONT RIGHT", "REAR LEFT", "REAR RIGHT"]:
		var label := Label.new()
		label.text = label_text + "     25°C"
		tire_column.add_child(label)
		tire_labels.append(label)
		var bar := ProgressBar.new()
		bar.min_value = 20
		bar.max_value = 110
		bar.value = 25
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(240, 13)
		tire_column.add_child(bar)
		tire_bars.append(bar)

	var controls := Label.new()
	controls.text = "W / ↑  THROTTLE     S / ↓  BRAKE\nA / ←  LEFT     D / →  RIGHT     R  RESET"
	controls.position = Vector2(22, -58)
	controls.anchor_top = 1.0
	controls.anchor_bottom = 1.0
	controls.add_theme_font_size_override("font_size", 14)
	layer.add_child(controls)

func _new_hud_label(text_value: String, parent: VBoxContainer, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _update_hud() -> void:
	speed_label.text = "SPEED  %05.1f km/h" % (kart.speed_mps * 3.6)
	rpm_label.text = "ENGINE  %05.0f rpm" % kart.engine_rpm
	gear_label.text = "THROTTLE  %02.0f%%   BRAKE  %02.0f%%" % [kart.throttle_input * 100.0, kart.brake_input * 100.0]
	lap_label.text = "SESSION  %02d:%02d.%03d" % [int(race_time) / 60, int(race_time) % 60, int(fmod(race_time, 1.0) * 1000.0)]
	var temperatures := [kart.tyre_fl_temp, kart.tyre_fr_temp, kart.tyre_rl_temp, kart.tyre_rr_temp]
	for i in range(4):
		tire_labels[i].text = ["FRONT LEFT", "FRONT RIGHT", "REAR LEFT", "REAR RIGHT"][i] + "     %02.0f°C" % temperatures[i]
		tire_bars[i].value = temperatures[i]

func _material(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material
