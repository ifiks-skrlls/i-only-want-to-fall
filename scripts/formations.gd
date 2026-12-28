extends Node3D
## Seeded rock bridges, spurs and hollow volumetric passages.
const Palette = preload("res://scripts/palette.gd")
const TerrainScript = preload("res://scripts/terrain.gd")
const SIDES: int = 14
const ROCK_LAYER: int = 2
var rng := RandomNumberGenerator.new()
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var mesh_instance: MeshInstance3D
var rock_body: StaticBody3D
var triangle_count: int = 0
var lowest_y: float = INF
var arch_count: int = 0
var tunnel_count: int = 0
var pillar_count: int = 0
var special_count: int = 0
var connected_generation: bool = false
var primary_anchors: Array[PackedVector3Array] = []
var secondary_anchors: Array[PackedVector3Array] = []
var connection_count: int = 0
var dense_bridges: bool = false
var straight_bridges: bool = false
var cathedral_network: bool = false
var bridge_pairs: Array[PackedVector3Array] = []
var urban_detail: bool = false
var urban_faces: Array[Dictionary] = []

func build(seed_value: int, terrain: TerrainScript) -> void:
	if is_instance_valid(mesh_instance):
		mesh_instance.free()
	if is_instance_valid(rock_body):
		rock_body.free()
	rng.seed = seed_value + 98317
	connected_generation = terrain.generator >= 82 and terrain.family != 0
	dense_bridges = terrain.generator >= 90 and terrain.family == 1
	straight_bridges = terrain.generator >= 100 and terrain.family == 1
	cathedral_network = terrain.generator >= 100 and terrain.family == 3
	urban_detail = terrain.generator >= 101 and terrain.family == 1
	urban_faces.clear()
	bridge_pairs.clear()
	primary_anchors.clear()
	secondary_anchors.clear()
	connection_count = 0
	lowest_y = INF
	vertices = PackedVector3Array()
	normals = PackedVector3Array()
	colors = PackedColorArray()
	arch_count = rng.randi_range(17, 23)
	tunnel_count = rng.randi_range(9, 14)
	pillar_count = rng.randi_range(32, 44)
	special_count = 0
	if terrain.generator >= 6:
		# Spend the released triangle budget on a richer silhouette, not more nodes.
		arch_count = rng.randi_range(12, 17)
		tunnel_count = rng.randi_range(7, 10)
		pillar_count = rng.randi_range(18, 25)
	if terrain.generator >= 8 and terrain.family in [1, 2, 3]:
		# Distinct silhouettes: no shared radial catalogue on these three worlds.
		arch_count = 0
		tunnel_count = 0
		pillar_count = 0
		_build_distinct_family(terrain.family, terrain.generator >= 81)
	else:
		# No designated racing line. Seeded shapes may intersect each other or the
		# surrounding terrain, including partially or entirely obstructed holes.
		for i in range(arch_count):
			var theta: float = rng.randf_range(0.0, TAU)
			var y: float = rng.randf_range(650.0, 7950.0)
			if terrain.generator >= 6:
				theta = _prefer_clear_mouth(terrain, theta, y)
			_bridge(terrain, theta, y)
		for i in range(tunnel_count):
			var theta: float = rng.randf_range(0.0, TAU)
			var y: float = rng.randf_range(650.0, 7900.0)
			if terrain.generator >= 6:
				theta = _prefer_clear_mouth(terrain, theta, y)
			_tunnel(terrain, theta, y)
		for i in range(pillar_count):
			var theta: float = rng.randf_range(0.0, TAU)
			var y: float = rng.randf_range(450.0, 8150.0)
			if terrain.generator >= 6:
				theta = _prefer_clear_mouth(terrain, theta, y)
			_spur(terrain, theta, y)
		if terrain.generator >= 6:
			_build_family(terrain)
	if terrain.generator >= 81 and terrain.family in [4, 5]:
		_fill_monument(terrain.family)
	if connected_generation:
		_connect_architecture(terrain.family)
	triangle_count = int(vertices.size() / 3)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = Palette.recolor(colors, vertices, Palette.index_for(seed_value, terrain.generator))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.material_override = mat
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)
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

func _radial(theta: float) -> Vector3:
	return Vector3(cos(theta), 0.0, sin(theta))

func _bridge(terrain: TerrainScript, theta: float, y: float) -> void:
	var radial := _radial(theta)
	var tangent := Vector3(-radial.z, 0.0, radial.x)
	var root: float = terrain.radial_radius(theta, y) - 220.0
	var reach: float = rng.randf_range(650.0, 1530.0)
	var rise: float = rng.randf_range(130.0, 380.0)
	var skew: float = rng.randf_range(-260.0, 260.0)
	var drop: float = rng.randf_range(-250.0, 160.0)
	var thickness: float = rng.randf_range(38.0, 115.0)
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for j in range(15):
		var t: float = float(j) / 14.0
		points.append(radial * (root + reach * t) + tangent * (skew * t + sin(t * PI) * 90.0) + Vector3.UP * (y + drop * t + sin(t * PI) * rise))
		radii.append(thickness * rng.randf_range(0.76, 1.24))
	_sweep(points, radii, Color("75888b"))
	# A second leg can turn the overhang into an actual arch or fork.
	if rng.randf() < 0.72:
		var end: Vector3 = points[points.size() - 1]
		var base := radial * (root + reach * rng.randf_range(0.60, 1.14)) + tangent * (skew + rng.randf_range(-150.0, 150.0)) + Vector3.UP * (y - rng.randf_range(180.0, 520.0))
		_sweep(PackedVector3Array([end, end.lerp(base, 0.5) + tangent * 60.0, base]), PackedFloat32Array([thickness, thickness * 0.84, thickness * 1.3]), Color("61777d"))

func _tunnel(terrain: TerrainScript, theta: float, y: float) -> void:
	var radial := _radial(theta)
	var tangent := Vector3(-radial.z, 0.0, radial.x)
	var root: float = terrain.radial_radius(theta, y)
	var center: Vector3 = radial * (root + rng.randf_range(120.0, 590.0)) + Vector3.UP * y
	var axis: Vector3 = (Vector3.DOWN * rng.randf_range(0.65, 1.30) + tangent * rng.randf_range(-0.85, 0.85) + radial * rng.randf_range(-0.52, 0.52)).normalized()
	var u: Vector3 = axis.cross(radial).normalized()
	var v: Vector3 = axis.cross(u).normalized()
	var radius: float = rng.randf_range(92.0, 235.0)
	var length: float = rng.randf_range(180.0, 460.0)
	var phase: float = rng.randf_range(0.0, TAU)
	var inner: Array[PackedVector3Array] = []
	var outer: Array[PackedVector3Array] = []
	var centers := PackedVector3Array()
	for i in range(7):
		var t: float = float(i) / 6.0
		var c: Vector3 = center + axis * ((t - 0.5) * length) + u * (sin(t * PI) * radius * 0.24)
		centers.append(c)
		var ring_in := PackedVector3Array()
		var ring_out := PackedVector3Array()
		for j in range(SIDES):
			var a: float = phase + TAU * float(j) / SIDES
			var direction: Vector3 = u * cos(a) + v * sin(a)
			var r: float = radius * rng.randf_range(0.66, 1.15)
			ring_in.append(c + direction * r)
			ring_out.append(c + direction * (r + rng.randf_range(35.0, 95.0)))
		inner.append(ring_in)
		outer.append(ring_out)
	for i in range(6):
		for j in range(SIDES):
			var k: int = (j + 1) % SIDES
			var normal: Vector3 = (outer[i][j] + outer[i][k]) * 0.5 - centers[i]
			_quad(outer[i][j], outer[i][k], outer[i + 1][j], outer[i + 1][k], normal, Color("788d90"))
			_quad(inner[i][j], inner[i][k], inner[i + 1][j], inner[i + 1][k], -normal, Color("536b70"))
	for j in range(SIDES):
		var k: int = (j + 1) % SIDES
		_quad(inner[0][j], inner[0][k], outer[0][j], outer[0][k], -axis, Color("899a99"))
		_quad(inner[6][j], inner[6][k], outer[6][j], outer[6][k], axis, Color("899a99"))
	# Anchor to the massif. An anchor or another formation may obstruct the hole.
	var anchor: Vector3 = radial * (root - 170.0) + Vector3.UP * (y + rng.randf_range(-160.0, 160.0))
	var wall_point: Vector3 = outer[3][rng.randi_range(0, SIDES - 1)]
	_sweep(PackedVector3Array([anchor, anchor.lerp(wall_point, 0.5), wall_point]), PackedFloat32Array([radius * 0.65, radius * 0.40, radius * 0.24]), Color("61777d"))

func _spur(terrain: TerrainScript, theta: float, y: float) -> void:
	var radial := _radial(theta)
	var tangent := Vector3(-radial.z, 0.0, radial.x)
	var root: float = terrain.radial_radius(theta, y) - 160.0
	var reach: float = rng.randf_range(260.0, 900.0)
	var tilt: float = rng.randf_range(-330.0, 330.0)
	var thickness: float = rng.randf_range(55.0, 155.0)
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for j in range(9):
		var t: float = float(j) / 8.0
		points.append(radial * (root + reach * t) + Vector3.UP * (y + tilt * t) + tangent * (sin(t * PI) * 75.0))
		radii.append(thickness * lerpf(1.28, 0.09, t) * rng.randf_range(0.82, 1.15))
	_sweep(points, radii, Color("61777d"))

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, tint: Color) -> void:
	_face(a, b, c, outward, tint)
	_face(b, d, c, outward, tint)

func _sweep(points: PackedVector3Array, radii: PackedFloat32Array, tint: Color, sides: int = SIDES, radial_jitter: float = 1.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var axis := Vector3.ZERO
	var phase: float = rng.randf_range(0.0, TAU)
	for i in range(points.size()):
		var tangent: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		axis = (axis - tangent * axis.dot(tangent)).normalized()
		if axis.length_squared() < 0.5:
			axis = tangent.cross(Vector3.UP if absf(tangent.y) < 0.85 else Vector3.RIGHT).normalized()
		var other: Vector3 = tangent.cross(axis).normalized()
		var ring := PackedVector3Array()
		for j in range(sides):
			var theta: float = phase + TAU * float(j) / sides
			var radius: float = radii[i] * (rng.randf_range(0.86, 1.13) if radial_jitter == 1.0 else rng.randf_range(1.0 - 0.14 * radial_jitter, 1.0 + 0.13 * radial_jitter))
			ring.append(points[i] + (axis * cos(theta) + other * sin(theta)) * radius)
		rings.append(ring)
	for i in range(rings.size() - 1):
		for j in range(sides):
			var k: int = (j + 1) % sides
			var a: Vector3 = rings[i][j]
			var b: Vector3 = rings[i][k]
			var c: Vector3 = rings[i + 1][j]
			var d: Vector3 = rings[i + 1][k]
			var center: Vector3 = (points[i] + points[i + 1]) * 0.5
			_face(a, b, c, (a + b + c) / 3.0 - center, tint)
			_face(b, d, c, (b + d + c) / 3.0 - center, tint)
	var last: int = rings.size() - 1
	for j in range(sides):
		var k: int = (j + 1) % sides
		_face(points[0], rings[0][j], rings[0][k], points[0] - points[1], tint)
		_face(points[last], rings[last][j], rings[last][k], points[last] - points[last - 1], tint)

func _face(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, tint: Color) -> void:
	# Godot's front winding is clockwise. Orient both render and collision faces.
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	if normal.dot(outward) < 0.0:
		var swap: Vector3 = b
		b = c
		c = swap
		normal = -normal
	var variation: float = rng.randf_range(-0.045, 0.045)
	var col := tint.lerp(Color("d2ddd8"), maxf(normal.y, 0.0) * 0.20)
	col = Color(clampf(col.r + variation, 0.0, 1.0), clampf(col.g + variation, 0.0, 1.0), clampf(col.b + variation, 0.0, 1.0))
	lowest_y = minf(lowest_y, minf(a.y, minf(b.y, c.y)))
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	for i in range(3):
		normals.append(normal)
		colors.append(col)


func _prefer_clear_mouth(terrain: TerrainScript, theta: float, y: float) -> float:
	# A soft bias only: crossings and blocked entrances remain possible.
	if terrain.family == 0 and terrain.near_mouth(theta, y) and rng.randf() < 0.70:
		return theta + rng.randf_range(0.6, 1.2)
	return theta

func _build_family(terrain: TerrainScript) -> void:
	# Large silhouettes define the family before the smaller structures decorate it.
	if terrain.family == 1:
		for i in range(13):
			var a: float = TAU * float(i % 5) / 5.0 + rng.randf_range(-0.35, 0.35)
			var center: Vector3 = _radial(a) * rng.randf_range(350.0, 1000.0) + Vector3.UP * rng.randf_range(1100.0, 6900.0)
			_shard(center, rng.randf_range(1600.0, 3000.0), rng.randf_range(220.0, 490.0))
	elif terrain.family == 2:
		for i in range(23):
			var center: Vector3 = _radial(rng.randf_range(0.0, TAU)) * rng.randf_range(100.0, 1900.0) + Vector3.UP * (500.0 + float(i) * 330.0)
			_island(center, rng.randf_range(260.0, 580.0))
	elif terrain.family == 3:
		for i in range(12):
			var a: float = TAU * float(i % 6) / 6.0 + rng.randf_range(-0.28, 0.28)
			var center: Vector3 = _radial(a) * rng.randf_range(460.0, 1400.0) + Vector3.UP * rng.randf_range(1800.0, 6600.0)
			_tower(center, rng.randf_range(1400.0, 2700.0), rng.randf_range(130.0, 250.0))
	elif terrain.family == 4:
		# Kilometer-scale columns with varied crowns and intersecting aerial bridges.
		var phase: float = rng.randf_range(0.0, TAU)
		var crown_centers: Array[Vector3] = []
		for i in range(7):
			var a: float = phase + TAU * float(i) / 7.0 + rng.randf_range(-0.12, 0.12)
			var h: float = rng.randf_range(4100.0, 6400.0)
			var center: Vector3 = _radial(a) * rng.randf_range(930.0, 1550.0) + Vector3.UP * rng.randf_range(3650.0, 4450.0)
			var start: int = vertices.size()
			_tower(center, h, rng.randf_range(210.0, 360.0))
			_remember_group(start)
			crown_centers.append(center + Vector3.UP * h * rng.randf_range(0.12, 0.32))
		for i in range(7):
			if rng.randf() < 0.82:
				var a: Vector3 = crown_centers[i]
				var b: Vector3 = crown_centers[(i + 1) % 7]
				var middle: Vector3 = a.lerp(b, 0.5) + Vector3.UP * rng.randf_range(-180.0, 350.0)
				_sweep(PackedVector3Array([a, a.lerp(middle, 0.5), middle, middle.lerp(b, 0.5), b]), PackedFloat32Array([180.0, 135.0, 90.0, 145.0, 180.0]), Color("75888b"))
	elif terrain.family == 5:
		# Tilted, closed rings with real empty centers. Some are fractured arcs.
		for i in range(6):
			var center: Vector3 = _radial(rng.randf_range(0.0, TAU)) * rng.randf_range(100.0, 650.0) + Vector3.UP * (1150.0 + float(i) * 1160.0)
			var start: int = vertices.size()
			_megaring(center, rng.randf_range(780.0, 1500.0), rng.randf_range(95.0, 210.0), i % 3 != 1)
			_remember_group(start)
	# No fixed sequence or route: motif, height, azimuth, scale and pose are seeded.
	# Include every motif at least once, then choose more at random.
	for i in range(18):
		var theta: float = rng.randf_range(0.0, TAU)
		var y: float = rng.randf_range(650.0, 7450.0)
		theta = _prefer_clear_mouth(terrain, theta, y)
		var radial := _radial(theta)
		var r: float = rng.randf_range(450.0, 1800.0)
		if terrain.family == 0:
			r = terrain.radial_radius(theta, y) + rng.randf_range(160.0, 690.0)
		var center: Vector3 = radial * r + Vector3.UP * y
		var size: float = rng.randf_range(140.0, 320.0)
		var kind: int = i if i < 6 else rng.randi_range(0, 5)
		var start: int = vertices.size()
		match kind:
			0: _cross(center, theta, size)
			1: _tower(center, size * 3.0, size * 0.46)
			2: _fork(center, theta, size)
			3: _island(center, size)
			4: _spiral(center, theta, size)
			5: _shard(center, size * 3.5, size * 0.55)
		if i % 3 == 0:
			_remember_group(start, true)
		special_count += 1

func _cross(center: Vector3, theta: float, size: float) -> void:
	var side := _radial(theta)
	var axis: Vector3 = (Vector3.UP + side * rng.randf_range(-0.38, 0.38)).normalized()
	var arm: Vector3 = (Vector3(-side.z, 0.0, side.x) + Vector3.UP * rng.randf_range(-0.35, 0.35)).normalized()
	var width: float = size * rng.randf_range(0.16, 0.27)
	_sweep(PackedVector3Array([center - axis * size * 1.5, center, center + axis * size]), PackedFloat32Array([width * 1.1, width, width * 0.78]), Color("61777d"))
	_sweep(PackedVector3Array([center - arm * size, center, center + arm * size * rng.randf_range(0.7, 1.3)]), PackedFloat32Array([width * 0.65, width, width * 0.73]), Color("75888b"))

func _tower(center: Vector3, height: float, radius: float) -> void:
	var base: Vector3 = center - Vector3.UP * height * 0.5
	var crown: Vector3 = center + Vector3.UP * height * 0.5
	_sweep(PackedVector3Array([base, base.lerp(crown, 0.22), center, base.lerp(crown, 0.82), base.lerp(crown, 0.91), crown]), PackedFloat32Array([radius * 0.72, radius * 1.12, radius * 0.82, radius * 0.76, radius * 1.16, radius * 1.13]), Color("697d88"))
	var phase: float = rng.randf_range(0.0, TAU)
	var count: int = rng.randi_range(4, 6)
	for j in range(count):
		var foot: Vector3 = crown + _radial(phase + TAU * float(j) / count) * radius * 0.79 - Vector3.UP * radius * 0.18
		_sweep(PackedVector3Array([foot, foot + Vector3.UP * radius * rng.randf_range(0.45, 0.9)]), PackedFloat32Array([radius * 0.34, radius * 0.27]), Color("899a99"))

func _fork(center: Vector3, theta: float, size: float) -> void:
	var base: Vector3 = center - Vector3.UP * size
	_sweep(PackedVector3Array([base, center]), PackedFloat32Array([size * 0.27, size * 0.22]), Color("61777d"))
	for j in range(rng.randi_range(3, 5)):
		var direction := _radial(theta + TAU * float(j) / 5.0)
		var tip: Vector3 = center + direction * size * rng.randf_range(0.65, 1.2) + Vector3.UP * size * rng.randf_range(0.6, 1.5)
		_sweep(PackedVector3Array([center, center.lerp(tip, 0.6) + Vector3.UP * size * 0.1, tip]), PackedFloat32Array([size * 0.23, size * 0.15, size * 0.04]), Color("75888b"))

func _island(center: Vector3, radius: float) -> void:
	var top: Vector3 = center + Vector3.UP * radius * 0.36
	_sweep(PackedVector3Array([center - Vector3.UP * radius * 1.45, center - Vector3.UP * radius * 0.55, center, top]), PackedFloat32Array([radius * 0.08, radius * 0.58, radius, radius * 0.72]), Color("697d88"))

func _spiral(center: Vector3, theta: float, size: float) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for j in range(19):
		var t: float = float(j) / 18.0
		points.append(center + _radial(theta + t * TAU * 1.25) * size * lerpf(1.0, 0.7, t) + Vector3.UP * (t - 0.5) * size * 2.6)
		radii.append(size * rng.randf_range(0.12, 0.2))
	_sweep(points, radii, Color("75888b"))

func _shard(center: Vector3, height: float, radius: float) -> void:
	var tilt: Vector3 = _radial(rng.randf_range(0.0, TAU)) * radius * 0.8
	_sweep(PackedVector3Array([center - Vector3.UP * height * 0.5 - tilt, center - Vector3.UP * height * 0.24, center + tilt * 0.35, center + Vector3.UP * height * 0.28 + tilt, center + Vector3.UP * height * 0.5 + tilt]), PackedFloat32Array([radius * 0.12, radius * 0.74, radius, radius * 0.62, radius * 0.1]), Color("61777d"))

func _megaring(center: Vector3, radius: float, thickness: float, closed: bool) -> void:
	var theta: float = rng.randf_range(0.0, TAU)
	var u: Vector3 = _radial(theta)
	var tilt: float = rng.randf_range(-0.62, 0.62)
	var v: Vector3 = Vector3(-u.z, 0.0, u.x) * cos(tilt) + Vector3.UP * sin(tilt)
	var normal: Vector3 = u.cross(v).normalized()
	var phase: float = rng.randf_range(0.0, TAU)
	var span: float = TAU if closed else rng.randf_range(4.1, 5.6)
	var count: int = 36
	var rings: Array[PackedVector3Array] = []
	var centers := PackedVector3Array()
	for i in range(count if closed else count + 1):
		var t: float = float(i) / float(count)
		var a: float = phase + span * t
		var radial: Vector3 = u * cos(a) + v * sin(a)
		var c: Vector3 = center + radial * radius * (1.0 + 0.07 * sin(a * 3.0)) + normal * (sin(a * 2.0) * radius * 0.045)
		centers.append(c)
		var ring := PackedVector3Array()
		for j in range(SIDES):
			var b: float = TAU * float(j) / float(SIDES)
			ring.append(c + (radial * cos(b) + normal * sin(b)) * thickness * rng.randf_range(0.76, 1.21))
		rings.append(ring)
	for i in range(count):
		var next: int = (i + 1) % rings.size()
		for j in range(SIDES):
			var k: int = (j + 1) % SIDES
			var outward: Vector3 = (rings[i][j] + rings[i][k] + rings[next][j] + rings[next][k]) * 0.25 - (centers[i] + centers[next]) * 0.5
			_quad(rings[i][j], rings[i][k], rings[next][j], rings[next][k], outward, Color("697d88"))
	if not closed:
		var last: int = rings.size() - 1
		for j in range(SIDES):
			var k: int = (j + 1) % SIDES
			_face(centers[0], rings[0][j], rings[0][k], centers[0] - centers[1], Color("899a99"))
			_face(centers[last], rings[last][j], rings[last][k], centers[last] - centers[last - 1], Color("899a99"))

# A thick, faceted plate with shared vertices, actual openings and closed edges.
# u and v are orthonormal axes; n is the normal to the plate. Cells removed from
# the grid create a real opening in both visual and collision surfaces.
func _plate(center: Vector3, u: Vector3, v: Vector3, width: float, length: float, thickness: float, windowed: bool, tint: Color, rich: bool = false, columns: bool = false, anchor_kind: int = 0) -> void:
	var start: int = vertices.size()
	var NX: int = 12 if rich else 8
	var NY: int = 10 if rich else 6
	var n: Vector3 = u.cross(v).normalized()
	if n.y < -0.5:
		n = -n
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	for j in range(NY + 1):
		for i in range(NX + 1):
			var x: float = (float(i) / NX - 0.5) * width
			var y: float = (float(j) / NY - 0.5) * length
			var point: Vector3 = center + u * (x + rng.randf_range(-0.16, 0.16) * width / NX) + v * (y + rng.randf_range(-0.16, 0.16) * length / NY)
			var rough: float = rng.randf_range(-0.12, 0.12) * thickness
			top.append(point + n * (thickness * 0.5 + rough))
			bottom.append(point - n * (thickness * rng.randf_range(0.44, 0.64) - rough))
	var cells: Dictionary = {}
	var hole_x: int = rng.randi_range(2, 3)
	var hole_y: int = rng.randi_range(1, 3)
	var hole_w: int = rng.randi_range(2, 3)
	var hole_h: int = 2
	var holes: Array[Rect2i] = []
	if rich and windowed:
		# Four separated quadrants, with at least one solid cell between holes.
		for row in range(2):
			for col in range(2):
				if row == 1 and col == 1 and rng.randf() < 0.35:
					continue
				holes.append(Rect2i(1 + col * 6 + rng.randi_range(0, 1), 1 + row * 5, rng.randi_range(2, 3), rng.randi_range(2, 3)))
	elif windowed:
		holes.append(Rect2i(hole_x, hole_y, hole_w, hole_h))
	for j in range(NY):
		for i in range(NX):
			var cut: bool = false
			for hole in holes:
				if hole.has_point(Vector2i(i, j)):
					cut = true
					break
			if cut:
				continue
			# Historical bevels only; rich plates retain the corner to avoid diagonal hole contacts.
			if not rich and (i == 0 or i == NX - 1) and (j == 0 or j == NY - 1):
				continue
			cells[Vector2i(i, j)] = true
	for key in cells:
		var cell: Vector2i = key
		var a: int = cell.y * (NX + 1) + cell.x
		var b: int = a + 1
		var c: int = a + NX + 1
		var d: int = c + 1
		_quad(top[a], top[b], top[c], top[d], n, tint)
		_quad(bottom[a], bottom[b], bottom[c], bottom[d], -n, tint.darkened(0.12))
		if not cells.has(cell + Vector2i(-1, 0)):
			_quad(top[a], top[c], bottom[a], bottom[c], -u, tint)
		if not cells.has(cell + Vector2i(1, 0)):
			_quad(top[b], top[d], bottom[b], bottom[d], u, tint)
		if not cells.has(cell + Vector2i(0, -1)):
			_quad(top[a], top[b], bottom[a], bottom[b], -v, tint)
		if not cells.has(cell + Vector2i(0, 1)):
			_quad(top[c], top[d], bottom[c], bottom[d], v, tint)
	special_count += 1
	if anchor_kind != 0:
		_remember_group(start, anchor_kind == 2)
	if columns:
		# Anchor each needle to a real solid surface, never directly in a hole.
		var candidates: Array = cells.keys()
		var count: int = (24 if anchor_kind == 1 else 15) if connected_generation else 11
		for index in range(mini(count, candidates.size())):
			var pick: int = rng.randi_range(0, candidates.size() - 1)
			var cell: Vector2i = candidates.pop_at(pick)
			var a: int = cell.y * (NX + 1) + cell.x
			var root: Vector3 = (top[a] + top[a + 1] + top[a + NX + 1] + top[a + NX + 2]) * 0.25 - n * 18.0
			if connected_generation:
				# Midpoint of the shared diagonal is on the actual triangulated surface.
				root = (top[a + 1] + top[a + NX + 1]) * 0.5 - n * 25.0
				_greek_column(root, u, v, anchor_kind == 1)
				pillar_count += 1
				continue
			var height: float = rng.randf_range(190.0, 560.0)
			var tip: Vector3 = root + Vector3.UP * height + u * rng.randf_range(-90.0, 90.0) + v * rng.randf_range(-65.0, 65.0)
			var radius: float = rng.randf_range(24.0, 66.0)
			_sweep(PackedVector3Array([root, root.lerp(tip, 0.55), tip]), PackedFloat32Array([radius * 1.25, radius, radius * 0.22]), Color("61777d"))
			pillar_count += 1

func _build_distinct_family(kind: int, rich: bool = false) -> void:
	var phase: float = rng.randf_range(0.0, TAU)
	var u: Vector3 = _radial(phase)
	var side: Vector3 = Vector3(-u.z, 0.0, u.x)
	match kind:
		1: # Cordillera: deep faults between upright, broad tectonic plates.
			for tier in range(3):
				var y: float = 1700.0 + tier * 2600.0
				var heading: float = phase + rng.randf_range(-0.40, 0.40) + tier * 0.32
				var along: Vector3 = _radial(heading)
				var across: Vector3 = Vector3(-along.z, 0.0, along.x)
				for j in range(3):
					var tilt: float = rng.randf_range(-0.27, 0.27)
					var vertical: Vector3 = Vector3.UP * cos(tilt) + across * sin(tilt)
					var center: Vector3 = across * (float(j - 1) * rng.randf_range(1000.0, 1350.0)) + along * rng.randf_range(-650.0, 650.0) + Vector3.UP * (y + rng.randf_range(-250.0, 250.0))
					_plate(center, along, vertical, rng.randf_range(2500.0, 3800.0), rng.randf_range(2200.0, 3000.0), rng.randf_range(180.0, 340.0), (true if rich else rng.randf() < 0.55), Color("61777d"), rich, false, 1)
				# Jagged subsidiary slabs at the ends of the great faults.
				for j in range(2):
					var center: Vector3 = along * rng.randf_range(-1700.0, 1700.0) + across * rng.randf_range(-1300.0, 1300.0) + Vector3.UP * (y + rng.randf_range(-550.0, 550.0))
					_shard(center, rng.randf_range(1300.0, 2200.0), rng.randf_range(180.0, 320.0))
					special_count += 1
		2: # Archipelago: wide, near-horizontal shelves and alternate descent holes.
			for i in range(9):
				var heading: float = phase + rng.randf_range(-0.40, 0.40) + i * 0.34
				var long_axis: Vector3 = _radial(heading)
				var cross_axis: Vector3 = Vector3(-long_axis.z, 0.0, long_axis.x)
				var tilt: float = rng.randf_range(-0.11, 0.11)
				var along: Vector3 = long_axis * cos(tilt) + Vector3.UP * sin(tilt)
				var y: float = 700.0 + i * 850.0
				var offset: float = (-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(450.0, 1050.0)
				var center: Vector3 = long_axis * offset + cross_axis * rng.randf_range(-550.0, 550.0) + Vector3.UP * y
				_plate(center, along, cross_axis, rng.randf_range(2700.0, 4000.0), rng.randf_range(1300.0, 2000.0), rng.randf_range(140.0, 260.0), true, Color("788d90"), rich, rich, 1)
				# Hanging rocky roots give the shelves depth without turning them into towers.
				for j in range(2):
					var root: Vector3 = center + long_axis * (float(j * 2 - 1) * rng.randf_range(550.0, 1100.0)) - Vector3.UP * 110.0
					var tip: Vector3 = root - Vector3.UP * rng.randf_range(300.0, 680.0) + cross_axis * rng.randf_range(-160.0, 160.0)
					_sweep(PackedVector3Array([root, root.lerp(tip, 0.44), tip]), PackedFloat32Array([180.0, 120.0, 18.0]), Color("61777d"))
					special_count += 1
				# Smaller terraces extend some levels, leaving lateral gaps to explore.
				if rng.randf() < 0.55:
					var flank: float = -1.0 if rng.randf() < 0.5 else 1.0
					var satellite: Vector3 = center + cross_axis * flank * rng.randf_range(1250.0, 1850.0) + long_axis * rng.randf_range(-450.0, 450.0) - Vector3.UP * rng.randf_range(120.0, 360.0)
					_plate(satellite, along, cross_axis, rng.randf_range(1100.0, 1750.0), rng.randf_range(650.0, 1050.0), rng.randf_range(95.0, 160.0), rng.randf() < 0.45, Color("697d88"), rich, rich, 2)
		3: # Cathedral: vast pointed vaults, perforated walls and flying buttresses.
			for tier in range(3):
				var y: float = 1400.0 + tier * 2600.0
				var angle: float = phase + tier * rng.randf_range(0.20, 0.56)
				var across: Vector3 = _radial(angle)
				var nave: Vector3 = Vector3(-across.z, 0.0, across.x)
				var origin: Vector3 = u * rng.randf_range(-400.0, 400.0) + side * rng.randf_range(-350.0, 350.0) + Vector3.UP * y
				var span: float = rng.randf_range(760.0, 1080.0)
				var height: float = rng.randf_range(1500.0, 2100.0)
				for j in range(4):
					var base: Vector3 = origin + nave * (float(j) - 1.5) * rng.randf_range(620.0, 780.0)
					var start: int = vertices.size()
					_vault(base, across, span, height, rng.randf_range(70.0, 115.0))
					_remember_group(start)
					for sign_value in [-1.0, 1.0]:
						var sign_dir: float = float(sign_value)
						var foot: Vector3 = base + across * sign_dir * (span + 430.0) - Vector3.UP * height * 0.45
						var shoulder: Vector3 = base + across * sign_dir * span * 0.78 + Vector3.UP * height * 0.36
						_sweep(PackedVector3Array([foot, foot.lerp(shoulder, 0.55) + Vector3.UP * 150.0, shoulder]), PackedFloat32Array([125.0, 92.0, 64.0]), Color("61777d"))
						special_count += 1
				# Side walls with windows; sparse so the central nave stays recognizable.
				for sign_value in [-1.0, 1.0]:
					var center: Vector3 = origin + across * float(sign_value) * span * 1.04 + Vector3.UP * height * 0.10
					_plate(center, nave, Vector3.UP, rng.randf_range(1600.0, 2100.0), height * 0.70, 135.0, true, Color("697d88"), rich, false, 2)
				if rich:
					# Smaller transverse ribs, suspended tracery and narrow columns in the nave.
					for j in range(3):
						var center: Vector3 = origin + nave * ((float(j) - 1.0) * 640.0) + across * rng.randf_range(-220.0, 220.0) - Vector3.UP * rng.randf_range(220.0, 480.0)
						var start: int = vertices.size()
						_vault(center, nave, span * rng.randf_range(0.38, 0.65), height * rng.randf_range(0.42, 0.65), rng.randf_range(35.0, 58.0))
						_remember_group(start, true)
					for j in range(8):
						var center: Vector3 = origin + across * rng.randf_range(-span * 0.75, span * 0.75) + nave * rng.randf_range(-1150.0, 1150.0) + Vector3.UP * rng.randf_range(-380.0, 280.0)
						_shard(center, rng.randf_range(460.0, 1100.0), rng.randf_range(36.0, 85.0))
						pillar_count += 1
				# One broken transept gallery in some tiers, not a continuous horizontal world.
				if rng.randf() < 0.65:
					_plate(origin - Vector3.UP * height * 0.48, across, nave, span * 2.1, 550.0, 140.0, true, Color("788d90"))

func _vault(center: Vector3, across: Vector3, span: float, height: float, thickness: float) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	# Pointed Gothic silhouette: the two curved ribs meet high above the nave.
	for j in range(15):
		var t: float = float(j) / 14.0
		var x: float = (2.0 * t - 1.0) * span
		var crown: float = pow(1.0 - absf(2.0 * t - 1.0), 0.66)
		points.append(center + across * x + Vector3.UP * ((crown - 0.47) * height))
		radii.append(thickness * rng.randf_range(0.85, 1.18))
	_sweep(points, radii, Color("899a99"))
	arch_count += 1
	special_count += 1

func _fill_monument(kind: int) -> void:
	# Populate the air between the monumental silhouettes, not the whole sky.
	var phase: float = rng.randf_range(0.0, TAU)
	for tier in range(8):
		var y: float = 650.0 + tier * 940.0
		for j in range(4):
			var theta: float = phase + tier * 0.63 + j * TAU / 4.0 + rng.randf_range(-0.40, 0.40)
			var radial: Vector3 = _radial(theta)
			var tangent: Vector3 = Vector3(-radial.z, 0.0, radial.x)
			var center: Vector3 = radial * rng.randf_range(300.0, 1350.0) + Vector3.UP * (y + rng.randf_range(-180.0, 180.0))
			var start: int = vertices.size()
			if kind == 5 and j == 0:
				_megaring(center, rng.randf_range(190.0, 410.0), rng.randf_range(28.0, 58.0), rng.randf() < 0.65)
			elif kind == 4 and j % 2 == 0:
				# Narrow flying bridges, spanning gaps on different levels of the crown.
				var reach: float = rng.randf_range(260.0, 620.0)
				_sweep(PackedVector3Array([center - tangent * reach, center + Vector3.UP * rng.randf_range(-110.0, 150.0), center + tangent * reach]), PackedFloat32Array([65.0, 40.0, 55.0]), Color("75888b"))
			else:
				_shard(center, rng.randf_range(400.0, 1050.0), rng.randf_range(38.0, 100.0))
			if j % 2 == 0:
				_remember_group(start, true)
			special_count += 1


# A sculptural column with a stepped plinth, gently tapered shaft and capital.
# Low side count keeps the extra column forest affordable on mobile.
func _greek_column(root: Vector3, u: Vector3, v: Vector3, main_shelf: bool) -> void:
	var height: float = rng.randf_range(720.0, 1450.0) if main_shelf else rng.randf_range(550.0, 1100.0)
	height = minf(height, 8920.0 - root.y)
	var radius: float = rng.randf_range(27.0, 49.0) if main_shelf else rng.randf_range(22.0, 36.0)
	var tip: Vector3 = root + Vector3.UP * height + u * rng.randf_range(-25.0, 25.0) + v * rng.randf_range(-25.0, 25.0)
	var points := PackedVector3Array()
	for t in [0.0, 0.035, 0.075, 0.10, 0.89, 0.94, 0.975, 1.0]:
		points.append(root.lerp(tip, float(t)))
	_sweep(points, PackedFloat32Array([radius * 1.48, radius * 1.48, radius * 1.12, radius, radius * 0.82, radius * 1.16, radius * 1.55, radius * 1.55]), Color("879c9d"), 10, 0.12)

# Sample actual face centroids, inset along the outward normal. This avoids
# attaching a bridge to a bounding box or to the empty middle of a perforation.
# No RNG calls for historical generators, including the unchanged massif.
func _remember_group(start: int, secondary: bool = false) -> void:
	if not connected_generation:
		return
	var count: int = int((vertices.size() - start) / 3)
	if count <= 0:
		return
	var anchors := PackedVector3Array()
	var samples: int = mini(count, 32 if secondary else 64)
	for j in range(samples):
		var index: int = start + 3 * mini(count - 1, floori((float(j) + 0.5) * count / samples))
		var center: Vector3 = (vertices[index] + vertices[index + 1] + vertices[index + 2]) / 3.0
		anchors.append(center - normals[index] * 12.0)
		if urban_detail and not secondary and absf(normals[index].y) < 0.40:
			urban_faces.append({"point": center, "normal": normals[index], "group": primary_anchors.size()})
	if secondary:
		secondary_anchors.append(anchors)
	else:
		primary_anchors.append(anchors)

func _anchor_mean_y(points: PackedVector3Array) -> float:
	var total: float = 0.0
	for p in points:
		total += p.y
	return total / float(points.size())

func _best_link(first: PackedVector3Array, second: PackedVector3Array, height_bias: float, max_length: float) -> PackedVector3Array:
	var best: float = INF
	var pair := PackedVector3Array()
	for a in first:
		for b in second:
			var distance: float = a.distance_to(b)
			if distance < 140.0 or distance > max_length:
				continue
			var score: float = distance + absf((a.y + b.y) * 0.5 - height_bias) * 2.2
			if straight_bridges:
				score += absf(a.y - b.y) * 1.2
			if score < best:
				best = score
				pair = PackedVector3Array([a, b])
	return pair

func _emit_connection(pair: PackedVector3Array, kind: int, small: bool = false) -> void:
	if pair.size() != 2:
		return
	var a: Vector3 = pair[0]
	var b: Vector3 = pair[1]
	var length: float = a.distance_to(b)
	if straight_bridges and kind == 1:
		_straight_span(a, b, small)
		connection_count += 1
		special_count += 1
		bridge_pairs.append(pair)
		return
	var bend: Vector3 = Vector3.UP * minf(300.0, length * 0.18) * rng.randf_range(-0.55, 0.85)
	if kind == 5:
		# Long, gently twisting mineral strands preserve the intertwined-ring character.
		var sideways: Vector3 = (b - a).cross(Vector3.UP).normalized()
		bend += sideways * minf(260.0, length * 0.20) * rng.randf_range(-1.0, 1.0)
	var middle: Vector3 = a.lerp(b, 0.5) + bend
	var radius: float = rng.randf_range(26.0, 48.0) if small else rng.randf_range(55.0, 105.0)
	if kind == 3 or kind == 5:
		radius *= 0.72
	_sweep(PackedVector3Array([a, a.lerp(middle, 0.5), middle, middle.lerp(b, 0.5), b]), PackedFloat32Array([radius * 1.18, radius * 0.90, radius * 0.76, radius * 0.92, radius * 1.15]), Color("75888b"), 10)
	connection_count += 1
	if dense_bridges or cathedral_network:
		bridge_pairs.append(pair)
	special_count += 1

func _join_primary(i: int, j: int, kind: int, high: float = 0.0) -> void:
	var first: PackedVector3Array = primary_anchors[i]
	var second: PackedVector3Array = primary_anchors[j]
	var y: float = (_anchor_mean_y(first) + _anchor_mean_y(second)) * 0.5 + high
	_emit_connection(_best_link(first, second, y, 4400.0), kind)

func _connect_architecture(kind: int) -> void:
	var n: int = primary_anchors.size()
	if kind == 1 or kind == 3:
		# Link neighbouring slabs/vaults at multiple elevations within each tier.
		var per_tier: int = 3 if kind == 1 else 4
		for i in range(n - 1):
			if (i + 1) % per_tier != 0:
				_join_primary(i, i + 1, kind, rng.randf_range(-470.0, -260.0))
				_join_primary(i, i + 1, kind, rng.randf_range(300.0, 560.0))
			if i + per_tier < n and (i % per_tier == 1 or rng.randf() < 0.55):
				_join_primary(i, i + per_tier, kind)
	elif kind == 2 or kind == 5:
		# Inclined bridges and tendrils between successive floating levels.
		for i in range(n - 1):
			_join_primary(i, i + 1, kind, rng.randf_range(-160.0, 160.0))
			if i + 2 < n and rng.randf() < 0.45:
				_join_primary(i, i + 2, kind)
	elif kind == 4:
		# Connect adjacent tower bodies at lower/middle altitudes, not just crowns.
		for i in range(n):
			_join_primary(i, (i + 1) % n, kind, rng.randf_range(-1450.0, -550.0))
			if rng.randf() < 0.72:
				_join_primary(i, (i + 1) % n, kind, rng.randf_range(100.0, 680.0))
	# Tie some nearby secondary forms into the architecture; leave others floating.
	for secondary in secondary_anchors:
		var best: float = INF
		var pair := PackedVector3Array()
		var y: float = _anchor_mean_y(secondary)
		for primary in primary_anchors:
			var candidate: PackedVector3Array = _best_link(secondary, primary, y, 1650.0)
			if candidate.size() == 2:
				var distance: float = candidate[0].distance_to(candidate[1])
				if distance < best:
					best = distance
					pair = candidate
		_emit_connection(pair, kind, true)
	if dense_bridges:
		_add_tectonic_bridges()
	if straight_bridges:
		_add_network_links(kind, 30)
	if cathedral_network:
		_add_network_links(kind, 36)
	if urban_detail:
		_urban_infill()
	primary_anchors.clear()
	secondary_anchors.clear()

func _add_tectonic_bridges() -> void:
	# Supplement the original network, never replace it. Limit work and keep
	# alternative heights / gaps instead of stacking identical bridges.
	var n: int = primary_anchors.size()
	var added: int = 0
	for i in range(n):
		for step in [1, 2, 3, 4]:
			var j: int = i + int(step)
			if j >= n or added >= 24:
				continue
			if int(step) == 2 and i % 3 != 0:
				continue
			if int(step) == 4 and rng.randf() < 0.35:
				continue
			var first: PackedVector3Array = primary_anchors[i]
			var second: PackedVector3Array = primary_anchors[j]
			var middle_y: float = (_anchor_mean_y(first) + _anchor_mean_y(second)) * 0.5
			for height in [-950.0, 850.0]:
				if added >= 24:
					break
				var pair: PackedVector3Array = _distinct_bridge(first, second, middle_y + float(height) + rng.randf_range(-180.0, 180.0))
				if pair.size() == 2:
					_emit_connection(pair, 1, rng.randf() < 0.35)
					added += 1

func _distinct_bridge(first: PackedVector3Array, second: PackedVector3Array, target_y: float, separation: float = 280.0, max_span: float = 4400.0) -> PackedVector3Array:
	var best: float = INF
	var result := PackedVector3Array()
	for a in first:
		for b in second:
			var length: float = a.distance_to(b)
			if length < 230.0 or length > max_span:
				continue
			var score: float = length + absf((a.y + b.y) * 0.5 - target_y) * 2.6
			if straight_bridges:
				score += absf(a.y - b.y) * 1.2
			if score >= best:
				continue
			var duplicate: bool = false
			for previous in bridge_pairs:
				if (a.distance_to(previous[0]) < separation and b.distance_to(previous[1]) < separation) or (a.distance_to(previous[1]) < separation and b.distance_to(previous[0]) < separation):
					duplicate = true
					break
			if not duplicate:
				best = score
				result = PackedVector3Array([a, b])
	return result


func _straight_span(a: Vector3, b: Vector3, small: bool) -> void:
	# A capped rectangular beam; flat architectural faces, no curved centreline.
	var axis: Vector3 = (b - a).normalized()
	var side: Vector3 = axis.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.5:
		side = axis.cross(Vector3.RIGHT).normalized()
	var up: Vector3 = side.cross(axis).normalized()
	var width: float = rng.randf_range(38.0, 60.0) if small else rng.randf_range(58.0, 105.0)
	var depth: float = width * rng.randf_range(0.42, 0.72)
	var tint := Color("75888b")
	var first := PackedVector3Array([a - side * width - up * depth, a + side * width - up * depth, a + side * width + up * depth, a - side * width + up * depth])
	var last := PackedVector3Array([b - side * width - up * depth, b + side * width - up * depth, b + side * width + up * depth, b - side * width + up * depth])
	for i in range(4):
		var j: int = (i + 1) % 4
		var outward: Vector3 = (first[i] + first[j]) * 0.5 - a
		_quad(first[i], first[j], last[i], last[j], outward, tint)
	_quad(first[0], first[1], first[3], first[2], -axis, tint)
	_quad(last[0], last[1], last[3], last[2], axis, tint)

func _add_network_links(kind: int, limit: int) -> void:
	# Interleave levels and pairs before adding more links to the same tier.
	# Actual endpoints are sampled inside existing faces, with duplicate rejection.
	var n: int = primary_anchors.size()
	var added: int = 0
	var per_tier: int = 3 if kind == 1 else 4
	var separation: float = 190.0 if kind == 1 else 155.0
	var max_span: float = 4400.0 if kind == 1 else 3250.0
	for height in [-700.0, 700.0, 0.0]:
		for step in [1, per_tier, 2, per_tier + 1]:
			for i in range(n):
				if added >= limit:
					return
				var j: int = i + int(step)
				if j >= n:
					continue
				if int(step) < per_tier and floori(float(i) / per_tier) != floori(float(j) / per_tier):
					continue
				var first: PackedVector3Array = primary_anchors[i]
				var second: PackedVector3Array = primary_anchors[j]
				var middle: float = (_anchor_mean_y(first) + _anchor_mean_y(second)) * 0.5
				var pair: PackedVector3Array = _distinct_bridge(first, second, middle + float(height) + rng.randf_range(-160.0, 160.0), separation, max_span)
				if pair.size() == 2:
					_emit_connection(pair, kind, true)
					added += 1


func _urban_box(center: Vector3, right: Vector3, up: Vector3, front: Vector3, size: Vector3, tint: Color) -> void:
	# All detail is batched in the same mesh and the same collision body.
	var x: Vector3 = right * size.x * 0.5
	var y: Vector3 = up * size.y * 0.5
	var z: Vector3 = front * size.z * 0.5
	var a: Vector3 = center - x - y - z
	var b: Vector3 = center + x - y - z
	var c: Vector3 = center - x + y - z
	var d: Vector3 = center + x + y - z
	var e: Vector3 = center - x - y + z
	var f: Vector3 = center + x - y + z
	var g: Vector3 = center - x + y + z
	var h: Vector3 = center + x + y + z
	_quad(a, b, c, d, -front, tint)
	_quad(e, f, g, h, front, tint)
	_quad(a, e, c, g, -right, tint)
	_quad(b, f, d, h, right, tint)
	_quad(a, b, e, f, -up, tint)
	_quad(c, d, g, h, up, tint.lightened(0.08))

func _urban_infill() -> void:
	# Preserve original plates, windows and links. Grow relief only from sampled
	# solid faces. Space out the anchors, rather than covering the entire facade.
	var selected := PackedVector3Array()
	var tint := Color("657d86")
	for group in range(primary_anchors.size()):
		var choices: Array[Dictionary] = []
		for face in urban_faces:
			if int(face["group"]) == group:
				choices.append(face)
		var count: int = 0
		while not choices.is_empty() and count < 8:
			var face: Dictionary = choices.pop_at(rng.randi_range(0, choices.size() - 1))
			var p: Vector3 = face["point"]
			if p.y > 8150.0:
				continue
			var nearby: bool = false
			for old in selected:
				if old.distance_to(p) < 300.0:
					nearby = true
					break
			if nearby:
				continue
			selected.append(p)
			count += 1
			var n: Vector3 = face["normal"]
			var right: Vector3 = Vector3.UP.cross(n).normalized()
			var up: Vector3 = n.cross(right).normalized()
			var w: float = rng.randf_range(190.0, 470.0)
			var depth: float = rng.randf_range(220.0, 520.0)
			# Embed the base 50 m into the actual face; projecting terraces and fins.
			var root: Vector3 = p + n * (depth * 0.5 - 50.0)
			_urban_box(root, right, up, n, Vector3(w, 85.0, depth), tint)
			var height: float = rng.randf_range(140.0, 410.0)
			if count % 2 == 0:
				# Open rectangular frame attached to terrace; real opening, no filled face.
				for sign_value in [-1.0, 1.0]:
					_urban_box(root + right * float(sign_value) * w * 0.40 + up * height * 0.5, right, up, n, Vector3(48.0, height, 95.0), tint)
				_urban_box(root + up * height, right, up, n, Vector3(w, 55.0, 95.0), tint)
			else:
				_urban_box(root + up * height * 0.45 - n * depth * 0.18, right, up, n, Vector3(w * 0.55, height, depth * 0.55), tint.darkened(0.06))
			special_count += 1
	# Infill between slabs: attached suspended blocks and open frames along longer
	# bridges. Never alter the original bridge endpoints or force a flight path.
	var original_links: Array[PackedVector3Array] = bridge_pairs.duplicate()
	var occupied := PackedVector3Array()
	var infill: int = 0
	for pair in original_links:
		if infill >= 18:
			break
		var span: Vector3 = pair[1] - pair[0]
		if span.length() < 850.0 or absf(span.normalized().y) > 0.55:
			continue
		var p: Vector3 = pair[0].lerp(pair[1], rng.randf_range(0.32, 0.68))
		var too_close: bool = false
		for old in occupied:
			if old.distance_to(p) < 460.0:
				too_close = true
				break
		if too_close:
			continue
		occupied.append(p)
		infill += 1
		var along := Vector3(span.x, 0.0, span.z).normalized()
		var across: Vector3 = along.cross(Vector3.UP).normalized()
		var length: float = rng.randf_range(280.0, 600.0)
		var width: float = rng.randf_range(180.0, 340.0)
		var drop: float = rng.randf_range(180.0, 480.0)
		var foot: Vector3 = p - Vector3.UP * drop
		_urban_box(foot, along, Vector3.UP, across, Vector3(length, 70.0, width), tint)
		# A central hanger intersects the existing beam, with a platform below it.
		_urban_box(p - Vector3.UP * drop * 0.5, along, Vector3.UP, across, Vector3(85.0, drop + 50.0, 85.0), tint)
		for sign_value in [-1.0, 1.0]:
			var edge: Vector3 = foot + along * length * 0.39 * float(sign_value)
			_urban_box(edge + Vector3.UP * drop * 0.28, along, Vector3.UP, across, Vector3(55.0, drop * 0.58, 70.0), tint)
		_urban_box(foot + Vector3.UP * drop * 0.57, along, Vector3.UP, across, Vector3(length * 0.85, 52.0, 70.0), tint)
		special_count += 1
	urban_faces.clear()
