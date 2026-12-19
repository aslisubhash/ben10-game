class_name FuseCap
extends Prop
## An exposed fuse cap on a tram pole. Any hit while the line is live breaks it.

var _cap: MeshInstance3D
var _spark: MeshInstance3D
var _t: float = 0.0


func setup(id: String) -> FuseCap:
	object_id = id
	tags = ["fuse_cap"]
	return self


func _ready() -> void:
	var pole := Art.cylinder_mesh(0.18, 7.0, Color("#4a5058"))
	pole.position.y = 3.5
	add_child(pole)
	var arm := Art.box_mesh(Vector3(2.4, 0.2, 0.2), Color("#4a5058"))
	arm.position = Vector3(0, 7.0, 0)
	add_child(arm)
	_cap = Art.cylinder_mesh(0.45, 0.7, Color("#ffd23a"), 1.2)
	_cap.position = Vector3(0, 7.55, 0)
	add_child(_cap)
	_spark = Art.sphere_mesh(0.25, Color("#fff6a0"), 3.0, 6)
	_spark.position = Vector3(0.5, 7.7, 0)
	add_child(_spark)
	var hit := StaticBody3D.new()
	hit.collision_layer = Layers.HITBOX | Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.2, 1.4, 1.2)
	cs.shape = bs
	cs.position = Vector3(0, 7.55, 0)
	hit.add_child(cs)
	var pcs := CollisionShape3D.new()
	var ps := CylinderShape3D.new()
	ps.radius = 0.2
	ps.height = 7.0
	pcs.shape = ps
	pcs.position.y = 3.5
	hit.add_child(pcs)
	add_child(hit)
	register()
	world_refresh()


func is_broken() -> bool:
	return GameState.has_flag("power_off") or GameState.has_flag("fuse_" + object_id)


func take_hit(info: Dictionary) -> void:
	if is_broken():
		return
	GameState.emit_event("fuse_cap_broken", {"id": object_id, "kind": info.get("kind", "")})
	world_refresh()


func world_refresh() -> void:
	var broken := is_broken()
	_cap.material_override = Art.mat(Color("#2a2a2a") if broken else Color("#ffd23a"), 0.0 if broken else 1.2)
	_spark.visible = not broken


func _process(delta: float) -> void:
	if _spark.visible:
		_t += delta
		_spark.scale = Vector3.ONE * (0.6 + 0.5 * absf(sin(_t * 17.0)))


func focus_point() -> Vector3:
	return global_position + Vector3(0, 7.5, 0)
