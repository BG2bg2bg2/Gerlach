extends SceneTree
## Walks, swims, chops, mines, digs and meets an animal in the real game, and checks what can be heard.
## options: shot=FOLDER also records it, one file for each part

var bad: int = 0
var main: Node
var p: Player
var tape: AudioEffectRecord


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _until(done: Callable, seconds: float) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while not done.call():
		if Time.get_ticks_msec() > limit:
			return false
		await process_frame
	return true


func _go(at: Vector3) -> void:
	p.place(at + p.session.world.up_at(at) * 1.2)
	await physics_frame
	await _until(func() -> bool: return p.settled and p.session.world.ready_at(p.global_position), 40.0)
	await create_timer(0.8).timeout


## What was played during this time, and because of this action.
func _listen(file: String, seconds: float, action: Callable = Callable()) -> Dictionary:
	main.sounds.played.clear()
	tape.set_recording_active(true)
	if action.is_valid():
		action.call()
	await create_timer(seconds).timeout
	tape.set_recording_active(false)
	for x: String in OS.get_cmdline_user_args():
		if x.begins_with("shot=") and tape.get_recording() != null:
			tape.get_recording().save_to_wav(x.trim_prefix("shot=") + "/" + file + ".wav")
	print("     %s: %s" % [file, main.sounds.played])
	return main.sounds.played.duplicate()


func _heard(all: Dictionary, what: String) -> int:
	return int(all.get(what, 0))


func _initialize() -> void:
	await process_frame
	WorldPack.use(WorldPack.FIRST)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.hud.menu.hide()
	main.session.start_solo("round", 7)
	ok(await _until(func() -> bool: return main.player != null and main.player.settled, 90.0), "the game starts")
	p = main.player
	tape = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	var w: PlanetWorld = main.session.world
	var herd: Creatures = main.session.creatures
	var out: OutdoorSounds = main.outdoor_sounds
	herd._spawn_timer = 1000000.0
	p.auto = {"dir": Vector2.ZERO}
	for id: int in herd.beasts.keys():
		herd._leave.rpc(id)
	await create_timer(3.0).timeout

	var h: Dictionary = await _listen("1_standing", 3.0)
	ok(h.keys().all(func(n: String) -> bool: return not n.begins_with("step")), "no steps while standing still")
	ok(out.wind.playing, "the wind blows")
	p.auto = {"dir": Vector2(0, -1)}
	var legs: float = p.body._step
	var from: Vector3 = p.global_position
	h = await _listen("2_walking", 4.0)
	legs = (p.body._step - legs) / PI
	print("     the legs made %.1f steps over %.1f m, wet %s" % [legs, p.global_position.distance_to(from), p.swimming])
	var steps: int = 0
	for n: String in h:
		steps += h[n] if n.begins_with("step_") else 0
	ok(steps >= 2 and absf(steps - legs) <= 2.0, "%d steps heard, the legs made %.1f" % [steps, legs])
	p.auto = {"dir": Vector2.ZERO}

	# The shore
	var beach: Vector3 = Vector3.INF
	var start: Vector3 = w.find_spawn()
	for i: int in 400:
		var away: Vector3 = w.up_at(start).cross(Vector3.RIGHT).rotated(w.up_at(start), i * 2.4) * 18.0 * sqrt(float(i))
		beach = out.find_shore(start + away)
		if beach != Vector3.INF:
			break
	ok(beach != Vector3.INF and absf(w.natural_height(beach)) < 1.5, "found a shore, the ground there is %.1f m high" % w.natural_height(beach))
	await _go(w.surface_near(beach))
	await create_timer(3.0).timeout
	await _listen("3_shore", 5.0)
	var near_db: float = out.sea.volume_db
	ok(out.sea.playing and near_db > -16.0, "the sea is loud at the shore: %.0f dB" % near_db)
	var deep: Vector3 = w.find_sea(beach)
	p.place(deep - w.up_at(deep) * 0.5)
	await _until(func() -> bool: return p.settled and p.swimming, 30.0)
	await create_timer(1.0).timeout
	p.auto = {"dir": Vector2(0, -1)}
	h = await _listen("4_swimming", 5.0)
	ok(_heard(h, "step_water") >= 1 and _heard(h, "step_sand") == 0, "swimming splashes")
	p.auto = {"dir": Vector2.ZERO}

	# A tree and a rock
	var nature: Nature = main.session.nature
	var found: Dictionary = {}
	for far: float in [60.0, 150.0, 300.0]:
		for id: int in nature.cells_near(start, far):
			if not nature.thing(id).is_empty():
				var t: Dictionary = nature.thing(id)
				var sort: String = "rock" if t.rock else "tree"
				if not found.has(sort) and (not t.rock or t.kind == "boulder"):
					found[sort] = id
	ok(found.size() == 2, "found a tree and a boulder")
	for sort: String in found:
		var t: Dictionary = nature.thing(found[sort])
		var side: Vector3 = t.up.cross(Vector3.RIGHT).normalized()
		await _go(w.surface_near(t.pos + side * (float(t.wide) + 1.5)))
		h = await _listen("5_%s_hit" % sort, 1.0, func() -> void: nature._shook.rpc(found[sort], 10.0))
		ok(_heard(h, "mine" if sort == "rock" else "chop") == 1, "hitting a %s is heard" % sort)
		h = await _listen("6_%s_falls" % sort, 3.0, func() -> void: nature._felled.rpc(found[sort], side))
		ok(_heard(h, "rock_breaks" if sort == "rock" else "tree_falls") == 1, "and its end")
	await create_timer(3.0).timeout
	var inland: float = out.shore.distance_to(p.global_position) if out.shore != Vector3.INF else INF
	ok(not out.sea.playing or out.sea.volume_db < near_db or inland < 20.0, "the sea is softer inland, %.0f m away" % inland)

	main.session.testing = true
	var under: Vector3 = w.ground_under(p.global_position, 0.0, 3.0)
	h = await _listen("7_digging", 1.5, func() -> void: main.session.ask_dig(DigRules.make_op(DigRules.DIG, under + p.global_basis.x * 2.0, 1.0, 2)))
	ok(_heard(h, "dig") + _heard(h, "mine") == 1, "digging is heard")

	# An animal goes through its states. The mind is off, so nothing else happens.
	herd.set_process(false)
	var b: Creatures.Beast = herd.beasts[herd.spawn("raptor", w.surface_near(p.global_position - p.global_basis.z * 7.0))]
	await create_timer(0.5).timeout
	for pair: Array in [["alert", Creatures.ALERT], ["bite", Creatures.WINDUP], ["death", Creatures.DEAD]]:
		b.state = pair[1]
		h = await _listen("8_raptor_" + pair[0], 2.2)
		ok(_heard(h, "raptor_" + pair[0]) == 1, "the raptor's %s is heard once" % pair[0])
	b.state = Creatures.IDLE
	await process_frame
	out._calls[b.id] = 0.0
	h = await _listen("9_raptor_call", 2.0)
	ok(_heard(h, "raptor_call") == 1, "a calm raptor calls")
	h = await _listen("10_calm", 3.0)
	ok(_heard(h, "raptor_call") == 0, "but not all the time")

	ok(OutdoorSounds.sea_loudness(0.0) == 0.0 and OutdoorSounds.sea_loudness(500.0) <= -60.0, "the sea fades to nothing")
	if w.lair != null:
		await _go(w.lair.arrival)
		await create_timer(4.0).timeout
		ok(not out.wind.playing and not out.sea.playing, "no wind and no sea at the center of the Earth")
	ok(p.rescues == 0, "never fell")
	print("OUTDOOR %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	main.queue_free()
	await process_frame
	quit(bad)
