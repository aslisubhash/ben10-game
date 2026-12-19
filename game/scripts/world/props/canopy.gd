class_name Canopy
extends Node3D
## Extendable walkway canopy (manual alternative to the mana shield).

var size: Vector3 = Vector3(5.0, 0.3, 18.0)
var _body: StaticBody3D


func _ready() -> void:
	_body = Art.solid_box(self, Vector3.ZERO, size, Color("#3a8a7a"))
	for x in [-size.x * 0.5, size.x * 0.5]:
		for z in [-size.z * 0.5 + 0.5, size.z * 0.5 - 0.5]:
			var post := Art.box_mesh(Vector3(0.2, 3.5, 0.2), Color("#2a5a52"))
			post.position = Vector3(x, -1.75, z)
			_body.add_child(post)
	add_to_group("prop")
	world_refresh()


func extended() -> bool:
	return GameState.has_flag("canopy_extended")


func world_refresh() -> void:
	visible = extended()
	_body.collision_layer = Layers.WORLD if extended() else 0


## True if a falling point is stopped by the canopy roof.
func blocks(p: Vector3) -> bool:
	if not extended():
		return false
	var local := to_local(p)
	return absf(local.x) <= size.x * 0.5 + 0.3 and absf(local.z) <= size.z * 0.5 + 0.3 and local.y <= 0.4 and local.y > -3.0
