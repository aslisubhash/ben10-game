class_name Hud
extends Control
## HP and portrait top-left, objective and distance top-right, charge below the
## reticle (guide page 07). Every warning pairs a colour with an icon and text.

var world: GameWorld
var _portrait: Panel
var _portrait_letter: Label
var _name: Label
var _hp: ProgressBar
var _hp_text: Label
var _level: Label
var _xp: ProgressBar
var _partner: Label
var _partner_focus: ProgressBar
var _objective: Label
var _distance: Label
var _charge: ProgressBar
var _charge_text: Label
var _reticle: Label
var _slots: Array = []
var _prompt: Label
var _hold: ProgressBar
var _log: VBoxContainer
var _race: Label
var _banner: Label
var _banner_t: float = 0.0
var _marker: Label
var _scan_labels: Array[Label] = []
var _tr: Control
var _cbox: Control
var _bottom: Control
var _pbox: Control
var _hint_target: String = ""
var _hint_t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.full_rect(self)
	# Top-left: portrait, name, HP, level.
	var tl := UiKit.panel()
	tl.position = Vector2(16, 16)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	tl.add_child(row)
	_portrait = Panel.new()
	_portrait.custom_minimum_size = Vector2(56, 56)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_portrait)
	_portrait_letter = UiKit.label("J", 30)
	_portrait_letter.position = Vector2(17, 6)
	_portrait.add_child(_portrait_letter)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(240, 0)
	row.add_child(col)
	_name = UiKit.label("Jax", 19, UiKit.ACCENT)
	col.add_child(_name)
	_hp = UiKit.bar(Color("#5ad06a"), 14)
	col.add_child(_hp)
	_hp_text = UiKit.label("HP 100", 13, UiKit.MUTED)
	col.add_child(_hp_text)
	_level = UiKit.label("Level 1", 14)
	col.add_child(_level)
	_xp = UiKit.bar(Color("#ffe04a"), 6)
	col.add_child(_xp)
	_partner = UiKit.label("", 13, UiKit.MUTED)
	col.add_child(_partner)
	_partner_focus = UiKit.bar(Color("#b06aff"), 6)
	col.add_child(_partner_focus)

	# Top-right: objective and distance.
	var tr := UiKit.panel()
	_tr = tr
	tr.custom_minimum_size = Vector2(380, 0)
	add_child(tr)
	var tcol := VBoxContainer.new()
	tr.add_child(tcol)
	tcol.add_child(UiKit.label("OBJECTIVE", 12, UiKit.ACCENT))
	_objective = UiKit.label("", 16)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size = Vector2(360, 0)
	tcol.add_child(_objective)
	_distance = UiKit.label("", 15, Color("#7ad0ff"))
	tcol.add_child(_distance)

	# Centre: reticle and charge below it.
	_reticle = UiKit.label("+", 26)
	add_child(_reticle)
	var cbox := VBoxContainer.new()
	_cbox = cbox
	cbox.custom_minimum_size = Vector2(160, 0)
	add_child(cbox)
	_charge = UiKit.bar(UiKit.ACCENT, 8)
	cbox.add_child(_charge)
	_charge_text = UiKit.label("", 13)
	_charge_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cbox.add_child(_charge_text)

	# Bottom: ability slots and the interact prompt.
	var bottom := HBoxContainer.new()
	_bottom = bottom
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)
	for slot in [["primary", "LMB"], ["secondary", "RMB"], ["utility", "E"], ["travel", "Q"], ["burst", "R"]]:
		var p := UiKit.panel()
		p.custom_minimum_size = Vector2(148, 70)
		var v := VBoxContainer.new()
		p.add_child(v)
		var k := UiKit.label("", 12, UiKit.ACCENT)
		var n := UiKit.label("", 14)
		n.clip_text = true
		var s := UiKit.label("", 12, UiKit.MUTED)
		v.add_child(k)
		v.add_child(n)
		v.add_child(s)
		bottom.add_child(p)
		_slots.append({"slot": slot[0], "action": slot[0], "key": k, "name": n, "state": s})
	var pbox := VBoxContainer.new()
	_pbox = pbox
	pbox.custom_minimum_size = Vector2(400, 0)
	add_child(pbox)
	_prompt = UiKit.label("", 17)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pbox.add_child(_prompt)
	_hold = UiKit.bar(UiKit.ACCENT, 6)
	pbox.add_child(_hold)

	# Left: message log (subtitles and notices).
	_log = VBoxContainer.new()
	_log.position = Vector2(18, 250)
	_log.custom_minimum_size = Vector2(470, 0)
	add_child(_log)

	_race = UiKit.label("", 34, Color("#3ee0f0"))
	add_child(_race)
	_banner = UiKit.label("", 30, Color("#ffe04a"))
	_banner.custom_minimum_size = Vector2(600, 0)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_banner)
	_marker = UiKit.label("◆", 22, Color("#7ad0ff"))
	add_child(_marker)

	GameState.notify.connect(push_message)
	GameState.leveled_up.connect(_on_level)


func push_message(text: String, kind: String) -> void:
	if not Settings.subtitles and kind == "info":
		return
	var l := UiKit.label("%s  %s" % [UiKit.kind_icon(kind), text], 16, UiKit.kind_color(kind))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	_log.add_child(l)
	while _log.get_child_count() > 5:
		var old := _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)


func _on_level(level: int, unlocks: Array) -> void:
	var text := "LEVEL %d" % level
	if unlocks.size() > 0:
		text += "\n" + ", ".join(unlocks.slice(0, 3))
	_banner.text = text
	_banner_t = 4.0
	push_message("Level %d reached." % level, "level")
	for u in unlocks:
		push_message(String(u), "reward")


func show_hint(text: String, target: String) -> void:
	push_message(text, "hint")
	_hint_target = target
	_hint_t = 20.0


func _layout() -> void:
	var sz := get_viewport_rect().size
	_tr.position = Vector2(sz.x - _tr.size.x - 16, 16)
	_reticle.position = sz * 0.5 - _reticle.size * 0.5
	_cbox.position = Vector2(sz.x * 0.5 - _cbox.size.x * 0.5, sz.y * 0.5 + 24)
	_bottom.position = Vector2(sz.x * 0.5 - _bottom.size.x * 0.5, sz.y - _bottom.size.y - 14)
	_pbox.position = Vector2(sz.x * 0.5 - _pbox.size.x * 0.5, _bottom.position.y - _pbox.size.y - 8)
	_race.position = Vector2(sz.x * 0.5 - _race.size.x * 0.5, 18)
	_banner.position = Vector2(sz.x * 0.5 - _banner.size.x * 0.5, 120)


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	_layout()
	var p := world.player
	var data := p.body_data()
	var accent := Color(data.get("accent", "#b8f24a"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(data.get("color", "#3a7a3a"))
	sb.set_corner_radius_all(28)
	sb.border_color = accent
	sb.set_border_width_all(3)
	_portrait.add_theme_stylebox_override("panel", sb)
	var leader := Content.ally(p.ally_id)
	var nm := String(leader.get("name", "?"))
	if p.form_id != "":
		nm = "%s  (%s)" % [data.get("name", ""), nm]
	_name.text = nm
	_portrait_letter.text = String(data.get("name", leader.get("name", "?"))).substr(0, 1)
	_hp.value = GameState.hp
	_hp_text.text = "HP %d / 100%s" % [int(GameState.hp), "   ⚠ LOW" if GameState.hp < 30 else ""]
	_hp_text.add_theme_color_override("font_color", UiKit.DANGER if GameState.hp < 30 else UiKit.MUTED)
	var lv := GameState.level()
	_level.text = "Level %d   ·   %d XP" % [lv, GameState.xp]
	_xp.value = GameState.xp % 100 if lv < Progression.MAX_LEVEL else 100
	if world.partner.ally_id != "":
		_partner.text = "Partner: %s  ·  focus  [C] %s" % [Content.ally(world.partner.ally_id)["name"], Content.ally(world.partner.ally_id)["assist"]["name"]]
		_partner_focus.value = world.focus.get_focus(world.partner.ally_id)
		_partner_focus.visible = true
	else:
		_partner.text = "No partner  ·  [Z] team" if GameState.unlocked_allies().size() > 1 else ""
		_partner_focus.visible = false

	# Objective and distance.
	_objective.text = world.director.objective_text()
	var target_name := world.director.objective_marker()
	if _hint_t > 0.0:
		_hint_t -= delta
		target_name = _hint_target
	var tp: Variant = world.marker_position(target_name) if target_name != "" else null
	if tp != null:
		var d := p.global_position.distance_to(tp)
		_distance.text = "➜ %d m" % int(d)
		var cam := p.camera
		if not cam.is_position_behind(tp):
			_marker.visible = true
			_marker.position = cam.unproject_position(tp) - Vector2(8, 14)
			_marker.text = "◆ %dm" % int(d)
		else:
			_marker.visible = false
	else:
		_distance.text = ""
		_marker.visible = false

	# Charge.
	var c := p.charge
	_charge.value = c.value
	_charge.visible = p.is_hero()
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiKit.DANGER if c.value <= ChargeMeter.WARN_AT else UiKit.ACCENT
	fill.set_corner_radius_all(4)
	_charge.add_theme_stylebox_override("fill", fill)
	if not p.is_hero():
		_charge_text.text = ""
	elif c.lockout_s > 0.0:
		_charge_text.text = "⚠ Locked %.0f s" % ceil(c.lockout_s)
	elif c.value <= ChargeMeter.WARN_AT and p.form_id != "":
		_charge_text.text = "⚠ Charge %d" % int(c.value)
	else:
		_charge_text.text = "Charge %d  ·  [Tab] forms" % int(c.value)
	_reticle.modulate = accent

	# Slots.
	for s in _slots:
		var ab: Dictionary = p.runner.ability_for(s["slot"])
		s["key"].text = "%s  %s" % [Settings.binding_label(s["action"]), String(s["slot"]).to_upper()]
		if ab.is_empty():
			s["name"].text = "—"
			s["state"].text = ""
			continue
		s["name"].text = ab["name"]
		var state := "Ready"
		var col := UiKit.ACCENT
		if not GameState.ability_unlocked(ab):
			state = "Locked · Level %d" % int(ab["unlock_level"])
			col = UiKit.MUTED
		elif not Content.is_implemented(ab):
			state = "✕ Not yet playable"
			col = UiKit.MUTED
		else:
			var cd := float(p.cooldowns.get(p.runner.cooldown_key(ab), 0.0))
			if cd > 0.05:
				state = "Cooldown %.1f s" % cd
				col = UiKit.WARN
			elif p.runner.cost_of(ab) > 0.0:
				state = "Ready · %d charge" % int(p.runner.cost_of(ab))
		s["state"].text = state
		s["state"].add_theme_color_override("font_color", col)

	# Interact prompt.
	if p.interact_target:
		var t := p.interact_target
		if p.interact_reason == "":
			_prompt.text = "[%s] %s%s" % [Settings.binding_label("interact"), t.prompt, "  (hold)" if t.hold_s > 0.0 else ""]
			_prompt.add_theme_color_override("font_color", Color.WHITE)
		else:
			_prompt.text = "%s  —  %s" % [t.prompt, p.interact_reason]
			_prompt.add_theme_color_override("font_color", UiKit.MUTED)
		_hold.visible = t.hold_s > 0.0 and p.hold_progress > 0.0
		_hold.value = p.hold_progress * 100.0
	else:
		_prompt.text = ""
		_hold.visible = false

	# Race timer.
	if world.race.running:
		_race.text = ("Time %.1f s" % world.race.time_left) if world.race.timed else "Checkpoint %d/3" % world.race.next_gate
	else:
		_race.text = ""
	if _banner_t > 0.0:
		_banner_t -= delta
		_banner.modulate.a = clampf(_banner_t, 0.0, 1.0)
	else:
		_banner.text = ""
	_update_scan(p)


func _update_scan(p: Player) -> void:
	var targets: Array = []
	if p.scan_t > 0.0:
		for n in get_tree().get_nodes_in_group("interactable") + get_tree().get_nodes_in_group("hittable"):
			var node := n as Node3D
			if node and node.is_visible_in_tree() and node is Prop and node.global_position.distance_to(p.global_position) < 30.0:
				if not targets.has(node):
					targets.append(node)
	while _scan_labels.size() < targets.size():
		var l := UiKit.label("", 13, Color("#ffe04a"))
		add_child(l)
		_scan_labels.append(l)
	for i in _scan_labels.size():
		var l := _scan_labels[i]
		if i < targets.size():
			var t: Prop = targets[i]
			var fp := t.focus_point()
			if p.camera.is_position_behind(fp):
				l.visible = false
				continue
			l.visible = true
			l.position = p.camera.unproject_position(fp)
			l.text = "◇ " + (t.prompt if t.prompt != "" else t.object_id.replace("_", " "))
		else:
			l.visible = false
