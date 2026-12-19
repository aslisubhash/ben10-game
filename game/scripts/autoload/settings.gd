extends Node
## Input map, rebinding, comfort options and quality presets (guide pages 07, 33).

signal changed

const PATH := "user://settings.cfg"

## action -> [default keyboard/mouse binding, controller binding]
## Bindings: "key:<keycode>", "mouse:<button>", "joy:<button>", "axis:<axis>:<sign>"
const ACTIONS := {
	"move_forward": ["key:%d" % KEY_W, "axis:1:-1"],
	"move_back": ["key:%d" % KEY_S, "axis:1:1"],
	"move_left": ["key:%d" % KEY_A, "axis:0:-1"],
	"move_right": ["key:%d" % KEY_D, "axis:0:1"],
	"look_left": ["", "axis:2:-1"],
	"look_right": ["", "axis:2:1"],
	"look_up": ["", "axis:3:-1"],
	"look_down": ["", "axis:3:1"],
	"jump": ["key:%d" % KEY_SPACE, "joy:%d" % JOY_BUTTON_A],
	"descend": ["key:%d" % KEY_CTRL, "joy:%d" % JOY_BUTTON_B],
	"dodge": ["key:%d" % KEY_SHIFT, "joy:%d" % JOY_BUTTON_B],
	"primary": ["mouse:%d" % MOUSE_BUTTON_LEFT, "axis:5:1"],
	"secondary": ["mouse:%d" % MOUSE_BUTTON_RIGHT, "axis:4:1"],
	"utility": ["key:%d" % KEY_E, "joy:%d" % JOY_BUTTON_X],
	"travel": ["key:%d" % KEY_Q, "joy:%d" % JOY_BUTTON_LEFT_SHOULDER],
	"burst": ["key:%d" % KEY_R, "joy:%d" % JOY_BUTTON_Y],
	"interact": ["key:%d" % KEY_F, "joy:%d" % JOY_BUTTON_DPAD_UP],
	"assist": ["key:%d" % KEY_C, "joy:%d" % JOY_BUTTON_DPAD_LEFT],
	"form_wheel": ["key:%d" % KEY_TAB, "joy:%d" % JOY_BUTTON_RIGHT_SHOULDER],
	"revert": ["key:%d" % KEY_T, "joy:%d" % JOY_BUTTON_DPAD_DOWN],
	"team": ["key:%d" % KEY_Z, "joy:%d" % JOY_BUTTON_DPAD_RIGHT],
	"map": ["key:%d" % KEY_M, "joy:%d" % JOY_BUTTON_BACK],
	"pause": ["key:%d" % KEY_ESCAPE, "joy:%d" % JOY_BUTTON_START],
}

const REBINDABLE := ["move_forward", "move_back", "move_left", "move_right", "jump", "descend",
	"dodge", "primary", "secondary", "utility", "travel", "burst", "interact", "assist",
	"form_wheel", "revert", "team", "map"]

const LABELS := {
	"move_forward": "Move forward", "move_back": "Move back", "move_left": "Move left",
	"move_right": "Move right", "jump": "Jump / rise", "descend": "Descend", "dodge": "Dodge",
	"primary": "Primary", "secondary": "Secondary", "utility": "Utility", "travel": "Travel (hold)",
	"burst": "Burst", "interact": "Interact", "assist": "Partner assist", "form_wheel": "Form wheel (hold)",
	"revert": "Revert", "team": "Team", "map": "Map", "pause": "Pause",
}

## Quality presets from the low-end PC table (page 33).
const PRESETS := {
	"fallback": {"scale": 0.75, "fps": 30, "shadows": false, "walkers": 2, "effects": 32, "draw_distance": 180.0},
	"low": {"scale": 1.0, "fps": 30, "shadows": false, "walkers": 5, "effects": 64, "draw_distance": 260.0},
	"balanced": {"scale": 1.0, "fps": 60, "shadows": true, "walkers": 10, "effects": 128, "draw_distance": 400.0},
}

var bindings: Dictionary = {}  # action -> keyboard binding string
var mouse_sensitivity: float = 0.25
var pad_sensitivity: float = 2.6
var invert_y: bool = false
var text_scale: float = 1.0
var subtitles: bool = true
var reduced_flash: bool = false
var camera_shake: bool = true
var wheel_pauses: bool = false
var shield_toggle: bool = false
var quality: String = "low"
var master_volume: float = 0.8


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_input_map()


func preset() -> Dictionary:
	return PRESETS.get(quality, PRESETS["low"])


func apply_input_map() -> void:
	for action in ACTIONS.keys():
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.25)
		var kb: String = bindings.get(action, ACTIONS[action][0])
		var ev := _event_from(kb)
		if ev:
			InputMap.action_add_event(action, ev)
		var pad := _event_from(ACTIONS[action][1])
		if pad:
			InputMap.action_add_event(action, pad)
	# Escape always pauses, even if rebound elsewhere; arrow keys look as a keyboard-only fallback.
	_add_extra("look_left", "key:%d" % KEY_LEFT)
	_add_extra("look_right", "key:%d" % KEY_RIGHT)
	_add_extra("look_up", "key:%d" % KEY_UP)
	_add_extra("look_down", "key:%d" % KEY_DOWN)


func _add_extra(action: String, binding: String) -> void:
	var ev := _event_from(binding)
	if ev:
		InputMap.action_add_event(action, ev)


func _event_from(binding: String) -> InputEvent:
	if binding == "":
		return null
	var parts := binding.split(":")
	match parts[0]:
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = int(parts[1]) as Key
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(parts[1]) as MouseButton
			return m
		"joy":
			var j := InputEventJoypadButton.new()
			j.button_index = int(parts[1]) as JoyButton
			return j
		"axis":
			var a := InputEventJoypadMotion.new()
			a.axis = int(parts[1]) as JoyAxis
			a.axis_value = float(parts[2])
			return a
	return null


func binding_label(action: String) -> String:
	var kb: String = bindings.get(action, ACTIONS.get(action, [""])[0])
	if kb == "":
		return "-"
	var parts := kb.split(":")
	if parts[0] == "key":
		return OS.get_keycode_string(int(parts[1]) as Key)
	if parts[0] == "mouse":
		match int(parts[1]):
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
		return "Mouse %s" % parts[1]
	return kb


func rebind(action: String, event: InputEvent) -> void:
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		bindings[action] = "key:%d" % code
	elif event is InputEventMouseButton:
		bindings[action] = "mouse:%d" % event.button_index
	else:
		return
	apply_input_map()
	save_settings()
	changed.emit()


func reset_bindings() -> void:
	bindings.clear()
	apply_input_map()
	save_settings()
	changed.emit()


func set_value(key: String, value: Variant) -> void:
	set(key, value)
	save_settings()
	changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key in ["mouse_sensitivity", "pad_sensitivity", "invert_y", "text_scale", "subtitles",
			"reduced_flash", "camera_shake", "wheel_pauses", "shield_toggle", "quality", "master_volume"]:
		if cfg.has_section_key("prefs", key):
			set(key, cfg.get_value("prefs", key))
	if cfg.has_section("bindings"):
		for action in cfg.get_section_keys("bindings"):
			bindings[action] = str(cfg.get_value("bindings", action))
	if not PRESETS.has(quality):
		quality = "low"
	text_scale = clampf(text_scale, 1.0, 1.5)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in ["mouse_sensitivity", "pad_sensitivity", "invert_y", "text_scale", "subtitles",
			"reduced_flash", "camera_shake", "wheel_pauses", "shield_toggle", "quality", "master_volume"]:
		cfg.set_value("prefs", key, get(key))
	for action in bindings.keys():
		cfg.set_value("bindings", action, bindings[action])
	cfg.save(PATH)
