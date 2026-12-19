class_name Fx
extends RefCounted
## Short-lived effects. Bounded by the preset's effect budget; reduced-flash
## mode swaps pulses for steady outlines.

static var live: int = 0


static func _budget() -> int:
	return int(Settings.preset().get("effects", 64))


static func spark(parent: Node, at: Vector3, color: Color) -> void:
	if parent == null or live >= _budget():
		return
	var s := Art.sphere_mesh(0.35, color, 2.0 if not Settings.reduced_flash else 0.5, 6)
	parent.add_child(s)
	s.global_position = at
	live += 1
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector3.ONE * 0.1, 0.2)
	tw.tween_callback(func() -> void:
		live -= 1
		s.queue_free())


static func ring(parent: Node, at: Vector3, radius: float, color: Color, duration: float = 0.35) -> void:
	if parent == null or live >= _budget():
		return
	var r := Art.ring_mesh(radius, 0.3, color)
	parent.add_child(r)
	r.global_position = at + Vector3(0, 0.1, 0)
	live += 1
	var tw := r.create_tween()
	if Settings.reduced_flash:
		tw.tween_interval(duration)
	else:
		r.scale = Vector3(0.2, 0.15, 0.2)
		tw.tween_property(r, "scale", Vector3(1, 0.15, 1), duration)
	tw.tween_callback(func() -> void:
		live -= 1
		r.queue_free())


static func cone(parent: Node3D, origin: Vector3, dir: Vector3, length: float, color: Color) -> void:
	if parent == null or live >= _budget():
		return
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = length * 0.8
	cm.height = length
	cm.radial_segments = 10
	mi.mesh = cm
	var c := color
	c.a = 0.45
	mi.material_override = Art.unshaded(c)
	parent.add_child(mi)
	mi.top_level = true
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	mi.global_position = origin + flat * length * 0.5
	mi.look_at(origin + flat * length * 2.0, Vector3.UP)
	mi.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	live += 1
	var tw := mi.create_tween()
	tw.tween_interval(0.18)
	tw.tween_callback(func() -> void:
		live -= 1
		mi.queue_free())


static func swing(parent: Node3D, at: Vector3, yaw: float, color: Color) -> void:
	if parent == null or live >= _budget():
		return
	var mi := Art.box_mesh(Vector3(2.0, 0.12, 0.5), color, 1.0)
	parent.add_child(mi)
	mi.top_level = true
	mi.global_position = at
	mi.rotation.y = yaw
	live += 1
	var tw := mi.create_tween()
	tw.tween_property(mi, "rotation:y", yaw + 1.2, 0.12)
	tw.tween_callback(func() -> void:
		live -= 1
		mi.queue_free())
