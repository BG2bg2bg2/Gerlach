class_name SphereGrid
extends RefCounted
## A grid of roughly square cells on a ball: the six sides of a cube, pushed out.

var cells: int = 1                 # along each side of a cube face
var radius: float = 1.0


func _init(p_radius: float, cell_size: float) -> void:
	radius = p_radius
	cells = roundi(p_radius * PI * 0.5 / cell_size)


func cell_of(pos: Vector3) -> int:
	var a: Vector3 = pos.abs()
	var axis: int = 0 if a.x >= a.y and a.x >= a.z else (1 if a.y >= a.z else 2)
	var face: int = axis * 2 + int(pos[axis] < 0.0)
	var u: float = atan(pos[(axis + 1) % 3] / a[axis]) * 4.0 / PI
	var v: float = atan(pos[(axis + 2) % 3] / a[axis]) * 4.0 / PI
	var i: int = clampi(int((u + 1.0) * 0.5 * cells), 0, cells - 1)
	var j: int = clampi(int((v + 1.0) * 0.5 * cells), 0, cells - 1)
	return (face * cells + j) * cells + i


## Direction from the middle of the ball to a place on a face. Also works a little past the edge of a face.
func direction(face: int, i: float, j: float) -> Vector3:
	var axis: int = face / 2
	var d: Vector3 = Vector3.ZERO
	d[axis] = -1.0 if face % 2 == 1 else 1.0
	d[(axis + 1) % 3] = tan((i / cells * 2.0 - 1.0) * PI * 0.25)
	d[(axis + 2) % 3] = tan((j / cells * 2.0 - 1.0) * PI * 0.25)
	return d.normalized()


## Direction to a place in a cell; 0.5, 0.5 is its middle.
func inside(id: int, i: float, j: float) -> Vector3:
	return direction(id / (cells * cells), id % cells + i, (id / cells) % cells + j)


## All cells with their middle within this distance.
func near(pos: Vector3, distance: float) -> Array:
	var id: int = cell_of(pos)
	var face: int = id / (cells * cells)
	var i: int = id % cells
	var j: int = (id / cells) % cells
	var n: int = ceili(distance * cells / (radius * PI * 0.5) * 1.25) + 1
	var found: Dictionary = {}
	for dj: int in range(-n, n + 1):
		for di: int in range(-n, n + 1):
			var middle: Vector3 = direction(face, i + di + 0.5, j + dj + 0.5) * pos.length()
			if middle.distance_to(pos) < distance:
				found[cell_of(middle)] = true
	return found.keys()
