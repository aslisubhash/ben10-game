class_name BridgeLeaf
extends Node3D
## The jammed bascule leaf with the stranded bus. Hinge at the north end; the
## south end is raised until the bus is braced. Persistent via flag bus_braced.

const RAISED_DEG := -25.0
const LENGTH := 12.0

var leaf: AnimatableBody3D
var bus: AnimatableBody3D
var barrier: StaticBody3D
var _braced_shown: bool = false


func _ready() -> void:
	leaf = AnimatableBody3D.new()
	leaf.sync_to_physics = false
	leaf.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(12, 0.5, LENGTH)
	cs.shape = bs
	cs.position = Vector3(0, -0.25, LENGTH * 0.5)
	leaf.add_child(cs)
	var deck := Art.box_mesh(Vector3(12, 0.5, LENGTH), Color("#6a6f78"))
	deck.position = cs.position
	leaf.add_child(deck)
	for side in [-1, 1]:
		var rail := Art.box_mesh(Vector3(0.25, 1.0, LENGTH), Color("#c8ccd2"))
		rail.position = Vector3(5.9 * side, 0.5, LENGTH * 0.5)
		leaf.add_child(rail)
	var stripe := Art.box_mesh(Vector3(0.3, 0.02, LENGTH), Color("#e8c23a"))
	stripe.position = Vector3(0.6, 0.01, LENGTH * 0.5)
	leaf.add_child(stripe)
	add_child(leaf)

	bus = AnimatableBody3D.new()
	bus.sync_to_physics = false
	bus.collision_layer = Layers.WORLD
	var bcs := CollisionShape3D.new()
	var bbs := BoxShape3D.new()
	bbs.size = Vector3(2.6, 3.0, 10.0)
	bcs.shape = bbs
	bcs.position.y = 1.5
	bus.add_child(bcs)
	var body := Art.box_mesh(Vector3(2.6, 2.2, 10.0), Color("#d83a2f"))
	body.position.y = 1.3
	bus.add_child(body)
	var roof := Art.box_mesh(Vector3(2.5, 0.6, 9.8), Color("#f2f2f2"))
	roof.position.y = 2.7
	bus.add_child(roof)
	var windows := Art.box_mesh(Vector3(2.65, 0.8, 9.0), Color("#1d3a52"))
	windows.position.y = 1.9
	bus.add_child(windows)
	for z in [-3.5, 3.5]:
		for x in [-1.3, 1.3]:
			var wheel := Art.cylinder_mesh(0.5, 0.35, Color("#1a1a1a"))
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(x, 0.4, z)
			bus.add_child(wheel)
	var door := Art.box_mesh(Vector3(0.05, 1.8, 1.2), Color("#e8c23a"))
	door.position = Vector3(-1.33, 1.0, -2.5)
	bus.add_child(door)
	leaf.add_child(bus)  # the bus rides the leaf

	barrier = Art.solid_box(self, Vector3(0, 0.55, LENGTH + 0.6), Vector3(12, 1.1, 0.4), Color("#e85a2a"))
	var sign := Art.label3d("ROAD CLOSED", 64, Color("#ffd23a"))
	sign.position = Vector3(0, 1.6, LENGTH + 0.6)
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign.rotation.y = 0.0
	barrier.add_child(sign)
	sign.position = Vector3(0, 1.0, 0)
	apply_state(false)


func apply_state(animate: bool) -> void:
	var braced := GameState.has_flag("bus_braced")
	var leaf_rot := Vector3(deg_to_rad(0.0 if braced else RAISED_DEG), 0, 0)
	# Bus sits on the leaf: hanging over the east edge, or level in the east lane socket.
	var bus_pos := Vector3(3.0, 0.0, 6.0) if braced else Vector3(6.4, 0.0, 6.5)
	var bus_rot := Vector3.ZERO if braced else Vector3(0, deg_to_rad(9.0), deg_to_rad(-16.0))
	barrier.collision_layer = 0 if braced else Layers.WORLD
	barrier.visible = not braced
	if animate and braced and not _braced_shown:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(leaf, "rotation", leaf_rot, 2.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(bus, "position", bus_pos, 2.0).set_trans(Tween.TRANS_SINE)
		tw.tween_property(bus, "rotation", bus_rot, 2.0)
	else:
		leaf.rotation = leaf_rot
		bus.position = bus_pos
		bus.rotation = bus_rot
	_braced_shown = braced


func world_refresh() -> void:
	apply_state(true)


## World-space point at the bus door, where passengers start (never under the bus).
func door_point() -> Vector3:
	return bus.to_global(Vector3(-2.0, 0.1, -2.5))
