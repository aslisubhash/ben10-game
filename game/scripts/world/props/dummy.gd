class_name TrainingDummy
extends Prop
## Practice target. Shows damage numbers and recovers.

var hp: float = 200.0
var _body_mesh: MeshInstance3D
var _label: Label3D
var _flash: float = 0.0
var burn_stacks: int = 0


func _ready() -> void:
	object_id = "dummy_%d" % get_index()
	tags = ["enemy_like"]
	_body_mesh = Art.capsule_mesh(0.45, 1.8, Color("#c8a46a"))
	_body_mesh.position.y = 0.9
	add_child(_body_mesh)
	var head := Art.sphere_mesh(0.3, Color("#e8c890"))
	head.position.y = 2.0
	add_child(head)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.ENEMY | Layers.WORLD
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.8
	cs.shape = shape
	cs.position.y = 0.9
	body.add_child(cs)
	add_child(body)
	_label = Art.label3d("", 40, Color("#ffffff"))
	_label.position.y = 2.7
	add_child(_label)
	register()


func take_hit(info: Dictionary) -> void:
	var dmg := float(info.get("damage", 0))
	hp -= dmg
	_flash = 0.15
	_label.text = "-%d%s" % [int(dmg), "  burn" if info.get("status", "") == "burn" else ""]
	_label.modulate = Color("#ffd23a")
	if hp <= 0:
		hp = 200.0
		_label.text = "reset"


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		_body_mesh.material_override = Art.mat(Color("#ffffff") if _flash > 0.0 else Color("#c8a46a"))
	_label.modulate.a = maxf(0.0, _label.modulate.a - delta * 0.6)


func focus_point() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)
