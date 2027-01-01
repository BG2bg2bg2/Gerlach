class_name WorldItems
extends Node3D
## Draws the pickups that Life knows about.

var life: Life
var _shown: Array[Node3D] = []


func setup(p_life: Life) -> void:
	life = p_life
	for i: int in life.pickups.size():
		var p: Dictionary = life.pickups[i]
		var node: Node3D = _make(p.item, i)
		_stand(node, p.pos, i * 1.7)
		add_child(node)
		_shown.append(node)
	life.world_items_changed.connect(refresh)
	refresh()


func refresh() -> void:
	for i: int in _shown.size():
		_shown[i].visible = not life.taken.has(i)


func _stand(node: Node3D, at: Vector3, turn: float) -> void:
	var up: Vector3 = life.session.world.up_at(at)
	node.transform = Transform3D(PlanetWorld.turn_to(Vector3.UP, up) * Basis(Vector3.UP, turn), at)


func _make(item: String, number: int) -> Node3D:
	var color: Color = Color(str(life.items[item].color))
	var root: Node3D
	match item:
		"berry":
			root = Node3D.new()
			_add_model(root, "bush", number)
			for i: int in 14:
				var h: float = 0.9 - i * 0.075
				var wide: float = sqrt(1.0 - h * h)
				ItemModels.ball(root, Vector3(cos(i * 2.4 + number) * wide * 0.52, 0.27 + h * 0.42, sin(i * 2.4 + number) * wide * 0.52), Vector3.ONE * 0.045, color)
		"stone":
			root = Node3D.new()
			_add_model(root, "pebble", number)
		_:
			root = ItemModels.on_ground(item, color, number)
	if life.tools.has(item):
		var tag: Label3D = Label3D.new()
		tag.text = str(life.items[item].name)
		tag.position.y = 1.65
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size = 0.005
		tag.outline_size = 10
		tag.visibility_range_end = 40.0
		root.add_child(tag)
	return root


func _add_model(root: Node3D, kind: String, number: int) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = NatureModels.mesh(kind, number % NatureModels.VARIANTS, true)
	m.material_override = NatureModels.material(kind)
	root.add_child(m)
