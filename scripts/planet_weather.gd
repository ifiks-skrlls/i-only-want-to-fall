extends Node3D
## Atmospheres for generator 101. Objects occupy seeded world cells, not screen space.
const SKY_SHADER = preload("res://scripts/planet_sky.gdshader")
const BUBBLE_SHADER = preload("res://scripts/bubble.gdshader")
const NAMES = ["Cielo abierto", "Amanecer dorado", "Mar de bruma", "Nubes sulfurosas", "Nieve mineral", "Noche azul", "Burbujas aerinas", "Ceniza magmática", "Polvo cristalino"]
# Sky, horizon, solar tint, direct energy, ambient energy, fog, light elevation.
const STATES = [
	["8cb9d5", "dce8e4", "fff1d5", 1.08, 1.0, 0.77, -25.0],
	["5e759d", "f5c9a0", "ffd09b", 1.10, 0.92, 0.90, -8.0],
	["8ba9ba", "d9e5e2", "e6ecdf", 0.76, 1.08, 1.28, -16.0],
	["687e52", "d7dca0", "fff1b0", 0.74, 1.04, 1.15, -18.0],
	["7296be", "d8e9f0", "e3efff", 0.84, 1.10, 1.05, -22.0],
	["14253f", "536b89", "a9c9f3", 0.54, 0.72, 0.80, -18.0],
	["436d89", "bedcda", "e0faff", 0.86, 1.06, 0.88, -14.0],
	["51405b", "dc997c", "ffc184", 0.90, 0.86, 0.96, -12.0],
	["635f91", "d3c7df", "e8deff", 0.87, 0.99, 0.91, -20.0]
]
const CELL: float = 285.0
const FIELD_COUNT: int = 125
var enabled: bool = false
var index: int = 0
var seed_value: int = 0
var camera: Camera3D
var environment: Environment
var sun: DirectionalLight3D
var material: ShaderMaterial
var field: MultiMeshInstance3D
var batch: MultiMesh
var last_cell := Vector3i(999999, 999999, 999999)
var base_fog: float = 0.0003
var base_energy: float = 1.0
var base_ambient: float = 0.72
var phase: float = 0.0
var timer: float = 0.0

static func index_for(value: int) -> int:
	return posmod(floori(float(value) / 36.0), NAMES.size())

func setup(view: Camera3D, env: Environment, light: DirectionalLight3D) -> void:
	camera = view
	environment = env
	sun = light
	material = ShaderMaterial.new()
	material.shader = SKY_SHADER
	field = MultiMeshInstance3D.new()
	field.name = "WorldAtmosphereField"
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(field)
	field.hide()

func deactivate() -> void:
	enabled = false
	field.hide()

func title() -> String:
	return str(NAMES[index])

func _direction(azimuth: float, elevation: float) -> Vector3:
	return Vector3(cos(azimuth) * cos(elevation), sin(elevation), sin(azimuth) * cos(elevation)).normalized()

func configure(value: int, profile: Array) -> void:
	enabled = true
	seed_value = value
	index = index_for(value)
	var state: Array = STATES[index]
	var art_rng := RandomNumberGenerator.new()
	art_rng.seed = value + 471101
	var weight: float = 0.78 if index == 5 else (0.63 if index in [3, 6, 7, 8] else 0.44)
	var top: Color = Color(str(profile[1])).lerp(Color(str(state[0])), weight)
	var horizon: Color = Color(str(profile[2])).lerp(Color(str(state[1])), weight)
	var ground: Color = Color(str(profile[3])).lerp(Color(str(state[0])), weight * 0.52)
	var light_color: Color = Color(str(profile[5])).lerp(Color(str(state[2])), 0.64)
	var heading: float = art_rng.randf_range(0.0, TAU)
	var solar_direction: Vector3 = _direction(heading, deg_to_rad(-float(state[6])))
	var moon_direction: Vector3 = _direction(heading + (0.0 if index == 5 else art_rng.randf_range(1.1, 2.3)), deg_to_rad(art_rng.randf_range(12.0, 30.0)))
	var second_direction: Vector3 = _direction(heading + 2.8, deg_to_rad(art_rng.randf_range(7.0, 22.0)))
	# Light direction and visible primary disc agree. At night, the moon is the light.
	var light_dir: Vector3 = moon_direction if index == 5 else solar_direction
	sun.look_at_from_position(sun.position, sun.position - light_dir, Vector3.UP)
	sun.light_color = light_color
	environment.ambient_light_color = Color(str(profile[4])).lerp(Color(str(state[2])), 0.28)
	environment.fog_light_color = horizon
	base_fog = float(profile[9]) * float(state[5])
	base_energy = float(profile[10]) * float(state[3])
	base_ambient = float(profile[11]) * float(state[4])
	environment.fog_density = base_fog
	environment.ambient_light_energy = base_ambient
	sun.light_energy = base_energy
	phase = float(posmod(value, 1000)) / 1000.0 * TAU
	material.set_shader_parameter("top_tint", top)
	material.set_shader_parameter("horizon_tint", horizon)
	material.set_shader_parameter("ground_tint", ground)
	material.set_shader_parameter("sun_dir", solar_direction)
	material.set_shader_parameter("sun_tint", Color(str(state[2])))
	material.set_shader_parameter("sun_radius", art_rng.randf_range(0.065, 0.12) if index in [1, 7] else art_rng.randf_range(0.035, 0.065))
	material.set_shader_parameter("sun_strength", 0.0 if index == 5 else (0.42 if index in [2, 3] else 1.0))
	material.set_shader_parameter("moon_dir", moon_direction)
	material.set_shader_parameter("moon_light_dir", -moon_direction if index == 5 else solar_direction)
	material.set_shader_parameter("moon_tint", Color("c4d5e9").lerp(Color(str(state[2])), 0.35))
	material.set_shader_parameter("moon_radius", art_rng.randf_range(0.055, 0.115))
	material.set_shader_parameter("moon_strength", 1.0 if index == 5 else (0.78 if index in [0, 6, 8] else 0.35))
	material.set_shader_parameter("other_dir", second_direction)
	material.set_shader_parameter("other_radius", art_rng.randf_range(0.025, 0.048))
	material.set_shader_parameter("other_strength", 0.85 if index in [5, 6, 8] else 0.0)
	environment.sky.sky_material = material
	_make_field()
	timer = 0.25

func _make_field() -> void:
	field.hide()
	last_cell = Vector3i(999999, 999999, 999999)
	if index not in [3, 4, 6, 7, 8]:
		field.multimesh = null
		batch = null
		return
	var mesh: PrimitiveMesh
	if index in [4, 8]:
		var crystal := PrismMesh.new()
		crystal.size = Vector3(1.0, 2.0, 0.7)
		mesh = crystal
	else:
		var orb := SphereMesh.new()
		orb.radius = 1.0
		orb.height = 2.0
		orb.radial_segments = 8
		orb.rings = 3
		mesh = orb
	if index == 6:
		var bubble := ShaderMaterial.new()
		bubble.shader = BUBBLE_SHADER
		mesh.material = bubble
	else:
		var surface := StandardMaterial3D.new()
		surface.roughness = 1.0
		surface.albedo_color = Color("9baa65") if index == 3 else (Color("f79a58") if index == 7 else (Color("d8ebf2") if index == 4 else Color("bfb6e8")))
		if index in [7, 8]:
			surface.emission_enabled = true
			surface.emission = surface.albedo_color * 0.65
			surface.emission_energy_multiplier = 0.65
		mesh.material = surface
	batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = FIELD_COUNT
	field.multimesh = batch

func _refresh_field() -> void:
	if batch == null:
		return
	var pos: Vector3 = camera.global_position
	var center := Vector3i(floori(pos.x / CELL), floori(pos.y / CELL), floori(pos.z / CELL))
	if center == last_cell:
		return
	last_cell = center
	var cell_rng := RandomNumberGenerator.new()
	var instance: int = 0
	for x in range(-2, 3):
		for y in range(-2, 3):
			for z in range(-2, 3):
				var cell: Vector3i = center + Vector3i(x, y, z)
				# Overlapping cells reproduce the same object as the camera moves.
				cell_rng.seed = seed_value + cell.x * 73856093 + cell.y * 19349663 + cell.z * 83492791
				var at := Vector3(cell) * CELL + Vector3(cell_rng.randf_range(20.0, CELL - 20.0), cell_rng.randf_range(20.0, CELL - 20.0), cell_rng.randf_range(20.0, CELL - 20.0))
				var radius: float = cell_rng.randf_range(9.0, 27.0) if index in [3, 6] else cell_rng.randf_range(2.0, 7.0)
				var basis := Basis.from_euler(Vector3(cell_rng.randf_range(0.0, TAU), cell_rng.randf_range(0.0, TAU), cell_rng.randf_range(0.0, TAU)))
				var proportions := Vector3.ONE if index == 6 else Vector3(0.82, cell_rng.randf_range(0.7, 1.35), 1.0)
				batch.set_instance_transform(instance, Transform3D(basis.scaled(proportions * radius), at))
				instance += 1

func update_view(delta: float, altitude: float, running: bool, enclosure: float) -> void:
	if not enabled:
		return
	var show_field: bool = running and batch != null and enclosure < 0.60
	if show_field:
		_refresh_field()
	field.visible = show_field
	if not running:
		return
	timer += delta
	if timer < 0.25:
		return
	timer = 0.0
	var height: float = clampf(altitude / 9200.0, 0.0, 1.0)
	var band: float = 0.5 + 0.5 * sin(height * TAU * 1.35 + phase)
	var amplitude: float = 0.27 if index == 2 else 0.14
	environment.fog_density = base_fog * (1.0 + amplitude * band)
	sun.light_energy = base_energy * (1.0 - band * 0.12)
	environment.ambient_light_energy = base_ambient * (1.0 + band * 0.05)
