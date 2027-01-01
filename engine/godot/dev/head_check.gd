extends SceneTree
## Measures how much the head of a raptor shakes while it walks, with places that only change 20 times a second like in the game.
## usage: godot --headless --path engine/godot -s dev/head_check.gd [-- old]     "old" moves it the way version 16 did


func _initialize() -> void:
	await process_frame
	var old: bool = "old" in OS.get_cmdline_user_args()
	var worst: float = 0.0
	for fps: float in [120.0, 60.0, 30.0]:
		for speed: float in [1.0, 1.8, 4.0, 7.8]:
			var rig: RaptorRig = RaptorRig.new()
			rig.setup(0)
			root.add_child(rig)
			var follow: Follower = Follower.new()
			var dt: float = 1.0 / fps
			var clock: float = 0.0
			var at: Vector3 = Vector3.ZERO
			var highs: PackedFloat64Array = []
			var nods: PackedFloat64Array = []
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = 5
			for frame: int in int(8.0 * fps):
				# Frames are never exactly equally long.
				var d: float = dt * rng.randf_range(0.8, 1.2)
				clock += d
				while clock >= 0.05:
					clock -= 0.05
					at.z -= speed * 0.05
					at.y = 0.10 * sin(at.z * 0.8) + rng.randf_range(-0.01, 0.01)
				var goal: Transform3D = Transform3D(Basis.IDENTITY, at)
				if old:
					var was: Vector3 = rig.global_position
					rig.global_transform = rig.global_transform.interpolate_with(goal, clampf(d * 13.0, 0.0, 1.0)).orthonormalized()
					rig.animate(d, was.distance_to(rig.global_position) / d, Creatures.IDLE if speed < 5.0 else Creatures.CHASE)
				else:
					follow.move(rig, goal, d)
					rig.animate(d, follow.speed, Creatures.IDLE if speed < 5.0 else Creatures.CHASE)
				if frame > int(2.0 * fps):
					var head: Transform3D = rig.global_transform * rig.model.transform * rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("head"))
					highs.append((head * Vector3(0, 0, -0.45)).y)
					nods.append(rad_to_deg(asin(clampf(-head.basis.z.y, -1.0, 1.0))))
			var shake: float = _shake(highs, fps) * 1000.0
			var nod: float = _shake(nods, fps)
			worst = maxf(worst, maxf(shake / (1.5 + speed * 0.9), nod / 0.05))
			print("  %3d FPS, %.1f m/s: snout shakes %5.2f mm, head shakes %.3f degrees, slow bob %3.0f mm" % [fps, speed, shake, nod, _span(highs) * 1000.0])
			rig.free()
	print("HEAD %s" % ("ALL GOOD" if worst < 1.0 else "SHAKES"))
	quit(0 if worst < 1.0 else 1)


## The quick part only: how far each value is from the average of the 0.12 s around it.
func _shake(v: PackedFloat64Array, fps: float) -> float:
	var half: int = maxi(1, int(0.06 * fps))
	var sum: float = 0.0
	for i: int in range(half, v.size() - half):
		var mean: float = 0.0
		for k: int in range(-half, half + 1):
			mean += v[i + k]
		sum += pow(v[i] - mean / (half * 2 + 1), 2.0)
	return sqrt(sum / (v.size() - half * 2))


func _span(v: PackedFloat64Array) -> float:
	var low: float = INF
	var high: float = -INF
	for x: float in v:
		low = minf(low, x)
		high = maxf(high, x)
	return high - low
