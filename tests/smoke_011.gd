extends SceneTree
# Headless smoke test for I Only Want to Fall 0.13.0 (Godot 4.7.2).
# Run: godot --headless --path <project> --script res://tests/smoke_011.gd
# Prints PASS/FAIL per check and exits 1 on any failure. Restores the player's settings file.
var failures: Array[String] = []
var passes: int = 0

func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("PASS ", label)
	else:
		failures.append(label)
		print("FAIL ", label)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Keep the player's own settings file: move it aside and restore it at the end.
	var settings_path: String = ProjectSettings.globalize_path("user://settings_0110.cfg")
	var had_backup: bool = FileAccess.file_exists("user://settings_0110.cfg")
	if had_backup:
		DirAccess.rename_absolute(settings_path, settings_path + ".bak")
	if FileAccess.file_exists("user://settings_0110.cfg"):
		DirAccess.remove_absolute(settings_path)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	var hud: Object = main.get("hud")
	var camera: Camera3D = main.get("camera")
	var settings: RefCounted = main.get("settings")
	var avatar: Node3D = main.get("avatar")

	# 1. Baseline: first person, no avatar.
	check(main.get("camera_mode") == 0, "starts in first person")
	check(avatar.visible == false, "avatar hidden in first person")
	check(camera.position.distance_to(main.get("flight_position")) < 0.01, "first-person camera sits on the pivot")

	# 2. Third person: camera behind the pivot, avatar visible.
	main.call("_cycle_camera")
	check(main.get("camera_mode") == 1, "camera button cycles to third person")
	for i in 40:
		await physics_frame
	var d3: float = camera.position.distance_to(main.get("flight_position"))
	check(absf(d3 - sqrt(15.0 * 15.0 + 3.4 * 3.4)) < 0.05, "third-person offset: 15 m back, 3.4 m up (got %.2f)" % d3)
	check(avatar.visible == true, "avatar visible in third person")
	check(avatar.global_position.distance_to(main.get("flight_position")) < 0.01, "avatar follows the flight pivot")

	# 3. Panoramic: farther, still behind.
	main.call("_cycle_camera")
	for i in 60:
		await physics_frame
	var d4: float = camera.position.distance_to(main.get("flight_position"))
	check(absf(d4 - sqrt(105.0 * 105.0 + 28.0 * 28.0)) < 0.05, "panoramic offset: 105 m back, 28 m up (got %.2f)" % d4)
	main.call("_cycle_camera")
	check(main.get("camera_mode") == 0, "cycle wraps back to first person")
	check(camera.position.distance_to(main.get("flight_position")) < 0.01, "first person restored after wrap")
	check(avatar.visible == false, "avatar hidden after wrap")

	# 4. Obstacle pull-in and narrow-space fallback. Physics is frozen by the settings pause,
	# so the chase update is driven by hand inside the physics frame, exactly as _physics_process does.
	main.call("_cycle_camera")  # third person (now mode 1)
	main.call("_reset_flight")
	main.set("settings_open", true)
	await physics_frame
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 60.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	wall.collision_layer = main.get("rock_probe").collision_mask
	main.add_child(wall)
	var pivot: Vector3 = main.get("flight_position")
	var back: Vector3 = Basis.from_euler(Vector3(main.get("pitch"), main.get("camera_yaw"), main.get("bank"))).z
	var up_hint: Vector3 = Vector3.FORWARD if absf(back.dot(Vector3.UP)) > 0.9 else Vector3.UP
	wall.global_transform = Transform3D(Basis.looking_at(-back, up_hint), pivot + back * 5.0)
	await physics_frame
	for i in 30:
		main.call("_update_chase", 1.0 / 60.0)
		main.call("_update_camera", 0.0)
		await physics_frame
	var fraction: float = main.get("camera_fraction")
	check(fraction < 0.5, "obstacle pulls the camera in (fraction %.2f)" % fraction)
	check(avatar.visible == false, "narrow space temporarily switches to first person")
	check(camera.position.distance_to(pivot) < 1.0, "camera sits at the pivot inside the narrow space")
	wall.queue_free()
	await physics_frame
	for i in 120:
		main.call("_update_chase", 1.0 / 60.0)
		main.call("_update_camera", 0.0)
		await physics_frame
	check(main.get("camera_fraction") > 0.9, "camera eases back out once clear (fraction %.2f)" % main.get("camera_fraction"))
	main.set("settings_open", false)
	await physics_frame

	# 5. Settings pause freezes flight and the countdown.
	main.call("_reset_flight")
	main.call("_cycle_camera")  # back to panoramic? keep third for this check
	main.call("_open_settings")
	check(main.get("settings_open") == true, "settings open flag set")
	check(hud.call("is_action_area", Vector2(640, 360)) == true, "settings overlay counts as a UI area")
	var frozen: Vector3 = main.get("flight_position")
	for i in 30:
		await physics_frame
	check(main.get("flight_position").distance_to(frozen) < 0.0001, "flight is paused while settings are open")

	# 6. Save, reload from disk, restore defaults.
	var sl: HSlider = hud.get("sensitivity_slider")
	sl.value = 1.25
	var st: HSlider = hud.get("stick_slider")
	st.value = 100.0
	(hud.get("invert_check") as CheckBox).button_pressed = true
	(hud.get("shake_check") as CheckBox).button_pressed = false
	(hud.get("fov_check") as CheckBox).button_pressed = false
	(hud.get("planet_check") as CheckBox).button_pressed = false
	main.call("_on_settings_saved", hud.call("_collect_settings"))
	check(main.get("settings_open") == false, "Guardar y volar closes the menu")
	check(is_equal_approx(settings.get("sensitivity"), 1.25) and is_equal_approx(settings.get("stick_size"), 100.0), "saved sensitivity and joystick size applied")
	check(FileAccess.file_exists("user://settings_0110.cfg"), "settings file written")
	var sky_mat: ShaderMaterial = main.get("weather").planet.material
	check(is_equal_approx(sky_mat.get_shader_parameter("detail_amount"), 0.0), "planet detail off sets shader detail_amount to 0")
	var reloaded: RefCounted = load("res://scripts/settings.gd").new()
	reloaded.load_file()
	check(is_equal_approx(reloaded.get("sensitivity"), 1.25) and reloaded.get("invert_y") == true and reloaded.get("planet_detail") == false, "settings reload from disk")
	main.call("_open_settings")
	hud.call("_restore_settings_defaults")
	var defaults: Dictionary = load("res://scripts/settings.gd").DEFAULTS
	var collected: Dictionary = hud.call("_collect_settings")
	check(is_equal_approx(collected["sensitivity"], defaults["sensitivity"]) and is_equal_approx(collected["stick_size"], defaults["stick_size"]), "restore sets defaults in the form")
	check(collected["invert_y"] == false and collected["visual_shake"] == true and collected["dynamic_fov"] == true and collected["planet_detail"] == true, "restore sets default toggles")
	check(settings.get("sensitivity") == 1.25, "restore alone does not apply until saved")
	main.call("_on_settings_saved", collected)
	check(is_equal_approx(settings.get("sensitivity"), 1.0), "saving defaults applies them")

	# 7. Sensitivity scales turning only.
	main.call("_reset_flight")
	main.set("turn_rate", 0.0)
	main.set("settings_open", false)
	var turns: Array = []
	for s in [1.35, 0.65]:
		settings.set("sensitivity", s)
		main.call("_reset_flight")
		main.set("turn_rate", 0.0)
		for i in 6:
			main.set("stick_value", Vector2(1.0, 0.0))
			await physics_frame
		turns.append(absf(main.get("turn_rate")))
	check(turns[0] > turns[1] * 1.8, "sensitivity 1.35 turns about twice as fast as 0.65 (%.3f vs %.3f)" % [turns[0], turns[1]])
	settings.set("sensitivity", 1.0)

	# 8. Invert flips the pitch axis, not the boost gesture.
	settings.set("invert_y", false)
	main.call("_reset_flight")
	main.set("stick_value", Vector2.ZERO)
	for i in 60:
		main.set("stick_value", Vector2(0.0, 1.0))
		await physics_frame
	var normal_speed: float = main.get("speed")
	settings.set("invert_y", true)
	main.call("_reset_flight")
	for i in 60:
		main.set("stick_value", Vector2(0.0, 1.0))
		await physics_frame
	var inverted_speed: float = main.get("speed")
	check(normal_speed > 205.5 and inverted_speed < 204.5, "invert swaps dive and brake (%.1f vs %.1f m/s)" % [normal_speed, inverted_speed])
	# Double UP no longer starts the boost, even with invert on (0.12.0).
	main.call("_reset_flight")
	var boost: RefCounted = main.get("boost")
	for pattern in [[0.0, 2], [-1.0, 1], [0.0, 8], [-1.0, 1]]:
		for i in pattern[1]:
			main.set("stick_value", Vector2(0.0, pattern[0]))
			await physics_frame
	check(boost.call("active") == false, "double UP no longer starts the boost")
	# The boost button and Space both call _request_boost; a second request during the boost is ignored.
	main.call("_request_boost")
	check(boost.call("active") == true, "boost request starts the boost")
	var remaining_before: float = boost.get("remaining")
	main.call("_request_boost")
	check(is_equal_approx(boost.get("remaining"), remaining_before), "boost request during an active boost is ignored")
	# 0.13.0: the boost follows the flight direction (where the camera looks), not a level heading.
	# Neutral stick is a steep glide (~-58 degrees); the boost must keep it steep instead of leveling it.
	main.call("_reset_flight")
	for i in 30:
		main.set("stick_value", Vector2.ZERO)
		await physics_frame
	main.call("_request_boost")
	for i in 60:
		main.set("stick_value", Vector2.ZERO)
		await physics_frame
	var boosted_velocity: Vector3 = main.get("velocity")
	check(boost.call("active") == true and boosted_velocity.y / boosted_velocity.length() < -0.6, "boost keeps the camera's steep direction (dy/v = %.2f)" % (boosted_velocity.y / boosted_velocity.length()))
	main.call("_reset_flight")
	settings.set("invert_y", false)
	main.call("_reset_flight")

	# 9. Dynamic FOV toggle.
	settings.set("dynamic_fov", false)
	check(is_equal_approx(main.call("_target_fov", 300.0), 94.0), "FOV fixed at 94 when dynamic FOV is off")
	settings.set("dynamic_fov", true)
	check(is_equal_approx(main.call("_target_fov", 300.0), 109.0), "FOV reaches 109 at top speed when dynamic FOV is on")

	# 10. Transition race: manual actions are ignored while the automatic advance is pending.
	main.call("_reset_flight")
	var seed_before: int = main.get("world_seed")
	main.set("route_finished", true)
	main.set("transition_pending", true)
	main.call("_on_restart_requested")
	check(main.get("route_finished") == true and main.get("transition_pending") == true, "Reiniciar is ignored while the advance is pending")
	main.call("_open_seeds")
	check(main.get("seed_menu_open") == false, "Semillas cannot open while the advance is pending")
	main.call("_on_load_seed_requested", 47005 * 0 + 1)
	check(main.get("world_seed") == seed_before, "favorite load is ignored while the advance is pending")
	main.call("_advance_automatically")
	check(main.get("world_seed") != seed_before and main.get("route_finished") == false and main.get("transition_pending") == false, "pending advance still runs once and clears the state")
	var seed_mid: int = main.get("world_seed")
	main.set("route_finished", false)
	main.set("transition_pending", true)
	main.call("_advance_automatically")
	check(main.get("world_seed") == seed_mid and main.get("transition_pending") == false, "stale advance is cancelled after a manual reset")

	# 11. HUD layout: status line must not overlap the top-right rows.
	for i in 3:
		await process_frame
	var status: Label = hud.get("status")
	var seed_row: Control = hud.get("seed_actions")
	var top_row: Control = hud.get("actions")
	var status_rect: Rect2 = status.get_global_rect()
	check(not status_rect.intersects(seed_row.get_global_rect()), "status line clear of Clima/Sonido row")
	check(not status_rect.intersects(top_row.get_global_rect()), "status line clear of top button row")
	print("ROOT size ", root.size, " visible ", root.get_visible_rect().size, " window ", DisplayServer.window_get_size())
	print("HUD status rect ", status_rect, " seed row ", seed_row.get_global_rect(), " view row ", (hud.get("view_actions") as Control).get_global_rect(), " viewport ", root.get_visible_rect().size)

	# 12. Telemetry includes FPS as an integer string.
	var stats_text: String = hud.get("stats").text
	check(stats_text.find(" FPS") > 0, "telemetry line shows FPS")

	# 13. Long random run with chase camera: values stay finite and bounded.
	main.call("_reset_flight")
	main.call("_cycle_camera")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bounded: bool = true
	var finite: bool = true
	for i in 900:
		main.set("stick_value", Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).limit_length())
		await physics_frame
		var f: float = main.get("camera_fraction")
		if f < 0.0 or f > 1.0:
			bounded = false
		if not camera.position.is_finite() or not main.get("flight_position").is_finite():
			finite = false
	check(bounded, "camera fraction stays within [0, 1] over a random run")
	check(finite, "camera and flight positions stay finite over a random run")

	if FileAccess.file_exists("user://settings_0110.cfg"):
		DirAccess.remove_absolute(settings_path)
	if had_backup:
		DirAccess.rename_absolute(settings_path + ".bak", settings_path)
	print("SUMMARY passes=%d failures=%d" % [passes, failures.size()])
	for f in failures:
		print("  - ", f)
	quit(0 if failures.is_empty() else 1)
