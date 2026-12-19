class_name Layers
extends RefCounted
## Physics layer bits.

const WORLD := 1
const PLAYER := 2
const NPC := 4
const ENEMY := 8
const HITBOX := 16
const SHIELD := 32
const WATER := 64
const STRUCTURE := 128

## What a projectile or beam can strike.
const SHOT_MASK := WORLD | ENEMY | HITBOX | STRUCTURE
