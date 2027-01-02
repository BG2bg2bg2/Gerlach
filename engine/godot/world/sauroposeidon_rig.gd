class_name SauroposeidonRig
extends BoneRig
## Sauroposeidon, 28 m and dozens of tonnes. It faces -Z and its feet are at the origin, halfway between front and hind feet.
## It always walks on four legs, one foot after the other, with two to four of them on the ground.
## A foot that is down stays where it is, also in turns and on slopes, and the body follows the feet. Only a foot in the air goes to a new place.

enum Act { NONE, HIGH, LOW, ALERT, SWIPE, DEAD }

signal stepped(strength: float)         # a front foot came down

const NOSE: Vector3 = Vector3(0, -0.45, -1.35)  # the tip of the snout, seen from the head joint
const REACH: float = 2.6                # how much higher or lower than the animal a foot can look for ground, in metres
const MIDDLE: float = 4.3               # height of the middle of the trunk, half its height and half its width, for lying down
const TALL: float = 2.12
const WIDE: float = 1.34
# A walk in which the front foot follows the hind foot of the same side.
const LEGS: Array[Dictionary] = [
	{"up": "thigh0", "low": "shin0", "end": "foot0", "from": "body", "hind": true, "at": 0.0},
	{"up": "thigh1", "low": "shin1", "end": "foot1", "from": "body", "hind": true, "at": 0.5},
	{"up": "arm0", "low": "fore0", "end": "hand0", "from": "chest", "hind": false, "at": 0.75},
	{"up": "arm1", "low": "fore1", "end": "hand1", "from": "chest", "hind": false, "at": 0.25},
]
const BEND_LOW: Array[float] = [0.25, 0.19, 0.16, 0.14, 0.11, 0.08, 0.07]  # how the neck shares the way down to the ground
const WHIP: Array[float] = [0.16, 0.17, 0.18, 0.17, 0.16, 0.15, 0.14]
const LIE_NECK: Array[float] = [0.37, -0.21, -0.09, -0.05, -0.02, 0.0, 0.0]
const LIE_TAIL: Array[float] = [-0.41, 0.24, 0.07, 0.03, 0.02, 0.0, 0.0]

var act: int = Act.NONE
var _clock: float = 0.0
var _phase: float = 0.0                 # one full step of all legs is 1
var _rate: float = 0.0                  # full steps per second
var _speed: float = 0.0
var _pace: float = 0.0                  # speed, changing slowly
var _going: float = 0.0
var _step: float = 0.0                  # grows by PI with every front foot, for the sound of the steps
var _mix: Dictionary = {Act.HIGH: 0.0, Act.LOW: 0.0, Act.ALERT: 0.0, Act.SWIPE: 0.0}
var _push: Dictionary = {Act.HIGH: 0.0, Act.LOW: 0.0, Act.ALERT: 0.0, Act.SWIPE: 0.0}
var _fallen: float = 0.0
var _swipe: float = 9.0                 # seconds since the swing began
var _pain: float = 0.0
var _still: float = 0.0
var _id: int = 0
var _deep: float = 1.75                 # how far the neck bends to reach the ground
var _ahead: float = 0.0                 # height of the ground under the head
# Each foot: where it is, where it left the ground, and the ground it stands on and comes from.
var _at: Array[Vector2] = []            # beside and behind the middle, in metres
var _left: Array[Vector2] = []
var _fits: float = 0.0                  # the size that the places of the feet belong to
var _down: Array[bool] = [true, true, true, true]
var _here: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var _before: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var _soft: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _high: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _air: Array[float] = [0.0, 0.0, 0.0, 0.0]   # 0 to 1 while a foot is in the air
var _look_in: float = 0.0
var _next: int = 0
var _pitch: float = 0.0                 # of the ground
var _roll: float = 0.0
var _mean: float = 0.0
var _sunk: float = 0.0
var _facing: Vector3 = Vector3.ZERO
var _turning: float = 0.0


func setup(id: int) -> void:
	_id = id
	_clock = id * 7.3
	_phase = fposmod(id * 0.37, 1.0)
	use_model("sauroposeidon", 600.0)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 9.0       # the neck comes down a long way
	model.scale = Vector3.ONE * (0.97 + 0.03 * (id % 3))
	_stand_up()
	move(0.0, 0.0, Act.NONE)


## All four feet on the ground, straight below the body.
func _stand_up() -> void:
	_fits = model.scale.x
	_at.clear()
	_left.clear()
	for leg: Dictionary in LEGS:
		_at.append(_home(leg))
		_left.append(_home(leg))


static func prepare() -> void:
	BoneRig.scene("sauroposeidon")


func flinch() -> void:
	_pain = 1.0


## "state" is one of the states in Creatures. Standing still it eats, mostly from high branches, sometimes from low plants.
func animate(delta: float, speed: float, state: int) -> void:
	var doing: int = Act.NONE
	match state:
		Creatures.DEAD:
			doing = Act.DEAD
		Creatures.ALERT:
			doing = Act.ALERT
		Creatures.WINDUP:
			doing = Act.SWIPE
		Creatures.IDLE, Creatures.ROAM:
			_still = _still + delta if speed < 0.2 else 0.0
			if _still > 1.5:
				var part: float = fposmod(_clock * 0.018 + _id * 0.37, 1.0)
				doing = Act.HIGH if part < 0.45 else (Act.LOW if part < 0.72 else Act.NONE)
	# A swing that has begun is finished, also when it walks on already.
	if act == Act.SWIPE and _swipe < 1.7 and doing != Act.DEAD:
		doing = Act.SWIPE
	move(delta, speed, doing)


func move(delta: float, speed: float, doing: int) -> void:
	_clock += delta
	if model.scale.x != _fits:
		_stand_up()                     # a young one is made smaller after setup
	if doing == Act.SWIPE and act != Act.SWIPE:
		_swipe = 0.0
	act = doing
	_swipe += delta
	var dead: bool = act == Act.DEAD
	_speed = 0.0 if dead else speed
	# Eleven metres of neck start and stop slowly.
	for a: int in _mix:
		var hurry: float = {Act.HIGH: 0.9, Act.LOW: 0.9, Act.ALERT: 4.0, Act.SWIPE: 60.0}[a] * (4.0 if _speed > 2.0 or dead else 1.0)
		var t: float = minf(delta, 0.05)
		_push[a] += ((float(a == act) - _mix[a]) * hurry - 2.0 * sqrt(hurry) * _push[a]) * t
		_mix[a] = clampf(_mix[a] + _push[a] * t, 0.0, 1.0)
	_fallen = move_toward(_fallen, float(dead), delta * 0.36)
	_pain = move_toward(_pain, 0.0, delta * 1.6)
	var calmly: float = 1.0 - exp(-delta * 2.5)
	_pace = lerpf(_pace, _speed, calmly)
	_going = lerpf(_going, clampf(_speed / 0.8, 0.0, 1.0), calmly)
	_feel_turning(delta)
	_move_feet(delta)
	_feel_feet(delta)
	_pose_body(delta)
	_pose_legs()


func _size() -> float:
	return model.scale.x


func _home(leg: Dictionary) -> Vector2:
	var p: Vector3 = rest(leg.end)
	return Vector2(p.x, p.z) * model.scale.x


# ---- Feet ----

## The share of a step that a foot is on the ground: three feet at a time in a walk, two when it hurries.
func _stay() -> float:
	return lerpf(0.74, 0.53, smoothstep(1.5, 4.3, _speed / sqrt(_size())))


## How fast it turns. The place comes smoothly from Follower, so this does not shake.
func _feel_turning(delta: float) -> void:
	if not is_inside_tree() or delta <= 0.0:
		return
	var facing: Vector3 = -global_basis.z.normalized()
	if _facing != Vector3.ZERO and _facing.dot(facing) > 0.5:
		var angle: float = _facing.signed_angle_to(facing, global_basis.y.normalized())
		_turning = lerpf(_turning, angle / delta, 1.0 - exp(-delta * 8.0))
		# The feet on the ground do not turn with the body.
		for i: int in 4:
			if _down[i]:
				_at[i] = _at[i].rotated(angle)
			_left[i] = _left[i].rotated(angle)
	_facing = facing


func _move_feet(delta: float) -> void:
	var size: float = _size()
	var stay: float = _stay()
	var turning: float = absf(_turning) if _fallen == 0.0 else 0.0
	# Steps get longer with speed, as in real animals, but never longer than the legs can reach.
	_rate = maxf(_speed / ((2.2 + 0.62 * _speed / sqrt(size)) * size), _speed * stay / (3.0 * size))
	_rate = maxf(_rate, minf(turning * 1.7, 0.85))
	var resting: bool = _speed < 0.03 and turning < 0.05
	var settled: bool = true
	for i: int in 4:
		settled = settled and _down[i] and _at_home(i)
	if not settled and _fallen == 0.0:
		_rate = maxf(_rate, 0.38)
	if resting and settled:
		_rate = 0.0
	_phase = fposmod(_phase + _rate * delta, 1.0)
	for i: int in 4:
		var p: float = fposmod(_phase + float(LEGS[i].at), 1.0)
		# An animal that stopped puts only those feet right that are far from their place.
		if p < stay or _rate == 0.0 or (resting and _down[i] and _at_home(i)):
			if not _down[i]:
				_down[i] = true
				_air[i] = 0.0
				_at[i] = _landing(i, stay)
				if not LEGS[i].hind and _speed > 0.3:
					_step += PI
					stepped.emit((0.40 + 0.45 * smoothstep(1.5, 4.5, _pace)) * minf(1.0, size * size))
			else:
				_at[i].y += _speed * delta
		else:
			if _down[i]:
				_down[i] = false
				_left[i] = _at[i]
				_before[i] = _here[i]
				_soft[i] = 0.0
				_air[i] = 0.0
				_find(i)
			_air[i] = (p - stay) / (1.0 - stay)
			var s: float = _air[i]
			_at[i] = _left[i].lerp(_landing(i, stay), s * s * (3.0 - 2.0 * s))


func _at_home(i: int) -> bool:
	return _at[i].distance_to(_home(LEGS[i])) < 0.30 * _size()


## Where a foot comes down: as far in front of its middle place as it will be behind it when it leaves the ground.
func _landing(i: int, stay: float) -> Vector2:
	var half: float = stay / maxf(_rate, 0.2) * 0.5
	var home: Vector2 = _home(LEGS[i])
	return home.rotated(-clampf(_turning * half, -0.3, 0.3)) - Vector2(0, _speed * half)


# ---- Ground ----

## Looks for the ground under a foot, or under the place where it will come down.
func _find(i: int) -> void:
	if world == null or not is_inside_tree() or world.kind != "round":
		return
	var spot_on: Vector2 = _at[i]
	if not _down[i]:
		var stay: float = _stay()
		spot_on = _landing(i, stay) - Vector2(0, _speed * (1.0 - _air[i]) * (1.0 - stay) / maxf(_rate, 0.2))
	var found: Vector3 = _ground(spot_on)
	if found.is_finite():
		if _down[i] and _here[i].is_finite():
			_soft[i] += _height(_here[i]) - _height(found)
		_here[i] = found
		if not _before[i].is_finite():
			_before[i] = found


func _ground(beside: Vector2) -> Vector3:
	var from: Vector3 = global_position + global_basis.orthonormalized() * Vector3(beside.x, 0, beside.y)
	return world.ground_under(from, REACH + 0.4, REACH + 0.4)


func _height(at: Vector3) -> float:
	return clampf((at - global_position).dot(world.up_at(global_position)), -REACH, REACH) if at.is_finite() and world != null else 0.0


## One foot after the other looks again, because people dig and places come from afar.
func _feel_feet(delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 0.11
		_next = (_next + 1) % 4
		_find(_next)
		if _here[0].is_finite() and _here[0].distance_to(global_position) > 9.0:
			for i: int in 4:            # it was moved
				_here[i] = Vector3.INF
				_before[i] = Vector3.INF
				_soft[i] = 0.0
				_find(i)
		if _next == 0 and _mix[Act.LOW] > 0.05 and world != null and is_inside_tree() and world.kind == "round":
			var nose: Vector3 = snout()
			var found: Vector3 = _ground(Vector2(nose.x, nose.z))
			_ahead = _height(found)
	for i: int in 4:
		_soft[i] *= exp(-delta * 8.0)
		var s: float = _air[i]
		_high[i] = _height(_here[i]) + _soft[i] if _down[i] else lerpf(_height(_before[i]), _height(_here[i]), smoothstep(0.1, 0.9, s))
	var size: float = _size()
	var quick: float = 1.0 - exp(-delta * 4.0) if delta > 0.0 else 1.0
	_pitch = lerpf(_pitch, atan2(_high[2] + _high[3] - _high[0] - _high[1], 2.0 * (rest("foot0").z - rest("hand0").z) * size), quick)
	_roll = lerpf(_roll, atan2(_high[1] + _high[3] - _high[0] - _high[2], 4.0 * rest("foot1").x * size), quick)
	_mean = lerpf(_mean, (_high[0] + _high[1] + _high[2] + _high[3]) * 0.25, quick)


# ---- Body ----

func _pose_body(delta: float) -> void:
	var size: float = _size()
	var alive: float = 1.0 - smoothstep(0.0, 0.5, _fallen)
	var going: float = _going * alive
	var beat: float = TAU * _phase
	var breath: float = sin(_clock * 0.75) * alive
	var high: float = _mix[Act.HIGH] * alive
	var low: float = _mix[Act.LOW] * alive
	var alarm: float = _mix[Act.ALERT] * alive
	var calm: float = (1.0 - going) * (1.0 - alarm) * alive
	var hurry: float = smoothstep(1.5, 4.3, _pace)
	# The body leans with the ground, and its weight goes from side to side with the steps.
	model.rotation = Vector3(_pitch * 0.92 + sin(beat * 2.0 + 0.5) * 0.008 * going, 0, _roll * 0.55 * alive + sin(beat) * 0.010 * going)
	model.position = Vector3(-sin(beat) * 0.07 * going * size, _mean + (sin(beat * 2.0) * lerpf(0.02, 0.05, hurry) - lerpf(0.03, 0.07, hurry)) * going * size, 0)
	if _fallen > 0.0:
		_lie_down(size)
	var sway: float = sin(beat) * 0.018 * going
	turn("body", Vector3(0, sway, 0))
	turn("chest", Vector3(breath * 0.004 - 0.03 * low + 0.02 * alarm, -sway * 1.7, 0))
	# The neck: every joint does a small part, and what starts at the chest arrives later at the head.
	var gaze: float = sin(_clock * 0.17) * sin(_clock * 0.41 + 1.0)
	var lift: float = 0.045 * high + 0.035 * alarm + 0.03 * _pain - 0.030 * hurry * going
	for i: int in 7:
		var late: float = i * 0.35
		var up: float = lift * (1.3 - 0.1 * i) - _deep * BEND_LOW[i] * low + sin(beat * 2.0 - late) * 0.007 * going + sin(_clock * 0.6 - late) * 0.004 * alive
		up -= _fallen * [0.16, 0.15, 0.14, 0.12, 0.08, 0.02, 0.0][i]
		var side: float = gaze * (0.055 * calm + 0.02 * low) + sin(_clock * 0.33 - late) * 0.012 * alive - sin(beat - late) * 0.006 * going
		turn("neck%d" % i, Vector3(up, side + LIE_NECK[i] * smoothstep(0.5, 1.0, _fallen), 0))
	# Pulling at leaves, a few times and then a pause
	var pull: float = maxf(0.0, sin(_clock * 2.1)) * smoothstep(-0.1, 0.5, sin(_clock * 0.37)) * maxf(high, low)
	turn("head", Vector3(-0.20 * high + (_deep * 0.45) * low - 0.14 * alarm + 0.12 * hurry * going - 0.07 * pull - 0.10 * _pain, gaze * 0.10 * calm + 0.05 * sin(_clock * 0.9) * low, 0.05 * sin(_clock * 0.43) * calm))
	# The tail is held clear of the ground. To strike, it swings out to one side, and then low and fast to the other.
	var t: float = _swipe
	var whip: float = (-0.75 * smoothstep(0.0, 0.60, t) + 1.90 * smoothstep(0.62, 1.00, t) - 1.15 * smoothstep(1.15, 2.6, t)) * alive
	var dropped: float = smoothstep(0.1, 0.6, t) * (1.0 - smoothstep(1.2, 2.4, t)) * alive
	for i: int in 7:
		var late: float = i * 0.5
		var side: float = (sin(_clock * 0.55 - late) * 0.030 * alive - sin(beat - late) * 0.016 * going) * (1.0 + i * 0.12)
		turn("tail%d" % i, Vector3(0.030 * dropped + sin(_clock * 0.4 - late) * 0.006 * alive - _pitch * 0.05 * alive, side + whip * WHIP[i] * (1.0 + 0.0 * i) + LIE_TAIL[i] * smoothstep(0.5, 1.0, _fallen), 0))
	# Eating low, the snout finds the plants just above the ground, also on a slope.
	if low > 0.05 and delta > 0.0:
		_deep = clampf(_deep + (snout().y - _ahead - size * (0.75 + 0.35 * sin(_clock * 0.5))) * 0.14 * minf(delta, 0.05) * low, 0.9, 2.3)
	if _fallen == 0.0:
		_sink(delta)


## Lowers the body until every leg can reach its foot.
func _sink(delta: float) -> void:
	var size: float = _size()
	var need: float = 0.0
	for i: int in 4:
		var leg: Dictionary = LEGS[i]
		var hip: Vector3 = model.transform * spot(leg.from, rest(leg.up) - rest(leg.from))
		var goal: Vector3 = _ankle(i)
		var long: float = ((rest(leg.low) - rest(leg.up)) * Vector3(0, 1, 1)).length() + ((rest(leg.end) - rest(leg.low)) * Vector3(0, 1, 1)).length()
		var aside: float = pow(goal.x - hip.x, 2.0) - pow((rest(leg.end).x - rest(leg.up).x) * size, 2.0)
		need = maxf(need, hip.y - goal.y - sqrt(maxf(0.1, pow(long * 0.996 * size, 2.0) - pow(goal.z - hip.z, 2.0) - aside)))
	_sunk = maxf(need, lerpf(_sunk, need, 1.0 - exp(-delta * 5.0)))
	model.position.y -= _sunk


## It goes down on its belly with folded legs, and then rolls onto its left side.
func _lie_down(size: float) -> void:
	var down: float = smoothstep(0.0, 0.55, _fallen)
	var over: float = smoothstep(0.0, 1.0, clampf((_fallen - 0.42) / 0.58, 0.0, 1.0)) * 1.50
	var rests: float = sqrt(pow(TALL * cos(over), 2.0) + pow(WIDE * sin(over), 2.0))
	model.rotation.z = over + _roll * smoothstep(0.5, 1.0, _fallen)
	model.position = Vector3(MIDDLE * sin(over) * size, _mean + (rests - MIDDLE * cos(over)) * down * size, 0)


# ---- Legs ----

## How the sole lies: along the ground, and with hanging toes while it is in the air.
func _sole(i: int) -> Basis:
	return Basis.from_euler(Vector3(_pitch - 0.42 * sin(_air[i] * PI) * clampf(_speed, 0.3, 1.0), 0, _roll))


func _ankle(i: int) -> Vector3:
	var size: float = _size()
	var lift: float = sin(_air[i] * PI) * lerpf(0.34, 0.55, smoothstep(1.0, 4.3, _speed)) * size
	return Vector3(_at[i].x, _high[i] + lift, _at[i].y) + _sole(i) * Vector3(0, rest(LEGS[i].end).y * size, 0)


func _pose_legs() -> void:
	var back: Transform3D = model.transform.affine_inverse()
	var turned: Basis = model.basis.orthonormalized().inverse()
	var over: float = smoothstep(0.45, 0.95, _fallen)
	for i: int in 4:
		var leg: Dictionary = LEGS[i]
		var goal: Vector3 = back * _ankle(i)
		if over > 0.0:
			# On its side: the lower legs lie on the ground, the upper ones sink down in front of them.
			var hip: Vector3 = rest(leg.up)
			var flat: Vector3 = Vector3(hip.x + 0.18 * signf(-hip.x), hip.y - 3.25, hip.z + (0.75 if leg.hind else -0.55)) if i % 2 == 0 else Vector3(hip.x - 1.12, hip.y - 2.85, hip.z + (-0.25 if leg.hind else 0.45))
			goal = goal.lerp(flat, over)
		_reach(leg, goal, (turned * _sole(i)).get_rotation_quaternion(), over)


## Bends a leg so that its end comes to this place. The knee bends in the side view, and the whole leg swings sideways from the hip.
func _reach(leg: Dictionary, goal: Vector3, sole: Quaternion, limp: float) -> void:
	var holder: Transform3D = skeleton.get_bone_global_pose(_bones[leg.from])
	var hip: Vector3 = holder * (rest(leg.up) - rest(leg.from))
	var upper: Vector3 = rest(leg.low) - rest(leg.up)
	var lower: Vector3 = rest(leg.end) - rest(leg.low)
	var aside: float = upper.x + lower.x
	var to: Vector3 = goal - hip
	var tall: float = sqrt(maxf(0.04, to.x * to.x + to.y * to.y - aside * aside))
	var swing: float = wrapf(atan2(to.x, -to.y) - atan2(aside, tall), -PI, PI)
	var a: float = Vector2(upper.z, upper.y).length()
	var b: float = Vector2(lower.z, lower.y).length()
	var way: Vector2 = Vector2(to.z, -tall)
	var far: float = clampf(way.length(), absf(a - b) + 0.05, (a + b) * 0.9995)
	var at_hip: float = acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	# Knees point forward (-Z), elbows backward.
	var upper_now: float = atan2(way.x, -way.y) + (-at_hip if leg.hind else at_hip)
	var rest_of: Vector2 = way.normalized() * far - Vector2(sin(upper_now), -cos(upper_now)) * a
	var lower_now: float = atan2(rest_of.x, -rest_of.y)
	var turn_up: float = -wrapf(upper_now - atan2(upper.z, -upper.y), -PI, PI)
	var turn_low: float = -wrapf(lower_now - atan2(lower.z, -lower.y), -PI, PI)
	var thigh: Quaternion = Quaternion(Vector3.BACK, swing) * Quaternion(Vector3.RIGHT, turn_up)
	turn_to(leg.up, holder.basis.get_rotation_quaternion().inverse() * thigh)
	turn_to(leg.low, Quaternion(Vector3.RIGHT, turn_low - turn_up))
	var ankle: Quaternion = (thigh * Quaternion(Vector3.RIGHT, turn_low - turn_up)).inverse() * sole
	turn_to(leg.end, ankle.slerp(Quaternion.IDENTITY, limp))


# ---- For tests ----

## The middle of the sole of a foot, in the space of this node.
func foot(i: int) -> Vector3:
	return model.transform * spot(LEGS[i].end, Vector3(0, -rest(LEGS[i].end).y, 0))


func foot_at_rest(_i: int) -> float:
	return 0.0


## Whether this foot is standing on the ground now.
func stands(i: int) -> bool:
	return _down[i]


func snout() -> Vector3:
	return model.transform * spot("head", NOSE)
