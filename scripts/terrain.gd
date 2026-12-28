extends Node3D
## A finite, open-air vertical massif and broken circular escarpment.
## Angular samples wrap geometrically: there is no seam or teleport in flight.
const Palette = preload("res://scripts/palette.gd")
const WORLD_SEED: int = 47201
const START_Y: float = 9200.0
const END_Y: float = 0.0
const TOP_Y: float = 8800.0
const BOTTOM_Y: float = -550.0
const RINGS: int = 96
const SIDES: int = 96
const ROCK_LAYER: int = 2
var broad := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var landscape: MeshInstance3D
var rock_body: StaticBody3D
var triangle_count: int = 0
var lowest_y: float = INF
var phase: float = 0.0
var grid: Array[PackedVector3Array] = []
var openings: Array[Rect2i] = []
var passage_count: int = 0
var generator: int = 6
var family: int = 0
const FAMILY_NAMES = ["Macizo perforado", "Cordillera fracturada", "Archipiélago suspendido", "Catedral mineral", "Corona colosal", "Anillos titánicos"]

static func family_for(seed_value: int, version: int = 6) -> int:
	return 0 if version == 5 else posmod(seed_value, 6 if version >= 7 else 4)

func family_name() -> String:
	return FAMILY_NAMES[family]


func build(seed_value: int = WORLD_SEED, version: int = 6) -> void:
	generator = version
	family = family_for(seed_value, version)
	if is_instance_valid(landscape):
		landscape.free()
	if is_instance_valid(rock_body):
		rock_body.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	phase = rng.randf_range(0.0, TAU)
	broad.seed = seed_value
	broad.frequency = 0.00135
	broad.fractal_octaves = 3
	detail.seed = seed_value + 211
	detail.frequency = 0.006
	detail.fractal_octaves = 2
	lowest_y = INF
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	grid.clear()
	# New families are free-standing volumes, without the old circular rim.
	if generator >= 8 and family in [1, 2, 3]:
		openings.clear()
		passage_count = 0
		triangle_count = 0
		return
	for shell in range(3):
		var points := PackedVector3Array()
		points.resize((RINGS + 1) * SIDES)
		for i in range(RINGS + 1):
			for j in range(SIDES):
				points[i * SIDES + j] = _sample_point(i, j, shell)
		grid.append(points)
	# Cut paired openings in the central shell and join their perimeters.
	# The resulting tunnels have real interior faces in the collision mesh.
	openings.clear()
	var pairs: Array[Dictionary] = []
	if generator == 5:
		for level in range(5):
			var low: int = 5 + level * 17 + rng.randi_range(0, 2)
			var rise: int = rng.randi_range(5, 7)
			var height: int = rng.randi_range(5, 7)
			var width: int = rng.randi_range(8, 13)
			var angle: int = rng.randi_range(0, SIDES - 1)
			var twist: int = rng.randi_range(-5, 5)
			var first := Rect2i(angle, low + rise, width, height)
			var second := Rect2i(posmod(angle + (SIDES >> 1) + twist, SIDES), low, width, height)
			openings.append(first)
			openings.append(second)
			pairs.append({"a": first, "b": second, "bend": rng.randf_range(-95.0, 95.0), "scale": rng.randf_range(0.72, 1.05)})
	elif family == 0:
		for level in range(8):
			var low: int = 3 + level * 11
			var rise: int = 4
			var height: int = rng.randi_range(5, 6)
			var width: int = rng.randi_range(13, 19)
			var angle: int = rng.randi_range(0, SIDES - 1)
			var twist: int = rng.randi_range(-5, 5)
			var first := Rect2i(angle, low + rise, width, height)
			var second := Rect2i(posmod(angle + (SIDES >> 1) + twist, SIDES), low, width, height)
			openings.append(first)
			openings.append(second)
			pairs.append({"a": first, "b": second, "bend": rng.randf_range(-95.0, 95.0), "scale": rng.randf_range(0.85, 1.12)})
	passage_count = pairs.size()
	# Central island, with a closed crown and bottom and open tunnel mouths.
	if family == 0:
		for i in range(RINGS):
			for j in range(SIDES):
				if _is_open(i, j):
					continue
				var a := _point(i, j, 0)
				var b := _point(i, j + 1, 0)
				var c := _point(i + 1, j, 0)
				var d := _point(i + 1, j + 1, 0)
				_quad(a, b, c, d, _radial((a + b + c + d) * 0.25))
		for pair in pairs:
			_build_passage(pair["a"], pair["b"], pair["bend"], pair["scale"])
		for j in range(SIDES):
			_face(Vector3(0, TOP_Y, 0), _point(RINGS, j, 0), _point(RINGS, j + 1, 0), Vector3.UP)
			_face(Vector3(0, BOTTOM_Y, 0), _point(0, j, 0), _point(0, j + 1, 0), Vector3.DOWN)
	# Outer rim is broken into solid sections. Openings are actual empty space.
	# Each of six sectors has a seeded gap; neither left nor right is a boundary.
	var offset: int = rng.randi_range(0, SIDES - 1)
	for sector in range(6):
		if generator >= 6 and ((family == 2 and sector not in [0, 3]) or (family == 3 and sector % 2 == 1) or (family == 1 and sector == 4) or (family >= 4 and sector not in [1, 4])):
			continue
		var start: int = offset + sector * 16 + rng.randi_range(0, 2)
		var finish: int = offset + sector * 16 + rng.randi_range(10, 14)
		for i in range(RINGS):
			for j in range(start, finish):
				for shell in [1, 2]:
					var s: int = int(shell)
					var a := _point(i, j, s)
					var b := _point(i, j + 1, s)
					var c := _point(i + 1, j, s)
					var d := _point(i + 1, j + 1, s)
					var normal := _radial((a + b + c + d) * 0.25)
					_quad(a, b, c, d, -normal if s == 1 else normal)
			# Close the two exposed ends of the solid rock segment.
			for edge in [start, finish]:
				var e: int = int(edge)
				var tangent := _tangent(TAU * float(e) / SIDES)
				_quad(_point(i, e, 1), _point(i, e, 2), _point(i + 1, e, 1), _point(i + 1, e, 2), -tangent if e == start else tangent)
		for j in range(start, finish):
			_quad(_point(RINGS, j, 1), _point(RINGS, j, 2), _point(RINGS, j + 1, 1), _point(RINGS, j + 1, 2), Vector3.UP)
			_quad(_point(0, j, 1), _point(0, j, 2), _point(0, j + 1, 1), _point(0, j + 1, 2), Vector3.DOWN)
	grid.clear()
	triangle_count = int(vertices.size() / 3)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = Palette.recolor(colors, vertices, Palette.index_for(seed_value, generator))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	landscape = MeshInstance3D.new()
	landscape.mesh = mesh
	landscape.material_override = mat
	landscape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(landscape)
	rock_body = StaticBody3D.new()
	rock_body.collision_layer = ROCK_LAYER
	rock_body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var shape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
	shape.backface_collision = true
	collider.shape = shape
	rock_body.add_child(collider)
	add_child(rock_body)
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()

func near_mouth(theta: float, y: float) -> bool:
	var i: int = roundi((y - BOTTOM_Y) / (TOP_Y - BOTTOM_Y) * RINGS)
	var j: int = roundi(fposmod(theta, TAU) / TAU * SIDES)
	for rect in openings:
		if i >= rect.position.y - 1 and i <= rect.end.y + 1 and posmod(j - rect.position.x + 2, SIDES) <= rect.size.x + 4:
			return true
	return false

func _is_open(i: int, j: int) -> bool:
	for rect in openings:
		if i >= rect.position.y and i < rect.end.y and posmod(j - rect.position.x, SIDES) < rect.size.x:
			return true
	return false

func _mouth_perimeter(rect: Rect2i, mirror: bool) -> PackedVector3Array:
	var offsets: Array[Vector2i] = []
	for j in range(rect.size.x):
		offsets.append(Vector2i(j, 0))
	for i in range(rect.size.y):
		offsets.append(Vector2i(rect.size.x, i))
	for j in range(rect.size.x, 0, -1):
		offsets.append(Vector2i(j, rect.size.y))
	for i in range(rect.size.y, 0, -1):
		offsets.append(Vector2i(0, i))
	var result := PackedVector3Array()
	for offset in offsets:
		var j: int = rect.size.x - offset.x if mirror else offset.x
		result.append(_point(rect.position.y + offset.y, rect.position.x + j, 0))
	return result

func _ring_center(points: PackedVector3Array) -> Vector3:
	var center := Vector3.ZERO
	for point in points:
		center += point
	return center / float(points.size())

func _build_passage(first: Rect2i, second: Rect2i, bend: float, throat_scale: float) -> void:
	var a: PackedVector3Array = _mouth_perimeter(first, false)
	# Mirroring the angular coordinate prevents the rings twisting 180 degrees.
	var b: PackedVector3Array = _mouth_perimeter(second, true)
	var ca: Vector3 = _ring_center(a)
	var cb: Vector3 = _ring_center(b)
	var axis: Vector3 = (cb - ca).normalized()
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	var previous: PackedVector3Array = a
	var previous_center: Vector3 = ca
	for step in range(1, 9):
		var t: float = float(step) / 8.0
		var envelope: float = sin(PI * t)
		var center: Vector3 = ca.lerp(cb, t) + side * (bend * envelope)
		var ring := PackedVector3Array()
		if step == 8:
			ring = b
			center = cb
		else:
			for j in range(a.size()):
				var relative: Vector3 = (a[j] - ca).lerp(b[j] - cb, t)
				var jagged: float = detail.get_noise_3d(relative.x + center.x, relative.y + center.y, relative.z + center.z)
				ring.append(center + relative * (lerpf(1.0, throat_scale, envelope) + jagged * envelope * 0.15))
		for j in range(ring.size()):
			var k: int = (j + 1) % ring.size()
			var inward: Vector3 = (previous_center + center) * 0.5 - (previous[j] + previous[k] + ring[j] + ring[k]) * 0.25
			_quad(previous[j], previous[k], ring[j], ring[k], inward)
		previous = ring
		previous_center = center

func _radial(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.0, p.z).normalized()

func _tangent(theta: float) -> Vector3:
	return Vector3(-sin(theta), 0.0, cos(theta))

func radial_radius(theta: float, y: float, shell: int = 0) -> float:
	var x: float = cos(theta)
	var z: float = sin(theta)
	var n: float = broad.get_noise_3d(x * 1050.0, y, z * 1050.0)
	var d: float = detail.get_noise_3d(x * 1350.0, y, z * 1350.0)
	var ridge: float = sin(theta * 5.0 + phase + y * 0.0012)
	if shell == 0:
		return 760.0 + 300.0 * n + 83.0 * d + 135.0 * ridge + 105.0 * sin(y * 0.0018 + phase)
	var inner: float = 1950.0 + 400.0 * n + 105.0 * d + 170.0 * sin(theta * 4.0 - phase + y * 0.0008) + 105.0 * cos(y * 0.0012 - phase)
	return inner if shell == 1 else inner + 420.0 + 80.0 * ridge

func _point(i: int, j: int, shell: int) -> Vector3:
	return grid[shell][i * SIDES + posmod(j, SIDES)]

func _sample_point(i: int, j: int, shell: int) -> Vector3:
	# Integer modulo gives bit-identical positions on both sides of the seam.
	var theta: float = TAU * float(posmod(j, SIDES)) / SIDES
	var y: float = lerpf(BOTTOM_Y, TOP_Y, float(i) / RINGS)
	var radius: float = radial_radius(theta, y, shell)
	# Irregular silhouette; the very top remains below the launch point.
	var top_weight: float = smoothstep(0.75, 1.0, float(i) / RINGS)
	if shell == 0:
		radius *= 1.0 - 0.32 * top_weight
	var crown: float = (sin(theta * 3.0 + phase) * 125.0 + sin(theta * 7.0 - phase) * 70.0) * top_weight
	return Vector3(cos(theta) * radius, y + crown, sin(theta) * radius)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	_face(a, b, c, normal)
	_face(b, d, c, normal)

func _face(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	if normal.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	var p: Vector3 = (a + b + c) / 3.0
	var n: float = broad.get_noise_3d(p.x, p.y, p.z)
	var col := Color("345c60").lerp(Color("697d88"), clampf(0.48 + n + (1.0 - absf(normal.y)) * 0.17, 0.0, 1.0))
	col = col.lerp(Color("8ba898"), maxf(normal.y, 0.0) * 0.65)
	col = col.lerp(Color("d8e5df"), smoothstep(7100.0, 9000.0, p.y) * maxf(normal.y, 0.0) * 0.8)
	var variation: float = detail.get_noise_3d(p.x, p.y, p.z) * 0.12
	col = Color(clampf(col.r + variation, 0.0, 1.0), clampf(col.g + variation, 0.0, 1.0), clampf(col.b + variation, 0.0, 1.0))
	lowest_y = minf(lowest_y, minf(a.y, minf(b.y, c.y)))
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	for k in range(3):
		normals.append(normal)
		colors.append(col)
