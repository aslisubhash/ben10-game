class_name FormWheel
extends Control
## Hold the wheel to slow solo play to 15% (or pause, in toggle mode). Eight
## pinned forms; select by mouse direction or right stick; release in the centre
## to cancel. Secondary opens the full catalogue.

signal open_catalogue

const RADIUS := 190.0
const DEADZONE := 55.0

var world: GameWorld
var cursor: Vector2 = Vector2.ZERO
var selected: int = -1
var _items: Array = []
var _center: Label
var _detail: Label
var open: bool = false


func _ready() -> void:
	UiKit.full_rect(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_center = UiKit.label("", 18)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.custom_minimum_size = Vector2(260, 0)
	add_child(_center)
	_detail = UiKit.label("", 15, UiKit.MUTED)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.custom_minimum_size = Vector2(420, 0)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_detail)


func show_wheel() -> void:
	open = true
	visible = true
	cursor = Vector2.ZERO
	selected = -1
	_build()
	queue_redraw()
	if Settings.wheel_pauses:
		get_tree().paused = true
	else:
		Engine.time_scale = 0.15


func close_wheel(apply: bool) -> void:
	if not open:
		return
	open = false
	visible = false
	Engine.time_scale = 1.0
	if Settings.wheel_pauses:
		get_tree().paused = false
	if apply and selected >= 0 and selected < _items.size():
		var fid: String = _items[selected]["id"]
		world.player.request_transform(fid)


func _build() -> void:
	for it in _items:
		it["node"].queue_free()
	_items.clear()
	var favs: Array = GameState.favourites.slice(0, 8)
	for i in favs.size():
		var f := Content.form(favs[i])
		if f.is_empty():
			continue
		var p := UiKit.panel()
		p.custom_minimum_size = Vector2(150, 62)
		var v := VBoxContainer.new()
		p.add_child(v)
		var unlocked := GameState.form_unlocked(f["id"])
		var n := UiKit.label(f["name"], 16, Color(f["accent"]) if unlocked else UiKit.MUTED)
		v.add_child(n)
		v.add_child(UiKit.label(("L%02d  %s" % [int(f["level"]), f["slots"]["primary"]["name"]]) if unlocked else "Locked · Level %d" % int(f["level"]), 12, UiKit.MUTED))
		add_child(p)
		_items.append({"id": f["id"], "node": p, "unlocked": unlocked})


func _input(event: InputEvent) -> void:
	if not open:
		return
	if event is InputEventMouseMotion:
		cursor += (event as InputEventMouseMotion).relative
		cursor = cursor.limit_length(RADIUS)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("secondary"):
		close_wheel(false)
		open_catalogue.emit()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not open:
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick.length() > 0.4:
		cursor = stick.normalized() * RADIUS
	position = Vector2.ZERO
	size = get_viewport_rect().size
	var c := size * 0.5
	var n := _items.size()
	selected = -1
	if cursor.length() > DEADZONE and n > 0:
		var ang := fposmod(cursor.angle() + PI * 0.5, TAU)
		selected = int(round(ang / (TAU / n))) % n
	for i in n:
		var a := -PI * 0.5 + i * TAU / n
		var node: Control = _items[i]["node"]
		node.position = c + Vector2(cos(a), sin(a)) * RADIUS - node.size * 0.5
		node.modulate = Color(1, 1, 1, 1) if i == selected else Color(1, 1, 1, 0.7)
		node.scale = Vector2.ONE * (1.12 if i == selected else 1.0)
	_center.position = c - Vector2(130, 30)
	_detail.position = c + Vector2(-210, RADIUS + 50)
	if selected >= 0:
		var f := Content.form(_items[selected]["id"])
		_center.text = f["name"]
		var why := world.player.check_transform(f["id"])
		_detail.text = "Release to transform  ·  %s" % ("ready" if why == "" else why)
	else:
		_center.text = "Cancel"
		_detail.text = "Move the mouse or right stick to choose. Release in the centre to cancel. Right-click for the full catalogue."
	queue_redraw()


func _draw() -> void:
	var c := get_viewport_rect().size * 0.5
	draw_circle(c, RADIUS + 70.0, Color(0.05, 0.08, 0.1, 0.55))
	draw_arc(c, DEADZONE, 0, TAU, 32, UiKit.ACCENT, 2.0)
	draw_arc(c, RADIUS, 0, TAU, 64, Color(0.72, 0.95, 0.29, 0.3), 2.0)
