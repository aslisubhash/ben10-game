class_name MapPanel
extends Control
## City network (6 districts, 12 x 12 cells of 128 m) and the playable block.
## Discovered stops allow fast travel when no combat is active.

signal closed

const DISTRICTS := [["A", "Old Town"], ["B", "Civic Core"], ["C", "Observatory"],
	["D", "Greenbelt"], ["E", "Port"], ["F", "Foundry"]]

var world: GameWorld
var _status: Label
var _stops: VBoxContainer


func _ready() -> void:
	UiKit.full_rect(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.1, 0.12, 0.92)
	UiKit.full_rect(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.show_behind_parent = true  # The map itself is drawn in _draw, above this backdrop.
	add_child(bg)
	var side := VBoxContainer.new()
	UiKit.anchor(side, 1.0, 0.0, Vector2(-330, 30), Vector2(300, 0))
	add_child(side)
	side.add_child(UiKit.label("MAP", 24, UiKit.ACCENT))
	side.add_child(UiKit.label("Fast travel (discovered stops):", 15))
	_stops = VBoxContainer.new()
	side.add_child(_stops)
	_status = UiKit.label("", 14, UiKit.WARN)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(300, 0)
	side.add_child(_status)
	side.add_child(UiKit.button("Close (M / Esc)", hide_map))


func show_map() -> void:
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_status.text = ""
	for c in _stops.get_children():
		c.queue_free()
	for id in GameWorld.STOPS.keys():
		var found: bool = id in GameState.discovered_stops
		var b := UiKit.button(GameWorld.STOPS[id]["name"] if found else "??? (undiscovered)", func() -> void:
			get_tree().paused = false
			var r := world.fast_travel(id)
			if r != "":
				get_tree().paused = true
				_status.text = "⚠ " + r
			else:
				hide_map())
		b.disabled = not found
		_stops.add_child(b)
	queue_redraw()


func hide_map() -> void:
	visible = false
	get_tree().paused = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("map")):
		hide_map()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if not visible:
		return
	var font := get_theme_default_font()
	# City network: 3 x 2 districts, each 4 x 6 cells.
	var origin := Vector2(40, 60)
	var cell := 22.0
	draw_string(font, origin + Vector2(0, -16), "CITY NETWORK  ·  12 x 12 cells", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.ACCENT)
	for i in 6:
		var col := i % 3
		var row := i / 3
		var r := Rect2(origin + Vector2(col * 4 * cell, row * 6 * cell), Vector2(4 * cell - 4, 6 * cell - 4))
		draw_rect(r, Color(0.15, 0.3, 0.32) if i != 1 else Color(0.2, 0.42, 0.3))
		for gx in range(1, 4):
			draw_line(r.position + Vector2(gx * cell, 0), r.position + Vector2(gx * cell, r.size.y), Color(1, 1, 1, 0.07))
		for gy in range(1, 6):
			draw_line(r.position + Vector2(0, gy * cell), r.position + Vector2(r.size.x, gy * cell), Color(1, 1, 1, 0.07))
		draw_string(font, r.position + Vector2(6, 16), "%s  %s" % DISTRICTS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var nodes := []
	for i in 6:
		var col := i % 3
		var row := i / 3
		nodes.append(origin + Vector2(col * 4 * cell + 2 * cell, row * 6 * cell + (4.5 * cell if row == 0 else 1.5 * cell)))
	for pair in [[0, 1], [1, 2], [3, 4], [4, 5], [0, 3], [1, 4], [2, 5]]:
		draw_line(nodes[pair[0]], nodes[pair[1]], UiKit.ACCENT, 3.0)
	for n in nodes:
		draw_circle(n, 6, UiKit.ACCENT)
	# The playable block sits on the canal seam inside Civic Core.
	var block := Rect2(origin + Vector2(4 * cell + 1 * cell, 2 * cell), Vector2(2 * cell, 2 * cell))
	draw_rect(block, Color(1, 0.85, 0.2), false, 2.0)
	draw_string(font, block.position + Vector2(0, block.size.y + 16), "You are here", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.85, 0.2))

	# Block detail: 256 m top-down, north up.
	var bo := Vector2(360, 60)
	var sc := 2.0
	var bsize := Vector2(256, 256) * sc
	draw_string(font, bo + Vector2(0, -16), "CANAL BLOCK  ·  256 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.ACCENT)
	draw_rect(Rect2(bo, bsize), Color(0.42, 0.42, 0.38))
	var to_map := func(p: Vector3) -> Vector2: return bo + Vector2(p.x + 128.0, p.z + 128.0) * sc
	draw_rect(Rect2(to_map.call(Vector3(-128, 0, -12)), Vector2(256, 24) * sc), Color("#2f7fa8"))
	draw_rect(Rect2(to_map.call(Vector3(-6, 0, -128)), Vector2(12, 256) * sc), Color("#4a4d52"))
	draw_rect(Rect2(to_map.call(Vector3(-128, 0, 26)), Vector2(256, 8) * sc), Color("#4a4d52"))
	draw_line(to_map.call(Vector3(0, 0, 0)), to_map.call(Vector3(0, 0, 0.1)), Color.WHITE)
	var pins := {
		"bus": [Vector3(3, 0, 0), Color("#d83a2f"), "Bus"],
		"breaker": [Vector3(-58, 0, 29), Color("#ff6a3a"), "Breaker"],
		"landing": [Vector3(-10, 0, 23), Color("#6aff8a"), "Landing"],
		"sentry": [Vector3(28, 0, -120), Color("#c8342f"), "Sentry"],
		"kiosk": [Vector3(-30, 0, -40), Color("#ffd23a"), "Kiosk"],
	}
	for k in pins.keys():
		var pos: Vector2 = to_map.call(pins[k][0])
		draw_circle(pos, 5, pins[k][1])
		draw_string(font, pos + Vector2(8, 4), pins[k][2], HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	for id in GameState.discovered_stops:
		var pos: Vector2 = to_map.call(GameWorld.STOPS[id]["pos"])
		draw_rect(Rect2(pos - Vector2(5, 5), Vector2(10, 10)), Color("#3a8ae8"))
	if world and world.player:
		var pp: Vector2 = to_map.call(world.player.global_position)
		var dir := Vector2(sin(-world.player.yaw), -cos(world.player.yaw))
		draw_colored_polygon(PackedVector2Array([pp + dir * 10, pp + dir.orthogonal() * 5, pp - dir.orthogonal() * 5]), UiKit.ACCENT)
		var tname := world.director.objective_marker()
		var tp: Variant = world.marker_position(tname) if tname != "" else null
		if tp != null:
			draw_arc(to_map.call(tp), 9, 0, TAU, 16, Color("#7ad0ff"), 2.0)
