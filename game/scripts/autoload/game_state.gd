extends Node
## Persistent progress: XP, reward ledger, story flags, altered objects, team.
## Only grant_reward() can add XP, and every reward has a permanent unique id.

signal world_event(event_name: String, data: Dictionary)
signal xp_changed(xp: int, level: int)
signal leveled_up(level: int, unlocks: Array)
signal reward_granted(reward_id: String, amount: int)
signal flag_changed(flag: String, value: Variant)
signal notify(text: String, kind: String)
signal team_changed

const DEFAULT_FAVOURITES := ["cinder", "fourfold", "velocis", "facet", "synapse", "howler", "gloomwing", "riptide"]

var xp: int = 0
var rewards: Dictionary = {}        # reward_id -> xp granted
var flags: Dictionary = {}          # mission and story flags
var altered: Dictionary = {}        # stable object id -> state dictionary
var discovered_stops: Array = []
var favourites: Array = DEFAULT_FAVOURITES.duplicate()
var leader: String = "jax"
var partner: String = ""
var anchor: Dictionary = {"cell": [0, 0], "marker": "south_start"}
var hp: float = 100.0
var charge: Dictionary = {"value": 100.0, "lockout_s": 0.0}
var cooldowns: Dictionary = {}
var medals: Dictionary = {}


func reset() -> void:
	xp = 0
	rewards.clear()
	flags.clear()
	altered.clear()
	discovered_stops.clear()
	favourites = DEFAULT_FAVOURITES.duplicate()
	leader = "jax"
	partner = ""
	anchor = {"cell": [0, 0], "marker": "south_start"}
	hp = 100.0
	charge = {"value": 100.0, "lockout_s": 0.0}
	cooldowns.clear()
	medals.clear()
	xp_changed.emit(xp, level())
	team_changed.emit()


func level() -> int:
	return Progression.level_from_xp(xp)


# --- Rewards -------------------------------------------------------------

## Grants a reward once. Replays award a medal only. Returns true if XP was added.
func grant_reward(reward_id: String, amount: int) -> bool:
	if reward_id == "":
		return false
	if rewards.has(reward_id):
		medals[reward_id] = int(medals.get(reward_id, 0)) + 1
		return false
	var old_xp := xp
	rewards[reward_id] = amount
	xp += amount
	reward_granted.emit(reward_id, amount)
	xp_changed.emit(xp, level())
	var crossed := Progression.levels_crossed(old_xp, xp)
	for lv in crossed:
		leveled_up.emit(lv, unlocks_at(lv))
	return true


## Everything that becomes available at exactly this level.
func unlocks_at(lv: int) -> Array:
	var out: Array = []
	for ally in Content.allies:
		if int(ally["unlock_level"]) == lv:
			out.append("Team member: %s" % ally["name"])
	for form in Content.forms:
		if int(form["level"]) == lv:
			out.append("New form: %s" % form["name"])
		for slot in Content.SLOTS:
			var ab: Dictionary = form["slots"][slot]
			if int(ab["unlock_level"]) == lv and int(form["level"]) != lv:
				out.append("%s %s: %s" % [form["name"], slot, ab["name"]])
	return out


# --- Flags and world events ---------------------------------------------

func set_flag(flag: String, value: Variant = true) -> void:
	if flags.get(flag) == value:
		return
	flags[flag] = value
	flag_changed.emit(flag, value)


func has_flag(flag: String) -> bool:
	return bool(flags.get(flag, false))


func emit_event(event_name: String, data: Dictionary = {}) -> void:
	world_event.emit(event_name, data)


func set_altered(object_id: String, state: Dictionary) -> void:
	altered[object_id] = state


func get_altered(object_id: String) -> Dictionary:
	return altered.get(object_id, {})


# --- Team and forms -------------------------------------------------------

func ally_unlocked(ally_id: String) -> bool:
	var a := Content.ally(ally_id)
	if a.is_empty():
		return false
	if ally_id == "jax":
		return true
	return level() >= int(a["unlock_level"])


func unlocked_allies() -> Array:
	var out: Array = []
	for a in Content.allies:
		if ally_unlocked(a["id"]):
			out.append(a["id"])
	return out


func form_unlocked(form_id: String) -> bool:
	var f := Content.form(form_id)
	return not f.is_empty() and level() >= int(f["level"]) and has_flag("prologue_done")


func ability_unlocked(ability: Dictionary) -> bool:
	return level() >= int(ability.get("unlock_level", 999))


func set_team(new_leader: String, new_partner: String) -> void:
	leader = new_leader
	partner = new_partner if new_partner != new_leader else ""
	team_changed.emit()


func toggle_favourite(form_id: String) -> void:
	if form_id in favourites:
		favourites.erase(form_id)
	else:
		favourites.append(form_id)
		while favourites.size() > 8:
			favourites.pop_front()


# --- Serialisation --------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"xp": xp,
		"rewards": rewards.duplicate(true),
		"flags": flags.duplicate(true),
		"altered": altered.duplicate(true),
		"discovered_stops": discovered_stops.duplicate(),
		"favourites": favourites.duplicate(),
		"leader": leader,
		"partner": partner,
		"allies": unlocked_allies(),
		"anchor": anchor.duplicate(true),
		"hp": hp,
		"charge": charge.duplicate(),
		"cooldowns": cooldowns.duplicate(),
		"medals": medals.duplicate(),
	}


## Level, unlocked allies and moves are derived from XP on load.
func from_dict(d: Dictionary) -> void:
	xp = maxi(0, int(d.get("xp", 0)))
	rewards = d.get("rewards", {}).duplicate(true)
	flags = d.get("flags", {}).duplicate(true)
	altered = d.get("altered", {}).duplicate(true)
	discovered_stops = d.get("discovered_stops", []).duplicate()
	favourites = d.get("favourites", DEFAULT_FAVOURITES).duplicate()
	anchor = d.get("anchor", {"cell": [0, 0], "marker": "south_start"}).duplicate(true)
	hp = clampf(float(d.get("hp", 100.0)), 1.0, 100.0)
	charge = d.get("charge", {"value": 100.0, "lockout_s": 0.0}).duplicate()
	cooldowns = d.get("cooldowns", {}).duplicate()
	medals = d.get("medals", {}).duplicate()
	leader = String(d.get("leader", "jax"))
	partner = String(d.get("partner", ""))
	if not ally_unlocked(leader):
		leader = "jax"
	if partner != "" and (not ally_unlocked(partner) or partner == leader):
		partner = ""
	xp_changed.emit(xp, level())
	team_changed.emit()
