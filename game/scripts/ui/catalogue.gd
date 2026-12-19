class_name Catalogue
extends Control
## The full field guide. Pauses play. Filter by traversal, energy, rescue,
## control or size. Shows the missing level, the next move and lock reasons
## even without thumbnails. Pin up to eight favourites for the wheel.

signal closed

const FILTERS := ["all", "traversal", "energy", "rescue", "control", "size"]

var world: GameWorld
var _filter: String = "all"
var _list: VBoxContainer
var _detail: RichTextLabel
var _selected: String = "cinder"
var _actions: HBoxContainer


func _ready() -> void:
	UiKit.full_rect(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	UiKit.full_rect(bg)
	add_child(bg)
	var root := UiKit.panel()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 60
	root.offset_top = 40
	root.offset_right = -60
	root.offset_bottom = -40
	add_child(root)
	var v := VBoxContainer.new()
	root.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(UiKit.label("FIELD GUIDE  ·  75 forms", 22, UiKit.ACCENT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(UiKit.button("Close (Esc)", hide_catalogue))
	var fb := HBoxContainer.new()
	v.add_child(fb)
	for f in FILTERS:
		fb.add_child(UiKit.button(f.capitalize(), func() -> void:
			_filter = f
			_rebuild()))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_theme_font_size_override("normal_font_size", int(16 * Settings.text_scale))
	right.add_child(_detail)
	_actions = HBoxContainer.new()
	right.add_child(_actions)


func show_catalogue() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild()


func hide_catalogue() -> void:
	visible = false
	get_tree().paused = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		hide_catalogue()
		get_viewport().set_input_as_handled()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	for f in Content.forms:
		if _filter != "all" and not _filter in f.get("filters", []):
			continue
		var unlocked := GameState.form_unlocked(f["id"])
		var pin := "★ " if f["id"] in GameState.favourites else ""
		var text := "%sL%02d  %s%s" % [pin, int(f["level"]), f["name"], "" if unlocked else "   (locked)"]
		var b := UiKit.button(text, func() -> void:
			_selected = f["id"]
			_show(f["id"]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not unlocked:
			b.add_theme_color_override("font_color", UiKit.MUTED)
		_list.add_child(b)
	_show(_selected)


func _show(fid: String) -> void:
	var f := Content.form(fid)
	if f.is_empty():
		return
	var lv := GameState.level()
	var t := "[font_size=%d][color=%s]%s[/color][/font_size]   Level %d  ·  %s  ·  filters: %s\n\n" % [
		int(26 * Settings.text_scale), f["accent"], f["name"], int(f["level"]), String(f["rig_family"]).replace("_", "-"), ", ".join(f["filters"])]
	if lv < int(f["level"]):
		t += "[color=#ffb03a]⚠ Locked: reach level %d (you are level %d, %d XP to go).[/color]\n\n" % [int(f["level"]), lv, Progression.xp_for_level(int(f["level"])) - GameState.xp]
	var next_move := ""
	for slot in Content.SLOTS:
		var ab: Dictionary = f["slots"][slot]
		var state := "Ready"
		var col := "#b8f24a"
		if lv < int(ab["unlock_level"]):
			state = "Locked · L%d" % int(ab["unlock_level"])
			col = "#9ab0b4"
			if next_move == "":
				next_move = "%s at level %d" % [ab["name"], int(ab["unlock_level"])]
		elif not Content.is_implemented(ab):
			state = "✕ not yet playable"
			col = "#9ab0b4"
		var cost := (" · %d charge" % int(ab["cost"])) if int(ab["cost"]) > 0 else ""
		t += "[b]%s[/b]  %s   [color=%s]%s[/color]  [color=#9ab0b4](%.1f s%s)[/color]\n" % [slot.to_upper(), ab["name"], col, state, float(ab.get("cooldown_s", 0.0)), cost]
	if next_move != "":
		t += "\nNext move: %s\n" % next_move
	t += "\n[b]Passive[/b]  %s\n[b]Visual cue[/b]  %s\n[b]Acceptance test[/b]  %s\n" % [f["passive"], f["visual_cue"], f["acceptance_test"]]
	_detail.text = t
	for c in _actions.get_children():
		c.queue_free()
	var pinned: bool = fid in GameState.favourites
	_actions.add_child(UiKit.button("Unpin from wheel" if pinned else "Pin to wheel", func() -> void:
		GameState.toggle_favourite(fid)
		_rebuild()))
	var why := world.player.check_transform(fid) if world else "No world"
	var tb := UiKit.button("Transform now" if why == "" else "Transform: %s" % why, func() -> void:
		hide_catalogue()
		world.player.request_transform(fid))
	tb.disabled = why != ""
	_actions.add_child(tb)
