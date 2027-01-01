class_name SuchomimusRig
extends BoneRig
## The boss of the first time period. It faces -Z and its feet are at the origin.
## Each attack has a pose that builds up (the warning) and a quick move when it strikes. See spec/boss.md.

const STRIKE_S: float = 0.34
# What every pose does, in radians: neck, head and jaw up or down, body pitch, drop in metres, arms forward, arms out, tail up or down.
#                    neck   head   jaw    body   drop  arms   out    tail
const CALM: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const POSES: Dictionary = {
	Creatures.ALERT: [0.46, 0.34, 0.66, 0.10, 0.0, 0.35, 0.35, 0.05],
	Creatures.WINDUP: [0.40, -0.62, 0.46, -0.04, 0.16, -0.2, 0.1, 0.06],
	Creatures.CLAW: [0.22, -0.16, 0.12, 0.20, 0.0, 1.15, 0.85, 0.0],
	Creatures.TAIL: [0.05, 0.0, 0.10, -0.03, 0.10, 0.0, 0.1, -0.10],
	Creatures.STOMP: [0.30, 0.05, 0.40, 0.30, -0.12, 0.45, 0.30, 0.22],
	Creatures.BRACE: [-0.42, 0.34, 0.20, -0.08, 0.28, -0.35, 0.15, -0.16],
	Creatures.CHARGE: [-0.34, 0.24, 0.42, -0.05, 0.10, -0.45, 0.10, -0.10],
	Creatures.WORN_OUT: [-0.52, -0.06, 0.34, -0.10, 0.30, 0.10, 0.05, 0.12],
	Creatures.DEAD: [-0.45, 0.10, 0.22, 0.0, 0.0, 0.2, 0.1, 0.0],
}
const STRIKES: Dictionary = {
	Creatures.WINDUP: [-0.62, 0.50, 0.05, -0.12, 0.12, 0.0, 0.0, -0.05],
	Creatures.CLAW: [-0.14, 0.0, 0.25, -0.16, 0.14, -0.55, -0.20, 0.0],
	Creatures.TAIL: [0.10, 0.0, 0.20, 0.0, 0.12, 0.0, 0.0, -0.05],
	Creatures.STOMP: [-0.30, 0.10, 0.55, -0.13, 0.34, -0.3, 0.2, -0.12],
}

signal stepped(strength: float)          # a foot came down

var dip: float = 0.0                     # a scene can hold it under water, in metres
var _now: Array = CALM.duplicate()
var _step: float = 0.0
var _clock: float = 0.0
var _dead: float = 0.0
var _pain: float = 0.0
var _pace: float = 0.0
var _going: float = 0.0
var _whip: float = 0.0                   # tail to the side, -1 to 1
var _strike: float = 0.0                 # seconds left of a strike
var _striking: int = 0
var _last: int = Creatures.IDLE
var _ride: float = 0.0


func setup(id: int) -> void:
	_clock = id * 1.7
	use_model("suchomimus", 420.0)
	foot_reach = 0.9
	animate(0.0, 0.0, Creatures.IDLE)


static func prepare() -> void:
	BoneRig.scene("suchomimus")


func flinch() -> void:
	_pain = minf(1.0, _pain + 0.35)


func foot_height() -> float:
	return model.position.y - sink + _lowest()


func _lowest() -> float:
	return minf(spot("toes0", Vector3.ZERO).y, spot("toes1", Vector3.ZERO).y) - rest("toes0").y


func animate(delta: float, speed: float, state: int) -> void:
	_clock += delta
	if state != _last:
		if STRIKES.has(_last) and state == Creatures.REST:
			_strike = STRIKE_S
			_striking = _last
		_last = state
	_strike = maxf(0.0, _strike - delta)
	var dead: bool = state == Creatures.DEAD
	_dead = move_toward(_dead, 1.0 if dead else 0.0, delta * 0.9)
	_pain = move_toward(_pain, 0.0, delta * 3.0)
	# Slow into a pose, quick out of it when striking.
	var want: Array = STRIKES[_striking] if _strike > 0.0 else POSES.get(state, CALM)
	var quick: float = 1.0 - exp(-delta * (24.0 if _strike > 0.0 else 5.5))
	for i: int in want.size():
		_now[i] = lerpf(_now[i], want[i], quick)
	var tail_goal: float = 0.0
	if state == Creatures.TAIL:
		tail_goal = -1.15
	elif _strike > 0.0 and _striking == Creatures.TAIL:
		tail_goal = 1.25
	_whip = lerpf(_whip, tail_goal, 1.0 - exp(-delta * (17.0 if _strike > 0.0 else 4.0)))
	var calmly: float = 1.0 - exp(-delta * 4.0)
	_pace = lerpf(_pace, 0.0 if dead else clampf(speed / 12.0, 0.0, 1.0), calmly)
	_going = lerpf(_going, clampf(speed / 1.4, 0.0, 1.0), calmly)
	var alive: float = 1.0 - _dead
	var going: float = _going * alive
	var before: float = _step
	_step += delta * (0.0 if speed < 0.15 or dead else 1.7 + speed * 0.52)
	if going > 0.4 and floori(before / PI) != floori(_step / PI):
		stepped.emit(0.35 + 0.65 * _pace)
	var breath: float = sin(_clock * (4.2 if state == Creatures.WORN_OUT else 1.3)) * alive
	var tired: float = 1.0 if state == Creatures.WORN_OUT else 0.25
	var sway: float = sin(_step) * 0.045 * going
	var calm: float = (1.0 - going) * alive * (1.0 if state in [Creatures.IDLE, Creatures.ROAM, Creatures.REST, Creatures.CHASE] else 0.0)
	var roar: float = sin(_clock * 34.0) * 0.018 if state == Creatures.ALERT else 0.0
	model.rotation = Vector3(float(_now[3]) * alive + 0.02 * _pain, _whip * 0.28 * alive, _dead * 1.38)
	turn("body", Vector3(0, sway, sin(_step) * 0.03 * going))
	turn("chest", Vector3(breath * 0.012 * (1.0 + tired), -sway * 1.4 - _whip * 0.10, -sin(_step) * 0.03 * going))
	var neck: float = float(_now[0]) + 0.02 * breath + 0.12 * _pain
	var gaze: float = sin(_clock * 0.45) * 0.26 * calm
	turn("neck", Vector3(neck * 0.5, gaze * 0.4 - sway - _whip * 0.16, 0))
	turn("neck2", Vector3(neck * 0.5, gaze * 0.6 - _whip * 0.14, 0))
	turn("head", Vector3(float(_now[1]) - neck * 0.35 + roar, gaze * 0.5, sin(_clock * 0.31) * 0.05 * calm + roar))
	turn("jaw", Vector3(-maxf(0.0, float(_now[2]) + breath * 0.05 * tired + 0.10 * _pain + roar), 0, 0))
	for i: int in 4:
		var wave: float = (sin(_clock * 0.9 - i * 0.7) * 0.05 + sin(_step - i * 0.55) * 0.06 * going) * alive
		turn("tail%d" % i, Vector3(float(_now[7]) * 0.35 + breath * 0.008, wave + _whip * [0.20, 0.30, 0.38, 0.42][i], 0))
	feel_ground(delta, [Vector3(-rest("toes1").x, 0, rest("toes1").z - 0.2), Vector3(rest("toes1").x, 0, rest("toes1").z - 0.2)], not dead)
	# One foot scrapes the ground before a charge.
	var scrape: float = maxf(0.0, sin(_clock * 7.0)) if state == Creatures.BRACE else 0.0
	# A lower body needs bent knees: the hips sink and the feet stay where they are.
	var drop: float = maxf(0.0, float(_now[4])) * alive
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var phase: float = _step + (PI if i == 0 else 0.0)
		var reach: float = float(_now[5])
		turn("arm%d" % i, Vector3(0.08 * sin(phase) * going + reach * (1.0 if i == 1 or state != Creatures.CLAW else 0.5), 0, side * (0.04 + float(_now[6]))))
		turn("fore%d" % i, Vector3(maxf(0.0, reach) * 0.5 + breath * 0.015, 0, 0))
		turn("hand%d" % i, Vector3(-reach * 0.35, 0, 0))
		var swing: float = sin(phase) * lerpf(0.26, 0.55, _pace) * going
		var lift: float = pow(maxf(0.0, cos(phase)), 1.6) * lerpf(0.35, 0.80, _pace) * going + (scrape * 0.35 if i == 1 else 0.0)
		if state == Creatures.STOMP and i == 1:
			lift += clampf(float(_now[3]) / 0.30, 0.0, 1.0) * 0.9
		var bend: float = lifts[i] * 0.42 + drop * 0.55
		var thigh: float = swing + lift * 0.45 + bend + _dead * 0.35 * i - float(_now[3]) * alive
		var shin: float = -lift * 0.85 - bend * 2.0
		var foot: float = lift * 0.35 - swing * 0.35 + bend * 1.35
		turn("thigh%d" % i, Vector3(thigh, 0, 0))
		turn("shin%d" % i, Vector3(shin, 0, 0))
		turn("foot%d" % i, Vector3(foot, 0, 0))
		turn("toes%d" % i, Vector3(-(thigh + shin + foot) - float(_now[3]) * alive - lift * 0.45, 0, 0))
	if dead:
		# On its side, resting on the ribs.
		model.position = Vector3(_dead * 1.6, _dead * 0.62, 0)
		return
	var pitched: Basis = Basis.from_euler(Vector3(float(_now[3]), 0, 0))
	var a: float = (pitched * spot("toes0", Vector3.ZERO)).y
	var b: float = (pitched * spot("toes1", Vector3.ZERO)).y
	var soft: float = maxf(0.001, 0.22 * going)
	var mix: float = maxf(soft - absf(a - b), 0.0) / soft
	var high: float = rest("toes0").y - minf(a, b) + mix * mix * soft * 0.25
	_ride = lerpf(_ride, high, 1.0 - exp(-delta * 4.0)) if going > 0.05 else high
	model.position = Vector3(0, sink - dip + lerpf(high, _ride, 0.7 * _pace), 0)


## Where the middle of the mouth is now, in the world. For effects.
func mouth() -> Vector3:
	return model.global_transform * spot("jaw", Vector3(0, 0, -1.4))
