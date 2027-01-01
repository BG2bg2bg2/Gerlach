class_name Driver extends Node
## Plays the game the way a person does: presses the real keys and clicks the real buttons.

var game: Game

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func prepare() -> bool:
	return true

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func press(action: String, down := true) -> void:
	Input.parse_input_event(Keys.event(Keys.code_of(action), down))

func tap(action: String) -> void:
	press(action)
	await frames(3)
	press(action, false)
	await frames(3)

func hold_for(action: String, seconds: float) -> void:
	press(action)
	await frames(roundi(seconds * 60.0))
	press(action, false)
	await frames(2)

func until(test: Callable, seconds: float) -> bool:
	for i in roundi(seconds * 60.0):
		if test.call():
			return true
		await get_tree().physics_frame
	return test.call()

## Move the pointer over a button and click it, so a covered or hidden button fails.
func click(b: Control) -> void:
	var at := b.get_global_rect().get_center()
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await frames(2)

func look_at_point(p: Vector3) -> void:
	var d := p - game.player.eye()
	game.player.yaw = atan2(-d.x, -d.z)
	game.player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await frames(2)

## Jump straight to somewhere (skips the walk) and wait for the ground to load.
func travel(p: Vector3) -> void:
	game.player.position = p + Vector3.UP * 0.4
	game.player.velocity = Vector3.ZERO
	game.player.fall = 0.0
	game.started = false
	await until(func() -> bool: return game.started, 40)
	await until(func() -> bool: return game.player.is_on_floor(), 3)

## Stand a little way from something, on the most level side with nothing in between.
func stand_by(p: Vector3, gap: float) -> void:
	var best := p
	var cost := 1e9
	for i in 16:
		var a := TAU * i / 16.0
		var q := game.island.on(p.x + cos(a) * gap, p.z + sin(a) * gap)
		var c := absf(q.y - p.y) + (50.0 if q.y < 0.3 else 0.0)
		for s in game.flora.spots:
			if s != p and s.distance_to(q) < 2.0:
				c += 5.0
		if c < cost:
			cost = c
			best = q
	await travel(best)

func nearest(kind: String) -> int:
	var best := -1
	for i in game.flora.spots.size():
		if game.flora.kinds[i] == kind and not game.flora.gone.has(i) and (best < 0 or game.flora.spots[i].distance_to(game.player.position) < game.flora.spots[best].distance_to(game.player.position)):
			best = i
	return best

func dinos() -> Array[Dino]:
	var list: Array[Dino] = []
	for c in game.get_children():
		if c is Dino:
			list.append(c)
	return list

func ground_y(p: Vector3) -> float:
	return game.floor_under(Vector3(p.x, game.island.height(p.x, p.z) + 3.0, p.z), 60.0).y
