class_name OuranosaurusRig
extends BoneRig
## Ouranosaurus. It faces -Z and its feet are at the origin. It walks and runs on four legs: the newest study of its bones says it was a four-legged animal.
## Every foot has a place on the ground, and the leg bends to reach it, so feet do not slide. "warming" lets the sail glow.

enum Act { NONE, GRAZE, ALERT, SWIPE, DEAD }

const TROT_FROM: float = 3.2            # faster than this opposite legs move together
const BEAK: Vector3 = Vector3(0, -0.12, -0.74)  # the tip of the beak, seen from the head joint
const LEGS: Array[Dictionary] = [
	{"up": "thigh0", "low": "shin0", "end": "foot0", "flat": "toes0", "from": "body", "hind": true, "at": 0.0, "trot": 0.0},
	{"up": "thigh1", "low": "shin1", "end": "foot1", "flat": "toes1", "from": "body", "hind": true, "at": 0.5, "trot": 0.5},
	{"up": "arm0", "low": "fore0", "end": "hand0", "flat": "", "from": "chest", "hind": false, "at": 0.22, "trot": 0.5},
	{"up": "arm1", "low": "fore1", "end": "hand1", "flat": "", "from": "chest", "hind": false, "at": 0.72, "trot": 1.0},
]

const ROLL: float = 1.72                # lying on its side
const LIE: float = 0.66
const WARM: Color = Color(1.0, 0.42, 0.10)
const COOL: Color = Color(0.45, 0.75, 1.0)

var warming: float = 0.0                # 1: the sail gives warmth and glows softly orange; -1: it cools, pale blue; 0: nothing
var _glow: float = 0.0                  # follows warming slowly
var _skin: StandardMaterial3D           # this animal's own skin, made when it glows for the first time
var act: int = Act.NONE                 # what it does besides walking
var _clock: float = 0.0
var _phase: float = 0.0                 # one full step of all legs is 1
var _pace: float = 0.0                  # speed, changing slowly
var _going: float = 0.0
var _rise: float = 0.0                  # 0 in a walk, 1 in a fast trot
var _step: float = 0.0                  # goes up by PI with every footfall that is heard, see OutdoorSounds
var _mix: Dictionary = {Act.GRAZE: 0.0, Act.ALERT: 0.0, Act.SWIPE: 0.0, Act.DEAD: 0.0}
var _swipe: float = 0.0                 # seconds since the swing began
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
	use_model("ouranosaurus", 300.0)
	model.scale = Vector3.ONE * (0.96 + 0.04 * (id % 3))
	var shown: MeshInstance3D = _shown()
	(shown.mesh.surface_get_material(0) as BaseMaterial3D).emission_enabled = false
	move(0.0, 0.0, Act.NONE)


static func prepare() -> void:
	BoneRig.scene("ouranosaurus")


func _shown() -> MeshInstance3D:
	return model.find_children("*", "MeshInstance3D", true, false)[0]


func _light_sail(delta: float) -> void:
	_glow = move_toward(_glow, clampf(warming, -1.0, 1.0), delta * 0.7)
	if _glow == 0.0 and (_skin == null or not _skin.emission_enabled):
		return
	if _skin == null:
		_skin = _shown().mesh.surface_get_material(0).duplicate()
		_skin.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_shown().set_surface_override_material(0, _skin)
	_skin.emission_enabled = _glow != 0.0
	_skin.emission = WARM if _glow > 0.0 else COOL
	_skin.emission_energy_multiplier = absf(_glow) * (0.55 + 0.10 * sin(_clock * 1.3)) * (1.0 if _glow > 0.0 else 0.6)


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
		Creatures.IDLE, Creatures.ROAM:
			_still = _still + delta if speed < 0.25 else 0.0
			if _still > 0.8 and sin(_clock * 0.23 + _id * 1.9) > -0.45:
				doing = Act.GRAZE
	# A swing that has begun is finished, also when it runs on already.
	if act == Act.SWIPE and _swipe < 1.1 and doing != Act.DEAD:
		doing = Act.SWIPE
	move(delta, speed, doing)


func move(delta: float, speed: float, doing: int) -> void:
	_clock += delta
	if doing == Act.SWIPE and act != Act.SWIPE:
		_swipe = 0.0
	act = doing
	_swipe += delta
	var calmly: float = 1.0 - exp(-delta * 4.0)
	var dead: bool = act == Act.DEAD
	for a: int in _mix:
		_mix[a] = lerpf(_mix[a], float(a == act), 1.0 - exp(-delta * (2.2 if a == Act.GRAZE else 6.0))) if a != Act.DEAD else move_toward(_mix[a], float(dead), delta * 1.1)
	_pain = move_toward(_pain, 0.0, delta * 2.5)
	var fast: float = 0.0 if dead else speed
	_pace = lerpf(_pace, fast, calmly)
	_going = lerpf(_going, clampf(fast / 0.5, 0.0, 1.0), calmly)
	_rise = lerpf(_rise, smoothstep(TROT_FROM - 1.0, TROT_FROM + 1.0, _pace), 1.0 - exp(-delta * 3.0))
	# Length of a full step grows with speed, as in real animals.
	var size: float = model.scale.x
	var stride: float = (0.80 + 0.36 * _pace) * size
	if fast > 0.05:
		_phase = fposmod(_phase + delta * fast / stride, 1.0)
		_step += delta * fast / stride * TAU * lerpf(2.0, 1.0, _rise)
	_feel_four(delta, not dead)
	_light_sail(delta)
	_pose_body()
	if dead or _mix[Act.DEAD] > 0.0:
		_lie_down()
	_pose_legs(stride / size)


func _pose_body() -> void:
	var fallen: float = _mix[Act.DEAD]
	var alive: float = 1.0 - fallen
	var graze: float = _mix[Act.GRAZE] * alive * (1.0 - _rise)
	var alarm: float = _mix[Act.ALERT] * alive
	var breath: float = sin(_clock * 1.5) * alive
	var beat: float = TAU * _phase
	var going: float = _going * alive
	var front: float = (_smooth[2] + _smooth[3]) * 0.5
	var back: float = (_smooth[0] + _smooth[1]) * 0.5
	# On a slope the whole body leans with the ground.
	var slope: float = atan2(front - back, 1.5 * model.scale.x) * alive
	model.rotation = Vector3(slope, 0, 0)
	var bob: float = (sin(beat * 2.0 + 0.6) * lerpf(0.010, 0.030, _rise) * going + breath * 0.004) * model.scale.x
	model.position = Vector3(0, back + bob - lerpf(0.065, 0.10, _rise) * model.scale.x * going, 0)
	var sway: float = sin(beat) * 0.035 * going
	# It keeps its back level: the stiff sail does not bend much.
	var chest_up: float = 0.03 * alarm + _pain * 0.04
	turn("body", Vector3(chest_up, sway, sin(beat) * 0.022 * going))
	turn("chest", Vector3(-0.08 * graze + breath * 0.008, -sway * 1.6, -sin(beat) * 0.02 * going))
	var calm: float = (1.0 - going) * (1.0 - alarm) * (1.0 - graze) * alive
	var gaze: float = sin(_clock * 0.31) * sin(_clock * 0.83) * 0.55 * calm + sin(_clock * 0.5) * 0.25 * graze
	var nod: float = sin(beat * 2.0) * 0.022 * going
	var neck: float = -0.12 * _rise + 0.30 * alarm - 0.74 * graze + nod + breath * 0.010 + _pain * 0.25 - fallen * 0.25
	turn("neck", Vector3(neck, gaze * 0.4 - sway * 0.6 + fallen * 0.10, 0))
	turn("neck2", Vector3(-0.10 * _rise + 0.16 * alarm - 0.52 * graze + nod * 0.5, gaze * 0.35 + fallen * 0.10, 0))
	turn("head", Vector3(0.14 * _rise - 0.34 * alarm + 0.34 * graze - nod * 1.5 - fallen * 0.1, gaze * 0.35, sin(_clock * 0.37) * 0.06 * calm))
	# Chewing goes in rounds with pauses in between.
	var chew: float = maxf(0.0, sin(_clock * 5.2)) * smoothstep(-0.2, 0.4, sin(_clock * 0.55)) * maxf(graze, 0.85 * calm)
	turn("jaw", Vector3(-(0.16 * chew + 0.16 * _pain + 0.10 * alarm * maxf(0.0, sin(_clock * 2.0)) + 0.05 * _rise + 0.12 * fallen), 0, 0))
	# The stiff tail swings mostly from its root. A defending animal whips it around to one side.
	var t: float = _swipe
	var whip: float = (-0.45 * smoothstep(0.0, 0.35, t) + 1.35 * smoothstep(0.35, 0.60, t) - 0.90 * smoothstep(0.75, 1.5, t)) * _mix[Act.SWIPE]
	for i: int in 5:
		var late: float = i * 0.45
		var side: float = (sin(_clock * 0.9 - late) * 0.030 * alive + sin(beat - late) * 0.014 * going) * (1.0 + i * 0.15)
		turn("tail%d" % i, Vector3(-chest_up * (0.75 if i == 0 else 0.06) + 0.015 * sin(beat * 2.0 - late) * going + breath * 0.004 - fallen * 0.03, side - fallen * 0.05 + whip * [0.38, 0.46, 0.42, 0.34, 0.26][i], 0))


## It sinks down and rolls onto its side, a little further than flat, until the edge of the sail rests on the ground.
func _lie_down() -> void:
	var t: float = _mix[Act.DEAD]
	var sunk: float = smoothstep(0.0, 0.55, t)
	var roll: float = smoothstep(0.35, 1.0, t)
	model.rotation.z = roll * ROLL
	model.position += Vector3(1.10 * roll, -0.55 * sunk * (1.0 - roll) + LIE * roll, 0) * model.scale.x


## When in a step this leg comes down. In a walk one after the other, in a trot opposite legs together.
func _when(i: int) -> float:
	return lerpf(LEGS[i].at, LEGS[i].trot, _rise)


func _stay() -> float:
	return lerpf(0.62, 0.27, smoothstep(1.7, 6.0, _pace))


func _pose_legs(stride: float) -> void:
	var fallen: float = _mix[Act.DEAD]
	# How long a foot stays on the ground: long in a walk, short in a run.
	var stay: float = _stay()
	for i: int in LEGS.size():
		var leg: Dictionary = LEGS[i]
		var p: float = fposmod(_phase + _when(i), 1.0)
		var reach: float = stride * stay * _going
		var ahead: float
		var lift: float = 0.0
		var curl: float = 0.0               # a front foot hangs back while it swings
		if p < stay:
			ahead = lerpf(0.5, -0.5, p / stay) * reach
		else:
			var s: float = (p - stay) / (1.0 - stay)
			ahead = lerpf(-0.5, 0.5, s * s * (3.0 - 2.0 * s)) * reach
			lift = sin(s * PI) * lerpf(0.12, 0.24, _rise) * _going
			curl = -lerpf(0.5, 0.8, _rise) * sin(s * PI) * _going
		var goal: Vector3 = rest(leg.end) + Vector3(0, lift, -ahead)
		# The model stands at the height of the ground under the hind feet and leans; each foot makes up the rest.
		var here: Vector3 = model.transform * goal
		goal.y += clampf((_smooth[i] - here.y + (rest(leg.end).y + lift) * model.scale.y) / model.scale.y, -0.25, 0.35) * (1.0 - fallen)
		var heel: float = 0.0
		if leg.hind:
			# The heel comes up at the end of a step.
			heel = -(0.55 * smoothstep(0.55, 1.0, p / stay) if p < stay else 0.55 * (1.0 - smoothstep(0.0, 0.7, (p - stay) / (1.0 - stay)))) * _going
			var sole: Vector3 = rest(leg.flat) - rest(leg.end)
			goal += sole - sole.rotated(Vector3.RIGHT, heel)
		if fallen > 0.0:
			goal = goal.lerp(rest(leg.end) + Vector3(0, 0.24 if leg.hind else 0.22, (-0.22 if int(leg.at * 4.0) < 2 else 0.05) * (1.0 if leg.hind else 0.8)), smoothstep(0.2, 1.0, fallen))
		_reach(leg, goal, heel if leg.hind else curl)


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
	var lean: float = _lean(leg.from)
	turn(leg.up, Vector3(turn_up - lean, 0, 0))
	turn(leg.low, Vector3(turn_low - turn_up, 0, 0))
	if leg.hind:
		turn(leg.end, Vector3(heel - turn_low, 0, 0))
		turn(leg.flat, Vector3(-heel, 0, 0))
	else:
		turn(leg.end, Vector3(heel - model.rotation.x - turn_low, 0, 0))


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
	return fposmod(_phase + _when(i), 1.0) < _stay()


func beak() -> Vector3:
	return model.transform * spot("head", BEAK)
