extends SceneTree
## Measures the movements of Tenontosaurus: sliding feet, feet in or above the ground, a shaking head, the beak while grazing, stretched skin.
## usage: godot --headless --path engine/godot -s dev/tenontosaurus_check.gd

const A: Dictionary = {"stand": [0.0, TenontosaurusRig.Act.NONE], "graze": [0.0, TenontosaurusRig.Act.GRAZE], "walk": [1.2, TenontosaurusRig.Act.NONE], "trot": [2.4, TenontosaurusRig.Act.NONE], "run": [6.5, TenontosaurusRig.Act.NONE],
	"alert": [0.0, TenontosaurusRig.Act.ALERT], "swipe": [0.0, TenontosaurusRig.Act.SWIPE], "dead": [0.0, TenontosaurusRig.Act.DEAD]}

var bad: int = 0
var lowest: float = 0.0                 # of the skin, set by _stretch


func _initialize() -> void:
	await process_frame
	for move: String in A:
		var rig: TenontosaurusRig = TenontosaurusRig.new()
		rig.setup(0)
		root.add_child(rig)
		var speed: float = A[move][0]
		var dt: float = 1.0 / 60.0
		var was: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		var stood: Array[bool] = [false, false, false, false]
		var slide: float = 0.0
		var low: float = 0.0
		var high: float = 0.0
		var beak_low: float = 9.0
		var beak_high: float = -9.0
		var tail: float = 0.0
		for frame: int in 420:
			rig.animate(dt, speed, A[move][1])
			if frame < 200 and move != "swipe":
				continue
			for i: int in 4:
				var at: Vector3 = rig.foot(i)
				var stands: bool = rig.stands(i) or speed == 0.0
				# On the ground a foot moves backward exactly as fast as the animal goes forward.
				if stands and stood[i] and move != "dead":
					var heel_up: bool = rig.LEGS[i].hind == false or true
					slide = maxf(slide, absf((at.z - was[i].z) / dt - speed)) if heel_up else slide
					low = minf(low, at.y - rig.foot_at_rest(i))
					high = maxf(high, at.y - rig.foot_at_rest(i))
				was[i] = at
				stood[i] = stands
			beak_low = minf(beak_low, rig.beak().y)
			beak_high = maxf(beak_high, rig.beak().y)
			tail = maxf(tail, absf((rig.model.transform * rig.spot("tail4", Vector3(0, 0, 0.7))).x))
		var ok: bool = move == "dead" or (slide < 0.25 + speed * 0.12 and low > -0.05 and high < 0.06)
		if move == "graze":
			ok = ok and beak_low > -0.03 and beak_low < 0.20
		bad += int(not ok)
		var pulled: float = _stretch(rig)
		if absf(lowest) > 0.07:
			ok = false
			bad += 1
		print("  %s %-6s feet slide %.2f m/s, height %+.0f to %+.0f mm, beak %.2f to %.2f m, tail tip up to %.2f m aside, stretch %.1f times, lowest skin %+.2f m" % ["ok  " if ok else "FAIL", move, slide, low * 1000.0, high * 1000.0, beak_low, beak_high, tail, pulled, lowest])
		rig.free()
	print("TENONTOSAURUS %s" % ("ALL GOOD" if bad == 0 else "PROBLEMS"))
	quit(bad)


## The longest edge compared with how long it was made, leaving out the worst thousandth.
func _stretch(rig: BoneRig) -> float:
	var shown: MeshInstance3D = rig.model.find_children("*", "MeshInstance3D", true, false)[0]
	var a: Array = shown.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var per: int = bones.size() / points.size()
	var turns: Array[Transform3D] = []
	for b: int in shown.skin.get_bind_count():
		var bone: int = shown.skin.get_bind_bone(b)
		if bone < 0:
			bone = rig.skeleton.find_bone(shown.skin.get_bind_name(b))
		turns.append(rig.skeleton.get_bone_global_pose(bone) * shown.skin.get_bind_pose(b))
	var at: PackedVector3Array = []
	at.resize(points.size())
	for p: int in points.size():
		var v: Vector3 = Vector3.ZERO
		for k: int in per:
			if weights[p * per + k] > 0.0:
				v += turns[bones[p * per + k]] * points[p] * weights[p * per + k]
		at[p] = v
	lowest = INF
	for v: Vector3 in at:
		lowest = minf(lowest, (rig.model.transform * v).y)
	var all: PackedFloat32Array = []
	for i: int in range(0, index.size(), 3):
		var was: float = points[index[i]].distance_to(points[index[i + 1]])
		if was > 0.004:
			all.append(at[index[i]].distance_to(at[index[i + 1]]) / was)
	all.sort()
	return all[int(all.size() * 0.999)]
