extends SceneTree
## Measures how far the skin between an arm and the body stretches through whole movements. Fails if a hand is stuck.
## usage: godot --headless --path engine/godot -s dev/stretch_check.gd -- man|woman [OTHER.glb]

const MOVES: Dictionary = {"stand": [0.0, 0], "walk": [3.0, 0], "run": [8.0, 0], "crouch": [2.0, Player.FLAG_CROUCH], "jump": [3.0, Player.FLAG_AIR], "swim": [2.5, Player.FLAG_SWIM],
	"crawl": [1.2, Player.FLAG_LIE], "aim": [0.0, Player.FLAG_AIM], "work": [0.0, Player.FLAG_WORK], "dead": [0.0, Player.FLAG_DEAD]}


func _initialize() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var rig: BodyRig = BodyRig.new()
	rig.setup(1, args[0] == "woman")
	root.add_child(rig)
	var from: Node = rig.model
	if args.size() > 1:
		var doc: GLTFDocument = GLTFDocument.new()
		var state: GLTFState = GLTFState.new()
		doc.append_from_file(args[1], state)
		from = doc.generate_scene(state)
	var shown: MeshInstance3D = from.find_children("*", "MeshInstance3D", true, false)[0]
	for m: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		if m.skin != null:
			shown = m
	var a: Array = shown.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var per: int = bones.size() / points.size()
	var elbow: float = rig.rest("fore_r").y
	# Only skin below the elbow counts; the armpit has to stretch.
	var edges: PackedInt32Array = []
	for i: int in range(0, index.size(), 3):
		for k: int in 3:
			var p: int = index[i + k]
			var q: int = index[i + (k + 1) % 3]
			if points[p].y < elbow and points[q].y < elbow and points[p].y > 0.55 * elbow and absf(points[p].x) > 0.1:
				edges.append(p)
				edges.append(q)
	var worst: float = 0.0
	for move: String in MOVES:
		var most: float = 0.0
		var side: String = ""
		for step: int in 90:
			rig.animate(0.02, MOVES[move][0], MOVES[move][1], 0.0)
			if step % 5 != 0:
				continue
			var turns: Array[Transform3D] = []
			for b: int in shown.skin.get_bind_count():
				var bone: int = shown.skin.get_bind_bone(b)
				if bone < 0:
					bone = rig.skeleton.find_bone(shown.skin.get_bind_name(b))
				turns.append(rig.skeleton.get_bone_global_pose(bone) * shown.skin.get_bind_pose(b))
			var at: PackedVector3Array = []
			at.resize(points.size())
			for e: int in edges:
				var v: Vector3 = Vector3.ZERO
				for k: int in per:
					if weights[e * per + k] > 0.0:
						v += turns[bones[e * per + k]] * points[e] * weights[e * per + k]
				at[e] = v
			for i: int in range(0, edges.size(), 2):
				var more: float = at[edges[i]].distance_to(at[edges[i + 1]]) - points[edges[i]].distance_to(points[edges[i + 1]])
				if more > most:
					most = more
					side = "%s %s" % ["left" if points[edges[i]].x < 0.0 else "right", points[edges[i]].snappedf(0.01)]
		worst = maxf(worst, most)
		print("  %-7s longest stretch %5.1f cm  %s" % [move, most * 100.0, side])
	print("STRETCH %s %s: %.1f cm" % [args[0], "ALL GOOD" if worst < 0.04 else "PROBLEM", worst * 100.0])
	quit(0 if worst < 0.04 else 1)
