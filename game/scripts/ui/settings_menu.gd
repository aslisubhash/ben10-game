class_name SettingsMenu
extends Control
## Comfort and quality: preset, text size (100-150%), separate aim speeds,
## subtitles, reduced flashes, camera shake, toggle alternatives and full
## keyboard/mouse rebinding.

signal closed

var _box: VBoxContainer
var _waiting_action: String = ""
var _wait_label: Label


func _ready() -> void:
	UiKit.full_rect(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	UiKit.full_rect(bg)
	add_child(bg)
	var p := UiKit.panel()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 140
	p.offset_right = -140
	p.offset_top = 40
	p.offset_bottom = -40
	add_child(p)
	var scroll := ScrollContainer.new()
	p.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_box)


func show_menu() -> void:
	visible = true
	_rebuild()


func hide_menu() -> void:
	visible = false
	_waiting_action = ""
	closed.emit()


func _row(text: String, control: Control) -> void:
	var r := HBoxContainer.new()
	var l := UiKit.label(text, 16)
	l.custom_minimum_size = Vector2(320, 0)
	r.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(control)
	_box.add_child(r)


func _check(key: String) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = bool(Settings.get(key))
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	return c


func _slider(key: String, lo: float, hi: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.get(key))
	s.custom_minimum_size = Vector2(260, 24)
	s.value_changed.connect(func(v: float) -> void: Settings.set_value(key, v))
	return s


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_child(UiKit.label("SETTINGS", 24, UiKit.ACCENT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(UiKit.button("Back", hide_menu))
	_box.add_child(head)
	var q := OptionButton.new()
	var names := ["fallback", "low", "balanced"]
	for n in names:
		q.add_item(n.capitalize())
	q.selected = names.find(Settings.quality)
	q.item_selected.connect(func(i: int) -> void: Settings.set_value("quality", names[i]))
	_row("Quality preset", q)
	var ts := _slider("text_scale", 1.0, 1.5, 0.05)
	ts.value_changed.connect(func(_v: float) -> void:
		get_tree().root.theme = UiKit.make_theme(Settings.text_scale))
	_row("Text size (100-150%)", ts)
	_row("Mouse aim speed", _slider("mouse_sensitivity", 0.05, 1.0, 0.01))
	_row("Controller aim speed", _slider("pad_sensitivity", 0.5, 6.0, 0.1))
	_row("Invert vertical look", _check("invert_y"))
	_row("Subtitles and notices", _check("subtitles"))
	_row("Reduced flashes", _check("reduced_flash"))
	_row("Camera shake", _check("camera_shake"))
	_row("Form wheel pauses (instead of slow-motion)", _check("wheel_pauses"))
	_row("Shield: toggle instead of hold", _check("shield_toggle"))
	_box.add_child(UiKit.label("KEYBOARD AND MOUSE  ·  click a binding, then press a key or mouse button", 16, UiKit.ACCENT))
	_wait_label = UiKit.label("", 15, UiKit.WARN)
	_box.add_child(_wait_label)
	for action in Settings.REBINDABLE:
		var b := UiKit.button(Settings.binding_label(action), func() -> void:
			_waiting_action = action
			_wait_label.text = "Press a key or mouse button for '%s' (Esc cancels)" % Settings.LABELS[action])
		_row(Settings.LABELS[action], b)
	_box.add_child(UiKit.button("Reset bindings to defaults", func() -> void:
		Settings.reset_bindings()
		_rebuild()))
	_box.add_child(UiKit.label("Controller: fixed layout from the design guide (left stick move, right stick look, RT/LT primary/secondary, X utility, LB travel, Y burst, RB form wheel).", 13, UiKit.MUTED))


func _input(event: InputEvent) -> void:
	if not visible or _waiting_action == "":
		return
	if event is InputEventKey and event.pressed:
		if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			_waiting_action = ""
			_wait_label.text = ""
		else:
			Settings.rebind(_waiting_action, event)
			_waiting_action = ""
			_rebuild()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		Settings.rebind(_waiting_action, event)
		_waiting_action = ""
		get_viewport().set_input_as_handled()
		_rebuild.call_deferred()
