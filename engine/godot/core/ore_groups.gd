class_name OreGroups
extends RefCounted
## Groups neighbouring grid points of the same ore type.
##
## Pure code helper: no nodes, no signals, no file access.
## The input dictionary is only ever read, never modified.


## Groups the given points.
##
## points: Dictionary mapping Vector3i -> String (ore name).
## Returns an Array of Dictionaries {"ore": String, "points": Array[Vector3i]},
## one entry per connected group. Two points belong to the same group when they
## carry the same ore name and touch, including diagonally (x, y and z each
## differ by at most 1), directly or through other points of that group.
static func group(points: Dictionary) -> Array:
	var groups: Array = []
	var visited: Dictionary = {}
	var keys: Array = points.keys()

	for index: int in range(keys.size()):
		var start: Vector3i = keys[index]
		if visited.has(start):
			continue

		var ore: String = str(points[start])
		var cluster: Array = []
		var stack: Array = [start]
		visited[start] = true

		while not stack.is_empty():
			var current: Vector3i = stack.pop_back()
			cluster.append(current)

			for dx: int in range(-1, 2):
				for dy: int in range(-1, 2):
					for dz: int in range(-1, 2):
						if dx == 0 and dy == 0 and dz == 0:
							continue
						var neighbour: Vector3i = current + Vector3i(dx, dy, dz)
						if not points.has(neighbour):
							continue
						if visited.has(neighbour):
							continue
						if str(points[neighbour]) != ore:
							continue
						visited[neighbour] = true
						stack.append(neighbour)

		groups.append({"ore": ore, "points": cluster})

	return groups


## Returns the point of the group that lies closest to the average of all its
## points. Ties are broken by the first point encountered.
static func center_point(points: Array) -> Vector3i:
	if points.is_empty():
		return Vector3i.ZERO

	var total: Vector3 = Vector3.ZERO
	for index: int in range(points.size()):
		var point: Vector3i = points[index]
		total += Vector3(float(point.x), float(point.y), float(point.z))

	var average: Vector3 = total / float(points.size())

	var best: Vector3i = points[0]
	var best_distance: float = INF
	for index: int in range(points.size()):
		var candidate: Vector3i = points[index]
		var distance: float = average.distance_squared_to(
			Vector3(float(candidate.x), float(candidate.y), float(candidate.z))
		)
		if distance < best_distance:
			best_distance = distance
			best = candidate

	return best
