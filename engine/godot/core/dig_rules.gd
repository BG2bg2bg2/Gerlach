class_name DigRules
extends RefCounted
## Digging rules from spec/dig.md. No engine nodes in here.
## An op is a PackedInt32Array: [kind, x, y, z, r, ground]. Positions and radius are in 1/16 m.

const SIZE: int = 6
const DIG: int = 0
const FILL: int = 1
const UNIT: float = 16.0
const MIN_R: int = 8
const MAX_R: int = 64
const REACH: float = 10.0
const COOLDOWN_MS: int = 1700       # used by the test cases; the real time comes from GroundRules
const COOLDOWN_SHARE: float = 0.88  # the server allows a little less than the full time, for network delay
const PLAYER_CLEARANCE: float = 1.1


static func make_op(kind: int, center: Vector3, radius: float, ground: int = 2) -> PackedInt32Array:
	return PackedInt32Array([kind, roundi(center.x * UNIT), roundi(center.y * UNIT), roundi(center.z * UNIT), roundi(radius * UNIT), ground])


static func center(op: PackedInt32Array) -> Vector3:
	return Vector3(op[1], op[2], op[3]) / UNIT


static func radius(op: PackedInt32Array) -> float:
	return op[4] / UNIT


static func check(op: PackedInt32Array, eye: Vector3, since_ms: int, players: Array, cooldown_ms: int = COOLDOWN_MS, reach: float = REACH, max_r: int = MAX_R) -> String:
	if op.size() != SIZE or (op[0] != DIG and op[0] != FILL):
		return "bad_kind"
	if op[4] < MIN_R or op[4] > max_r:
		return "bad_radius"
	if center(op).distance_to(eye) > reach:
		return "too_far"
	if since_ms < cooldown_ms:
		return "too_fast"
	if op[0] == FILL:
		for p: Vector3 in players:
			if center(op).distance_to(p) < radius(op) + PLAYER_CLEARANCE:
				return "blocked"
	return "ok"
