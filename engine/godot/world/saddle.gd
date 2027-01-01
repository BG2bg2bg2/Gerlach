class_name Saddle
extends RefCounted
## A leather saddle on the back of a tame. It hangs on the joint of the body, so it moves along.
## Where it goes is "saddle" in creatures.json, in metres on the standing model:
## at [0, top of the back, forward], middle (height of the middle of the body), half (half the width of the body), size.

const LEATHER: Color = Color("6b3f22")
const DARK: Color = Color("3a2415")
const TRIM: Color = Color("3fb6c9")
const NAME: String = "Saddle"


static func put_on(rig: BoneRig, fit: Dictionary) -> void:
	if fit.is_empty() or rig.skeleton.has_node(NAME):
		return
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	holder.name = NAME
	holder.bone_name = "body"
	rig.skeleton.add_child(holder)
	var root: Node3D = Node3D.new()
	var top: Vector3 = Vector3(fit.at[0], fit.at[1], fit.at[2])
	root.position = top - rig.rest("body")
	root.rotation.x = float(fit.get("tilt", 0.0))
	holder.add_child(root)
	var s: float = float(fit.size)
	var half: float = float(fit.half)
	var deep: float = top.y - float(fit.middle)
	# The blanket, the seat, its front and back, and the strap around the belly
	ItemModels.ball(root, Vector3(0, -deep * 0.34, 0), Vector3(half * 1.08, deep * 0.42, 0.36 * s), TRIM.darkened(0.45))
	ItemModels.ball(root, Vector3(0, -deep * 0.26, 0), Vector3(half * 0.98, deep * 0.42, 0.29 * s), LEATHER)
	ItemModels.ball(root, Vector3(0, 0.05 * s, 0.02 * s), Vector3(0.15 * s, 0.06 * s, 0.24 * s), LEATHER.lightened(0.10))
	ItemModels.ball(root, Vector3(0, 0.12 * s, 0.23 * s), Vector3(0.16 * s, 0.11 * s, 0.045 * s), DARK)
	ItemModels.ball(root, Vector3(0, 0.11 * s, -0.21 * s), Vector3(0.09 * s, 0.09 * s, 0.045 * s), DARK)
	ItemModels.rod(root, Vector3(0, 0.20 * s, -0.22 * s), Vector3(0, 0, PI * 0.5), 0.20 * s, 0.022 * s, TRIM)
	for z: float in [-0.13, 0.13]:
		var strap: TorusMesh = TorusMesh.new()
		strap.inner_radius = 0.97
		strap.outer_radius = 1.05
		strap.rings = 28
		strap.ring_segments = 6
		var m: MeshInstance3D = ItemModels._add(root, strap, Vector3(0, -deep, z * s), Vector3(PI * 0.5, 0, 0), DARK)
		m.scale = Vector3(half * 1.03, 0.55 * s, deep * 1.02)
	for side: float in [-1.0, 1.0]:
		ItemModels.rod(root, Vector3(side * half * 1.10, -deep * 0.85, 0), Vector3.ZERO, deep * 0.9, 0.016 * s, DARK)
		ItemModels.rod(root, Vector3(side * half * 1.12, -deep * 1.32, 0), Vector3(PI * 0.5, 0, 0), 0.15 * s, 0.022 * s, TRIM)
