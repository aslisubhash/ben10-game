class_name FocusPool
extends RefCounted
## Per-ally focus (design guide page 06). 100 max. Recovers 10/s while active and
## idle, 5/s while benched. A shield drains 8/s. An assist costs 25 and has a 12 s cooldown.

const MAX := 100.0
const ACTIVE_RECOVER := 10.0
const BENCH_RECOVER := 5.0
const SHIELD_DRAIN := 8.0
const ASSIST_COST := 25.0
const ASSIST_COOLDOWN := 12.0

var focus: Dictionary = {}       # ally_id -> float
var assist_cd: Dictionary = {}   # ally_id -> float


func ensure(ally_id: String) -> void:
	if not focus.has(ally_id):
		focus[ally_id] = MAX
		assist_cd[ally_id] = 0.0


func get_focus(ally_id: String) -> float:
	ensure(ally_id)
	return focus[ally_id]


func tick(delta: float, active_ids: Array, shielding_id: String, busy_ids: Array) -> void:
	for id in focus.keys():
		assist_cd[id] = maxf(0.0, assist_cd[id] - delta)
		if id == shielding_id:
			focus[id] = maxf(0.0, focus[id] - SHIELD_DRAIN * delta)
		elif id in active_ids:
			if not (id in busy_ids):
				focus[id] = minf(MAX, focus[id] + ACTIVE_RECOVER * delta)
		else:
			focus[id] = minf(MAX, focus[id] + BENCH_RECOVER * delta)


## Returns "" if the assist can fire, otherwise the reason it cannot.
func check_assist(ally_id: String) -> String:
	ensure(ally_id)
	if assist_cd[ally_id] > 0.0:
		return "Assist ready in %.0f s" % ceil(assist_cd[ally_id])
	if focus[ally_id] < ASSIST_COST:
		return "Partner focus too low"
	return ""


func commit_assist(ally_id: String) -> void:
	focus[ally_id] -= ASSIST_COST
	assist_cd[ally_id] = ASSIST_COOLDOWN
