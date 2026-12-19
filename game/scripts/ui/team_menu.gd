class_name TeamMenu
extends Control
## Choose any unlocked leader and one different partner at a safe position.
## Locked members stay listed with the level that unlocks them.

signal closed

var world: GameWorld
var _leader: String = "jax"
var _partner: String = ""
var _box: VBoxContainer
var _status: Label


func _ready() -> void:
	UiKit.full_rect(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.5)
	UiKit.full_rect(bg)
	add_child(bg)
	var p := UiKit.panel()
	UiKit.anchor(p, 0.5, 0.5, Vector2(-430, -270), Vector2(860, 540))
	add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UiKit.label("TEAM  ·  one leader, one visible partner", 22, UiKit.ACCENT))
	_box = VBoxContainer.new()
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_box)
	_status = UiKit.label("", 15, UiKit.WARN)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	var row := HBoxContainer.new()
	v.add_child(row)
	row.add_child(UiKit.button("Apply", _apply))
	row.add_child(UiKit.button("Close (Esc)", hide_menu))


func show_menu() -> void:
	_leader = GameState.leader
	_partner = GameState.partner
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var blocked := world.team_change_blocked()
	_status.text = ("⚠ " + blocked) if blocked != "" else ""
	_rebuild()


func hide_menu() -> void:
	visible = false
	get_tree().paused = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("team")):
		hide_menu()
		get_viewport().set_input_as_handled()


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	for a in Content.allies:
		var id: String = a["id"]
		var unlocked := GameState.ally_unlocked(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(470, 0)
		var title := "%s   %s" % [a["name"], "" if unlocked else "Locked · Level %d" % int(a["unlock_level"])]
		info.add_child(UiKit.label(title, 18, Color(a["accent"]) if unlocked else UiKit.MUTED))
		var moves: Array = []
		for m in a["moves"]:
			var lock := "" if GameState.level() >= int(m["unlock_level"]) else " (L%d)" % int(m["unlock_level"])
			moves.append(m["name"] + lock)
		var ml := UiKit.label(", ".join(moves) + "  ·  Assist: " + String(a["assist"]["name"]), 13, UiKit.MUTED)
		ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ml.custom_minimum_size = Vector2(470, 0)
		info.add_child(ml)
		row.add_child(info)
		var lb := UiKit.button("Leader ✓" if _leader == id else "Leader", func() -> void:
			if _partner == id:
				_partner = _leader
			_leader = id
			_rebuild())
		lb.disabled = not unlocked
		row.add_child(lb)
		var pb := UiKit.button("Partner ✓" if _partner == id else "Partner", func() -> void:
			_partner = "" if _partner == id else id
			_rebuild())
		pb.disabled = not unlocked or id == _leader
		row.add_child(pb)
		_box.add_child(row)


func _apply() -> void:
	var r := world.set_team(_leader, _partner)
	if r != "":
		_status.text = "⚠ " + r
	else:
		hide_menu()
