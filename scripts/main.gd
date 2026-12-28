extends Node3D
## Manual, arcade wingsuit flight. Terrain never changes steering or pitch.
const SeedKey = preload("res://scripts/seed_key.gd")
const Palette = preload("res://scripts/palette.gd")
const TerrainScript = preload("res://scripts/terrain.gd")
const FormationsScript = preload("res://scripts/formations.gd")
const BoostScript = preload("res://scripts/boost.gd")
const WindAudioScript = preload("res://scripts/wind_audio.gd")
const WeatherScript = preload("res://scripts/weather.gd")
const HudScript = preload("res://scripts/hud.gd")
const SettingsScript = preload("res://scripts/settings.gd")
const AvatarScript = preload("res://scripts/avatar.gd")
const BASE_PITCH: float = -1.02
const BASE_SPEED: float = 205.0
const MAX_SPEED: float = 300.0
const MIN_SPEED: float = 145.0
const ACCELERATION: float = 64.0
const ACTIVE_BRAKE: float = 55.0
const COAST_DRAG: float = 1.25
const RETURN_SECONDS: float = 10.0
const SEED_FILE: String = "user://favorites_generators_0101.cfg"
const V100_FILE: String = "user://favorites_generators_010.cfg"
const V90_FILE: String = "user://favorites_generators_09.cfg"
const V82_FILE: String = "user://favorites_generators_082.cfg"
const V81_FILE: String = "user://favorites_generators_081.cfg"
const V8_FILE: String = "user://favorites_generators_08.cfg"
const V7_FILE: String = "user://favorites_generators_07.cfg"
const PREVIOUS_FILE: String = "user://favorites_generators_06.cfg"
const LEGACY_FILE: String = "user://favorites_generator_05.cfg"
const LEGACY_OFFSET: int = 1000000000
const CAMERA_DISTANCE := [0.0, 15.0, 105.0]
const CAMERA_HEIGHT := [0.0, 3.4, 28.0]
const NARROW_DISTANCE: float = 5.0
const HISTORY_INTERVAL: float = 0.20
const HISTORY_LIMIT: int = 14

var atmosphere: Environment
var sky_material: ProceduralSkyMaterial
var sunlight: DirectionalLight3D
var terrain := TerrainScript.new()
var formations := FormationsScript.new()
var rock_probe := PhysicsShapeQueryParameters3D.new()
var hud := HudScript.new()
var boost := BoostScript.new()
var wind_audio := WindAudioScript.new()
var acoustic_timer: float = 0.0
var application_active: bool = true
var camera := Camera3D.new()
var weather := WeatherScript.new()
var flight_position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw: float = 0.0
var pitch: float = BASE_PITCH
var bank: float = 0.0
var turn_rate: float = 0.0
var camera_yaw: float = 0.0
var touch_id: int = -1
var mouse_held: bool = false
var stick_origin := Vector2.ZERO
var stick_value := Vector2.ZERO
var stats_timer: float = 0.0
var initialized: bool = false
var world_seed: int = TerrainScript.WORLD_SEED
var generator: int = 101
var finish_y: float = TerrainScript.END_Y
var previous_key: int = 0
var return_remaining: float = 0.0
var transition_pending: bool = false
var speed: float = BASE_SPEED
var route_finished: bool = false
var rescue_timer: float = 0.0
var history_timer: float = 0.0
var history: Array[Dictionary] = []
var spawn_state: Dictionary = {}
var effects_mode: int = 1 # 0 off, 1 visual, 2 visual + handheld haptics
var wind_time: float = 0.0
var wind_phase: float = 0.0
var haptic_timer: float = 0.0
var impact_count: int = 0
var favorite_seeds: Array[int] = []
var seed_menu_open: bool = false
var favorites_readable: bool = true
var settings := SettingsScript.new()
var avatar := AvatarScript.new()
var camera_mode: int = 0
var camera_fraction: float = 1.0
var settings_open: bool = false

func _ready() -> void:
	Engine.max_fps = 60
	settings.load_file()
	_make_atmosphere()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(world_seed, generator)
	formations.name = "Formations"
	add_child(formations)
	formations.build(world_seed, terrain)
	_report_geometry()
	var probe_shape := SphereShape3D.new()
	probe_shape.radius = 2.2
	rock_probe.shape = probe_shape
	rock_probe.collision_mask = TerrainScript.ROCK_LAYER | FormationsScript.ROCK_LAYER
	camera.name = "FlightCamera"
	camera.fov = 94.0
	camera.near = 0.5
	camera.far = 12000.0
	add_child(camera)
	camera.current = true
	add_child(avatar)
	avatar.hide()
	add_child(weather)
	weather.setup(camera, atmosphere, sky_material, sunlight)
	_apply_palette()
	var layer := CanvasLayer.new()
	layer.name = "FlightInterface"
	add_child(layer)
	layer.add_child(hud)
	hud.restart_requested.connect(_on_restart_requested)
	hud.next_requested.connect(_next_route)
	hud.previous_requested.connect(_return_previous)
	hud.effects_requested.connect(_cycle_effects)
	add_child(wind_audio)
	hud.audio_requested.connect(_cycle_audio)
	hud.set_audio_mode(wind_audio.mode)
	hud.weather_requested.connect(_cycle_weather)
	hud.set_weather(weather.enabled, weather.title())
	hud.save_seed_requested.connect(_save_seed)
	hud.seeds_requested.connect(_open_seeds)
	hud.seeds_closed.connect(_close_seeds)
	hud.load_seed_requested.connect(_on_load_seed_requested)
	hud.delete_seed_requested.connect(_delete_seed)
	hud.camera_requested.connect(_cycle_camera)
	hud.boost_requested.connect(_request_boost)
	hud.settings_requested.connect(_open_settings)
	hud.settings_saved.connect(_on_settings_saved)
	hud.set_stick_radius(settings.stick_size)
	hud.set_camera_mode(camera_mode)
	_read_favorites()
	_reset_flight()
	initialized = true

func _make_atmosphere() -> void:
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("507f9c")
	sky_material.sky_horizon_color = Color("c7d7ce")
	sky_material.ground_horizon_color = Color("c7d7ce")
	sky_material.ground_bottom_color = Color("536f77")
	sky_material.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	atmosphere = Environment.new()
	var environment: Environment = atmosphere
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d4e4ed")
	environment.ambient_light_energy = 0.72
	environment.fog_enabled = true
	environment.fog_light_color = Color("c7d7ce")
	environment.fog_density = 0.00052
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sunlight = DirectionalLight3D.new()
	var sun: DirectionalLight3D = sunlight
	sun.rotation_degrees = Vector3(-34.0, -38.0, 0.0)
	sun.light_color = Color("ffead0")
	sun.light_energy = 1.05
	sun.shadow_enabled = false
	add_child(sun)
	_apply_palette()

func _apply_palette() -> void:
	var profile: Array = Palette.PROFILES[Palette.index_for(world_seed, generator)]
	sky_material.sky_top_color = Color(str(profile[1]))
	sky_material.sky_horizon_color = Color(str(profile[2]))
	sky_material.ground_horizon_color = Color(str(profile[2]))
	sky_material.ground_bottom_color = Color(str(profile[3]))
	atmosphere.ambient_light_color = Color(str(profile[4]))
	atmosphere.fog_light_color = Color(str(profile[2]))
	atmosphere.fog_density = float(profile[9])
	atmosphere.ambient_light_energy = float(profile[11])
	sunlight.light_color = Color(str(profile[5]))
	sunlight.light_energy = float(profile[10])
	sunlight.rotation_degrees = Vector3(-34.0, -38.0, 0.0)
	if weather.is_inside_tree():
		weather.configure(world_seed, generator, profile)
		if hud.is_inside_tree():
			hud.set_weather(weather.enabled, weather.title())
	_apply_background()

func _reset_flight() -> void:
	_clear_controls()
	boost.reset()
	acoustic_timer = 0.0
	wind_audio.enclosure = 0.0
	route_finished = false
	hud.set_saved_state(favorite_seeds.has(_current_key()))
	# Spawn above all geometry, looking tangentially around the massif.
	# After this initial heading there is no route center or heading target.
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 774
	var theta: float = rng.randf_range(0.0, TAU)
	flight_position = Vector3(cos(theta) * 1350.0, TerrainScript.START_Y, sin(theta) * 1350.0)
	yaw = wrapf(-theta, -PI, PI)
	pitch = BASE_PITCH
	camera_yaw = yaw
	bank = 0.0
	turn_rate = 0.0
	speed = BASE_SPEED
	velocity = Vector3(-sin(yaw) * cos(BASE_PITCH), sin(BASE_PITCH), -cos(yaw) * cos(BASE_PITCH)) * speed
	rescue_timer = 0.0
	history_timer = 0.0
	impact_count = 0
	stats_timer = 0.0
	wind_time = 0.0
	wind_phase = 0.0
	haptic_timer = 0.0
	history.clear()
	camera.fov = 94.0
	camera_fraction = 1.0
	spawn_state = _capture_state()
	history.append(spawn_state)
	_update_camera(0.0)
	hud.set_wind(0.0, 0.0)
	weather.update_view(1.0, flight_position.y, application_active, velocity.length(), 0.0)
	_update_stats()

func _next_route() -> void:
	if transition_pending:
		return
	_load_seed(_random_key())

func _on_restart_requested() -> void:
	# Ignored while the automatic advance is pending, so it cannot be overwritten later.
	if transition_pending:
		return
	_reset_flight()

func _on_load_seed_requested(value: int) -> void:
	if transition_pending:
		return
	_load_seed(value)

func _target_fov(value: float) -> float:
	if not settings.dynamic_fov:
		return 94.0
	return lerpf(87.0, 109.0, smoothstep(125.0, 295.0, value))

func _random_key() -> int:
	# Consecutive worlds never share a terrain family. Other families may still repeat after one world in between.
	# Seeds are only drawn here; family_for() and the key encoding are unchanged, so saved seeds stay reproducible.
	var current_family: int = terrain.family
	var key: int = SeedKey.encode(randi_range(1, 1000000000), 101)
	while key == _current_key() or TerrainScript.family_for(SeedKey.decode(key), 101) == current_family:
		key = SeedKey.encode(randi_range(1, 1000000000), 101)
	return key

func _advance_automatically() -> void:
	# Deferred out of the physics step: replacing static collision bodies is safe.
	# A manual action that already left the finished route cancels this stale advance.
	if not transition_pending or not route_finished:
		transition_pending = false
		return
	var old_key: int = _current_key()
	var old_speed: float = speed
	_load_seed(_random_key())
	previous_key = old_key
	return_remaining = RETURN_SECONDS
	speed = old_speed
	velocity = velocity.normalized() * speed
	camera.fov = _target_fov(speed)
	history.clear()
	spawn_state = _capture_state()
	history.append(spawn_state)
	hud.set_previous_time(return_remaining)
	_update_stats()
	transition_pending = false

func _return_previous() -> void:
	if transition_pending or previous_key == 0 or return_remaining <= 0.0:
		return
	_load_seed(previous_key)


func _current_key() -> int:
	return SeedKey.encode(world_seed, generator)

func _load_seed(value: int) -> void:
	if value < 1 or value > 9000000000:
		return
	previous_key = 0
	return_remaining = 0.0
	hud.set_previous_time(0.0)
	_close_seeds()
	generator = SeedKey.version_for(value)
	world_seed = SeedKey.decode(value)
	_apply_palette()
	terrain.build(world_seed, generator)
	formations.build(world_seed, terrain)
	_report_geometry()
	_reset_flight()

func _report_geometry() -> void:
	# Finish below the actual lowest rock, not through its visible geometry.
	finish_y = minf(TerrainScript.END_Y, minf(terrain.lowest_y, formations.lowest_y) - 140.0)
	print("Generador ", generator, " | ", terrain.family_name(), " | Semilla ", world_seed, " | triángulos: ", terrain.triangle_count + formations.triangle_count, " | pasos del macizo: ", terrain.passage_count, " | conexiones: ", formations.connection_count)

func _read_favorites() -> void:
	var path: String = SEED_FILE
	if not FileAccess.file_exists(path):
		if FileAccess.file_exists(V100_FILE):
			path = V100_FILE
		elif FileAccess.file_exists(V90_FILE):
			path = V90_FILE
		elif FileAccess.file_exists(V82_FILE):
			path = V82_FILE
		elif FileAccess.file_exists(V81_FILE):
			path = V81_FILE
		elif FileAccess.file_exists(V8_FILE):
			path = V8_FILE
		elif FileAccess.file_exists(V7_FILE):
			path = V7_FILE
		else:
			path = PREVIOUS_FILE if FileAccess.file_exists(PREVIOUS_FILE) else LEGACY_FILE
	if not FileAccess.file_exists(path):
		return
	var legacy: bool = path == LEGACY_FILE
	var schema: String = "0.5+0.6+0.7+0.8+0.8.1+0.8.2+0.9+0.10+0.10.1"
	var max_key: int = 9000000000
	if legacy:
		schema = "0.5"
		max_key = LEGACY_OFFSET
	elif path == PREVIOUS_FILE:
		schema = "0.5+0.6"
		max_key = 2 * LEGACY_OFFSET
	elif path == V100_FILE:
		schema = "0.5+0.6+0.7+0.8+0.8.1+0.8.2+0.9+0.10"
		max_key = 8 * LEGACY_OFFSET
	elif path == V90_FILE:
		schema = "0.5+0.6+0.7+0.8+0.8.1+0.8.2+0.9"
		max_key = 7 * LEGACY_OFFSET
	elif path == V82_FILE:
		schema = "0.5+0.6+0.7+0.8+0.8.1+0.8.2"
		max_key = 6 * LEGACY_OFFSET
	elif path == V81_FILE:
		schema = "0.5+0.6+0.7+0.8+0.8.1"
		max_key = 5 * LEGACY_OFFSET
	elif path == V8_FILE:
		schema = "0.5+0.6+0.7+0.8"
		max_key = 4 * LEGACY_OFFSET
	elif path == V7_FILE:
		schema = "0.5+0.6+0.7"
		max_key = 3 * LEGACY_OFFSET
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or cfg.get_value("maps", "generator", "") != schema:
		favorites_readable = false
		return
	var values: Variant = cfg.get_value("maps", "seeds", [])
	if not values is Array:
		favorites_readable = false
		return
	for value in values:
		if not value is int or value < 1 or value > max_key:
			favorites_readable = false
			favorite_seeds.clear()
			return
		var key: int = int(value) + (LEGACY_OFFSET if legacy else 0)
		if not favorite_seeds.has(key):
			favorite_seeds.append(key)

func _write_favorites(values: Array[int]) -> bool:
	if not favorites_readable:
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("maps", "generator", "0.5+0.6+0.7+0.8+0.8.1+0.8.2+0.9+0.10+0.10.1")
	cfg.set_value("maps", "seeds", values)
	# Write separately, then replace only after a successful save.
	var temp: String = SEED_FILE + ".tmp"
	if cfg.save(temp) != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(SEED_FILE)) == OK

func _save_seed() -> void:
	if favorite_seeds.has(_current_key()):
		hud.set_saved_state(true)
		return
	var updated: Array[int] = favorite_seeds.duplicate()
	updated.append(_current_key())
	if not _write_favorites(updated):
		hud.show_save_error()
		return
	favorite_seeds = updated
	hud.set_saved_state(true)

func _delete_seed(value: int) -> void:
	var updated: Array[int] = favorite_seeds.duplicate()
	updated.erase(value)
	if not _write_favorites(updated):
		hud.seed_message.text = "No se pudo guardar el cambio."
		return
	favorite_seeds = updated
	hud.set_saved_state(favorite_seeds.has(_current_key()))
	hud.refresh_seeds(favorite_seeds)

func _open_seeds() -> void:
	if transition_pending:
		return
	_clear_controls()
	boost.reset()
	seed_menu_open = true
	hud.show_seeds(favorite_seeds, _current_key())
	if not favorites_readable:
		hud.seed_message.text = "No se pudo leer favoritos; se conserva el archivo original."

func _close_seeds() -> void:
	seed_menu_open = false
	hud.hide_seeds()
	_clear_controls()

func _capture_state() -> Dictionary:
	return {"position": flight_position, "velocity": velocity, "yaw": yaw, "pitch": pitch, "bank": bank, "turn_rate": turn_rate, "camera_yaw": camera_yaw, "speed": speed, "fov": camera.fov}

func _recover() -> void:
	boost.reset()
	# Rewind the actual flown trajectory, not a preselected central corridor.
	# Keep the current joystick input so the player can choose a new approach.
	var state: Dictionary = spawn_state
	if not history.is_empty():
		state = history[0]
	flight_position = state["position"]
	velocity = state["velocity"]
	yaw = state["yaw"]
	pitch = state["pitch"]
	bank = state["bank"]
	turn_rate = state["turn_rate"]
	camera_yaw = state["camera_yaw"]
	speed = state["speed"]
	camera.fov = state["fov"]
	history.clear()
	history.append(state)
	history_timer = 0.0
	rescue_timer = 2.0
	impact_count += 1
	_update_camera(0.0)
	_update_stats()

func _physics_process(delta: float) -> void:
	if not initialized or route_finished or seed_menu_open or settings_open or not application_active:
		return
	if return_remaining > 0.0:
		return_remaining = maxf(0.0, return_remaining - delta)
		if return_remaining <= 0.0:
			previous_key = 0
		hud.set_previous_time(return_remaining)
	var steering: Vector2 = stick_value
	var keyboard := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		keyboard.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		keyboard.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		keyboard.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		keyboard.y += 1.0
	if keyboard != Vector2.ZERO:
		steering = keyboard.limit_length()
	# Left/right controls angular rate, not an absolute heading. No yaw clamp.
	# On release the turn rate decays, but the heading is never recentered.
	var response: float = 1.0 - exp(-5.4 * delta)
	var turn_authority: float = lerpf(1.70, 1.15, clampf((speed - MIN_SPEED) / (MAX_SPEED - MIN_SPEED), 0.0, 1.0))
	turn_rate = lerpf(turn_rate, -steering.x * turn_authority * settings.sensitivity, response)
	yaw = wrapf(yaw + turn_rate * delta, -PI, PI)
	# Invert changes only the pitch axis; the double-UP boost keeps the physical gesture.
	var pitch_input: float = -steering.y if settings.invert_y else steering.y
	var glide_angle: float = BASE_PITCH - pitch_input * (0.43 if pitch_input >= 0.0 else 0.78)
	# Energy is accumulated with pitch input, not reset toward a joystick-dependent boost.
	var dive: float = maxf(0.0, (pitch_input - 0.12) / 0.88)
	var brake: float = maxf(0.0, (-pitch_input - 0.12) / 0.88)
	boost.update(steering.y, delta)
	if boost.active():
		# The boost adds speed along the current flight direction, the same one the camera looks along
		# (camera pitch and yaw follow the velocity). It no longer levels the glide toward a fixed heading.
		speed = minf(BoostScript.TOP_SPEED, speed + BoostScript.ACCEL * delta)
	elif dive > 0.0:
		# A regular dive cannot erase momentum already earned by a boost.
		speed = move_toward(speed, MAX_SPEED, 8.0 * delta) if speed > MAX_SPEED else minf(MAX_SPEED, speed + ACCELERATION * dive * delta)
	elif brake > 0.0:
		speed = maxf(MIN_SPEED, speed - ACTIVE_BRAKE * brake * delta)
	else:
		speed = move_toward(speed, BASE_SPEED, (8.0 if speed > MAX_SPEED else (COAST_DRAG if speed > BASE_SPEED else 12.0)) * delta)
	var horizontal_speed: float = cos(glide_angle) * speed
	var desired_velocity := Vector3(-sin(yaw) * horizontal_speed, sin(glide_angle) * speed, -cos(yaw) * horizontal_speed)
	velocity = velocity.lerp(desired_velocity, 1.0 - exp(-5.0 * delta))
	var next_position: Vector3 = flight_position + velocity * delta
	# No X/Z bounds: only actual surfaces can trigger recovery. Finish by altitude.
	var finished: bool = next_position.y <= finish_y
	if finished:
		var fraction: float = (finish_y - flight_position.y) / (next_position.y - flight_position.y)
		next_position = flight_position.lerp(next_position, clampf(fraction, 0.0, 1.0))
	if _hits_rock(flight_position, next_position):
		_recover()
		return
	flight_position = next_position
	rescue_timer = maxf(0.0, rescue_timer - delta)
	var horizontal_actual: float = Vector2(velocity.x, velocity.z).length()
	pitch = lerpf(pitch, atan2(velocity.y, horizontal_actual), response)
	camera_yaw = lerp_angle(camera_yaw, atan2(-velocity.x, -velocity.z), response)
	bank = lerpf(bank, turn_rate * 0.30, response)
	var actual_speed: float = velocity.length()
	_update_acoustics(delta)
	var intensity: float = smoothstep(170.0, 290.0, actual_speed)
	camera.fov = lerpf(camera.fov, _target_fov(actual_speed), response)
	wind_time += delta
	_update_chase(delta)
	_update_camera(intensity if effects_mode != 0 else 0.0)
	_update_wind(intensity, delta)
	if finished:
		route_finished = true
		_clear_controls()
		hud.set_wind(0.0, wind_phase)
		_update_camera(0.0)
		_update_stats()
		transition_pending = true
		call_deferred("_advance_automatically")
		return
	history_timer += delta
	if history_timer >= HISTORY_INTERVAL:
		history_timer -= HISTORY_INTERVAL
		history.append(_capture_state())
		if history.size() > HISTORY_LIMIT:
			history.pop_front()
	stats_timer += delta
	if stats_timer >= 0.20:
		stats_timer = 0.0
		_update_stats()

func _open_settings() -> void:
	if transition_pending or seed_menu_open:
		return
	_clear_controls()
	boost.reset()
	settings_open = true
	hud.show_settings(settings.as_dict())

func _on_settings_saved(values: Dictionary) -> void:
	settings.apply_dict(values)
	hud.set_stick_radius(settings.stick_size)
	_apply_background()
	if not settings.save_file():
		hud.show_settings_error()
		return
	settings_open = false
	hud.hide_settings()
	_clear_controls()
	boost.reset()

func _cycle_camera() -> void:
	camera_mode = (camera_mode + 1) % CAMERA_DISTANCE.size()
	hud.set_camera_mode(camera_mode)
	_update_camera(0.0)

func _apply_background() -> void:
	# Only the planetary sky shader has the detail layer; older generators keep their sky.
	if not weather.is_inside_tree() or weather.planet.material == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 9911
	var sky_shader: ShaderMaterial = weather.planet.material
	sky_shader.set_shader_parameter("detail_amount", 1.0 if settings.planet_detail else 0.0)
	sky_shader.set_shader_parameter("cloud_offset", Vector2(rng.randf_range(0.0, 60.0), rng.randf_range(0.0, 60.0)))
	sky_shader.set_shader_parameter("ring_normal", Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.3, 0.55), rng.randf_range(-0.6, 0.6)).normalized())

func _cycle_effects() -> void:
	effects_mode = (effects_mode + 1) % 3
	hud.set_effects_mode(effects_mode)
	haptic_timer = 0.0
	if effects_mode == 0:
		hud.set_wind(0.0, wind_phase)

func _update_wind(intensity: float, delta: float) -> void:
	wind_phase = fposmod(wind_phase + delta * (0.70 + intensity * 1.65), 1.0)
	hud.set_wind(intensity if effects_mode != 0 else 0.0, wind_phase)
	if effects_mode != 2 or OS.get_name() != "Android":
		return
	haptic_timer = maxf(0.0, haptic_timer - delta)
	if intensity > 0.65 and haptic_timer <= 0.0:
		Input.vibrate_handheld(25)
		haptic_timer = lerpf(0.85, 0.48, intensity)

func _hits_rock(from: Vector3, to: Vector3) -> bool:
	# Test a swept sphere, rather than just its destination, to avoid
	# tunnelling at high speed. Also check an existing overlap explicitly.
	var space := get_world_3d().direct_space_state
	rock_probe.transform = Transform3D(Basis.IDENTITY, from)
	rock_probe.motion = Vector3.ZERO
	if not space.intersect_shape(rock_probe, 1).is_empty():
		return true
	rock_probe.motion = to - from
	var fractions: PackedFloat32Array = space.cast_motion(rock_probe)
	if fractions.size() >= 2 and fractions[0] < 1.0:
		return true
	# Ray fallback tests the exact mesh along the camera path.
	var ray := PhysicsRayQueryParameters3D.create(from, to, FormationsScript.ROCK_LAYER)
	ray.hit_back_faces = true
	if not space.intersect_ray(ray).is_empty():
		return true
	rock_probe.motion = Vector3.ZERO
	rock_probe.transform = Transform3D(Basis.IDENTITY, to)
	return not space.intersect_shape(rock_probe, 1).is_empty()

func _update_chase(delta: float) -> void:
	# Physics step only. The ray is a visual probe: it never touches flight or collision.
	var distance: float = CAMERA_DISTANCE[camera_mode]
	if distance <= 0.0:
		camera_fraction = minf(1.0, camera_fraction + 2.0 * delta)
		return
	var orientation := Basis.from_euler(Vector3(pitch, camera_yaw, bank))
	var offset: Vector3 = orientation.z * distance + orientation.y * CAMERA_HEIGHT[camera_mode]
	var ray := PhysicsRayQueryParameters3D.create(flight_position, flight_position + offset, rock_probe.collision_mask)
	ray.hit_back_faces = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	var limit: float = 1.0
	if not hit.is_empty():
		limit = clampf((flight_position.distance_to(hit["position"]) - 1.5) / offset.length(), 0.0, 1.0)
	# Pull in quickly at an obstacle, ease back out slowly.
	camera_fraction = move_toward(camera_fraction, limit, (3.0 if limit < camera_fraction else 0.6) * delta)

func _update_camera(intensity: float) -> void:
	# Small, deterministic turbulence is visual only, never changes physics.
	var shake: float = intensity if settings.visual_shake else 0.0
	var tremor := Vector3(sin(wind_time * 42.0) * 0.004, sin(wind_time * 31.0 + 0.8) * 0.003, sin(wind_time * 51.0) * 0.006) * shake
	var view := Vector3(pitch, camera_yaw, bank)
	var distance: float = CAMERA_DISTANCE[camera_mode]
	# Chase views fall back to first person when the obstacle leaves too little room.
	var chase: bool = distance > 0.0 and distance * camera_fraction >= NARROW_DISTANCE
	if chase:
		var orientation := Basis.from_euler(view)
		camera.position = flight_position + (orientation.z * distance + orientation.y * CAMERA_HEIGHT[camera_mode]) * camera_fraction
	else:
		camera.position = flight_position
	camera.rotation = view + tremor
	avatar.visible = chase
	avatar.position = flight_position
	avatar.rotation = view
	# Far view: enlarge the silhouette so it still reads at 105 m.
	avatar.scale = Vector3.ONE * (2.5 if camera_mode == 2 else 1.0)

func _update_stats() -> void:
	var remaining: float = maxf(0.0, flight_position.y - finish_y)
	var progress: float = clampf((TerrainScript.START_Y - flight_position.y) / (TerrainScript.START_Y - finish_y), 0.0, 1.0)
	hud.set_telemetry(velocity.length(), remaining, int(Engine.get_frames_per_second()), progress, rescue_timer > 0.0, world_seed, impact_count, terrain.family_name() + (" · " + Palette.name_for(world_seed, generator) if generator >= 7 else ""), generator)
	if generator >= 100:
		hud.stats.text += "\n" + weather.title()
	if boost.active() and rescue_timer <= 0.0:
		hud.status.text = "IMPULSO · %.1fs" % boost.remaining

func _input(event: InputEvent) -> void:
	if not initialized or route_finished or seed_menu_open or settings_open or not application_active:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
			# Consume the key so a focused HUD button does not also fire.
			get_viewport().set_input_as_handled()
			_request_boost()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if touch_id == -1 and not hud.is_action_area(event.position):
				touch_id = event.index
				_begin_stick(event.position)
		elif event.index == touch_id:
			_clear_controls()
	elif event is InputEventScreenDrag:
		if event.index == touch_id:
			_move_stick(event.position)
	# On mobile the emulated mouse is reserved for standard HUD buttons.
	elif OS.get_name() != "Android" and OS.get_name() != "iOS" and event.device != -1:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not hud.is_action_area(event.position):
				mouse_held = true
				_begin_stick(event.position)
			elif not event.pressed and mouse_held:
				_clear_controls()
		elif event is InputEventMouseMotion and mouse_held:
			_move_stick(event.position)

func _request_boost() -> void:
	if not initialized or route_finished or seed_menu_open or settings_open or not application_active:
		return
	boost.request()

func _begin_stick(point: Vector2) -> void:
	stick_origin = point
	stick_value = Vector2.ZERO
	hud.set_joystick(true, stick_origin, stick_value)

func _move_stick(point: Vector2) -> void:
	var raw: Vector2 = ((point - stick_origin) / settings.stick_size).limit_length()
	var magnitude: float = raw.length()
	stick_value = Vector2.ZERO if magnitude < 0.09 else raw.normalized() * ((magnitude - 0.09) / 0.91)
	hud.set_joystick(true, stick_origin, stick_value)

func _clear_controls() -> void:
	touch_id = -1
	mouse_held = false
	stick_value = Vector2.ZERO
	if is_instance_valid(hud):
		hud.set_joystick(false, Vector2.ZERO, Vector2.ZERO)

func _process(_delta: float) -> void:
	if initialized:
		weather.update_view(_delta, flight_position.y, application_active and not seed_menu_open and not settings_open and not route_finished, velocity.length(), wind_audio.enclosure)
		wind_audio.flight_speed = velocity.length()
		wind_audio.boosting = boost.active()
		wind_audio.audible = application_active and not seed_menu_open and not settings_open and not route_finished

func _cycle_weather() -> void:
	weather.enabled = not weather.enabled
	_apply_palette()

func _cycle_audio() -> void:
	wind_audio.cycle_mode()
	hud.set_audio_mode(wind_audio.mode)

func _update_acoustics(delta: float) -> void:
	if wind_audio.mode == 0:
		return
	acoustic_timer -= delta
	if acoustic_timer > 0.0:
		return
	acoustic_timer = 0.25
	# Four short rays distinguish a nearby rock wall from a more enclosed passage.
	# Audio only: this cannot affect steering, collision or flight assistance.
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var directions: Array[Vector3] = [side, -side, Vector3.UP, Vector3.DOWN]
	var closeness: float = 0.0
	var space := get_world_3d().direct_space_state
	for direction in directions:
		var ray := PhysicsRayQueryParameters3D.create(flight_position, flight_position + direction * 260.0, rock_probe.collision_mask)
		ray.hit_back_faces = true
		var hit: Dictionary = space.intersect_ray(ray)
		if not hit.is_empty():
			var point: Vector3 = hit["position"]
			closeness += 1.0 - 0.55 * clampf(flight_position.distance_to(point) / 260.0, 0.0, 1.0)
	wind_audio.enclosure = clampf(closeness / 2.8, 0.0, 1.0)

func _notification(what: int) -> void:
	if not initialized:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		application_active = false
		_clear_controls()
		boost.reset()
		wind_audio.set_suspended(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		application_active = true
		wind_audio.set_suspended(false)
