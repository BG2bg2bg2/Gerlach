class_name BodyRig
extends BoneRig
## The body of a player, a man or a woman. It faces -Z, and its origin is 0.9 m above the feet.
## Turning a joint forward around X swings that limb to the front.

const FEET: float = 0.9

var woman: bool = false
var _rest_arm: float = 0.0              # how far outward the arms and legs of the model hang
var _rest_leg: float = 0.0
var _sole: Array[Vector3] = []          # heel and toes, seen from the ankle
var _step: float = 0.0
var _clock: float = 0.0
var _lean: float = 0.0
var _hand: Node3D
var _item: String = ""
var _work: float = 0.0
var _stab: bool = false
var _pose: Dictionary = {}              # every angle glides to its goal


func setup(id: int, p_woman: bool = false) -> void:
	woman = p_woman
	_clock = id % 100 * 1.3
	use_model("woman" if woman else "man", 220.0)
	model.position.y = -FEET
	var arm: Vector3 = rest("fore_r") - rest("arm_r")
	var leg: Vector3 = rest("foot_r") - rest("thigh_r")
	_rest_arm = atan2(arm.x, -arm.y)
	_rest_leg = atan2(leg.x, -leg.y)
	var high: float = rest("foot_r").y
	_sole = [Vector3(0, -high, 0.06), Vector3(0, -high, -0.19)]
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	holder.bone_name = "hand_r"
	skeleton.add_child(holder)
	_hand = Node3D.new()
	_hand.position = Vector3(0.0, -0.085, -0.045) * (0.88 if woman else 1.0)
	holder.add_child(_hand)
	_item = ""
	_pose.clear()


## Shows an item in the right hand.
func hold(item: String, items: Dictionary) -> void:
	if item == _item:
		return
	_item = item
	_stab = item.ends_with("spear")
	for old: Node in _hand.get_children():
		old.queue_free()
	if item != "":
		_hand.add_child(ItemModels.held(item, Color(str(items[item].color))))


## How far the lowest part of the feet is below the middle of the body, on flat ground.
func foot_depth() -> float:
	return -(model.position.y - sink + _lowest())


func _lowest() -> float:
	var low: float = INF
	for foot: String in ["foot_l", "foot_r"]:
		for point: Vector3 in _sole:
			low = minf(low, spot(foot, point).y)
	return low


func animate(delta: float, speed: float, doing: int, look: float) -> void:
	var dead: bool = doing & Player.FLAG_DEAD != 0
	var swim: bool = doing & Player.FLAG_SWIM != 0 and not dead
	var flat: bool = doing & Player.FLAG_LIE != 0 and not dead and not swim
	var low: bool = doing & Player.FLAG_CROUCH != 0 and not dead and not swim and not flat
	var air: bool = doing & Player.FLAG_AIR != 0 and not swim and not dead and not flat
	_clock += delta
	_step += delta * (clampf(speed, 0.0, 10.0) * (1.4 if swim else (3.2 if flat else 1.15)) + (1.5 if speed > 0.3 else 0.0))
	var pace: float = clampf(speed / 7.0, 0.0, 1.0)        # 1 is a full run
	var going: float = clampf(speed / 1.5, 0.0, 1.0)
	var breath: float = sin(_clock * 1.9) * (0.0 if dead else 1.0)
	_lean = lerp_angle(_lean, PI * 0.5 if dead else (-1.35 * clampf(speed / 2.0, 0.1, 1.0) if swim else (-PI * 0.5 if flat else 0.0)), clampf(delta * 7.0, 0.0, 1.0))
	rotation.x = _lean
	position.y = lerpf(position.y, -0.76 if dead or flat else 0.0, clampf(delta * 9.0, 0.0, 1.0))

	# The trunk leans into a run, turns against the legs, and bends when low
	var bend: float = -0.05 - 0.20 * pace * going - (0.50 if low else 0.0) + 0.012 * breath
	if swim or flat or dead:
		bend = 0.10 if swim or flat else 0.0
	var twist: float = sin(_step) * 0.16 * going * (0.0 if flat else 1.0)
	_glide(delta, "spine", bend * 0.5)
	_glide(delta, "chest", bend * 0.5)
	turn("hips", Vector3(0, twist * 0.5, 0))
	turn("spine", Vector3(_pose.spine, -twist * 0.6, 0))
	turn("chest", Vector3(_pose.chest, -twist * 0.7, 0))
	var nod: float = 0.0 if dead else clampf(look * 0.75 - float(_pose.spine) - float(_pose.chest) - _lean * 0.65, -0.95, 0.95)
	_glide(delta, "head", nod)
	turn("neck", Vector3(float(_pose.head) * 0.4, 0, 0))
	turn("head", Vector3(float(_pose.head) * 0.6, twist * 0.5, 0))

	feel_ground(delta, [Vector3(-0.11, -FEET, -0.04), Vector3(0.11, -FEET, -0.04)], not (swim or flat or dead or air))
	for i: int in 2:
		var n: String = "l" if i == 0 else "r"
		var side: float = -1.0 if i == 0 else 1.0
		var phase: float = _step + (PI if i == 0 else 0.0)
		_leg(delta, n, side, phase, pace, going, swim, low, flat, air, dead)
		_arm(delta, n, side, phase, pace, going, doing, swim, low, flat, air, dead, breath)

	model.position.y = -FEET
	if not (swim or flat or dead or air):
		# The lowest foot stands on the ground, with a small hop in a run.
		model.position.y = sink - _lowest() - FEET + absf(cos(_step)) * 0.045 * pace * going


func _glide(delta: float, key: String, goal: float, quick: float = 12.0) -> void:
	_pose[key] = lerpf(float(_pose.get(key, goal)), goal, clampf(delta * quick, 0.0, 1.0))


func _leg(delta: float, n: String, side: float, phase: float, pace: float, going: float, swim: bool, low: bool, flat: bool, air: bool, dead: bool) -> void:
	var swing: float = sin(phase) * going
	var lift: float = maxf(0.0, cos(phase)) * going      # while this foot travels forward
	var hip: float = swing * lerpf(0.42, 0.82, pace) + 0.10 * pace * going
	var knee: float = -0.06 - lift * lerpf(0.75, 1.55, pace) - 0.22 * pace * going
	var foot: float = -(hip + knee) * 0.75 - maxf(0.0, -swing) * 0.35 * pace
	var out: float = 0.03
	if low:
		hip = 1.25 + swing * 0.35 + 0.22 * side
		knee = -1.95 - lift * 0.35 + 0.12 * side
		foot = -(hip + knee) - maxf(0.0, -swing) * 0.2
		out = 0.12
	elif swim:
		hip = sin(_step * 2.2 + (PI if side > 0.0 else 0.0)) * 0.30
		knee = -0.18 - maxf(0.0, -hip) * 0.6
		foot = -0.7
	elif flat:
		hip = 0.05 + maxf(0.0, swing) * 0.55
		knee = -0.10 - maxf(0.0, swing) * 1.0
		foot = -0.9
		out = 0.12 + maxf(0.0, swing) * 0.35
	elif air:
		hip = 0.55 + 0.30 * side
		knee = -0.95 + 0.25 * side
		foot = -0.35
	elif dead:
		hip = 0.10 + 0.12 * side
		knee = -0.18 + 0.10 * side
		foot = -0.4
		out = 0.10
	# Moving legs follow exactly; a change of posture glides.
	var quick: float = 26.0 if going > 0.5 else 12.0
	_glide(delta, "hip_" + n, hip, quick)
	_glide(delta, "knee_" + n, knee, quick)
	_glide(delta, "foot_" + n, foot, quick)
	_glide(delta, "out_" + n, out)
	var up: float = bend_for(lifts[0 if side < 0.0 else 1], 0.43)
	turn_to("thigh_" + n, Quaternion(Vector3.RIGHT, float(_pose["hip_" + n]) + up) * Quaternion(Vector3.BACK, side * (float(_pose["out_" + n]) - _rest_leg)))
	turn("shin_" + n, Vector3(float(_pose["knee_" + n]) - up * 2.0, 0, 0))
	# The sole stays level when the leg moves sideways.
	turn("foot_" + n, Vector3(clampf(float(_pose["foot_" + n]) + up, -1.0, 0.95), 0, -side * (float(_pose["out_" + n]) - _rest_leg)))


func _arm(delta: float, n: String, side: float, phase: float, pace: float, going: float, doing: int, swim: bool, low: bool, flat: bool, air: bool, dead: bool, breath: float) -> void:
	var shoulder: float = -sin(phase) * lerpf(0.32, 0.75, pace) * going + 0.03 + breath * 0.01
	var elbow: float = 0.22 + (0.95 * pace + 0.15) * going - sin(phase) * 0.25 * going
	var out: float = 0.13
	var hand: float = 0.0
	var tilt: float = -0.70                               # how far a held item leans forward from upright
	var level: bool = false                               # keep the item at that angle, whatever the arm does
	var flipped: bool = false
	var quick: float = 26.0 if going > 0.5 else 12.0
	if low:
		shoulder += 0.45
		elbow += 0.55
	if swim:
		shoulder = -_step * 0.9 + (PI if side < 0.0 else 0.0)
		elbow = 0.35
		out = 0.25
	elif flat:
		shoulder = 2.35 + sin(phase) * 0.45 * going
		elbow = 0.75 - sin(phase) * 0.45 * going
		out = 0.40
	elif air:
		shoulder = 0.35
		elbow = 0.8
		out = 0.75
	elif dead:
		shoulder = 0.25
		elbow = 0.35
		out = 0.65
	if side > 0.0 and not (swim or flat or dead) and _item != "":
		shoulder = shoulder * 0.25 + (0.12 if _stab else 0.10)
		elbow = 0.62 if _stab else 0.95
		level = true
		if _stab:
			tilt = -1.42
		if doing & Player.FLAG_WORK:
			_work += delta * 7.5
			var up: float = absf(sin(_work))
			quick = 40.0
			if _stab:
				shoulder = 0.10 + up * 0.85
				elbow = 1.05 - up * 0.75
			else:
				shoulder = 0.65 + up * 1.35
				elbow = 0.35 + up * 0.75
				level = false
		else:
			_work = 0.0
		if _stab and doing & Player.FLAG_AIM:
			# Arm up and back to throw, with the spear pointing forward over the shoulder.
			shoulder = 2.05
			elbow = 1.05
			out = 0.50
			flipped = true
			tilt = -1.50
	elif side > 0.0 and doing & Player.FLAG_WORK and not (swim or flat or dead):
		_work += delta * 7.5
		shoulder = 0.7 + absf(sin(_work)) * 0.9
		elbow = 0.7
		quick = 40.0
	# Swimming turns the arms round and round; take the short way to the next pose.
	_pose["shoulder_" + n] = shoulder + angle_difference(shoulder, float(_pose.get("shoulder_" + n, shoulder)))
	_glide(delta, "shoulder_" + n, shoulder, quick)
	_glide(delta, "elbow_" + n, elbow, quick)
	_glide(delta, "wide_" + n, out)
	var down: float = -side * (_rest_arm - float(_pose["wide_" + n]))
	turn_to("arm_" + n, Quaternion(Vector3.RIGHT, float(_pose["shoulder_" + n])) * Quaternion(Vector3.BACK, down))
	# The elbow and the wrist bend forward, whichever way the arm hangs.
	var axis: Vector3 = Quaternion(Vector3.BACK, -down) * Vector3.RIGHT
	turn_to("fore_" + n, Quaternion(axis, float(_pose["elbow_" + n])))
	if side > 0.0 and _item != "":
		var arm: float = float(_pose["shoulder_" + n]) + float(_pose["elbow_" + n]) + float(_pose.spine) + float(_pose.chest)
		var grip: float = PI * 0.5 if flipped else -PI * 0.5
		if level:
			hand = clampf(angle_difference(arm + grip, tilt), -0.75, 0.75)
		_hand.rotation.x = grip
	_glide(delta, "hand_" + n, hand, quick)
	turn_to("hand_" + n, Quaternion(axis, float(_pose["hand_" + n])))
