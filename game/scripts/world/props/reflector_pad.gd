class_name ReflectorPad
extends Prop
## Mirror pad that can return the sentry beam once aligned: a crystal bridge
## raised over it, or the hand crank (persistent).

var crystal: Node = null
var _mirror: MeshInstance3D


func _ready() -> void:
	object_id = "reflector_pad"
	tags = ["bridge_socket", "reflector"]
	var base := Art.box_mesh(Vector3(3.0, 0.4, 3.0), Color("#3a4a5a"))
	base.position.y = 0.2
	add_child(base)
	_mirror = Art.box_mesh(Vector3(2.4, 1.6, 0.2), Color("#a8d8ff"), 0.3)
	_mirror.position.y = 1.2
	add_child(_mirror)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD | Layers.HITBOX
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 2.0, 3.0)
	cs.shape = bs
	cs.position.y = 1.0
	body.add_child(cs)
	body.set_meta("reflector", self)
	add_child(body)
	register()
	world_refresh()


func is_aligned() -> bool:
	return GameState.has_flag("reflector_cranked") or is_instance_valid(crystal)


func apply_ability(executor: String, _player: Node) -> String:
	if executor != "raise_bridge":
		return "No effect"
	return ""  # the ability runner spawns the crystal and calls attach_crystal


func attach_crystal(s: Node) -> void:
	crystal = s
	world_refresh()


func structure_removed(_s: Node) -> void:
	crystal = null
	world_refresh()


func world_refresh() -> void:
	var aligned := is_aligned()
	_mirror.rotation.y = deg_to_rad(-55.0) if aligned else deg_to_rad(20.0)
	_mirror.material_override = Art.mat(Color("#d8f8ff") if aligned else Color("#a8d8ff"), 1.0 if aligned else 0.3)


func focus_point() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)
