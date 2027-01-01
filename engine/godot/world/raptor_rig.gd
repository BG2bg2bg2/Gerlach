class_name RaptorRig
extends BoneRig
## The alien raptor. It faces -Z and its feet are at the origin.
## The model was made in the standing pose, so the legs turn relative to STAND.

const TINTS: Array[Color] = [Color(1, 1, 1), Color(0.80, 0.90, 1.0), Color(1.0, 0.90, 0.78)]
const STAND: Array[float] = [0.6, -1.3, 0.95, -0.25]
const JAW_SHUT: float = 0.0

var _step: float = 0.0
var _clock: float = 0.0
var _dead: float = 0.0
var _bite: float = 0.0
var _alarm: float = 0.0
var _pain: float = 0.0
var _pace: float = 0.0                  # changes slowly, so the neck does not follow every hiccup
var _going: float = 0.0
var _ride: float = 0.0                  # how high the body is on average while running


func setup(id: int) -> void:
	_clock = id * 1.7
	use_model("raptor", 260.0)
	var tint: Color = TINTS[id % TINTS.size()]
	if tint != Color(1, 1, 1):
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for i: int in m.mesh.get_surface_count():
				var skin: BaseMaterial3D = m.mesh.surface_get_material(i).duplicate()
				skin.albedo_color = tint
				m.set_surface_override_material(i, skin)
	model.scale = Vector3.ONE * (0.95 + 0.05 * (id % 3))
	animate(0.0, 0.0, Creatures.IDLE)


## Loads the model ahead of time, so that the first raptor does not cause a hitch.
static func prepare() -> void:
	BoneRig.scene("raptor")


func flinch() -> void:
	_pain = 1.0


## Height of the lower foot above the ground. Used by tests.
func foot_height() -> float:
	return model.position.y - sink + _lowest()


func _lowest() -> float:
	return (minf(spot("toes0", Vector3.ZERO).y, spot("toes1", Vector3.ZERO).y) - rest("toes0").y) * model.scale.y


func animate(delta: float, speed: float, state: int) -> void:
	_clock += delta
	var dead: bool = state == Creatures.DEAD
	_dead = move_toward(_dead, 1.0 if dead else 0.0, delta * 2.2)
	_bite = lerpf(_bite, 1.0 if state == Creatures.WINDUP else 0.0, clampf(delta * (9.0 if state == Creatures.WINDUP else 16.0), 0.0, 1.0))
	_alarm = lerpf(_alarm, 1.0 if state == Creatures.ALERT else 0.0, clampf(delta * 8.0, 0.0, 1.0))
	_pain = move_toward(_pain, 0.0, delta * 3.5)
	var calmly: float = 1.0 - exp(-delta * 5.0)
	_pace = lerpf(_pace, 0.0 if dead else clampf(speed / 7.5, 0.0, 1.0), calmly)
	_going = lerpf(_going, clampf(speed / 1.2, 0.0, 1.0), calmly)
	var pace: float = _pace
	_step += delta * (0.0 if speed < 0.15 or dead else 3.2 + speed * 1.15)
	var breath: float = sin(_clock * 2.2) * (1.0 - _dead)
	var going: float = _going * (1.0 - _dead)
	var calm: float = (1.0 - going) * (1.0 - _alarm) * (1.0 - _bite) * (1.0 - _dead)
	model.rotation = Vector3(-0.07 * pace + _pain * 0.12, 0, _dead * 1.45)
	model.position = Vector3(_dead * 0.9, _dead * 0.22, 0)
	var sway: float = sin(_step) * 0.05 * going
	turn("body", Vector3(breath * 0.006, sway, sin(_step) * 0.035 * going))
	# The neck stretches forward in a run and strikes when biting.
	var neck: float = -0.42 * pace + breath * 0.02 + _alarm * 0.22 - _bite * 0.62 + _pain * 0.35 - _dead * 0.5
	var gaze: float = sin(_clock * 0.7) * 0.38 * calm
	turn("neck", Vector3(neck * 0.55, gaze * 0.4 - sway, 0))
	turn("neck2", Vector3(neck * 0.45, gaze * 0.6, 0))
	turn("head", Vector3(0.38 * pace - _alarm * 0.1 + _bite * 0.50 + _dead * 0.3 + sin(_clock * 3.0) * 0.05 * _alarm, gaze * 0.5, sin(_clock * 0.43) * 0.10 * calm))
	turn("jaw", Vector3(JAW_SHUT - (breath * 0.015 + 0.42 * _alarm + 0.62 * _bite + 0.30 * _pain + 0.08 * pace + 0.20 * _dead), 0, 0))
	for i: int in 4:
		turn("tail%d" % i, Vector3(-0.02 + 0.03 * pace + breath * 0.012 + 0.05 * _alarm - 0.05 * _dead, (sin(_clock * 1.6 - i * 0.7) * 0.09 + sin(_step - i * 0.5) * 0.07 * going) * (1.0 - _dead), 0))
	var toes: Vector3 = rest("toes1") * model.scale.x
	feel_ground(delta, [Vector3(-toes.x, 0, toes.z - 0.05), Vector3(toes.x, 0, toes.z - 0.05)], not dead)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var phase: float = _step + (PI if i == 0 else 0.0)
		turn("arm%d" % i, Vector3(0.12 * sin(phase) * going - 0.25 * _alarm - 0.30 * _bite + 0.25 * pace, 0, side * (0.05 + 0.30 * _alarm)))
		turn("fore%d" % i, Vector3(0.10 * pace + 0.35 * _bite + breath * 0.02, 0, 0))
		turn("hand%d" % i, Vector3(-0.15 * pace + 0.40 * _alarm, 0, 0))
		var swing: float = sin(phase) * lerpf(0.3, 0.72, pace) * going
		var lift: float = pow(maxf(0.0, cos(phase)), 1.6) * lerpf(0.4, 0.95, pace) * going
		var thigh: float = STAND[0] + (0.10 * side) * (1.0 - going) * (1.0 - _dead) + swing + lift * 0.35 + _dead * 0.4 * float(i)
		var shin: float = STAND[1] - lift * 0.75
		var foot: float = STAND[2] + lift * 0.3 - swing * 0.35
		# On a slope the uphill leg bends more. It is bent already, so it needs less than a straight one.
		var up: float = lifts[i] * 0.95
		thigh += up
		shin -= up * 2.0
		foot += up * 1.4
		turn("thigh%d" % i, Vector3(thigh - STAND[0], 0, 0))
		turn("shin%d" % i, Vector3(shin - STAND[1], 0, 0))
		turn("foot%d" % i, Vector3(foot - STAND[2], 0, 0))
		turn("toes%d" % i, Vector3(-(thigh + shin + foot) - lift * 0.5 - STAND[3], 0, 0))
	if not dead:
		# The lower foot is exactly on the ground. Changing from one foot to the other goes smoothly while walking.
		var a: float = spot("toes0", Vector3.ZERO).y * model.scale.y
		var b: float = spot("toes1", Vector3.ZERO).y * model.scale.y
		var soft: float = maxf(0.001, 0.10 * going)
		var mix: float = maxf(soft - absf(a - b), 0.0) / soft
		var high: float = rest("toes0").y * model.scale.y - minf(a, b) + mix * mix * soft * 0.25
		# A runner glides: the legs do the work and the body stays nearly level.
		_ride = lerpf(_ride, high, 1.0 - exp(-delta * 4.0)) if going > 0.05 else high
		model.position.y = sink + lerpf(high, _ride, 0.75 * pace)
