class_name DropViews
extends Node3D
## Draws thrown things in the air and lying around.

const TIP: float = 1.35            # a spear's tip is this far in front of its middle

var drops: Drops
var _shown: Dictionary = {}        # number -> Node3D


func setup(p_drops: Drops) -> void:
	drops = p_drops


func _process(_delta: float) -> void:
	if drops == null:
		return
	for n: int in drops.flying:
		var f: Dictionary = drops.flying[n]
		_place(n, f.item, f.pos, f.vel.normalized())
	for n: int in drops.lying:
		var d: Dictionary = drops.lying[n]
		if not _shown.has(n) or _shown[n].get_meta("at") != d.pos:
			_place(n, d.item, d.pos, d.dir)
	for n: int in _shown.keys():
		if not drops.flying.has(n) and not drops.lying.has(n):
			_shown[n].queue_free()
			_shown.erase(n)


func _place(n: int, item: String, pos: Vector3, way: Vector3) -> void:
	if not _shown.has(n):
		var node: Node3D = ItemModels.held(item, Color(str(drops.session.life.items[item].color)))
		add_child(node)
		_shown[n] = node
	_shown[n].set_meta("at", pos)
	_shown[n].global_transform = Transform3D(PlanetWorld.turn_to(Vector3.UP, way), pos - way * TIP)
