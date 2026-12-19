class_name RaceCourse
extends Node3D
## Objective 4: three gates. Timed (20 s) or an untimed checkpoint route.
## Gate passage is a swept segment test between physics frames, so each gate
## counts once even at maximum speed.

const TIME_LIMIT := 20.0
const GATE_WIDTH := 9.0
const GATE_HEIGHT := 7.0

var gate_points: Array[Vector3] = []
var gate_facing: Array[Vector3] = []
var running: bool = false
var timed: bool = true
var time_left: float = 0.0
var next_gate: int = 0
var runner: Node3D = null
var _prev: Vector3
var _gate_nodes: Array[Node3D] = []


func add_gate(p: Vector3, facing: Vector3) -> void:
	gate_points.append(p)
	gate_facing.append(facing.normalized())


func _ready() -> void:
	add_to_group("prop")
	for i in gate_points.size():
		var g := Node3D.new()
		add_child(g)
		g.global_position = gate_points[i]
		g.look_at(gate_points[i] + gate_facing[i], Vector3.UP)
		for side in [-1, 1]:
			var post := Art.box_mesh(Vector3(0.5, GATE_HEIGHT, 0.5), Color("#3ee0f0"), 0.8)
			post.position = Vector3(side * GATE_WIDTH * 0.5, GATE_HEIGHT * 0.5, 0)
			g.add_child(post)
		var bar := Art.box_mesh(Vector3(GATE_WIDTH, 0.5, 0.5), Color("#3ee0f0"), 0.8)
		bar.position.y = GATE_HEIGHT
		g.add_child(bar)
		var l := Art.label3d("GATE %d" % (i + 1), 72, Color("#3ee0f0"))
		l.position.y = GATE_HEIGHT + 1.2
		g.add_child(l)
		_gate_nodes.append(g)
	world_refresh()


func available() -> bool:
	return GameState.has_flag("escort_done") and not GameState.has_flag("north_road_open")


func start(p_runner: Node3D, p_timed: bool) -> String:
	if not available():
		return "The race is not open right now."
	if running:
		return "Already running."
	runner = p_runner
	timed = p_timed
	running = true
	next_gate = 0
	time_left = TIME_LIMIT
	_prev = runner.global_position
	GameState.notify.emit("Go! %s" % ("20 seconds" if timed else "Untimed checkpoint route"), "info")
	world_refresh()
	return ""


func reset_hazard() -> void:
	running = false
	next_gate = 0
	world_refresh()


func _physics_process(delta: float) -> void:
	if not running or runner == null:
		return
	var cur := runner.global_position
	if next_gate < gate_points.size() and _crossed(_prev, cur, next_gate):
		next_gate += 1
		GameState.notify.emit("Gate %d" % next_gate, "info")
		world_refresh()
		if next_gate >= gate_points.size():
			running = false
			GameState.emit_event("race_finished", {"timed": timed, "time": TIME_LIMIT - time_left})
	_prev = cur
	if running and timed:
		time_left -= delta
		if time_left <= 0.0:
			running = false
			next_gate = 0
			world_refresh()
			GameState.emit_event("race_failed", {})


func _crossed(a: Vector3, b: Vector3, i: int) -> bool:
	var p := gate_points[i]
	var n := gate_facing[i]
	var da := (a - p).dot(n)
	var db := (b - p).dot(n)
	# Must travel along the facing direction, from behind the gate to in front.
	if not (da <= 0.0 and db > 0.0):
		return false
	var t := da / (da - db) if absf(da - db) > 0.0001 else 0.0
	var hit := a.lerp(b, clampf(t, 0.0, 1.0))
	var lateral := (hit - p)
	var side := n.cross(Vector3.UP).normalized()
	return absf(lateral.dot(side)) <= GATE_WIDTH * 0.5 and hit.y - p.y <= GATE_HEIGHT and hit.y - p.y >= -1.0


func world_refresh() -> void:
	var show := available() or GameState.has_flag("north_road_open")
	for i in _gate_nodes.size():
		var g := _gate_nodes[i]
		g.visible = show
		var c := Color("#b8f24a") if (running and i == next_gate) else (Color("#5a6a70") if (running and i < next_gate) or GameState.has_flag("north_road_open") else Color("#3ee0f0"))
		for child in g.get_children():
			if child is MeshInstance3D:
				child.material_override = Art.mat(c, 0.8)
