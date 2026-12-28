extends Node
## Seeded atmospheric direction. Does not touch flight, geometry, collision or audio.
const PlanetWeather = preload("res://scripts/planet_weather.gd")
var planet := PlanetWeather.new()
var planetary: bool = false
const NAMES = ["Cielo abierto", "Amanecer dorado", "Mar de bruma", "Lluvia distante", "Nieve mineral", "Noche azul"]
# Sky tint, horizon tint, sun tint, light multiplier, ambient multiplier, fog multiplier, sun elevation.
const STATES = [
	["8cb9d5", "dce8e4", "fff1d5", 1.08, 1.0, 0.77, -44.0],
	["5e759d", "f5c9a0", "ffd09b", 1.10, 0.92, 0.90, -13.0],
	["8ba9ba", "d9e5e2", "e6ecdf", 0.76, 1.08, 1.28, -28.0],
	["3f536e", "a9b9c3", "c5d6e4", 0.65, 0.92, 1.12, -36.0],
	["7296be", "d8e9f0", "e3efff", 0.84, 1.10, 1.05, -32.0],
	["14253f", "536b89", "a9c9f3", 0.54, 0.72, 0.80, -24.0]
]
var enabled: bool = true
var active: bool = false
var index: int = 0
var env: Environment
var sky: ProceduralSkyMaterial
var sun: DirectionalLight3D
var particles: CPUParticles3D
var particle_mesh: QuadMesh
var particle_material: StandardMaterial3D
var base_fog: float = 0.0003
var base_energy: float = 1.0
var base_ambient: float = 0.72
var altitude_phase: float = 0.0
var timer: float = 0.0

static func index_for(seed_value: int) -> int:
	return posmod(floori(float(seed_value) / 36.0), NAMES.size())

func title() -> String:
	if planetary:
		return planet.title()
	return str(NAMES[index]) if active else "Atmósfera clásica"

func setup(camera: Camera3D, environment: Environment, material: ProceduralSkyMaterial, light: DirectionalLight3D) -> void:
	env = environment
	sky = material
	sun = light
	particles = CPUParticles3D.new()
	particles.name = "WeatherParticles"
	particles.emitting = false
	particles.amount = 100
	particles.lifetime = 0.85
	particles.local_coords = true
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(120.0, 70.0, 45.0)
	particles.position = Vector3(0.0, 0.0, -145.0)
	particles.direction = Vector3(0.0, -0.45, 1.0).normalized()
	particles.spread = 12.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = 80.0
	particles.initial_velocity_max = 120.0
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.4
	particle_mesh = QuadMesh.new()
	particle_material = StandardMaterial3D.new()
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_mesh.material = particle_material
	particles.mesh = particle_mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(particles)
	particles.hide()
	add_child(planet)
	planet.setup(camera, environment, light)

func configure(seed_value: int, version: int, profile: Array) -> void:
	# The caller first restores the exact legacy palette, even after toggling off.
	active = enabled and version >= 100
	index = index_for(seed_value)
	particles.emitting = false
	particles.hide()
	timer = 0.25
	planet.deactivate()
	planetary = active and version >= 101
	env.sky.sky_material = sky
	if planetary:
		planet.configure(seed_value, profile)
		return
	if not active:
		return
	var state: Array = STATES[index]
	var weight: float = 0.62 if index == 5 else 0.44
	sky.sky_top_color = Color(str(profile[1])).lerp(Color(str(state[0])), weight)
	sky.sky_horizon_color = Color(str(profile[2])).lerp(Color(str(state[1])), weight)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color(str(profile[3])).lerp(Color(str(state[0])), weight * 0.52)
	env.fog_light_color = sky.sky_horizon_color
	env.ambient_light_color = Color(str(profile[4])).lerp(Color(str(state[2])), 0.28)
	sun.light_color = Color(str(profile[5])).lerp(Color(str(state[2])), 0.64)
	sun.rotation_degrees = Vector3(float(state[6]), float(posmod(seed_value, 360)), 0.0)
	base_fog = float(profile[9]) * float(state[5])
	base_energy = float(profile[10]) * float(state[3])
	base_ambient = float(profile[11]) * float(state[4])
	altitude_phase = float(posmod(seed_value, 1000)) / 1000.0 * TAU
	env.fog_density = base_fog
	env.ambient_light_energy = base_ambient
	sun.light_energy = base_energy
	if index == 3 or index == 4:
		var snow: bool = index == 4
		particle_mesh.size = Vector2(1.1, 1.1) if snow else Vector2(0.42, 5.5)
		particle_material.albedo_color = Color(0.87, 0.94, 1.0, 0.38) if snow else Color(0.75, 0.86, 0.97, 0.23)
		particles.amount = 100 if snow else 82
		particles.direction = Vector3(0.0, -0.24 if snow else -0.65, 1.0).normalized()
		particles.restart()

func update_view(delta: float, altitude: float, running: bool, speed: float, enclosure: float) -> void:
	if planetary:
		planet.update_view(delta, altitude, running, enclosure)
		return
	if not active:
		return
	# Camera-local particles are deliberately sparse, disappear under cover and
	# are purely visual. No rain collision or volumetric shader is needed.
	var show_particles: bool = running and index in [3, 4] and enclosure < 0.60
	if particles.emitting != show_particles:
		particles.emitting = show_particles
	particles.visible = show_particles
	if not running:
		return
	timer += delta
	if timer < 0.25:
		return
	timer = 0.0
	var height: float = clampf(altitude / 9200.0, 0.0, 1.0)
	var cloud_band: float = 0.5 + 0.5 * sin(height * TAU * 1.35 + altitude_phase)
	var amplitude: float = 0.27 if index == 2 else 0.14
	# Change only fog and light energies at 4 Hz; avoid rebuilding sky every frame.
	env.fog_density = base_fog * (1.0 + amplitude * cloud_band)
	sun.light_energy = base_energy * (1.0 - cloud_band * 0.12)
	env.ambient_light_energy = base_ambient * (1.0 + cloud_band * 0.05)
	if show_particles:
		particles.speed_scale = lerpf(0.75, 1.4, clampf((speed - 145.0) / 215.0, 0.0, 1.0))
