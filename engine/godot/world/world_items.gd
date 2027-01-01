class_name WorldItems
extends Node3D
## Draws the pickups and bags that Life knows about.

var life: Life
var _shown: Array[Node3D] = []
var _bags: Dictionary = {}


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
	for n: int in life.bags:
		if not _bags.has(n):
			var bag: Node3D = _make_bag(life.bags[n])
			_stand(bag, life.bags[n].pos, 0.0)
			add_child(bag)
			_bags[n] = bag
	for n: int in _bags.keys():
		if not life.bags.has(n):
			_bags[n].queue_free()
			_bags.erase(n)


## Shows how far away my own bags are.
func update_labels(from: Vector3, my_key: String) -> void:
	for n: int in _bags:
		var bag: Dictionary = life.bags[n]
		var tag: Label3D = _bags[n].get_node("Tag")
		var mine: bool = str(bag.owner_key) == my_key
		tag.no_depth_test = mine
		tag.fixed_size = mine
		tag.pixel_size = 0.0011 if mine else 0.006
		tag.text = "Your bag\n%d m" % roundi(from.distance_to(bag.pos)) if mine else "%s's bag" % bag.owner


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


func _make_bag(bag: Dictionary) -> Node3D:
	var root: Node3D = Node3D.new()
	ItemModels.ball(root, Vector3(0, 0.25, 0), Vector3(0.34, 0.3, 0.3), Color("a9713a"))
	ItemModels.ball(root, Vector3(0, 0.55, 0), Vector3(0.13, 0.13, 0.13), Color("6e4420"))
	var tag: Label3D = Label3D.new()
	tag.name = "Tag"
	tag.position.y = 1.1
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 10
	tag.modulate = Color("ffe0a0")
	root.add_child(tag)
	return root
