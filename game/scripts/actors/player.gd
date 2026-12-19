class_name Player
extends CharacterBody3D
## The leader. One CharacterBody3D owns movement, HP (party pool), input and
## safe anchors; a child visual is rebuilt from data on every form or leader
## change. Only Jax transforms.

signal said(text: String, kind: String)

const GRAVITY := 22.0
const JUMP_V := 8.0
const DODGE_S := 0.25
const DODGE_SPEED := 24.0
const DODGE_IMMUNITY := 0.22
const HIT_PROTECTION := 0.45
const TRANSFORM_S := 0.45
const MAX_TRAVEL_SPEED := 30.0
const CAMERA_PROFILES := {
	"normal": {"length": 4.5, "height": 1.6},
	"tiny": {"length": 2.4, "height": 0.7},
	"giant": {"length": 8.0, "height": 3.0},
}

var ally_id: String = "jax"
var form_id: String = ""
var charge := ChargeMeter.new()
var focus: FocusPool
var cooldowns: Dictionary = {}
var world: Node = null
var runner: AbilityRunner

# Camera rig
var cam_root: Node3D
var cam_pitch: Node3D
var spring: SpringArm3D
var camera: Camera3D
var yaw: float = 0.0
var pitch: float = -0.22
var cam_profile: String = "normal"

# Body
var visual: Node3D
var col_shape: CollisionShape3D
var capsule := CapsuleShape3D.new()
var body_scale: float = 1.0

# Timers and states
var invuln_t: float = 0.0
var protect_t: float = 0.0
var bubble_t: float = 0.0
var facet_cd: float = 0.0
var dodge_t: float = 0.0
var dodge_cd: float = 0.0
var dodge_dir: Vector3 = Vector3.ZERO
var dash_t: float = 0.0
var dash_vel: Vector3 = Vector3.ZERO
var transform_t: float = -1.0
var pending_form: String = ""
var hover_used: float = 0.0
var travel_active: bool = false
var glide: bool = false
var carrying: Node3D = null
var crawl_t: float = 0.0
var crawl_from: Vector3
var crawl_to: Vector3
var input_enabled: bool = true
var scan_t: float = 0.0
var last_safe_floor: Vector3 = Vector3.ZERO
var interact_target: Prop = null
var interact_reason: String = ""
var hold_progress: float = 0.0
var shield: ManaShield = null
var shielding: bool = false
var _shield_toggled: bool = false
var _ring: MeshInstance3D
var _bubble: MeshInstance3D
var aim_point: Vector3 = Vector3.ZERO


func _ready() -> void:
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.4
	col_shape = CollisionShape3D.new()
	col_shape.shape = capsule
	add_child(col_shape)
	runner = AbilityRunner.new(self)
	add_to_group("leader")
	_build_camera()
	_ring = Art.ring_mesh(1.4, 0.25, Color(0.72, 0.95, 0.29, 0.9))
	_ring.visible = false
	add_child(_ring)
	_bubble = Art.sphere_mesh(1.3, Color(0.69, 0.42, 1.0, 0.25), 0.0, 16)
	_bubble.material_override = Art.unshaded(Color(0.69, 0.42, 1.0, 0.25))
	_bubble.position.y = 1.0
	_bubble.visible = false
	add_child(_bubble)
	shield = ManaShield.new()
	add_child(shield)
	charge.forced_revert.connect(_on_forced_revert)
	charge.warning_reached.connect(func() -> void: say("Charge low!", "warn"))
	rebuild_body()
	last_safe_floor = global_position


func say(text: String, kind: String = "info") -> void:
	said.emit(text, kind)
	GameState.notify.emit(text, kind)


# --- Body ------------------------------------------------------------------

func body_data() -> Dictionary:
	if form_id != "":
		return Content.form(form_id)
	var a := Content.ally(ally_id)
	return {"id": ally_id, "rig_family": "humanoid", "color": a.get("color", "#3a7a3a"),
		"accent": a.get("accent", "#b8f24a"), "scale": 1.0, "camera_profile": "normal"}


func rebuild_body() -> void:
	var data := body_data()
	if visual:
		visual.queue_free()
	visual = BodyVisual.build(data)
	add_child(visual)
	body_scale = float(data.get("scale", 1.0))
	var size := capsule_size(data)
	capsule.radius = size.x
	capsule.height = size.y
	col_shape.position.y = size.y * 0.5
	cam_profile = String(data.get("camera_profile", "normal"))


static func capsule_size(data: Dictionary) -> Vector2:
	var s := float(data.get("scale", 1.0))
	var radius := maxf(0.2, 0.35 * s)
	var height := maxf(radius * 2.0 + 0.1, 1.8 * s)
	return Vector2(radius, height)


func fits(data: Dictionary, at: Vector3) -> bool:
	var size := capsule_size(data)
	var shape := CapsuleShape3D.new()
	shape.radius = size.x
	shape.height = size.y
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), at + Vector3(0, size.y * 0.5 + 0.05, 0))
	q.collision_mask = Layers.WORLD
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func is_hero() -> bool:
	return ally_id == "jax"


func form_data() -> Dictionary:
	return Content.form(form_id) if form_id != "" else {}


# --- Transformation ------------------------------------------------------------

func request_transform(fid: String) -> String:
	var reason := check_transform(fid)
	if reason != "":
		say(reason, "warn")
		return reason
	charge.transform(form_id != "")
	pending_form = fid
	transform_t = 0.0
	_ring.visible = true
	return ""


func check_transform(fid: String) -> String:
	if not is_hero():
		return "Only Jax can transform."
	if not GameState.has_flag("prologue_done"):
		return "Finish the prologue first."
	if fid == form_id:
		return "Already in that form."
	var f := Content.form(fid)
	if f.is_empty():
		return "Unknown form."
	if GameState.level() < int(f["level"]):
		return "%s unlocks at level %d." % [f["name"], int(f["level"])]
	if transform_t >= 0.0:
		return "Transformation in progress."
	if carrying:
		return "Drop what you are carrying first."
	if crawl_t > 0.0:
		return "Leave the vent first."
	var r := charge.check_transform(form_id != "")
	if r != "":
		return r
	if not fits(f, global_position):
		return "No room for that body here."
	return ""


func revert(forced: bool = false) -> void:
	if form_id == "" and transform_t < 0.0:
		return
	transform_t = -1.0
	pending_form = ""
	_ring.visible = false
	form_id = ""
	if not forced:
		charge.revert()
	_end_shield()
	travel_active = false
	rebuild_body()
	var me := body_data()
	if crawl_t > 0.0:
		crawl_t = 0.0
		visible = true
		global_position = crawl_from
	elif not fits(me, global_position):
		global_position = last_safe_floor
		say("Moved to a clear exit.", "info")
	if not is_on_floor():
		glide = true


func _on_forced_revert() -> void:
	say("Charge empty. Reverted. Device locked for 8 s.", "warn")
	revert(true)


func _update_transform(delta: float) -> void:
	if transform_t < 0.0:
		return
	var prev := transform_t
	transform_t += delta
	if Settings.reduced_flash:
		_ring.scale = Vector3(1, 0.15, 1)
	else:
		_ring.scale = Vector3(1, 0.15, 1) * (0.6 + transform_t * 2.0)
	if prev < 0.18 and transform_t >= 0.18:
		# Swap visual and collision together on a physics tick.
		if fits(Content.form(pending_form), global_position):
			form_id = pending_form
			rebuild_body()
		else:
			say("No room to finish the change.", "warn")
			charge.cancel_transform(form_id != "", form_id != "")
			transform_t = -1.0
			_ring.visible = false
			return
	if transform_t >= 0.30:
		_ring.visible = false
	if transform_t >= TRANSFORM_S:
		transform_t = -1.0
		pending_form = ""


func attacks_ready() -> bool:
	return transform_t < 0.0 and crawl_t <= 0.0


# --- Camera -------------------------------------------------------------------

func _build_camera() -> void:
	cam_root = Node3D.new()
	cam_root.top_level = true
	add_child(cam_root)
	cam_pitch = Node3D.new()
	cam_root.add_child(cam_pitch)
	spring = SpringArm3D.new()
	spring.spring_length = 4.5
	spring.collision_mask = Layers.WORLD
	var sph := SphereShape3D.new()
	sph.radius = 0.25
	spring.shape = sph
	spring.add_excluded_object(get_rid())
	cam_pitch.add_child(spring)
	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 600.0
	spring.add_child(camera)
	camera.current = true


func _update_camera(delta: float) -> void:
	var prof: Dictionary = CAMERA_PROFILES.get(cam_profile, CAMERA_PROFILES["normal"])
	var pad := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if input_enabled and pad.length() > 0.0:
		yaw -= pad.x * Settings.pad_sensitivity * delta
		pitch -= pad.y * Settings.pad_sensitivity * delta * (-1.0 if Settings.invert_y else 1.0)
	pitch = clampf(pitch, -1.2, 0.9)
	var target := global_position + Vector3(0, prof["height"], 0)
	cam_root.global_position = cam_root.global_position.lerp(target, minf(1.0, delta * 18.0)) if cam_root.global_position.distance_to(target) < 6.0 else target
	cam_root.rotation = Vector3(0, yaw, 0)
	cam_pitch.rotation = Vector3(pitch, 0, 0)
	spring.spring_length = lerpf(spring.spring_length, prof["length"], minf(1.0, delta * 4.0))


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		yaw -= m.relative.x * Settings.mouse_sensitivity * 0.01
		pitch -= m.relative.y * Settings.mouse_sensitivity * 0.01 * (-1.0 if Settings.invert_y else 1.0)


func aim_dir() -> Vector3:
	return -camera.global_transform.basis.z


func compute_aim_point() -> Vector3:
	var from := camera.global_position
	var to := from + aim_dir() * 90.0
	var q := PhysicsRayQueryParameters3D.create(from, to, Layers.SHOT_MASK)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else to


func chest() -> Vector3:
	return global_position + Vector3(0, capsule.height * 0.7, 0)


# --- Damage -------------------------------------------------------------------

func take_damage(amount: float, kind: String = "") -> void:
	if invuln_t > 0.0 or protect_t > 0.0 or crawl_t > 0.0:
		return
	if bubble_t > 0.0:
		return
	if form_id == "facet" and kind == "bolt" and facet_cd <= 0.0:
		facet_cd = 6.0
		say("Armour deflected the shot.", "info")
		return
	if form_id == "cinder" and kind == "heat":
		return
	GameState.hp = maxf(0.0, GameState.hp - amount)
	protect_t = HIT_PROTECTION
	if GameState.hp <= 0.0 and world:
		world.on_party_defeated()


func heal(amount: float) -> void:
	GameState.hp = minf(100.0, GameState.hp + amount)


# --- Main loop --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	for k in cooldowns.keys():
		cooldowns[k] = maxf(0.0, cooldowns[k] - delta)
	invuln_t = maxf(0.0, invuln_t - delta)
	protect_t = maxf(0.0, protect_t - delta)
	bubble_t = maxf(0.0, bubble_t - delta)
	facet_cd = maxf(0.0, facet_cd - delta)
	dodge_cd = maxf(0.0, dodge_cd - delta)
	scan_t = maxf(0.0, scan_t - delta)
	_bubble.visible = bubble_t > 0.0
	charge.tick(delta, travel_active)
	travel_active = false
	_update_transform(delta)
	_update_camera(delta)
	aim_point = compute_aim_point()

	if crawl_t > 0.0:
		crawl_t -= delta
		if crawl_t <= 0.0:
			global_position = crawl_to
			visible = true
			say("Out of the vent.", "info")
		return

	var input := Vector2.ZERO
	if input_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := Basis(Vector3.UP, yaw)
	var move := basis_yaw * Vector3(input.x, 0, input.y)
	if move.length() > 1.0:
		move = move.normalized()

	var speed := move_speed()
	var travel := _travel(delta, move)
	if travel.has("speed"):
		speed = travel["speed"]

	# Dodge on the ground (B is descend while airborne on a controller).
	if input_enabled and Input.is_action_just_pressed("dodge") and is_on_floor() and dodge_cd <= 0.0:
		dodge_t = DODGE_S
		dodge_cd = 0.7
		invuln_t = DODGE_IMMUNITY
		dodge_dir = move.normalized() if move.length() > 0.1 else -(basis_yaw * Vector3.FORWARD)

	var hvel := Vector3(velocity.x, 0, velocity.z)
	if dodge_t > 0.0:
		dodge_t -= delta
		hvel = dodge_dir * DODGE_SPEED
	elif dash_t > 0.0:
		dash_t -= delta
		hvel = dash_vel
	else:
		var target := move * speed
		var accel := 60.0 if is_on_floor() else 18.0
		hvel = hvel.move_toward(target, accel * delta)
	hvel = hvel.limit_length(MAX_TRAVEL_SPEED)

	var vy := velocity.y
	if is_on_floor():
		hover_used = 0.0
		glide = false
		if vy < 0.0:
			vy = 0.0
		if input_enabled and Input.is_action_just_pressed("jump") and dodge_t <= 0.0:
			vy = JUMP_V * (1.12 if form_id == "fourfold" else 1.0)
	else:
		var g := GRAVITY
		if dash_t > 0.0:
			g = 0.0
		elif glide and vy < 0.0:
			g = GRAVITY * 0.25
			vy = maxf(vy, -4.0)
		if input_enabled and Input.is_action_pressed("descend"):
			g *= 2.0
		vy -= g * delta
	if travel.has("vy"):
		vy = travel["vy"]
	velocity = Vector3(hvel.x, vy, hvel.z)
	move_and_slide()

	# Face movement; face the aim while attacking or shielding.
	var face := Vector3(velocity.x, 0, velocity.z)
	if shielding or (input_enabled and (Input.is_action_pressed("primary") or Input.is_action_pressed("secondary"))):
		face = Vector3(aim_point.x - global_position.x, 0, aim_point.z - global_position.z)
	if face.length() > 0.3 and visual:
		var want := atan2(-face.x, -face.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, want, minf(1.0, delta * 14.0))

	if is_on_floor() and get_floor_normal().y > 0.8 and global_position.y > -1.0:
		last_safe_floor = global_position

	if input_enabled:
		_handle_abilities()
		_handle_interact(delta)
		if Input.is_action_just_pressed("revert") and form_id != "":
			revert()
			say("Reverted.", "info")
		if Input.is_action_just_pressed("assist") and world:
			world.request_assist()
	_update_shield(delta)
	if carrying:
		carrying.global_position = global_position + Vector3(0, capsule.height + 0.8, 0)

	if world and global_position.y < world.water_level():
		world.on_fell_in_water(self)


func move_speed() -> float:
	if form_id == "":
		return 6.0
	match form_id:
		"velocis":
			return 9.0
		"fourfold":
			return 6.5
		"howler":
			return 8.5
	var fam := String(form_data().get("rig_family", "humanoid"))
	if fam == "tiny":
		return 4.5
	return 7.0


func _travel(delta: float, move: Vector3) -> Dictionary:
	var out := {}
	if not input_enabled or not attacks_ready():
		return out
	var ab := runner.ability_for("travel")
	if ab.is_empty():
		return out
	var ex := String(ab.get("executor", ""))
	var held := Input.is_action_pressed("travel")
	var pressed := Input.is_action_just_pressed("travel")
	if (held or pressed) and not GameState.ability_unlocked(ab):
		if pressed:
			say("%s unlocks at level %d." % [ab["name"], int(ab["unlock_level"])], "warn")
		return out
	if (held or pressed) and not Content.is_implemented(ab):
		if pressed:
			say("%s is not playable yet." % ab["name"], "warn")
		return out
	match ex:
		"jet_hop":
			if held and hover_used < 0.7 and charge.value > 0.0:
				hover_used += delta
				travel_active = true
				out["vy"] = maxf(velocity.y, float(ab.get("lift", 9.0)) * 0.7)
		"speed_run":
			if held and charge.value > 0.0:
				travel_active = true
				out["speed"] = float(ab.get("speed", 27.0))
		"power_leap":
			if pressed and is_on_floor() and runner.cooldown_ok("power_leap"):
				cooldowns["power_leap"] = 1.0
				var fwd := move.normalized() if move.length() > 0.1 else (Basis(Vector3.UP, yaw) * Vector3.FORWARD)
				dash_t = 0.0
				velocity += fwd * float(ab.get("forward", 10.0))
				out["vy"] = float(ab.get("up", 13.0))
		"wall_scramble":
			if held and is_on_wall():
				out["vy"] = 5.0
		"vault":
			if pressed and is_on_floor():
				var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
				velocity += fwd * 4.0
				out["vy"] = 7.0
		"mana_step":
			if pressed and runner.cooldown_ok("mana_step"):
				cooldowns["mana_step"] = 1.0
				var fwd := move.normalized() if move.length() > 0.1 else (Basis(Vector3.UP, yaw) * Vector3.FORWARD)
				dash_t = 0.3
				dash_vel = fwd * 23.0
				out["vy"] = 0.0
		"roll":
			if pressed and is_on_floor() and runner.cooldown_ok("roll"):
				cooldowns["roll"] = 0.8
				dodge_t = 0.3
				invuln_t = 0.3
				dodge_dir = move.normalized() if move.length() > 0.1 else (Basis(Vector3.UP, yaw) * Vector3.FORWARD)
		"crystal_ramp":
			if pressed and runner.cooldown_ok("crystal_ramp"):
				cooldowns["crystal_ramp"] = 1.0
				runner.spawn_ramp()
		"vent_crawl":
			if pressed:
				runner.try_vent()
	return out


func _handle_abilities() -> void:
	if not attacks_ready():
		return
	if Input.is_action_pressed("primary"):
		runner.cast("primary", false)
	var sec := runner.ability_for("secondary")
	if String(sec.get("executor", "")) != "mana_shield" and Input.is_action_just_pressed("secondary"):
		runner.cast("secondary", true)
	if Input.is_action_just_pressed("utility"):
		runner.cast("utility", true)
	if Input.is_action_just_pressed("burst"):
		runner.cast("burst", true)


func _update_shield(delta: float) -> void:
	var sec := runner.ability_for("secondary")
	var can := String(sec.get("executor", "")) == "mana_shield" and GameState.ability_unlocked(sec) and attacks_ready()
	var want := false
	if can and input_enabled:
		if Settings.shield_toggle:
			if Input.is_action_just_pressed("secondary"):
				_shield_toggled = not _shield_toggled
			want = _shield_toggled
		else:
			want = Input.is_action_pressed("secondary")
	if want and focus and focus.get_focus(ally_id) <= 0.0:
		want = false
		_shield_toggled = false
		say("Focus spent. Shield dropped.", "warn")
	shielding = want
	shield.set_active(want, chest(), aim_dir())


func _end_shield() -> void:
	shielding = false
	_shield_toggled = false
	if shield:
		shield.set_active(false, Vector3.ZERO, Vector3.FORWARD)


func _handle_interact(delta: float) -> void:
	interact_target = null
	interact_reason = ""
	var best_d := INF
	for n in get_tree().get_nodes_in_group("interactable"):
		var p := n as Prop
		if p == null or not p.is_visible_in_tree():
			continue
		var d := p.focus_point().distance_to(global_position + Vector3(0, 1, 0))
		if d < p.interact_radius + 0.6 and d < best_d:
			best_d = d
			interact_target = p
	if interact_target == null:
		hold_progress = 0.0
		return
	interact_reason = interact_target.can_interact(self)
	if interact_reason != "":
		hold_progress = 0.0
		if Input.is_action_just_pressed("interact"):
			say(interact_reason, "warn")
		return
	if interact_target.hold_s <= 0.0:
		if Input.is_action_just_pressed("interact"):
			interact_target.interact(self)
	else:
		if Input.is_action_pressed("interact"):
			hold_progress += delta / interact_target.hold_s
			if hold_progress >= 1.0:
				hold_progress = 0.0
				interact_target.interact(self)
		else:
			hold_progress = 0.0


func teleport(to: Vector3) -> void:
	global_position = to
	velocity = Vector3.ZERO
	cam_root.global_position = to + Vector3(0, 1.6, 0)
	last_safe_floor = to


func to_save() -> Dictionary:
	return {"charge": charge.to_dict(), "cooldowns": cooldowns.duplicate()}
