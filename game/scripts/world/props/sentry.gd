class_name Sentry
extends Prop
## Armoured sentry on the north road. Its beam sweeps the approach; returning
## the beam from an aligned reflector overloads it.

const PERIOD := 7.0
const OVERLOAD_S := 1.5

var sweep_a: Vector3
var sweep_b: Vector3
var _t: float = 0.0
var heat: float = 0.0
var locked_reflector: Node = null
var _beam: MeshInstance3D
var _back: MeshInstance3D
var _mark: MeshInstance3D
var _head: MeshInstance3D
var _last_msg: float = -10.0
var _body: StaticBody3D


func _ready() -> void:
	object_id = "north_sentry"
	tags = ["sentry"]
	var tower := Art.box_mesh(Vector3(2.2, 6.0, 2.2), Color("#3a3f48"))
	tower.position.y = 3.0
	add_child(tower)
	_head = Art.sphere_mesh(1.2, Color("#c8342f"), 0.8)
	_head.position.y = 6.6
	add_child(_head)
	var body := StaticBody3D.new()
	_body = body
	body.collision_layer = Layers.WORLD | Layers.HITBOX
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.4, 7.8, 2.4)
	cs.shape = bs
	cs.position.y = 3.9
	body.add_child(cs)
	add_child(body)
	_beam = _make_beam(Color(1.0, 0.2, 0.2, 0.85))
	_back = _make_beam(Color(0.7, 0.95, 1.0, 0.9))
	_mark = Art.ring_mesh(0.9, 0.25, Color(1, 0.2, 0.2, 0.9))
	add_child(_mark)
	_mark.top_level = true
	register()
	world_refresh()


func _make_beam(c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.25, 0.25, 1.0)
	mi.mesh = bm
	mi.material_override = Art.unshaded(c)
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


func origin() -> Vector3:
	return global_position + Vector3(0, 6.6, 0)


func is_active() -> bool:
	return GameState.has_flag("north_road_open") and not GameState.has_flag("sentry_stopped")


func reset_hazard() -> void:
	heat = 0.0
	locked_reflector = null
	_t = 0.0


func _physics_process(delta: float) -> void:
	if not is_active():
		_beam.visible = false
		_back.visible = false
		_mark.visible = false
		return
	var from := origin()
	if locked_reflector != null:
		if not is_instance_valid(locked_reflector) or not locked_reflector.is_aligned():
			locked_reflector = null
		else:
			heat += delta / OVERLOAD_S
			var p: Vector3 = locked_reflector.focus_point()
			_place_beam(_beam, from, p)
			_place_beam(_back, p, from + Vector3(0, 0.3, 0))
			_head.scale = Vector3.ONE * (1.0 + heat * 0.4)
			if heat >= 1.0:
				GameState.emit_event("sentry_stopped", {"method": "reflected"})
			return
	_t += delta
	var k := pingpong(_t / (PERIOD * 0.5), 1.0)
	var target := sweep_a.lerp(sweep_b, k)
	var dir := (target - from).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0)
	q.collision_mask = Layers.WORLD | Layers.PLAYER | Layers.NPC | Layers.SHIELD | Layers.HITBOX | Layers.STRUCTURE
	q.exclude = [_body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var end := from + dir * 120.0
	if hit:
		end = hit.position
		var col: Object = hit.collider
		var refl := _find_reflector(col)
		if refl and refl.is_aligned():
			locked_reflector = refl
		elif col.has_method("take_damage"):
			col.take_damage(10.0, "beam")
		elif col is CrystalStructure and (col as CrystalStructure).socket != null:
			var s: Node = (col as CrystalStructure).socket
			if s is ReflectorPad:
				locked_reflector = s
	_place_beam(_beam, from, end)
	_back.visible = false
	_mark.visible = true
	_mark.global_position = end + Vector3(0, 0.05, 0)


func _find_reflector(col: Object) -> ReflectorPad:
	if col is Node and (col as Node).has_meta("reflector"):
		return (col as Node).get_meta("reflector")
	return null


func _place_beam(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	mi.visible = true
	var mid := (a + b) * 0.5
	var length := a.distance_to(b)
	mi.global_transform = Transform3D(Basis(), mid).looking_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(1, 1, maxf(length, 0.01))


func take_hit(_info: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if is_active() and now - _last_msg > 3.0:
		_last_msg = now
		GameState.notify.emit("Armoured. Turn its own beam back with the reflector pad.", "hint")


func world_refresh() -> void:
	var stopped := GameState.has_flag("sentry_stopped")
	_head.material_override = Art.mat(Color("#2a2a2a") if stopped else Color("#c8342f"), 0.0 if stopped else 0.8)
	_head.position.y = 5.2 if stopped else 6.6
	_head.scale = Vector3.ONE


func focus_point() -> Vector3:
	return origin()
