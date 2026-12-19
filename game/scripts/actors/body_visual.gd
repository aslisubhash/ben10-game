class_name BodyVisual
extends RefCounted
## Builds a primitive placeholder body for an ally or a form from its data
## record (rig_family, colours, scale). Every body has a visible facing cue.

static func build(data: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Visual"
	var family: String = data.get("rig_family", "humanoid")
	var c := Color(data.get("color", "#3a7a3a"))
	var a := Color(data.get("accent", "#b8f24a"))
	var s: float = float(data.get("scale", 1.0))
	match family:
		"quadruped":
			var torso := Art.capsule_mesh(0.42, 1.7, c)
			torso.rotation.x = PI * 0.5
			torso.position.y = 0.8
			root.add_child(torso)
			for x in [-0.3, 0.3]:
				for z in [-0.55, 0.55]:
					var leg := Art.box_mesh(Vector3(0.18, 0.6, 0.18), c.darkened(0.2))
					leg.position = Vector3(x, 0.3, z)
					root.add_child(leg)
			var head := Art.sphere_mesh(0.32, c)
			head.position = Vector3(0, 1.05, -0.95)
			root.add_child(head)
			_face(root, a, Vector3(0, 1.08, -1.25))
		"sphere":
			var ball := Art.sphere_mesh(0.85, c)
			ball.position.y = 0.85
			root.add_child(ball)
			var band := Art.cylinder_mesh(0.87, 0.25, a)
			band.position.y = 0.85
			root.add_child(band)
			_face(root, a, Vector3(0, 1.15, -0.78))
		"blob":
			var blob := Art.sphere_mesh(0.7, c)
			blob.scale = Vector3(1.2, 0.8, 1.2)
			blob.position.y = 0.6
			root.add_child(blob)
			_face(root, a, Vector3(0, 0.85, -0.75))
		_:
			var w := 1.0
			if family == "multi_arm":
				w = 1.35
			var torso := Art.capsule_mesh(0.36 * w, 1.25, c)
			torso.position.y = 0.95
			root.add_child(torso)
			var head := Art.sphere_mesh(0.27 if family != "tiny" else 0.36, c.lightened(0.15))
			head.position.y = 1.78
			root.add_child(head)
			var belt := Art.cylinder_mesh(0.37 * w, 0.14, a, 0.3)
			belt.position.y = 0.95
			root.add_child(belt)
			var arms := 4 if family == "multi_arm" else 2
			for i in arms:
				var side := -1.0 if i % 2 == 0 else 1.0
				var arm := Art.box_mesh(Vector3(0.18, 0.75, 0.18), c.darkened(0.15))
				arm.position = Vector3(side * (0.45 * w), 1.15 if i < 2 else 0.8, 0)
				arm.rotation.z = side * 0.25
				root.add_child(arm)
			for side in [-1.0, 1.0]:
				var leg := Art.box_mesh(Vector3(0.2, 0.6, 0.2), c.darkened(0.3))
				leg.position = Vector3(side * 0.16, 0.3, 0)
				root.add_child(leg)
			if family == "winged":
				for side in [-1.0, 1.0]:
					var wing := Art.box_mesh(Vector3(1.1, 0.06, 0.6), a)
					wing.position = Vector3(side * 0.8, 1.35, 0.25)
					wing.rotation.z = side * 0.35
					root.add_child(wing)
			_face(root, a, Vector3(0, 1.82, -0.24))
	_signature(root, String(data.get("id", "")), a)
	root.scale = Vector3.ONE * s
	return root


static func _face(root: Node3D, a: Color, pos: Vector3) -> void:
	var visor := Art.box_mesh(Vector3(0.34, 0.1, 0.08), a, 0.8)
	visor.position = pos
	root.add_child(visor)


## Per-form readable signature (silhouette or glow), keeping each form distinct.
static func _signature(root: Node3D, id: String, a: Color) -> void:
	match id:
		"cinder":
			var flame := Art.sphere_mesh(0.38, Color("#ffb03a"), 2.0, 8)
			flame.position.y = 2.0
			root.add_child(flame)
		"velocis":
			var tail := Art.box_mesh(Vector3(0.12, 0.12, 0.9), a, 1.5)
			tail.position = Vector3(0, 0.95, 0.55)
			root.add_child(tail)
		"facet":
			for side in [-1.0, 1.0]:
				var shard := Art.cylinder_mesh(0.12, 0.6, a, 0.6, 4)
				shard.position = Vector3(side * 0.35, 2.05, 0)
				shard.rotation.z = side * -0.4
				root.add_child(shard)
		"synapse":
			var brain := Art.sphere_mesh(0.2, Color("#e8a0a0"))
			brain.position.y = 2.05
			root.add_child(brain)
		"jax":
			var dial := Art.cylinder_mesh(0.1, 0.12, Color("#b8f24a"), 1.5)
			dial.position = Vector3(-0.5, 0.75, -0.08)
			root.add_child(dial)
