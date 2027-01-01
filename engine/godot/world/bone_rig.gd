class_name BoneRig
extends Node3D
## A model with joints, moved by code. Bodies and dinosaurs build on this.
## Every joint starts unturned, so a turn of zero is the pose the model was made in.

static var _scenes: Dictionary = {}     # kept, so that a new body does not cause a hitch

var skeleton: Skeleton3D
var model: Node3D
var world: PlanetWorld                  # when set, each foot feels the ground below it
var lifts: Array[float] = [0.0, 0.0]    # how much higher the ground is under each foot than under the lower one
var foot_reach: float = 0.32             # the highest step between the two feet
var sink: float = 0.0                   # how far the lower foot has to reach down
var _feel: float = 0.0
var _heights: Array[float] = [0.0, 0.0]
var _bones: Dictionary = {}             # name -> index


static func scene(file: String) -> PackedScene:
	if not _scenes.has(file):
		_scenes[file] = load("res://art/models/%s.glb" % file)
	return _scenes[file]


static func clear() -> void:
	_scenes.clear()


func use_model(file: String, seen_from: float) -> void:
	if model != null:
		model.free()
	model = scene(file).instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_bones.clear()
	for i: int in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(i)] = i
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = seen_from
		# Feathers carry their color in their points. The importer does not switch that on.
		for i: int in m.mesh.get_surface_count():
			if m.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				m.mesh.surface_get_material(i).vertex_color_use_as_albedo = true
		# The mesh leaves its first box when it moves.
		m.extra_cull_margin = 1.0


func turn(bone: String, by: Vector3) -> void:
	skeleton.set_bone_pose_rotation(_bones[bone], Quaternion.from_euler(by))


func turn_to(bone: String, by: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(_bones[bone], by)


## Where a joint is in the pose the model was made in.
func rest(bone: String) -> Vector3:
	return skeleton.get_bone_global_rest(_bones[bone]).origin


## Where a point near a joint is now, in the space of the model.
func spot(bone: String, offset: Vector3) -> Vector3:
	return skeleton.get_bone_global_pose(_bones[bone]) * offset


## Measures the ground under both feet, given as places in the space of the parent. Call it every frame.
func feel_ground(delta: float, feet: Array[Vector3], on: bool) -> void:
	_feel -= delta
	if _feel <= 0.0:
		_feel = 0.06
		for i: int in 2:
			_heights[i] = 0.0
			if on and world != null and is_inside_tree() and world.kind == "round":
				var at: Vector3 = get_parent_node_3d().global_transform * feet[i]
				var ground: Vector3 = world.ground_under(at, foot_reach * 1.4, foot_reach * 1.4)
				if ground.is_finite():
					_heights[i] = clampf((ground - at).dot(world.up_at(at)), -foot_reach, foot_reach)
	var low: float = minf(_heights[0], _heights[1])
	var t: float = clampf(delta * 14.0, 0.0, 1.0)
	sink = lerpf(sink, low, t)
	for i: int in 2:
		lifts[i] = lerpf(lifts[i], _heights[i] - low, t)


## How far to bend a leg to lift its foot this high: the hip by this much, the knee back by twice that.
static func bend_for(lift: float, bone_length: float) -> float:
	return acos(clampf(1.0 - lift / (2.0 * bone_length), 0.2, 1.0))
