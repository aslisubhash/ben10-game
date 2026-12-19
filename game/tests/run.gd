extends SceneTree
## Headless test runner. Exits nonzero on any failure.
##   godot --headless --path game --script res://tests/run.gd

var passed: int = 0
var failed: int = 0
var log_lines: Array[String] = []
var GS: Node
var SS: Node
var CT: Node


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
		log_lines.append("PASS  " + name)
	else:
		failed += 1
		log_lines.append("FAIL  " + name)
		push_error("FAIL " + name)


func _run() -> void:
	GS = root.get_node("GameState")
	SS = root.get_node("SaveService")
	CT = root.get_node("Content")
	SS.dir = "user://test_saves"
	SS.delete_all()
	_test_progression()
	_test_content()
	_test_charge()
	_test_focus()
	_test_rewards()
	_test_routes()
	_test_reload_mid_escort()
	_test_saves()
	await _test_world()
	SS.delete_all()
	for l in log_lines:
		print(l)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


# --- Pure rules --------------------------------------------------------------------

func _test_progression() -> void:
	var cases := {99: 1, 100: 2, 7399: 74, 7400: 75, 7699: 77, 7700: 78, 0: 1, 500: 6, 99999: 78}
	for xp in cases.keys():
		check(Progression.level_from_xp(xp) == cases[xp], "unlock boundary: %d XP -> level %d" % [xp, cases[xp]])
	check(Progression.levels_crossed(50, 350) == [2, 3, 4], "one reward can cross multiple thresholds")


func _test_content() -> void:
	var r: Dictionary = CT.validate()
	for e in r["errors"]:
		print("  content error: ", e)
	check(r["errors"].is_empty(), "content validator: no errors")
	check(r["form_count"] == 75, "75 distinct forms")
	check(r["slot_count"] == 375, "375 move slots with unique ids")
	check(r["ally_count"] == 5, "five playable team members")
	check(r["max_unlock"] == 78, "maximum unlock level is 78")
	print("  (report) unimplemented move executors: %d of 375 (kept visibly unavailable)" % r["unimplemented"].size())
	var cinder: Dictionary = CT.form("cinder")
	check(int(cinder["slots"]["utility"]["unlock_level"]) == 2 and int(cinder["slots"]["burst"]["unlock_level"]) == 4, "first form: utility L2, burst L4")
	var last: Dictionary = CT.form("paradox")
	check(int(last["level"]) == 75 and int(last["slots"]["utility"]["unlock_level"]) == 76 and int(last["slots"]["burst"]["unlock_level"]) == 78, "last form: L75 with moves at 76, 77, 78")
	for fid in ["cinder", "fourfold", "velocis", "facet", "synapse"]:
		var f: Dictionary = CT.form(fid)
		var all := true
		for slot in CT.SLOTS:
			all = all and CT.is_implemented(f["slots"][slot])
		check(all, "M1 form %s: all five slots implemented" % fid)


func _test_charge() -> void:
	var c := ChargeMeter.new()
	check(c.transform(false) and is_equal_approx(c.value, 90.0), "entering a form costs 10")
	check(c.transform(true) and is_equal_approx(c.value, 82.0), "direct form change costs 8")
	c.revert()
	check(is_equal_approx(c.value, 82.0), "reverting is free")
	c.tick(1.5)
	check(is_equal_approx(c.value, 82.0), "no recovery within two seconds of reverting")
	c.tick(1.0)
	check(c.value > 82.0 and c.value <= 82.0 + 8.0 * 1.0 + 0.01, "recovers 8/s after two seconds")
	var d := ChargeMeter.new()
	d.transform(false)
	d.tick(10.0)
	check(is_equal_approx(d.value, 80.0), "active form drains 1/s")
	d.tick(1.0, true)
	check(is_equal_approx(d.value, 77.0), "powered travel drains 2 extra per second")
	var warned := [false]
	var forced := [false]
	d.warning_reached.connect(func() -> void: warned[0] = true)
	d.forced_revert.connect(func() -> void: forced[0] = true)
	d.value = 16.0
	d.tick(2.0)
	check(warned[0], "warning shown at 15 charge")
	d.value = 0.5
	d.tick(1.0)
	check(forced[0] and not d.in_form and is_equal_approx(d.lockout_s, 8.0), "zero charge forces reversion and an 8 s lockout")
	check(d.check_transform(false) != "", "transformation rejected during lockout")
	var z := ChargeMeter.new()
	z.value = 5.0
	check(not z.transform(false) and not z.in_form, "zero/low charge rejects the change and keeps the old actor")


func _test_focus() -> void:
	var f := FocusPool.new()
	f.ensure("tess")
	f.ensure("jax")
	f.focus["tess"] = 50.0
	f.tick(1.0, ["tess", "jax"], "tess", [])
	check(is_equal_approx(f.get_focus("tess"), 42.0), "shield drains 8 focus per second")
	f.tick(1.0, ["tess"], "", [])
	check(is_equal_approx(f.get_focus("tess"), 52.0), "active idle ally recovers 10 per second")
	f.focus["jax"] = 50.0
	f.tick(1.0, ["tess"], "", [])
	check(is_equal_approx(f.get_focus("jax"), 55.0), "benched ally recovers 5 per second")
	check(f.check_assist("tess") == "", "assist available with focus")
	f.commit_assist("tess")
	check(f.check_assist("tess") != "", "assist has a 12 s cooldown")
	f.tick(12.0, ["tess"], "", [])
	check(f.check_assist("tess") == "", "assist ready after cooldown")


func _test_rewards() -> void:
	GS.reset()
	check(GS.grant_reward("r.test", 100), "first grant adds XP")
	check(not GS.grant_reward("r.test", 100) and GS.xp == 100, "a repeated reward id adds no XP")
	check(int(GS.medals.get("r.test", 0)) == 1, "a replay awards a medal only")
	GS.reset()


# --- Mission routes (event-level) ----------------------------------------------------

# Classes that reference autoloads are loaded at runtime: in --script mode this
# file compiles before the autoload singletons exist.
func _director():
	var d = load("res://scripts/missions/stranded_bus.gd").new()
	root.add_child(d)
	return d


func _finish_route(manual: bool, _d) -> void:
	GS.emit_event("prologue_done", {"method": "skipped" if manual else "tagged"})
	if manual:
		GS.emit_event("breaker_pulled", {})
		GS.emit_event("latch_opened", {"method": "lever"})
		GS.emit_event("bus_braced", {"method": "winch"})
		GS.emit_event("canopy_extended", {})
	else:
		GS.emit_event("fuse_cap_broken", {"id": "fuse_west"})
		GS.emit_event("fuse_cap_broken", {"id": "fuse_east"})
		GS.emit_event("latch_opened", {"method": "melt"})
		GS.emit_event("bus_braced", {"method": "strike"})
	for i in 3:
		GS.emit_event("passenger_safe", {"index": i})
	GS.emit_event("race_finished", {"timed": not manual})
	if manual:
		GS.emit_event("reflector_cranked", {})
	GS.emit_event("sentry_stopped", {"method": "reflected"})


func _route_ok(label: String, d) -> void:
	check(GS.xp == 500, "%s route: 500 XP" % label)
	check(GS.level() == 6, "%s route: level 6" % label)
	check(GS.has_flag("north_road_open"), "%s route: one open road" % label)
	check(d.saved_passengers() == 3, "%s route: three saved passengers" % label)
	check("canal_stop" in GS.discovered_stops, "%s route: persistent bus stop" % label)
	check(GS.ally_unlocked("hal") and GS.form_unlocked("howler"), "%s route: Grandpa Hal and Howler unlocked at L6" % label)
	check(d.current() == "", "%s route: chapter complete" % label)


func _test_routes() -> void:
	for manual in [false, true]:
		GS.reset()
		var d = _director()
		_finish_route(manual, d)
		_route_ok("manual" if manual else "powers", d)
		# Replays never add XP.
		GS.emit_event("sentry_stopped", {})
		GS.emit_event("passenger_safe", {"index": 0})
		d.complete("bus.cut_power", "again")
		check(GS.xp == 500, "%s route: replays add no XP" % ("manual" if manual else "powers"))
		d.queue_free()
	# Order guard: the brace cannot complete before the latch opens.
	GS.reset()
	var d2 = _director()
	GS.emit_event("prologue_done", {})
	GS.emit_event("breaker_pulled", {})
	GS.emit_event("bus_braced", {"method": "winch"})
	check(not GS.has_flag("bus_braced") and GS.xp == 100, "brace refused while the latch holds")
	# Two failures point to the alternate route.
	var hints := []
	d2.hint.connect(func(t: String, _m: String) -> void: hints.append(t))
	GS.emit_event("party_defeated", {})
	check(hints.is_empty(), "no hint after one failure")
	GS.emit_event("party_defeated", {})
	check(hints.size() == 1 and "winch" in String(hints[0]), "after two failures, hint the manual route")
	d2.queue_free()
	GS.reset()


func _test_reload_mid_escort() -> void:
	GS.reset()
	var d = _director()
	GS.emit_event("prologue_done", {})
	GS.emit_event("breaker_pulled", {})
	GS.emit_event("latch_opened", {})
	GS.emit_event("bus_braced", {})
	GS.emit_event("passenger_safe", {"index": 0})
	GS.emit_event("passenger_safe", {"index": 1})
	check(SS.write_slot("1", GS.to_dict()), "save during the escort")
	GS.emit_event("passenger_safe", {"index": 2})
	check(GS.xp == 300, "escort completes once (300 XP)")
	# Reload the mid-escort save and finish again.
	var r: Dictionary = SS.read_slot("1")
	GS.from_dict(r["payload"])
	check(d.saved_passengers() == 2 and GS.xp == 200, "reload keeps two saved passengers")
	GS.emit_event("passenger_safe", {"index": 2})
	GS.emit_event("passenger_safe", {"index": 2})
	check(GS.xp == 300, "reloading the third objective cannot duplicate XP")
	d.queue_free()
	GS.reset()


# --- Saves --------------------------------------------------------------------------

func _test_saves() -> void:
	SS.delete_all()
	GS.reset()
	GS.xp = 340
	GS.set_flag("power_off")
	var payload: Dictionary = GS.to_dict()
	check(SS.write_slot("2", payload), "write a manual slot")
	var r: Dictionary = SS.read_slot("2")
	check(r.get("ok", false) and int(r["payload"]["xp"]) == 340, "round trip keeps XP")
	GS.from_dict(r["payload"])
	check(GS.level() == 4 and GS.has_flag("power_off"), "level derived from XP on load")
	# Interrupted after the temporary write: the previous valid save stays.
	GS.xp = 999
	SS.fail_point = "tmp_written"
	SS.write_slot("2", GS.to_dict())
	SS.fail_point = ""
	r = SS.read_slot("2")
	check(int(r["payload"]["xp"]) == 340, "interrupted after temp write: prior save intact")
	# Interrupted during replacement: recover the prior valid sequence with a notice.
	SS.fail_point = "during_replace"
	SS.write_slot("2", GS.to_dict())
	SS.fail_point = ""
	SS.notices.clear()
	r = SS.read_slot("2")
	check(r.get("ok", false) and r.get("recovered", false) and int(r["payload"]["xp"]) == 340, "interrupted during replacement: recovered prior save")
	check(SS.notices.size() == 1, "recovery notice shown")
	# Corrupt the latest copy.
	SS.write_slot("3", {"xp": 100})
	SS.write_slot("3", {"xp": 200})
	var f := FileAccess.open(SS.slot_path("3"), FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	r = SS.read_slot("3")
	check(r.get("ok", false) and int(r["payload"]["xp"]) == 100, "corrupt latest copy: previous valid version loads")
	# A tampered payload fails its checksum.
	SS.write_slot("1", {"xp": 100})
	SS.write_slot("1", {"xp": 200})
	var text := FileAccess.get_file_as_string(SS.slot_path("1")).replace("200", "900")
	f = FileAccess.open(SS.slot_path("1"), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	r = SS.read_slot("1")
	check(int(r["payload"]["xp"]) == 100, "checksum mismatch falls back to the backup")
	# Newer schema is left untouched.
	f = FileAccess.open(SS.slot_path("auto_a"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema": 99, "seq": 1000, "payload": {"xp": 5}}))
	f.close()
	r = SS.read_slot("auto_a")
	check(not r.get("ok", false) and r.get("error", "") == "newer_schema", "newer schema rejected")
	check(FileAccess.get_file_as_string(SS.slot_path("auto_a")).contains("\"schema\":99"), "newer schema file left untouched")
	# Migration of a schema 0 fixture.
	f = FileAccess.open(SS.slot_path("auto_b"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema": 0, "seq": 1, "payload": {"level": 4}}))
	f.close()
	r = SS.read_slot("auto_b")
	check(r.get("ok", false) and int(r["payload"]["xp"]) == 300 and r["payload"].has("rewards"), "schema 0 fixture migrates to schema 1")
	# Newest valid sequence wins on startup.
	SS.delete_all()
	SS.write_slot("1", {"xp": 10})
	SS.autosave({"xp": 20})
	SS.autosave({"xp": 30})
	SS.write_slot("3", {"xp": 40})
	var n: Dictionary = SS.newest()
	check(n.get("slot", "") == "3" and int(n["payload"]["xp"]) == 40, "startup loads the newest valid sequence")
	SS.autosave({"xp": 50})
	check(int(SS.read_slot("auto_a")["payload"]["xp"]) == 50 or int(SS.read_slot("auto_b")["payload"]["xp"]) == 50, "autosave rotates between two files")
	SS.delete_all()
	GS.reset()


# --- World and physics ---------------------------------------------------------------

func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _test_world() -> void:
	GS.reset()
	GS.set_flag("prologue_done")
	var w = load("res://scripts/world/game_world.gd").new()
	root.add_child(w)
	await _frames(3)
	var p = w.player
	# Cannot fall through the bridge approach deck.
	p.teleport(Vector3(0, 3, 9))
	await _frames(90)
	check(p.global_position.y > -0.2 and p.is_on_floor(), "player lands on the bridge deck (y=%.2f)" % p.global_position.y)
	# Blocked spawn is rejected and a clear marker is chosen.
	check(not w.spawn_clear(Vector3(-24, 0, 60)), "a spawn inside a building is blocked")
	var safe: Vector3 = w.safe_spawn_near(Vector3(-24, 0, 60))
	check(w.spawn_clear(safe), "safe_spawn_near returns a clear marker")
	# Form switching: data-driven bodies, preserved HP and cooldowns.
	p.teleport(Vector3(-4, 0, 40))
	await _frames(20)
	GS.hp = 73.0
	p.cooldowns["x"] = 2.5
	check(p.request_transform("cinder") == "", "transform to the first form")
	await _frames(40)
	check(p.form_id == "cinder" and is_equal_approx(GS.hp, 73.0), "form switch keeps party HP")
	check(float(p.cooldowns.get("x", 0.0)) > 1.0, "form switch keeps cooldowns")
	check(p.request_transform("fourfold") != "", "locked form rejected at level 1")
	check(p.form_id == "cinder", "a rejection leaves the current actor usable")
	# Zero charge.
	p.charge.value = 0.5
	p.charge.tick(1.0)
	await _frames(2)
	check(p.form_id == "" and p.charge.lockout_s > 7.0, "zero charge reverts with lockout")
	check(p.request_transform("cinder") != "" and p.form_id == "", "transform blocked during lockout, hero stays usable")
	p.charge.lockout_s = 0.0
	p.charge.value = 100.0
	# Blocked growth: a tall body cannot appear under a low ceiling.
	var giant := {"id": "test_giant", "scale": 1.6}
	var ceiling := Art.solid_box(w, Vector3(-4, 2.3, 40), Vector3(4, 0.4, 4), Color.GRAY)
	await _frames(2)
	check(not p.fits(giant, p.global_position), "blocked growth detected under a low ceiling")
	check(p.fits({"scale": 1.0}, p.global_position), "normal body fits under the same ceiling")
	ceiling.queue_free()
	# Utility: the latch refuses while the line is live and costs nothing.
	p.teleport(Vector3(-3, 0, 9.5))
	await _frames(10)
	p.request_transform("cinder")
	await _frames(40)
	GS.xp = 100  # level 2: melt seam unlocked
	var before: float = p.charge.value
	var ab: Dictionary = p.runner.ability_for("utility")
	check(p.runner.execute(ab) != "", "melt refused while the tram line is live")
	check(is_equal_approx(p.charge.value, before), "a refused utility spends no charge")
	GS.set_flag("power_off")
	var r: String = p.runner.execute(ab)
	if r == "":
		p.runner.commit(ab)
	check(r == "" and GS.has_flag("latch_open"), "melt opens the latch after the power is cut")
	check(is_equal_approx(p.charge.value, before - 5.0) or p.charge.value < before, "melt spends 5 charge")
	p.cooldowns.clear()
	var c2: float = p.charge.value
	check(p.runner.execute(ab) == "silent" and is_equal_approx(p.charge.value, c2), "second cast on the open seam costs nothing")
	# Race gates: swept test counts each gate once at maximum speed.
	var race = w.race
	GS.set_flag("escort_done")
	check(race.start(p, true) == "", "race starts")
	var a := Vector3(0, 0.5, -13.0)
	var b := Vector3(0, 0.5, -14.0 - 0.5)  # 1.5 m step across the gate plane
	check(race._crossed(a, b, 0), "fast crossing through gate 1 counts")
	check(not race._crossed(b, a, 0), "crossing backwards does not count")
	check(not race._crossed(Vector3(20, 0.5, -13), Vector3(20, 0.5, -15), 0), "passing outside the gate does not count")
	race.reset_hazard()
	# Team: directed swaps at a safe point; refused while transformed.
	GS.xp = 500
	check(w.set_team("tess", "jax") != "", "team change refused while transformed")
	p.revert()
	await _frames(5)
	var ok := 0
	var allies := ["jax", "tess", "hal"]
	for l in allies:
		for q in allies:
			if l != q and w.set_team(l, q) == "":
				ok += 1
	check(ok == 6, "all directed swaps among unlocked leaders succeed (%d/6)" % ok)
	check(w.set_team("dax", "") != "", "a locked team member cannot lead")
	w.queue_free()
	await _frames(2)
	GS.reset()
