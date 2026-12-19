class_name Prologue
extends Node3D
## Opening: a rescue camera identifies the bus and the player tags a safe
## landing. "Skip tutorial" is offered throughout. Either route unlocks Jax and
## the first form and saves the bridge approach.

signal finished(method: String)

const SHOTS := [
	{"pos": Vector3(34, 26, 54), "look": Vector3(3, 2, 0), "t": 3.5,
		"text": "Halvern has lost power. A bus hangs over the canal, the bridge is jammed, and the nearest ambulance is on the wrong bank."},
	{"pos": Vector3(-16, 9, 34), "look": Vector3(0, 4, 11), "t": 3.5,
		"text": "The tram line is still live: two exposed fuse caps above the bridge, a manual breaker on the west street."},
	{"pos": Vector3(-22, 7, 38), "look": Vector3(-10, 0, 23), "t": 0.0,
		"text": "Tag a safe landing for the passengers.   [F] Tag landing   ·   [Space] Skip tutorial"},
]

var cam: Camera3D
var _i: int = -1
var _t: float = 0.0
var _caption: Label
var _done: bool = false


func setup(caption: Label) -> Prologue:
	_caption = caption
	return self


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.current = true
	_next()


func _next() -> void:
	_i += 1
	if _i >= SHOTS.size():
		return
	var s: Dictionary = SHOTS[_i]
	var from := cam.global_transform
	var to := Transform3D(Basis(), s["pos"]).looking_at(s["look"], Vector3.UP)
	if _i == 0:
		cam.global_transform = to
	else:
		var tw := create_tween()
		tw.tween_method(func(k: float) -> void: cam.global_transform = from.interpolate_with(to, k), 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	_caption.text = s["text"]
	_t = float(s["t"])


func _process(delta: float) -> void:
	if _done:
		return
	if _t > 0.0:
		_t -= delta
		if _t <= 0.0:
			_next()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event.is_action_pressed("jump") or event.is_action_pressed("pause"):
		_finish("skipped")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and _i == SHOTS.size() - 1:
		_finish("tagged")
		get_viewport().set_input_as_handled()


func _finish(method: String) -> void:
	_done = true
	_caption.text = ""
	finished.emit(method)
	queue_free()
