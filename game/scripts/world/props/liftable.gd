class_name Liftable
extends Prop
## Loose debris that a strong form can lift and throw.

var _body: StaticBody3D


func _ready() -> void:
	tags = ["liftable"]
	if object_id == "":
		object_id = "rubble_%d" % get_index()
	_body = Art.solid_box(self, Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.6), Color("#7a6a5a"))
	register()


func set_carried(on: bool) -> void:
	_body.collision_layer = 0 if on else Layers.WORLD
	if not on:
		# Settle on the ground below.
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 30.0, Layers.WORLD)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			global_position = hit.position


func focus_point() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)
