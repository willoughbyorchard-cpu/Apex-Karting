extends Control

const GAME_SCENE := "res://scenes/main.tscn"
const TRACK_DATA := "res://data/whilton_international_centerline.csv"
const BG := Color(0.025, 0.032, 0.041)
const PANEL := Color(0.055, 0.067, 0.081)
const PANEL_LIGHT := Color(0.078, 0.092, 0.108)
const TEXT := Color(0.91, 0.93, 0.95)
const MUTED := Color(0.49, 0.55, 0.61)
const RED := Color(0.91, 0.16, 0.12)

var status_label: Label
var overlay: Control

class CircuitPreview extends Control:
	var points: PackedVector2Array = PackedVector2Array()
	func _ready() -> void:
		var file := FileAccess.open("res://data/whilton_international_centerline.csv", FileAccess.READ)
		if file == null: return
		file.get_line()
		var raw := PackedVector2Array()
		var min_x := INF; var max_x := -INF; var min_y := INF; var max_y := -INF
		while not file.eof_reached():
			var row := file.get_line().strip_edges().split(",")
			if row.size() != 2: continue
			var p := Vector2(row[0].to_float(), row[1].to_float())
			raw.append(p); min_x = minf(min_x, p.x); max_x = maxf(max_x, p.x); min_y = minf(min_y, p.y); max_y = maxf(max_y, p.y)
		file.close()
		var scale_factor := minf((size.x - 72.0) / maxf(max_x - min_x, 1.0), (size.y - 72.0) / maxf(max_y - min_y, 1.0))
		for p in raw:
			points.append(Vector2((p.x - min_x) * scale_factor, (p.y - min_y) * scale_factor))
		var bounds := Vector2((max_x - min_x) * scale_factor, (max_y - min_y) * scale_factor)
		var offset := (size - bounds) * 0.5
		for i in range(points.size()): points[i] += offset
		queue_redraw()
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and is_node_ready():
			points.clear(); _ready()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.055, 0.068), true)
		for x in range(0, int(size.x), 32): draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.025), 1.0)
		for y in range(0, int(size.y), 32): draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.025), 1.0)
		if points.size() > 2:
			draw_polyline(points, Color(0.005, 0.008, 0.012), 17.0, true)
			draw_polyline(points, Color(0.42, 0.46, 0.50), 11.0, true)
			draw_polyline(points, Color(0.80, 0.83, 0.85), 7.0, true)
			draw_circle(points[0], 5.0, RED)
			draw_circle(points[0], 2.0, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(18, size.y - 16), "WHILTON MILL  /  INTERNATIONAL", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MUTED)

func _ready() -> void:
	_build_home()

func _build_home() -> void:
	var background := ColorRect.new(); background.color = BG; background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(background)
	var root := VBoxContainer.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.add_theme_constant_override("separation", 0); add_child(root)
	root.add_child(_header())
	var rule := ColorRect.new(); rule.color = Color(0.17, 0.20, 0.23); rule.custom_minimum_size.y = 1; root.add_child(rule)
	var margin := MarginContainer.new(); margin.size_flags_vertical = Control.SIZE_EXPAND_FILL; margin.add_theme_constant_override("margin_left", 52); margin.add_theme_constant_override("margin_right", 52); margin.add_theme_constant_override("margin_top", 34); margin.add_theme_constant_override("margin_bottom", 22); root.add_child(margin)
	var page := VBoxContainer.new(); page.size_flags_vertical = Control.SIZE_EXPAND_FILL; page.add_theme_constant_override("separation", 22); margin.add_child(page)
	page.add_child(_eyebrow("DRIVER HOME     /     PRACTICE"))
	var hero := HBoxContainer.new(); hero.size_flags_vertical = Control.SIZE_EXPAND_FILL; hero.add_theme_constant_override("separation", 26); page.add_child(hero)
	hero.add_child(_hero_copy())
	hero.add_child(_track_card())
	page.add_child(_quick_access())
	var footer := HBoxContainer.new(); footer.custom_minimum_size.y = 26; page.add_child(footer)
	footer.add_child(_label("APEX KARTING  •  DEVELOPMENT BUILD", 10, MUTED))
	var fill := Control.new(); fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL; footer.add_child(fill)
	status_label = _label("SENIOR ROTAX 125     /     WHILTON MILL INTERNATIONAL", 10, MUTED); footer.add_child(status_label)

func _header() -> Control:
	var bar := HBoxContainer.new(); bar.custom_minimum_size.y = 78; bar.add_theme_constant_override("separation", 30)
	var margin := MarginContainer.new(); margin.add_theme_constant_override("margin_left", 52); margin.add_theme_constant_override("margin_right", 52); margin.add_theme_constant_override("margin_top", 12); margin.add_theme_constant_override("margin_bottom", 12); bar.add_child(margin)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 30); margin.add_child(row)
	var brand := VBoxContainer.new(); brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL; brand.add_child(_label("APEX  /  KARTING", 23, TEXT)); brand.add_child(_label("SIMULATION  •  RACE  •  DEVELOP", 9, MUTED)); row.add_child(brand)
	for item in ["HOME", "DRIVE", "GARAGE", "CIRCUITS", "SETTINGS"]:
		var b := Button.new(); b.text = item; b.flat = true; b.add_theme_font_size_override("font_size", 11); b.add_theme_color_override("font_color", RED if item == "HOME" else Color(0.68, 0.72, 0.76)); b.add_theme_color_override("font_hover_color", TEXT); b.pressed.connect(_nav_action.bind(item)); row.add_child(b)
	return bar

func _hero_copy() -> Control:
	var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; col.size_flags_vertical = Control.SIZE_EXPAND_FILL; col.add_theme_constant_override("separation", 14)
	col.add_child(_eyebrow("YOUR NEXT SESSION"))
	var title := _label("SINGLE PLAYER
PRACTICE", 38, TEXT); title.add_theme_font_size_override("font_size", 38); col.add_child(title)
	col.add_child(_label("SENIOR ROTAX 125  /  DRY TRACK", 12, RED))
	var spacer := Control.new(); spacer.custom_minimum_size.y = 6; col.add_child(spacer)
	col.add_child(_label("Take to the International circuit. Build consistency,
work on braking points and find your pace.", 14, Color(0.68, 0.72, 0.76)))
	var gap := Control.new(); gap.size_flags_vertical = Control.SIZE_EXPAND_FILL; col.add_child(gap)
	var specs := HBoxContainer.new(); specs.add_theme_constant_override("separation", 28); col.add_child(specs)
	specs.add_child(_metric("1,054 m", "CIRCUIT LENGTH")); specs.add_child(_metric("8 m", "TRACK WIDTH")); specs.add_child(_metric("CLOCKWISE", "DIRECTION"))
	var play := Button.new(); play.text = "  ENTER PRACTICE     →"; play.custom_minimum_size = Vector2(250, 58); play.alignment = HORIZONTAL_ALIGNMENT_LEFT; play.add_theme_font_size_override("font_size", 15); play.add_theme_color_override("font_color", Color.WHITE); play.add_theme_stylebox_override("normal", _style(RED, RED, 0)); play.add_theme_stylebox_override("hover", _style(Color(1.0, 0.25, 0.20), Color(1.0, 0.25, 0.20), 0)); play.pressed.connect(_start_game); col.add_child(play)
	col.add_child(_label("WASD / ARROWS  •  GAMEPAD AXES  •  Q/E CAMERA  •  R RESET", 10, MUTED))
	return col

func _track_card() -> Control:
	var panel := PanelContainer.new(); panel.custom_minimum_size = Vector2(440, 0); panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL; panel.size_flags_vertical = Control.SIZE_EXPAND_FILL; panel.add_theme_stylebox_override("panel", _style(PANEL, Color(0.17, 0.20, 0.23), 1))
	var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 0); panel.add_child(col)
	var head := HBoxContainer.new(); head.custom_minimum_size.y = 52; head.add_theme_constant_override("margin_left", 18); head.add_theme_constant_override("margin_right", 18); head.add_theme_constant_override("margin_top", 8); head.add_theme_constant_override("margin_bottom", 8); col.add_child(head)
	var label := _label("SELECTED CIRCUIT", 10, MUTED); label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(label); head.add_child(_label("01 / 01", 10, RED))
	var map := CircuitPreview.new(); map.size_flags_vertical = Control.SIZE_EXPAND_FILL; map.custom_minimum_size.y = 280; col.add_child(map)
	var info := HBoxContainer.new(); info.custom_minimum_size.y = 64; info.add_theme_constant_override("margin_left", 18); info.add_theme_constant_override("margin_right", 18); info.add_theme_constant_override("margin_top", 8); info.add_theme_constant_override("margin_bottom", 8); col.add_child(info)
	var text_col := VBoxContainer.new(); text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; text_col.add_child(_label("WHILTON MILL", 17, TEXT)); text_col.add_child(_label("INTERNATIONAL  /  UNITED KINGDOM", 9, MUTED)); info.add_child(text_col)
	info.add_child(_label("AVAILABLE", 10, Color(0.45, 0.78, 0.57)))
	return panel

func _quick_access() -> Control:
	var row := HBoxContainer.new(); row.custom_minimum_size.y = 86; row.add_theme_constant_override("separation", 12)
	row.add_child(_access_card("01", "GARAGE", "Senior Rotax 125", "garage"))
	row.add_child(_access_card("02", "CIRCUITS", "Whilton Mill", "circuits"))
	row.add_child(_access_card("03", "SETTINGS", "Controls and display", "settings"))
	return row

func _access_card(number: String, heading: String, detail: String, target: String) -> Control:
	var b := Button.new(); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text = number + "    " + heading + "\n          " + detail; b.add_theme_font_size_override("font_size", 12); b.add_theme_color_override("font_color", TEXT); b.add_theme_color_override("font_hover_color", Color.WHITE); b.add_theme_stylebox_override("normal", _style(PANEL, Color(0.15, 0.18, 0.21), 1)); b.add_theme_stylebox_override("hover", _style(PANEL_LIGHT, RED, 1)); b.pressed.connect(_nav_action.bind(target)); return b

func _metric(value: String, caption_text: String) -> Control:
	var c := VBoxContainer.new(); c.add_child(_label(value, 18, TEXT)); c.add_child(_label(caption_text, 9, MUTED)); return c

func _eyebrow(value: String) -> Label:
	return _label(value, 10, RED)

func _label(value: String, size: int, colour: Color) -> Label:
	var l := Label.new(); l.text = value; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", colour); return l

func _style(fill: Color, border: Color, border_size: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new(); box.bg_color = fill; box.border_color = border; box.set_border_width_all(border_size); box.set_corner_radius_all(4); box.content_margin_left = 16; box.content_margin_right = 16; box.content_margin_top = 12; box.content_margin_bottom = 12; return box

func _nav_action(target: String) -> void:
	if target == "drive": _start_game(); return
	if overlay != null and is_instance_valid(overlay): overlay.queue_free()
	overlay = PanelContainer.new(); overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER); overlay.custom_minimum_size = Vector2(520, 310); overlay.position = Vector2(-260, -155); overlay.add_theme_stylebox_override("panel", _style(PANEL, Color(0.24, 0.28, 0.32), 1)); add_child(overlay)
	var col := VBoxContainer.new(); overlay.add_child(col)
	var heading := "GARAGE" if target == "garage" else "CIRCUITS" if target == "circuits" else "SETTINGS"
	col.add_child(_label(heading, 24, TEXT))
	var desc := "SENIOR ROTAX 125  /  AVAILABLE\nOther kart classes will be added in future updates." if target == "garage" else "WHILTON MILL INTERNATIONAL  /  AVAILABLE\nAdditional circuit layouts will appear here when built." if target == "circuits" else "DRIVE  W / UP  •  BRAKE  S / DOWN\nSTEER  A / D OR GAMEPAD LEFT STICK\nCAMERA  Q / E  •  RESET  R"
	col.add_child(_label(desc, 13, MUTED))
	var fill := Control.new(); fill.size_flags_vertical = Control.SIZE_EXPAND_FILL; col.add_child(fill)
	var close := Button.new(); close.text = "BACK"; close.custom_minimum_size.y = 44; close.pressed.connect(func(): overlay.queue_free()); col.add_child(close)

func _start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
