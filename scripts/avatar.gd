extends Node3D
## Low-poly wingsuit silhouette, drawn only in the chase cameras. It has no collision body,
## no physics role and never changes steering; it only follows the flight pose.
const BODY_COLOR: Color = Color("1f3a42")
const WING_COLOR: Color = Color("cfe6e0")

func _ready() -> void:
	# Local forward is -Z, matching the flight camera.
	_add_part(_capsule(0.20, 1.5), Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0), BODY_COLOR)
	_add_part(_sphere(0.17), Vector3(0.0, 0.04, -0.92), Vector3.ZERO, BODY_COLOR)
	_add_part(_box(Vector3(3.0, 0.05, 1.05)), Vector3(0.0, 0.0, 0.05), Vector3.ZERO, WING_COLOR)
	_add_part(_box(Vector3(0.6, 0.05, 0.45)), Vector3(0.0, 0.0, 0.95), Vector3.ZERO, BODY_COLOR)

func _capsule(radius: float, height: float) -> Mesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 2
	return mesh

func _sphere(radius: float) -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	return mesh

func _box(size: Vector3) -> Mesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _add_part(mesh: Mesh, at: Vector3, euler: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.rotation = euler
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	part.material_override = material
	add_child(part)
