extends Control

const GAME_SCENE := "res://scenes/main.tscn"

var selected_track := "WHILTON MILL INTERNATIONAL"
var selected_kart := "SENIOR ROTAX 125"
var status_label: Label
var content_panel: PanelContainer
var page_title: Label
var page_subtitle: Label
var accent := Color(0.93, 0.20, 0.12)
var ink := Color(0.035, 0.047, 0.061)
var panel_ink := Color(0.065, 0.082, 0.10)
var muted := Color(0.57, 0.63, 0.68)

func _ready() -> void:
	_build_menu()

func _build_menu() -> void:
	var bg := ColorRect.new()
	bg.color = ink
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var glow := ColorRect.new()
	glow.color = Color(0.11, 0.15, 0.18, 0.72)
	glow.position = Vector2(0, 0)
	glow.anchor_right = 1.0
	glow.anchor_bottom = 0.58
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	var stripe := ColorRect.new()
	stripe.color = accent
	stripe.anchor_left = 0.0
	stripe.anchor_right = 1.0
	stripe.anchor_top = 0.0
	stripe.anchor_bottom = 0.0
	stripe.offset_top = 0.0
	stripe.offset_bottom = 4.0
	add_child(stripe)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	root.add_theme_constant_override("margin_left", 54)
	root.add_theme_constant_override("margin_right", 54)
	root.add_theme_constant_override("margin_top", 28)
	root.add_theme_constant_override("margin_bottom", 24)
	add_child(root)
	root.add_child(_build_header())
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 32
	root.add_child(spacer)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 22)
	root.add_child(body)
	body.add_child(_build_hero())
	body.add_child(_build_navigation())
	var footer := HBoxContainer.new()
	footer.custom_minimum_size.y = 48
	footer.add_theme_constant_override("separation", 20)
	root.add_child(footer)
	var foot := _text("APEX KARTING  /  EARLY ACCESS DEVELOPMENT BUILD", 11, muted)
	foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(foot)
	status_label = _text("BUILD  0.2.0     •     SENIOR ROTAX", 11, muted)
	footer.add_child(status_label)

func _build_header() -> Control:
	var bar := HBoxContainer.new()
	bar.custom_minimum_size.y = 54
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var logo := _text("APEX  /  KARTING", 22, Color(0.96, 0.97, 0.98))
	logo.add_theme_font_size_override("font_size", 22)
	brand.add_child(logo)
	brand.add_child(_text("THE DRIVER DEVELOPMENT SIMULATOR", 10, muted))
	bar.add_child(brand)
	bar.add_child(_text("HOME     GARAGE     CIRCUITS     SETTINGS", 12, Color(0.79, 0.83, 0.86)))
	return bar

func _build_hero() -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _style(Color(0.075, 0.094, 0.112, 0.96), Color(0.18, 0.23, 0.27), 2, 12))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.add_theme_constant_override("margin_left", 34)
	col.add_theme_constant_override("margin_right", 34)
	col.add_theme_constant_override("margin_top", 30)
	col.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(col)
	col.add_child(_text("01  /  THE GRID", 11, accent))
	var headline := _text("EARN YOUR
RACING LINE.", 48, Color(0.97, 0.98, 0.99))
	headline.add_theme_font_size_override("font_size", 48)
	headline.add_theme_color_override("font_color", Color(0.97, 0.98, 0.99))
	col.add_child(headline)
	col.add_child(_text("A focused kart racing simulator built around the feel,
craft and detail of owner-driver competition.", 15, Color(0.70, 0.76, 0.80)))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	var divider := ColorRect.new()
	divider.color = Color(0.24, 0.29, 0.33)
	divider.custom_minimum_size.y = 1
	col.add_child(divider)
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 30)
	col.add_child(info)
	info.add_child(_stat("01", "AVAILABLE KART"))
	info.add_child(_stat("01", "AVAILABLE CIRCUIT"))
	info.add_child(_stat("125 cc", "SENIOR ROTAX"))
	return panel

func _build_navigation() -> Control:
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = 300
	nav.add_theme_constant_override("separation", 12)
	nav.add_child(_text("MAIN MENU", 11, muted))
	nav.add_child(_menu_button("START PRACTICE", "Drive the Senior Rotax", true, _start_game))
	nav.add_child(_menu_button("SELECT CIRCUIT", "Whilton Mill and future venues", false, _show_tracks))
	nav.add_child(_menu_button("KART GARAGE", "Choose your machine", false, _show_garage))
	nav.add_child(_menu_button("SETTINGS", "Controls and display", false, _show_settings))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(fill)
	var callout := PanelContainer.new()
	callout.add_theme_stylebox_override("panel", _style(Color(0.10, 0.12, 0.14), Color(0.25, 0.29, 0.32), 1, 8))
	var cc := VBoxContainer.new()
	cc.add_theme_constant_override("margin_left", 14)
	cc.add_theme_constant_override("margin_right", 14)
	cc.add_theme_constant_override("margin_top", 12)
	cc.add_theme_constant_override("margin_bottom", 12)
	callout.add_child(cc)
	cc.add_child(_text("IN DEVELOPMENT", 10, accent))
	cc.add_child(_text("More karts, circuits and race
weekends are planned.", 13, Color(0.77, 0.81, 0.84)))
	nav.add_child(callout)
	return nav

func _menu_button(title: String, subtitle: String, primary: bool, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(300, 76)
	b.text = title + "\n" + subtitle
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.97, 0.98, 0.99))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal := _style(accent if primary else panel_ink, accent if primary else Color(0.19, 0.24, 0.28), 1, 8)
	var hover := _style(Color(0.16, 0.19, 0.22) if not primary else Color(1.0, 0.28, 0.18), accent, 1, 8)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.pressed.connect(action)
	return b

func _stat(value: String, caption_text: String) -> Control:
	var box := VBoxContainer.new()
	box.add_child(_text(value, 20, Color(0.96, 0.97, 0.98)))
	box.add_child(_text(caption_text, 9, muted))
	return box

func _text(value: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l

func _style(fill: Color, border: Color, border_size: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_size)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box

func _clear_content() -> void:
	if content_panel != null and is_instance_valid(content_panel):
		content_panel.queue_free()

func _show_tracks() -> void:
	_show_page("CIRCUIT SELECTION", "Choose a venue. Additional circuits will appear here as they are developed.", ["WHILTON MILL INTERNATIONAL", "NATIONAL CIRCUIT  /  COMING SOON", "THE MILL  /  COMING SOON", "OTHER UK CIRCUITS  /  COMING SOON"])

func _show_garage() -> void:
	_show_page("KART GARAGE", "Your current machine is ready. More chassis and classes can be added later.", ["SENIOR ROTAX 125  /  AVAILABLE", "JUNIOR ROTAX  /  COMING SOON", "KZ GEARBOX  /  COMING SOON", "X30  /  COMING SOON"])

func _show_settings() -> void:
	_show_page("SETTINGS", "Driving controls are available in the practice session. Display and audio options will be expanded.", ["DRIVING  /  W A S D OR ARROW KEYS", "RESET  /  R", "CAMERA  /  Q E  •  PAGE UP/DOWN", "AUDIO AND GRAPHICS  /  COMING SOON"])

func _show_page(title: String, subtitle: String, entries: Array) -> void:
	_clear_content()
	content_panel = PanelContainer.new()
	content_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	content_panel.custom_minimum_size = Vector2(680, 500)
	content_panel.position = Vector2(-340, -250)
	content_panel.add_theme_stylebox_override("panel", _style(Color(0.055, 0.069, 0.082, 0.99), Color(0.27, 0.32, 0.36), 1, 12))
	add_child(content_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	col.add_theme_constant_override("margin_left", 28)
	col.add_theme_constant_override("margin_right", 28)
	col.add_theme_constant_override("margin_top", 24)
	col.add_theme_constant_override("margin_bottom", 24)
	content_panel.add_child(col)
	col.add_child(_text(title, 25, Color.WHITE))
	col.add_child(_text(subtitle, 13, muted))
	for entry in entries:
		var row := Button.new()
		row.text = entry
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 58
		row.disabled = entry.contains("COMING SOON")
		row.add_theme_font_size_override("font_size", 14)
		row.add_theme_color_override("font_color", Color(0.90, 0.93, 0.95))
		row.add_theme_stylebox_override("normal", _style(panel_ink, Color(0.18, 0.22, 0.25), 1, 6))
		row.add_theme_stylebox_override("hover", _style(Color(0.12, 0.15, 0.18), accent, 1, 6))
		if not row.disabled:
			row.pressed.connect(_select_entry.bind(entry, title))
		col.add_child(row)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	var close := Button.new()
	close.text = "BACK TO MAIN MENU"
	close.custom_minimum_size.y = 48
	close.pressed.connect(_clear_content)
	col.add_child(close)

func _select_entry(entry: String, page: String) -> void:
	if page == "CIRCUIT SELECTION":
		selected_track = "WHILTON MILL INTERNATIONAL"
		status_label.text = "SELECTED  /  WHILTON MILL INTERNATIONAL"
	elif page == "KART GARAGE":
		selected_kart = "SENIOR ROTAX 125"
		status_label.text = "SELECTED  /  SENIOR ROTAX 125"
	_clear_content()

func _start_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)
