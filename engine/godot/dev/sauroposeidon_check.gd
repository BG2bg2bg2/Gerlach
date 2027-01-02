extends SceneTree
## Measures the movements of Sauroposeidon: sliding feet, feet in or above the ground, how many feet stand, the head while eating, stretched skin, and all of it on slopes and in turns.
## usage: godot --headless --path engine/godot -s dev/sauroposeidon_check.gd

const R: GDScript = preload("res://world/sauroposeidon_rig.gd")
const DT: float = 1.0 / 60.0
# speed, what it does, slope of the ground ahead and to the right, turning in radians per second
const A: Dictionary = {"stand": [0.0, R.Act.NONE, 0.0, 0.0, 0.0], "high": [0.0, R.Act.HIGH, 0.0, 0.0, 0.0], "low": [0.0, R.Act.LOW, 0.0, 0.0, 0.0], "walk": [1.3, R.Act.NONE, 0.0, 0.0, 0.0], "run": [4.5, R.Act.NONE, 0.0, 0.0, 0.0],
	"alert": [0.0, R.Act.ALERT, 0.0, 0.0, 0.0], "swipe": [0.0, R.Act.SWIPE, 0.0, 0.0, 0.0], "dead": [0.0, R.Act.DEAD, 0.0, 0.0, 0.0],
	"uphill": [1.3, R.Act.NONE, 0.36, 0.0, 0.0], "downhill": [1.3, R.Act.NONE, -0.36, 0.0, 0.0], "across": [1.3, R.Act.NONE, 0.0, 0.27, 0.0], "run up": [4.5, R.Act.NONE, 0.27, 0.1, 0.0], "low up": [0.0, R.Act.LOW, 0.2, 0.0, 0.0],
	"turn": [1.3, R.Act.NONE, 0.0, 0.0, 0.3], "turn on": [0.0, R.Act.NONE, 0.0, 0.0, 0.3], "dead up": [0.0, R.Act.DEAD, 0.2, 0.0, 0.0]}


## Flat sloping ground without a planet.
class Hill extends PlanetWorld:
	var ahead: float = 0.0
	var right: float = 0.0
	func place_on(pos: Vector3) -> Vector3:
		return Vector3(pos.x, -pos.z * ahead + pos.x * right, pos.z)
	func ground_under(pos: Vector3, above: float, below: float) -> Vector3:
		var g: Vector3 = place_on(pos)
		return g if absf(g.y - pos.y) < (above if g.y > pos.y else below) else Vector3.INF
	func up_at(_pos: Vector3) -> Vector3:
		return Vector3.UP


var bad: int = 0
var lowest: float = 0.0                 # how far the skin is above the ground, set by _stretch
var deepest: int = 0
var tightest: String = ""              # where the skin is stretched most
var by_bone: Dictionary = {}            # the lowest skin of every joint


func _initialize() -> void:
	await process_frame
	var hill: Hill = Hill.new()
	hill.kind = "round"
	for size: float in [1.0, 0.4]:
		print("size %.1f" % size)
		for move: String in A:
			_try(move, hill, size)
	hill.free()
	print("SAUROPOSEIDON %s" % ("ALL GOOD" if bad == 0 else "PROBLEMS"))
	quit(bad)


func _try(move: String, hill: Hill, size: float) -> void:
	var rig: SauroposeidonRig = R.new()
	rig.setup(1 if size == 1.0 else 0)
	rig.model.scale *= size             # as CreatureViews does for young ones
	root.add_child(rig)
	rig.world = hill
	hill.ahead = A[move][2]
	hill.right = A[move][3]
	var speed: float = A[move][0]
	var was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var stood: Array[bool] = [false, false, false, false]
	var slide: float = 0.0
	var low: float = 0.0
	var high: float = 0.0
	var fewest: int = 4
	var standing: float = 0.0
	var count: int = 0
	var nose_low: float = INF
	var nose_high: float = -INF
	var tail: float = 0.0
	var skin: float = INF
	var pulled: float = 0.0
	var steps: Array[int] = [0]
	rig.stepped.connect(func(_strength: float) -> void: steps[0] += 1)
	var frames: int = 1500 if move.begins_with("low") else 720
	for frame: int in frames:
		rig.rotate_y(float(A[move][4]) * DT)
		rig.position = hill.place_on(rig.position - rig.basis.z * speed * DT)
		rig.move(DT, speed, A[move][1])
		if frame < frames - 420 and move != "swipe":
			continue
		var down: int = 0
		for i: int in 4:
			var at: Vector3 = rig.transform * rig.foot(i)
			var stands: bool = rig.stands(i)
			down += int(stands)
			# A foot on the ground stays at its place in the world.
			if stands and stood[i] and not move.begins_with("dead"):
				slide = maxf(slide, ((at - was[i]) * Vector3(1, 0, 1)).length() / DT)
				low = minf(low, at.y - hill.place_on(at).y)
				high = maxf(high, at.y - hill.place_on(at).y)
			was[i] = at
			stood[i] = stands
		fewest = mini(fewest, down)
		standing += down
		count += 1
		var nose: Vector3 = rig.transform * rig.snout()
		nose_low = minf(nose_low, nose.y - hill.place_on(nose).y)
		nose_high = maxf(nose_high, nose.y - hill.place_on(nose).y)
		tail = maxf(tail, absf((rig.model.transform * rig.spot("tail6", Vector3(0, 0, 1.5))).x))
		if frame % 60 == 59 or (move == "swipe" and frame % 15 == 14 and frame < 120):
			pulled = maxf(pulled, _stretch(rig, hill))
			skin = minf(skin, lowest)
	var why: Array[String] = []
	if not move.begins_with("dead"):
		if slide > 0.10 + speed * 0.05:
			why.append("slides")
		if low < -0.06 or high > 0.08:
			why.append("feet off the ground")
		if fewest < 2 or (speed > 0.0 and speed < 2.0 and standing / count < 2.8):
			why.append("too few feet")
		if speed == 0.0 and float(A[move][4]) == 0.0 and fewest < 4:
			why.append("does not stand still")
	if move.begins_with("low") and (nose_low < 0.15 * size or nose_high > 1.7 * size):
		why.append("head not at the plants")
	# On a slope the flat soles of such feet cut a little into the ground.
	if skin < -0.14 - 0.25 * absf(float(A[move][2])) or skin > 0.14:
		why.append("skin in or above the ground")
	# Running up a slope opens the groin a little more.
	if pulled > (2.6 if move == "run up" else 2.4):
		why.append("stretched")
	bad += int(not why.is_empty())
	print("  %s %-8s feet slide %.2f m/s, height %+.0f to %+.0f mm, standing %d to 4, %.1f on average, %d steps, snout %.1f to %.1f m, tail tip up to %.1f m aside, stretch %.1f times (most %s), lowest skin %+.2f m (%s)  %s" % ["ok  " if why.is_empty() else "FAIL", move, slide, low * 1000.0, high * 1000.0, fewest, standing / count, steps[0], nose_low, nose_high, tail, pulled, tightest, skin, rig.skeleton.get_bone_name(deepest), ", ".join(why)])
	if move.begins_with("dead"):
		print("       lying: ", ", ".join(by_bone.keys().map(func(b: String) -> String: return "%s %+.2f" % [b, by_bone[b]])))
	rig.free()


## The longest edge compared with how long it was made, leaving out the worst thousandth. Also finds the lowest skin.
func _stretch(rig: BoneRig, hill: Hill) -> float:
	var shown: MeshInstance3D = rig.model.find_children("*", "MeshInstance3D", true, false)[0]
	var a: Array = shown.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var per: int = bones.size() / points.size()
	var turns: Array[Transform3D] = []
	var real: Array[int] = []
	for b: int in shown.skin.get_bind_count():
		var bone: int = shown.skin.get_bind_bone(b)
		if bone < 0:
			bone = rig.skeleton.find_bone(shown.skin.get_bind_name(b))
		real.append(bone)
		turns.append(rig.skeleton.get_bone_global_pose(bone) * shown.skin.get_bind_pose(b))
	var at: PackedVector3Array = []
	at.resize(points.size())
	lowest = INF
	by_bone.clear()
	var whole: Transform3D = rig.transform * rig.model.transform
	for p: int in points.size():
		var v: Vector3 = Vector3.ZERO
		for k: int in per:
			if weights[p * per + k] > 0.0:
				v += turns[bones[p * per + k]] * points[p] * weights[p * per + k]
		at[p] = v
		var w: Vector3 = whole * v
		var over: float = w.y - hill.place_on(w).y
		var bone: String = rig.skeleton.get_bone_name(real[bones[p * per]])
		by_bone[bone] = minf(by_bone.get(bone, INF), over)
		if over < lowest:
			lowest = over
			deepest = real[bones[p * per]]
	var all: PackedFloat32Array = []
	var most: float = 0.0
	for i: int in range(0, index.size(), 3):
		var was: float = points[index[i]].distance_to(points[index[i + 1]])
		if was > 0.02:
			var times: float = at[index[i]].distance_to(at[index[i + 1]]) / was
			all.append(times)
			if times > most:
				most = times
				tightest = "%s %.1f at %s" % [rig.skeleton.get_bone_name(real[bones[index[i] * per]]), times, points[index[i]].snappedf(0.1)]
	all.sort()
	return all[int(all.size() * 0.999)]
