class_name MovieScript
extends RefCounted
## The plan of one scene: a list of camera shots, and what the actor does meanwhile. Played by MovieScene.
## To make a new one: extend this, fill "shots", give it a const SECONDS, and add it to Scenes.FILMS.

## One shot: {seconds, from: [start, end], look: [start, end], fov: [start, end], mouth: 0 to 1}
## Places are in metres from the actor: x to its right, y up from the water (or the ground), z behind it.
## "mouth" says how much the camera follows the mouth instead of "look".
var shots: Array[Dictionary] = []
var movie: MovieScene
var rig: BoneRig                     # the actor
var beast: Creatures.Beast


## Called once, when the actor is known.
func begin() -> void:
	pass


## Called for every picture, before the camera moves. t is in seconds.
func act(_t: float, _delta: float) -> void:
	pass


## Puts everything back the way it was. Also called when the scene is cut short.
func finish() -> void:
	pass


func length() -> float:
	var all: float = 0.0
	for s: Dictionary in shots:
		all += float(s.seconds)
	return all
