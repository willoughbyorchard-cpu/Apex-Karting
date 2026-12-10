extends Node3D

const KartScript = preload("res://scripts/kart_physics.gd")

var kart: ApexKartPhysics
var camera: Camera3D
var track_points: Array[Vector3] = []
var speed_label: Label
var rpm_label: Label
var input_label: Label
var session_label: Label
var tyre_labels: Array[Label] = []
var tyre_bars: Array[ProgressBar] = []
var session_seconds := 0.0
const TRACK_WIDTH := 8.0

func _ready() -> void:
	_create_world()
	_create_ground()
	_create_track()
	_create_kart()
	_create_camera()
	_create_hud()

func _process(delta: float) -> void:
	if kart == null:
		return
	session_seconds += delta
	_update_camera(delta)
	_update_hud()
	if Input.is_key_pressed(KEY_R):
		kart.reset_vehicle(_starting_transform())

func _create_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.20, 0.36, 0.56)
	sky_mat.sky_horizon_color = Color(0.72, 0.78, 0.82)
	sky_mat.ground_bottom_color = Color(0.10, 0.14, 0.10)
	sky_mat.ground_horizon_color = Color(0.42, 0.48, 0.39)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 1.4
	env.ssil_enabled = true
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.55
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

func _create_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(320.0, 260.0)
	ground.mesh = plane
	ground.position.y = -0.28
	ground.material_override = _grass_material()
	add_child(ground)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(320.0, 0.5, 260.0)
	collision.shape = shape
	collision.position.y = -0.28
	body.add_child(collision)
	add_child(body)

func _create_track() -> void:
	# A fictional, Whilton-inspired club circuit. Not surveyed track data.
	var anchors: Array[Vector3] = [
		Vector3(-36, 0, 22), Vector3(-17, 0, 22), Vector3(0, 0, 21),
		Vector3(14, 0, 17), Vector3(24, 0, 7), Vector3(25, 0, -5),
		Vector3(18, 0, -15), Vector3(5, 0, -17), Vector3(-7, 0, -12),
		Vector3(-11, 0, -4), Vector3(-20, 0, -2), Vector3(-28, 0, -9),
		Vector3(-35, 0, -3), Vector3(-38, 0, 9)
	]
	track_points = _catmull_rom_loop(anchors, 8)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(track_points.size()):
		var p := track_points[i]
		var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var left := p + side * TRACK_WIDTH * 0.5
		var right := p - side * TRACK_WIDTH * 0.5
		var next_p := track_points[(i + 1) % track_points.size()]
		var next_tangent := (track_points[(i + 2) % track_points.size()] - p).normalized()
		var next_side := Vector3(-next_tangent.z, 0.0, next_tangent.x)
		var next_left := next_p + next_side * TRACK_WIDTH * 0.5
		var next_right := next_p - next_side * TRACK_WIDTH * 0.5
		_add_road_triangle(st, left, right, next_left)
		_add_road_triangle(st, right, next_right, next_left)
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	var asphalt := _asphalt_material()
	asphalt.cull_mode = BaseMaterial3D.CULL_DISABLED
	road.material_override = asphalt
	road.position.y = 0.025
	add_child(road)
	_add_track_edges()
	_add_kerbs()
	_add_start_line()
	_add_paddock()
	_add_trees()
	_add_circuit_infrastructure()

func _add_road_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.add_vertex(c)

func _catmull_rom_loop(points: Array[Vector3], subdivisions: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var n := points.size()
	for i in range(n):
		var p0 := points[(i - 1 + n) % n]
		var p1 := points[i]
		var p2 := points[(i + 1) % n]
		var p3 := points[(i + 2) % n]
		for j in range(subdivisions):
			var t := float(j) / float(subdivisions)
			var t2 := t * t
			var t3 := t2 * t
			var p := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0*p0 - 5.0*p1 + 4.0*p2 - p3)*t2 + (-p0 + 3.0*p1 - 3.0*p2 + p3)*t3)
			out.append(p)
	return out

func _add_track_edges() -> void:
	for side_sign in [-1.0, 1.0]:
		var inner: Array[Vector3] = []
		var outer: Array[Vector3] = []
		for i in range(track_points.size()):
			var p := track_points[i]
			var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
			var side := Vector3(-tangent.z, 0.0, tangent.x) * side_sign
			inner.append(p + side * (TRACK_WIDTH * 0.5 - 0.19) + Vector3.UP * 0.052)
			outer.append(p + side * (TRACK_WIDTH * 0.5 - 0.04) + Vector3.UP * 0.052)
		_add_ribbon(inner, outer, Color(0.91, 0.91, 0.86))

func _add_ribbon(inner: Array[Vector3], outer: Array[Vector3], color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(inner.size()):
		var j := (i + 1) % inner.size()
		st.set_normal(Vector3.UP)
		st.add_vertex(inner[i])
		st.set_normal(Vector3.UP)
		st.add_vertex(outer[i])
		st.set_normal(Vector3.UP)
		st.add_vertex(inner[j])
		st.set_normal(Vector3.UP)
		st.add_vertex(outer[i])
		st.set_normal(Vector3.UP)
		st.add_vertex(outer[j])
		st.set_normal(Vector3.UP)
		st.add_vertex(inner[j])
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = st.commit()
	var material := _mat(color, 0.9)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_instance.material_override = material
	add_child(mesh_instance)

func _add_kerbs() -> void:
	var section := 0
	for i in range(0, track_points.size(), 3):
		for sign_side in [-1.0, 1.0]:
			var p := track_points[i]
			var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
			var side := Vector3(-tangent.z, 0.0, tangent.x) * sign_side
			var kerb := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(1.05, 0.075, 0.62)
			kerb.mesh = mesh
			kerb.position = p + side * (TRACK_WIDTH * 0.5 + 0.20) + Vector3.UP * 0.075
			kerb.rotation.y = atan2(tangent.x, tangent.z)
			kerb.material_override = _mat(Color(0.84, 0.08, 0.055) if section % 2 == 0 else Color(0.93, 0.93, 0.88))
			add_child(kerb)
		section += 1

func _add_start_line() -> void:
	var p := track_points[0]
	var tangent := (track_points[1] - track_points[0]).normalized()
	var line := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(TRACK_WIDTH - 0.25, 0.025, 0.24)
	line.mesh = mesh
	line.position = p + Vector3.UP * 0.06
	line.rotation.y = atan2(tangent.x, tangent.z)
	line.material_override = _mat(Color(0.95, 0.95, 0.9))
	add_child(line)

func _add_paddock() -> void:
	_add_building(Vector3(-25, 0, 34), Vector3(18, 4.0, 7), Color(0.24, 0.27, 0.30))
	_add_building(Vector3(2, 0, 35), Vector3(13, 3.3, 6), Color(0.66, 0.68, 0.66))
	_add_building(Vector3(30, 0, 25), Vector3(9, 3.0, 8), Color(0.22, 0.25, 0.28))

func _add_building(pos: Vector3, size: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos + Vector3.UP * size.y * 0.5
	node.material_override = _mat(color)
	add_child(node)

func _add_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4127
	for i in range(100):
		var pos := Vector3(rng.randf_range(-72, 65), 0, rng.randf_range(-55, 60))
		if _distance_to_track(pos) < 13.0:
			continue
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.12
		trunk_mesh.bottom_radius = 0.20
		trunk_mesh.height = 1.8
		trunk.mesh = trunk_mesh
		trunk.position = pos + Vector3.UP * 0.9
		trunk.material_override = _mat(Color(0.24, 0.15, 0.09))
		add_child(trunk)
		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 1.25
		crown_mesh.height = 2.5
		crown.mesh = crown_mesh
		crown.position = pos + Vector3.UP * 2.35
		crown.material_override = _mat(Color(0.10, rng.randf_range(0.23, 0.31), 0.11))
		add_child(crown)

func _distance_to_track(pos: Vector3) -> float:
	var best := 99999.0
	for p in track_points:
		best = minf(best, Vector2(pos.x - p.x, pos.z - p.z).length())
	return best

func _starting_transform() -> Transform3D:
	var forward := (track_points[1] - track_points[0]).normalized()
	var yaw := atan2(-forward.x, -forward.z)
	return Transform3D(Basis(Vector3.UP, yaw), track_points[0] + Vector3.UP * 0.02)

func _create_kart() -> void:
	kart = KartScript.new() as ApexKartPhysics
	kart.name = "SeniorRotaxKart"
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.65, 0.58, 2.65)
	shape_node.shape = shape
	shape_node.position.y = 0.28
	kart.add_child(shape_node)
	_build_kart_model()
	kart.reset_vehicle(_starting_transform())
	add_child(kart)

func _build_kart_model() -> void:
	# Reference-inspired red/white/yellow Senior Rotax kart. Local forward is -Z.
	# The model is assembled from procedural meshes; dimensions are approximate.
	var red := Color(0.78, 0.025, 0.025)
	var deep_red := Color(0.42, 0.018, 0.022)
	var white := Color(0.91, 0.91, 0.85)
	var yellow := Color(0.98, 0.76, 0.035)
	var black := Color(0.025, 0.028, 0.031)
	var metal := Color(0.48, 0.51, 0.53)
	var silver := Color(0.72, 0.74, 0.74)

	# Exposed tubular chassis rails, front cross-member and rear axle.
	_rod(kart, Vector3(-0.43, 0.14, -0.92), Vector3(-0.43, 0.14, 0.88), 0.035, metal)
	_rod(kart, Vector3(0.43, 0.14, -0.92), Vector3(0.43, 0.14, 0.88), 0.035, metal)
	_rod(kart, Vector3(-0.43, 0.14, -0.92), Vector3(0.43, 0.14, -0.92), 0.035, metal)
	_rod(kart, Vector3(-0.43, 0.14, 0.88), Vector3(0.43, 0.14, 0.88), 0.035, metal)
	_rod(kart, Vector3(-0.66, 0.16, 0.78), Vector3(0.66, 0.16, 0.78), 0.035, silver)

	# Rear tyres are visibly wider and larger than the fronts, as on a Rotax kart.
	for side in [-1.0, 1.0]:
		var front_x := side * 0.69
		var rear_x := side * 0.76
		_cylinder(kart, Vector3(front_x, 0.28, -0.66), Vector3(0.47, 0.47, 0.23), black, true)
		_cylinder(kart, Vector3(rear_x, 0.31, 0.70), Vector3(0.56, 0.56, 0.31), black, true)
		# Sidewall bead and alloy hubs.
		_cylinder(kart, Vector3(front_x + side * 0.119, 0.28, -0.66), Vector3(0.27, 0.27, 0.018), Color(0.12, 0.13, 0.14), true)
		_cylinder(kart, Vector3(rear_x + side * 0.16, 0.31, 0.70), Vector3(0.32, 0.32, 0.02), Color(0.12, 0.13, 0.14), true)
		_cylinder(kart, Vector3(front_x + side * 0.132, 0.28, -0.66), Vector3(0.12, 0.12, 0.022), silver, true)
		_cylinder(kart, Vector3(rear_x + side * 0.175, 0.31, 0.70), Vector3(0.14, 0.14, 0.024), silver, true)

	# Front stub axles, steering arms and tie rods.
		_rod(kart, Vector3(side * 0.40, 0.20, -0.58), Vector3(side * 0.69, 0.24, -0.66), 0.035, silver)
		_rod(kart, Vector3(side * 0.18, 0.20, -0.34), Vector3(side * 0.60, 0.19, -0.50), 0.018, metal)

	# Front bumper loop and rear bumper hoop.
	_rod(kart, Vector3(-0.62, 0.20, -1.08), Vector3(-0.48, 0.25, -1.24), 0.045, silver)
	_rod(kart, Vector3(-0.48, 0.25, -1.24), Vector3(0.48, 0.25, -1.24), 0.045, silver)
	_rod(kart, Vector3(0.48, 0.25, -1.24), Vector3(0.62, 0.20, -1.08), 0.045, silver)
	_rod(kart, Vector3(-0.78, 0.25, 0.94), Vector3(-0.78, 0.43, 1.04), 0.045, silver)
	_rod(kart, Vector3(-0.78, 0.43, 1.04), Vector3(0.78, 0.43, 1.04), 0.045, silver)
	_rod(kart, Vector3(0.78, 0.43, 1.04), Vector3(0.78, 0.25, 0.94), 0.045, silver)

	# Red nose cone and front fairing with layered white/yellow graphic panels.
	_sphere(kart, Vector3(0.0, 0.22, -1.00), Vector3(0.94, 0.30, 0.88), red)
	_sphere(kart, Vector3(0.0, 0.365, -1.10), Vector3(0.74, 0.035, 0.62), white)
	_sphere(kart, Vector3(0.0, 0.392, -1.15), Vector3(0.58, 0.025, 0.49), red)
	_sphere(kart, Vector3(0.0, 0.414, -1.24), Vector3(0.34, 0.018, 0.28), yellow)
	_box(kart, Vector3(0.0, 0.19, -1.43), Vector3(0.82, 0.13, 0.10), white)
	# Layered angular nose graphics, matching the white chevrons and red centre of the reference.
	_box(kart, Vector3(-0.40, 0.405, -1.12), Vector3(0.045, 0.018, 0.43), white)
	_box(kart, Vector3(0.40, 0.405, -1.12), Vector3(0.045, 0.018, 0.43), white)
	_box(kart, Vector3(-0.27, 0.426, -1.28), Vector3(0.035, 0.018, 0.28), yellow)
	_box(kart, Vector3(0.27, 0.426, -1.28), Vector3(0.035, 0.018, 0.28), yellow)
	# Small lower lip and black underside shadow line.
	_box(kart, Vector3(0.0, 0.105, -1.38), Vector3(0.90, 0.055, 0.16), deep_red)
	_box(kart, Vector3(0.0, 0.075, -1.30), Vector3(0.92, 0.025, 0.20), black)

	# Side pods: red lower shell, white upper insert and yellow rear panel.
	for side in [-1.0, 1.0]:
		_sphere(kart, Vector3(side * 0.69, 0.28, 0.10), Vector3(0.34, 0.25, 0.83), red)
		_sphere(kart, Vector3(side * 0.70, 0.405, 0.03), Vector3(0.285, 0.035, 0.57), white)
		_sphere(kart, Vector3(side * 0.70, 0.423, 0.38), Vector3(0.29, 0.026, 0.25), yellow)
		_sphere(kart, Vector3(side * 0.70, 0.433, -0.25), Vector3(0.28, 0.025, 0.18), red)
		# Side pod black lower rub strip and red/white accent stripe.
		_box(kart, Vector3(side * 0.72, 0.17, 0.08), Vector3(0.055, 0.07, 0.70), black)
		_box(kart, Vector3(side * 0.70, 0.445, 0.02), Vector3(0.018, 0.018, 0.42), red)
		# Long white side-pod beltline and angular red lower graphic.
		_box(kart, Vector3(side * 0.982, 0.34, 0.02), Vector3(0.018, 0.075, 0.78), white)
		_box(kart, Vector3(side * 0.990, 0.285, -0.18), Vector3(0.018, 0.035, 0.34), deep_red)
		_box(kart, Vector3(side * 0.990, 0.285, 0.27), Vector3(0.018, 0.035, 0.30), yellow)
		# Side-pod front/rear mounting stays.
		_rod(kart, Vector3(side * 0.48, 0.16, -0.40), Vector3(side * 0.65, 0.22, -0.36), 0.025, silver)
		_rod(kart, Vector3(side * 0.48, 0.16, 0.55), Vector3(side * 0.65, 0.22, 0.48), 0.025, silver)

	# Seat with high back, headrest and visible mounting stays.
	_sphere(kart, Vector3(0.0, 0.34, 0.35), Vector3(0.49, 0.18, 0.58), black)
	_sphere(kart, Vector3(0.0, 0.58, 0.58), Vector3(0.48, 0.60, 0.20), black)
	_rod(kart, Vector3(-0.31, 0.18, 0.45), Vector3(-0.24, 0.42, 0.52), 0.025, metal)
	_rod(kart, Vector3(0.31, 0.18, 0.45), Vector3(0.24, 0.42, 0.52), 0.025, metal)

	# Empty cockpit: the reference photograph shows the kart without a driver.
	# Deep black moulded bucket seat with visible rolled rim and side supports.
	_sphere(kart, Vector3(0.0, 0.37, 0.34), Vector3(0.43, 0.15, 0.52), black)
	_sphere(kart, Vector3(0.0, 0.57, 0.59), Vector3(0.42, 0.52, 0.18), black)
	_rod(kart, Vector3(-0.31, 0.22, 0.38), Vector3(-0.25, 0.48, 0.53), 0.026, metal)
	_rod(kart, Vector3(0.31, 0.22, 0.38), Vector3(0.25, 0.48, 0.53), 0.026, metal)
	# Exposed pedal tray and steering support visible in the open cockpit.
	_box(kart, Vector3(0.0, 0.19, -0.48), Vector3(0.48, 0.045, 0.36), metal)
	_rod(kart, Vector3(-0.19, 0.22, -0.58), Vector3(-0.19, 0.25, -0.83), 0.025, silver)
	_rod(kart, Vector3(0.19, 0.22, -0.58), Vector3(0.19, 0.25, -0.83), 0.025, silver)

	# Steering column and three-spoke wheel in front of the driver.
	_rod(kart, Vector3(0.0, 0.55, -0.38), Vector3(0.0, 0.77, -0.72), 0.035, metal)
	_torus(kart, Vector3(0.0, 0.78, -0.74), 0.23, 0.035, black)
	_rod(kart, Vector3(0.0, 0.78, -0.74), Vector3(0.0, 0.78, -0.53), 0.025, silver)
	_rod(kart, Vector3(0.0, 0.78, -0.74), Vector3(-0.16, 0.78, -0.83), 0.022, silver)
	_rod(kart, Vector3(0.0, 0.78, -0.74), Vector3(0.16, 0.78, -0.83), 0.022, silver)

	# Nassau panel rises above the steering wheel, red/white/yellow livery.
	_sphere(kart, Vector3(0.0, 0.88, -0.72), Vector3(0.63, 0.10, 0.54), red)
	_sphere(kart, Vector3(0.0, 0.945, -0.76), Vector3(0.48, 0.025, 0.43), white)
	_sphere(kart, Vector3(0.0, 0.963, -0.79), Vector3(0.36, 0.018, 0.32), red)
	_sphere(kart, Vector3(0.0, 0.979, -0.86), Vector3(0.20, 0.014, 0.18), yellow)
	_rod(kart, Vector3(-0.32, 0.62, -0.43), Vector3(-0.24, 0.89, -0.67), 0.025, metal)
	_rod(kart, Vector3(0.32, 0.62, -0.43), Vector3(0.24, 0.89, -0.67), 0.025, metal)

	# Rotax 125 power unit on the right rear, radiator on the left,
	# exhaust expansion chamber, chain, sprocket and fuel tank.
	_box(kart, Vector3(0.43, 0.40, 0.62), Vector3(0.38, 0.42, 0.48), metal)
	_cylinder(kart, Vector3(0.43, 0.43, 0.42), Vector3(0.30, 0.30, 0.18), Color(0.22, 0.24, 0.26))
	_sphere(kart, Vector3(0.47, 0.31, 0.91), Vector3(0.24, 0.20, 0.29), Color(0.28, 0.30, 0.31))
	_rod(kart, Vector3(0.50, 0.36, 0.55), Vector3(0.76, 0.27, 0.84), 0.055, silver)
	_cylinder(kart, Vector3(0.76, 0.27, 0.84), Vector3(0.12, 0.12, 0.08), Color(0.68, 0.58, 0.23), true)
	_box(kart, Vector3(-0.43, 0.53, 0.22), Vector3(0.28, 0.42, 0.34), silver)
	for fin in range(5):
		_box(kart, Vector3(-0.43, 0.36 + float(fin) * 0.075, 0.22), Vector3(0.30, 0.018, 0.36), metal)
	_sphere(kart, Vector3(0.0, 0.55, 0.82), Vector3(0.34, 0.20, 0.30), Color(0.18, 0.20, 0.21))
	_box(kart, Vector3(0.0, 0.67, 0.80), Vector3(0.28, 0.05, 0.25), Color(0.08, 0.10, 0.11))
	# Engine hardware: cylinder head fins, exhaust header, silencer and rear brake assembly.
	for fin in range(6):
		_box(kart, Vector3(0.43, 0.57 + float(fin) * 0.045, 0.40), Vector3(0.34, 0.018, 0.30), silver)
	_rod(kart, Vector3(0.47, 0.36, 0.46), Vector3(0.60, 0.30, 0.70), 0.075, metal)
	_rod(kart, Vector3(0.60, 0.30, 0.70), Vector3(0.73, 0.28, 0.91), 0.085, metal)
	_cylinder(kart, Vector3(0.73, 0.28, 0.99), Vector3(0.16, 0.16, 0.34), silver)
	# Rear brake disc and hub on the left side of the axle.
	_cylinder(kart, Vector3(-0.61, 0.31, 0.70), Vector3(0.34, 0.34, 0.035), silver, true)
	_cylinder(kart, Vector3(-0.63, 0.31, 0.70), Vector3(0.15, 0.15, 0.045), metal, true)
	# Chain run and sprocket are deliberately exposed in the reference-style side view.
	_rod(kart, Vector3(0.60, 0.22, 0.54), Vector3(0.76, 0.22, 0.91), 0.018, Color(0.18, 0.19, 0.20))
	_rod(kart, Vector3(0.76, 0.22, 0.91), Vector3(0.60, 0.22, 1.02), 0.018, Color(0.18, 0.19, 0.20))

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var direction := b - a
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	node.mesh = mesh
	node.position = (a + b) * 0.5
	node.quaternion = Quaternion(Vector3.UP, direction.normalized())
	node.material_override = _mat(color, 0.48)
	parent.add_child(node)

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.position = pos
	node.material_override = _mat(color)
	parent.add_child(node)

func _sphere(parent: Node3D, pos: Vector3, size: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	node.mesh = mesh
	node.scale = size
	node.position = pos
	node.material_override = _mat(color)
	parent.add_child(node)

func _cylinder(parent: Node3D, pos: Vector3, size: Vector3, color: Color, wheel := false) -> void:
	var node := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	node.mesh = mesh
	node.scale = size
	node.position = pos
	if wheel:
		node.rotation.z = PI * 0.5
	node.material_override = _mat(color, 0.9)
	parent.add_child(node)

func _torus(parent: Node3D, pos: Vector3, radius: float, thickness: float, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	node.mesh = mesh
	node.position = pos
	node.rotation.x = PI * 0.5
	node.material_override = _mat(color)
	parent.add_child(node)

func _create_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 72.0
	add_child(camera)
	camera.global_position = kart.global_position + Vector3(0, 4, 8)

func _update_camera(delta: float) -> void:
	var forward := -kart.global_basis.z
	var target := kart.global_position - forward * 6.5 + Vector3.UP * 2.7
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-4.0 * delta))
	camera.look_at(kart.global_position + Vector3.UP * 0.55)

func _create_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var left_panel := PanelContainer.new()
	left_panel.position = Vector2(22, 20)
	left_panel.custom_minimum_size = Vector2(270, 132)
	layer.add_child(left_panel)
	var left_col := VBoxContainer.new()
	left_panel.add_child(left_col)
	var title := Label.new()
	title.text = "APEX KARTING   /   ROTAX 125"
	title.add_theme_font_size_override("font_size", 17)
	left_col.add_child(title)
	speed_label = _label(left_col, "SPEED     0.0 km/h", 24)
	rpm_label = _label(left_col, "ENGINE    1,800 rpm", 16)
	input_label = _label(left_col, "THROTTLE  0%   BRAKE  0%", 13)
	session_label = _label(left_col, "SESSION   00:00.000", 13)
	var right_panel := PanelContainer.new()
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.position = Vector2(-285, 20)
	right_panel.custom_minimum_size = Vector2(263, 205)
	layer.add_child(right_panel)
	var right_col := VBoxContainer.new()
	right_panel.add_child(right_col)
	var tyre_title := _label(right_col, "TYRE TEMPERATURE  /  °C", 15)
	for name in ["FRONT LEFT", "FRONT RIGHT", "REAR LEFT", "REAR RIGHT"]:
		var label := _label(right_col, name + "     25°C", 12)
		tyre_labels.append(label)
		var bar := ProgressBar.new()
		bar.min_value = 20
		bar.max_value = 110
		bar.value = 25
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(225, 12)
		right_col.add_child(bar)
		tyre_bars.append(bar)
	var controls := Label.new()
	controls.text = "W / ↑ ACCELERATE     S / ↓ BRAKE\nA / ← LEFT       D / → RIGHT       R RESET"
	controls.position = Vector2(22, -54)
	controls.anchor_top = 1.0
	controls.anchor_bottom = 1.0
	controls.add_theme_font_size_override("font_size", 13)
	layer.add_child(controls)

func _label(parent: VBoxContainer, value: String, size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label

func _update_hud() -> void:
	speed_label.text = "SPEED     %05.1f km/h" % (kart.speed_mps * 3.6)
	rpm_label.text = "ENGINE    %05.0f rpm" % kart.engine_rpm
	input_label.text = "THROTTLE  %02.0f%%   BRAKE  %02.0f%%" % [kart.throttle_input * 100.0, kart.brake_input * 100.0]
	session_label.text = "SESSION   %02d:%02d.%03d" % [int(session_seconds) / 60, int(session_seconds) % 60, int(fmod(session_seconds, 1.0) * 1000.0)]
	var temps := [kart.tyre_fl_temp, kart.tyre_fr_temp, kart.tyre_rl_temp, kart.tyre_rr_temp]
	var names := ["FRONT LEFT", "FRONT RIGHT", "REAR LEFT", "REAR RIGHT"]
	for i in range(4):
		tyre_labels[i].text = names[i] + "     %02.0f°C" % temps[i]
		tyre_bars[i].value = temps[i]

func _asphalt_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
void fragment() {
	vec2 p = world_pos.xz;
	float broad = hash21(floor(p * 0.42));
	float fine = hash21(floor(p * 8.0));
	float grain = hash21(floor(p * 38.0));
	float variation = (broad - 0.5) * 0.10 + (fine - 0.5) * 0.075 + (grain - 0.5) * 0.055;
	vec3 asphalt_a = vec3(0.040, 0.044, 0.049);
	vec3 asphalt_b = vec3(0.092, 0.096, 0.101);
	ALBEDO = mix(asphalt_a, asphalt_b, clamp(0.43 + variation, 0.0, 1.0));
	ROUGHNESS = 0.94;
	SPECULAR = 0.16;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func _grass_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}
void fragment() {
	vec2 p = world_pos.xz;
	float large = hash21(floor(p * 0.22));
	float blades = hash21(floor(p * 5.5));
	float flecks = hash21(floor(p * 27.0));
	float v = (large - 0.5) * 0.22 + (blades - 0.5) * 0.13 + (flecks - 0.5) * 0.08;
	ALBEDO = vec3(0.105, 0.165, 0.075) + vec3(v * 0.8, v, v * 0.55);
	ROUGHNESS = 1.0;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func _mat(color: Color, roughness := 0.78) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


# Additional club-circuit infrastructure: visual dressing only; it does not
# pretend to be surveyed Whilton Mill data or add untested collision geometry.
func _add_circuit_infrastructure() -> void:
	_add_safety_barriers()
	_add_perimeter_fence()
	_add_marshal_posts()
	_add_pit_lane_and_garage_detail()

func _add_safety_barriers() -> void:
	for side_sign in [-1.0, 1.0]:
		for i in range(0, track_points.size(), 7):
			var p := track_points[i]
			var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
			var side := Vector3(-tangent.z, 0.0, tangent.x) * side_sign
			var barrier := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.42, 0.72, 9.8)
			barrier.mesh = mesh
			barrier.position = p + side * (TRACK_WIDTH * 0.5 + 2.15) + Vector3.UP * 0.36
			barrier.rotation.y = atan2(tangent.x, tangent.z)
			barrier.material_override = _mat(Color(0.72, 0.74, 0.75), 0.62)
			add_child(barrier)
			# Dark lower impact strip makes the barrier read as a real assembly.
			var lower := MeshInstance3D.new()
			var lower_mesh := BoxMesh.new()
			lower_mesh.size = Vector3(0.44, 0.16, 9.82)
			lower.mesh = lower_mesh
			lower.position = barrier.position + Vector3.UP * -0.22
			lower.rotation = barrier.rotation
			lower.material_override = _mat(Color(0.12, 0.14, 0.16), 0.8)
			add_child(lower)

func _add_perimeter_fence() -> void:
	for side_sign in [-1.0, 1.0]:
		for i in range(0, track_points.size(), 10):
			var p := track_points[i]
			var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
			var side := Vector3(-tangent.z, 0.0, tangent.x) * side_sign
			var post_pos := p + side * 11.0
			_box(self, post_pos + Vector3.UP * 1.15, Vector3(0.12, 2.3, 0.12), Color(0.30, 0.34, 0.36))
			for rail_y in [0.85, 1.75]:
				_box(self, post_pos + Vector3.UP * rail_y, Vector3(0.07, 0.07, 8.8), Color(0.52, 0.56, 0.57))
			# Fine mesh panel is represented by a restrained dark translucent panel.
			var panel := MeshInstance3D.new()
			var panel_mesh := BoxMesh.new()
			panel_mesh.size = Vector3(0.035, 0.72, 8.65)
			panel.mesh = panel_mesh
			panel.position = post_pos + Vector3.UP * 1.30
			panel.rotation.y = atan2(tangent.x, tangent.z)
			var panel_mat := _mat(Color(0.24, 0.29, 0.30), 0.95)
			panel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			panel_mat.albedo_color.a = 0.48
			panel.material_override = panel_mat
			add_child(panel)

func _add_marshal_posts() -> void:
	for i in range(12, track_points.size(), 20):
		var p := track_points[i]
		var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var post_pos := p + side * 9.2
		_box(self, post_pos + Vector3.UP * 0.38, Vector3(1.0, 0.76, 0.85), Color(0.88, 0.72, 0.12))
		_box(self, post_pos + Vector3.UP * 1.08, Vector3(0.82, 0.52, 0.08), Color(0.10, 0.13, 0.15))
		_box(self, post_pos + Vector3.UP * 1.10 + Vector3(0.0, 0.0, -0.052), Vector3(0.18, 0.34, 0.025), Color(0.95, 0.82, 0.10))
		_box(self, post_pos + Vector3.UP * 1.10 + Vector3(0.20, 0.0, -0.052), Vector3(0.18, 0.34, 0.025), Color(0.88, 0.12, 0.08))

func _add_pit_lane_and_garage_detail() -> void:
	# A compact fictional pit lane beside the start/finish straight.
	var lane := MeshInstance3D.new()
	var lane_mesh := BoxMesh.new()
	lane_mesh.size = Vector3(22.0, 0.045, 4.0)
	lane.mesh = lane_mesh
	lane.position = Vector3(-25.0, 0.012, 28.7)
	lane.material_override = _mat(Color(0.055, 0.060, 0.065), 0.96)
	add_child(lane)
	_box(self, Vector3(-25.0, 0.045, 26.78), Vector3(22.0, 0.025, 0.09), Color(0.92, 0.92, 0.86))
	_box(self, Vector3(-25.0, 0.045, 30.62), Vector3(22.0, 0.025, 0.09), Color(0.92, 0.92, 0.86))
	# Individual pit boxes and a broken centre line.
	for i in range(5):
		var x := -33.0 + float(i) * 3.8
		_box(self, Vector3(x, 0.052, 28.8), Vector3(2.8, 0.018, 2.15), Color(0.78, 0.79, 0.76))
		_box(self, Vector3(x, 0.066, 28.8), Vector3(0.045, 0.018, 2.0), Color(0.10, 0.12, 0.14))
	# Three garage doors, glazed office strip, roof fascia and sign band.
	for x in [-31.0, -25.0, -19.0]:
		_box(self, Vector3(x, 1.22, 30.43), Vector3(3.35, 2.25, 0.075), Color(0.12, 0.15, 0.17))
		for slat in range(7):
			_box(self, Vector3(x, 0.30 + float(slat) * 0.29, 30.385), Vector3(3.15, 0.035, 0.025), Color(0.48, 0.52, 0.54))
		_box(self, Vector3(x, 3.05, 30.40), Vector3(3.35, 0.52, 0.08), Color(0.16, 0.20, 0.23))
	_box(self, Vector3(-25.0, 3.68, 30.42), Vector3(17.5, 0.28, 0.18), Color(0.82, 0.08, 0.045))
	_box(self, Vector3(-25.0, 3.90, 30.42), Vector3(17.8, 0.10, 0.22), Color(0.10, 0.12, 0.14))
	# Office windows on the pale secondary building.
	for x in [-2.0, 2.0, 6.0]:
		_box(self, Vector3(x, 2.15, 31.94), Vector3(2.2, 1.0, 0.045), Color(0.10, 0.20, 0.27))
		_box(self, Vector3(x, 2.15, 31.90), Vector3(0.045, 1.05, 0.04), Color(0.72, 0.75, 0.74))
