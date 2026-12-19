class_name PauseMenu
extends Control
## Esc menu: resume, save to a slot, load, field guide, settings, quit to title.

signal resume
signal open_settings
signal open_catalogue
signal quit_to_title
signal load_slot(slot: String)

var world: GameWorld
var _box: VBoxContainer
var _status: Label


func _ready() -> void:
	UiKit.full_rect(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	UiKit.full_rect(bg)
	add_child(bg)
	var p := UiKit.panel()
	UiKit.anchor(p, 0.5, 0.5, Vector2(-280, -300), Vector2(560, 0))
	add_child(p)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	p.add_child(_box)


func show_menu() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rebuild("")


func _rebuild(status: String) -> void:
	for c in _box.get_children():
		c.queue_free()
	_box.add_child(UiKit.label("PAUSED", 26, UiKit.ACCENT))
	_box.add_child(UiKit.button("Resume", func() -> void: resume.emit()))
	_box.add_child(UiKit.label("Save to a manual slot", 15, UiKit.MUTED))
	for slot in SaveService.MANUAL_SLOTS:
		_box.add_child(UiKit.button("Save slot %s   ·   %s" % [slot, SaveService.slot_summary(slot)], func() -> void:
			var ok := world.save_manual(slot)
			_rebuild("Saved to slot %s." % slot if ok else "⚠ Save failed.")))
	_box.add_child(UiKit.label("Load", 15, UiKit.MUTED))
	for slot in SaveService.all_slots():
		var summary := SaveService.slot_summary(slot)
		var b := UiKit.button("Load %s   ·   %s" % [slot.replace("_", " "), summary], func() -> void: load_slot.emit(slot))
		b.disabled = summary == "Empty" or summary.begins_with("Newer")
		_box.add_child(b)
	_box.add_child(UiKit.button("Field guide (all 75 forms)", func() -> void: open_catalogue.emit()))
	_box.add_child(UiKit.button("Settings", func() -> void: open_settings.emit()))
	_box.add_child(UiKit.button("Quit to title", func() -> void: quit_to_title.emit()))
	_status = UiKit.label(status, 15, UiKit.ACCENT)
	_box.add_child(_status)
