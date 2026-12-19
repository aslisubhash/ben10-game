class_name SupportPad
extends Prop
## Hydraulic support pad. A heavy primary strike drives the leaf down and pins the bus.

var _pad: MeshInstance3D
var _last_msg_t: float = -10.0


func _ready() -> void:
	object_id = "support_pad"
	tags = ["support_pad"]
	_pad = Art.box_mesh(Vector3(2.2, 0.5, 2.2), Color("#e8c23a"), 0.4)
	_pad.position.y = 0.25
	add_child(_pad)
	var stripe := Art.box_mesh(Vector3(2.3, 0.1, 0.4), Color("#1a1a1a"))
	stripe.position.y = 0.52
	add_child(stripe)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD | Layers.HITBOX
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.2, 0.5, 2.2)
	cs.shape = bs
	cs.position.y = 0.25
	body.add_child(cs)
	add_child(body)
	register()


func take_hit(info: Dictionary) -> void:
	if GameState.has_flag("bus_braced"):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not GameState.has_flag("latch_open"):
		if now - _last_msg_t > 2.0:
			GameState.notify.emit("The latch still holds the leaf.", "hint")
			_last_msg_t = now
		return
	if info.get("kind", "") == "melee" and bool(info.get("heavy", false)):
		GameState.emit_event("bus_braced", {"method": "strike"})
	elif now - _last_msg_t > 2.0:
		GameState.notify.emit("Too light. Needs a heavy strike, or crank the hand winch.", "hint")
		_last_msg_t = now


func world_refresh() -> void:
	var done := GameState.has_flag("bus_braced")
	_pad.position.y = 0.05 if done else 0.25
	_pad.material_override = Art.mat(Color("#7a7a5a") if done else Color("#e8c23a"), 0.0 if done else 0.4)
