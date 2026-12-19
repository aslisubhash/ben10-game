class_name SwitchProp
extends Prop
## A lever, crank, winch or pad. Emits a world event once its condition passes.

var event_name: String = ""
var event_data: Dictionary = {}
var condition: Callable = Callable()
var visible_when: Callable = Callable()
var once_flag: String = ""   # if set and the flag is true, the switch is spent
var base_color: Color = Color("#e8c23a")
var _mesh: MeshInstance3D
var _body: StaticBody3D


func setup(id: String, text: String, hold: float, ev: String, color: Color = Color("#e8c23a")) -> SwitchProp:
	object_id = id
	prompt = text
	hold_s = hold
	event_name = ev
	base_color = color
	return self


func _ready() -> void:
	var post := Art.box_mesh(Vector3(0.35, 1.1, 0.35), Color("#3a4048"))
	post.position.y = 0.55
	add_child(post)
	_mesh = Art.box_mesh(Vector3(0.7, 0.25, 0.25), base_color, 0.6)
	_mesh.position.y = 1.15
	add_child(_mesh)
	var body := StaticBody3D.new()
	_body = body
	body.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 1.3, 0.5)
	cs.shape = bs
	cs.position.y = 0.65
	body.add_child(cs)
	add_child(body)
	register()
	world_refresh()


func can_interact(player: Node) -> String:
	if not enabled or not visible:
		return "Unavailable"
	if once_flag != "" and GameState.has_flag(once_flag):
		return "Already done"
	if condition.is_valid():
		return condition.call(player)
	return ""


func interact(_player: Node) -> void:
	GameState.emit_event(event_name, event_data.merged({"id": object_id, "method": "manual"}))
	world_refresh()


func world_refresh() -> void:
	if visible_when.is_valid():
		visible = visible_when.call()
		if _body:
			_body.collision_layer = Layers.WORLD if visible else 0
	var spent := once_flag != "" and GameState.has_flag(once_flag)
	if _mesh:
		_mesh.material_override = Art.mat(Color("#555a60") if spent else base_color, 0.0 if spent else 0.6)
		_mesh.rotation.z = 0.9 if spent else 0.0
