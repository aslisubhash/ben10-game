class_name HotLane
extends Area3D
## Electrified tram rails. Damages the leader while the line is live.

var size: Vector3 = Vector3(2.4, 1.0, 40.0)
var _rails: Array[MeshInstance3D] = []
var _t: float = 0.0


func setup(p_size: Vector3) -> HotLane:
	size = p_size
	return self


func _ready() -> void:
	collision_layer = 0
	collision_mask = Layers.PLAYER
	monitoring = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position.y = size.y * 0.5
	add_child(cs)
	for x in [-0.6, 0.6]:
		var r := Art.box_mesh(Vector3(0.18, 0.08, size.z), Color("#ffd23a"), 1.0)
		r.position = Vector3(x, 0.04, 0)
		add_child(r)
		_rails.append(r)
	add_to_group("prop")
	world_refresh()


func live() -> bool:
	return not GameState.has_flag("power_off")


func world_refresh() -> void:
	for r in _rails:
		r.material_override = Art.mat(Color("#ffd23a"), 1.0) if live() else Art.mat(Color("#6a6a6a"))


func _physics_process(delta: float) -> void:
	if not live():
		return
	_t += delta
	var flick := 0.6 + 0.6 * absf(sin(_t * (6.0 if Settings.reduced_flash else 23.0)))
	for r in _rails:
		(r.material_override as StandardMaterial3D).emission_energy_multiplier = flick
	for b in get_overlapping_bodies():
		if b.has_method("take_damage"):
			b.take_damage(8.0, "shock")
