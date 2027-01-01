class_name Lair
extends RefCounted
## The hollow center of the Earth, where the boss of a time period lives, and the cave that leads to it. See spec/lair.md.
## Everything here follows from the seed, so every computer works out the same places.

const SEA: float = 260.0            # the inner world: distance of its sea from the middle of the planet
const ROOF: float = 385.0
const TOP: float = 440.0            # everything closer to the middle than this belongs to the lair
const ISLAND: float = 66.0          # the arena: a round island
const MOAT: float = 112.0           # shallow sea around it, up to here
const MOUTH: float = 4.2            # how wide the entrance cave is
const ROOM: float = 9.0             # the chamber at its end
const FLOOR: float = 4.5            # its floor, this far below the middle
const UP: Vector3 = Vector3.UP      # the island is at the top of the inner world

var mouth: Vector3 = Vector3.INF    # where the cave starts, on the surface
var foot: Vector3 = Vector3.INF     # where the tunnel reaches the chamber
var room: Vector3 = Vector3.INF     # middle of the chamber below
var gate: Vector3 = Vector3.INF     # the floor of the chamber, where the gate stands
var arrival: Vector3 = Vector3.INF  # the gate on the island
var nest: Vector3 = Vector3.INF     # where the boss waits, in the water across the island
var _land: ZN_FastNoiseLite
var _roof: ZN_FastNoiseLite


func setup(world: PlanetWorld) -> void:
	_land = world._noise(31, 46.0, 3)
	_roof = world._noise(32, 60.0, 3)
	_find_mouth(world)
	arrival = on_land(Vector3(0.0, 1.0, 46.0 / SEA).normalized())
	nest = on_land(Vector3(0.0, 1.0, -84.0 / SEA).normalized())


## The same for every player: dry, gently sloping ground a few hundred metres from the first beach.
func _find_mouth(world: PlanetWorld) -> void:
	var up: Vector3 = Vector3(0, 1, 0.1).normalized()
	var side: Vector3 = up.cross(Vector3.RIGHT).normalized()
	var ahead: Vector3 = up.cross(side)
	var start: Vector3 = Vector3.INF
	var best: float = INF
	for i: int in 2500:
		var at: Vector3 = (up * PlanetWorld.ROUND_RADIUS + (side * cos(i * 2.4) + ahead * sin(i * 2.4)) * 45.0 * sqrt(float(i))).normalized()
		var high: float = world.natural_height(at)
		if not start.is_finite():
			if high > 3.0 and high < 6.5:
				start = at * PlanetWorld.ROUND_RADIUS
			continue
		var away: float = (at * PlanetWorld.ROUND_RADIUS).distance_to(start)
		if high < 9.0 or high > 34.0 or away < 260.0 or away > 1500.0:
			continue
		# Into the hill: the ground above the tunnel should rise, and never be low.
		for k: int in 8:
			var a: Vector3 = at.cross(Vector3.RIGHT if absf(at.x) < 0.9 else Vector3.BACK).normalized().rotated(at, k * TAU / 8.0)
			var rise: float = world.natural_height(at * PlanetWorld.ROUND_RADIUS + a * 24.0) - high
			var far: float = world.natural_height(at * PlanetWorld.ROUND_RADIUS + a * 52.0) - high
			var behind: float = absf(world.natural_height(at * PlanetWorld.ROUND_RADIUS - a * 8.0) - high)
			if rise < 0.5 or far < 0.0 or behind > 3.0:
				continue
			var score: float = away * 0.01 + behind - minf(rise, 8.0) * 0.5
			if score < best:
				best = score
				mouth = at * (PlanetWorld.ROUND_RADIUS + high + 1.2)
				foot = mouth + a * 50.0 - at * 31.0
				room = foot + a * 7.5
	if room.is_finite():
		gate = room - room.normalized() * (FLOOR - 0.1)


func has_way_in() -> bool:
	return room.is_finite()


## Not for plain directions, which other code uses for places on the surface.
func inside(pos: Vector3) -> bool:
	var far: float = pos.length_squared()
	return far < TOP * TOP and far > 150.0 * 150.0


## Along the ground from the middle of the island.
static func from_middle(pos: Vector3) -> float:
	return SEA * sqrt(maxf(0.0, 2.0 - 2.0 * pos.normalized().dot(UP)))


## Height of the inner land above the inner sea. The same formula as in add_to().
func height(pos: Vector3) -> float:
	var way: Vector3 = pos.normalized()
	var d: float = from_middle(way)
	var n: float = _land.get_noise_3dv(way * SEA)
	var island: float = clampf((ISLAND - d) / 14.0, 0.0, 1.0)
	var moat: float = clampf((d - 54.0) / 10.0, 0.0, 1.0) * clampf((MOAT - d) / 14.0, 0.0, 1.0)
	var wild: float = lerpf(n * 20.0 - 0.5, 2.0 + n * 1.6, island)
	return lerpf(wild, n * 0.9 - 2.5, moat)


## A place standing on the inner land in this direction.
func on_land(way: Vector3) -> Vector3:
	return way.normalized() * (SEA + height(way))


## The formulas of the world generator have no negative numbers, and read "x * (" as a function called x, so numbers come first.
static func _text(numbers: Array) -> Array:
	return numbers.map(func(v: float) -> String: return "%.6f" % v if v >= 0.0 else "(0.0 - %.6f)" % -v)


## Adds the hollow and the entrance cave to the recipe of the planet. Returns [solid, paint].
func add_to(world: PlanetWorld, f: VoxelGraphFunction, n: int, xyz: Array[int], solid: int, paint: int, ground: int) -> Array[int]:
	var scaled: Array[int] = []
	for i: int in 3:
		scaled.append(world._expr(f, "d * %.1f" % SEA, {"d": [n, i]}))
	var land: int = world._noise3(f, _land, scaled)
	var roof: int = world._noise3(f, _roof, scaled)
	var d: int = world._expr(f, "%.1f * sqrt(max(0.0, 2.0 - 2.0 * u))" % SEA, {"u": [n, 1]})
	var island: int = world._expr(f, "clamp((%.1f - d) / 14.0, 0.0, 1.0)" % ISLAND, {"d": [d, 0]})
	var moat: int = world._expr(f, "clamp((d - 54.0) / 10.0, 0.0, 1.0) * clamp((%.1f - d) / 14.0, 0.0, 1.0)" % MOAT, {"d": [d, 0]})
	var wild: int = world._expr(f, "(1.0 - i) * (n * 20.0 - 0.5) + (2.0 + n * 1.6) * i", {"n": [land, 0], "i": [island, 0]})
	var high: int = world._expr(f, "(1.0 - m) * w + (n * 0.9 - 2.5) * m", {"w": [wild, 0], "m": [moat, 0], "n": [land, 0]})
	var hollow: int = world._expr(f, "min(len - %.1f - h, %.1f + r * 34.0 - len)" % [SEA, ROOF], {"len": [n, 3], "h": [high, 0], "r": [roof, 0]})
	var all: int = world._expr(f, "max(s, c)", {"s": [solid, 0], "c": [hollow, 0]})
	if has_way_in():
		# A slanting tunnel, and a chamber with a flat floor at its end.
		var way: Vector3 = foot - mouth
		var t: int = world._expr(f, "clamp((%s * (%s + x) + %s * (%s + y) + %s * (%s + z)) / %s, 0.0, 1.0)" % _text([way.x, -mouth.x, way.y, -mouth.y, way.z, -mouth.z, way.length_squared()]), {"x": [xyz[0], 0], "y": [xyz[1], 0], "z": [xyz[2], 0]})
		var off: Array[int] = []
		for i: int in 3:
			off.append(world._expr(f, "%s + a + %s * t" % _text([-mouth[i], -way[i]]), {"a": [xyz[i], 0], "t": [t, 0]}))
		var tunnel: int = world._expr(f, "sqrt(a * a + b * b + c * c)", {"a": [off[0], 0], "b": [off[1], 0], "c": [off[2], 0]})
		var up: Vector3 = room.normalized()
		var ball: int = world._expr(f, "%s - sqrt((%s + x) * (%s + x) + (%s + y) * (%s + y) + (%s + z) * (%s + z))" % _text([ROOM, -room.x, -room.x, -room.y, -room.y, -room.z, -room.z]), {"x": [xyz[0], 0], "y": [xyz[1], 0], "z": [xyz[2], 0]})
		var hall: int = world._expr(f, "min(r, %s * x + %s * y + %s * z - %s)" % _text([up.x, up.y, up.z, room.length() - FLOOR]), {"r": [ball, 0], "x": [xyz[0], 0], "y": [xyz[1], 0], "z": [xyz[2], 0]})
		# Solid rock around both, so that natural caves do not cut through them. Near the surface the hill stays as it is.
		all = world._expr(f, "min(s, min(max(t - %.1f, g + 3.0), 0.0 - r - 7.0))" % (MOUTH + 3.5), {"s": [all, 0], "t": [tunnel, 0], "g": [ground, 0], "r": [ball, 0]})
		all = world._expr(f, "max(s, max(%.2f - t, h))" % MOUTH, {"s": [all, 0], "t": [tunnel, 0], "h": [hall, 0]})
	# Sand at the inner shore, heart rock everywhere else.
	var heart: float = float(world.grounds.heart.index)
	var shore: int = world._pick(f, 1.0, heart, [high, 0], 1.1)
	var out: int = world._pick(f, [shore, 0], [paint, 0], [n, 3], TOP)
	return [all, out]
