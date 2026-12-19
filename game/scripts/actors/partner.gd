class_name Partner
extends CharacterBody3D
## The visible partner. Follows the leader, avoids hazards (it takes no hazard
## damage), and assists on command. Never transforms or makes mission choices.

const GRAVITY := 22.0

var ally_id: String = ""
var leader: Player
var visual: Node3D
var decoy_t: float = 0.0
var _decoy: Node3D


func _ready() -> void:
	collision_layer = Layers.NPC
	collision_mask = Layers.WORLD
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)


func set_ally(id: String) -> void:
	ally_id = id
	if visual:
		visual.queue_free()
		visual = null
	visible = id != ""
	if id == "":
		return
	var a := Content.ally(id)
	visual = BodyVisual.build({"id": id, "rig_family": "humanoid", "color": a.get("color", "#888888"),
		"accent": a.get("accent", "#ffffff"), "scale": 1.0})
	add_child(visual)


func _physics_process(delta: float) -> void:
	if ally_id == "" or leader == null:
		return
	if decoy_t > 0.0:
		decoy_t -= delta
		if decoy_t <= 0.0 and is_instance_valid(_decoy):
			_decoy.queue_free()
	var lb := Basis(Vector3.UP, leader.yaw)
	var want := leader.global_position + lb * Vector3(1.8, 0, 2.4)
	var to := want - global_position
	to.y = 0
	if to.length() > 24.0 or global_position.y < leader.global_position.y - 6.0:
		snap_near_leader()
		return
	var speed := clampf(to.length() * 2.0, 0.0, 11.0)
	var hv := to.normalized() * speed if to.length() > 0.6 else Vector3.ZERO
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = 0.0
		if is_on_wall() and hv.length() > 1.0:
			velocity.y = 8.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if hv.length() > 0.5 and visual:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(-hv.x, -hv.z), minf(1.0, delta * 10.0))


func snap_near_leader() -> void:
	if leader == null:
		return
	var lb := Basis(Vector3.UP, leader.yaw)
	var spot := leader.global_position + lb * Vector3(1.5, 0, 2.0)
	var q := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 3.0, spot + Vector3.DOWN * 6.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	global_position = hit.position if hit else leader.global_position
	velocity = Vector3.ZERO


## Performs the assist. Returns "" on success, else why it failed (no cost spent).
func assist() -> String:
	var a := Content.ally(ally_id)
	match String(a.get("assist", {}).get("kind", "")):
		"shield":
			leader.bubble_t = 4.0
			Fx.ring(get_parent(), leader.global_position, 1.6, Color("#b06aff"))
			return ""
		"distract":
			var threat := false
			for e in get_tree().get_nodes_in_group("enemy"):
				if (e as Node3D).global_position.distance_to(global_position) < 28.0:
					threat = true
			if not threat:
				return "No threats nearby to distract."
			_decoy = Node3D.new()
			_decoy.add_child(Art.sphere_mesh(0.5, Color("#b8f24a"), 1.5, 8))
			_decoy.add_to_group("decoy")
			get_parent().add_child(_decoy)
			_decoy.global_position = global_position + Vector3(0, 1.2, 0)
			decoy_t = 4.0
			return ""
		"retreat":
			if not is_on_floor():
				return "No safe ground to mark."
			if leader.world:
				leader.world.set_custom_checkpoint(global_position)
			leader.heal(10.0)
			Fx.ring(get_parent(), global_position, 1.5, Color("#ffd23a"))
			return ""
	return "This partner has no assist yet."
