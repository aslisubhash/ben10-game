class_name BridgeLatch
extends Prop
## The jammed locking pin that holds the bridge leaf. Melted by a heat utility
## (tag "meltable") once the tram power is off. Opens once.

var _seam: MeshInstance3D


func _ready() -> void:
	object_id = "bridge_latch"
	tags = ["meltable"]
	var housing := Art.box_mesh(Vector3(1.4, 1.6, 1.4), Color("#5a5f66"))
	housing.position.y = 0.8
	add_child(housing)
	_seam = Art.box_mesh(Vector3(1.5, 0.25, 1.5), Color("#ff7a1a"), 1.5)
	_seam.position.y = 1.0
	add_child(_seam)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD | Layers.HITBOX
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.4, 1.6, 1.4)
	cs.shape = bs
	cs.position.y = 0.8
	body.add_child(cs)
	add_child(body)
	register()
	world_refresh()


func apply_ability(executor: String, _player: Node) -> String:
	if executor != "melt_seam":
		return "No effect"
	if GameState.has_flag("latch_open"):
		return "already_open"  # second cast on an open seam costs nothing
	if not GameState.has_flag("power_off"):
		return "The tram line is still live. Cut the power first."
	GameState.emit_event("latch_opened", {"method": "melt"})
	world_refresh()
	return ""


func world_refresh() -> void:
	var revealed := GameState.has_flag("power_off")
	var open := GameState.has_flag("latch_open")
	_seam.visible = revealed
	_seam.material_override = Art.mat(Color("#3a3a3a") if open else Color("#ff7a1a"), 0.0 if open else 1.5)
	_seam.position.y = 0.4 if open else 1.0


func focus_point() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)
