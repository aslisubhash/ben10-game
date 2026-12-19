class_name Progression
extends RefCounted
## XP and level rules (design guide page 05). Level is always derived from XP.

const XP_PER_LEVEL := 100
const MAX_LEVEL := 78


static func level_from_xp(xp: int) -> int:
	return clampi(1 + int(xp / XP_PER_LEVEL), 1, MAX_LEVEL)


static func xp_for_level(level: int) -> int:
	return (clampi(level, 1, MAX_LEVEL) - 1) * XP_PER_LEVEL


## Every level crossed by moving from old_xp to new_xp (inclusive of the new level).
static func levels_crossed(old_xp: int, new_xp: int) -> Array[int]:
	var out: Array[int] = []
	for lv in range(level_from_xp(old_xp) + 1, level_from_xp(new_xp) + 1):
		out.append(lv)
	return out
