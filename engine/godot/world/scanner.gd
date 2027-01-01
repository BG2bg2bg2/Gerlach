class_name Scanner
extends Node3D
## Looks for ore around the player and marks it through the ground. See spec/scanner.md.

signal done(deposits: int)

const STEP: float = 4.0
const SHOW_SECONDS: float = 60.0
const CLOSEST: int = 6             # marks when looking for one ore
const BIGGEST: int = 4             # extra marks for the biggest deposits
const PER_ORE: int = 2             # marks for each ore when looking for all of them
const BIG: int = 150               # grid points
const TRIES: int = 60              # points to check in one deposit before giving up on it
const WAVE_SPEED: float = 110.0    # metres per second, just for the look of it

var session: Session
var player: Player
var marks: Array = []              # {pos, ore, node, label, left}
var scanning: bool = false
var _origin: Vector3
var _far: float = 0.0
var _wave: float = 0.0
var wanted: String = ""            # the ore of the last scan, "" for all
var _task: int = -1                # the search runs on another thread
var _found: Array = []             # {ore, points, near}, closest first; written by that thread
var _ball: MeshInstance3D


func setup(p_session: Session, p_player: Player) -> void:
	session = p_session
	player = p_player
	_ball = MeshInstance3D.new()
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	_ball.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.85, 0.95, 0.12)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ball.material_override = mat
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.hide()
	add_child(_ball)


func scan(distance: float, ore: String = "") -> void:
	if scanning:
		return
	scanning = true
	wanted = ore
	_origin = player.global_position
	_far = distance
	_wave = 0.0
	_ball.global_position = _origin
	_ball.show()
	var ores: Array = [ore] if ore != "" else session.world.ores.keys()
	_task = WorkerThreadPool.add_task(_search.bind(_origin, distance, ores))


## Runs on a worker thread. It only reads the recipe of the planet, never the terrain itself.
func _search(origin: Vector3, distance: float, ores: Array) -> void:
	var world: PlanetWorld = session.world
	var n: int = floori(distance / STEP)
	var found: Array = []
	for ore: String in ores:
		var noise: ZN_FastNoiseLite = world._ore_noise[ore]
		var rarity: float = float(world.ores[ore].rarity)
		var hits: Dictionary = {}
		for x: int in range(-n, n + 1):
			for y: int in range(-n, n + 1):
				var side: int = n * n - x * x - y * y
				if side < 0:
					continue
				var tall: int = floori(sqrt(side))
				for z: int in range(-tall, tall + 1):
					var pos: Vector3 = origin + Vector3(x, y, z) * STEP
					if noise.get_noise_3dv(pos) > rarity and world.ore_at(pos, world.natural_height(pos) - world.altitude(pos)) == ore:
						hits[Vector3i(x, y, z)] = ore
		for g: Dictionary in OreGroups.group(hits):
			var near: int = 1 << 30
			for p: Vector3i in g.points:
				near = mini(near, p.length_squared())
			found.append({"ore": ore, "points": g.points, "near": near})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.near < b.near)
	_found = found


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Is this ore really there now, and not dug out or a cave?
func _real(pos: Vector3, ore: String) -> bool:
	var world: PlanetWorld = session.world
	var cell: Vector3i = Vector3i(pos.round())
	return world.tool.get_voxel_f(cell) < 0.0 and world.ground_names[world.ground_at(cell)] == ore


## Where to dig: the middle of a deposit, or the closest side of a big one. INF if nothing is left of it.
func _spot(deposit: Dictionary) -> Vector3:
	var points: Array = deposit.points.duplicate()
	var goal: Vector3i = Vector3i.ZERO if points.size() >= BIG else OreGroups.center_point(points)
	for i: int in mini(TRIES, points.size()):
		var best: int = 0
		var best_away: int = 1 << 30
		for k: int in points.size():
			var away: int = (points[k] - goal).length_squared()
			if away < best_away:
				best_away = away
				best = k
		var pos: Vector3 = _origin + Vector3(points[best]) * STEP
		if _real(pos, deposit.ore):
			return pos
		points.remove_at(best)
	return Vector3.INF


func _process(delta: float) -> void:
	if session == null:
		return
	if scanning:
		_wave = minf(_wave + WAVE_SPEED * delta, _far)
		_ball.scale = Vector3.ONE * maxf(_wave, 0.1)
		if _wave >= _far and WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_finish()
	for i: int in range(marks.size() - 1, -1, -1):
		var mark: Dictionary = marks[i]
		mark.left -= delta
		if mark.left <= 0.0 or session.world.tool.get_voxel_f(Vector3i(mark.pos.round())) >= 0.0:
			mark.node.queue_free()
			marks.remove_at(i)
		else:
			_describe(mark)


func _finish() -> void:
	scanning = false
	_ball.hide()
	for mark: Dictionary in marks:
		mark.node.queue_free()
	marks.clear()
	if wanted == "":
		for ore: String in session.world.ores:
			_mark_first(_found.filter(func(d: Dictionary) -> bool: return d.ore == ore), PER_ORE)
	else:
		_mark_first(_found, CLOSEST)
		_found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.points.size() > b.points.size())
		_mark_first(_found, BIGGEST)
	_found = []
	done.emit(marks.size())


## Marks the first few deposits of the list that are not marked yet and still have ore.
func _mark_first(deposits: Array, count: int) -> void:
	var left: int = count
	for d: Dictionary in deposits:
		if left == 0:
			return
		if d.has("used"):
			continue
		d.used = true
		var pos: Vector3 = _spot(d)
		if pos != Vector3.INF:
			_mark(pos, d.ore, d.points.size() >= BIG)
			left -= 1


func _mark(pos: Vector3, ore: String, big: bool) -> void:
	var color: Color = Color(str(session.life.items[session.world.grounds[ore].gives].color))
	var node: Node3D = Node3D.new()
	add_child(node)
	node.global_position = pos
	var label: Label3D = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0011
	label.outline_size = 10
	label.modulate = color.lightened(0.35)
	label.render_priority = 2
	node.add_child(label)
	var mark: Dictionary = {"pos": pos, "ore": ore, "node": node, "label": label, "left": SHOW_SECONDS, "big": big}
	marks.append(mark)
	_describe(mark)


func _describe(mark: Dictionary) -> void:
	var to: Vector3 = mark.pos - player.global_position
	var rise: int = roundi(to.dot(player.up_now()))
	var where: String = "level with you" if absi(rise) < 2 else "%d m %s" % [absi(rise), "up" if rise > 0 else "down"]
	mark.label.text = "%s\n%d m away, %s" % [("Big: " if mark.big else "") + str(session.world.grounds[mark.ore].name), roundi(to.length()), where]
