class_name ChargeMeter
extends RefCounted
## Transformation charge (design guide page 08).
## Start at 100. Entering from the hero costs 10, a direct form change costs 8,
## reverting is free. An active form drains 1/s (travel adds 2/s). Out of form,
## charge recovers 8/s after two seconds. Zero forces reversion and an 8 s lockout.

signal forced_revert
signal warning_reached

const MAX := 100.0
const ENTER_COST := 10.0
const SWAP_COST := 8.0
const DRAIN_PER_S := 1.0
const TRAVEL_DRAIN_PER_S := 2.0
const RECOVER_PER_S := 8.0
const RECOVER_DELAY_S := 2.0
const LOCKOUT_S := 8.0
const WARN_AT := 15.0

var value: float = MAX
var lockout_s: float = 0.0
var in_form: bool = false
var out_of_form_s: float = 99.0
var _warned: bool = false


## Returns "" when a transformation is allowed, otherwise a player-facing reason.
func check_transform(direct_swap: bool) -> String:
	if lockout_s > 0.0:
		return "Device cooling down (%.0f s)" % ceil(lockout_s)
	var cost := SWAP_COST if direct_swap else ENTER_COST
	if value < cost:
		return "Not enough charge (%d needed)" % int(cost)
	return ""


func transform(direct_swap: bool) -> bool:
	if check_transform(direct_swap) != "":
		return false
	value -= SWAP_COST if direct_swap else ENTER_COST
	in_form = true
	_warned = value <= WARN_AT
	return true


func revert() -> void:
	in_form = false
	out_of_form_s = 0.0


func can_spend(amount: float) -> bool:
	return value >= amount


func spend(amount: float) -> bool:
	if value < amount:
		return false
	value -= amount
	_check_floor()
	return true


func tick(delta: float, travel_active: bool = false) -> void:
	if lockout_s > 0.0:
		lockout_s = maxf(0.0, lockout_s - delta)
	if in_form:
		var drain := DRAIN_PER_S + (TRAVEL_DRAIN_PER_S if travel_active else 0.0)
		value = maxf(0.0, value - drain * delta)
		if not _warned and value <= WARN_AT:
			_warned = true
			warning_reached.emit()
		_check_floor()
	else:
		out_of_form_s += delta
		if out_of_form_s >= RECOVER_DELAY_S and lockout_s <= 0.0:
			value = minf(MAX, value + RECOVER_PER_S * delta)
		if value > WARN_AT:
			_warned = false


func _check_floor() -> void:
	if in_form and value <= 0.0:
		value = 0.0
		in_form = false
		out_of_form_s = 0.0
		lockout_s = LOCKOUT_S
		forced_revert.emit()


func to_dict() -> Dictionary:
	return {"value": value, "lockout_s": lockout_s}


func from_dict(d: Dictionary) -> void:
	value = clampf(float(d.get("value", MAX)), 0.0, MAX)
	lockout_s = maxf(0.0, float(d.get("lockout_s", 0.0)))
	in_form = false
	out_of_form_s = RECOVER_DELAY_S


## Undo a transformation that could not complete (refund its cost).
func cancel_transform(direct_swap: bool, was_in_form: bool) -> void:
	value = minf(MAX, value + (SWAP_COST if direct_swap else ENTER_COST))
	in_form = was_in_form
