class_name Scout
extends CharacterBody3D
## Scout / 30 HP (guide page 24). Winds up for 0.6 s with a visible telegraph,
## fires one 8-damage bolt, then repositions. At most two enemies commit to an
## attack at once.

static var committed: int = 0

const MAX_HP := 30.0
const WINDUP_S := 0.6
const HOVER := 2.2
const SIGHT := 26.0

var hp: float = MAX_HP
var state: String = "idle"
var _t: float = 0.0
var _home: Vector3
var _strafe: Vector3 = Vector3.ZERO
var _is_committed: bool = false
var burn: Array[float] = []   # remaining time per burn stack
var _burn_tick: float = 0.0
var control_t: float = 0.0
var _body: MeshInstance3D
var _eye: MeshInstance3D
var _tele: MeshInstance3D


func _ready() -> void:
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD
	var cs := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.6
	cs.shape = sph
	add_child(cs)
	_body = Art.sphere_mesh(0.6, Color("#4a4f5a"))
	add_child(_body)
	var fin := Art.box_mesh(Vector3(1.6, 0.08, 0.4), Color("#2a2f38"))
	add_child(fin)
	_eye = Art.sphere_mesh(0.22, Color("#ff3a2a"), 1.0, 8)
	_eye.position = Vector3(0, 0.1, -0.5)
	add_child(_eye)
	_tele = Art.ring_mesh(0.9, 0.2, Color(1, 0.3, 0.2, 0.9))
	_tele.visible = false
	add_child(_tele)
	_tele.top_level = true
	_home = global_position
	add_to_group("hittable")
	add_to_group("enemy")
	_t = randf() * 1.5


func _exit_tree() -> void:
	_release()


func _release() -> void:
	if _is_committed:
		committed -= 1
		_is_committed = false


func target() -> Node3D:
	var decoys := get_tree().get_nodes_in_group("decoy")
	if decoys.size() > 0:
		return decoys[0]
	var leaders := get_tree().get_nodes_in_group("leader")
	return leaders[0] if leaders.size() > 0 else null


func _physics_process(delta: float) -> void:
	_tick_status(delta)
	var tgt := target()
	_t -= delta
	var desired := global_position
	if control_t > 0.0:
		_cancel_windup()
		velocity = Vector3.ZERO
		move_and_slide()
		return
	if tgt == null or tgt.global_position.distance_to(global_position) > SIGHT:
		state = "idle"
		desired = _home + Vector3(sin(Time.get_ticks_msec() * 0.0007) * 3.0, 0, 0)
	else:
		var tp := tgt.global_position
		look_at(Vector3(tp.x, global_position.y, tp.z), Vector3.UP)
		match state:
			"idle", "reposition":
				desired = global_position + _strafe
				if _t <= 0.0:
					if committed < 2:
						committed += 1
						_is_committed = true
						state = "windup"
						_t = WINDUP_S
						_tele.visible = true
					else:
						_t = 0.8
			"windup":
				_tele.global_position = tp + Vector3(0, 0.08, 0)
				_eye.scale = Vector3.ONE * (1.0 + (WINDUP_S - _t) * 2.0)
				if _t <= 0.0:
					_fire(tgt)
					_cancel_windup()
					state = "reposition"
					_t = 1.8 + randf() * 0.8
					var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
					_strafe = side * 3.0
	# Hover above the ground.
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 12.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var ground_y: float = hit.position.y if hit else _home.y - HOVER
	var to := desired - global_position
	to.y = 0
	velocity = to.limit_length(4.0)
	velocity.y = (ground_y + HOVER - global_position.y) * 3.0
	move_and_slide()


func _cancel_windup() -> void:
	_tele.visible = false
	_eye.scale = Vector3.ONE
	_release()


func _fire(tgt: Node3D) -> void:
	var from := global_position + (-global_transform.basis.z) * 0.7
	var aim := tgt.global_position + Vector3(0, 1.0, 0)
	var p := Projectile.new().setup(from, aim - from, 22.0, 30.0, {"damage": 8.0, "color": "#ff5a3a"}, Color("#ff5a3a"), true)
	p.exclude = [get_rid()]
	get_parent().add_child(p)


func take_hit(info: Dictionary) -> void:
	var dmg := float(info.get("damage", 0.0))
	if info.get("status", "") == "burn" and burn.size() < 3:
		burn.append(3.0)
	match String(info.get("control", "")):
		"stun", "root":
			control_t = 2.0
		"stagger":
			control_t = 0.6
	_apply(dmg)


func _apply(dmg: float) -> void:
	if dmg <= 0.0:
		return
	hp -= dmg
	_body.material_override = Art.mat(Color("#ffffff"))
	get_tree().create_timer(0.08).timeout.connect(func() -> void:
		if is_instance_valid(_body):
			_body.material_override = Art.mat(Color("#4a4f5a")))
	if hp <= 0.0:
		Fx.ring(get_parent(), global_position, 2.0, Color("#ff8a3a"))
		GameState.emit_event("enemy_defeated", {"kind": "scout"})
		queue_free()


func _tick_status(delta: float) -> void:
	if control_t > 0.0:
		control_t -= delta
	if burn.is_empty():
		return
	for i in range(burn.size() - 1, -1, -1):
		burn[i] -= delta
		if burn[i] <= 0.0:
			burn.remove_at(i)
	_burn_tick += delta
	if _burn_tick >= 1.0:
		_burn_tick -= 1.0
		_apply(2.0 * burn.size())
