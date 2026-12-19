extends Node
## Entry point: title screen, world lifetime, menus and the prologue.

var ui: CanvasLayer
var world: GameWorld
var hud: Hud
var wheel: FormWheel
var catalogue: Catalogue
var team: TeamMenu
var map: MapPanel
var pause_menu: PauseMenu
var settings_menu: SettingsMenu
var title: Control
var caption: Label
var prologue: Prologue
var _shot: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.theme = UiKit.make_theme(Settings.text_scale)
	ui = CanvasLayer.new()
	add_child(ui)
	settings_menu = SettingsMenu.new()
	ui.add_child(settings_menu)
	settings_menu.closed.connect(_on_settings_closed)
	_parse_cmdline()
	if _shot.is_empty():
		show_title()
	else:
		_run_screenshot.call_deferred()


# --- Title -----------------------------------------------------------------------

func show_title() -> void:
	_clear_game()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title = Control.new()
	UiKit.full_rect(title)
	ui.add_child(title)
	ui.move_child(title, 0)
	var bg := ColorRect.new()
	bg.color = Color("#0f2a2e")
	UiKit.full_rect(bg)
	title.add_child(bg)
	var v := VBoxContainer.new()
	v.position = Vector2(90, 80)
	v.add_theme_constant_override("separation", 10)
	title.add_child(v)
	v.add_child(UiKit.label("HALVERN RIFT", 72, Color.WHITE))
	v.add_child(UiKit.label("First playable  ·  Chapter 01: The stranded bus", 22, UiKit.ACCENT))
	v.add_child(UiKit.label("An open-world rescue adventure greybox for low-end PCs", 16, UiKit.MUTED))
	var newest := SaveService.newest()
	for n in SaveService.take_notices():
		v.add_child(UiKit.label("⚠ " + n, 15, UiKit.WARN))
	v.add_child(Control.new())
	if not newest.is_empty():
		var p: Dictionary = newest["payload"]
		v.add_child(UiKit.button("Continue   ·   level %d, %d XP" % [Progression.level_from_xp(int(p.get("xp", 0))), int(p.get("xp", 0))], func() -> void: start_from_payload(p)))
	v.add_child(UiKit.button("New game", start_new))
	for slot in SaveService.MANUAL_SLOTS:
		var summary := SaveService.slot_summary(slot)
		if summary != "Empty":
			v.add_child(UiKit.button("Load slot %s   ·   %s" % [slot, summary], func() -> void: _load_slot(slot)))
	v.add_child(UiKit.button("Settings", func() -> void: settings_menu.show_menu()))
	v.add_child(UiKit.button("Quit", func() -> void: get_tree().quit()))
	var controls := UiKit.label("WASD move · Mouse look · Space jump · Shift dodge · LMB/RMB primary/secondary · E utility · hold Q travel · R burst\nF interact · C partner assist · hold Tab form wheel · T revert · Z team · M map · Esc pause", 14, UiKit.MUTED)
	controls.position = Vector2(90, 640)
	title.add_child(controls)


func start_new() -> void:
	GameState.reset()
	_start_world()
	world.restore_from_state()
	_start_prologue()


func start_from_payload(p: Dictionary) -> void:
	GameState.from_dict(p)
	_start_world()
	world.restore_from_state()
	if not GameState.has_flag("prologue_done"):
		_start_prologue()


func _load_slot(slot: String) -> void:
	var r := SaveService.read_slot(slot)
	if r.get("ok", false):
		get_tree().paused = false
		start_from_payload(r["payload"])
		for n in SaveService.take_notices():
			GameState.notify.emit(n, "warn")


# --- World and UI ----------------------------------------------------------------

func _clear_game() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	for n in [world, hud, wheel, catalogue, team, map, pause_menu, title, caption]:
		if is_instance_valid(n):
			n.queue_free()
	world = null
	title = null


func _start_world() -> void:
	_clear_game()
	world = GameWorld.new()
	add_child(world)
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	hud = Hud.new()
	hud.world = world
	ui.add_child(hud)
	ui.move_child(hud, 0)
	wheel = FormWheel.new()
	wheel.world = world
	ui.add_child(wheel)
	catalogue = Catalogue.new()
	catalogue.world = world
	ui.add_child(catalogue)
	team = TeamMenu.new()
	team.world = world
	ui.add_child(team)
	map = MapPanel.new()
	map.world = world
	ui.add_child(map)
	pause_menu = PauseMenu.new()
	pause_menu.world = world
	ui.add_child(pause_menu)
	ui.move_child(settings_menu, ui.get_child_count() - 1)
	caption = UiKit.label("", 20)
	UiKit.anchor(caption, 0.5, 1.0, Vector2(-460, -170), Vector2(920, 0))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.add_child(caption)
	world.director.hint.connect(hud.show_hint)
	wheel.open_catalogue.connect(func() -> void:
		world.player.input_enabled = false
		catalogue.show_catalogue())
	catalogue.closed.connect(_resume_play)
	team.closed.connect(_resume_play)
	map.closed.connect(_resume_play)
	pause_menu.resume.connect(func() -> void:
		pause_menu.visible = false
		get_tree().paused = false
		_resume_play())
	pause_menu.open_settings.connect(func() -> void: settings_menu.show_menu())
	pause_menu.open_catalogue.connect(func() -> void:
		pause_menu.visible = false
		catalogue.show_catalogue())
	pause_menu.quit_to_title.connect(show_title)
	pause_menu.load_slot.connect(_load_slot)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _start_prologue() -> void:
	world.player.input_enabled = false
	hud.visible = false
	prologue = Prologue.new().setup(caption)
	world.add_child(prologue)
	prologue.finished.connect(func(method: String) -> void:
		world.player.camera.current = true
		world.player.input_enabled = true
		hud.visible = true
		GameState.emit_event("prologue_done", {"method": method})
		world.autosave()
		GameState.notify.emit("Jax can transform into Cinder. Hold Tab for the form wheel; T reverts.", "hint")
		GameState.notify.emit("Cut the tram power: shoot both fuse caps (LMB as Cinder), or walk to the west breaker.", "hint"))


func _on_settings_closed() -> void:
	if world == null and title == null:
		show_title()


func _resume_play() -> void:
	if world == null:
		return
	world.player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	# Full-screen menus hide the HUD so nothing bleeds through their panels.
	if world != null and hud != null and not is_instance_valid(prologue):
		hud.visible = not _any_menu_open()


func _any_menu_open() -> bool:
	return (catalogue and catalogue.visible) or (team and team.visible) or (map and map.visible) \
		or (pause_menu and pause_menu.visible) or settings_menu.visible or is_instance_valid(prologue)


func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	if wheel.open:
		if event.is_action_released("form_wheel"):
			wheel.close_wheel(true)
			_resume_play()
		elif event.is_action_pressed("pause"):
			wheel.close_wheel(false)
			_resume_play()
		get_viewport().set_input_as_handled()
		return
	if _any_menu_open():
		if settings_menu.visible and event.is_action_pressed("pause"):
			settings_menu.hide_menu()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		world.player.input_enabled = false
		pause_menu.show_menu()
	elif event.is_action_pressed("form_wheel"):
		if world.player.is_hero() and GameState.has_flag("prologue_done"):
			world.player.input_enabled = false
			wheel.show_wheel()
		else:
			GameState.notify.emit("Only Jax can transform. Switch leader with Z.", "warn")
	elif event.is_action_pressed("team"):
		world.player.input_enabled = false
		team.show_menu()
	elif event.is_action_pressed("map"):
		world.player.input_enabled = false
		map.show_map()
	elif event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Screenshot harness (development only) ---------------------------------------
# godot --path game -- --shot=/abs/out.png --scenario=bridge

func _parse_cmdline() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot["path"] = a.substr(7)
		elif a.begins_with("--scenario="):
			_shot["scenario"] = a.substr(11)


func _run_screenshot() -> void:
	var sc := String(_shot.get("scenario", "start"))
	if sc == "title":
		show_title()
	else:
		GameState.reset()
		SaveService.dir = "user://shot_saves"
		DevScenarios.apply_flags(sc)
		_start_world()
		world.restore_from_state()
		for i in 20:
			await get_tree().physics_frame
		DevScenarios.stage(sc, self)
	for i in 50:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot["path"])
	print("saved ", _shot["path"])
	get_tree().quit()
