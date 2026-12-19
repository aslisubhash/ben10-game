class_name Kiosk
extends Prop
## Side rescue: a worker trapped in a maintenance kiosk. Decode the panel with
## a small form, or hand-crank the shutter (6 s). First-time reward: 25 XP.

const REWARD := "side.kiosk_worker"
var _shutter: MeshInstance3D
var _worker: MeshInstance3D


func _ready() -> void:
	object_id = "kiosk"
	tags = ["panel"]
	prompt = "Hand-crank the shutter"
	hold_s = 6.0
	interact_radius = 3.0
	Art.solid_box(self, Vector3(0, 1.5, 0.8), Vector3(3.0, 3.0, 0.3), Color("#5a6a7a"))
	Art.solid_box(self, Vector3(-1.4, 1.5, -0.4), Vector3(0.3, 3.0, 2.2), Color("#5a6a7a"))
	Art.solid_box(self, Vector3(1.4, 1.5, -0.4), Vector3(0.3, 3.0, 2.2), Color("#5a6a7a"))
	var roof := Art.box_mesh(Vector3(3.2, 0.3, 2.6), Color("#3a4a5a"))
	roof.position = Vector3(0, 3.1, -0.2)
	add_child(roof)
	_shutter = Art.box_mesh(Vector3(2.5, 2.8, 0.15), Color("#9aa0a8"))
	_shutter.position = Vector3(0, 1.4, -1.4)
	add_child(_shutter)
	_worker = Art.capsule_mesh(0.3, 1.6, Color("#e8a03a"))
	_worker.position = Vector3(0, 0.8, -0.2)
	add_child(_worker)
	var panel := Art.box_mesh(Vector3(0.6, 0.8, 0.1), Color("#ffe04a"), 0.8)
	panel.position = Vector3(1.0, 1.4, -1.55)
	add_child(panel)
	var l := Art.label3d("HELP!", 40, Color("#ffd23a"))
	l.position = Vector3(0, 3.6, -0.2)
	add_child(l)
	register()
	world_refresh()


func can_interact(_player: Node) -> String:
	return "Already rescued" if GameState.has_flag("kiosk_open") else ""


func interact(_player: Node) -> void:
	_open("manual")


func apply_ability(executor: String, _player: Node) -> String:
	if executor != "decode_panel":
		return "No effect"
	if GameState.has_flag("kiosk_open"):
		return "already_open"
	_open("decode")
	return ""


func _open(method: String) -> void:
	if GameState.has_flag("kiosk_open"):
		return
	GameState.emit_event("side_rescue", {"id": REWARD, "method": method})


func world_refresh() -> void:
	var open := GameState.has_flag("kiosk_open")
	_shutter.position.y = 3.6 if open else 1.4
	_worker.position = Vector3(0, 0.8, -2.6) if open else Vector3(0, 0.8, -0.2)


func focus_point() -> Vector3:
	return to_global(Vector3(0, 1.2, -1.5))
