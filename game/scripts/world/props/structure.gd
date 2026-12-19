class_name CrystalStructure
extends AnimatableBody3D
## A temporary solid structure (crystal bridge, ramp, mana bridge). Two may
## coexist per owner. An occupied structure waits for a safe exit before dissolving.

var lifetime: float = 15.0
var kind: String = "bridge"
var socket: Node = null
var _age: float = 0.0
var _mesh: MeshInstance3D
var _dissolving: bool = false
var color: Color = Color("#5ae0d0")


func setup(p_kind: String, size: Vector3, p_color: Color, p_lifetime: float) -> CrystalStructure:
	kind = p_kind
	color = p_color
	lifetime = p_lifetime
	collision_layer = Layers.WORLD | Layers.STRUCTURE
	sync_to_physics = false
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	add_child(cs)
	_mesh = Art.box_mesh(size, color, 0.5)
	add_child(_mesh)
	add_to_group("structure")
	return self


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime - 2.0 and not _dissolving:
		_mesh.material_override = Art.mat(color.lightened(0.4), 1.5)
	if _age >= lifetime and not _dissolving:
		if _occupied():
			return  # wait for a safe exit
		_dissolving = true
		if socket and socket.has_method("structure_removed"):
			socket.structure_removed(self)
		queue_free()


func dissolve_now() -> void:
	_age = lifetime


func _occupied() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var bs := BoxShape3D.new()
	var size: Vector3 = (get_child(0) as CollisionShape3D).shape.size
	bs.size = size + Vector3(0, 2.0, 0)
	q.shape = bs
	q.transform = global_transform.translated(Vector3(0, 1.0, 0))
	q.collision_mask = Layers.PLAYER | Layers.NPC
	return get_world_3d().direct_space_state.intersect_shape(q, 1).size() > 0
