class_name MeshMerge
extends RefCounted
## Turns many small colored pieces into one mesh, which is far cheaper to draw.

static var _material: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.92
	return _material


## Lets go of the shared material when the world closes.
static func clear() -> void:
	_material = null


## One mesh out of all these nodes and everything below them. Null if they contain no meshes.
static func join(nodes: Array[Node3D]) -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colors: PackedColorArray = PackedColorArray()
	for node: Node3D in nodes:
		_collect(node, Transform3D.IDENTITY, points, normals, colors)
	if points.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _collect(node: Node3D, above: Transform3D, points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray) -> void:
	var t: Transform3D = above * node.transform
	if node is MeshInstance3D:
		var a: Array = node.mesh.surface_get_arrays(0)
		var order: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(a[Mesh.ARRAY_VERTEX].size()))
		var turned: Basis = t.basis.inverse().transposed()
		var plain: Color = node.material_override.albedo_color if node.material_override != null else Color.WHITE
		for i: int in order:
			points.append(t * a[Mesh.ARRAY_VERTEX][i])
			normals.append((turned * a[Mesh.ARRAY_NORMAL][i]).normalized())
			colors.append(a[Mesh.ARRAY_COLOR][i] if a[Mesh.ARRAY_COLOR] != null else plain)
	for child: Node in node.get_children():
		_collect(child, t, points, normals, colors)
