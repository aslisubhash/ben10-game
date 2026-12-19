extends Node
## Loads immutable content records (forms, allies, missions) and validates them
## against the field guide (implementation request D, page 31).

const FORMS_PATH := "res://data/forms.json"
const ALLIES_PATH := "res://data/allies.json"
const MISSIONS_PATH := "res://data/missions.json"
const SLOTS := ["primary", "travel", "utility", "secondary", "burst"]

## Executors the ability runner implements. Anything else is shown as unavailable.
const IMPLEMENTED_EXECUTORS := ["projectile", "melee", "cone", "burst", "jet_hop", "power_leap",
	"speed_run", "crystal_ramp", "vent_crawl", "wall_scramble", "melt_seam", "lift_throw",
	"timed_circuit", "raise_bridge", "decode_panel", "vault", "scanner", "rally", "mana_shield",
	"mana_step", "roll", "mark_evac"]

var forms: Array = []
var forms_by_id: Dictionary = {}
var forms_by_level: Dictionary = {}
var allies: Array = []
var allies_by_id: Dictionary = {}
var missions: Dictionary = {}
var load_errors: Array[String] = []


func _ready() -> void:
	reload()


func reload() -> void:
	load_errors.clear()
	var f := _read_json(FORMS_PATH)
	forms = f.get("forms", [])
	forms_by_id.clear()
	forms_by_level.clear()
	for form in forms:
		forms_by_id[form["id"]] = form
		forms_by_level[int(form["level"])] = form
	var a := _read_json(ALLIES_PATH)
	allies = a.get("allies", [])
	allies_by_id.clear()
	for ally in allies:
		allies_by_id[ally["id"]] = ally
	missions = _read_json(MISSIONS_PATH)


func _read_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		load_errors.append("Missing content file: %s" % path)
		return {}
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		load_errors.append("Unreadable content file: %s" % path)
		return {}
	return data


func form(id: String) -> Dictionary:
	return forms_by_id.get(id, {})


func ally(id: String) -> Dictionary:
	return allies_by_id.get(id, {})


func is_implemented(ability: Dictionary) -> bool:
	return String(ability.get("executor", "unimplemented")) in IMPLEMENTED_EXECUTORS


func bus_objective(id: String) -> Dictionary:
	for o in missions.get("stranded_bus", []):
		if o["id"] == id:
			return o
	return {}


## Validate content against the field guide. Returns a report with separate
## lists for errors, unimplemented executors and untested moves.
func validate() -> Dictionary:
	var errors: Array[String] = []
	errors.append_array(load_errors)
	var unimplemented: Array[String] = []
	var ids := {}
	var ability_ids := {}
	var levels := {}
	var max_unlock := 0
	if forms.size() != 75:
		errors.append("Expected 75 forms, found %d" % forms.size())
	for form in forms:
		var fid: String = form.get("id", "")
		if fid == "" or ids.has(fid):
			errors.append("Duplicate or empty form id '%s'" % fid)
		ids[fid] = true
		var lv := int(form.get("level", 0))
		if lv < 1 or lv > 75:
			errors.append("%s: level %d outside 1-75" % [fid, lv])
		if levels.has(lv):
			errors.append("%s: level %d already used by %s" % [fid, lv, levels[lv]])
		levels[lv] = fid
		if String(form.get("passive", "")) == "":
			errors.append("%s: missing passive rule" % fid)
		if String(form.get("acceptance_test", "")) == "":
			errors.append("%s: missing acceptance test" % fid)
		var slots: Dictionary = form.get("slots", {})
		if slots.size() != 5:
			errors.append("%s: expected 5 slots, found %d" % [fid, slots.size()])
		for slot in SLOTS:
			if not slots.has(slot):
				errors.append("%s: missing %s slot" % [fid, slot])
				continue
			var ab: Dictionary = slots[slot]
			var aid: String = ab.get("id", "")
			if aid == "" or ability_ids.has(aid):
				errors.append("%s: duplicate or empty ability id '%s'" % [fid, aid])
			ability_ids[aid] = true
			var unlock := int(ab.get("unlock_level", 0))
			max_unlock = maxi(max_unlock, unlock)
			if unlock < lv or unlock > Progression.MAX_LEVEL:
				errors.append("%s: unlock level %d invalid" % [aid, unlock])
			if not is_implemented(ab):
				unimplemented.append(aid)
	for lv in range(1, 76):
		if not levels.has(lv):
			errors.append("No form at level %d" % lv)
	if max_unlock != Progression.MAX_LEVEL:
		errors.append("Highest unlock is %d, expected %d" % [max_unlock, Progression.MAX_LEVEL])
	if allies.size() != 5:
		errors.append("Expected 5 playable team members, found %d" % allies.size())
	var ally_ids := {}
	for ally in allies:
		if ally_ids.has(ally["id"]):
			errors.append("Duplicate ally id %s" % ally["id"])
		ally_ids[ally["id"]] = true
	var reward_ids := {}
	for o in missions.get("stranded_bus", []):
		var rid: String = o.get("reward_id", "")
		if rid != "" and reward_ids.has(rid):
			errors.append("Duplicate reward id %s" % rid)
		reward_ids[rid] = true
		for pre in o.get("prerequisites", []):
			if bus_objective(pre).is_empty():
				errors.append("%s: broken prerequisite link %s" % [o["id"], pre])
	return {
		"errors": errors,
		"unimplemented": unimplemented,
		"form_count": forms.size(),
		"slot_count": ability_ids.size(),
		"ally_count": allies.size(),
		"max_unlock": max_unlock,
	}
