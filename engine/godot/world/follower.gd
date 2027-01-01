class_name Follower
extends RefCounted
## Moves something smoothly after a place that only changes 20 times a second.
## The speed is smooth too, so a walk that depends on it does not shiver.

const TIME: float = 0.09                # about how far behind it is, in seconds

var speed: float = 0.0
var _velocity: Vector3 = Vector3.ZERO
var _turn: Quaternion = Quaternion.IDENTITY
var _started: bool = false


func jump(node: Node3D, goal: Transform3D) -> void:
	node.global_transform = goal
	_velocity = Vector3.ZERO
	_turn = goal.basis.get_rotation_quaternion()
	speed = 0.0
	_started = true


func move(node: Node3D, goal: Transform3D, delta: float) -> void:
	if not _started:
		jump(node, goal)
		return
	# A spring without bounce: the velocity never jumps, also when the goal does.
	var pull: float = 2.0 / TIME
	var x: float = pull * delta
	var fade: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var off: Vector3 = node.global_position - goal.origin
	var push: Vector3 = (_velocity + off * pull) * delta
	_velocity = (_velocity - push * pull) * fade
	var place: Vector3 = goal.origin + (off + push) * fade
	# Two soft steps after each other, for the same reason.
	var soft: float = 1.0 - exp(-delta * 20.0)
	_turn = _turn.slerp(goal.basis.get_rotation_quaternion(), soft).normalized()
	var now: Quaternion = node.global_transform.basis.get_rotation_quaternion().slerp(_turn, soft).normalized()
	node.global_transform = Transform3D(Basis(now), place)
	speed = lerpf(speed, _velocity.length(), 1.0 - exp(-delta * 9.0))
