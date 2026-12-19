extends Node
## Save slots with safe replacement and recovery (guide page 35).
## Three manual slots plus a two-file rotating autosave. Each write goes to a
## temporary file, is read back and validated, the previous valid copy is kept
## as .bak, then the new file is promoted.

signal saved(slot: String)

const SCHEMA := 1
const MANUAL_SLOTS := ["1", "2", "3"]
const AUTO_SLOTS := ["auto_a", "auto_b"]

var dir: String = "user://saves"
var sequence: int = 0
var notices: Array[String] = []
## Test hook: "tmp_written" or "during_replace" stops the write at that point.
var fail_point: String = ""


func _ready() -> void:
	ensure_dir()
	sequence = _highest_sequence()


func ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(dir)


func slot_path(slot: String) -> String:
	return "%s/slot_%s.json" % [dir, slot]


func all_slots() -> Array:
	return AUTO_SLOTS + MANUAL_SLOTS


# --- Writing --------------------------------------------------------------

func autosave(payload: Dictionary) -> bool:
	# Rotate: write over the older of the two autosave files.
	var a := read_slot("auto_a", false)
	var b := read_slot("auto_b", false)
	var target := "auto_a"
	if a.get("ok", false) and (not b.get("ok", false) or int(b["seq"]) < int(a["seq"])):
		target = "auto_b"
	return write_slot(target, payload)


func write_slot(slot: String, payload: Dictionary) -> bool:
	ensure_dir()
	sequence = maxi(sequence, _highest_sequence()) + 1
	var envelope := {
		"schema": SCHEMA,
		"seq": sequence,
		"saved_at": Time.get_unix_time_from_system(),
		"checksum": _checksum(payload),
		"payload": payload,
	}
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(envelope))
	f.close()
	if fail_point == "tmp_written":
		return false
	var check := _parse_file(tmp)
	if not check.get("ok", false):
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		var current := _parse_file(path)
		if current.get("ok", false):
			if FileAccess.file_exists(path + ".bak"):
				DirAccess.remove_absolute(path + ".bak")
			DirAccess.rename_absolute(path, path + ".bak")
		else:
			DirAccess.remove_absolute(path)
	if fail_point == "during_replace":
		return false
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		return false
	saved.emit(slot)
	return true


# --- Reading --------------------------------------------------------------

## Reads a slot, falling back to its .bak copy. Result keys:
## ok, seq, payload, recovered, error, saved_at
func read_slot(slot: String, record_notice: bool = true) -> Dictionary:
	var path := slot_path(slot)
	var main := _parse_file(path)
	if main.get("ok", false):
		return main
	if main.get("error", "") == "newer_schema":
		if record_notice:
			notices.append("Slot %s was written by a newer version (schema %d). It was left untouched." % [slot, int(main.get("schema", 0))])
		return main
	var bak := _parse_file(path + ".bak")
	if bak.get("ok", false):
		bak["recovered"] = true
		if record_notice and (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp")):
			notices.append("Slot %s was damaged or incomplete. Restored the previous valid save." % slot)
		elif record_notice:
			notices.append("Slot %s save was interrupted. Restored the previous valid save." % slot)
		return bak
	return main


## Newest valid save across every slot, or {} if none.
func newest() -> Dictionary:
	var best := {}
	for slot in all_slots():
		var r := read_slot(slot)
		if r.get("ok", false) and (best.is_empty() or int(r["seq"]) > int(best["seq"])):
			best = r
			best["slot"] = slot
	return best


func slot_summary(slot: String) -> String:
	var r := read_slot(slot, false)
	if not r.get("ok", false):
		if r.get("error", "") == "newer_schema":
			return "Newer version save (untouched)"
		return "Empty"
	var p: Dictionary = r["payload"]
	var dt := Time.get_datetime_string_from_unix_time(int(r.get("saved_at", 0)), true)
	return "Level %d  ·  %d XP  ·  %s" % [Progression.level_from_xp(int(p.get("xp", 0))), int(p.get("xp", 0)), dt]


func take_notices() -> Array[String]:
	var out := notices.duplicate()
	notices.clear()
	return out


func _parse_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "missing"}
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "corrupt"}
	var schema := int(data.get("schema", -1))
	if schema > SCHEMA:
		return {"ok": false, "error": "newer_schema", "schema": schema}
	if schema < 0 or not data.has("payload") or typeof(data["payload"]) != TYPE_DICTIONARY:
		return {"ok": false, "error": "corrupt"}
	var payload: Dictionary = data["payload"]
	if schema == SCHEMA and String(data.get("checksum", "")) != _checksum(payload):
		return {"ok": false, "error": "checksum"}
	while schema < SCHEMA:
		payload = migrate(schema, payload)
		schema += 1
	return {"ok": true, "seq": int(data.get("seq", 0)), "payload": payload,
		"saved_at": int(data.get("saved_at", 0)), "recovered": false}


## Migrate a payload from `from_schema` to from_schema + 1.
func migrate(from_schema: int, payload: Dictionary) -> Dictionary:
	var p := payload.duplicate(true)
	match from_schema:
		0:
			# Schema 0 stored a level instead of XP and had no reward ledger.
			if not p.has("xp"):
				p["xp"] = Progression.xp_for_level(int(p.get("level", 1)))
			p.erase("level")
			if not p.has("rewards"):
				p["rewards"] = {}
	return p


func _checksum(payload: Dictionary) -> String:
	# Normalise through one JSON round trip so ints and floats hash the same.
	var normal = JSON.parse_string(JSON.stringify(payload))
	return JSON.stringify(normal, "", true).md5_text()


func _highest_sequence() -> int:
	var hi := 0
	for slot in all_slots():
		for suffix in ["", ".bak"]:
			var r := _parse_file(slot_path(slot) + suffix)
			if r.get("ok", false):
				hi = maxi(hi, int(r["seq"]))
	return hi


func delete_all() -> void:
	for slot in all_slots():
		for suffix in ["", ".bak", ".tmp"]:
			var p: String = slot_path(slot) + suffix
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(p)
	sequence = 0
