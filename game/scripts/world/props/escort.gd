class_name EscortController
extends Node3D
## Objective 3: three passengers walk from the bus door to the tagged safe
## landing. Debris from the damaged gantry falls on the bridge section with a
## 1.2 s ground telegraph. A mana shield or the extended canopy stops it.
## A hit passenger is stunned and walks back to the bus door (never under the bus).

const WALK_SPEED := 2.0
const DEBRIS_INTERVAL := 2.2
const TELEGRAPH_S := 1.2
const FALL_S := 0.55
const HIT_RADIUS := 1.4
const HAZARD_MAX_Z := 13.0   # debris only over the bridge

var leaf: BridgeLeaf
var canopy: Canopy
var landing: Vector3
var passengers: Array = []
var _debris: Array = []
var _debris_timer: float = 1.5


class Passenger:
	extends Node3D
	var index: int = 0
	var state: String = "waiting"   # waiting, walking, stunned, returning, safe
	var path: PackedVector3Array = PackedVector3Array()
	var seg: int = 0
	var stun_t: float = 0.0
	var mesh: MeshInstance3D

	func _ready() -> void:
		var colors := [Color("#e8a03a"), Color("#3a9ae8"), Color("#c85ab8")]
		mesh = Art.capsule_mesh(0.3, 1.6, colors[index % 3])
		mesh.position.y = 0.8
		add_child(mesh)
		var head := Art.sphere_mesh(0.22, Color("#f0c8a0"))
		head.position.y = 1.75
		add_child(head)
		add_to_group("passenger")

	func travelled() -> float:
		var d := 0.0
		for i in range(seg):
			d += path[i].distance_to(path[i + 1])
		if seg < path.size() - 1:
			d += path[seg].distance_to(global_position)
		return d


func _ready() -> void:
	add_to_group("prop")
	for i in 3:
		var p := Passenger.new()
		p.index = i
		add_child(p)
		passengers.append(p)
	world_refresh()


func active() -> bool:
	return GameState.has_flag("bus_braced") and not GameState.has_flag("escort_done")


func build_path() -> PackedVector3Array:
	var door := leaf.door_point()
	return PackedVector3Array([door, Vector3(-3.5, 0.05, door.z), Vector3(-3.5, 0.05, 12.5),
		Vector3(-8.0, 0.05, 19.0), landing])


func world_refresh() -> void:
	var path := build_path()
	for p in passengers:
		var safe := GameState.has_flag("passenger_safe_%d" % p.index)
		p.path = path
		if safe:
			p.state = "safe"
			p.global_position = landing + Vector3(-1.6 + p.index * 1.6, 0.05, 1.5)
		elif p.state == "safe" or p.state == "waiting":
			p.state = "waiting"
			p.seg = 0
			p.global_position = path[0] + Vector3(0, 0, p.index * 0.8)
		p.visible = GameState.has_flag("bus_braced")


## Reset the current hazard only: clear debris and send walkers back to the door.
func reset_hazard() -> void:
	for d in _debris:
		if is_instance_valid(d["node"]):
			d["node"].queue_free()
	_debris.clear()
	_debris_timer = 1.5
	for p in passengers:
		if p.state != "safe":
			p.state = "waiting"
			p.seg = 0
			p.global_position = p.path[0] + Vector3(0, 0, p.index * 0.8)


func _physics_process(delta: float) -> void:
	if not active():
		return
	_update_walkers(delta)
	_update_debris(delta)


func _update_walkers(delta: float) -> void:
	var walking: Passenger = null
	for p in passengers:
		if p.state in ["walking", "stunned", "returning"]:
			walking = p
			break
	if walking == null:
		for p in passengers:
			if p.state == "waiting":
				p.state = "walking"
				p.seg = 0
				p.global_position = p.path[0]
				GameState.notify.emit("Passenger %d is crossing." % (p.index + 1), "info")
				break
	for p in passengers:
		match p.state:
			"walking":
				_step(p, delta, 1)
			"stunned":
				p.stun_t -= delta
				p.mesh.rotation.z = 1.2
				if p.stun_t <= 0.0:
					p.mesh.rotation.z = 0.0
					p.state = "returning"
			"returning":
				_step(p, delta, -1)


func _step(p: Passenger, delta: float, direction: int) -> void:
	var target_i := p.seg + 1 if direction > 0 else p.seg
	if target_i < 0 or target_i >= p.path.size():
		return
	var target: Vector3 = p.path[target_i]
	var to := target - p.global_position
	to.y = 0
	var step := WALK_SPEED * (1.6 if direction < 0 else 1.0) * delta
	if to.length() <= step:
		p.global_position = Vector3(target.x, p.global_position.y, target.z)
		if direction > 0:
			p.seg += 1
			if p.seg >= p.path.size() - 1:
				p.state = "safe"
				p.global_position = landing + Vector3(-1.6 + p.index * 1.6, 0.05, 1.5)
				GameState.emit_event("passenger_safe", {"index": p.index})
		else:
			if p.seg == 0:
				p.state = "waiting"
			else:
				p.seg -= 1
	else:
		p.global_position += to.normalized() * step
		p.rotation.y = atan2(to.x, to.z)


func _update_debris(delta: float) -> void:
	_debris_timer -= delta
	var target_p: Passenger = null
	for p in passengers:
		if p.state == "walking" and p.global_position.z < HAZARD_MAX_Z:
			target_p = p
	if _debris_timer <= 0.0 and target_p != null:
		_debris_timer = DEBRIS_INTERVAL
		_spawn_debris(target_p)
	for d in _debris.duplicate():
		var node: Node3D = d["node"]
		d["t"] += delta
		var t: float = d["t"]
		var ground: Vector3 = d["ground"]
		if t < TELEGRAPH_S:
			d["ring"].scale = Vector3(1, 0.15, 1) * (0.6 + 0.4 * t / TELEGRAPH_S)
			continue
		var k := clampf((t - TELEGRAPH_S) / FALL_S, 0.0, 1.0)
		node.global_position = ground + Vector3(0, lerpf(11.0, 0.3, k * k), 0)
		node.visible = true
		if _blocked(node.global_position):
			_remove(d, true)
			continue
		if k >= 1.0:
			for p in passengers:
				if p.state == "walking" and Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(ground.x, ground.z)) < HIT_RADIUS:
					p.state = "stunned"
					p.stun_t = 1.2
					GameState.emit_event("passenger_hit", {"index": p.index})
			for pl in get_tree().get_nodes_in_group("leader"):
				if pl.global_position.distance_to(ground) < HIT_RADIUS:
					pl.take_damage(8.0, "debris")
			_remove(d, false)


func _blocked(pos: Vector3) -> bool:
	if canopy and canopy.blocks(pos):
		return true
	for s in get_tree().get_nodes_in_group("mana_shield"):
		if s.has_method("blocks_point") and s.blocks_point(pos):
			return true
	return false


func _spawn_debris(p: Passenger) -> void:
	var ahead: Vector3 = p.global_position
	if p.seg + 1 < p.path.size():
		var dir: Vector3 = (p.path[p.seg + 1] - p.global_position)
		dir.y = 0
		if dir.length() > 0.01:
			ahead += dir.normalized() * minf(dir.length(), WALK_SPEED * (TELEGRAPH_S + FALL_S))
	ahead.y = 0.05
	var node := Node3D.new()
	var rock := Art.box_mesh(Vector3(0.9, 0.6, 0.9), Color("#5a5048"))
	node.add_child(rock)
	add_child(node)
	node.top_level = true
	node.visible = false
	node.global_position = ahead + Vector3(0, 11, 0)
	var ring := Art.ring_mesh(HIT_RADIUS, 0.25, Color(1.0, 0.25, 0.2, 0.9))
	add_child(ring)
	ring.top_level = true
	ring.global_position = ahead
	_debris.append({"node": node, "ring": ring, "ground": ahead, "t": 0.0})


func _remove(d: Dictionary, blocked: bool) -> void:
	if blocked:
		var puff := Art.sphere_mesh(0.7, Color("#c8a0ff"), 1.5, 8)
		add_child(puff)
		puff.top_level = true
		puff.global_position = d["node"].global_position
		var tw := puff.create_tween()
		tw.tween_property(puff, "scale", Vector3.ONE * 2.0, 0.25)
		tw.tween_callback(puff.queue_free)
	d["node"].queue_free()
	d["ring"].queue_free()
	_debris.erase(d)
