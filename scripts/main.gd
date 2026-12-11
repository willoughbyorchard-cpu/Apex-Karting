extends Node3D

const KartScript = preload("res://scripts/kart_physics.gd")

var kart: Variant
var kart_visual: Node3D
var driver_visual: Node3D
var camera: Camera3D
var steering_wheel_visual: Node3D
var wheel_visuals: Array[Node3D] = []
var front_wheel_visuals: Array[Node3D] = []
var rear_wheel_visuals: Array[Node3D] = []
var track_points: Array[Vector3] = []
var speed_label: Label
var rpm_label: Label
var input_label: Label
var session_label: Label
var tyre_labels: Array[Label] = []
var tyre_bars: Array[ProgressBar] = []
var session_seconds := 0.0
var lap_elapsed := 0.0
var last_lap := 0.0
var best_lap := 0.0
var lap_count := 0
var last_track_index := 0
var lap_has_started := false
var _previous_kart_position: Vector3 = Vector3.ZERO
var _start_line_armed := false
var lap_label: Label
var best_lap_label: Label
var telemetry_label: Label
var camera_yaw_offset := 0.0
var camera_height_offset := 0.0
var _visual_roll := 0.0
var _visual_pitch := 0.0
var telemetry_active := false
var telemetry_file: FileAccess
var telemetry_elapsed := 0.0
var telemetry_sample_accumulator := 0.0
var telemetry_flush_accumulator := 0.0
var telemetry_path := ""
const TELEMETRY_SAMPLE_INTERVAL := 0.05
const TRACK_WIDTH := 8.0

func _ready() -> void:
	_create_world()
	_create_ground()
	_create_track()
	_create_kart()
	_previous_kart_position = kart.global_position
	_create_camera()
	_create_hud()

func _process(delta: float) -> void:
	if kart == null:
		return
	session_seconds += delta
	_update_lap_timing(delta)
	_update_camera(delta)
	_update_kart_visuals()
	_update_hud()
	_update_telemetry(delta)
	if Input.is_key_pressed(KEY_R):
		kart.reset_vehicle(_starting_transform())
		_previous_kart_position = kart.global_position
		lap_elapsed = 0.0
		last_track_index = 0
		lap_has_started = false
		_start_line_armed = false
	if Input.is_key_pressed(KEY_1):
		kart_visual.visible = true
		driver_visual.visible = false
	if Input.is_key_pressed(KEY_2):
		kart_visual.visible = false
		driver_visual.visible = true
	if Input.is_key_pressed(KEY_3):
		kart_visual.visible = true
		driver_visual.visible = true

func _update_lap_timing(delta: float) -> void:
	lap_elapsed += delta
	if track_points.size() < 3 or kart == null:
		return
	var nearest_index: int = 0
	var nearest_distance: float = INF
	for i in range(track_points.size()):
		var distance: float = Vector2(kart.global_position.x - track_points[i].x, kart.global_position.z - track_points[i].z).length_squared()
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_index = i
	if nearest_index > int(track_points.size() * 0.10) and nearest_index < int(track_points.size() * 0.90):
		_start_line_armed = true
		lap_has_started = true
	var start_point: Vector3 = track_points[0]
	var start_tangent: Vector3 = (track_points[1] - track_points[track_points.size() - 1]).normalized()
	var previous_offset: Vector3 = _previous_kart_position - start_point
	var current_offset: Vector3 = kart.global_position - start_point
	var previous_side: float = Vector2(previous_offset.x, previous_offset.z).dot(Vector2(start_tangent.x, start_tangent.z))
	var current_side: float = Vector2(current_offset.x, current_offset.z).dot(Vector2(start_tangent.x, start_tangent.z))
	var lateral_offset: float = absf(Vector2(current_offset.x, current_offset.z).dot(Vector2(-start_tangent.z, start_tangent.x)))
	if _start_line_armed and previous_side < 0.0 and current_side >= 0.0 and lateral_offset <= TRACK_WIDTH * 0.5 + 1.0:
		last_lap = lap_elapsed
		lap_count += 1
		if best_lap <= 0.0 or last_lap < best_lap:
			best_lap = last_lap
		lap_elapsed = 0.0
		_write_telemetry_event("LAP_COMPLETE")
	_previous_kart_position = kart.global_position


func _toggle_telemetry() -> void:
	if telemetry_active:
		_close_telemetry()
		return
	var directory := "user://telemetry"
	var absolute_directory := ProjectSettings.globalize_path(directory)
	var make_directory_error := DirAccess.make_dir_recursive_absolute(absolute_directory)
	if make_directory_error != OK and make_directory_error != ERR_ALREADY_EXISTS:
		push_error("Could not create telemetry folder: " + error_string(make_directory_error))
		return
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	telemetry_path = directory + "/apex_telemetry_" + stamp + ".csv"
	telemetry_file = FileAccess.open(telemetry_path, FileAccess.WRITE)
	if telemetry_file == null:
		push_error("Could not open telemetry file: " + error_string(FileAccess.get_open_error()))
		return
	telemetry_file.store_line("elapsed_s,lap,event,x_m,y_m,z_m,speed_kmh,engine_rpm,throttle_pct,brake_pct,steer_input,lateral_g,longitudinal_g,front_slip_deg,rear_slip_deg,rear_lockup,tyre_fl_c,tyre_fr_c,tyre_rl_c,tyre_rr_c")
	telemetry_elapsed = 0.0
	telemetry_sample_accumulator = 0.0
	telemetry_flush_accumulator = 0.0
	telemetry_active = true
	telemetry_file.flush()
	print("Apex telemetry recording: ", telemetry_path)

func _close_telemetry() -> void:
	if not telemetry_active and telemetry_file == null:
		return
	if telemetry_file != null:
		telemetry_file.flush()
		telemetry_file.close()
		telemetry_file = null
	telemetry_active = false
	print("Apex telemetry saved: ", telemetry_path)

func _update_telemetry(delta: float) -> void:
	if not telemetry_active or telemetry_file == null:
		return
	telemetry_elapsed += delta
	telemetry_sample_accumulator += delta
	if telemetry_sample_accumulator < TELEMETRY_SAMPLE_INTERVAL:
		return
	telemetry_sample_accumulator = fmod(telemetry_sample_accumulator, TELEMETRY_SAMPLE_INTERVAL)
	telemetry_flush_accumulator += delta
	_write_telemetry_event("SAMPLE")
	if telemetry_file != null and telemetry_flush_accumulator >= 5.0:
		telemetry_file.flush()
		telemetry_flush_accumulator = 0.0

func _write_telemetry_event(event_name: String) -> void:
	if not telemetry_active or telemetry_file == null or kart == null:
		return
	var position: Vector3 = kart.global_position
	var values := [
		"%.4f" % telemetry_elapsed,
		str(lap_count + (1 if event_name == "SAMPLE" else 0)),
		event_name,
		"%.4f" % position.x,
		"%.4f" % position.y,
		"%.4f" % position.z,
		"%.3f" % (kart.speed_mps * 3.6),
		"%.1f" % kart.engine_rpm,
		"%.2f" % (kart.throttle_input * 100.0),
		"%.2f" % (kart.brake_input * 100.0),
		"%.4f" % kart.steer_input,
		"%.4f" % kart.lateral_g,
		"%.4f" % kart.longitudinal_g,
		"%.3f" % rad_to_deg(kart.front_slip_angle),
		"%.3f" % rad_to_deg(kart.rear_slip_angle),
		"%.4f" % kart.rear_lockup,
		"%.2f" % kart.tyre_fl_temp,
		"%.2f" % kart.tyre_fr_temp,
		"%.2f" % kart.tyre_rl_temp,
		"%.2f" % kart.tyre_rr_temp
	]
	telemetry_file.store_line(",".join(values))

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close_telemetry()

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
	env.ssao_radius = 1.35
	env.ssao_intensity = 1.65
	env.ssao_power = 1.35
	env.ssil_enabled = true
	env.ssil_radius = 5.0
	env.ssil_intensity = 0.7
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_strength = 0.65
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.72, 0.76)
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.12
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.965, 0.91)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 190.0
	add_child(sun)

func _create_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600.0, 500.0)
	ground.mesh = plane
	ground.position.y = -0.28
	ground.material_override = _grass_material()
	add_child(ground)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(600.0, 0.5, 500.0)
	collision.shape = shape
	collision.position.y = -0.28
	body.add_child(collision)
	add_child(body)

func _create_track() -> void:
	# Centreline traced from the published Whilton Mill full-circuit survey map.
	# The route data is scaled to the 2026 Motorsport UK licensed lap length.
	var file := FileAccess.open("res://data/whilton_international_centerline.csv", FileAccess.READ)
	if file == null:
		push_error("Whilton Mill centreline data is missing.")
		return
	file.get_line() # CSV header
	while not file.eof_reached():
		var fields := file.get_line().strip_edges().split(",")
		if fields.size() == 2:
			track_points.append(Vector3(fields[0].to_float(), 0.0, fields[1].to_float()))
	file.close()
	if track_points.size() < 100:
		push_error("Whilton Mill centreline has insufficient points.")
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(track_points.size()):
		var p: Vector3 = track_points[i]
		var tangent: Vector3 = (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
		var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x)
		var left: Vector3 = p + side * TRACK_WIDTH * 0.5
		var right: Vector3 = p - side * TRACK_WIDTH * 0.5
		var next_p: Vector3 = track_points[(i + 1) % track_points.size()]
		var next_tangent: Vector3 = (track_points[(i + 2) % track_points.size()] - p).normalized()
		var next_side: Vector3 = Vector3(-next_tangent.z, 0.0, next_tangent.x)
		var next_left: Vector3 = next_p + next_side * TRACK_WIDTH * 0.5
		var next_right: Vector3 = next_p - next_side * TRACK_WIDTH * 0.5
		_add_road_triangle(st, left, right, next_left)
		_add_road_triangle(st, right, next_right, next_left)
	var road := MeshInstance3D.new()
	road.mesh = st.commit()
	road.material_override = _asphalt_material()
	road.position.y = 0.025
	add_child(road)
	_add_track_edges()
	_add_start_finish_markings()
	_add_subtle_rubber_line()
	_add_kerbs()
	_add_start_line()

func _add_subtle_rubber_line() -> void:
	# A narrow, low-contrast racing line; it must never read as a black painted stripe.
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for i in range(track_points.size()):
		var p := track_points[i]
		var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var centre := p + Vector3.UP * 0.048
		# Narrow, slightly wandering rubber deposits instead of a continuous black ribbon.
		var phase := float(i) * 0.31
		var width := 0.10 + 0.035 * (0.5 + 0.5 * sin(phase * 0.73))
		var drift := sin(phase * 0.19) * 0.11
		inner.append(centre + side * (drift - width))
		outer.append(centre + side * (drift + width))
	_add_ribbon(inner, outer, Color(0.185, 0.184, 0.176))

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
			var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x) * side_sign
			inner.append(p + side * (TRACK_WIDTH * 0.5 - 0.19) + Vector3.UP * 0.052)
			outer.append(p + side * (TRACK_WIDTH * 0.5 - 0.04) + Vector3.UP * 0.052)
		_add_ribbon(inner, outer, Color(0.91, 0.91, 0.86))

func _add_start_finish_markings() -> void:
	if track_points.size() < 3:
		return
	var centre := track_points[0] + Vector3.UP * 0.061
	var tangent := (track_points[1] - track_points[0]).normalized()
	var across := Vector3(-tangent.z, 0.0, tangent.x)
	# Ten alternating painted tiles form the start/finish checker stripe.
	for tile in range(10):
		var offset := (float(tile) - 4.5) * 0.8
		var tile_centre := centre + across * offset
		var tile_colour := Color(0.92, 0.92, 0.88) if tile % 2 == 0 else Color(0.045, 0.05, 0.055)
		_add_surface_quad(tile_centre, tangent, 0.8, 0.24, tile_colour)
	# Six staggered rows of grid boxes, two positions per row.
	for row in range(6):
		var row_centre := centre - tangent * (5.0 + float(row) * 4.8)
		for side in [-1.0, 1.0]:
			var box_centre: Vector3 = row_centre + across * float(side) * 1.75
			var half_width := 0.72
			var half_length := 1.05
			_add_surface_quad(box_centre + tangent * half_length, tangent, half_width * 2.0, 0.055, Color(0.91, 0.91, 0.86))
			_add_surface_quad(box_centre - tangent * half_length, tangent, half_width * 2.0, 0.055, Color(0.91, 0.91, 0.86))
			_add_surface_quad(box_centre + across * half_width, tangent, 0.055, half_length * 2.0, Color(0.91, 0.91, 0.86))
			_add_surface_quad(box_centre - across * half_width, tangent, 0.055, half_length * 2.0, Color(0.91, 0.91, 0.86))

func _add_surface_quad(center: Vector3, tangent: Vector3, width: float, length: float, color: Color) -> void:
	var across := Vector3(-tangent.z, 0.0, tangent.x)
	var forward_half := tangent * (length * 0.5)
	var side_half := across * (width * 0.5)
	var a := center - forward_half - side_half
	var b := center - forward_half + side_half
	var c := center + forward_half + side_half
	var d := center + forward_half - side_half
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.add_vertex(c)
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.add_vertex(c)
	st.set_normal(Vector3.UP)
	st.add_vertex(d)
	var marking := MeshInstance3D.new()
	marking.mesh = st.commit()
	marking.material_override = _mat(color, 0.88)
	add_child(marking)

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


func _add_rubbered_racing_line() -> void:
	# Subtle darkened rubber line, offset toward the inside of each bend.
	var inner: Array[Vector3] = []
	var outer: Array[Vector3] = []
	for i in range(track_points.size()):
		var prev := track_points[(i - 1 + track_points.size()) % track_points.size()]
		var p := track_points[i]
		var nxt := track_points[(i + 1) % track_points.size()]
		var prev_dir := (p - prev).normalized()
		var next_dir := (nxt - p).normalized()
		var turn := atan2(prev_dir.cross(next_dir).y, prev_dir.dot(next_dir))
		var tangent := (prev_dir + next_dir).normalized()
		var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x)
		var inside_offset := -signf(turn) * minf(absf(turn) * 5.0, 0.48)
		var centre := p + side * inside_offset + Vector3.UP * 0.048
		inner.append(centre - side * 0.62)
		outer.append(centre + side * 0.62)
	_add_ribbon(inner, outer, Color(0.145, 0.148, 0.145))


func _add_track_aprons() -> void:
	# Broad, slightly lighter paved runoff beyond the racing surface.
	for side_sign in [-1.0, 1.0]:
		var inner: Array[Vector3] = []
		var outer: Array[Vector3] = []
		for i in range(track_points.size()):
			var p := track_points[i]
			var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
			var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x) * side_sign
			inner.append(p + side * (TRACK_WIDTH * 0.5 + 0.16) + Vector3.UP * 0.012)
			outer.append(p + side * (TRACK_WIDTH * 0.5 + 3.2) + Vector3.UP * 0.008)
		_add_ribbon(inner, outer, Color(0.22, 0.235, 0.24))


func _add_gravel_traps() -> void:
	# Textured gravel beds on the outside of the tighter bends. These sit beyond
	# the paved apron and are visual track dressing, not yet a physical surface.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var patches := 0
	for i in range(track_points.size()):
		var prev := track_points[(i - 1 + track_points.size()) % track_points.size()]
		var p := track_points[i]
		var nxt := track_points[(i + 1) % track_points.size()]
		var prev_dir := (p - prev).normalized()
		var next_dir := (nxt - p).normalized()
		var signed_turn := atan2(prev_dir.cross(next_dir).y, prev_dir.dot(next_dir))
		if absf(signed_turn) < 0.018:
			continue
		var tangent := (prev_dir + next_dir).normalized()
		var outside_sign := 1.0 if signed_turn > 0.0 else -1.0
		var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x) * outside_sign
		var next_tangent := (next_dir + (track_points[(i + 2) % track_points.size()] - nxt).normalized()).normalized()
		var next_side := Vector3(-next_tangent.z, 0.0, next_tangent.x) * outside_sign
		var inner_a := p + side * (TRACK_WIDTH * 0.5 + 3.35) + Vector3.UP * 0.018
		var outer_a := p + side * (TRACK_WIDTH * 0.5 + 8.0) + Vector3.UP * 0.012
		var inner_b := nxt + next_side * (TRACK_WIDTH * 0.5 + 3.35) + Vector3.UP * 0.018
		var outer_b := nxt + next_side * (TRACK_WIDTH * 0.5 + 8.0) + Vector3.UP * 0.012
		st.set_normal(Vector3.UP)
		st.add_vertex(inner_a)
		st.set_normal(Vector3.UP)
		st.add_vertex(outer_a)
		st.set_normal(Vector3.UP)
		st.add_vertex(inner_b)
		st.set_normal(Vector3.UP)
		st.add_vertex(outer_a)
		st.set_normal(Vector3.UP)
		st.add_vertex(outer_b)
		st.set_normal(Vector3.UP)
		st.add_vertex(inner_b)
		patches += 1
	if patches == 0:
		return
	var gravel := MeshInstance3D.new()
	gravel.mesh = st.commit()
	gravel.material_override = _gravel_material()
	add_child(gravel)

func _gravel_material() -> ShaderMaterial:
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
	float coarse = hash21(floor(p * 1.8));
	float stones = hash21(floor(p * 13.0));
	float grit = hash21(floor(p * 55.0));
	float v = (coarse - 0.5) * 0.18 + (stones - 0.5) * 0.24 + (grit - 0.5) * 0.12;
	ALBEDO = vec3(0.30, 0.285, 0.25) + vec3(v);
	ROUGHNESS = 1.0;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material

func _add_kerbs() -> void:
	# Raised red/white kerb strips follow the circuit curvature instead of
	# using disconnected rectangular blocks. Kerbs are limited to cornering zones.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var painted_segments := 0
	for i in range(track_points.size()):
		var prev_dir := (track_points[i] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
		var next_dir := (track_points[(i + 1) % track_points.size()] - track_points[i]).normalized()
		var turn_amount := absf(atan2(prev_dir.cross(next_dir).y, prev_dir.dot(next_dir)))
		if turn_amount < 0.012:
			continue
		var p := track_points[i]
		var tangent := (prev_dir + next_dir).normalized()
		var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x)
		var next_p := track_points[(i + 1) % track_points.size()]
		var next_tangent := (track_points[(i + 2) % track_points.size()] - p).normalized()
		var next_side := Vector3(-next_tangent.z, 0.0, next_tangent.x)
		for sign_side in [-1.0, 1.0]:
			var inner_a: Vector3 = p + side * float(sign_side) * (TRACK_WIDTH * 0.5 + 0.08) + Vector3.UP * 0.035
			var outer_a: Vector3 = p + side * float(sign_side) * (TRACK_WIDTH * 0.5 + 0.92) + Vector3.UP * 0.075
			var inner_b: Vector3 = next_p + next_side * float(sign_side) * (TRACK_WIDTH * 0.5 + 0.08) + Vector3.UP * 0.035
			var outer_b: Vector3 = next_p + next_side * float(sign_side) * (TRACK_WIDTH * 0.5 + 0.92) + Vector3.UP * 0.075
			var stripe_color := Color(0.86, 0.055, 0.045) if int(i / 3) % 2 == 0 else Color(0.94, 0.93, 0.87)
			st.set_color(stripe_color)
			st.set_normal(Vector3.UP)
			st.add_vertex(inner_a)
			st.set_color(stripe_color)
			st.set_normal(Vector3.UP)
			st.add_vertex(outer_a)
			st.set_color(stripe_color)
			st.set_normal(Vector3.UP)
			st.add_vertex(inner_b)
			st.set_color(stripe_color)
			st.set_normal(Vector3.UP)
			st.add_vertex(outer_a)
			st.set_color(stripe_color)
			st.set_normal(Vector3.UP)
			st.add_vertex(outer_b)
			st.set_color(stripe_color)
			st.set_normal(Vector3.UP)
			st.add_vertex(inner_b)
			painted_segments += 1
	if painted_segments > 0:
		var kerb := MeshInstance3D.new()
		kerb.mesh = st.commit()
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.82
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		kerb.material_override = material
		add_child(kerb)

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
	# Clustered race-control, workshop and paddock buildings beyond the circuit.
	_add_building(Vector3(82, 0, 155), Vector3(30, 5.2, 12), Color(0.20, 0.23, 0.26))
	_add_building(Vector3(48, 0, 155), Vector3(22, 4.0, 10), Color(0.62, 0.65, 0.64))
	_add_building(Vector3(108, 0, 165), Vector3(15, 3.6, 12), Color(0.22, 0.25, 0.28))
	_add_building(Vector3(75, 0, 178), Vector3(18, 3.2, 9), Color(0.32, 0.35, 0.36))


func _add_spectator_grandstand() -> void:
	# Small raised spectator stand overlooking the outer section of the circuit.
	var base := Vector3(142.0, 0.0, 12.0)
	for row in range(5):
		var z := base.z + float(row) * 1.65
		var y := 0.48 + float(row) * 0.48
		_box(self, Vector3(base.x, y, z), Vector3(22.0, 0.32, 1.25), Color(0.20, 0.23, 0.26))
		for seat in range(11):
			var x := base.x - 9.8 + float(seat) * 1.96
			var seat_color := Color(0.72, 0.045, 0.035) if seat % 3 == 0 else Color(0.12, 0.16, 0.20)
			_box(self, Vector3(x, y + 0.22, z - 0.12), Vector3(1.65, 0.20, 0.62), seat_color)
	# Canopy, front fascia and steel support columns.
	_box(self, Vector3(base.x, 3.45, base.z + 3.0), Vector3(24.0, 0.22, 11.5), Color(0.13, 0.16, 0.18))
	_box(self, Vector3(base.x, 3.08, base.z - 2.4), Vector3(24.0, 0.46, 0.30), Color(0.78, 0.045, 0.035))
	for x_offset in [-11.0, 0.0, 11.0]:
		_box(self, Vector3(base.x + x_offset, 1.75, base.z + 3.0), Vector3(0.22, 3.4, 0.22), Color(0.42, 0.46, 0.48))
	# Rear access stair and simple perimeter rail.
	_box(self, Vector3(base.x + 12.5, 1.25, base.z + 2.0), Vector3(2.0, 0.18, 7.0), Color(0.32, 0.35, 0.37))
	for z_offset in [0.0, 5.5]:
		_box(self, Vector3(base.x, 2.55, base.z + z_offset), Vector3(23.0, 0.08, 0.08), Color(0.55, 0.58, 0.59))


func _add_building(pos: Vector3, size: Vector3, color: Color) -> void:
	var footprint_radius: float = Vector2(size.x, size.z).length() * 0.5
	var safe_distance: float = TRACK_WIDTH * 0.5 + footprint_radius + 2.0
	if _distance_to_track(pos) < safe_distance:
		push_warning("Skipped paddock building placed too close to the circuit: " + str(pos))
		return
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
		var pos := Vector3(rng.randf_range(-245, 245), 0, rng.randf_range(-190, 190))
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
	var forward: Vector3 = (track_points[1] - track_points[0]).normalized()
	var yaw := atan2(-forward.x, -forward.z)
	return Transform3D(Basis(Vector3.UP, yaw), track_points[0] + Vector3.UP * 0.02)

func _create_kart() -> void:
	kart = KartScript.new()
	kart.name = "SeniorRotaxKart"
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.65, 0.58, 2.65)
	shape_node.shape = shape
	shape_node.position.y = 0.28
	kart.add_child(shape_node)
	kart_visual = Node3D.new()
	kart_visual.name = "KartOnly_Render"
	kart.add_child(kart_visual)
	_build_kart_model()
	driver_visual = Node3D.new()
	driver_visual.name = "DriverOnly_Render"
	kart.add_child(driver_visual)
	_build_driver_model()
	kart.reset_vehicle(_starting_transform())
	add_child(kart)

func _build_kart_model() -> void:
	# Standalone kart render model. Local forward is -Z.
	# The model is assembled from procedural meshes; dimensions are approximate.
	var red := Color(0.78, 0.025, 0.025)
	var deep_red := Color(0.42, 0.018, 0.022)
	var white := Color(0.91, 0.91, 0.85)
	var yellow := Color(0.98, 0.76, 0.035)
	var black := Color(0.025, 0.028, 0.031)
	var metal := Color(0.48, 0.51, 0.53)
	var silver := Color(0.72, 0.74, 0.74)
	var model := kart_visual

	# Exposed tubular chassis rails, front cross-member and rear axle.
	_rod(model, Vector3(-0.43, 0.14, -0.92), Vector3(-0.43, 0.14, 0.88), 0.035, metal)
	_rod(model, Vector3(0.43, 0.14, -0.92), Vector3(0.43, 0.14, 0.88), 0.035, metal)
	_rod(model, Vector3(-0.43, 0.14, -0.92), Vector3(0.43, 0.14, -0.92), 0.035, metal)
	_rod(model, Vector3(-0.43, 0.14, 0.88), Vector3(0.43, 0.14, 0.88), 0.035, metal)
	_rod(model, Vector3(-0.66, 0.16, 0.78), Vector3(0.66, 0.16, 0.78), 0.035, silver)

	# Each wheel is its own pivot so tyre rotation and front steering are visible.
	for side in [-1.0, 1.0]:
		var front_x: float = float(side) * 0.69
		var rear_x: float = float(side) * 0.76
		var front_wheel := Node3D.new()
		front_wheel.name = "FrontWheel_%s" % ("L" if side < 0.0 else "R")
		front_wheel.position = Vector3(front_x, 0.28, -0.66)
		model.add_child(front_wheel)
		wheel_visuals.append(front_wheel)
		front_wheel_visuals.append(front_wheel)
		_add_tire(front_wheel, Vector3.ZERO, 0.205, 0.115, black)
		_add_tyre_sidewall_detail(front_wheel, 0.205, 0.115, side, metal)
		_build_wheel_rim(front_wheel, side, 0.112, 0.255, silver, metal)
		var rear_wheel := Node3D.new()
		rear_wheel.name = "RearWheel_%s" % ("L" if side < 0.0 else "R")
		rear_wheel.position = Vector3(rear_x, 0.31, 0.70)
		model.add_child(rear_wheel)
		wheel_visuals.append(rear_wheel)
		rear_wheel_visuals.append(rear_wheel)
		_add_tire(rear_wheel, Vector3.ZERO, 0.245, 0.155, black)
		_add_tyre_sidewall_detail(rear_wheel, 0.245, 0.155, side, metal)
		_build_wheel_rim(rear_wheel, side, 0.151, 0.30, silver, metal)

		# Front stub axles, steering arms and tie rods.
		_rod(model, Vector3(side * 0.40, 0.20, -0.58), Vector3(side * 0.69, 0.24, -0.66), 0.035, silver)
		_rod(model, Vector3(side * 0.18, 0.20, -0.34), Vector3(side * 0.60, 0.19, -0.50), 0.018, metal)

	# Front bumper loop and rear bumper hoop.
	_rod(model, Vector3(-0.62, 0.20, -1.22), Vector3(-0.49, 0.25, -1.49), 0.042, silver)
	_rod(model, Vector3(-0.49, 0.25, -1.49), Vector3(0.49, 0.25, -1.49), 0.042, silver)
	_rod(model, Vector3(0.49, 0.25, -1.49), Vector3(0.62, 0.20, -1.22), 0.042, silver)
	_rod(model, Vector3(-0.78, 0.25, 0.94), Vector3(-0.78, 0.43, 1.04), 0.045, silver)
	_rod(model, Vector3(-0.78, 0.43, 1.04), Vector3(0.78, 0.43, 1.04), 0.045, silver)
	_rod(model, Vector3(0.78, 0.43, 1.04), Vector3(0.78, 0.25, 0.94), 0.045, silver)

	# Smooth rounded nose cone with circular/elliptical cross-section.
	_add_nose_cone(model)

	# Individually sculpted left and right side pods, with rolled edges and swept ends.
	for side in [-1.0, 1.0]:
		_add_sidepod_shell(model, side, red)
		# Curved inset livery bands follow the pod's outer face rather than floating boxes.
		_add_sidepod_stripe(model, side, 0.355, 0.78, white, 0.026)
		_add_sidepod_stripe(model, side, 0.285, 0.52, yellow, 0.022)
		_add_sidepod_stripe(model, side, 0.225, 0.34, deep_red, 0.018)
		# Dark replaceable rub rail and two visible chassis mounting stays.
		_rod(model, Vector3(side * 0.79, 0.17, -0.22), Vector3(side * 0.79, 0.17, 0.43), 0.035, black)
		# Side-pod front/rear mounting stays.
		_rod(model, Vector3(side * 0.48, 0.16, -0.40), Vector3(side * 0.65, 0.22, -0.36), 0.025, silver)
		_rod(model, Vector3(side * 0.48, 0.16, 0.55), Vector3(side * 0.65, 0.22, 0.48), 0.025, silver)

	# Empty cockpit: the reference photograph shows the kart without a driver.
	# Deep black moulded bucket seat with visible rolled rim and side supports.
	_sphere(model, Vector3(0.0, 0.37, 0.34), Vector3(0.43, 0.15, 0.52), black)
	_sphere(model, Vector3(0.0, 0.57, 0.59), Vector3(0.42, 0.52, 0.18), black)
	_rod(model, Vector3(-0.31, 0.22, 0.38), Vector3(-0.25, 0.48, 0.53), 0.026, metal)
	_rod(model, Vector3(0.31, 0.22, 0.38), Vector3(0.25, 0.48, 0.53), 0.026, metal)
	# Exposed pedal tray and steering support visible in the open cockpit.
	_box(model, Vector3(0.0, 0.19, -0.48), Vector3(0.48, 0.045, 0.36), metal)
	_rod(model, Vector3(-0.19, 0.22, -0.58), Vector3(-0.19, 0.25, -0.83), 0.025, silver)
	_rod(model, Vector3(0.19, 0.22, -0.58), Vector3(0.19, 0.25, -0.83), 0.025, silver)

	# Steering column and independently animated three-spoke kart wheel.
	_rod(model, Vector3(0.0, 0.55, -0.38), Vector3(0.0, 0.77, -0.72), 0.035, metal)
	steering_wheel_visual = Node3D.new()
	steering_wheel_visual.name = "SteeringWheel_Pivot"
	steering_wheel_visual.position = Vector3(0.0, 0.78, -0.74)
	model.add_child(steering_wheel_visual)
	_build_steering_wheel(steering_wheel_visual, black, silver, metal, red, white)

	# Nassau panel rises above the steering wheel, red/white/yellow livery.
	_sphere(model, Vector3(0.0, 0.88, -0.72), Vector3(0.63, 0.10, 0.54), red)
	_sphere(model, Vector3(0.0, 0.945, -0.76), Vector3(0.48, 0.025, 0.43), white)
	_sphere(model, Vector3(0.0, 0.963, -0.79), Vector3(0.36, 0.018, 0.32), red)
	_sphere(model, Vector3(0.0, 0.979, -0.86), Vector3(0.20, 0.014, 0.18), yellow)
	_rod(model, Vector3(-0.32, 0.62, -0.43), Vector3(-0.24, 0.89, -0.67), 0.025, metal)
	_rod(model, Vector3(0.32, 0.62, -0.43), Vector3(0.24, 0.89, -0.67), 0.025, metal)

	_build_rotax_engine(model, metal, silver, black)
	_build_radiator(model, metal, silver, black)



func _add_tyre_sidewall_detail(parent: Node3D, radius: float, half_width: float, side: float, detail_color: Color) -> void:
	# Moulded concentric sidewall ribs and a subtle bead line on the outer face.
	for ring_index in range(2):
		var ring_mesh := TorusMesh.new()
		var ring_radius := radius * (0.77 + float(ring_index) * 0.105)
		ring_mesh.inner_radius = ring_radius - 0.0035
		ring_mesh.outer_radius = ring_radius + 0.0035
		var ring_node := MeshInstance3D.new()
		ring_node.mesh = ring_mesh
		ring_node.rotation.z = PI * 0.5
		ring_node.position = Vector3(side * (half_width * 0.72), 0.0, 0.0)
		ring_node.material_override = _mat(detail_color, 0.72)
		parent.add_child(ring_node)
	# Small moulded witness marks on the tyre shoulder; deliberately low contrast.
	for mark in range(12):
		var a := TAU * float(mark) / 12.0
		var pos := Vector3(side * (half_width * 0.83), cos(a) * radius * 0.96, sin(a) * radius * 0.96)
		_sphere(parent, pos, Vector3(0.003, 0.006, 0.006), detail_color)

func _build_wheel_rim(parent: Node3D, side: float, outer_x: float, diameter: float, alloy: Color, dark_metal: Color) -> void:
	# A real open-spoke rim: recessed barrel, rolled outer lip, six spokes and bearing cap.
	var radius := diameter * 0.5
	_cylinder(parent, Vector3(side * (outer_x - side * 0.006), 0.0, 0.0), Vector3(diameter * 0.80, diameter * 0.80, 0.018), dark_metal, true)
	var lip := TorusMesh.new()
	lip.inner_radius = radius * 0.88
	lip.outer_radius = radius * 0.98
	var lip_node := MeshInstance3D.new()
	lip_node.mesh = lip
	lip_node.rotation.z = PI * 0.5
	lip_node.position = Vector3(side * outer_x, 0.0, 0.0)
	lip_node.material_override = _mat(alloy, 0.28)
	parent.add_child(lip_node)
	for spoke in range(6):
		var a := TAU * float(spoke) / 6.0
		var inner := Vector3(side * (outer_x + side * 0.012), cos(a) * radius * 0.19, sin(a) * radius * 0.19)
		var outer := Vector3(side * (outer_x - side * 0.004), cos(a + 0.10) * radius * 0.84, sin(a + 0.10) * radius * 0.84)
		_rod(parent, inner, outer, maxf(0.009, radius * 0.065), alloy)
	_cylinder(parent, Vector3(side * (outer_x + side * 0.026), 0.0, 0.0), Vector3(diameter * 0.27, diameter * 0.27, 0.035), alloy, true)
	_cylinder(parent, Vector3(side * (outer_x + side * 0.048), 0.0, 0.0), Vector3(diameter * 0.13, diameter * 0.13, 0.018), dark_metal, true)
	for bolt in range(6):
		var a := TAU * float(bolt) / 6.0
		_sphere(parent, Vector3(side * (outer_x + side * 0.03), cos(a) * radius * 0.35, sin(a) * radius * 0.35), Vector3(0.012, 0.012, 0.012), dark_metal)

func _build_steering_wheel(parent: Node3D, black: Color, silver: Color, metal: Color, red: Color, white: Color) -> void:
	# The steering wheel faces the seated driver (towards +Z); orient torus into XY plane.
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.185
	rim_mesh.outer_radius = 0.225
	var rim := MeshInstance3D.new()
	rim.mesh = rim_mesh
	rim.rotation.x = PI * 0.5
	rim.material_override = _mat(black, 0.82)
	parent.add_child(rim)
	# Soft grip bulges at the hands' 9 and 3 o'clock positions.
	for side in [-1.0, 1.0]:
		_sphere(parent, Vector3(side * 0.205, 0.0, 0.0), Vector3(0.055, 0.085, 0.045), black)
		for groove in range(5):
			var gy := -0.055 + float(groove) * 0.027
			_rod(parent, Vector3(side * 0.245, gy, -0.008), Vector3(side * 0.245, gy, 0.008), 0.004, metal)
	# Machined three-spoke centre and broad lower arms.
	_rod(parent, Vector3(0.0, 0.0, 0.012), Vector3(0.0, 0.155, 0.012), 0.022, silver)
	_rod(parent, Vector3(0.0, 0.0, 0.012), Vector3(-0.145, -0.105, 0.012), 0.026, silver)
	_rod(parent, Vector3(0.0, 0.0, 0.012), Vector3(0.145, -0.105, 0.012), 0.026, silver)
	_sphere(parent, Vector3(0.0, 0.0, 0.035), Vector3(0.095, 0.095, 0.045), black)
	_cylinder(parent, Vector3(0.0, 0.0, 0.065), Vector3(0.105, 0.105, 0.018), red)
	_sphere(parent, Vector3(0.0, 0.0, 0.077), Vector3(0.025, 0.025, 0.008), white)
	for side in [-1.0, 1.0]:
		_sphere(parent, Vector3(side * 0.065, -0.055, 0.035), Vector3(0.009, 0.009, 0.008), metal)
	# Rear boss and steering-column coupling.
	_cylinder(parent, Vector3(0.0, 0.0, -0.055), Vector3(0.075, 0.075, 0.07), metal)

func _add_tire(parent: Node3D, center: Vector3, major_radius: float, half_width: float, color: Color) -> void:
	# Smooth toroidal tyre mesh: rounded shoulders, curved sidewalls and a broad tread.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around := 48
	var profile := 16
	for i in range(around + 1):
		var a := TAU * float(i) / float(around)
		for j in range(profile + 1):
			var b := TAU * float(j) / float(profile)
			var x := sin(b) * half_width
			var radius := major_radius + cos(b) * minf(half_width * 0.72, major_radius * 0.48)
			var y := cos(a) * radius
			var z := sin(a) * radius
			st.add_vertex(center + Vector3(x, y, z))
	for i in range(around):
		for j in range(profile):
			var a := i * (profile + 1) + j
			var b := a + profile + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(b + 1)
	st.generate_normals()
	var tyre := MeshInstance3D.new()
	tyre.mesh = st.commit()
	tyre.material_override = _mat(color, 0.96)
	parent.add_child(tyre)

func _add_sidepod_shell(parent: Node3D, side: float, color: Color) -> void:
	# Lofted moulded sidepod: narrow at the nose, full at the wheel arch, tapered at rear.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := 28
	var around := 32
	for i in range(sections + 1):
		var t := float(i) / float(sections)
		var z := lerpf(-0.43, 0.57, t)
		var envelope := pow(maxf(0.015, sin(PI * (0.08 + t * 0.84))), 0.42)
		var width := (0.245 + 0.045 * sin(t * PI)) * envelope
		var height := (0.19 + 0.025 * sin(t * PI)) * envelope
		var center_x := side * (0.62 + 0.035 * sin(t * PI))
		var center_y := 0.285 + 0.025 * sin(t * PI)
		for j in range(around + 1):
			var a := TAU * float(j) / float(around)
			var x := center_x + side * width * cos(a)
			var y := center_y + height * sin(a)
			st.add_vertex(Vector3(x, y, z))
	for i in range(sections):
		for j in range(around):
			var a := i * (around + 1) + j
			var b := a + around + 1
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b)
			st.add_index(a + 1)
			st.add_index(b + 1)
			st.add_index(b)
	st.generate_normals()
	var pod := MeshInstance3D.new()
	pod.mesh = st.commit()
	var material := _mat(color, 0.31)
	material.metallic = 0.025
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	pod.material_override = material
	parent.add_child(pod)

func _add_sidepod_stripe(parent: Node3D, side: float, y: float, length: float, color: Color, radius: float) -> void:
	# Thin raised livery line running along the visible outer side of the moulding.
	var z0 := -0.38
	var z1 := z0 + length
	var x := side * 0.855
	_rod(parent, Vector3(x, y, z0), Vector3(x, y, z1), radius, color)

func _add_nose_cone(parent: Node3D) -> void:
	# Rounded Nassau/nose assembly: circular leading profile, smooth shoulders,
	# broad rear section and a closed front cap. Forward is local -Z.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 32
	var sides := 48
	for ring in range(rings):
		var t := float(ring) / float(rings - 1)
		var z := lerpf(-1.48, -0.42, t)
		var eased := smoothstep(0.0, 1.0, t)
		var rx := lerpf(0.13, 0.455, eased) * (1.0 - 0.08 * t)
		var ry := lerpf(0.105, 0.245, eased) * (1.0 - 0.05 * t)
		# A slight shoulder taper at the rear blends into the steering column/Nassau panel.
		var shoulder := 1.0 - 0.10 * smoothstep(0.82, 1.0, t)
		rx *= shoulder
		ry *= shoulder
		var cy := 0.245 + 0.035 * sin(t * PI)
		for side in range(sides):
			var angle := TAU * float(side) / float(sides)
			var x := cos(angle) * rx
			var y := cy + sin(angle) * ry
			var colour := Color(0.78, 0.025, 0.025)
			if t > 0.24 and t < 0.29:
				colour = Color(0.91, 0.91, 0.85)
			elif t > 0.31 and t < 0.35:
				colour = Color(0.98, 0.76, 0.035)
			st.set_color(colour)
			st.add_vertex(Vector3(x, y, z))
	for ring in range(rings - 1):
		for side in range(sides):
			var next_side := (side + 1) % sides
			var a := ring * sides + side
			var b := ring * sides + next_side
			var c := (ring + 1) * sides + side
			var d := (ring + 1) * sides + next_side
			st.add_index(a); st.add_index(c); st.add_index(b)
			st.add_index(b); st.add_index(c); st.add_index(d)
	# Close the circular nose tip and the rear transition so no hollow rim is visible.
	var front_center: int = rings * sides
	st.set_color(Color(0.78, 0.025, 0.025))
	st.add_vertex(Vector3(0.0, 0.245, -1.48))
	for side in range(sides):
		var next_side := (side + 1) % sides
		st.add_index(front_center); st.add_index(next_side); st.add_index(side)
	var rear_center: int = front_center + 1
	st.set_color(Color(0.78, 0.025, 0.025))
	st.add_vertex(Vector3(0.0, 0.245, -0.42))
	var rear_base := (rings - 1) * sides
	for side in range(sides):
		var next_side := (side + 1) % sides
		st.add_index(rear_center); st.add_index(rear_base + side); st.add_index(rear_base + next_side)
	st.generate_normals()
	var nose := MeshInstance3D.new()
	nose.mesh = st.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.34
	material.metallic = 0.025
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	nose.material_override = material
	parent.add_child(nose)

func _build_rotax_engine(parent: Node3D, metal: Color, silver: Color, black: Color) -> void:
	# Detailed visual approximation of a Rotax MAX 125 liquid-cooled engine.
	# Crankcase, gearbox cover, cylinder barrel and finned cylinder head.
	_box(parent, Vector3(0.43, 0.43, 0.63), Vector3(0.42, 0.38, 0.46), Color(0.24, 0.27, 0.29))
	_cylinder(parent, Vector3(0.43, 0.46, 0.43), Vector3(0.34, 0.34, 0.22), Color(0.36, 0.38, 0.39))
	_cylinder(parent, Vector3(0.43, 0.69, 0.43), Vector3(0.32, 0.35, 0.25), Color(0.48, 0.50, 0.51))
	for fin in range(7):
		_box(parent, Vector3(0.43, 0.59 + float(fin) * 0.045, 0.43), Vector3(0.39, 0.018, 0.30), silver)
	# Head cap, spark plug and HT lead.
	_cylinder(parent, Vector3(0.43, 0.88, 0.43), Vector3(0.13, 0.13, 0.12), black)
	_rod(parent, Vector3(0.43, 0.91, 0.43), Vector3(0.51, 1.02, 0.50), 0.025, Color(0.08, 0.10, 0.12))
	# Intake manifold, carburettor body and airbox.
	_rod(parent, Vector3(0.23, 0.48, 0.48), Vector3(0.10, 0.48, 0.30), 0.075, metal)
	_cylinder(parent, Vector3(0.06, 0.48, 0.28), Vector3(0.17, 0.17, 0.24), silver)
	_box(parent, Vector3(0.05, 0.62, 0.19), Vector3(0.28, 0.24, 0.28), black)
	# Exhaust header sweeps down and rearward into expansion chamber and silencer.
	_rod(parent, Vector3(0.58, 0.48, 0.53), Vector3(0.72, 0.34, 0.68), 0.055, silver)
	_sphere(parent, Vector3(0.78, 0.29, 0.79), Vector3(0.24, 0.17, 0.39), metal)
	_rod(parent, Vector3(0.79, 0.29, 0.91), Vector3(0.82, 0.27, 1.12), 0.055, silver)
	_cylinder(parent, Vector3(0.82, 0.27, 1.16), Vector3(0.13, 0.13, 0.36), black)
	# Starter housing, clutch cover bolts and visible fasteners.
	_cylinder(parent, Vector3(0.66, 0.43, 0.57), Vector3(0.25, 0.25, 0.10), silver, true)
	for i in range(6):
		var a := TAU * float(i) / 6.0
		_sphere(parent, Vector3(0.66, 0.43 + cos(a) * 0.095, 0.57 + sin(a) * 0.095), Vector3(0.035, 0.035, 0.035), black)
	# Rear sprocket and chain run on the drive side.
	_cylinder(parent, Vector3(0.76, 0.31, 0.70), Vector3(0.30, 0.30, 0.045), silver, true)
	_rod(parent, Vector3(0.76, 0.20, 0.55), Vector3(0.76, 0.20, 0.93), 0.018, black)
	_rod(parent, Vector3(0.76, 0.20, 0.93), Vector3(0.76, 0.20, 0.55), 0.018, black)
	# Rear-only hydraulic brake hardware: ventilated steel disc, carrier and caliper.
	_cylinder(parent, Vector3(0.79, 0.31, 0.70), Vector3(0.37, 0.37, 0.035), silver, true)
	_cylinder(parent, Vector3(0.80, 0.31, 0.70), Vector3(0.18, 0.18, 0.045), metal, true)
	_box(parent, Vector3(0.82, 0.48, 0.70), Vector3(0.12, 0.18, 0.17), Color(0.66, 0.67, 0.65))
	for hole in range(10):
		var hole_angle := TAU * float(hole) / 10.0
		_sphere(parent, Vector3(0.812, 0.31 + cos(hole_angle) * 0.145, 0.70 + sin(hole_angle) * 0.145), Vector3(0.012, 0.018, 0.018), black)
	# Engine mount plates.
	_box(parent, Vector3(0.45, 0.20, 0.60), Vector3(0.48, 0.07, 0.48), metal)

func _build_radiator(parent: Node3D, metal: Color, silver: Color, black: Color) -> void:
	# Tall side-mounted Rotax-style water radiator with end tanks and dense cooling fins.
	_box(parent, Vector3(-0.49, 0.60, 0.22), Vector3(0.12, 0.62, 0.48), Color(0.20, 0.23, 0.25))
	_box(parent, Vector3(-0.49, 0.91, 0.22), Vector3(0.17, 0.08, 0.53), silver)
	_box(parent, Vector3(-0.49, 0.29, 0.22), Vector3(0.17, 0.08, 0.53), silver)
	for fin in range(17):
		var z := 0.22 - 0.225 + float(fin) * 0.028
		_box(parent, Vector3(-0.56, 0.60, z), Vector3(0.025, 0.53, 0.012), Color(0.57, 0.60, 0.61))
	# Radiator side rails, filler neck and cap.
	_rod(parent, Vector3(-0.59, 0.30, -0.02), Vector3(-0.59, 0.90, -0.02), 0.025, metal)
	_rod(parent, Vector3(-0.59, 0.30, 0.46), Vector3(-0.59, 0.90, 0.46), 0.025, metal)
	_cylinder(parent, Vector3(-0.49, 0.99, 0.22), Vector3(0.13, 0.13, 0.06), silver)
	# Coolant hoses run from radiator to engine.
	_rod(parent, Vector3(-0.49, 0.30, 0.18), Vector3(-0.22, 0.32, 0.38), 0.035, black)
	_rod(parent, Vector3(-0.49, 0.90, 0.26), Vector3(-0.18, 0.76, 0.43), 0.035, black)
	# Mounting brackets and rubber isolators.
	_rod(parent, Vector3(-0.48, 0.40, 0.22), Vector3(-0.72, 0.33, 0.22), 0.025, silver)
	_rod(parent, Vector3(-0.48, 0.80, 0.22), Vector3(-0.72, 0.88, 0.22), 0.025, silver)

func _build_driver_model() -> void:
	# Separate, independently renderable seated driver assembly.
	var d := driver_visual
	var suit := Color(0.72, 0.035, 0.025)
	var suit_dark := Color(0.12, 0.13, 0.15)
	var white := Color(0.90, 0.90, 0.85)
	var visor := Color(0.035, 0.075, 0.10)
	var black := Color(0.025, 0.028, 0.031)
	var silver := Color(0.72, 0.74, 0.74)
	# Seated torso, shoulders and padded suit panels.
	_sphere(d, Vector3(0.0, 0.68, 0.34), Vector3(0.48, 0.52, 0.34), suit)
	_sphere(d, Vector3(0.0, 0.87, 0.31), Vector3(0.58, 0.22, 0.32), suit)
	_sphere(d, Vector3(0.0, 0.47, 0.48), Vector3(0.43, 0.20, 0.34), suit_dark)
	# White shoulder stripes and chest panel.
	_box(d, Vector3(-0.22, 0.87, 0.13), Vector3(0.075, 0.28, 0.025), white)
	_box(d, Vector3(0.22, 0.87, 0.13), Vector3(0.075, 0.28, 0.025), white)
	_box(d, Vector3(0.0, 0.76, 0.145), Vector3(0.23, 0.18, 0.025), suit_dark)
	# Arms reach forward to the wheel, with articulated upper arms, forearms and gloves.
	for side in [-1.0, 1.0]:
		_rod(d, Vector3(side * 0.22, 0.82, 0.27), Vector3(side * 0.36, 0.72, -0.02), 0.105, suit)
		_sphere(d, Vector3(side * 0.36, 0.72, -0.02), Vector3(0.20, 0.20, 0.20), suit_dark)
		_rod(d, Vector3(side * 0.36, 0.72, -0.02), Vector3(side * 0.18, 0.78, -0.46), 0.085, suit)
		_sphere(d, Vector3(side * 0.18, 0.78, -0.49), Vector3(0.15, 0.12, 0.14), suit_dark)
		_sphere(d, Vector3(side * 0.18, 0.78, -0.56), Vector3(0.14, 0.10, 0.12), black)
	# Legs are bent forward in the seated driving position, with boots and knee panels.
	for side in [-1.0, 1.0]:
		_sphere(d, Vector3(side * 0.17, 0.40, 0.40), Vector3(0.23, 0.20, 0.36), suit)
		_rod(d, Vector3(side * 0.17, 0.39, 0.27), Vector3(side * 0.17, 0.28, -0.38), 0.105, suit)
		_sphere(d, Vector3(side * 0.17, 0.23, -0.48), Vector3(0.19, 0.13, 0.32), suit_dark)
		_box(d, Vector3(side * 0.17, 0.46, 0.22), Vector3(0.18, 0.045, 0.12), white)
	# Suit tailoring: raised shoulder seams, forearm panels, knee protection and boot details.
	for side in [-1.0, 1.0]:
		_rod(d, Vector3(side * 0.34, 0.91, 0.22), Vector3(side * 0.40, 0.76, -0.02), 0.018, white)
		_box(d, Vector3(side * 0.405, 0.71, -0.02), Vector3(0.035, 0.13, 0.14), suit_dark)
		_sphere(d, Vector3(side * 0.17, 0.43, 0.19), Vector3(0.20, 0.15, 0.10), suit_dark)
		_rod(d, Vector3(side * 0.17, 0.29, -0.56), Vector3(side * 0.17, 0.25, -0.68), 0.035, white)
		# Glove cuff and individual knuckle pads.
		_rod(d, Vector3(side * 0.18, 0.78, -0.43), Vector3(side * 0.18, 0.78, -0.51), 0.075, white)
		for knuckle in range(3):
			_sphere(d, Vector3(side * (0.13 + float(knuckle) * 0.05), 0.82, -0.57), Vector3(0.035, 0.025, 0.035), suit_dark)
	# Central chest zip, collar and waist seam.
	_rod(d, Vector3(0.0, 0.94, 0.145), Vector3(0.0, 0.70, 0.145), 0.012, silver)
	_rod(d, Vector3(-0.30, 0.57, 0.20), Vector3(0.30, 0.57, 0.20), 0.014, white)
	_torus(d, Vector3(0.0, 0.94, 0.27), 0.16, 0.018, suit_dark)
	# A single continuous full-face helmet shell, with separate visor and chin assembly.
	_build_full_face_helmet(d, white, visor, black, silver, suit_dark)

	_rod(d, Vector3(-0.30, 1.075, 0.02), Vector3(0.30, 1.075, 0.02), 0.014, suit_dark)
	# Separate safety harness over the suit.
	_rod(d, Vector3(-0.19, 0.91, 0.12), Vector3(0.0, 0.53, 0.18), 0.035, white)
	_rod(d, Vector3(0.19, 0.91, 0.12), Vector3(0.0, 0.53, 0.18), 0.035, white)
	_box(d, Vector3(0.0, 0.70, 0.10), Vector3(0.10, 0.09, 0.035), silver)


func _build_full_face_helmet(parent: Node3D, shell_color: Color, visor_color: Color, black: Color, silver: Color, accent: Color) -> void:
	# Parametric shell: horizontal sections create a rounded crown and tapered jaw.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := 28
	var around := 48
	for i in range(sections + 1):
		var t := float(i) / float(sections)
		var y := lerpf(0.99, 1.665, t)
		var profile := sqrt(maxf(0.001, 1.0 - pow((t - 0.52) / 0.56, 2.0)))
		var jaw_taper := lerpf(0.79, 1.0, smoothstep(0.0, 0.48, t))
		var rx := 0.365 * profile * jaw_taper
		var rz := 0.355 * profile
		var centre_z := 0.19 + 0.035 * (1.0 - t)
		for j in range(around + 1):
			var a := TAU * float(j) / float(around)
			var x := cos(a) * rx
			var z := centre_z + sin(a) * rz
			st.add_vertex(Vector3(x, y, z))
	for i in range(sections):
		for j in range(around):
			var a := i * (around + 1) + j
			var b := a + around + 1
			st.add_index(a); st.add_index(a + 1); st.add_index(b)
			st.add_index(a + 1); st.add_index(b + 1); st.add_index(b)
	st.generate_normals()
	var shell := MeshInstance3D.new()
	shell.mesh = st.commit()
	var shell_mat := _mat(shell_color, 0.24)
	shell_mat.metallic = 0.12
	shell_mat.clearcoat_enabled = true
	shell_mat.clearcoat = 0.72
	shell_mat.clearcoat_roughness = 0.16
	shell.material_override = shell_mat
	parent.add_child(shell)
	# Lower chin guard overlaps the shell opening to fully enclose the driver's jaw.
	_sphere(parent, Vector3(0.0, 1.075, -0.075), Vector3(0.285, 0.135, 0.245), shell_color)
	_sphere(parent, Vector3(0.0, 1.015, -0.185), Vector3(0.245, 0.075, 0.12), accent)
	# Dark rubber visor aperture and curved, slightly mirrored shield.
	var visor_st := SurfaceTool.new()
	visor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 28
	var ny := 10
	for iy in range(ny + 1):
		var v := float(iy) / float(ny)
		var y := lerpf(1.205, 1.405, v)
		for ix in range(nx + 1):
			var u := float(ix) / float(nx) * 2.0 - 1.0
			var x := u * 0.315 * sqrt(maxf(0.0, 1.0 - pow((v - 0.5) * 0.22, 2.0)))
			var z := -0.105 - 0.118 * (1.0 - u * u) + 0.012 * absf(v - 0.5)
			visor_st.add_vertex(Vector3(x, y, z))
	for iy in range(ny):
		for ix in range(nx):
			var a := iy * (nx + 1) + ix
			var b := a + nx + 1
			visor_st.add_index(a); visor_st.add_index(b); visor_st.add_index(a + 1)
			visor_st.add_index(a + 1); visor_st.add_index(b); visor_st.add_index(b + 1)
	visor_st.generate_normals()
	var visor_mesh := MeshInstance3D.new()
	visor_mesh.mesh = visor_st.commit()
	var visor_mat := _mat(visor_color, 0.12)
	visor_mat.metallic = 0.52
	visor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	visor_mat.albedo_color.a = 0.90
	visor_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	visor_mesh.material_override = visor_mat
	parent.add_child(visor_mesh)
	# Visor perimeter seal, top brow, side hinges and locking hardware.
	_rod(parent, Vector3(-0.30, 1.414, -0.115), Vector3(0.30, 1.414, -0.115), 0.014, black)
	for side in [-1.0, 1.0]:
		_sphere(parent, Vector3(side * 0.337, 1.285, 0.035), Vector3(0.045, 0.055, 0.045), accent)
		_cylinder(parent, Vector3(side * 0.365, 1.285, 0.025), Vector3(0.055, 0.055, 0.025), silver)
		_sphere(parent, Vector3(side * 0.381, 1.285, 0.025), Vector3(0.018, 0.018, 0.012), black)
		# Lower side jaw vent and shell intake.
		_box(parent, Vector3(side * 0.245, 1.105, -0.185), Vector3(0.045, 0.035, 0.018), black)
	# Crown centre stripe and rear extraction vents.
	_rod(parent, Vector3(0.0, 1.655, 0.20), Vector3(0.0, 1.56, -0.015), 0.025, accent)
	for vent in range(3):
		_box(parent, Vector3(-0.075 + float(vent) * 0.075, 1.585, 0.48), Vector3(0.032, 0.012, 0.065), black)
	# Rear spoiler lip, kept low and integrated with the shell profile.
	_box(parent, Vector3(0.0, 1.48, 0.515), Vector3(0.42, 0.045, 0.09), accent)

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
	if wheel:
		# size = (diameter, diameter, axial thickness); cylinder axis is X.
		mesh.top_radius = size.x * 0.5
		mesh.bottom_radius = size.x * 0.5
		mesh.height = size.z
		node.scale = Vector3.ONE
		node.rotation.z = PI * 0.5
	else:
		node.scale = size
	node.mesh = mesh
	node.position = pos
	node.material_override = _mat(color, 0.9)
	parent.add_child(node)

func _torus(parent: Node3D, pos: Vector3, radius: float, thickness: float, color: Color) -> void:
	var node := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	node.mesh = mesh
	node.position = pos
	node.material_override = _mat(color)
	parent.add_child(node)

func _update_kart_visuals() -> void:
	var target_roll: float = clampf(-kart.lateral_g * 0.012 - kart.oversteer_amount * 0.018, -0.055, 0.055)
	var target_pitch: float = clampf(kart.longitudinal_g * 0.010, -0.035, 0.035)
	_visual_roll = lerpf(_visual_roll, target_roll, 1.0 - exp(-8.0 * get_process_delta_time()))
	_visual_pitch = lerpf(_visual_pitch, target_pitch, 1.0 - exp(-7.0 * get_process_delta_time()))
	kart_visual.rotation.z = _visual_roll
	kart_visual.rotation.x = _visual_pitch
	if steering_wheel_visual != null:
		steering_wheel_visual.rotation.z = -kart.steering_visual * 0.72
	for wheel in wheel_visuals:
		wheel.rotation.x = kart.wheel_spin
	for wheel in front_wheel_visuals:
		wheel.rotation.y = kart.steering_visual * 0.72

func _create_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 62.0
	camera.near = 0.08
	camera.far = 1200.0
	add_child(camera)
	camera.global_position = kart.global_position + Vector3(0, 2.7, 5.8)

func _update_camera(delta: float) -> void:
	var forward: Vector3 = -kart.global_basis.z
	var speed_factor := clampf(kart.speed_mps / 32.0, 0.0, 1.0)
	var orbit := Basis(Vector3.UP, camera_yaw_offset)
	var camera_forward := orbit * forward
	var follow_distance := lerpf(4.8, 6.4, speed_factor)
	var follow_height := lerpf(1.95, 2.55, speed_factor) + camera_height_offset
	var predicted_position: Vector3 = kart.global_position + kart.velocity * 0.10
	var target: Vector3 = predicted_position - camera_forward * follow_distance + Vector3.UP * follow_height
	# High-response damped follow prevents the kart outrunning the camera at speed.
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-18.0 * delta))
	var look_ahead: Vector3 = predicted_position + forward * (1.8 + speed_factor * 2.2) + Vector3.UP * 0.42
	camera.look_at(look_ahead)
	var target_fov := 61.0 + speed_factor * 5.0
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-4.0 * delta))
	var camera_roll: float = -kart.steer_input * speed_factor * 0.012
	camera.rotation.z = lerpf(camera.rotation.z, camera_roll, 1.0 - exp(-5.0 * delta))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F8:
			_toggle_telemetry()
		elif event.keycode == KEY_Q:
			camera_yaw_offset = clampf(camera_yaw_offset - deg_to_rad(5.0), deg_to_rad(-45.0), deg_to_rad(45.0))
		elif event.keycode == KEY_E:
			camera_yaw_offset = clampf(camera_yaw_offset + deg_to_rad(5.0), deg_to_rad(-45.0), deg_to_rad(45.0))
		elif event.keycode == KEY_PAGEUP:
			camera_height_offset = clampf(camera_height_offset + 0.25, -1.0, 2.0)
		elif event.keycode == KEY_PAGEDOWN:
			camera_height_offset = clampf(camera_height_offset - 0.25, -1.0, 2.0)
		elif event.keycode == KEY_HOME:
			camera_yaw_offset = 0.0
			camera_height_offset = 0.0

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
	lap_label = _label(left_col, "LAP  0   00:00.000", 14)
	best_lap_label = _label(left_col, "BEST  --:--.---", 13)
	telemetry_label = _label(left_col, "TELEMETRY  OFF  [F8]", 12)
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
	controls.text = "W / ↑ THROTTLE     S / ↓ BRAKE\nA / ← LEFT       D / → RIGHT       R RESET\nQ/E CAMERA ANGLE   PGUP/PGDN HEIGHT   HOME RESET CAM\nF8 TELEMETRY RECORD   1 KART   2 DRIVER   3 BOTH"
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
	lap_label.text = "LAP %02d   %02d:%02d.%03d" % [lap_count + 1, int(lap_elapsed) / 60, int(lap_elapsed) % 60, int(fmod(lap_elapsed, 1.0) * 1000.0)]
	if best_lap > 0.0:
		best_lap_label.text = "BEST  %02d:%02d.%03d" % [int(best_lap) / 60, int(best_lap) % 60, int(fmod(best_lap, 1.0) * 1000.0)]
	telemetry_label.text = "TELEMETRY  REC  [F8]" if telemetry_active else "TELEMETRY  OFF  [F8]"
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
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void fragment() {
	vec2 p = world_pos.xz;
	float broad = value_noise(p * 0.42);
	float fine = value_noise(p * 5.5);
	float grain = hash21(floor(p * 34.0));
	float fleck = hash21(floor(p * 92.0));
	float variation = (broad - 0.5) * 0.105 + (fine - 0.5) * 0.052 + (grain - 0.5) * 0.026 + (fleck - 0.5) * 0.012;
	float aggregate = value_noise(p * 18.0);
	vec3 asphalt_a = vec3(0.043, 0.047, 0.052);
	vec3 asphalt_b = vec3(0.092, 0.096, 0.101);
	ALBEDO = mix(asphalt_a, asphalt_b, clamp(0.44 + variation, 0.0, 1.0));
	ROUGHNESS = clamp(0.91 + (aggregate - 0.5) * 0.075 + (grain - 0.5) * 0.025, 0.84, 0.98);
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
float smooth_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
void fragment() {
	vec2 p = world_pos.xz;
	float field = smooth_noise(p * 0.16);
	float patch = smooth_noise(p * 0.72);
	float blades = smooth_noise(p * vec2(3.5, 13.0));
	float fine = hash21(floor(p * 31.0));
	float streak = smoothstep(0.60, 0.92, sin(p.x * 17.0 + patch * 8.0) * 0.5 + 0.5);
	float v = (field - 0.5) * 0.15 + (patch - 0.5) * 0.105 + (blades - 0.5) * 0.055 + (fine - 0.5) * 0.022 + streak * 0.018;
	vec3 base = mix(vec3(0.070, 0.118, 0.052), vec3(0.135, 0.185, 0.082), clamp(0.48 + v, 0.0, 1.0));
	ALBEDO = base;
	ROUGHNESS = 0.96;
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
	# Armco-style rails on exposed sections, backed by upright tyre stacks at
	# the corner impact zones rather than one continuous wall of grey boxes.
	for side_sign in [-1.0, 1.0]:
		for i in range(0, track_points.size(), 7):
			var p := track_points[i]
			var prev_dir := (p - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
			var next_dir := (track_points[(i + 1) % track_points.size()] - p).normalized()
			var tangent := (prev_dir + next_dir).normalized()
			var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x) * side_sign
			var turn := absf(atan2(prev_dir.cross(next_dir).y, prev_dir.dot(next_dir)))
			var barrier_pos := p + side * (TRACK_WIDTH * 0.5 + 10.2)
			if turn > 0.012:
				for tyre_index in range(4):
					var along := (float(tyre_index) - 1.5) * 0.82
					var tyre_pos := barrier_pos + tangent * along
					_add_upright_tyre(tyre_pos + Vector3.UP * 0.38, side)
					_add_upright_tyre(tyre_pos + Vector3.UP * 0.72, side)
			else:
				var rail := MeshInstance3D.new()
				var rail_mesh := BoxMesh.new()
				rail_mesh.size = Vector3(0.22, 0.42, 9.8)
				rail.mesh = rail_mesh
				rail.position = barrier_pos + Vector3.UP * 0.50
				rail.rotation.y = atan2(tangent.x, tangent.z)
				rail.material_override = _mat(Color(0.58, 0.62, 0.64), 0.56)
				add_child(rail)

func _add_upright_tyre(pos: Vector3, outward: Vector3) -> void:
	var tyre := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.27
	mesh.outer_radius = 0.43
	tyre.mesh = mesh
	tyre.position = pos
	tyre.rotation.y = atan2(outward.x, outward.z)
	tyre.material_override = _mat(Color(0.018, 0.020, 0.022), 0.98)
	add_child(tyre)

func _add_perimeter_fence() -> void:
	for side_sign in [-1.0, 1.0]:
		for i in range(0, track_points.size(), 10):
			var p := track_points[i]
			var tangent := (track_points[(i + 1) % track_points.size()] - track_points[(i - 1 + track_points.size()) % track_points.size()]).normalized()
			var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x) * side_sign
			var post_pos := p + side * 19.0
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
		var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x)
		var post_pos := p + side * 14.0
		_box(self, post_pos + Vector3.UP * 0.38, Vector3(1.0, 0.76, 0.85), Color(0.88, 0.72, 0.12))
		_box(self, post_pos + Vector3.UP * 1.08, Vector3(0.82, 0.52, 0.08), Color(0.10, 0.13, 0.15))
		_box(self, post_pos + Vector3.UP * 1.10 + Vector3(0.0, 0.0, -0.052), Vector3(0.18, 0.34, 0.025), Color(0.95, 0.82, 0.10))
		_box(self, post_pos + Vector3.UP * 1.10 + Vector3(0.20, 0.0, -0.052), Vector3(0.18, 0.34, 0.025), Color(0.88, 0.12, 0.08))

func _add_pit_lane_and_garage_detail() -> void:
	# A compact fictional pit lane beside the start/finish straight.
	var lane := MeshInstance3D.new()
	var lane_mesh := BoxMesh.new()
	lane_mesh.size = Vector3(118.0, 0.045, 4.0)
	lane.mesh = lane_mesh
	lane.position = Vector3(28.0, 0.012, 126.0)
	lane.material_override = _mat(Color(0.055, 0.060, 0.065), 0.96)
	add_child(lane)
	_box(self, Vector3(28.0, 0.045, 124.08), Vector3(118.0, 0.025, 0.09), Color(0.92, 0.92, 0.86))
	_box(self, Vector3(28.0, 0.045, 127.92), Vector3(118.0, 0.025, 0.09), Color(0.92, 0.92, 0.86))
	# Individual pit boxes and a broken centre line.
	for i in range(5):
		var x := -18.0 + float(i) * 18.0
		_box(self, Vector3(x, 0.052, 126.0), Vector3(12.0, 0.018, 2.15), Color(0.78, 0.79, 0.76))
		_box(self, Vector3(x, 0.066, 126.0), Vector3(0.045, 0.018, 2.0), Color(0.10, 0.12, 0.14))
	# Three garage doors, glazed office strip, roof fascia and sign band.
	for x in [145.0, 166.0, 187.0]:
		_box(self, Vector3(x, 1.52, -105.5), Vector3(3.35, 2.25, 0.075), Color(0.12, 0.15, 0.17))
		for slat in range(7):
			_box(self, Vector3(x, 0.60 + float(slat) * 0.29, -105.55), Vector3(3.15, 0.035, 0.025), Color(0.48, 0.52, 0.54))
		_box(self, Vector3(x, 3.35, -105.5), Vector3(3.35, 0.52, 0.08), Color(0.16, 0.20, 0.23))
	_box(self, Vector3(166.0, 4.00, -105.5), Vector3(17.5, 0.28, 0.18), Color(0.82, 0.08, 0.045))
	_box(self, Vector3(166.0, 4.22, -105.5), Vector3(17.8, 0.10, 0.22), Color(0.10, 0.12, 0.14))
	# Office windows on the pale secondary building.
	for x in [-2.0, 2.0, 6.0]:
		_box(self, Vector3(x + 150.0, 2.15, -106.0), Vector3(2.2, 1.0, 0.045), Color(0.10, 0.20, 0.27))
		_box(self, Vector3(x + 150.0, 2.15, -106.04), Vector3(0.045, 1.05, 0.04), Color(0.72, 0.75, 0.74))
