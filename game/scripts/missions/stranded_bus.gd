class_name StrandedBus
extends Node
## Chapter 01 director (guide page 03). Objectives listen only for confirmed
## world events; completion goes through the reward service exactly once.
## After two failed attempts at an objective, point to its alternate route.

signal objective_changed(objective_id: String)
signal objective_completed(objective_id: String, method: String)
signal hint(text: String, target: String)

const ORDER := ["bus.prologue", "bus.cut_power", "bus.brace", "bus.escort", "bus.race", "bus.sentry"]
const DONE_FLAG := {
	"bus.prologue": "prologue_done",
	"bus.cut_power": "power_off",
	"bus.brace": "bus_braced",
	"bus.escort": "escort_done",
	"bus.race": "north_road_open",
	"bus.sentry": "sentry_stopped",
}
## Marker the HUD points at when the hint for an alternate route is shown.
const ALT_TARGET := {
	"bus.cut_power": "breaker",
	"bus.brace": "winch",
	"bus.escort": "canopy_lever",
	"bus.race": "manual_pad",
	"bus.sentry": "crank",
}

var fails: Dictionary = {}
var methods: Dictionary = {}   # objective -> how it was solved (session only)


func _ready() -> void:
	GameState.world_event.connect(on_event)


func is_done(id: String) -> bool:
	return GameState.has_flag(DONE_FLAG[id])


func current() -> String:
	for id in ORDER:
		if not is_done(id):
			return id
	return ""


func on_event(event_name: String, data: Dictionary) -> void:
	match event_name:
		"prologue_done":
			complete("bus.prologue", String(data.get("method", "camera")))
		"fuse_cap_broken":
			if current() != "bus.cut_power":
				return
			GameState.set_flag("fuse_" + String(data.get("id", "")))
			if GameState.has_flag("fuse_fuse_west") and GameState.has_flag("fuse_fuse_east"):
				complete("bus.cut_power", "powers")
			else:
				GameState.notify.emit("One fuse cap down. One to go.", "info")
		"breaker_pulled":
			if current() == "bus.cut_power":
				complete("bus.cut_power", "manual")
		"latch_opened":
			if GameState.has_flag("power_off") and not GameState.has_flag("latch_open"):
				GameState.set_flag("latch_open")
				methods["latch"] = data.get("method", "")
				GameState.notify.emit("Latch open. Now drive the leaf down: heavy strike on the support pad, or the hand winch.", "info")
				objective_changed.emit(current())
		"bus_braced":
			if current() == "bus.brace" and GameState.has_flag("latch_open"):
				complete("bus.brace", String(data.get("method", "")))
		"canopy_extended":
			GameState.set_flag("canopy_extended")
			GameState.notify.emit("Canopy extended over the walkway.", "info")
		"passenger_safe":
			if current() != "bus.escort":
				return
			var i := int(data.get("index", 0))
			GameState.set_flag("passenger_safe_%d" % i)
			var count := saved_passengers()
			GameState.notify.emit("Passenger safe (%d/3)." % count, "info")
			if count >= 3:
				complete("bus.escort", "canopy" if GameState.has_flag("canopy_extended") else "shield")
		"passenger_hit":
			fail("bus.escort", "A passenger was knocked back to the bus.")
		"race_finished":
			if current() == "bus.race":
				complete("bus.race", "timed" if data.get("timed", true) else "manual")
		"race_failed":
			fail("bus.race", "Out of time.")
		"reflector_cranked":
			GameState.set_flag("reflector_cranked")
			GameState.notify.emit("Reflector aligned. Wait for the beam.", "info")
		"sentry_stopped":
			if current() == "bus.sentry":
				complete("bus.sentry", "reflected")
		"party_defeated":
			var cur := current()
			if cur != "":
				fail(cur, "")
		"side_rescue":
			var rid := String(data.get("id", ""))
			if rid == Kiosk.REWARD and not GameState.has_flag("kiosk_open"):
				GameState.set_flag("kiosk_open")
				GameState.grant_reward(rid, int(Content.missions.get("side_rescue_xp", 25)))
				GameState.notify.emit("Side rescue: kiosk worker freed (+25 XP).", "reward")


func saved_passengers() -> int:
	var n := 0
	for i in 3:
		if GameState.has_flag("passenger_safe_%d" % i):
			n += 1
	return n


func complete(id: String, method: String) -> void:
	var obj := Content.bus_objective(id)
	if obj.is_empty():
		return
	for pre in obj.get("prerequisites", []):
		if not is_done(pre):
			return
	if is_done(id):
		# Replays award medals only.
		GameState.grant_reward(String(obj.get("reward_id", "")), int(obj.get("xp", 0)))
		return
	GameState.set_flag(DONE_FLAG[id])
	methods[id] = method
	match id:
		"bus.prologue":
			if not "rig_depot" in GameState.discovered_stops:
				GameState.discovered_stops.append("rig_depot")
		"bus.sentry":
			if not "canal_stop" in GameState.discovered_stops:
				GameState.discovered_stops.append("canal_stop")
	var rid := String(obj.get("reward_id", ""))
	if rid != "":
		GameState.grant_reward(rid, int(obj.get("xp", 0)))
		GameState.notify.emit("Objective complete: %s (+%d XP)" % [obj["title"], int(obj["xp"])], "reward")
	objective_completed.emit(id, method)
	objective_changed.emit(current())


func fail(id: String, reason: String) -> void:
	fails[id] = int(fails.get(id, 0)) + 1
	if reason != "":
		GameState.notify.emit(reason, "warn")
	if int(fails[id]) % 2 == 0:
		var obj := Content.bus_objective(id)
		var alt := String(obj.get("alternate_route", ""))
		if alt != "":
			hint.emit("Try another way: %s" % alt, String(ALT_TARGET.get(id, "")))


## Short objective text for the HUD, reflecting sub-steps.
func objective_text() -> String:
	var id := current()
	match id:
		"":
			return "Chapter complete. Explore, try forms, or free the kiosk worker."
		"bus.prologue":
			return "Tag the safe landing"
		"bus.cut_power":
			var n := int(GameState.has_flag("fuse_fuse_west")) + int(GameState.has_flag("fuse_fuse_east"))
			return "Cut tram power: break the fuse caps (%d/2) or pull the west breaker" % n
		"bus.brace":
			if not GameState.has_flag("latch_open"):
				return "Open the bridge latch: melt it, or pull the release under the bridge"
			return "Brace the bus: heavy strike on the support pad, or crank the winch"
		"bus.escort":
			return "Shield the walkway while passengers cross (%d/3)" % saved_passengers()
		"bus.race":
			return "Race the line: three gates in 20 s (or the untimed route)"
		"bus.sentry":
			return "Stop the sentry: align the reflector pad to return its beam"
	return ""


## Marker name the HUD should point at for the current step.
func objective_marker() -> String:
	match current():
		"bus.prologue":
			return "landing"
		"bus.cut_power":
			return "fuse_west" if not GameState.has_flag("fuse_fuse_west") else "fuse_east"
		"bus.brace":
			return "latch" if not GameState.has_flag("latch_open") else "support_pad"
		"bus.escort":
			return "walkway"
		"bus.race":
			return "race_start"
		"bus.sentry":
			return "reflector"
	return ""
