class_name Vent
extends Prop
## A service vent. Tiny forms crawl to the paired vent.

var pair: Vent = null
var exit_offset: Vector3 = Vector3(0, 0.2, 1.2)


func setup(id: String) -> Vent:
	object_id = id
	tags = ["vent"]
	return self


func _ready() -> void:
	var frame := Art.box_mesh(Vector3(1.4, 0.15, 1.4), Color("#2a2f36"))
	frame.position.y = 0.08
	add_child(frame)
	for i in 4:
		var slat := Art.box_mesh(Vector3(1.2, 0.17, 0.12), Color("#8a9098"))
		slat.position = Vector3(0, 0.09, -0.45 + i * 0.3)
		add_child(slat)
	var l := Art.label3d("VENT", 32, Color("#ffe04a"))
	l.position.y = 0.8
	add_child(l)
	register()


func exit_point() -> Vector3:
	return global_transform * exit_offset
