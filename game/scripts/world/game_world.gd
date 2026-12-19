class_name GameWorld
extends Node3D
## The 256 m x 256 m first-playable block (guide pages 02-04): canal, jammed
## bridge and stranded bus beside the centre seam of four 128 m cells. Built
## from primitive street-kit pieces with a fixed seed so rebuilds keep exits,
## doors and quest anchors in place.

signal request_ui(kind: String)

const HALF := 128.0
const CELL := 128.0
const WATER_Y := -3.0
const SEED := 1536

var player: Player
var partner: Partner
var director: StrandedBus
var focus := FocusPool.new()
var race: RaceCourse
var escort: EscortController
var leaf: BridgeLeaf
var canopy: Canopy
var sentry: Sentry
var reflector: ReflectorPad
var sun: DirectionalLight3D
var markers: Dictionary = {}
var custom_checkpoint: Variant = null
var _scouts_spawned: bool = false
var _rng := RandomNumberGenerator.new()

const SAFE_MARKERS := {
	"south_start": Vector3(-4, 0, 64),
	"south_bridge": Vector3(-10, 0, 18),
	"landing": Vector3(-10, 0, 23),
	"race_start": Vector3(8, 0, 23),
	"north_road": Vector3(-5, 0, -20),
	"north_plaza": Vector3(0, 0, -60),
	"ledge": Vector3(-28, -2.4, 11),
}
const STOPS := {
	"rig_depot": {"name": "Rig depot", "pos": Vector3(-9, 0, 62)},
	"canal_stop": {"name": "Canal bus stop", "pos": Vector3(-12, 0, 17)},
}


func _ready() -> void:
	_rng.seed = SEED
	_build_environment()
	_build_ground()
	_build_bridge()
	_build_buildings()
	_build_props()
	director = StrandedBus.new()
	add_child(director)
	director.objective_completed.connect(_on_objective_completed)
	GameState.flag_changed.connect(func(_f: String, _v: Variant) -> void: refresh_all())
	_spawn_actors()
	refresh_all()
	apply_quality()
	Settings.changed.connect(apply_quality)


# --- Environment ----------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fd0e8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b8c8d8")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("#9fd0e8")
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-35), 0)
	sun.light_energy = 1.1
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)


func apply_quality() -> void:
	var pr := Settings.preset()
	sun.shadow_enabled = bool(pr["shadows"])
	get_viewport().scaling_3d_scale = float(pr["scale"])
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	Engine.max_fps = int(pr["fps"])
	if player and player.camera:
		player.camera.far = float(pr["draw_distance"])


# --- Geometry -------------------------------------------------------------------

func _build_ground() -> void:
	var grass := Color("#8fae6a")
	var pave := Color("#b9b4a8")
	# Banks: solid 6 m thick so the canal is a trench.
	Art.solid_box(self, Vector3(0, -3, 70), Vector3(256, 6, 116), pave)
	Art.solid_box(self, Vector3(0, -3, -70), Vector3(256, 6, 116), pave)
	Art.solid_box(self, Vector3(0, -6.5, 0), Vector3(256, 1, 24), Color("#4a5a52"))
	var water := Art.box_mesh(Vector3(256, 0.1, 24), Color("#2f7fa8"))
	water.position = Vector3(0, WATER_Y, 0)
	add_child(water)
	# Roads and streets (visual strips).
	for r in [[Vector3(0, 0.01, 70), Vector3(12, 0.02, 116)], [Vector3(0, 0.01, -70), Vector3(12, 0.02, 116)],
			[Vector3(0, 0.01, 30), Vector3(256, 0.02, 8)], [Vector3(0, 0.01, -55), Vector3(110, 0.02, 10)]]:
		var m := Art.box_mesh(r[1], Color("#4a4d52"))
		m.position = r[0]
		add_child(m)
	for z in range(44, 128, 10):
		var dash := Art.box_mesh(Vector3(0.25, 0.03, 4), Color("#f2f2f2"))
		dash.position = Vector3(3.2, 0.02, z)
		add_child(dash)
	# Planters on the promenade.
	for x in [-50, -30, 30, 50]:
		var pl := Art.solid_box(self, Vector3(x, 0.4, 21), Vector3(4, 0.8, 3), Color("#6a5a4a"))
		var bush := Art.sphere_mesh(1.3, grass)
		bush.position.y = 1.0
		pl.add_child(bush)
	# Canal railings, with gaps for the bridge and the maintenance stairs.
	for seg in [[-128.0, -41.0], [-39.0, -6.0], [6.0, 128.0]]:
		var w: float = seg[1] - seg[0]
		Art.solid_box(self, Vector3((seg[0] + seg[1]) * 0.5, 0.5, 12.3), Vector3(w, 1.0, 0.3), Color("#c8ccd2"))
	for seg in [[-128.0, -6.0], [6.0, 128.0]]:
		var w: float = seg[1] - seg[0]
		Art.solid_box(self, Vector3((seg[0] + seg[1]) * 0.5, 0.5, -12.3), Vector3(w, 1.0, 0.3), Color("#c8ccd2"))
	# Maintenance ledge under the south approach, reached by stairs at x = -40.
	Art.solid_box(self, Vector3(-14, -2.7, 11), Vector3(36, 0.6, 2), Color("#7a7a6a"))
	for i in 8:
		var y := -0.3 * (i + 1)
		Art.solid_box(self, Vector3(-40.0 + i * 1.0, y - 0.3, 11), Vector3(1.0, 0.6, 2), Color("#8a8a7a"))
	# Invisible world bounds.
	for b in [[Vector3(HALF + 1, 10, 0), Vector3(2, 40, 260)], [Vector3(-HALF - 1, 10, 0), Vector3(2, 40, 260)],
			[Vector3(0, 10, HALF + 1), Vector3(260, 40, 2)], [Vector3(0, 10, -HALF - 1), Vector3(260, 40, 2)]]:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		body.add_child(cs)
		body.position = b[0]
		add_child(body)


func _build_bridge() -> void:
	var deck := Color("#7a7f88")
	Art.solid_box(self, Vector3(0, -0.25, 9), Vector3(12, 0.5, 6), deck)
	Art.solid_box(self, Vector3(0, -0.25, -9), Vector3(12, 0.5, 6), deck)
	for z in [9.0, -9.0]:
		for x in [-6.0, 6.0]:
			Art.solid_box(self, Vector3(x, 0.5, z), Vector3(0.25, 1.0, 6), Color("#c8ccd2"))
		Art.solid_box(self, Vector3(0, -3.5, z), Vector3(3, 6, 2), Color("#5a5f66"))
	leaf = BridgeLeaf.new()
	leaf.position = Vector3(0, 0, -6)
	add_child(leaf)
	# Overhead line gantry (source of falling debris during the escort).
	for x in [-7.0, 7.0]:
		var beam := Art.box_mesh(Vector3(0.35, 0.35, 30), Color("#4a5058"))
		beam.position = Vector3(x, 9.0, 0)
		add_child(beam)
		for z in [-14.0, 14.0]:
			var post := Art.box_mesh(Vector3(0.3, 9.0, 0.3), Color("#4a5058"))
			post.position = Vector3(x, 4.5, z)
			add_child(post)
	for z in [-6.0, 0.0, 6.0]:
		var cross := Art.box_mesh(Vector3(14.4, 0.3, 0.3), Color("#4a5058"))
		cross.position = Vector3(0, 9.0, z)
		add_child(cross)


func _build_buildings() -> void:
	var palettes := [
		[Color("#d8b48a"), Color("#c87a5a"), Color("#e8d8b8")],  # south: old town warmth
		[Color("#8aa8c8"), Color("#a8b8c8"), Color("#c8d0d8")],  # north: civic core
	]
	for x in range(-120, 121, 16):
		for z in range(44, 125, 16):
			if absi(x) < 16:
				continue
			_building(Vector3(x, 0, z), palettes[0])
	for x in range(-120, 121, 16):
		for z in range(-124, -19, 16):
			if absi(x) < 60:
				continue
			_building(Vector3(x, 0, z), palettes[1])
	# Promenade ends.
	for x in [-104, -88, -72, 72, 88, 104]:
		_building(Vector3(x, 0, 18), palettes[0], 6.0)


func _building(base: Vector3, palette: Array, max_h: float = 28.0) -> void:
	var w := _rng.randf_range(10, 13.5)
	var d := _rng.randf_range(10, 13.5)
	var h := _rng.randf_range(6, max_h) if max_h > 8.0 else max_h
	var c: Color = palette[_rng.randi() % palette.size()]
	var b := Art.solid_box(self, base + Vector3(0, h * 0.5, 0), Vector3(w, h, d), c)
	var roof := Art.box_mesh(Vector3(w + 0.4, 0.4, d + 0.4), c.darkened(0.35))
	roof.position.y = h * 0.5 + 0.2
	b.add_child(roof)
	# Painted windows: two-tone bands rather than geometry.
	var rows := int(h / 3.5)
	for i in rows:
		var band := Art.box_mesh(Vector3(w + 0.05, 0.9, d + 0.05), c.darkened(0.2))
		band.position.y = -h * 0.5 + 2.2 + i * 3.5
		b.add_child(band)


func _switch(pos: Vector3, id: String, text: String, hold: float, ev: String, color: Color = Color("#e8c23a")) -> SwitchProp:
	var s := SwitchProp.new().setup(id, text, hold, ev, color)
	s.position = pos
	return s


func _build_props() -> void:
	# Objective 1: fuse caps, the manual breaker and the hot lane.
	var fw := FuseCap.new().setup("fuse_west")
	fw.position = Vector3(-7, 0, 13.6)
	add_child(fw)
	var fe := FuseCap.new().setup("fuse_east")
	fe.position = Vector3(7, 0, 13.6)
	add_child(fe)
	markers["fuse_west"] = fw
	markers["fuse_east"] = fe
	var lane := HotLane.new().setup(Vector3(2.4, 1.2, 44))
	lane.position = Vector3(0, 0, 34)
	add_child(lane)
	var breaker := _switch(Vector3(-58, 0, 29), "breaker", "Pull the manual breaker", 1.5, "breaker_pulled", Color("#ff6a3a"))
	breaker.condition = func(_p: Node) -> String:
		return "" if GameState.has_flag("prologue_done") else "Not yet."
	breaker.once_flag = "power_off"
	add_child(breaker)
	var box := Art.solid_box(self, Vector3(-58, 1.5, 27.6), Vector3(2.4, 3, 0.8), Color("#5a6066"))
	box.add_child(Art.label3d("BREAKER", 40, Color("#ffd23a")))
	markers["breaker"] = breaker

	# Objective 2: latch, latch release, support pad and hand winch.
	var latch := BridgeLatch.new()
	latch.position = Vector3(-5.0, 0, 7.0)
	add_child(latch)
	markers["latch"] = latch
	var lever := _switch(Vector3(-2, -2.4, 11), "latch_lever", "Pull the latch release", 1.0, "latch_opened")
	lever.event_data = {"method": "lever"}
	lever.condition = func(_p: Node) -> String:
		return "" if GameState.has_flag("power_off") else "The line is live. Cut the power first."
	lever.once_flag = "latch_open"
	add_child(lever)
	markers["latch_lever"] = lever
	var pad := SupportPad.new()
	pad.position = Vector3(3.5, 0, 8.6)
	add_child(pad)
	markers["support_pad"] = pad
	var winch := _switch(Vector3(10, 0, 14.6), "winch", "Crank the hand winch", 3.0, "bus_braced")
	winch.event_data = {"method": "winch"}
	winch.condition = func(_p: Node) -> String:
		return "" if GameState.has_flag("latch_open") else "The latch still holds the leaf."
	winch.once_flag = "bus_braced"
	add_child(winch)
	markers["winch"] = winch

	# Objective 3: walkway, canopy and landing.
	canopy = Canopy.new()
	canopy.position = Vector3(-3.5, 3.5, 3)
	add_child(canopy)
	var cl := _switch(Vector3(-12, 0, 14.6), "canopy_lever", "Extend the walkway canopy", 1.0, "canopy_extended", Color("#3ae0b0"))
	cl.condition = func(_p: Node) -> String:
		return "" if GameState.has_flag("bus_braced") else "Nothing to cover yet."
	cl.once_flag = "canopy_extended"
	add_child(cl)
	markers["canopy_lever"] = cl
	var landing := Node3D.new()
	landing.position = SAFE_MARKERS["landing"]
	landing.add_child(Art.ring_mesh(2.2, 0.35, Color(0.4, 1.0, 0.5, 0.9)))
	var ll := Art.label3d("SAFE LANDING", 40, Color("#6aff8a"))
	ll.position.y = 2.2
	landing.add_child(ll)
	add_child(landing)
	markers["landing"] = landing
	escort = EscortController.new()
	escort.leaf = leaf
	escort.canopy = canopy
	escort.landing = SAFE_MARKERS["landing"]
	add_child(escort)
	var walk := Node3D.new()
	walk.position = Vector3(-3.5, 0, 4)
	add_child(walk)
	markers["walkway"] = walk

	# Objective 4: race pads and gates.
	race = RaceCourse.new()
	race.add_gate(Vector3(0, 0, -14), Vector3(0, 0, -1))
	race.add_gate(Vector3(35, 0, -55), Vector3(35, 0, -41))
	race.add_gate(Vector3(-35, 0, -85), Vector3(-70, 0, -30))
	add_child(race)
	var rs := _switch(Vector3(8, 0, 20), "race_start", "Start the timed race (20 s)", 0.0, "race_start_request", Color("#3ee0f0"))
	rs.tags = ["race_start"]
	rs.event_data = {"timed": true}
	rs.condition = func(_p: Node) -> String:
		return "" if race.available() else "The course is not open."
	rs.visible_when = func() -> bool: return race.available()
	add_child(rs)
	markers["race_start"] = rs
	var mp := _switch(Vector3(12, 0, 20), "manual_pad", "Untimed checkpoint route", 0.0, "race_start_request", Color("#b8f24a"))
	mp.event_data = {"timed": false}
	mp.condition = rs.condition
	mp.visible_when = rs.visible_when
	add_child(mp)
	markers["manual_pad"] = mp
	GameState.world_event.connect(func(ev: String, data: Dictionary) -> void:
		if ev == "race_start_request" and player:
			var r := race.start(player, bool(data.get("timed", true)))
			if r != "":
				GameState.notify.emit(r, "warn"))

	# Objective 5: north barrier, sentry, reflector pad, crank and cover.
	var barrier := Art.solid_box(self, Vector3(0, 1.5, -95), Vector3(120, 3, 1), Color("#e85a2a"))
	barrier.set_meta("north_barrier", true)
	markers["north_barrier_node"] = barrier
	var bl := Art.label3d("ROAD CLOSED", 72, Color("#ffd23a"))
	bl.position = Vector3(0, 2.5, 0.8)
	barrier.add_child(bl)
	sentry = Sentry.new()
	sentry.position = Vector3(28, 0, -120)
	sentry.sweep_a = Vector3(-45, 1, -100)
	sentry.sweep_b = Vector3(45, 1, -100)
	add_child(sentry)
	markers["sentry"] = sentry
	reflector = ReflectorPad.new()
	reflector.position = Vector3(-18, 0, -100)
	add_child(reflector)
	markers["reflector"] = reflector
	var crank := _switch(Vector3(-22.5, 0, -97), "crank", "Crank the reflector by hand", 4.0, "reflector_cranked")
	crank.condition = func(_p: Node) -> String:
		return "" if GameState.has_flag("north_road_open") else "Unavailable"
	crank.once_flag = "reflector_cranked"
	add_child(crank)
	markers["crank"] = crank
	for c in [Vector3(-8, 1, -104), Vector3(6, 1, -109), Vector3(-30, 1, -106), Vector3(14, 1, -102)]:
		Art.solid_box(self, c, Vector3(2.2, 2.0, 2.2), Color("#8a6a3a"))

	# Traversal, practice and side content.
	var va := Vent.new().setup("vent_promenade")
	va.position = Vector3(-24, 0, 15.5)
	add_child(va)
	var vb := Vent.new().setup("vent_ledge")
	vb.position = Vector3(-20, -2.4, 11)
	vb.exit_offset = Vector3(1.4, 0.2, 0)
	add_child(vb)
	va.pair = vb
	vb.pair = va
	for i in 3:
		var d := TrainingDummy.new()
		d.position = Vector3(-30 - i * 4, 0, 31)
		add_child(d)
	for i in 2:
		var lf := Liftable.new()
		lf.object_id = "rubble_%d" % i
		lf.position = Vector3(20 + i * 4, 0, 19)
		add_child(lf)
	var kiosk := Kiosk.new()
	kiosk.position = Vector3(-30, 0, -40)
	kiosk.rotation.y = PI
	add_child(kiosk)
	markers["kiosk"] = kiosk
	for id in STOPS.keys():
		var stop := Node3D.new()
		stop.position = STOPS[id]["pos"]
		var post := Art.box_mesh(Vector3(0.2, 3.0, 0.2), Color("#2a5a8a"))
		post.position.y = 1.5
		stop.add_child(post)
		var sign := Art.box_mesh(Vector3(1.2, 1.0, 0.1), Color("#3a8ae8"), 0.4)
		sign.position.y = 3.0
		stop.add_child(sign)
		var l := Art.label3d(STOPS[id]["name"], 36, Color("#ffffff"))
		l.position.y = 4.0
		stop.add_child(l)
		stop.set_meta("stop_id", id)
		add_child(stop)
		markers["stop_" + id] = stop


func _spawn_actors() -> void:
	player = Player.new()
	player.world = self
	player.focus = focus
	add_child(player)
	partner = Partner.new()
	partner.leader = player
	add_child(partner)
	focus.ensure("jax")


# --- State --------------------------------------------------------------------

func refresh_all() -> void:
	get_tree().call_group("prop", "world_refresh")
	leaf.world_refresh()
	var barrier: StaticBody3D = markers["north_barrier_node"]
	var open := GameState.has_flag("north_road_open")
	barrier.visible = not open
	barrier.collision_layer = 0 if open else Layers.WORLD
	for id in STOPS.keys():
		(markers["stop_" + id] as Node3D).visible = id in GameState.discovered_stops
	if open and not GameState.has_flag("sentry_stopped") and not _scouts_spawned:
		_scouts_spawned = true
		for pos in [Vector3(-10, 2.2, -72), Vector3(16, 2.2, -80)]:
			var s := Scout.new()
			s.position = pos
			add_child(s)


func marker_position(name: String) -> Variant:
	if markers.has(name):
		var n: Node3D = markers[name]
		return n.focus_point() if n.has_method("focus_point") else n.global_position
	if SAFE_MARKERS.has(name):
		return SAFE_MARKERS[name]
	return null


func water_level() -> float:
	return WATER_Y + 0.2


func checkpoint_position() -> Vector3:
	if custom_checkpoint != null:
		return custom_checkpoint
	var obj := Content.bus_objective(director.current())
	var name := String(obj.get("checkpoint", "south_bridge"))
	if name == "" or not SAFE_MARKERS.has(name):
		name = "south_bridge"
	return SAFE_MARKERS[name]


func set_custom_checkpoint(p: Vector3) -> void:
	custom_checkpoint = p


## Nearest safe marker whose capsule space is clear (a blocked spawn is skipped).
func safe_spawn_near(p: Vector3) -> Vector3:
	var names := SAFE_MARKERS.keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		return (SAFE_MARKERS[a] as Vector3).distance_to(p) < (SAFE_MARKERS[b] as Vector3).distance_to(p))
	for n in names:
		if spawn_clear(SAFE_MARKERS[n]):
			return SAFE_MARKERS[n]
	return SAFE_MARKERS["south_start"]


func spawn_clear(p: Vector3) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = Layers.WORLD
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func on_fell_in_water(p: Player) -> void:
	if p.form_id == "cinder":
		GameState.notify.emit("Water put out the flames.", "info")
	var to := safe_spawn_near(p.global_position)
	p.teleport(to)
	p.take_damage(10.0, "water")
	GameState.notify.emit("Pulled out of the canal.", "warn")


func on_party_defeated() -> void:
	GameState.emit_event("party_defeated", {})
	escort.reset_hazard()
	race.reset_hazard()
	sentry.reset_hazard()
	player.revert(true)
	player.charge.value = ChargeMeter.MAX
	player.charge.lockout_s = 0.0
	GameState.hp = 100.0
	var to := checkpoint_position()
	if not spawn_clear(to):
		to = safe_spawn_near(to)
	player.teleport(to)
	partner.snap_near_leader()
	GameState.notify.emit("Defeated. Back at the checkpoint; your progress is kept.", "warn")


func _on_objective_completed(_id: String, _method: String) -> void:
	custom_checkpoint = null
	GameState.hp = minf(100.0, GameState.hp + 25.0)
	autosave()


func request_assist() -> void:
	if partner.ally_id == "":
		GameState.notify.emit("No partner. Press Z to pick one.", "warn")
		return
	var r := focus.check_assist(partner.ally_id)
	if r == "":
		r = partner.assist()
		if r == "":
			focus.commit_assist(partner.ally_id)
			GameState.notify.emit("%s: %s" % [Content.ally(partner.ally_id)["name"], Content.ally(partner.ally_id)["assist"]["name"]], "info")
			return
	GameState.notify.emit(r, "warn")


## Reason the team cannot change here, or "".
func team_change_blocked() -> String:
	if player.form_id != "":
		return "Revert before switching away from a form (T)."
	if player.carrying:
		return "Put down what you are carrying first."
	if not player.is_on_floor():
		return "Land first."
	for e in get_tree().get_nodes_in_group("enemy"):
		if (e as Node3D).global_position.distance_to(player.global_position) < 20.0:
			return "Not during combat."
	if race.running:
		return "Not during the race."
	return ""


func set_team(new_leader: String, new_partner: String) -> String:
	var blocked := team_change_blocked()
	if blocked != "":
		return blocked
	if not GameState.ally_unlocked(new_leader):
		return "That team member is not unlocked yet."
	if new_partner != "" and not GameState.ally_unlocked(new_partner):
		return "That partner is not unlocked yet."
	player._end_shield()
	GameState.set_team(new_leader, new_partner)
	apply_team()
	return ""


func apply_team() -> void:
	player.ally_id = GameState.leader
	player.form_id = ""
	player.rebuild_body()
	focus.ensure(GameState.leader)
	if GameState.partner != "":
		focus.ensure(GameState.partner)
	partner.set_ally(GameState.partner)
	partner.snap_near_leader()


func _process(delta: float) -> void:
	var active := [GameState.leader]
	if GameState.partner != "":
		active.append(GameState.partner)
	focus.tick(delta, active, GameState.leader if player.shielding else "", [])


func fast_travel(stop_id: String) -> String:
	if not stop_id in GameState.discovered_stops:
		return "That stop has not been discovered."
	for e in get_tree().get_nodes_in_group("enemy"):
		if (e as Node3D).global_position.distance_to(player.global_position) < 25.0:
			return "Cannot travel during combat."
	if race.running:
		return "Cannot travel during the race."
	var to: Vector3 = STOPS[stop_id]["pos"] + Vector3(1.5, 0, 0)
	if not spawn_clear(to):
		to = safe_spawn_near(to)
	player.revert()
	player.teleport(to)
	partner.snap_near_leader()
	autosave()
	return ""


# --- Saving ---------------------------------------------------------------------

func capture_state() -> Dictionary:
	GameState.anchor = {
		"cell": [int(floor((player.global_position.x + HALF) / CELL)), int(floor((player.global_position.z + HALF) / CELL))],
		"pos": [player.last_safe_floor.x, player.last_safe_floor.y, player.last_safe_floor.z],
	}
	GameState.charge = player.charge.to_dict()
	GameState.cooldowns = player.cooldowns.duplicate()
	return GameState.to_dict()


func autosave() -> void:
	SaveService.autosave(capture_state())


func save_manual(slot: String) -> bool:
	return SaveService.write_slot(slot, capture_state())


## Place the leader from the loaded anchor, avoiding a blocked spawn.
func restore_from_state() -> void:
	player.charge.from_dict(GameState.charge)
	player.cooldowns = GameState.cooldowns.duplicate()
	apply_team()
	var pos: Vector3 = SAFE_MARKERS["south_start"]
	var a: Dictionary = GameState.anchor
	if a.has("pos"):
		var arr: Array = a["pos"]
		pos = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	elif SAFE_MARKERS.has(String(a.get("marker", ""))):
		pos = SAFE_MARKERS[a["marker"]]
	if not spawn_clear(pos):
		pos = safe_spawn_near(pos)
	player.teleport(pos)
	player.yaw = 0.0
	partner.snap_near_leader()
	refresh_all()
