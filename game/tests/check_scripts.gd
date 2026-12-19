extends SceneTree
## Loads every script so parse errors surface in one run.
## godot --headless --path game --script res://tests/check_scripts.gd

func _initialize() -> void:
	var bad := 0
	for path in _scan("res://scripts") + _scan("res://tests"):
		var s = load(path)
		if s == null or (s is GDScript and not (s as GDScript).can_instantiate() and not path.ends_with("check_scripts.gd")):
			print("FAILED: ", path)
			bad += 1
	print("checked scripts, failures: ", bad)
	quit(1 if bad > 0 else 0)


func _scan(dir: String) -> Array:
	var out := []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub in d.get_directories():
		out += _scan(dir + "/" + sub)
	return out
