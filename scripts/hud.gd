extends Control
const TerrainScript = preload("res://scripts/terrain.gd")
const SeedKey = preload("res://scripts/seed_key.gd")
const SettingsScript = preload("res://scripts/settings.gd")
const CAMERA_NAMES := ["Cámara: 1ª persona", "Cámara: 3ª persona", "Cámara: panorámica"]
## HUD and floating joystick feedback. Mouse events pass through empty areas.

signal restart_requested
signal next_requested
signal previous_requested
signal effects_requested
signal audio_requested
signal weather_requested
signal save_seed_requested
signal seeds_requested
signal seeds_closed
signal load_seed_requested(value: int)
signal delete_seed_requested(value: int)
signal camera_requested
signal boost_requested
signal settings_requested
signal settings_saved(values: Dictionary)
var stats: Label
var hint: Label
var status: Label
var hud_button: Button
var reset_button: Button
var effects_button: Button
var audio_button: Button
var weather_button: Button
var actions: HBoxContainer
var seed_actions: HBoxContainer
var save_button: Button
var previous_button: Button
var seed_overlay: ColorRect
var seed_list: ItemList
var seed_entry: LineEdit
var generator_choice: OptionButton
var seed_message: Label
var displayed_seeds: Array[int] = []
var wind_intensity: float = 0.0
var wind_phase: float = 0.0
var details_visible: bool = true
var view_actions: HBoxContainer
var camera_button: Button
var boost_button: Button
var settings_overlay: ColorRect
var sensitivity_slider: HSlider
var sensitivity_label: Label
var stick_slider: HSlider
var stick_label: Label
var invert_check: CheckBox
var shake_check: CheckBox
var fov_check: CheckBox
var planet_check: CheckBox
var settings_message: Label
var stick_radius: float = 84.0
var joystick_active: bool = false
var joystick_origin := Vector2.ZERO
var joystick_value := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats = Label.new()
	stats.position = Vector2(26.0, 19.0)
	stats.add_theme_font_size_override("font_size", 23)
	stats.add_theme_color_override("font_color", Color("f3f8f5"))
	stats.add_theme_color_override("font_shadow_color", Color(0.06, 0.13, 0.16, 0.8))
	stats.add_theme_constant_override("shadow_offset_x", 2)
	stats.add_theme_constant_override("shadow_offset_y", 2)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stats)
	actions = HBoxContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(actions)
	actions.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	actions.offset_left = -620.0
	actions.offset_right = -24.0
	actions.offset_top = 20.0
	actions.offset_bottom = 74.0
	actions.add_theme_constant_override("separation", 10)
	hud_button = _make_button("Ocultar HUD", 140.0)
	reset_button = _make_button("Reiniciar", 110.0)
	effects_button = _make_button("Viento: visual", 172.0)
	var new_button := _make_button("Nuevo mapa", 140.0)
	actions.add_child(effects_button)
	actions.add_child(hud_button)
	actions.add_child(reset_button)
	actions.add_child(new_button)
	effects_button.pressed.connect(func() -> void: effects_requested.emit())
	new_button.pressed.connect(func() -> void: next_requested.emit())
	hud_button.pressed.connect(_toggle_hud)
	reset_button.pressed.connect(func() -> void: restart_requested.emit())
	status = Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 22)
	status.add_theme_color_override("font_color", Color("f3f8f5"))
	status.add_theme_color_override("font_shadow_color", Color(0.06, 0.13, 0.16, 0.9))
	status.add_theme_constant_override("shadow_offset_y", 2)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	status.offset_left = -190.0
	status.offset_right = 190.0
	status.offset_top = 146.0
	status.offset_bottom = 180.0
	hint = Label.new()
	hint.text = "Giro libre 360°  ·  Arriba: planear  ·  Impulso: botón o Espacio  ·  Abajo: picar\nSin piloto automático  |  WASD / flechas en PC"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 21)
	hint.add_theme_color_override("font_color", Color("f0f6f3"))
	hint.add_theme_color_override("font_shadow_color", Color(0.04, 0.10, 0.13, 0.9))
	hint.add_theme_constant_override("shadow_offset_y", 2)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -85.0
	hint.offset_bottom = -15.0
	_make_seed_actions()
	previous_button = _make_button("Volver al mapa anterior", 280.0)
	add_child(previous_button)
	previous_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	previous_button.offset_left = -334.0
	previous_button.offset_right = -24.0
	previous_button.offset_top = 146.0
	previous_button.offset_bottom = 200.0
	previous_button.pressed.connect(func() -> void: previous_requested.emit())
	previous_button.hide()
	_make_view_actions()
	_make_seed_overlay()
	_make_settings_overlay()

func _make_seed_actions() -> void:
	seed_actions = HBoxContainer.new()
	seed_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(seed_actions)
	seed_actions.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	seed_actions.offset_left = -690.0
	seed_actions.offset_right = -24.0
	seed_actions.offset_top = 82.0
	seed_actions.offset_bottom = 136.0
	seed_actions.add_theme_constant_override("separation", 10)
	save_button = _make_button("Guardar semilla", 180.0)
	var library_button := _make_button("Semillas", 130.0)
	audio_button = _make_button("Sonido: suave", 160.0)
	weather_button = _make_button("Clima: auto", 160.0)
	seed_actions.add_child(weather_button)
	weather_button.pressed.connect(func() -> void: weather_requested.emit())
	seed_actions.add_child(audio_button)
	audio_button.pressed.connect(func() -> void: audio_requested.emit())
	seed_actions.add_child(save_button)
	seed_actions.add_child(library_button)
	save_button.pressed.connect(func() -> void: save_seed_requested.emit())
	library_button.pressed.connect(func() -> void: seeds_requested.emit())

func set_saved_state(saved: bool) -> void:
	var caption: String = "Semilla guardada" if saved else "Guardar semilla"
	save_button.text = caption

func show_save_error() -> void:
	save_button.text = "Error al guardar"

func _make_seed_overlay() -> void:
	seed_overlay = ColorRect.new()
	seed_overlay.color = Color(0.05, 0.12, 0.15, 0.94)
	seed_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(seed_overlay)
	seed_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(590, 0)
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var title := Label.new()
	title.text = "Semillas guardadas"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	seed_list = ItemList.new()
	seed_list.custom_minimum_size = Vector2(590, 190)
	seed_list.add_theme_font_size_override("font_size", 24)
	seed_list.add_theme_constant_override("v_separation", 12)
	box.add_child(seed_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var load_button := _make_button("Volar mapa", 290.0)
	var delete_button := _make_button("Quitar favorito", 290.0)
	row.add_child(load_button)
	row.add_child(delete_button)
	load_button.pressed.connect(_load_selected)
	delete_button.pressed.connect(_delete_selected)
	generator_choice = OptionButton.new()
	generator_choice.add_item("Generador 0.10.1 · mundos planetarios", 101)
	generator_choice.add_item("Generador 0.10 · atmósferas y redes", 100)
	generator_choice.add_item("Generador 0.9 · puentes tectónicos", 90)
	generator_choice.add_item("Generador 0.8.2 · redes monumentales", 82)
	generator_choice.add_item("Generador 0.8.1 · rutas y detalle", 81)
	generator_choice.add_item("Generador 0.8 · arquitecturas", 8)
	generator_choice.add_item("Generador 0.7 · megastructuras", 7)
	generator_choice.add_item("Generador 0.6 · familias", 6)
	generator_choice.add_item("Generador 0.5 · clásico", 5)
	generator_choice.custom_minimum_size = Vector2(590, 48)
	generator_choice.add_theme_font_size_override("font_size", 21)
	box.add_child(generator_choice)
	var manual_row := HBoxContainer.new()
	manual_row.add_theme_constant_override("separation", 10)
	box.add_child(manual_row)
	seed_entry = LineEdit.new()
	seed_entry.placeholder_text = "Semilla (1–1000000000)"
	seed_entry.max_length = 10
	seed_entry.custom_minimum_size = Vector2(385, 54)
	seed_entry.add_theme_font_size_override("font_size", 23)
	manual_row.add_child(seed_entry)
	var go_button := _make_button("Ir a semilla", 195.0)
	manual_row.add_child(go_button)
	go_button.pressed.connect(_load_manual)
	seed_entry.text_submitted.connect(func(_value: String) -> void: _load_manual())
	seed_message = Label.new()
	seed_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seed_message.add_theme_font_size_override("font_size", 20)
	box.add_child(seed_message)
	var close_button := _make_button("Volver", 590.0)
	box.add_child(close_button)
	close_button.pressed.connect(func() -> void: seeds_closed.emit())
	seed_overlay.hide()

func show_seeds(values: Array[int], current_seed: int) -> void:
	refresh_seeds(values)
	generator_choice.select(generator_choice.get_item_index(SeedKey.version_for(current_seed)))
	seed_entry.text = str(SeedKey.decode(current_seed))
	seed_overlay.show()

func hide_seeds() -> void:
	seed_entry.release_focus()
	seed_overlay.hide()

func refresh_seeds(values: Array[int]) -> void:
	displayed_seeds = values.duplicate()
	seed_list.clear()
	for value in displayed_seeds:
		var version: int = SeedKey.version_for(value)
		var seed_value: int = SeedKey.decode(value)
		var family: String = TerrainScript.FAMILY_NAMES[TerrainScript.family_for(seed_value, version)]
		seed_list.add_item("%d · %s · %s" % [seed_value, family, SeedKey.label_for(version)])
	if not displayed_seeds.is_empty():
		seed_list.select(0)
	seed_message.text = "Todavía no hay favoritos." if values.is_empty() else "%d mapas guardados" % values.size()

func _load_selected() -> void:
	var selection: PackedInt32Array = seed_list.get_selected_items()
	if not selection.is_empty():
		load_seed_requested.emit(displayed_seeds[selection[0]])

func _delete_selected() -> void:
	var selection: PackedInt32Array = seed_list.get_selected_items()
	if not selection.is_empty():
		delete_seed_requested.emit(displayed_seeds[selection[0]])

func _load_manual() -> void:
	var text_value: String = seed_entry.text.strip_edges()
	if not text_value.is_valid_int() or text_value.to_int() < 1 or text_value.to_int() > 1000000000:
		seed_message.text = "Ingresa un número entre 1 y 1000000000."
		return
	load_seed_requested.emit(SeedKey.encode(text_value.to_int(), generator_choice.get_selected_id()))

func _make_view_actions() -> void:
	view_actions = HBoxContainer.new()
	view_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view_actions)
	view_actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	view_actions.offset_left = -424.0
	view_actions.offset_right = -24.0
	view_actions.offset_top = -154.0
	view_actions.offset_bottom = -100.0
	view_actions.add_theme_constant_override("separation", 10)
	camera_button = _make_button(CAMERA_NAMES[0], 250.0)
	var settings_button := _make_button("Ajustes", 140.0)
	view_actions.add_child(camera_button)
	view_actions.add_child(settings_button)
	camera_button.pressed.connect(func() -> void: camera_requested.emit())
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	_make_boost_button()

## Explicit boost, bottom-left. Same cooldown as the Space key.
func _make_boost_button() -> void:
	boost_button = _make_button("Impulso", 170.0)
	add_child(boost_button)
	boost_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	boost_button.offset_left = 24.0
	boost_button.offset_right = 194.0
	boost_button.offset_top = -154.0
	boost_button.offset_bottom = -100.0
	boost_button.pressed.connect(func() -> void: boost_requested.emit())

func _make_settings_overlay() -> void:
	settings_overlay = ColorRect.new()
	settings_overlay.color = Color(0.05, 0.12, 0.15, 0.94)
	settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(settings_overlay)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(600, 0)
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)
	var title := Label.new()
	title.text = "Ajustes de vuelo"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	sensitivity_label = _make_label()
	box.add_child(sensitivity_label)
	sensitivity_slider = _make_slider(0.65, 1.35, 0.05)
	box.add_child(sensitivity_slider)
	stick_label = _make_label()
	box.add_child(stick_label)
	stick_slider = _make_slider(64.0, 112.0, 4.0)
	box.add_child(stick_slider)
	sensitivity_slider.value_changed.connect(func(_value: float) -> void: _refresh_setting_labels())
	stick_slider.value_changed.connect(func(_value: float) -> void: _refresh_setting_labels())
	invert_check = _make_check("Invertir eje vertical")
	shake_check = _make_check("Vibración visual")
	fov_check = _make_check("FOV dinámico")
	planet_check = _make_check("Fondo planetario detallado")
	box.add_child(invert_check)
	box.add_child(shake_check)
	box.add_child(fov_check)
	box.add_child(planet_check)
	settings_message = _make_label()
	box.add_child(settings_message)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var restore_button := _make_button("Restaurar valores", 290.0)
	var fly_button := _make_button("Guardar y volar", 290.0)
	row.add_child(restore_button)
	row.add_child(fly_button)
	restore_button.pressed.connect(_restore_settings_defaults)
	fly_button.pressed.connect(func() -> void: settings_saved.emit(_collect_settings()))
	settings_overlay.hide()

func _make_label() -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	return label

func _make_slider(low: float, high: float, step: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size = Vector2(560, 40)
	slider.focus_mode = Control.FOCUS_NONE
	return slider

func _make_check(caption: String) -> CheckBox:
	var check := CheckBox.new()
	check.text = caption
	check.focus_mode = Control.FOCUS_NONE
	check.add_theme_font_size_override("font_size", 22)
	return check

func set_stick_radius(radius: float) -> void:
	stick_radius = radius
	queue_redraw()

func set_camera_mode(index: int) -> void:
	camera_button.text = CAMERA_NAMES[index]

func show_settings(values: Dictionary) -> void:
	sensitivity_slider.value = float(values["sensitivity"])
	stick_slider.value = float(values["stick_size"])
	invert_check.button_pressed = bool(values["invert_y"])
	shake_check.button_pressed = bool(values["visual_shake"])
	fov_check.button_pressed = bool(values["dynamic_fov"])
	planet_check.button_pressed = bool(values["planet_detail"])
	settings_message.text = ""
	_refresh_setting_labels()
	settings_overlay.show()

func hide_settings() -> void:
	settings_overlay.hide()

func show_settings_error() -> void:
	settings_message.text = "No se pudo guardar. Los cambios siguen activos en esta sesión."

func _refresh_setting_labels() -> void:
	sensitivity_label.text = "Sensibilidad del giro: %.2f×" % sensitivity_slider.value
	stick_label.text = "Tamaño del joystick: %d px" % roundi(stick_slider.value)

func _collect_settings() -> Dictionary:
	return {"sensitivity": sensitivity_slider.value, "stick_size": stick_slider.value, "invert_y": invert_check.button_pressed, "visual_shake": shake_check.button_pressed, "dynamic_fov": fov_check.button_pressed, "planet_detail": planet_check.button_pressed}

func _restore_settings_defaults() -> void:
	# Fills the form only; nothing changes until "Guardar y volar".
	var defaults: Dictionary = SettingsScript.DEFAULTS
	sensitivity_slider.value = float(defaults["sensitivity"])
	stick_slider.value = float(defaults["stick_size"])
	invert_check.button_pressed = bool(defaults["invert_y"])
	shake_check.button_pressed = bool(defaults["visual_shake"])
	fov_check.button_pressed = bool(defaults["dynamic_fov"])
	planet_check.button_pressed = bool(defaults["planet_detail"])
	settings_message.text = "Valores restaurados. Pulsa Guardar y volar para aplicarlos."
	_refresh_setting_labels()

func _make_button(label_text: String, min_width: float) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = Vector2(min_width, 54.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	for style_name in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.09, 0.20, 0.24, 0.70 if style_name == "normal" else 0.90)
		style.border_color = Color(0.81, 0.92, 0.90, 0.40)
		style.set_border_width_all(1)
		style.set_corner_radius_all(13)
		button.add_theme_stylebox_override(style_name, style)
	return button

func _toggle_hud() -> void:
	details_visible = not details_visible
	stats.visible = details_visible
	hint.visible = details_visible
	status.visible = details_visible
	hud_button.text = "Mostrar HUD" if not details_visible else "Ocultar HUD"
	queue_redraw()

func is_action_area(point: Vector2) -> bool:
	return seed_overlay.visible or settings_overlay.visible or actions.get_rect().has_point(point) or seed_actions.get_rect().has_point(point) or view_actions.get_rect().has_point(point) or (previous_button.visible and previous_button.get_rect().has_point(point)) or boost_button.get_rect().has_point(point)

func set_telemetry(speed: float, remaining: float, fps: int, progress: float, rescued: bool, seed_value: int, impacts: int, family: String, generator: int) -> void:
	stats.text = "I ONLY WANT TO FALL  ·  0.13.0\n%04d km/h  |  %04d m restantes  |  %02d FPS\nDescenso %d %%  ·  Semilla %d  ·  Choques %d\n%s · Gen. %s" % [roundi(speed * 3.6), roundi(remaining), fps, roundi(progress * 100.0), seed_value, impacts, family.replace(" · ", "\n"), SeedKey.label_for(generator)]
	status.text = "Choque · retroceso de trayectoria" if rescued else ""

func set_effects_mode(mode: int) -> void:
	var labels: Array[String] = ["Viento: no", "Viento: visual", "Viento: + háptico"]
	effects_button.text = labels[mode]

func set_audio_mode(mode: int) -> void:
	var labels: Array[String] = ["Sonido: no", "Sonido: suave", "Sonido: pleno"]
	audio_button.text = labels[mode]

func set_weather(active: bool, weather_name: String) -> void:
	weather_button.text = "Clima: auto" if active else "Clima: clásico"
	weather_button.tooltip_text = weather_name

func set_wind(intensity: float, travel_phase: float) -> void:
	if intensity > 0.0 or wind_intensity > 0.0:
		queue_redraw()
	wind_intensity = intensity
	wind_phase = travel_phase

func set_joystick(active: bool, origin: Vector2, value: Vector2) -> void:
	joystick_active = active
	joystick_origin = origin
	joystick_value = value
	queue_redraw()

func _draw() -> void:
	# Sparse peripheral streaks. Avoid the center of the flight view and HUD.
	if wind_intensity > 0.01:
		var center: Vector2 = size * 0.5
		for i in range(22):
			var angle: float = TAU * float(i) / 22.0 + sin(float(i) * 13.1) * 0.11
			var direction := Vector2(cos(angle), sin(angle))
			var edge: float = minf(center.x / maxf(absf(direction.x), 0.01), center.y / maxf(absf(direction.y), 0.01))
			var phase: float = fposmod(wind_phase + float(i) * 0.618034, 1.0)
			var distance: float = edge * lerpf(0.63, 1.02, phase)
			var length: float = lerpf(15.0, 76.0, wind_intensity) * (0.45 + phase * 0.55)
			var opacity: float = wind_intensity * 0.24 * sin(phase * PI)
			var start: Vector2 = center + direction * distance
			draw_line(start, start + direction * length, Color(0.92, 0.98, 1.0, opacity), 1.4, true)
	if not joystick_active or not details_visible:
		return
	draw_circle(joystick_origin, stick_radius, Color(0.06, 0.13, 0.17, 0.19))
	draw_arc(joystick_origin, stick_radius, 0.0, TAU, 48, Color(0.9, 1.0, 0.96, 0.48), 2.0, true)
	var knob: Vector2 = joystick_origin + joystick_value * (stick_radius * 68.0 / 84.0)
	draw_circle(knob, 23.0, Color(0.88, 0.97, 0.95, 0.49))

func set_previous_time(seconds: float) -> void:
	previous_button.visible = seconds > 0.0
	if seconds > 0.0:
		var caption: String = "Volver al mapa anterior · %ds" % ceili(seconds)
		if previous_button.text != caption:
			previous_button.text = caption
