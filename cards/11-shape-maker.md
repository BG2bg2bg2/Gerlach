TASK: Write a Godot 4.7 typed GDScript helper that collects triangles and turns them into one mesh.
FILE TO WRITE: world/shape_maker.gd

RULES:
- First lines: `class_name ShapeMaker` then `extends RefCounted`
- Member arrays: points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, uv2s: PackedVector2Array. No index array: every triangle adds 3 entries to each.
- IMPORTANT, front faces: Godot draws a triangle a, b, c as a front face when (b - a).cross(c - a) points AWAY from the viewer. So a triangle whose outside is direction n must satisfy (b - a).cross(c - a).dot(n) < 0.
- func corner(p: Vector3, n: Vector3, c: Color, uv: Vector2, uv2: Vector2) -> void: appends one entry to each array.
- func face(a: Array, b: Array, c: Array, out: Vector3) -> void: each argument is [position, normal, color, uv, uv2]. Calls corner for the three, in the order that makes `out` the front side (swap b and c if (b - a).cross(c - a).dot(out) > 0).
- func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, low: Color, high: Color, uv_around: float) -> void:
  A round tube along the path, open at both ends. Ring k is centred on path[k] with radius radii[k]. The ring lies across the direction of the path at that point (difference of neighbouring points). To avoid twisting, make the first side vector from any vector not parallel to the direction, and for the next rings project the previous side vector on the new ring plane and normalize.
  Normal = from the centre outward. Color = low.lerp(high, k / (rings - 1)), including alpha. uv = (uv_around * s / sides, length along the path in metres). uv2 = Vector2.ZERO. Two triangles per side and section, using s and s + 1 without wrapping the uv.
- func leaf(root: Vector3, tip: Vector3, side: Vector3, width: float, normal: Vector3, dark: Color, light: Color) -> void:
  A flat diamond: root, left = root.lerp(tip, 0.4) - side * width * 0.5, right = root.lerp(tip, 0.4) + side * width * 0.5, tip. Two triangles (root, left, tip) and (root, tip, right) made with face(..., normal). All four corners use `normal`. Color: dark at the root, dark.lerp(light, 0.5) at left and right, light at the tip (alpha is interpolated the same way). uv = Vector2.ZERO, uv2 = Vector2(1, 0).
- func commit() -> ArrayMesh: builds one surface with Mesh.ARRAY_VERTEX, ARRAY_NORMAL, ARRAY_COLOR, ARRAY_TEX_UV, ARRAY_TEX_UV2, Mesh.PRIMITIVE_TRIANGLES.
- static func ball(levels: int) -> Array: a unit icosphere as [PackedVector3Array corners, PackedInt32Array triangles]. levels 0 = 12 corners and 20 triangles; every level splits each triangle in 4 and shares the middle points (use a Dictionary keyed by Vector2i(min index, max index)). All corners have length 1. Any winding is fine.
- Use explicit types everywhere, never := . Use PackedVector3Array and so on, not plain arrays, for the member arrays.

MUST NOT: print, use nodes, load files, use SurfaceTool.
OUTPUT: the full file only.
