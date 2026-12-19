class_name AbilityRunner
extends RefCounted
## One consistent cast sequence (guide page 25): check actor, level, charge,
## cooldown, target tags, geometry and capacity; reserve; recheck the target at
## impact; commit once or refund. Shared executors handle ray, projectile,
## melee, field, movement and structure effects.

const MAX_STRUCTURES := 2

var p: Player
var structures: Array = []


func _init(player: Player) -> void:
	p = player


## The ability record in a slot for the current body (form or ally).
func ability_for(slot: String) -> Dictionary:
	if p.form_id != "":
		return p.form_data().get("slots", {}).get(slot, {})
	var a := Content.ally(p.ally_id)
	for m in a.get("moves", []):
		if m["slot"] == slot:
			return m
	return {}


func cooldown_key(ab: Dictionary) -> String:
	return "burst" if ab.get("slot", "") == "burst" else String(ab.get("id", ""))


func cooldown_ok(key: String) -> bool:
	return float(p.cooldowns.get(key, 0.0)) <= 0.0


func cost_of(ab: Dictionary) -> float:
	return float(ab.get("cost", 0)) if p.form_id != "" else 0.0


## Returns "" if the ability may start, else the player-facing reason.
func check(ab: Dictionary) -> String:
	if ab.is_empty():
		return "Nothing in that slot."
	if not GameState.ability_unlocked(ab):
		return "%s unlocks at level %d." % [ab["name"], int(ab["unlock_level"])]
	if not Content.is_implemented(ab):
		return "%s is not playable yet." % ab["name"]
	if not p.attacks_ready():
		return "Not ready."
	var cd := float(p.cooldowns.get(cooldown_key(ab), 0.0))
	if cd > 0.0:
		return "%s ready in %.1f s." % [ab["name"], cd]
	if p.form_id != "" and not p.charge.can_spend(cost_of(ab)):
		return "Not enough charge."
	return ""


func cast(slot: String, announce: bool) -> void:
	var ab := ability_for(slot)
	var reason := check(ab)
	if reason != "":
		if announce:
			p.say(reason, "warn")
		return
	var ok := execute(ab)
	if ok == "":
		commit(ab)
	elif ok != "silent" and announce:
		p.say(ok, "warn")


func commit(ab: Dictionary) -> void:
	var cost := cost_of(ab)
	if cost > 0.0:
		p.charge.spend(cost)
	var cd := float(ab.get("cooldown_s", 0.0))
	if ab.get("slot", "") == "primary":
		cd = float(ab.get("interval_s", cd))
	if cd > 0.0:
		p.cooldowns[cooldown_key(ab)] = cd


## Runs the executor. Returns "" when it committed, otherwise a reason (the
## reservation is refunded because commit() is never called).
func execute(ab: Dictionary) -> String:
	var ex := String(ab.get("executor", ""))
	var color := Color(p.body_data().get("accent", "#ffffff"))
	var info := {
		"damage": float(ab.get("damage", 0)),
		"heavy": bool(ab.get("heavy", false)),
		"status": String(ab.get("status", "")),
		"control": String(ab.get("control", "")),
		"source": p.form_id if p.form_id != "" else p.ally_id,
		"ability": ab.get("id", ""),
		"color": color.to_html(),
	}
	match ex:
		"melee":
			return _melee(ab, info, color)
		"projectile":
			return _projectile(ab, info, color)
		"cone":
			return _field(ab, info, color, true)
		"burst":
			return _field(ab, info, color, false)
		"melt_seam", "decode_panel":
			return _utility_target(ab, ex)
		"raise_bridge":
			return _raise_bridge(ab, color)
		"lift_throw":
			return _lift_throw(ab)
		"timed_circuit":
			return _timed_circuit(ab)
		"scanner":
			p.scan_t = 6.0
			p.say("Scanner: interactables highlighted.", "info")
			return ""
		"rally":
			p.heal(float(ab.get("heal", 25)))
			Fx.ring(p.get_parent(), p.global_position, 4.0, Color("#b8f24a"))
			p.say("Team rally: +%d HP" % int(ab.get("heal", 25)), "info")
			return ""
		"mark_evac":
			if not p.is_on_floor():
				return "Stand on solid ground to mark an evacuation point."
			if p.world:
				p.world.set_custom_checkpoint(p.global_position)
			Fx.ring(p.get_parent(), p.global_position, 1.5, Color("#ffd23a"))
			p.say("Evacuation point marked. You will regroup here.", "info")
			return ""
	return "%s is not playable yet." % ab.get("name", "That move")


func _melee(ab: Dictionary, info: Dictionary, color: Color) -> String:
	var reach := float(ab.get("range_m", 2.2)) * p.body_scale
	var fwd := Vector3(p.aim_point.x - p.global_position.x, 0, p.aim_point.z - p.global_position.z).normalized()
	if fwd.length() < 0.1:
		fwd = Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var center := p.global_position + Vector3(0, 0.9 * p.body_scale, 0) + fwd * reach * 0.6
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = maxf(0.9, reach * 0.6)
	q.shape = sph
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = Layers.ENEMY | Layers.HITBOX
	q.exclude = [p.get_rid()]
	var hits := p.get_world_3d().direct_space_state.intersect_shape(q, 16)
	var done := {}
	for h in hits:
		var target := Projectile.find_hittable(h.collider)
		if target and not done.has(target):
			done[target] = true
			var i := info.duplicate()
			i["kind"] = "melee"
			target.take_hit(i)
	Fx.swing(p, center, atan2(-fwd.x, -fwd.z), color)
	return ""


func _projectile(ab: Dictionary, info: Dictionary, color: Color) -> String:
	var from := p.chest() + (p.aim_point - p.chest()).normalized() * 0.6
	var dir := (p.aim_point - from).normalized()
	var proj := Projectile.new().setup(from, dir, float(ab.get("speed", 40)), float(ab.get("range_m", 22)), info, color)
	proj.exclude = [p.get_rid()]
	p.get_parent().add_child(proj)
	return ""


func _field(ab: Dictionary, info: Dictionary, color: Color, is_cone: bool) -> String:
	var radius := float(ab.get("range_m", 5.0 if is_cone else 7.0))
	var fwd := Vector3(p.aim_point.x - p.global_position.x, 0, p.aim_point.z - p.global_position.z).normalized()
	var origin := p.chest()
	var count := 0
	for n in p.get_tree().get_nodes_in_group("hittable"):
		var node := n as Node3D
		if node == null or node == p:
			continue
		var tp: Vector3 = node.focus_point() if node.has_method("focus_point") else node.global_position
		var to := tp - origin
		if to.length() > radius + 0.5:
			continue
		if is_cone:
			var flat := Vector3(to.x, 0, to.z).normalized()
			if flat.dot(fwd) < cos(deg_to_rad(50.0)):
				continue
		if not _line_clear(origin, tp, node):
			continue  # a wall blocks the field and shields bystanders
		var i := info.duplicate()
		i["kind"] = "cone" if is_cone else "burst"
		node.take_hit(i)
		count += 1
	if is_cone:
		Fx.cone(p, origin, fwd, radius, color)
	else:
		Fx.ring(p.get_parent(), p.global_position, radius, color, 0.4)
	return ""


func _line_clear(a: Vector3, b: Vector3, target: Node) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, Layers.WORLD)
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit:
		return true
	var owner := Projectile.find_hittable(hit.collider)
	return owner == target or (hit.position as Vector3).distance_to(b) < 1.2


## Nearest tagged target within range and line of sight.
func find_target(tag: String, range_m: float) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for n in p.get_tree().get_nodes_in_group("tag:" + tag):
		var node := n as Node3D
		if node == null or not node.is_visible_in_tree():
			continue
		var fp: Vector3 = node.focus_point() if node.has_method("focus_point") else node.global_position
		var d := fp.distance_to(p.chest())
		if d <= range_m and d < best_d and _line_clear(p.chest(), fp, node):
			best = node
			best_d = d
	return best


func _utility_target(ab: Dictionary, ex: String) -> String:
	var tag := String(ab.get("target_tag", ""))
	var t := find_target(tag, float(ab.get("range_m", 8.0)))
	if t == null:
		return "No %s target within %d m." % [tag.replace("_", " "), int(ab.get("range_m", 8.0))]
	# Wind-up, then recheck the target at impact.
	if not is_instance_valid(t) or not t.is_visible_in_tree():
		return "The target vanished. Charge refunded."
	var r: String = t.apply_ability(ex, p)
	if r == "already_open":
		p.say("Already open. No charge spent.", "info")
		return "silent"
	if r == "":
		Fx.ring(p.get_parent(), t.focus_point(), 1.2, Color(p.body_data().get("accent", "#ffffff")))
	return r


func _prune() -> void:
	structures = structures.filter(func(s: Variant) -> bool: return is_instance_valid(s))


func _add_structure(s: CrystalStructure) -> void:
	_prune()
	if structures.size() >= MAX_STRUCTURES:
		(structures[0] as CrystalStructure).dissolve_now()
		structures.remove_at(0)
	structures.append(s)


func _raise_bridge(ab: Dictionary, color: Color) -> String:
	var socket := find_target("bridge_socket", float(ab.get("range_m", 8.0)))
	var s := CrystalStructure.new()
	if socket:
		s.setup("bridge", Vector3(3.4, 0.4, 3.4), color, 15.0)
		p.get_parent().add_child(s)
		s.global_position = socket.global_position + Vector3(0, 2.3, 0)
		s.socket = socket
		if socket.has_method("attach_crystal"):
			socket.attach_crystal(s)
	else:
		var fwd := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
		s.setup("bridge", Vector3(3.0, 0.4, 7.0), color, 15.0)
		p.get_parent().add_child(s)
		s.global_position = p.global_position + fwd * 4.6 + Vector3(0, -0.15, 0)
		s.rotation.y = p.yaw
	_add_structure(s)
	return ""


func spawn_ramp() -> void:
	var ab := ability_for("travel")
	if p.form_id != "" and not p.charge.can_spend(2.0):
		p.say("Not enough charge.", "warn")
		return
	var fwd := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var s := CrystalStructure.new().setup("ramp", Vector3(3.0, 0.4, 7.0), Color(p.body_data().get("accent", "#ffffff")), 10.0)
	p.get_parent().add_child(s)
	s.global_position = p.global_position + fwd * 4.5 + Vector3(0, 1.1, 0)
	s.rotation = Vector3(deg_to_rad(18.0), p.yaw, 0)
	_add_structure(s)
	p.charge.spend(2.0)
	if not ab.is_empty():
		p.say("Crystal ramp.", "info")


func try_vent() -> void:
	if String(p.form_data().get("rig_family", "")) != "tiny":
		p.say("Too big for the vent.", "warn")
		return
	var v := find_target("vent", 3.0) as Vent
	if v == null or v.pair == null:
		p.say("No vent within reach.", "warn")
		return
	p.crawl_from = p.global_position
	p.crawl_to = v.pair.exit_point()
	p.crawl_t = 0.6
	p.visible = false
	p.say("Crawling through the vent...", "info")


func _lift_throw(ab: Dictionary) -> String:
	if p.carrying:
		var thing := p.carrying
		p.carrying = null
		var fwd := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
		var land := p.global_position + fwd * 7.0
		var tw := thing.create_tween()
		tw.tween_property(thing, "global_position", land + Vector3(0, 0.5, 0), 0.45)
		tw.tween_callback(func() -> void:
			if thing.has_method("set_carried"):
				thing.set_carried(false))
		return ""
	var t := find_target(String(ab.get("target_tag", "liftable")), 3.5)
	if t == null:
		return "Nothing liftable within reach."
	p.carrying = t
	if t.has_method("set_carried"):
		t.set_carried(true)
	return ""


func _timed_circuit(_ab: Dictionary) -> String:
	var t := find_target("race_start", 8.0)
	if t == null:
		return "Stand at the race start pad."
	if p.world == null:
		return "No course loaded."
	var r: String = p.world.race.start(p, true)
	return r
