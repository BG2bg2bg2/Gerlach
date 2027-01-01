class_name BossPlay
extends Node
## An automatic player who walks down the cave, takes the gate, beats the boss with the real controls and comes back. --boss --shot=FOLDER
## With --boss=look it only takes photos of every place and attack.

var m: Node
var a: Autoplay
var bad: PackedStringArray = PackedStringArray()


func ok(good: bool, what: String) -> void:
	print("  ", "ok   " if good else "FAIL ", what)
	if not good:
		bad.append(what)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _photo(file: String) -> void:
	m.player.marker.hide()
	await a._look_photo("%s/boss_%s.png" % [m.args.shot, file])


func run() -> void:
	var w: PlanetWorld = m.session.world
	var life: Life = m.session.life
	var herd: Creatures = m.session.creatures
	await a._until(func() -> bool: return m.player != null, 60.0)
	var p: Player = m.player
	RenderingServer.render_loop_enabled = false
	herd._spawn_timer = 1000000.0
	a._keys()
	await a._until(func() -> bool: return p.settled, 60.0)
	m.use_preset(m.args.get("preset", "medium"))
	if str(m.args.boss) == "jump":
		for go: int in 2:
			m._jump_to_boss()
			await a._until(func() -> bool: return w.in_lair(p.global_position) and p.settled and not m.hud.travelling, 40.0)
			await _wait(1.0)
			ok(w.in_lair(p.global_position) and p.grounded() and p.rescues == 0, "the test key leads to the arena")
			ok(p.hands.held() == "claw_spear" and int(life.inventory.get("claw_spear", 0)) == 3, "with spears in hand")
			ok(float(life.stats.health) >= 99.0 and herd.the_boss() != null, "healthy, and the boss is there")
			life.hurt_player(1, 1000.0, "suchomimus")
			await _wait(0.5)
			life.ask("wake")
			await a._until(func() -> bool: return not p.dead and p.settled and not w.in_lair(p.global_position), 40.0)
		print("JUMP %d problems" % bad.size())
		get_tree().quit(bad.size())
		return
	var l: Lair = w.lair
	var up: Vector3 = w.up_at(l.mouth)
	var into: Vector3 = (l.foot - l.mouth).normalized()
	if str(m.args.boss) == "film":
		# Straight to the island: nothing of the way there is needed.
		herd.enabled = false
		await a._go(l.on_land((Lair.UP * Lair.SEA + Vector3(3, 0, 12)).normalized()) + Lair.UP)
		await SceneFilm.new().run(m, str(m.args.shot))
		get_tree().quit()
		return
	# The place from outside
	var far: Vector3 = w.surface_near(l.mouth - into * 60.0 + up * 5.0)
	p.flying = true
	await a._go(far + up * 4.0)
	await _wait(5.0)
	a._look_at(l.mouth + up * 10.0)
	await _photo("1_from_far")
	p.flying = false
	await a._go(w.ground_under(l.mouth - into * 9.0 + up * 4.0, 4.0, 12.0) + up * 1.2)
	await _wait(3.0)
	a._look_at(l.mouth + into * 6.0)
	await _photo("2_cave")
	# Walk down with the real legs.
	var limit: int = Time.get_ticks_msec() + 60000
	while p.global_position.distance_to(l.gate) > 3.6 and Time.get_ticks_msec() < limit:
		var goal: Vector3 = l.gate + w.up_at(l.gate) * 0.9 if p.global_position.distance_to(l.room) < 13.0 or p.global_position.distance_to(l.foot) < 4.0 else l.foot
		a._look_at(goal)
		a._keys({"dir": Vector2(0, -1)})
		await get_tree().physics_frame
		if Engine.get_physics_frames() % 120 == 0:
			print("       walking: %.1f m to the gate, %.1f m to the mouth, speed %.1f, on ground %s, waiting %.1f, rescues %d" % [p.global_position.distance_to(l.gate), p.global_position.distance_to(l.mouth), p.velocity.length(), p.grounded(), p._not_ready, p.rescues])
	a._keys()
	ok(p.global_position.distance_to(l.gate) <= 3.7 and p.rescues == 0, "walked down the cave to the gate, %.1f m away" % p.global_position.distance_to(l.gate))
	await a._go(l.room - into.slide(up).normalized() * 5.5 - up * 2.6)
	a._look_at(l.gate + up * 1.8)
	await _photo("3_gate")
	await a._go(l.gate + up * 1.1 - into.slide(up).normalized() * 2.0)
	a._look_at(l.gate + up * 1.5)
	m.target = m.find_target()
	ok(m.target.get("what", "") == "gate", "the gate can be used: " + str(m.target.get("text", "nothing")))
	m.use_target()
	await a._until(func() -> bool: return w.in_lair(p.global_position) and p.settled and not m.hud.travelling, 40.0)
	ok(w.in_lair(p.global_position) and p.settled and p.global_position.distance_to(l.arrival) < 4.0, "arrived at the center of the Earth, %.1f m from the gate" % p.global_position.distance_to(l.arrival))
	await _wait(3.0)
	ok(p.rescues == 0 and p.grounded() and m.lair_views.inside > 0.5, "standing on the island")
	var b: Creatures.Beast = herd.the_boss()
	ok(b != null, "the boss is there")
	p.hands.select(7)
	await a._go(l.on_land((Lair.UP * Lair.SEA + (l.arrival - Lair.UP * l.arrival.length()).normalized() * 30.0).normalized()) + Lair.UP)
	p.third_person = true
	p.camera_distance = 4.5
	a._look_at(Lair.UP * (Lair.SEA + 9.0))
	await _wait(0.5)
	await _photo("4_arrival")
	p.third_person = false
	if str(m.args.boss) == "look":
		await _every_pose(b)
		get_tree().quit(bad.size())
		return
	await a._until(func() -> bool: return b.state == Creatures.ALERT, 15.0)
	ok(b.state == Creatures.ALERT, "it notices me, %.0f m away" % b.pos.distance_to(p.global_position))
	await _wait(1.0)
	a._look_at(b.pos + w.up_at(b.pos) * 3.0)
	ok(m.hud.boss_bar.visible, "its name and health are on the screen")
	await _photo("5_it_wakes")
	await a._equip("claw_spear", {"claw_spear": 3})
	var tape: AudioEffectRecord = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	m.sounds.played.clear()
	tape.set_recording_active(true)
	var tape_from: int = Time.get_ticks_msec()
	await _fight(b)
	ok(b.state == Creatures.DEAD, "beat the boss")
	if b.state == Creatures.DEAD:
		await _wait(4.5)
		tape.set_recording_active(false)
		if tape.get_recording() != null:
			tape.get_recording().save_to_wav(str(m.args.shot) + "/fight.wav")
		print("       heard in %.0f s: %s" % [(Time.get_ticks_msec() - tape_from) / 1000.0, m.sounds.played])
		for what: String in ["roar", "hiss", "snap", "step", "rise", "stomp", "death", "fall"]:
			ok(int(m.sounds.played.get("suchomimus_" + what, 0)) > 0, "heard its " + what)
		await a._go(b.pos + w.up_at(b.pos) * 1.2 + b.dir.cross(w.up_at(b.pos)) * 4.0)
		a._look_at(b.pos + w.up_at(b.pos))
		await _photo("8_beaten")
		m.target = m.find_target()
		ok(m.target.get("what", "") == "gather", "can gather from it: " + str(m.target.get("text", "nothing")))
		m.use_target()
		await _wait(0.5)
		ok(int(life.inventory.get("thumb_claw", 0)) == 1 and int(life.inventory.get("raw_meat", 0)) == 40, "got %s" % life.inventory)
		ok(herd.boss_beaten == 1 and herd.boss_back_s > 1000.0 and life.to_save().boss.beaten == 1, "the world remembers it")
	await a._go(l.arrival + w.up_at(l.arrival) * 1.2)
	m.target = m.find_target()
	ok(m.target.get("text", "").contains("up"), "the gate leads back: " + str(m.target.get("text", "nothing")))
	m.use_target()
	await a._until(func() -> bool: return not w.in_lair(p.global_position) and p.settled and not m.hud.travelling, 40.0)
	ok(p.global_position.distance_to(l.gate) < 5.0, "back in the cave")
	# Dying down there
	life.ask("gate", 0)
	await a._until(func() -> bool: return w.in_lair(p.global_position) and p.settled, 40.0)
	life.hurt_player(1, 1000.0, "suchomimus")
	await _wait(0.5)
	ok(m.hud.death_text.text == "Suchomimus got you." and life.players[1].items.has("claw_spear"), "death says \"%s\" and items stay" % m.hud.death_text.text)
	life.ask("wake")
	await a._until(func() -> bool: return not p.dead and p.settled and not w.in_lair(p.global_position), 40.0)
	ok(p.global_position.distance_to(w.find_spawn()) < 8.0, "woke up on the beach")
	ok(p.rescues == 0, "never fell through the ground")
	print("BOSSPLAY %s" % ("ALL GOOD" if bad.is_empty() else "%d PROBLEMS: %s" % [bad.size(), "; ".join(bad)]))
	get_tree().quit(bad.size())


## Runs, steps aside, jumps and stabs, through the same keys a person uses.
func _fight(b: Creatures.Beast) -> void:
	var p: Player = m.player
	var life: Life = m.session.life
	var w: PlanetWorld = m.session.world
	var herd: Creatures = m.session.creatures
	var began: int = Time.get_ticks_msec()
	var seen: Dictionary = {}
	var inside_body: int = 0
	var deaths: int = 0
	var shots: Dictionary = {}
	while b.state != Creatures.DEAD and Time.get_ticks_msec() - began < 420000:
		if p.dead:
			deaths += 1
			life.players[1].stats = SurvivalRules.fresh(life.cfg)
			life.players[1].alive = true
			life._vitals.rpc_id(1, life.players[1].stats)
			life._wake_up.rpc_id(1, w.lair.arrival)
			await a._until(func() -> bool: return p.settled and not p.dead, 20.0)
		seen[b.state] = true
		var up: Vector3 = p.up_now()
		var at: Vector3 = p.global_position
		var best: Array = []
		var near: float = INF
		for part: Array in herd.part_places(b):
			var d: float = p.head().distance_to(part[0]) - float(part[1])
			if d < near:
				near = d
				best = part
		if near < -0.25:
			inside_body += 1
		a._look_at(best[0])
		var away: Vector3 = (at - b.pos).slide(up).normalized()
		var go: Vector3 = Vector3.ZERO
		var fast: bool = false
		var jump: bool = false
		match b.state:
			Creatures.BRACE, Creatures.CHARGE:
				go = b.dir.cross(up) * (1.0 if away.dot(b.dir.cross(up)) > 0.0 else -1.0)
				fast = true
			Creatures.WINDUP, Creatures.CLAW, Creatures.TAIL:
				go = away
				fast = true
			Creatures.STOMP:
				jump = b.time < 0.28
			_:
				if near > 2.4:
					go = -away
					fast = near > 6.0
				elif near < 1.0:
					go = away
		var local: Vector3 = p.global_basis.inverse() * go
		var hit: bool = near < 3.2 and not b.state in [Creatures.BRACE, Creatures.CHARGE]
		var move: Dictionary = {"dir": Vector2(local.x, local.z), "fast": fast, "jump": jump}
		if hit:
			move["hold"] = DigRules.DIG
		a._keys(move)
		if b.state in [Creatures.WINDUP, Creatures.CLAW, Creatures.STOMP, Creatures.CHARGE, Creatures.WORN_OUT] and not shots.has(b.state) and near < 14.0:
			shots[b.state] = true
			await _photo("6_fight_%d" % b.state)
		await get_tree().physics_frame
	a._keys()
	print("       fight: %.0f s, %d stabs, hit %d times, died %d times, stage %d, states seen %s" % [(Time.get_ticks_msec() - began) / 1000.0, p.hands.swings, herd.bites, deaths, b.stage, seen.keys()])
	ok(inside_body < 40, "the body pushes me away, %d frames inside it" % inside_body)
	ok(seen.has(Creatures.STOMP), "the second stage has its own attack")


## Photos of every attack from where a player would stand. The boss is held still.
func _every_pose(b: Creatures.Beast) -> void:
	var w: PlanetWorld = m.session.world
	var p: Player = m.player
	var herd: Creatures = m.session.creatures
	herd.set_process(false)
	m.hud.hide()
	p.hands.select(7)
	for pose: Array in [["roar", Creatures.ALERT, 1.2], ["bite", Creatures.WINDUP, 0.9], ["claw", Creatures.CLAW, 0.8], ["tail", Creatures.TAIL, 0.85], ["stomp", Creatures.STOMP, 1.2], ["brace", Creatures.BRACE, 1.2], ["worn_out", Creatures.WORN_OUT, 1.5], ["dead", Creatures.DEAD, 2.5]]:
		b.pos = w.lair.on_land(Vector3.UP)
		b.dir = Vector3(1.0, 0, 0.35).normalized()
		b.state = pose[1]
		var at: Vector3 = w.lair.on_land((Vector3.UP * Lair.SEA + Vector3(-3.0, 0, 9.0)).normalized())
		if p.global_position.distance_to(at) > 4.0:
			await a._go(at + w.up_at(at))
		await _wait(pose[2] + 0.6)
		a._look_at(b.pos + w.up_at(b.pos) * 2.0)
		await _photo("pose_" + str(pose[0]))
	print("LOOK done")
