class_name Prop
extends Node3D
## Base for interactable and hittable world objects. Stable object_id is used
## by the persistence ledger.

var object_id: String = ""
var tags: Array[String] = []
var prompt: String = ""
var hold_s: float = 0.0
var interact_radius: float = 2.6
var enabled: bool = true


func register() -> void:
	add_to_group("prop")
	if prompt != "":
		add_to_group("interactable")
	add_to_group("hittable")
	for t in tags:
		add_to_group("tag:" + t)


## "" if the player may interact now, otherwise a reason to show.
func can_interact(_player: Node) -> String:
	return "" if enabled else "Unavailable"


func interact(_player: Node) -> void:
	pass


func take_hit(_info: Dictionary) -> void:
	pass


## Utility abilities call this on a tagged target. Return "" on success,
## otherwise the reason the cast failed (the cost is refunded).
func apply_ability(_executor: String, _player: Node) -> String:
	return "No effect"


func world_refresh() -> void:
	pass


## Position used for interaction distance and HUD markers.
func focus_point() -> Vector3:
	return global_position
