class_name BorealopeltaRig
extends BoneRig
## Borealopelta. It faces -Z and its feet are at the origin. A heavy animal on four pillar legs: it walks, or trots when it is scared.
## Every foot has a place on the ground, and the leg bends to reach it, so feet do not slide.

enum Act { NONE, GRAZE, ALERT, SWIPE, DEAD, BRACE }

const TROT_FROM: float = 2.6            # faster than this, legs move in diagonal pairs
const BEAK: Vector3 = Vector3(0, -0.13, -0.56)  # the tip of the beak, seen from the head joint
const SINK: float = 0.43                # how far the body goes down until the belly lies on the ground
const LEGS: Array[Dictionary] = [
	{"up": "thigh0", "low": "shin0", "end": "foot0", "flat": "toes0", "from": "body", "hind": true, "at": 0.0, "trot": 0.0},
	{"up": "thigh1", "low": "shin1", "end": "foot1", "flat": "toes1", "from": "body", "hind": true, "at": 0.5, "trot": 0.5},
	{"up": "arm0", "low": "fore0", "end": "hand0", "flat": "", "from": "chest", "hind": false, "at": 0.24, "trot": 0.47},
	{"up": "arm1", "low": "fore1", "end": "hand1", "flat": "", "from": "chest", "hind": false, "at": 0.74, "trot": 0.97},
]

var act: int = Act.NONE                 # what it does besides walking
var _clock: float = 0.0
var _phase: float = 0.0                 # one full step of all legs is 1
var _step: float = 0.0                  # the same, counted on without end; the sounds of steps listen to it
var _pace: float = 0.0                  # speed, changing slowly
var _going: float = 0.0
var _trot: float = 0.0                  # 0 walks, 1 trots
var _mix: Dictionary = {Act.GRAZE: 0.0, Act.ALERT: 0.0, Act.SWIPE: 0.0, Act.DEAD: 0.0, Act.BRACE: 0.0}
var _swipe: float = 0.0                 # seconds since the swing began
var _braced: float = 0.0                # seconds since it planted its feet
var _pain: float = 0.0
var _ground: Array[float] = [0.0, 0.0, 0.0, 0.0]  # height under each foot
var _smooth: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _look_in: float = 0.0
var _id: int = 0
var _still: float = 0.0                 # seconds it has been standing


func setup(id: int) -> void:
	_id = id
	_clock = id * 2.3
	_phase = fposmod(id * 0.37, 1.0)
	use_model("borealopelta", 300.0)
	model.scale = Vector3.ONE * (0.97 + 0.03 * (id % 3))
	move(0.0, 0.0, Act.NONE)


static func prepare() -> void:
	BoneRig.scene("borealopelta")


func flinch() -> void:
	_pain = 1.0


## "state" is one of the states in Creatures. Standing still it mostly eats, with its head up now and then.
func animate(delta: float, speed: float, state: int) -> void:
	var doing: int = Act.NONE
	match state:
		Creatures.DEAD:
			doing = Act.DEAD
		Creatures.ALERT:
			doing = Act.ALERT
		Creatures.WINDUP:
			doing = Act.SWIPE
		Creatures.BRACE:
			doing = Act.BRACE
		Creatures.IDLE, Creatures.ROAM:
			_still = _still + delta if speed < 0.25 else 0.0
			if _still > 0.8 and sin(_clock * 0.23 + _id * 1.9) > -0.45:
				doing = Act.GRAZE
	# A swing that has begun is finished, also when it runs on already.
	if act == Act.SWIPE and _swipe < 1.2 and doing not in [Act.DEAD, Act.BRACE]:
		doing = Act.SWIPE
	move(delta, speed, doing)


func move(delta: float, speed: float, doing: int) -> void:
	_clock += delta
	if doing == Act.SWIPE and act != Act.SWIPE:
		_swipe = 0.0
	if doing == Act.BRACE and act != Act.BRACE:
		_braced = 0.0
	act = doing
	_swipe += delta
	_braced += delta
	var calmly: float = 1.0 - exp(-delta * 4.0)
	var dead: bool = act == Act.DEAD
	for a: int in _mix:
		if a == Act.DEAD:
			_mix[a] = move_toward(_mix[a], float(dead), delta * 0.8)
		else:
			_mix[a] = lerpf(_mix[a], float(a == act), 1.0 - exp(-delta * {Act.GRAZE: 1.8, Act.BRACE: 11.0}.get(a, 6.0)))
	_pain = move_toward(_pain, 0.0, delta * 2.5)
	var fast: float = 0.0 if dead else speed
	_pace = lerpf(_pace, fast, calmly)
	_going = lerpf(_going, clampf(fast / 0.5, 0.0, 1.0), calmly)
	_trot = lerpf(_trot, smoothstep(TROT_FROM - 0.8, TROT_FROM + 0.8, _pace), 1.0 - exp(-delta * 2.0))
	# Length of a full step grows with speed, as in real animals.
	var size: float = model.scale.x
	var stride: float = (0.66 + 0.27 * _pace) * size
	if fast > 0.05:
		_phase = fposmod(_phase + delta * fast / stride, 1.0)
		_step += TAU * delta * fast / stride
	_feel_four(delta, not dead)
	_pose_body()
	_pose_legs(stride / size)


func _pose_body() -> void:
	var fallen: float = smoothstep(0.0, 1.0, _mix[Act.DEAD])
	var alive: float = 1.0 - fallen
	var graze: float = _mix[Act.GRAZE] * alive
	var alarm: float = _mix[Act.ALERT] * alive
	var brace: float = _mix[Act.BRACE] * alive
	var breath: float = sin(_clock * 1.3) * alive
	var beat: float = TAU * _phase
	var going: float = _going * alive
	var front: float = (_smooth[2] + _smooth[3]) * 0.5
	var back: float = (_smooth[0] + _smooth[1]) * 0.5
	var size: float = model.scale.x
	# On a slope the whole body leans with the ground. Dead it lies a little on one side.
	var slope: float = atan2(front - back, 1.23 * size) * alive
	model.rotation = Vector3(slope, 0, 0.05 * fallen)
	# The push of something that bounces off its armour goes through the body once.
	var jolt: float = exp(-_braced * 5.0) * sin(_braced * 16.0) * brace
	var bob: float = (sin(beat * 2.0 + 0.6) * lerpf(0.010, 0.022, _trot) * going + breath * 0.004) * size
	model.position = Vector3(0, minf(back, lerpf(maxf(front, back), back, 0.6)) + bob - (lerpf(0.050, 0.075, _trot) * going + 0.07 * brace + SINK * fallen) * size, 0)
	var sway: float = sin(beat) * 0.030 * going
	# The swing of the tail comes out of the hips.
	var t: float = _swipe
	var whip: float = (-0.50 * smoothstep(0.0, 0.42, t) + 1.45 * smoothstep(0.42, 0.68, t) - 0.95 * smoothstep(0.85, 1.6, t)) * _mix[Act.SWIPE] * alive
	# Bracing, the shoulders with their long spines go down and forward against the attacker.
	var dip: float = -0.11 * brace + 0.03 * jolt + 0.03 * alarm + 0.05 * _pain * alive
	turn("body", Vector3(dip, sway + whip * 0.05, sin(beat) * 0.022 * going))
	turn("chest", Vector3(-0.05 * graze - 0.03 * brace + breath * 0.006, -sway * 1.6 - whip * 0.06, -sin(beat) * 0.016 * going))
	var calm: float = (1.0 - going) * (1.0 - alarm) * (1.0 - graze) * (1.0 - brace) * alive
	var gaze: float = sin(_clock * 0.31) * sin(_clock * 0.83) * 0.45 * calm + sin(_clock * 0.5) * 0.30 * graze
	var nod: float = sin(beat * 2.0) * 0.020 * going
	turn("neck", Vector3(0.16 * alarm - 0.46 * graze + 0.02 * brace + nod + breath * 0.010 + _pain * 0.16 * alive - fallen * 0.20, gaze * 0.4 - sway * 0.6, 0))
	turn("neck2", Vector3(0.12 * alarm - 0.36 * graze + nod * 0.5 - fallen * 0.20, gaze * 0.35, 0))
	turn("head", Vector3(-0.16 * alarm + 0.22 * graze - 0.14 * brace - nod * 1.5 + 0.32 * fallen, gaze * 0.35, sin(_clock * 0.37) * 0.05 * calm))
	# Chewing goes in rounds with pauses in between.
	var chew: float = maxf(0.0, sin(_clock * 4.6)) * smoothstep(-0.2, 0.4, sin(_clock * 0.55)) * maxf(graze, 0.3 * calm)
	turn("jaw", Vector3(-(0.13 * chew + 0.14 * _pain * alive + 0.07 * alarm * maxf(0.0, sin(_clock * 2.0)) + 0.09 * fallen), 0, 0))
	for i: int in 5:
		var late: float = i * 0.45
		var side: float = (sin(_clock * 0.8 - late) * 0.035 * alive + sin(beat - late) * 0.020 * going) * (1.0 + i * 0.15)
		turn("tail%d" % i, Vector3(-dip * (0.7 if i == 0 else 0.0) + 0.05 * brace * float(i == 0) + 0.012 * sin(beat * 2.0 - late) * going + breath * 0.004 + fallen * [0.17, 0.02, -0.03, -0.06, -0.05][i], side + whip * [0.50, 0.42, 0.36, 0.30, 0.24][i] + fallen * 0.07, 0))


## How long a foot stays on the ground: long in a walk, short in a trot. In that time the body moves 0.64 m, as far as the short legs reach.
func _stay() -> float:
	return clampf(0.64 / (0.66 + 0.27 * _pace), 0.30, 0.66)


func _at(leg: Dictionary) -> float:
	return fposmod(_phase + lerpf(float(leg.at), float(leg.trot), _trot), 1.0)


func _pose_legs(stride: float) -> void:
	var fallen: float = smoothstep(0.0, 1.0, _mix[Act.DEAD])
	var stay: float = _stay()
	for i: int in LEGS.size():
		var leg: Dictionary = LEGS[i]
		var p: float = _at(leg)
		var reach: float = stride * stay * _going
		var ahead: float
		var lift: float = 0.0
		if p < stay:
			ahead = lerpf(0.5, -0.5, p / stay) * reach
		else:
			var s: float = (p - stay) / (1.0 - stay)
			ahead = lerpf(-0.5, 0.5, s * s * (3.0 - 2.0 * s)) * reach
			lift = sin(s * PI) * lerpf(0.10, 0.17, _trot) * _going
		# Bracing, the front feet stand a little forward and the hind feet a little back.
		ahead += (-0.06 if leg.hind else 0.07) * _mix[Act.BRACE]
		# Lying down, all feet are drawn in under the body.
		ahead += (0.16 if leg.hind else 0.05) * fallen
		var goal: Vector3 = rest(leg.end) + Vector3(0, lift, -ahead)
		# The model stands at the height of the ground under the feet and leans; each foot makes up the rest.
		var here: Vector3 = model.transform * goal
		goal.y += clampf((_smooth[i] * (1.0 - fallen) - here.y + (rest(leg.end).y + lift) * model.scale.y) / model.scale.y, -0.3, 0.45)
		var heel: float = 0.0
		if leg.hind:
			# The heel comes up at the end of a step.
			heel = -(0.32 * smoothstep(0.55, 1.0, p / stay) if p < stay else 0.32 * (1.0 - smoothstep(0.0, 0.7, (p - stay) / (1.0 - stay)))) * _going
			var sole: Vector3 = rest(leg.flat) - rest(leg.end)
			goal += sole - sole.rotated(Vector3.RIGHT, heel)
		_reach(leg, goal, heel)


## Bends a leg so that its end comes to this place. It works in the side view; sideways the leg keeps its shape.
func _reach(leg: Dictionary, goal: Vector3, heel: float) -> void:
	var hip: Vector3 = spot(leg.from, rest(leg.up) - rest(leg.from))
	var upper: Vector3 = rest(leg.low) - rest(leg.up)
	var lower: Vector3 = rest(leg.end) - rest(leg.low)
	var a: float = Vector2(upper.z, upper.y).length()
	var b: float = Vector2(lower.z, lower.y).length()
	var way: Vector2 = Vector2(goal.z - hip.z, goal.y - hip.y)
	var far: float = clampf(way.length(), absf(a - b) + 0.02, (a + b) * 0.998)
	var at_hip: float = acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	# Knees point forward (-Z), elbows backward.
	var bend: float = -1.0 if leg.hind else 1.0
	var line: float = atan2(way.x, -way.y)          # 0 is straight down, positive is backward
	var upper_now: float = line + bend * at_hip
	var knee: Vector2 = Vector2(sin(upper_now), -cos(upper_now)) * a
	var rest_of: Vector2 = way.normalized() * far - knee
	var lower_now: float = atan2(rest_of.x, -rest_of.y)
	# Turning by x around the X axis moves a hanging leg backward for negative x.
	var turn_up: float = -wrapf(upper_now - atan2(upper.z, -upper.y), -PI, PI)
	var turn_low: float = -wrapf(lower_now - atan2(lower.z, -lower.y), -PI, PI)
	turn(leg.up, Vector3(turn_up - _lean(leg.from), 0, 0))
	turn(leg.low, Vector3(turn_low - turn_up, 0, 0))
	turn(leg.end, Vector3((heel if leg.hind else 0.0) - model.rotation.x - turn_low, 0, 0))
	if leg.hind:
		turn(leg.flat, Vector3(-heel, 0, 0))


## How far a joint leans forward or back in all, without the legs.
func _lean(bone: String) -> float:
	var ahead: Vector3 = -skeleton.get_bone_global_pose(_bones[bone]).basis.z
	return asin(clampf(ahead.y, -1.0, 1.0))


## Measures the ground under all four feet now and then, and follows it smoothly.
func _feel_four(delta: float, on: bool) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 0.07
		for i: int in 4:
			_ground[i] = 0.0
			if on and world != null and is_inside_tree() and world.kind == "round":
				var at: Vector3 = get_parent_node_3d().global_transform * (rest(LEGS[i].end) * Vector3(1, 0, 1) * model.scale.x)
				var ground: Vector3 = world.ground_under(at, 0.7, 0.7)
				if ground.is_finite():
					_ground[i] = clampf((ground - at).dot(world.up_at(at)), -0.5, 0.5)
	for i: int in 4:
		_smooth[i] = lerpf(_smooth[i], _ground[i], clampf(delta * 9.0, 0.0, 1.0))


## Where a foot is now, in the space of this node. Used by tests.
func foot(i: int) -> Vector3:
	var leg: Dictionary = LEGS[i]
	return model.transform * (spot(leg.flat, Vector3.ZERO) if leg.hind else spot(leg.end, Vector3.ZERO))


func foot_at_rest(i: int) -> float:
	return rest(LEGS[i].flat if LEGS[i].hind else LEGS[i].end).y * model.scale.y


## Whether this foot should be standing on the ground now. Used by tests.
func stands(i: int) -> bool:
	return _at(LEGS[i]) < _stay()


func beak() -> Vector3:
	return model.transform * spot("head", BEAK)
