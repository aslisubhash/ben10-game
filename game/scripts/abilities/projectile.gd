class_name Projectile
extends Node3D
## Swept projectile: ray-tests the full step each physics tick so thin targets
## are never skipped.

var velocity: Vector3
var max_dist: float = 22.0
var info: Dictionary = {}
var mask: int = Layers.SHOT_MASK
var exclude: Array[RID] = []
var hostile: bool = false
var _travelled: float = 0.0


func setup(from: Vector3, dir: Vector3, speed: float, range_m: float, p_info: Dictionary, color: Color, p_hostile: bool = false) -> Projectile:
	position = from
	velocity = dir.normalized() * speed
	max_dist = range_m
	info = p_info
	hostile = p_hostile
	mask = (Layers.WORLD | Layers.PLAYER | Layers.SHIELD | Layers.STRUCTURE) if hostile else Layers.SHOT_MASK
	var core := Art.sphere_mesh(0.16, Color.WHITE, 2.0, 8)
	add_child(core)
	var glow := Art.sphere_mesh(0.3, color, 1.5, 8)
	add_child(glow)
	var trail := Art.box_mesh(Vector3(0.12, 0.12, 0.9), color, 1.0)
	trail.position.z = 0.5
	add_child(trail)
	return self


func _ready() -> void:
	top_level = true
	if velocity.length() > 0.01:
		look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT)


func _physics_process(delta: float) -> void:
	var step := velocity * delta
	var from := global_position
	var to := from + step
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = mask
	q.exclude = exclude
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		_impact(hit.collider, hit.position)
		return
	global_position = to
	_travelled += step.length()
	if _travelled >= max_dist:
		queue_free()


func _impact(col: Object, at: Vector3) -> void:
	if hostile:
		if col is Node and (col as Node).has_method("take_damage"):
			col.take_damage(float(info.get("damage", 8)), "bolt")
	else:
		var target := find_hittable(col)
		if target:
			var i := info.duplicate()
			i["kind"] = "projectile"
			i["point"] = at
			target.take_hit(i)
	Fx.spark(get_parent(), at, Color(info.get("color", "#ffffff")))
	queue_free()


static func find_hittable(col: Object) -> Node:
	var n := col as Node
	while n != null:
		if n.has_method("take_hit"):
			return n
		n = n.get_parent()
	return null
