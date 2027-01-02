class_name BuildRules
extends RefCounted
## Snap-together building without graphics: where parts may go and what holds them up. See spec/building.md.
## A base is a grid that lies flat on the planet where its first floor was placed. Parts live on that grid:
## floors and roofs fill a cell, walls and doorways stand on the edge between two cells.

const CELL: float = 3.0           # metres across one floor
const HIGH: float = 3.0           # metres from one level to the next
const FLOOR_THICK: float = 0.25
const ROOF_THICK: float = 0.2
const WALL_THICK: float = 0.2
const DOOR_WIDE: float = 1.3
const DOOR_HIGH: float = 2.3
const SKIRT: float = 1.6          # how far a floor on the ground reaches down, so that slopes leave no gap
const LEVELS: int = 4             # floors on top of each other
const CELLS: int = 12             # a base reaches this many cells from its first floor, in every direction
const MOST_PARTS: int = 300       # in one base

const REFUSALS: Dictionary = {
	"no_room": "Something is already there",
	"no_support": "Nothing holds it up",
	"holds_up": "Other parts rest on it",
	"too_many": "This base cannot get bigger",
	"too_big": "Too far from the rest of the base",
	"unknown": "That part does not exist",
}


## The name of the place a part takes on the grid. Two parts can never share one.
static func key(p: Dictionary) -> String:
	if _slot(p) == "wall":
		return "w,%d,%d,%d,%d" % [int(p.x), int(p.y), int(p.z), int(p.side)]
	return "f,%d,%d,%d" % [int(p.x), int(p.y), int(p.z)]


static func _slot(p: Dictionary) -> String:
	return "wall" if int(p.get("side", -1)) >= 0 else "floor"


## Where a part sits in the base. Floors: the middle of the cell at the height of its level.
## Walls: side 0 is the edge toward -z of cell x, z, running along x. Side 1 is the edge toward -x, running along z.
static func place_of(p: Dictionary) -> Transform3D:
	var at: Vector3 = Vector3(int(p.x) * CELL, int(p.y) * HIGH, int(p.z) * CELL)
	if _slot(p) == "floor":
		return Transform3D(Basis.IDENTITY, at)
	if int(p.side) == 0:
		return Transform3D(Basis.IDENTITY, at + Vector3(0, 0, -CELL * 0.5))
	return Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(-CELL * 0.5, 0, 0))


## The boxes a part is made of, in its own space: [middle, size, surface]. Used for drawing and for collisions.
static func boxes(shape: String, grounded: bool = false) -> Array:
	match shape:
		"floor":
			var out: Array = [[Vector3(0, -FLOOR_THICK * 0.5, 0), Vector3(CELL, FLOOR_THICK, CELL), "main"]]
			if grounded:
				out.append([Vector3(0, -FLOOR_THICK - SKIRT * 0.5, 0), Vector3(CELL - 0.2, SKIRT, CELL - 0.2), "skirt"])
			return out
		"roof":
			return [[Vector3(0, ROOF_THICK * 0.5, 0), Vector3(CELL, ROOF_THICK, CELL), "main"]]
		"wall":
			return [[Vector3(0, HIGH * 0.5, 0), Vector3(CELL, HIGH, WALL_THICK), "main"]]
		"doorway":
			var side: float = (CELL - DOOR_WIDE) * 0.5
			return [
				[Vector3(-(CELL - side) * 0.5, HIGH * 0.5, 0), Vector3(side, HIGH, WALL_THICK), "main"],
				[Vector3((CELL - side) * 0.5, HIGH * 0.5, 0), Vector3(side, HIGH, WALL_THICK), "main"],
				[Vector3(0, (DOOR_HIGH + HIGH) * 0.5, 0), Vector3(DOOR_WIDE, HIGH - DOOR_HIGH, WALL_THICK), "main"],
			]
	return []


## The middle of the space a part fills, in base space. Used to sort snap places and to test for ground.
static func middle(p: Dictionary) -> Vector3:
	var t: Transform3D = place_of(p)
	return t.origin + Vector3(0, HIGH * 0.5 if _slot(p) == "wall" else 0.0, 0)


## The two cells a wall stands between.
static func wall_cells(p: Dictionary) -> Array[Vector2i]:
	var x: int = int(p.x)
	var z: int = int(p.z)
	if int(p.side) == 0:
		return [Vector2i(x, z), Vector2i(x, z - 1)]
	return [Vector2i(x, z), Vector2i(x - 1, z)]


## The four walls around a cell, as [x, z, side].
static func cell_walls(x: int, z: int) -> Array:
	return [[x, z, 0], [x, z + 1, 0], [x, z, 1], [x + 1, z, 1]]


## Is a part of this kind allowed to take this place? "ok" or one of REFUSALS.
## grounded: a floor on the lowest level touches the ground. The engine finds that out; these rules only trust it.
static func check_place(pieces: Dictionary, parts: Dictionary, p: Dictionary, grounded: bool = false) -> String:
	if not parts.has(str(p.get("kind", ""))):
		return "unknown"
	var part: Dictionary = parts[p.kind]
	if (part.slot == "wall") != (int(p.get("side", -1)) >= 0) or int(p.get("side", -1)) > 1:
		return "unknown"
	if int(p.y) < 0 or int(p.y) >= LEVELS or absi(int(p.x)) > CELLS or absi(int(p.z)) > CELLS:
		return "too_big"
	var k: String = key(p)
	for id: Variant in pieces:
		if key(pieces[id]) == k:
			return "no_room"
	if pieces.size() >= MOST_PARTS:
		return "too_many"
	var trial: Dictionary = pieces.duplicate()
	var fresh: Dictionary = p.duplicate()
	fresh["g"] = grounded and int(p.y) == 0 and part.shape == "floor"
	trial["new"] = fresh
	return "ok" if held_up(trial, parts).has("new") else "no_support"


## May this part be taken away? Not while something that stands now would lose its support.
static func check_remove(pieces: Dictionary, parts: Dictionary, id: Variant) -> String:
	if not pieces.has(id):
		return "unknown"
	var before: Dictionary = held_up(pieces, parts)
	var rest: Dictionary = pieces.duplicate()
	rest.erase(id)
	var after: Dictionary = held_up(rest, parts)
	for other: Variant in rest:
		if before.has(other) and not after.has(other):
			return "holds_up"
	return "ok"


## Which parts are held up, and how far each is from solid support: id -> steps.
## A floor on the ground, or anything standing on a supported part, takes no step. Every floor or roof
## that only hangs on a neighbour at the same level adds one step. A part holds while its steps stay within its span.
static func held_up(pieces: Dictionary, parts: Dictionary) -> Dictionary:
	var by_key: Dictionary = {}
	for id: Variant in pieces:
		by_key[key(pieces[id])] = id
	var steps: Dictionary = {}
	var line: Array = []   # 0-1 search: free steps go to the front
	for id: Variant in pieces:
		var p: Dictionary = pieces[id]
		if bool(p.get("g", false)) and int(p.y) == 0 and parts.has(p.kind) and parts[p.kind].shape == "floor":
			steps[id] = 0
			line.append(id)
	while not line.is_empty():
		var id: Variant = line.pop_front()
		var p: Dictionary = pieces[id]
		var here: int = steps[id]
		for next: Array in _carried_by(p, parts):
			var other: Variant = by_key.get(next[0])
			if other == null or not parts.has(pieces[other].kind):
				continue
			var cost: int = here + int(next[1])
			if cost > int(parts[pieces[other].kind].span) or cost >= int(steps.get(other, 1 << 20)):
				continue
			steps[other] = cost
			if int(next[1]) == 0:
				line.push_front(other)
			else:
				line.push_back(other)
	return steps


## The places this part could hold up, with the extra steps that costs: [key, 0 or 1].
static func _carried_by(p: Dictionary, parts: Dictionary) -> Array:
	var x: int = int(p.x)
	var y: int = int(p.y)
	var z: int = int(p.z)
	var out: Array = []
	if _slot(p) == "wall":
		for c: Vector2i in wall_cells(p):
			out.append(["f,%d,%d,%d" % [c.x, y + 1, c.y], 0])
		out.append(["w,%d,%d,%d,%d" % [x, y + 1, z, int(p.side)], 0])
		return out
	if parts.has(p.kind) and parts[p.kind].shape != "roof":
		for w: Array in cell_walls(x, z):
			out.append(["w,%d,%d,%d,%d" % [w[0], y, w[1], w[2]], 0])
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		out.append(["f,%d,%d,%d" % [x + d.x, y, z + d.y], 1])
	return out


## Free places for a part of this kind near a point in base space, nearest first.
## Only places next to something already built are offered, so that every offer connects to the base.
## Q steps through this list.
static func snaps(pieces: Dictionary, parts: Dictionary, kind: String, aim: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not parts.has(kind):
		return out
	var wall: bool = parts[kind].slot == "wall"
	var taken: Dictionary = {}
	for id: Variant in pieces:
		taken[key(pieces[id])] = true
	var cx: int = roundi(aim.x / CELL)
	var cz: int = roundi(aim.z / CELL)
	var low: int = clampi(floori(aim.y / HIGH), 0, LEVELS - 1)
	for y: int in range(maxi(0, low - (0 if wall else 1)), mini(LEVELS, low + 2)):
		for x: int in range(cx - 1, cx + 2):
			for z: int in range(cz - 1, cz + 2):
				for side: int in ([0, 1] if wall else [-1]):
					var p: Dictionary = {"kind": kind, "x": x, "y": y, "z": z, "side": side}
					if not taken.has(key(p)) and _touches(p, taken, parts):
						out.append(p)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return middle(a).distance_squared_to(aim) < middle(b).distance_squared_to(aim))
	return out.slice(0, 6)


static func _touches(p: Dictionary, taken: Dictionary, parts: Dictionary) -> bool:
	var x: int = int(p.x)
	var y: int = int(p.y)
	var z: int = int(p.z)
	if _slot(p) == "wall":
		for c: Vector2i in wall_cells(p):
			if taken.has("f,%d,%d,%d" % [c.x, y, c.y]):
				return true
		return taken.has("w,%d,%d,%d,%d" % [x, y - 1, z, int(p.side)])
	for w: Array in cell_walls(x, z):
		if taken.has("w,%d,%d,%d,%d" % [w[0], y - 1, w[1], w[2]]) or taken.has("w,%d,%d,%d,%d" % [w[0], y, w[1], w[2]]):
			return true
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if taken.has("f,%d,%d,%d" % [x + d.x, y, z + d.y]):
			return true
	return false


## What a part costs, and whether these items pay for it.
static func can_pay(own: Dictionary, part: Dictionary) -> bool:
	for item: String in part.needs:
		if int(own.get(item, 0)) < int(part.needs[item]):
			return false
	return true
