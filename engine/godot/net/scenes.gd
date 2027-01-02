class_name Scenes
extends Node
## Short scenes with a movie camera, for everybody who is at that place. The server starts and ends them and counts the votes to skip.
## What you see is made by each computer itself: world/movie_scene.gd. Rules: spec/scenes.md.

signal began(film: String, actor: int)
signal votes_came(have: int, needed: int)
signal ended(cut: bool)              # cut: it stopped early

const FILMS: Dictionary = {"boss_entrance": preload("res://world/boss_entrance.gd")}
const PLACE: float = 250.0           # whoever is this close to the main actor belongs to the scene

var session: Session
var enabled: bool = false            # the game switches this on; tests and automatic players go without

# Server
var actor: int = 0                   # the creature it is about; 0 when there is no scene
var left: float = 0.0                # seconds
var viewers: Array[int] = []
var votes: Array[int] = []
var _number: int = 0

# On every computer
var mine: int = 0                    # number of the scene I am watching, 0 for none


func _ready() -> void:
	multiplayer.peer_disconnected.connect(drop)


# --- Server ---

## True when a scene begins. Every appearance of a creature gets only one.
func start(film: String, b: Creatures.Beast) -> bool:
	if not enabled or actor != 0 or b.shown:
		return false
	var who: Array[int] = []
	for id: int in session.poses:
		if _belongs(id, b):
			who.append(id)
	if who.is_empty():
		return false
	b.shown = true
	_number += 1
	actor = b.id
	left = FILMS[film].SECONDS
	viewers = who
	votes.clear()
	for id: int in viewers.filter(_online):
		_begin.rpc_id(id, _number, film, actor)
	_tell_votes()
	return true


func _belongs(id: int, b: Creatures.Beast) -> bool:
	return session.poses.has(id) and session.life.is_alive(id) and session.poses[id].origin.distance_to(b.pos) < PLACE


## Someone whose connection just broke cannot be told anything.
func _online(id: int) -> bool:
	return id == multiplayer.get_unique_id() or multiplayer.get_peers().has(id)


## The creature waits while its scene is on.
func holds(b: Creatures.Beast) -> bool:
	return actor != 0 and b.id == actor


## Nothing and nobody can be hurt around a scene, also those who do not see it.
func safe(at: Vector3) -> bool:
	return actor != 0 and session.creatures.beasts.has(actor) and at.distance_to(session.creatures.beasts[actor].pos) < PLACE


## More than half of those who watch.
func needed() -> int:
	return viewers.size() / 2 + 1


func _process(delta: float) -> void:
	if actor != 0 and session.synced and session._online() and multiplayer.is_server() and not session.creatures.frozen:
		tick(delta)


func tick(delta: float) -> void:
	left -= delta
	var b: Creatures.Beast = session.creatures.beasts.get(actor)
	if b == null or b.state in [Creatures.DEAD, Creatures.ASLEEP] or b.owner != 0:
		_stop(true)
		return
	for id: int in viewers.duplicate():
		if not _belongs(id, b):
			drop(id)
	if actor != 0 and left <= 0.0:
		_stop(false)


## This player no longer watches. The others go on, and fewer votes are needed.
func drop(id: int) -> void:
	if not viewers.has(id):
		return
	viewers.erase(id)
	votes.erase(id)
	if _online(id):
		_end.rpc_id(id, _number, true)
	_count()


func _count() -> void:
	if viewers.is_empty() or votes.size() >= needed():
		_stop(true)
	else:
		_tell_votes()


func _tell_votes() -> void:
	for id: int in viewers.filter(_online):
		_votes.rpc_id(id, _number, votes.size(), needed())


func _stop(cut: bool) -> void:
	var who: Array[int] = viewers
	viewers = []
	votes.clear()
	actor = 0
	for id: int in who.filter(_online):
		_end.rpc_id(id, _number, cut)


# --- Asking the server ---

func ask_skip() -> void:
	if mine != 0 and session._online():
		_ask.rpc_id(1, mine, true)


## I stop watching, for example because I opened the menu.
func leave() -> void:
	var number: int = mine
	mine = 0
	if number != 0 and session._online():
		_ask.rpc_id(1, number, false)


@rpc("any_peer", "call_local", "reliable")
func _ask(number: int, skip: bool) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or actor == 0 or number != _number or not viewers.has(id):
		return
	if not skip:
		drop(id)
	elif not votes.has(id):
		votes.append(id)
		_count()


# --- News from the server ---

@rpc("authority", "call_local", "reliable")
func _begin(number: int, film: String, who: int) -> void:
	mine = number
	began.emit(film, who)


@rpc("authority", "call_local", "reliable")
func _votes(number: int, have: int, need: int) -> void:
	if number == mine:
		votes_came.emit(have, need)


@rpc("authority", "call_local", "reliable")
func _end(number: int, cut: bool) -> void:
	if number == mine:
		mine = 0
		ended.emit(cut)
