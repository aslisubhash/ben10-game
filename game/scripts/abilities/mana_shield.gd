class_name ManaShield
extends StaticBody3D
## Directional mana shield. Blocks hostile bolts, beams and falling debris in
## front of the caster; a rear attack bypasses it.

const RADIUS := 2.1
const DISTANCE := 1.8

var active: bool = false
var _mesh: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	top_level = true
	collision_layer = 0
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = RADIUS
	cyl.height = 0.25
	_shape.shape = cyl
	_shape.rotation.x = PI * 0.5
	add_child(_shape)
	_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RADIUS
	cm.bottom_radius = RADIUS
	cm.height = 0.08
	cm.radial_segments = 24
	_mesh.mesh = cm
	_mesh.material_override = Art.unshaded(Color(0.69, 0.42, 1.0, 0.45))
	_mesh.rotation.x = PI * 0.5
	add_child(_mesh)
	visible = false


func set_active(on: bool, origin: Vector3, dir: Vector3) -> void:
	active = on
	visible = on
	collision_layer = Layers.SHIELD if on else 0
	if on:
		add_to_group("mana_shield")
		var center := origin + dir.normalized() * DISTANCE
		global_transform = Transform3D(Basis(), center).looking_at(center + dir, Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT)
	elif is_in_group("mana_shield"):
		remove_from_group("mana_shield")


func blocks_point(p: Vector3) -> bool:
	if not active:
		return false
	var local := to_local(p)
	# A thick disc: anything within the radius and close to the shield plane.
	return Vector2(local.x, local.y).length() <= RADIUS + 0.4 and absf(local.z) <= 1.2
