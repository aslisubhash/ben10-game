extends SceneTree
## End-to-end run of the stranded bus rescue inside the real world, using the
## same ability, prop and physics code as play. Two passes: powers and manual.
##   godot --headless --path game --script res://tests/playthrough.gd

var GS: Node
var SS: Node
var passed: int = 0
var failed: int = 0
var w
var p


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
		print("PASS  ", name)
	else:
		failed += 1
		print("FAIL  ", name)
		push_error("FAIL " + name)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _run() -> void:
	GS = root.get_node("GameState")
	SS = root.get_node("SaveService")
	SS.dir = "user://test_play_saves"
	SS.delete_all()
	await _powers_route()
	await _manual_route()
	SS.delete_all()
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _new_world() -> void:
	if w:
		w.queue_free()
		await frames(2)
	w = load("res://scripts/world/game_world.gd").new()
	root.add_child(w)
	await frames(3)
	p = w.player
	w.restore_from_state()
	await frames(3)


func _place(pos: Vector3, look_at: Vector3) -> void:
	p.teleport(pos)
	var d: Vector3 = look_at - pos
	p.yaw = atan2(-d.x, -d.z)
	await frames(15)


func _fire_at(slot: String, target: Vector3) -> String:
	p.cooldowns.clear()
	var ab: Dictionary = p.runner.ability_for(slot)
	var why: String = p.runner.check(ab)
	if why != "":
		return why
	p.aim_point = target
	var r: String = p.runner.execute(ab)
	if r == "":
		p.runner.commit(ab)
	return r


func _become(fid: String) -> void:
	p.charge.value = 100.0
	p.charge.lockout_s = 0.0
	var r: String = p.request_transform(fid)
	check(r == "", "transform to %s (%s)" % [fid, r])
	await frames(40)


func _powers_route() -> void:
	GS.reset()
	await _new_world()
	GS.emit_event("prologue_done", {"method": "tagged"})
	await frames(2)
	check(GS.has_flag("prologue_done") and "rig_depot" in GS.discovered_stops, "prologue unlocks the hero and the depot stop")

	# 01: break both fuse caps with Fire bolt, avoiding the hot lane.
	await _place(Vector3(-4, 0, 26), Vector3(-7, 7.5, 13.6))
	await _become("cinder")
	check(_fire_at("primary", Vector3(-7, 7.55, 13.6)) == "", "fire bolt at the west fuse cap")
	await wait_until(func() -> bool: return GS.has_flag("fuse_fuse_west"), 60)
	check(GS.has_flag("fuse_fuse_west"), "west fuse cap broken by a projectile")
	check(_fire_at("primary", Vector3(7, 7.55, 13.6)) == "", "fire bolt at the east fuse cap")
	await wait_until(func() -> bool: return GS.has_flag("power_off"), 60)
	check(GS.has_flag("power_off") and GS.xp == 100, "power cut: +100 XP once")

	# 02: melt the latch, then a heavy strike on the support pad.
	await _place(Vector3(-3.5, 0, 10), Vector3(-5, 1, 7))
	check(_fire_at("utility", Vector3(-5, 1, 7)) == "", "melt a marked seam on the latch")
	check(GS.has_flag("latch_open"), "latch open")
	var pad_hit: String = _fire_at("primary", Vector3(3.5, 0.3, 8.6))
	await frames(30)
	check(not GS.has_flag("bus_braced"), "a light fire bolt does not brace the bus")
	await _place(Vector3(3.5, 0, 10.6), Vector3(3.5, 0.3, 8.6))
	await _become("fourfold")
	check(_fire_at("primary", Vector3(3.5, 0.3, 8.6)) == "", "double jab on the support pad")
	await frames(5)
	check(GS.has_flag("bus_braced") and GS.xp == 200, "bus braced: +100 XP, level 3")
	check(GS.ally_unlocked("tess"), "Tess joins the roster at level 3")
	await frames(150)

	# 03: lead with Tess and hold the mana shield over the walkway.
	p.revert()
	await frames(5)
	check(w.set_team("tess", "jax") == "", "switch leader to Tess at a safe point")
	var hits := [0]
	GS.world_event.connect(func(ev: String, _d: Dictionary) -> void:
		if ev == "passenger_hit":
			hits[0] += 1)
	var done := false
	for step in 3000:
		# Walk beside the current walker and keep the shield over them.
		var walker = null
		for ps in w.escort.passengers:
			if ps.state == "walking":
				walker = ps
		if walker:
			var target: Vector3 = walker.global_position + Vector3(-1.6, 0, 0)
			p.teleport(Vector3(target.x, 0.05, target.z))
			p.shield.set_active(true, walker.global_position + Vector3(-1.6, 1.4, 0), Vector3(1, 0.9, 0).normalized())
		if GS.has_flag("escort_done"):
			done = true
			break
		await physics_frame
	p.shield.set_active(false, Vector3.ZERO, Vector3.FORWARD)
	check(done and GS.xp == 300, "three passengers crossed under the shield: +100 XP")
	check(hits[0] == 0, "no passenger was hit while shielded (%d hits)" % hits[0])

	# 04: race the line as Velocis.
	await _place(Vector3(8, 0, 22), Vector3(0, 0, -14))
	var back: String = w.set_team("jax", "tess")
	check(back == "", "switch back to Jax (%s)" % back)
	await frames(5)
	await _place(Vector3(8, 0, 22), Vector3(0, 0, -14))
	await _become("velocis")
	check(_fire_at("utility", Vector3(8, 0.5, 20)) == "", "run a timed circuit from the start pad")
	check(w.race.running and w.race.timed, "timed race running")
	# Drive through the gates at speed by sweeping the body between frames.
	var path := [Vector3(0, 0.1, -10), Vector3(0, 0.1, -16), Vector3(33, 0.1, -53), Vector3(37, 0.1, -57.5), Vector3(-33, 0.1, -84), Vector3(-37.5, 0.1, -86.5)]
	for pt in path:
		p.global_position = pt
		await frames(2)
	await frames(5)
	check(GS.has_flag("north_road_open") and GS.xp == 400, "race finished: north road open, +100 XP")

	# 05: raise a crystal bridge over the reflector pad and wait for the beam.
	p.revert()
	await frames(5)
	await _place(Vector3(-18, 0, -93), Vector3(-18, 0, -100))
	await _become("facet")
	check(_fire_at("utility", Vector3(-18, 1, -100)) == "", "raise a bridge over the reflector pad")
	check(w.reflector.is_aligned(), "reflector aligned by the crystal")
	await _place(Vector3(-40, 0, -70), Vector3(-18, 0, -100))
	var stopped: bool = await wait_until(func() -> bool: return GS.has_flag("sentry_stopped"), 900)
	check(stopped and GS.xp == 500, "sentry overloaded by its own beam: +100 XP")
	check(GS.level() == 6 and GS.ally_unlocked("hal") and "canal_stop" in GS.discovered_stops, "level 6, Hal unlocked, bus stop discovered")
	# Autosave happened and reload restores the end state.
	var n: Dictionary = SS.newest()
	check(not n.is_empty() and int(n["payload"]["xp"]) == 500, "autosave holds the completed chapter")


func _manual_route() -> void:
	GS.reset()
	await _new_world()
	GS.emit_event("prologue_done", {"method": "skipped"})
	await frames(2)
	# 01: walk to the manual breaker (hold interact).
	await _place(Vector3(-58, 0, 31), Vector3(-58, 1, 29))
	var target = p.interact_target
	check(target != null and target.object_id == "breaker", "breaker is the interact target")
	if target:
		target.interact(p)
	await frames(2)
	check(GS.has_flag("power_off") and GS.xp == 100, "manual breaker cuts power")
	# Hot lane is dead now: standing on it deals no damage.
	GS.hp = 100.0
	await _place(Vector3(0, 0, 40), Vector3(0, 0, 0))
	await frames(30)
	check(is_equal_approx(GS.hp, 100.0), "hot lane is safe once the power is off")
	# 02: latch release on the maintenance ledge, then the hand winch.
	await _place(Vector3(-3.5, -2.4, 11), Vector3(-2, -1.4, 11))
	target = p.interact_target
	check(target != null and target.object_id == "latch_lever", "latch release reachable on the maintenance path")
	if target:
		target.interact(p)
	await frames(2)
	check(GS.has_flag("latch_open"), "latch opened by hand")
	await _place(Vector3(10, 0, 16.5), Vector3(10, 1, 14.6))
	target = p.interact_target
	check(target != null and target.object_id == "winch", "winch reachable")
	if target:
		target.interact(p)
	await frames(2)
	check(GS.has_flag("bus_braced") and GS.xp == 200, "winch braces the bus")
	# 03: extend the canopy; passengers cross unshielded.
	await frames(150)
	await _place(Vector3(-12, 0, 16.5), Vector3(-12, 1, 14.6))
	target = p.interact_target
	check(target != null and target.object_id == "canopy_lever", "canopy lever reachable")
	if target:
		target.interact(p)
	await frames(2)
	await _place(Vector3(-20, 0, 25), Vector3(0, 0, 0))
	var ok: bool = await wait_until(func() -> bool: return GS.has_flag("escort_done"), 4000)
	check(ok and GS.xp == 300, "passengers cross under the canopy")
	# 04: untimed checkpoint route on foot.
	await _place(Vector3(12, 0, 22), Vector3(12, 1, 20))
	target = p.interact_target
	check(target != null and target.object_id == "manual_pad", "untimed route pad reachable")
	if target:
		target.interact(p)
	await frames(2)
	check(w.race.running and not w.race.timed, "untimed route running")
	for pt in [Vector3(0, 0.1, -10), Vector3(0, 0.1, -16), Vector3(33, 0.1, -53), Vector3(37, 0.1, -57.5), Vector3(-33, 0.1, -84), Vector3(-37.5, 0.1, -86.5)]:
		p.global_position = pt
		await frames(90)  # slow walking pace: no timer to fail
	check(GS.has_flag("north_road_open") and GS.xp == 400, "untimed route completes the race")
	# 05: crank the reflector by hand.
	await _place(Vector3(-22.5, 0, -95), Vector3(-22.5, 1, -97))
	target = p.interact_target
	check(target != null and target.object_id == "crank", "reflector crank reachable")
	if target:
		target.interact(p)
	await frames(2)
	await _place(Vector3(-40, 0, -70), Vector3(-18, 0, -100))
	var stopped: bool = await wait_until(func() -> bool: return GS.has_flag("sentry_stopped"), 900)
	check(stopped and GS.xp == 500 and GS.level() == 6, "manual route ends at 500 XP, level 6")
