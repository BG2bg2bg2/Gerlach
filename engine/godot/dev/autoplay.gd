class_name Autoplay
extends Node
## Automatic players used for testing. They ship with test builds but never run on their own.

var m: Node  # the main scene


func photo(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


## Joins a host like a m.player would, looks at the other m.player and takes a photo.
func join_test() -> void:
	m.hud.player_name.text = "James"
	m._on_chosen("join", "", m.args.address)
	var limit: int = Time.get_ticks_msec() + 30000
	while (m.player == null or not m.player.settled or m.session.poses.size() < 2) and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	if m.player == null:
		print("JOIN failed")
		get_tree().quit(1)
		return
	m.player.auto = {"dir": Vector2.ZERO, "fast": false, "jump": false}
	await get_tree().create_timer(3.0).timeout
	for id: int in m.session.poses:
		if id != multiplayer.get_unique_id():
			var t: Transform3D = m.session.poses[id]
			m.player.flying = true
			m.player.global_position = t.origin + Vector3(4, 1, 4)
			m.player.look_at(m.player.global_position + Vector3(-4, 0, -4), Vector3.UP)
	m.player.pitch = -0.25
	await get_tree().create_timer(2.0).timeout
	print("JOIN ok players=%d names=%s digs=%d" % [m.session.poses.size(), m.session.names, m.session.ops.size()])
	await photo(m.args.join_shot)
	var seen: int = -1
	while seen != m.session.ops.size():
		seen = m.session.ops.size()
		await get_tree().create_timer(3.0).timeout
	print("JOIN digs=%d checksum=%s" % [seen, m.session.checksum()])
	get_tree().quit()


## Plays by itself: walks, runs, jumps, digs down and tunnels, then reports problems.
func walk_test() -> void:
	var world: PlanetWorld = m.session.world
	m.session.testing = true
	m.player.max_brush = 1.5
	m.player.auto = {"dir": Vector2.ZERO, "fast": false, "jump": false}
	while not m.player.settled:
		await get_tree().process_frame
	var frames_before: int = Engine.get_physics_frames()
	await get_tree().create_timer(4.0).timeout
	var report: Dictionary = {"world": world.kind, "landed": m.player.grounded()}
	if not m.player.grounded():
		var here: Vector3 = m.player.global_position
		var feet: Vector3 = here - world.up_at(here) * 0.9
		var ground: Vector3 = world.ground_under(here, 0.0, 30.0)
		print("NOTLANDED frames=%d since_floor=%.2f speed=%.2f feet_above=%.2f swimming=%s ready=%s not_ready=%.2f start_dist=%.1f near_thing=%s on_wall=%s" % [Engine.get_physics_frames() - frames_before, m.player._since_floor, m.player.velocity.length(), (feet - ground).dot(world.up_at(here)), m.player.swimming, world.ready_at(here), m.player._not_ready, here.distance_to(world.find_spawn()), m.session.nature.blocked(here, 0.6), m.player.is_on_wall()])
	await photo(m.args.shot + "/%s_1_start.png" % world.kind)
	var from: Vector3 = m.player.global_position
	var floor_frames: int = 0
	var inside: int = 0
	var deepest: float = 0.0
	for i: int in 900:
		m.player.auto = {"dir": Vector2(0, -1), "fast": i > 450, "jump": i % 200 == 199}
		if i % 90 == 0:
			m.player.yaw_input += 0.35
		await get_tree().physics_frame
		floor_frames += int(m.player.grounded())
		var eye: float = world.tool.get_voxel_f_interpolated(m.player.camera.global_position)
		if eye < 0.0:
			inside += 1
		var at: Vector3 = m.player.global_position
		deepest = maxf(deepest, (world.surface_near(at) - at).dot(world.up_at(at)) if i % 30 == 0 else 0.0)
	report["frames_inside_ground"] = inside
	report["walked_m"] = snappedf(from.distance_to(m.player.global_position), 0.1)
	report["on_ground_pct"] = roundi(floor_frames / 9.0)
	report["deepest_below_surface_m"] = snappedf(deepest, 0.1)
	await photo(m.args.shot + "/%s_2_walked.png" % world.kind)
	m.player.auto = {"dir": Vector2.ZERO, "fast": false, "jump": false}
	var before: Vector3 = m.player.global_position
	m.player.pitch = -1.45
	for i: int in 14:
		m.player.use_tool(DigRules.DIG)
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(1.0).timeout
	report["dug_down_m"] = snappedf((before - m.player.global_position).dot(world.up_at(before)), 0.1)
	m.player.pitch = -0.1
	m.player.auto = {"dir": Vector2(0, -1), "fast": false, "jump": false}
	var tunnel_start: Vector3 = m.player.global_position
	for i: int in 30:
		m.player.use_tool(DigRules.DIG)
		await get_tree().create_timer(0.2).timeout
	report["tunnelled_m"] = snappedf(tunnel_start.distance_to(m.player.global_position), 0.1)
	report["digs"] = m.session.ops.size()
	report["hit_a_rock_or_tree"] = m.session.nature.blocked(m.player.global_position, 1.0) or m.session.nature.blocked(m.player.global_position - m.player.global_basis.z, 1.0)
	report["sky_tilt_deg"] = snappedf(rad_to_deg(Basis.from_euler(m.env.sky_rotation).y.angle_to(world.up_at(m.player.global_position))), 0.01)
	# Now hold the button for 10 seconds at the real speed, with the real server limit.
	m.session.testing = false
	await _equip("stone_pick", {"stone_pick": 1})
	await get_tree().create_timer(2.0).timeout
	m.player.auto["hold"] = DigRules.DIG
	await get_tree().create_timer(1.2).timeout
	await photo(m.args.shot + "/%s_bar.png" % world.kind)
	await get_tree().create_timer(8.8).timeout
	m.player.auto["hold"] = -1
	report["digs_in_10s_held"] = m.session.ops.size() - int(report["digs"])
	report["fell_through"] = m.player.rescues
	await photo(m.args.shot + "/%s_3_tunnel.png" % world.kind)
	m.player.flying = true
	m.player.auto.dir = Vector2.ZERO
	var up: Vector3 = world.up_at(m.player.global_position)
	m.player.global_position = world.surface_near(m.player.global_position) + up * 45.0
	m.player.pitch = -0.35
	await get_tree().create_timer(3.0).timeout
	await photo(m.args.shot + "/%s_4_above.png" % world.kind)
	if world.kind == "round":
		m.player.global_position = up * PlanetWorld.ROUND_RADIUS * 3.0
		m.player.pitch = -1.45
		await get_tree().create_timer(10.0).timeout
		await photo(m.args.shot + "/round_5_planet.png")
	print("WALK ", JSON.stringify(report))
	get_tree().quit()


## Glides over the ground while digging, and writes the frame rate to a file.
func bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	m.player.active = false
	m.player.marker.hide()
	var world: PlanetWorld = m.session.world
	var seconds: float = float(m.args.get("seconds", "20"))
	var load_start: int = Time.get_ticks_msec()
	var pos: Vector3 = m.player.global_position
	while not world.ready_at(pos) and Time.get_ticks_msec() - load_start < 60000:
		await get_tree().process_frame
	var load_ms: int = Time.get_ticks_msec() - load_start
	await get_tree().create_timer(6.0).timeout
	m.frames.clear()
	var t: float = 0.0
	var next_dig: float = 0.0
	var heading: Vector3 = Vector3(0.6, 0, -1).normalized()
	while t < seconds:
		var dt: float = get_process_delta_time()
		t += dt
		var up: Vector3 = world.up_at(pos)
		heading = (heading - up * heading.dot(up)).normalized()
		pos += heading * 8.0 * dt
		if next_dig <= t:
			next_dig = t + 0.25
			var ground: Vector3 = world.surface_near(pos + heading * 7.0)
			world.apply_op(DigRules.make_op(DigRules.DIG, ground, 2.0))
			var here: Vector3 = world.surface_near(pos)
			var lift: float = (here - pos).dot(up) + 3.0
			pos += up * clampf(lift, -1.5, 1.5)
		m.player.global_transform = Transform3D(Basis.looking_at(heading - up * 0.22, up), pos)
		if m.args.has("shot") and t > seconds * 0.5:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(m.args.shot)
			m.args.erase("shot")
			await get_tree().process_frame
			await get_tree().process_frame
			m.frames.remove_at(m.frames.size() - 1)
			m.frames.remove_at(m.frames.size() - 1)
		await get_tree().process_frame
	var sorted: PackedFloat32Array = m.frames.duplicate()
	sorted.sort()
	var total: float = 0.0
	for f: float in sorted:
		total += f
	var slow: PackedFloat32Array = sorted.slice(int(sorted.size() * 0.99))
	var slow_total: float = 0.0
	for f: float in slow:
		slow_total += f
	var result: Dictionary = {
		"world": world.kind, "preset": m.preset, "gpu": RenderingServer.get_video_adapter_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"size": "%dx%d" % [get_window().size.x, get_window().size.y],
		"average_fps": snappedf(1000.0 * sorted.size() / total, 0.1),
		"slowest_1pct_fps": snappedf(1000.0 * slow.size() / slow_total, 0.1),
		"worst_frame_ms": snappedf(sorted[sorted.size() - 1], 0.1),
		"first_ground_ms": load_ms, "digs": world.applied,
		"memory_mb": int(OS.get_static_memory_usage() / 1048576.0),
	}
	print("BENCH ", JSON.stringify(result))
	if m.args.has("out"):
		var file: FileAccess = FileAccess.open(m.args.out, FileAccess.READ_WRITE if FileAccess.file_exists(m.args.out) else FileAccess.WRITE)
		file.seek_end()
		file.store_line(JSON.stringify(result))
	get_tree().quit()


func _until(ready: Callable, seconds: float) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		if ready.call():
			return true
		await get_tree().process_frame
	return false


func _keys(more: Dictionary = {}) -> void:
	m.player.auto = {"dir": Vector2.ZERO, "fast": false, "jump": false, "low": false}
	m.player.auto.merge(more, true)


## Gives the player exactly these things and puts one of them in their hand.
func _equip(item: String, things: Dictionary) -> void:
	var life: Life = m.session.life
	life.players[1].items = things.duplicate()
	life._give_kit(1)
	life._send_items(1)
	if item != "":
		m.player.hands.put(0, item)
		m.player.hands.select(0)
	await get_tree().create_timer(0.2).timeout


func _go(at: Vector3) -> void:
	# On steep ground a test spot can end up inside the hill, where no real player could be.
	var up: Vector3 = m.session.world.up_at(at)
	for i: int in 20:
		if m.session.world.tool.get_voxel_f_interpolated(at) > 0.6 and m.session.world.tool.get_voxel_f_interpolated(at - up * 0.8) > 0.0:
			break
		at += up * 0.4
	m.player.place(at)
	await _until(func() -> bool: return m.player.settled, 25.0)
	await get_tree().create_timer(0.8).timeout


## Plays through Part 2 and checks every rule on the way.
func life_test() -> void:
	var p: Player = m.player
	var life: Life = m.session.life
	var w: PlanetWorld = m.session.world
	var bad: PackedStringArray = PackedStringArray()
	var ok: Callable = func(good: bool, what: String) -> void:
		print("  ", "ok   " if good else "FAIL ", what)
		if not good:
			bad.append(what)
	_keys()
	await _until(func() -> bool: return p.settled, 25.0)
	await get_tree().create_timer(4.0).timeout
	var start: Vector3 = p.global_position
	ok.call(life.pickups.size() > 40, "%d things to pick up" % life.pickups.size())

	# Speeds, crouching and cameras
	for mode: Array in [["walk", {}, 5.0], ["run", {"fast": true}, 9.0], ["crouch", {"low": true}, 2.4]]:
		await _go(start)
		_keys({"dir": Vector2(0, -1)}.merged(mode[1], true))
		await get_tree().create_timer(0.7).timeout
		var a: Vector3 = p.global_position
		await get_tree().create_timer(1.0).timeout
		var speed: float = a.distance_to(p.global_position)
		ok.call(absf(speed - mode[2]) < 1.3, "%s speed %.1f m/s" % [mode[0], speed])
		_keys()
	await _go(start)
	ok.call(float(life.stats.stamina) > 0.0, "stamina after running %.0f" % life.stats.stamina)
	p.third_person = true
	await get_tree().create_timer(1.0).timeout
	ok.call(p.body.visible and p.camera.position.length() > 1.5, "third person camera %.1f m back" % p.camera.position.length())
	await photo(m.args.shot + "/life_1_third_person.png")
	ok.call(absf(p.body.foot_depth() - 0.9) < 0.05, "standing feet reach %.2f m down (ground contact is 0.90)" % p.body.foot_depth())
	_keys({"low": true})
	await get_tree().create_timer(0.8).timeout
	await photo(m.args.shot + "/life_2_crouch.png")
	ok.call(p.crouching and absf(p.body.foot_depth() - 0.9) < 0.05, "crouching feet reach %.2f m down" % p.body.foot_depth())
	_keys()
	await get_tree().create_timer(0.4).timeout
	p.lie_down(true)
	await get_tree().create_timer(1.0).timeout
	ok.call(p.lying and p.height == Player.FLAT and p.camera.position.y < 0.6, "lying down")
	await photo(m.args.shot + "/life_2b_lying.png")
	_keys({"dir": Vector2(0, -1)})
	var crawl: Vector3 = p.global_position
	await get_tree().create_timer(1.5).timeout
	_keys()
	ok.call(crawl.distance_to(p.global_position) > 1.0 and crawl.distance_to(p.global_position) < 2.6, "crawled %.1f m in 1.5 s" % crawl.distance_to(p.global_position))
	p.lie_down(false)
	await get_tree().create_timer(0.6).timeout
	ok.call(not p.lying and p.height == Player.TALL, "stood up again")

	# Picking up and eating
	for want: String in ["berry", "stone"]:
		for i: int in life.pickups.size():
			if life.pickups[i].item == want and not life.taken.has(i):
				await _go(life.pickups[i].pos + w.up_at(life.pickups[i].pos) * 1.6)
				await get_tree().create_timer(0.3).timeout
				if want == "berry":
					await photo(m.args.shot + "/life_3_berries.png")
				m.use_target()
				await get_tree().create_timer(0.3).timeout
				break
	ok.call(life.inventory.get("berry", 0) >= 3 and life.inventory.has("fiber") and life.inventory.has("stone"), "picked up %s" % life.inventory)
	life.players[1].stats.food = 50.0
	life.ask("eat", 0, "berry")
	await get_tree().create_timer(0.4).timeout
	ok.call(absf(float(life.stats.food) - 62.0) < 0.5, "berries raise food to %.1f" % life.stats.food)

	# Swimming, drinking, diving and drowning
	var sea: Vector3 = w.find_sea(start)
	ok.call(sea != Vector3.ZERO, "found deep water %.0f m away" % sea.distance_to(start))
	await _go(sea + w.up_at(sea) * 0.5)
	await get_tree().create_timer(2.0).timeout
	ok.call(p.swimming and not p.eye_under and absf(p.altitude() - Player.FLOAT_AT) < 0.2, "floats with the head out, at %.2f m" % p.altitude())
	life.players[1].stats.water = 40.0
	await get_tree().create_timer(0.3).timeout
	m.target = m.find_target()
	m.use_target()
	await get_tree().create_timer(0.4).timeout
	ok.call(float(life.stats.water) > 64.0, "drinking raises water to %.1f" % life.stats.water)
	_keys({"dir": Vector2(0, -1)})
	var from: Vector3 = p.global_position
	await get_tree().create_timer(3.0).timeout
	ok.call(from.distance_to(p.global_position) > 6.0, "swam %.1f m in 3 s" % from.distance_to(p.global_position))
	await photo(m.args.shot + "/life_4_swimming.png")
	p.third_person = false
	_keys({"low": true})
	await get_tree().create_timer(2.5).timeout
	ok.call(p.altitude() < -4.0 and p.eye_under, "dives to %.1f m" % p.altitude())
	ok.call(float(life.stats.breath) < 96.0, "breath falls to %.0f" % life.stats.breath)
	await photo(m.args.shot + "/life_5_underwater.png")
	_keys({"jump": true})
	await get_tree().create_timer(4.0).timeout
	_keys()
	await get_tree().create_timer(4.5).timeout
	ok.call(not p.eye_under and float(life.stats.breath) > 99.0, "comes up and breathes again")
	_keys({"low": true})
	await get_tree().create_timer(1.5).timeout
	life.players[1].stats.breath = 4.0
	var carried: Dictionary = life.inventory.duplicate()
	var causes: Array = []
	life.died.connect(func(c: String) -> void: causes.append(c))
	await _until(func() -> bool: return p.dead, 25.0)
	_keys()
	await get_tree().create_timer(1.0).timeout
	ok.call(causes == ["drowning"], "died of %s" % [causes])
	ok.call(carried.size() > 2 and life.inventory == carried, "kept everything while dead %s" % life.inventory)
	await photo(m.args.shot + "/life_6_death.png")
	life.ask("wake")
	await _until(func() -> bool: return p.settled and not p.dead, 25.0)
	await get_tree().create_timer(1.0).timeout
	ok.call(float(life.stats.health) == 100.0 and p.global_position.distance_to(start) < 15.0, "woke up on the beach with full health")
	ok.call(life.inventory == carried, "woke up with everything %s" % life.inventory)

	# Falling
	await _go(start)
	var up: Vector3 = w.up_at(start)
	p.global_position = start + up * 9.0
	await get_tree().create_timer(3.0).timeout
	var left: float = float(life.stats.health)
	ok.call(left > 40.0 and left < 90.0, "a 9 m fall leaves %.0f health" % left)
	p.global_position = p.global_position + up * 45.0
	await _until(func() -> bool: return p.dead, 10.0)
	ok.call(causes == ["drowning", "fall"], "a 45 m fall is deadly")
	await get_tree().create_timer(1.2).timeout
	life.ask("wake")
	await _until(func() -> bool: return p.settled and not p.dead, 25.0)

	# Dry tunnels below sea level, and cold places
	var pole: Vector3 = Vector3(1, 0, 0) * (PlanetWorld.ROUND_RADIUS + maxf(0.0, w.natural_height(Vector3(1, 0, 0))) + 2.0)
	ok.call(w.temperature(start) > 24.0 and w.temperature(pole) < -8.0, "warm start %.0f C, cold pole %.0f C" % [w.temperature(start), w.temperature(pole)])
	ok.call(not w.is_water(start.normalized() * (PlanetWorld.ROUND_RADIUS - 15.0)), "holes on land stay dry below sea level")
	ok.call(p.rescues == 0, "never fell through the ground")
	print("LIFE %s" % ("ALL GOOD" if bad.is_empty() else "%d PROBLEMS: %s" % [bad.size(), "; ".join(bad)]))
	get_tree().quit(bad.size())


## Run 1 digs with real tools and saves. Run 2 is a fresh start that checks everything is still there.
func save_test() -> void:
	var note: String = "user://autotest.json"
	var bad: PackedStringArray = PackedStringArray()
	var ok: Callable = func(good: bool, what: String) -> void:
		print("  ", "ok   " if good else "FAIL ", what)
		if not good:
			bad.append(what)
	var s: Session = m.session
	var life: Life = s.life
	var second: bool = m.args.save_test == "2"
	var before: Dictionary = {}
	if second:
		before = JSON.parse_string(FileAccess.get_file_as_string(note))
	s.save_id = str(before.id) if second else WorldSave.create("Automatic test", 7)
	var save: Dictionary = WorldSave.read(s.save_id)
	s.start_solo("round", int(save.seed), save)
	await _until(func() -> bool: return m.player != null, 60.0)
	var p: Player = m.player
	_keys()
	await _until(func() -> bool: return p.settled, 30.0)
	await get_tree().create_timer(3.0).timeout
	if second:
		var was: Vector3 = Vector3(before.pos[0], before.pos[1], before.pos[2])
		ok.call(p.global_position.distance_to(was) < 1.0 and p.rescues == 0, "back in the tunnel, %.2f m from where I left" % p.global_position.distance_to(was))
		ok.call(s.checksum() == before.checksum, "the ground is exactly the same after %d digs" % s.ops.size())
		var same: bool = life.inventory.size() == before.items.size()
		for item: String in before.items:
			same = same and int(life.inventory.get(item, 0)) == int(before.items[item])
		ok.call(same, "carrying the same things %s" % life.inventory)
		ok.call(p.hands.bar[5] == "drill" and p.hands.held() == "drill", "hotbar is the same, holding %s" % p.hands.held())
		ok.call(absf(float(life.stats.food) - float(before.food)) < 1.0, "just as hungry: %.0f" % life.stats.food)
		await photo(m.args.get("shot", ".") + "/save_2.png")
		var furthest: float = 0.0
		var each: Array = []
		for way: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
			p.place(was)
			await _until(func() -> bool: return p.settled, 10.0)
			_keys({"dir": way})
			await get_tree().create_timer(1.5).timeout
			each.append(snappedf(p.global_position.distance_to(was), 0.1))
			furthest = maxf(furthest, each[-1])
			if each[-1] < 2.0:
				# The roof can be too low to stand. A player would duck.
				_keys({"dir": way, "low": true})
				await get_tree().create_timer(1.5).timeout
				furthest = maxf(furthest, p.global_position.distance_to(was))
		_keys()
		ok.call(furthest > 2.0 and p.rescues == 0, "can walk around in it, metres each way: %s" % [each])
		WorldSave.delete(s.save_id)
		s.save_id = ""
		DirAccess.remove_absolute(note)
	else:
		await _equip("", life.recipes.stone_pick.needs)
		life.ask("craft", 0, "stone_pick")
		await get_tree().create_timer(0.3).timeout
		ok.call(life.inventory.has("stone_pick") and life.inventory.has("drill"), "crafted a pick, and has the drill")
		p.hands.put(5, "drill")
		p.hands.select(5)
		p.pitch = -1.0
		_keys({"dir": Vector2(0, -1), "hold": DigRules.DIG})
		await get_tree().create_timer(14.0).timeout
		p.pitch = -0.25
		await get_tree().create_timer(14.0).timeout
		_keys()
		await get_tree().create_timer(1.0).timeout
		ok.call(s.ops.size() > 12, "%d digs with the drill" % s.ops.size())
		ok.call(int(life.inventory.get("stone", 0)) + int(life.inventory.get("dirt", 0)) + int(life.inventory.get("sand", 0)) > 20, "digging gave %s" % life.inventory)
		p.wanted_brush = 0.75
		for i: int in 60:  # Look around for a wall that is close, but not too close.
			p.pitch = -0.8 + 0.2 * (i % 7)
			p.yaw_input += 0.35 if i % 7 == 0 else 0.0
			await get_tree().create_timer(0.1).timeout
			var wall: Dictionary = p.aim()
			if not wall.is_empty() and p.head().distance_to(wall.position) > 3.2:
				break
		var had: int = s.ops.size()
		_keys({"hold": DigRules.FILL})
		await get_tree().create_timer(2.5).timeout
		_keys()
		await get_tree().create_timer(1.0).timeout
		ok.call(s.ops.size() > had, "filled %d times, now carrying %s" % [s.ops.size() - had, life.inventory])
		await photo(m.args.get("shot", ".") + "/save_1.png")
		s.save_now()
		var at: Vector3 = p.global_position
		var f: FileAccess = FileAccess.open(note, FileAccess.WRITE)
		f.store_string(JSON.stringify({"id": s.save_id, "pos": [at.x, at.y, at.z], "checksum": s.checksum(), "items": life.inventory, "food": life.stats.food}, "", true, true))
		f.close()
	print("SAVE%s %s" % [m.args.save_test, "ALL GOOD" if bad.is_empty() else "%d PROBLEMS" % bad.size()])
	get_tree().quit(bad.size())


## Runs, jumps, swims and digs at random, and counts anything that should never happen.
func marathon() -> void:
	var s: Session = m.session
	var life: Life = s.life
	await _until(func() -> bool: return m.player != null, 60.0)
	var p: Player = m.player
	await _equip("drill", {"claw_spear": 1, "drill": 1, "dirt": 500})
	_keys()
	await _until(func() -> bool: return p.settled, 30.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(m.args.get("seed", "7")) + hash(m.args.get("at", ""))
	var end: int = Time.get_ticks_msec() + int(float(m.args.marathon) * 1000.0)
	var deaths: Dictionary = {}
	life.died.connect(func(c: String) -> void: deaths[c] = int(deaths.get(c, 0)) + 1)
	var buried: int = 0
	var frozen: int = 0
	var far: float = 0.0
	var deepest: float = 0.0
	var next: int = 0
	var last: Vector3 = p.global_position
	while Time.get_ticks_msec() < end:
		if p.dead:
			await get_tree().create_timer(0.5).timeout
			life.ask("wake")
			await _until(func() -> bool: return not p.dead and p.settled, 30.0)
			last = p.global_position
		if Time.get_ticks_msec() > next:
			next = Time.get_ticks_msec() + rng.randi_range(400, 3500)
			var wet: bool = p.swimming
			_keys({"dir": Vector2(rng.randf_range(-0.5, 0.5), -1.0 if rng.randf() < 0.85 else 0.6), "fast": rng.randf() < 0.5,
				"jump": rng.randf() < (0.5 if wet else 0.2), "low": rng.randf() < 0.12,
				"hold": -1 if rng.randf() < 0.45 or wet else (DigRules.DIG if rng.randf() < 0.85 else DigRules.FILL)})
			p.pitch = rng.randf_range(-1.4, 0.5)
			p.yaw_input += rng.randf_range(-0.9, 0.9)
			p.wanted_brush = rng.randf_range(0.6, 3.0)
			p.hands.select(p.hands.bar.find("claw_spear" if rng.randf() < 0.3 else "drill"))
			p.third_person = rng.randf() < 0.3
		await get_tree().physics_frame
		if p.settled and not p.dead:
			buried += int(s.world.tool.get_voxel_f_interpolated(p.global_position) < -0.6)
			frozen += int(p._not_ready > 0.0 and not p._ground_ready(0.0))
			deepest = maxf(deepest, s.world.natural_height(p.global_position) - p.altitude())
			if last.distance_to(p.global_position) < 3.0:
				far += last.distance_to(p.global_position)
			last = p.global_position
	print("MARATHON ", JSON.stringify({"seconds": int(m.args.marathon), "travelled_m": roundi(far), "digs": s.ops.size(), "deepest_m": roundi(deepest), "rescues": p.rescues, "buried_frames": buried, "caught": p.caught, "held": p.held_frames, "frozen_frames": frozen, "deaths": deaths, "bites": s.creatures.bites, "raptors": s.creatures.beasts.size(), "health": roundi(life.stats.health)}))
	get_tree().quit(0 if p.rescues == 0 else 1)


func _look_at(point: Vector3) -> void:
	var p: Player = m.player
	var up: Vector3 = p.up_now()
	var away: Vector3 = point - p.head()
	var flat: Vector3 = (away - up * away.dot(up)).normalized()
	p.global_basis = Basis.looking_at(flat, up)
	p.pitch = asin(clampf(away.normalized().dot(up), -1.0, 1.0))


## Takes photos of the ground types and caves.
func tour() -> void:
	var w: PlanetWorld = m.session.world
	await _until(func() -> bool: return m.player != null, 60.0)
	var p: Player = m.player
	m.session.testing = true
	_keys()
	await _until(func() -> bool: return p.settled, 30.0)
	await get_tree().create_timer(4.0).timeout
	await photo(m.args.shot + "/tour_1_beach.png")
	# A wide pit inland, to see the layers.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	var start: Vector3 = p.global_position
	for i: int in 500:
		var at: Vector3 = w.surface_near(start + Vector3(rng.randf_range(-250, 250), rng.randf_range(-250, 250), rng.randf_range(-250, 250)))
		if w.natural_height(at) > 12.0 and absf(w.altitude(at) - w.natural_height(at)) < 1.5:
			var up: Vector3 = w.up_at(at)
			for d: int in 5:
				for a: int in 6:
					m.session._apply(m.session.ops.size() + 1, DigRules.make_op(DigRules.DIG, at - up * d * 2.2 + up.cross(Vector3.RIGHT).normalized().rotated(up, a * TAU / 6.0) * 2.5, 3.0))
			await _go(at - up * 7.0)
			_look_at(p.head() + up.cross(Vector3.RIGHT).normalized() * 5.0 + up * 2.5)
			await get_tree().create_timer(3.0).timeout
			await photo(m.args.shot + "/tour_2_layers.png")
			break
	# Ore showing in a cave wall, then the biggest cave nearby.
	var seen: Dictionary = {}
	var hall: Vector3 = Vector3.ZERO
	var hall_size: float = 0.0
	for i: int in 60000:
		var dir: Vector3 = (start + Vector3(rng.randf_range(-600, 600), rng.randf_range(-600, 600), rng.randf_range(-600, 600))).normalized()
		var high: float = w.natural_height(dir)
		if high < 6.0:
			continue
		var at: Vector3 = dir * (PlanetWorld.ROUND_RADIUS + high - rng.randf_range(12.0, 90.0))
		var open: float = w.tool.get_voxel_f(Vector3i(at.round()))
		if open < 1.5:
			continue
		if open > hall_size:
			hall_size = open
			hall = at
		if seen.size() < 2:
			for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				for far: float in [3.0, 4.0, 5.0]:
					var cell: Vector3i = Vector3i((at + side * far).round())
					if w.tool.get_voxel_f(cell) < 0.0:
						var ground: String = w.ground_names[w.ground_at(cell)]
						if ground in ["copper", "iron"] and not seen.has(ground):
							seen[ground] = [at, Vector3(cell)]
						break
	for ground: String in seen:
		await _go(seen[ground][0])
		_look_at(seen[ground][1])
		await get_tree().create_timer(2.5).timeout
		print("%s: looking at %s" % [ground, m.hud.ground.text])
		await photo(m.args.shot + "/tour_3_%s.png" % ground)
	await _go(hall)
	await get_tree().create_timer(3.0).timeout
	print("hall %.0f m under the surface" % (w.natural_height(hall) - w.altitude(hall)))
	p.third_person = true
	await get_tree().create_timer(1.5).timeout
	await photo(m.args.shot + "/tour_4_hall.png")
	print("TOUR done")
	get_tree().quit()


## Walks up to the nearest tree and chops it down.
func _chop_tree(ok: Callable) -> void:
	var p: Player = m.player
	var life: Life = m.session.life
	var nature: Nature = m.session.nature
	var near: Array = nature.cells_near(p.global_position, 220.0).filter(func(id: int) -> bool: return nature.standing(id) and not nature.thing(id).rock)
	near.sort_custom(func(a: int, b: int) -> bool: return nature.thing(a).pos.distance_to(p.global_position) < nature.thing(b).pos.distance_to(p.global_position))
	ok.call(near.size() > 20, "%d trees within 220 m, the closest %.0f m away" % [near.size(), nature.thing(near[0]).pos.distance_to(p.global_position)])
	var id: int = near[0]
	var t: Dictionary = nature.thing(id)
	var side: Vector3 = t.up.cross(Vector3.RIGHT).normalized()
	var spot: Vector3 = Vector3.INF
	for i: int in 16:
		var ground: Vector3 = m.session.world.ground_under(t.pos + side.rotated(t.up, i * 0.4) * 1.9, 2.0, 2.0)
		if ground != Vector3.INF and absf((ground - t.pos).dot(t.up)) < 0.8:
			spot = ground
			break
	await _go(spot + t.up * 1.1)
	_look_at(t.pos + t.up * 1.4)
	await get_tree().create_timer(0.5).timeout
	ok.call(p.hands.thing == id, "looking at a %s" % t.kind)
	# Bare hands do nothing
	p.hands.put(7, "")
	p.hands.select(7)
	_keys({"hold": DigRules.DIG})
	await get_tree().create_timer(1.5).timeout
	ok.call(nature.health_left(id) == 1.0 and p.hands.ground_text.contains("hatchet"), "hands cannot chop: '%s'" % p.hands.ground_text)
	_keys()
	p.hands.select(p.hands.bar.find("hatchet"))
	await photo(m.args.shot + "/hunt_0_tree.png")
	var began: int = Time.get_ticks_msec()
	_keys({"hold": DigRules.DIG})
	await _until(func() -> bool: return nature.cut.has(id), 15.0)
	_keys()
	await get_tree().create_timer(0.3).timeout
	ok.call(nature.cut.has(id) and int(life.inventory.get("wood", 0)) == int(nature.gives(t).wood), "chopped it down in %.1f s for %s" % [(Time.get_ticks_msec() - began) / 1000.0, life.inventory])
	await get_tree().create_timer(0.5).timeout
	await photo(m.args.shot + "/hunt_0b_falling.png")
	# Is the trunk gone, and are other trunks solid?
	ok.call(not nature.blocked(t.pos + t.up, 0.3), "the way is free where it stood")
	var other: Dictionary = nature.thing(near[1])
	await _go(other.pos + other.up.cross(Vector3.RIGHT).normalized() * 3.0 + other.up * 1.5)
	_look_at(other.pos + other.up * 1.5)
	_keys({"dir": Vector2(0, -1)})
	var closest: float = INF
	for i: int in 90:
		await get_tree().physics_frame
		var to: Vector3 = p.global_position - other.pos
		closest = minf(closest, (to - other.up * to.dot(other.up)).length())
	_keys()
	ok.call(closest > float(other.wide) + 0.3, "cannot walk through a trunk, stopped %.2f m from its middle" % closest)


## Mines a boulder with the hatchet and a metal rock with the pick, and follows a marker down to its deposit.
func _mine_test(ok: Callable) -> void:
	var p: Player = m.player
	var life: Life = m.session.life
	var nature: Nature = m.session.nature
	var w: PlanetWorld = m.session.world
	life.players[1].items["stone_pick"] = 1
	life._send_items(1)
	var found: Dictionary = {}
	for id: int in nature.cells_near(p.global_position, 700.0):
		if nature.standing(id):
			var kind: String = nature.thing(id).kind
			if not found.has(kind):
				found[kind] = []
			found[kind].append(id)
	var counts: Dictionary = {}
	for kind: String in found:
		counts[kind] = found[kind].size()
	print("  note  within 700 m: %s" % counts)
	for job: Array in [["boulder", "hatchet", "stone"], ["metal_rock", "stone_pick", "iron_ore"]]:
		if not found.has(job[0]):
			ok.call(false, "found a %s" % job[0])
			continue
		var id: int = found[job[0]][0]
		var t: Dictionary = nature.thing(id)
		p.hands.put(6, job[1])
		p.hands.select(6)
		var side: Vector3 = t.up.cross(Vector3.RIGHT).normalized()
		var spot: Vector3 = t.pos + side * (float(t.wide) + 1.2)
		for i: int in 16:
			var ground: Vector3 = w.ground_under(t.pos + side.rotated(t.up, i * 0.4) * (float(t.wide) + 1.2), 2.5, 2.5)
			if ground != Vector3.INF and absf((ground - t.pos).dot(t.up)) < 1.0:
				spot = ground
				break
		await _go(spot + t.up * 1.1)
		_look_at(t.pos + t.up * float(t.wide) * 0.5)
		await get_tree().create_timer(0.5).timeout
		await photo(m.args.shot + "/hunt_7_%s.png" % job[0])
		ok.call(p.hands.thing == id, "looking at '%s', %.1f m wide" % [p.hands.ground_text, float(t.wide) * 2.0])
		var had: int = int(life.inventory.get(job[2], 0))
		var began: int = Time.get_ticks_msec()
		_keys({"hold": DigRules.DIG})
		await get_tree().create_timer(2.5).timeout
		var part: int = int(life.inventory.get(job[2], 0)) - had
		await _until(func() -> bool: return nature.cut.has(id), 30.0)
		_keys()
		await get_tree().create_timer(0.3).timeout
		var total: int = int(life.inventory.get(job[2], 0)) - had
		ok.call(part > 0 and total == int(nature.gives(t)[job[2]]), "mined it with the %s in %.0f s for %d %s, a little with every hit" % [job[1], (Time.get_ticks_msec() - began) / 1000.0, total, job[2]])
	# Does the marker tell the truth?
	var right: int = 0
	var markers: int = 0
	for kind: String in found:
		if kind.ends_with("_marker"):
			for id: int in found[kind]:
				var t: Dictionary = nature.thing(id)
				markers += 1
				var real: String = w.ground_names[w.ground_at(Vector3i((t.pos - t.up * float(t.depth)).round()))]
				right += int(real == str(nature.rules.kinds[kind].ore))
	ok.call(markers > 0 and right >= markers * 0.85, "%d of %d marker rocks point at a real deposit" % [right, markers])


## Throws a spear at the ground and picks it up again.
func _throw_test(ok: Callable) -> void:
	var p: Player = m.player
	var life: Life = m.session.life
	var drops: Drops = m.session.drops
	await _go(m.session.world.find_spawn() + m.session.world.up_at(m.session.world.find_spawn()) * 1.5)
	p.pitch = -0.12
	await get_tree().create_timer(0.3).timeout
	# A quick tap must not throw
	_keys({"hold": DigRules.FILL})
	await get_tree().create_timer(0.08).timeout
	_keys()
	await get_tree().create_timer(0.3).timeout
	ok.call(drops.flying.is_empty() and life.inventory.has("spear"), "a quick tap does not throw")
	_keys({"hold": DigRules.FILL})
	await get_tree().create_timer(0.8).timeout
	await photo(m.args.shot + "/hunt_1b_aim.png")
	ok.call(p.hands.pull == 1.0 and p.doing() & Player.FLAG_AIM != 0, "pulled back")
	_keys()
	await get_tree().create_timer(0.12).timeout
	ok.call(drops.flying.size() == 1 and not life.inventory.has("spear") and p.hands.held() == "", "the spear flies, and my hand is empty")
	await _until(func() -> bool: return drops.lying.size() == 1, 12.0)
	var d: Dictionary = drops.lying.values()[0]
	var away: float = d.pos.distance_to(p.global_position)
	ok.call(drops.lying.size() == 1 and away > 8.0, "it landed %.0f m away" % away)
	await _go(d.pos + m.session.world.up_at(d.pos) * 1.3)
	_look_at(d.pos)
	await get_tree().create_timer(0.4).timeout
	await photo(m.args.shot + "/hunt_1c_stuck.png")
	m.target = m.find_target()
	ok.call(m.target.get("what", "") == "drop", "can pick it up")
	m.use_target()
	await get_tree().create_timer(0.4).timeout
	ok.call(life.inventory.get("spear", 0) == 1 and drops.lying.is_empty() and p.hands.held() == "spear", "and it is back in my hand")


## From empty hands to a claw spear, checking every step of the first hunt.
func hunt_test() -> void:
	var p: Player = m.player
	var life: Life = m.session.life
	var w: PlanetWorld = m.session.world
	var herd: Creatures = m.session.creatures
	var hands: Hands = p.hands
	var bad: PackedStringArray = PackedStringArray()
	var ok: Callable = func(good: bool, what: String) -> void:
		print("  ", "ok   " if good else "FAIL ", what)
		if not good:
			bad.append(what)
	herd._spawn_timer = 1000000.0
	_keys()
	await _until(func() -> bool: return p.settled, 25.0)
	await get_tree().create_timer(3.0).timeout

	# Gather and craft
	life.ask("craft", 0, "spear")
	await get_tree().create_timer(0.3).timeout
	ok.call(not life.inventory.has("spear"), "no spear without materials")
	# Enough for the hatchet and the spear, whatever this time period asks for them.
	var wants: Dictionary = {}
	for made: String in ["hatchet", "spear"]:
		for n: String in life.recipes[made].needs:
			if n != "wood":
				wants[n] = int(wants.get(n, 0)) + int(life.recipes[made].needs[n])
	for want: Array in [["fiber", int(wants.get("fiber", 0))], ["stone", int(wants.get("stone", 0))]]:
		for i: int in life.pickups.size():
			if int(life.inventory.get(want[0], 0)) >= int(want[1]):
				break
			if life.pickups[i].item == ("berry" if want[0] == "fiber" else want[0]) and not life.taken.has(i):
				await _go(life.pickups[i].pos + w.up_at(life.pickups[i].pos) * 1.4)
				life.ask("pickup", i)
				await get_tree().create_timer(0.2).timeout
	ok.call(int(life.inventory.get("fiber", 0)) >= int(wants.get("fiber", 0)) and int(life.inventory.get("stone", 0)) >= int(wants.get("stone", 0)) and not life.inventory.has("wood"), "gathered %s, no wood lying around" % life.inventory)
	ok.call(m.hud.gains.get_child_count() > 0, "the screen shows what I got")
	life.ask("craft", 0, "hatchet")
	await get_tree().create_timer(0.3).timeout
	ok.call(life.inventory.has("hatchet"), "crafted a hatchet without wood")
	await _chop_tree(ok)
	m.hud.bag.show()
	m.hud.bag.refresh()
	await get_tree().create_timer(0.5).timeout
	await photo(m.args.shot + "/hunt_1_inventory.png")
	var wood: int = int(life.inventory.wood)
	m.hud.bag.crafts._rows["spear"].button.pressed.emit()
	await get_tree().create_timer(0.4).timeout
	m.hud.bag.hide()
	ok.call(life.inventory.get("spear", 0) == 1 and int(life.inventory.get("wood", 0)) == wood - int(life.recipes.spear.needs.wood), "crafted a spear, now carrying %s" % life.inventory)
	ok.call(hands.bar.has("spear"), "the spear went to the hotbar %s" % [hands.bar])
	hands.select(hands.bar.find("berry"))
	life.players[1].stats.food = 50.0
	var berries: int = int(life.inventory.berry)
	_keys({"hold": DigRules.DIG})
	await get_tree().create_timer(0.8).timeout
	_keys()
	await get_tree().create_timer(0.3).timeout
	ok.call(int(life.inventory.get("berry", 0)) == berries - 1, "one click eats one berry, food %.0f" % life.stats.food)
	hands.select(hands.bar.find("spear"))
	await get_tree().create_timer(0.3).timeout
	ok.call(hands.held() == "spear" and life.held.get(1, "") == "spear", "everyone sees the spear in my hand")

	await _throw_test(ok)
	await _go(w.find_spawn() + w.up_at(w.find_spawn()) * 1.5)

	# Meet a raptor
	var up: Vector3 = p.up_now()
	var ahead: Vector3 = -p.global_basis.z
	var spot: Vector3 = Vector3.INF
	for i: int in 200:
		var guess: Vector3 = p.global_position + ahead.rotated(up, i * 0.7) * (14.0 + i * 0.05)
		var ground: Vector3 = w.ground_under(guess, 6.0, 8.0)
		if ground != Vector3.INF and herd._room_at(ground) and w.clear_line(ground + up * 1.5, p.head()):
			spot = ground
			break
	ok.call(spot != Vector3.INF, "found a place for the raptor")
	var id: int = herd.spawn("raptor", spot)
	var b: Creatures.Beast = herd.beasts[id]
	_look_at(herd.middle(b))
	await _until(func() -> bool: return b.state == Creatures.ALERT, 6.0)
	ok.call(b.state == Creatures.ALERT, "the raptor notices me %.0f m away" % b.pos.distance_to(p.global_position))
	await get_tree().create_timer(0.45).timeout
	await photo(m.args.shot + "/hunt_2_alert.png")
	await _until(func() -> bool: return b.state == Creatures.CHASE, 3.0)
	await _until(func() -> bool: return b.pos.distance_to(p.global_position) < 7.0, 8.0)
	_look_at(herd.middle(b))
	await photo(m.args.shot + "/hunt_3_chase.png")
	var before: int = herd.bites
	await _until(func() -> bool: return herd.bites > before, 10.0)
	ok.call(herd.bites > before and float(life.stats.health) < 95.0, "it bites, health %.0f" % life.stats.health)
	_look_at(herd.middle(b))
	await get_tree().create_timer(0.1).timeout
	await photo(m.args.shot + "/hunt_4_fight.png")

	# Throw first, from close by
	_look_at(herd.middle(b))
	var health: float = b.health
	_keys({"hold": DigRules.FILL})
	for i: int in 45:
		_look_at(herd.middle(b))
		await get_tree().physics_frame
	_keys()
	await get_tree().create_timer(0.6).timeout
	ok.call(b.health <= health - 35.0, "the thrown spear takes %.0f of its %.0f health" % [health - b.health, b.max_health])
	life.players[1].stats.health = 100.0
	life.players[1].items["spear"] = 1
	life._send_items(1)
	await get_tree().create_timer(0.2).timeout

	# Fight back
	var began: int = Time.get_ticks_msec()
	var swings: int = hands.swings
	while b.state != Creatures.DEAD and not p.dead and Time.get_ticks_msec() - began < 60000:
		_look_at(herd.middle(b))
		# Run after it when it flees.
		var gone: bool = b.pos.distance_to(p.global_position) > 3.5
		_keys({"hold": DigRules.DIG, "dir": Vector2(0, -1) if gone else Vector2.ZERO, "fast": gone})
		await get_tree().physics_frame
	_keys()
	ok.call(b.state == Creatures.DEAD, "killed it in %.1f s with %d swings, %d bites taken, health left %.0f" % [(Time.get_ticks_msec() - began) / 1000.0, hands.swings - swings, herd.bites - before, life.stats.health])
	await _go(b.pos + w.up_at(b.pos) * 1.2 - b.dir * 2.0)
	_look_at(b.pos)
	await get_tree().create_timer(1.0).timeout
	# A thrown spear may lie closer than the body. E takes that first, like it should.
	for i: int in 3:
		m.target = m.find_target()
		if m.target.get("what", "") != "drop":
			break
		m.use_target()
		await get_tree().create_timer(0.3).timeout
	m.target = m.find_target()
	ok.call(m.target.get("what", "") == "gather", "can gather from it")
	await photo(m.args.shot + "/hunt_5_body.png")
	m.use_target()
	await get_tree().create_timer(0.4).timeout
	ok.call(int(life.inventory.get("raw_meat", 0)) == 4 and int(life.inventory.get("claw", 0)) == 2 and int(life.inventory.get("hide", 0)) == 3 and not herd.beasts.has(id), "got %s" % life.inventory)

	await _mine_test(ok)

	# Better spear
	await photo(m.args.shot + "/hunt_5b_loot.png")
	life.players[1].items["wood"] = 3
	life.ask("craft", 0, "claw_spear")
	await get_tree().create_timer(0.4).timeout
	ok.call(life.inventory.has("claw_spear"), "crafted the claw spear")
	hands.select(hands.bar.find("claw_spear"))
	p.third_person = true
	p.pitch = -0.1
	await get_tree().create_timer(1.2).timeout
	await photo(m.args.shot + "/hunt_6_claw_spear.png")
	p.third_person = false

	# Hiding behind a ditch
	await _go(w.surface_near(w.find_spawn()) + w.up_at(w.find_spawn()) * 1.5)
	up = p.up_now()
	id = herd.spawn("raptor", w.surface_near(p.global_position + ahead * 14.0))
	b = herd.beasts[id]
	b.state = Creatures.CHASE
	b.target = 1
	life.players[1].stats.health = 100.0
	# A ditch all around me. It slows raptors down, but they can hop along rough walls.
	for ring: int in 3:
		for a: int in 16:
			m.session._apply(m.session.ops.size() + 1, DigRules.make_op(DigRules.DIG, p.global_position - up * (1.0 + ring * 2.0) + up.cross(ahead).normalized().rotated(up, a * TAU / 16.0) * 5.5, 2.2))
	b.pos = w.surface_near(p.global_position + ahead * 14.0)
	before = herd.bites
	life.players[1].stats.health = 100.0
	await get_tree().create_timer(10.0).timeout
	print("  note  after 10 s behind a ditch: raptor %.1f m away, %d bites" % [b.pos.distance_to(p.global_position), herd.bites - before])
	ok.call(b.pos.is_finite(), "the raptor is still somewhere real")
	ok.call(p.rescues == 0, "never fell through the ground")
	print("HUNT %s" % ("ALL GOOD" if bad.is_empty() else "%d PROBLEMS: %s" % [bad.size(), "; ".join(bad)]))
	get_tree().quit(bad.size())


## Close-ups of the raptor against the sky, one photo per pose and side.
func portraits() -> void:
	var p: Player = m.player
	_keys()
	await _until(func() -> bool: return p.settled, 25.0)
	await get_tree().create_timer(3.0).timeout
	p.active = false
	m.hud.hide()
	p.marker.hide()
	p.view_item.hide()
	var up: Vector3 = p.up_now()
	var stage: Transform3D = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), p.global_position + up * 40.0)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor_mesh.mesh = plane
	m.add_child(floor_mesh)
	floor_mesh.global_transform = stage
	var poses: Array = [["stand", Creatures.IDLE, 0.0, 1.5], ["run", Creatures.CHASE, 7.8, 1.13], ["alert", Creatures.ALERT, 0.0, 1.0], ["bite", Creatures.WINDUP, 0.0, 0.4], ["dead", Creatures.DEAD, 0.0, 1.5]]
	for i: int in poses.size():
		var rig: RaptorRig = RaptorRig.new()
		rig.setup(i)
		m.add_child(rig)
		rig.global_transform = stage
		var t: float = 0.0
		while t < float(poses[i][3]):
			rig.animate(0.02, poses[i][2], poses[i][1])
			t += 0.02
		print("%s: feet %.3f m above the floor" % [poses[i][0], rig.foot_height()])
		for view: Array in [["side", Vector3(-4.2, 1.5, -0.2)], ["front", Vector3(-1.7, 1.6, -3.6)]]:
			p.camera.top_level = true
			p.camera.look_at_from_position(stage * view[1], stage * Vector3(0, 0.95, 0.15), up)
			await get_tree().process_frame
			await get_tree().process_frame
			await photo(m.args.shot + "/pose_%s_%s.png" % [poses[i][0], view[0]])
		rig.queue_free()
	print("PORTRAITS done")
	get_tree().quit()


func _key(key: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _move_mouse(by: Vector2) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.relative = by
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _press(key: Key, shift: bool = false) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		e.shift_pressed = shift
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _mouse(button: MouseButton, at: Vector2, down: bool, shift: bool = false) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = button
	e.position = at
	e.global_position = at
	e.pressed = down
	e.shift_pressed = shift
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame


func _drag(from: Control, to: Control) -> void:
	var scale: float = m.get_window().content_scale_factor
	var a: Vector2 = from.get_global_rect().get_center() * scale
	var b: Vector2 = to.get_global_rect().get_center() * scale
	await _mouse(MOUSE_BUTTON_LEFT, a, true)
	for i: int in 9:
		var e: InputEventMouseMotion = InputEventMouseMotion.new()
		e.position = a.lerp(b, i / 8.0)
		e.global_position = e.position
		e.relative = (b - a) / 8.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(e)
		await get_tree().process_frame
	await _mouse(MOUSE_BUTTON_LEFT, b, false)


## Uses the keyboard and mouse like a person would. Needs a real window.
func keys_test() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var ok: Callable = func(good: bool, what: String) -> void:
		print("  ", "ok   " if good else "FAIL ", what)
		if not good:
			bad.append(what)
	await _until(func() -> bool: return m.player != null and m.player.settled, 30.0)
	var p: Player = m.player
	var life: Life = m.session.life
	var hands: Hands = p.hands
	life.players[1].items = {"dirt": 40, "wood": 6, "berry": 5, "spear": 1, "stone_pick": 1, "iron_ore": 3}
	life._give_kit(1)
	life._send_items(1)
	await get_tree().create_timer(0.5).timeout
	ok.call(hands.bar.find("berry") < 5 and hands.bar.find("spear") < 5 and hands.bar.find("stone_pick") < 5, "tools, weapons and food come first %s" % [hands.bar])
	ok.call(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "the mouse controls the camera")
	await _press(KEY_3)
	ok.call(hands.slot == 2, "3 picks the third slot")
	await _mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO, true)
	ok.call(p.third_person and hands.slot == 2, "scrolling out goes to third person, and keeps the item")
	for i: int in 3:
		await _mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO, true)
	ok.call(p.camera_distance > 3.5, "and further back, %.1f m" % p.camera_distance)
	for i: int in 4:
		await _mouse(MOUSE_BUTTON_WHEEL_UP, Vector2.ZERO, true)
	ok.call(not p.third_person, "scrolling in goes back to first person")
	await _press(KEY_X)
	await _until(func() -> bool: return p.lying, 30.0)
	ok.call(p.lying, "X lies down")
	await _press(KEY_X)
	await _until(func() -> bool: return not p.lying, 30.0)
	ok.call(not p.lying, "X stands up")
	var size: float = p.brush
	await _mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO, true, true)
	ok.call(p.brush == size - 0.25 and hands.slot == 2, "Shift and wheel changes the hole size to %.2f" % p.brush)
	await _press(KEY_TAB)
	ok.call(m.hud.bag.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Tab opens the inventory")
	await get_tree().create_timer(0.3).timeout
	await photo(m.args.get("shot", ".") + "/keys_1_open.png")
	var bag: InventoryWindow = m.hud.bag
	var from: ItemSlot = bag._slots.filter(func(s: ItemSlot) -> bool: return s.item == "iron_ore")[0]
	await _drag(from, m.hud.hotbar._slots[7])
	ok.call(hands.bar[7] == "iron_ore", "dragged iron ore to slot 8 %s" % [hands.bar])
	await _drag(m.hud.hotbar._slots[7], m.hud.hotbar._slots[0])
	ok.call(hands.bar[0] == "iron_ore", "dragged it to slot 1 %s" % [hands.bar])
	await _drag(m.hud.hotbar._slots[0], bag._slots[10])
	ok.call(not hands.bar.has("iron_ore") and life.inventory.has("iron_ore"), "dragged it off the bar, still in the bag")
	bag.hovered = "wood"
	await _press(KEY_6)
	ok.call(hands.bar[5] == "wood", "pointing at wood and pressing 6 puts it there")
	await _press(KEY_ESCAPE)
	ok.call(not bag.visible and not m.hud.pause_box.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Esc closes the inventory")
	await _press(KEY_ESCAPE)
	ok.call(m.hud.pause_box.visible and m.session.creatures.frozen, "Esc again opens the menu and stops the world")
	await _press(KEY_ESCAPE)
	ok.call(not m.hud.pause_box.visible and not m.session.creatures.frozen, "and closes it")
	hands.select(hands.bar.find("berry"))
	life.players[1].stats.food = 40.0
	await _mouse(MOUSE_BUTTON_LEFT, Vector2(300, 300), true)
	await get_tree().create_timer(0.6).timeout
	await _mouse(MOUSE_BUTTON_LEFT, Vector2(300, 300), false)
	ok.call(int(life.inventory.berry) == 4, "a click eats one berry")
	hands.select(hands.bar.find("spear"))
	await get_tree().create_timer(0.3).timeout
	await _mouse(MOUSE_BUTTON_RIGHT, Vector2(300, 300), true)
	await get_tree().create_timer(0.7).timeout
	ok.call(hands.pull == 1.0, "holding the right button aims the spear")
	await _mouse(MOUSE_BUTTON_RIGHT, Vector2(300, 300), false)
	await get_tree().create_timer(0.3).timeout
	ok.call(not life.inventory.has("spear") and hands.throws == 1, "letting go throws it")
	# The ore wheel
	hands.select(hands.bar.find("scanner"))
	await _key(KEY_R, true)
	ok.call(m.hud.wheel.visible and not m.hud.ground.visible, "holding R with the scanner opens the wheel")
	var facing: Basis = p.camera.global_basis
	await _move_mouse(Vector2(60, -15))
	ok.call(m.hud.wheel.chosen == 1 and p.camera.global_basis.is_equal_approx(facing), "moving the mouse picks an ore, the camera stays still")
	await _mouse(MOUSE_BUTTON_WHEEL_DOWN, Vector2.ZERO, true)
	ok.call(m.hud.wheel.chosen == 2 and not p.third_person, "scrolling picks the next one, without zooming")
	await get_tree().create_timer(0.3).timeout
	await photo(m.args.get("shot", ".") + "/keys_2_wheel.png")
	await _key(KEY_R, false)
	ok.call(not m.hud.wheel.visible and hands.scan_for == m.scan_choices[2], "letting go chooses %s" % hands.scan_for)
	await _mouse(MOUSE_BUTTON_LEFT, Vector2(300, 300), true)
	await _mouse(MOUSE_BUTTON_LEFT, Vector2(300, 300), false)
	await _until(func() -> bool: return not m.scanner.scanning, 30.0)
	ok.call(m.scanner.marks.size() == 10 and m.scanner.marks.all(func(k: Dictionary) -> bool: return k.ore == hands.scan_for), "and only that ore is marked")
	await get_tree().create_timer(0.3).timeout
	await photo(m.args.get("shot", ".") + "/keys_3_one_ore.png")
	hands.select(hands.bar.find("stone_pick"))
	var here: Vector3 = p.global_position
	await _key(KEY_R, true)
	ok.call(not m.hud.wheel.visible and p.global_position.distance_to(here) < 0.5, "R does nothing with other items")
	ok.call(m.hud.ground.visible and m.hud.cross.visible, "the crosshair is back")
	await _key(KEY_R, false)
	await _press(KEY_H)
	ok.call(not m.hud.help.visible, "H hides the key list")
	print("KEYS %s" % ("ALL GOOD" if bad.is_empty() else "%d PROBLEMS: %s" % [bad.size(), "; ".join(bad)]))
	get_tree().quit(bad.size())


## Scans at several places and checks every mark against the real ground.
func scan_test() -> void:
	var p: Player = m.player
	var w: PlanetWorld = m.session.world
	var life: Life = m.session.life
	var scanner: Scanner = m.scanner
	var bad: PackedStringArray = PackedStringArray()
	var ok: Callable = func(good: bool, what: String) -> void:
		print("  ", "ok   " if good else "FAIL ", what)
		if not good:
			bad.append(what)
	_keys()
	await _until(func() -> bool: return p.settled, 25.0)
	await get_tree().create_timer(4.0).timeout
	ok.call(life.inventory == {"scanner": 1, "drill": 1} and p.hands.held() == "scanner", "a new player starts with the scanner in hand")
	var up: Vector3 = p.up_now()
	var side: Vector3 = up.cross(Vector3.RIGHT).normalized()
	var start: Vector3 = p.global_position
	var seen: Dictionary = {}
	for i: int in 6:
		if i > 0:
			for k: int in 40:
				var at: Vector3 = w.surface_near(start + side.rotated(up, i * 1.1 + k * 0.15) * (120.0 * i))
				if w.natural_height(at) > 3.0:
					await _go(at + w.up_at(at) * 1.5)
					break
		m.frames.clear()
		var began: int = Time.get_ticks_msec()
		_keys({"hold": DigRules.DIG})
		await get_tree().create_timer(0.25).timeout
		_keys()
		ok.call(scanner.scanning, "scan %d started" % (i + 1))
		if i == 1:
			await get_tree().create_timer(0.4).timeout
			await photo(m.args.shot + "/scan_1_wave.png")
		await _until(func() -> bool: return not scanner.scanning, 20.0)
		var took: float = (Time.get_ticks_msec() - began) / 1000.0
		var slowest: float = 0.0
		for f: float in m.frames:
			slowest = maxf(slowest, f)
		var right: int = 0
		for mark: Dictionary in scanner.marks:
			var cell: Vector3i = Vector3i(mark.pos.round())
			right += int(w.tool.get_voxel_f(cell) < 0.0 and w.ground_names[w.ground_at(cell)] == mark.ore)
			seen[mark.ore] = int(seen.get(mark.ore, 0)) + 1
		ok.call(right == scanner.marks.size() and right >= 6, "%d marks, all real ore, %.1f s, slowest frame %.0f ms" % [right, took, slowest])
	print("  note  marks at 6 places: %s" % seen)
	for ore: String in m.scan_choices.slice(1):
		p.hands.scan_for = ore
		m.frames.clear()
		var began: int = Time.get_ticks_msec()
		_keys({"hold": DigRules.DIG})
		await get_tree().create_timer(0.25).timeout
		_keys()
		await _until(func() -> bool: return not scanner.scanning, 30.0)
		await get_tree().process_frame
		await get_tree().process_frame
		var took: float = (Time.get_ticks_msec() - began) / 1000.0
		var slowest: float = 0.0
		for f: float in m.frames:
			slowest = maxf(slowest, f)
		var good: int = 0
		var far: float = 0.0
		var big: int = 0
		for mark: Dictionary in scanner.marks:
			var cell: Vector3i = Vector3i(mark.pos.round())
			good += int(mark.ore == ore and w.tool.get_voxel_f(cell) < 0.0 and w.ground_names[w.ground_at(cell)] == ore)
			far = maxf(far, mark.pos.distance_to(p.global_position))
			big += int(mark.big)
		ok.call(good == 10 and scanner.marks.size() == 10 and far > 60.0 and far < 202.0, "only %s: %d of %d marks real, %d big, furthest %.0f m, %.1f s, slowest frame %.0f ms" % [ore, good, scanner.marks.size(), big, far, took, slowest])
	p.pitch = -0.7
	await get_tree().create_timer(0.5).timeout
	await photo(m.args.shot + "/scan_2_marks.png")
	if not scanner.marks.is_empty():
		var mark: Dictionary = scanner.marks[0]
		var count: int = scanner.marks.size()
		print("  note  first mark says: ", mark.label.text.replace("\n", ", "))
		m.session._apply(m.session.ops.size() + 1, DigRules.make_op(DigRules.DIG, mark.pos, 2.0))
		await get_tree().create_timer(0.3).timeout
		ok.call(scanner.marks.size() == count - 1, "a mark goes away when its ore is dug out")
	print("SCAN %s" % ("ALL GOOD" if bad.is_empty() else "%d PROBLEMS: %s" % [bad.size(), "; ".join(bad)]))
	get_tree().quit(bad.size())


## Photos from the same places every time, to compare the graphics.
func look_tour() -> void:
	var w: PlanetWorld = m.session.world
	await _until(func() -> bool: return m.player != null, 60.0)
	var p: Player = m.player
	m.session.testing = true
	_keys()
	await _until(func() -> bool: return p.settled, 60.0)
	m.use_preset(m.args.get("preset", "medium"))
	m.hud.hide()
	p.hands.select(7)
	RenderingServer.render_loop_enabled = false  # only draw the frames that are photographed
	p.view_item.hide()
	var start: Vector3 = p.global_position
	var up: Vector3 = w.up_at(start)
	var side: Vector3 = up.cross(Vector3.RIGHT).normalized()
	var sea: Vector3 = side
	var land: Vector3 = side
	var low: float = INF
	var high: float = -INF
	var hill: Vector3 = start
	for i: int in 24:
		var way: Vector3 = side.rotated(up, i * TAU / 24.0)
		var sum: float = 0.0
		for far: int in [40, 80, 140, 220]:
			var at: Vector3 = start + way * far
			var h: float = w.natural_height(at)
			sum += h
			if h > w.natural_height(hill):
				hill = at
		if sum < low:
			low = sum
			sea = way
		if sum > high:
			high = sum
			land = way
	var shore: Vector3 = start
	while w.natural_height(shore) > 0.3 and shore.distance_to(start) < 200.0:
		shore += sea * 1.0
	var top: Vector3 = w.surface_near(hill)
	var pit: Vector3 = w.surface_near(start + land * 45.0)
	var views: Array = [
		["1_sea", start, start + sea * 30.0 + up * 1.0],
		["2_land", start, start + land * 30.0 + up * 2.5],
		["3_shore", w.surface_near(shore - sea * 5.0) + up, shore + sea * 3.0 - up * 1.0],
		["4_hill", top + up, start + up * 2.0],
		["5_sky", start, start + _sky_way(m.SHOW_IN_SKY) * 30.0],
		["6_ground", start, start + land * 4.0 - up * 1.0],
	]
	if not m.args.has("only") or str(m.args.only).contains("models"):
		await _models_photo(start + up * 60.0, up)
	if not m.args.has("only") or str(m.args.only).contains("cast"):
		await _cast_photo(start, land)
	if m.args.has("models"):
		await _choice_photos(start, land, str(m.args.models))
	if m.args.has("film") and m.args.has("raptors"):
		await PackFilm.new().run(m, m.args.shot)
	elif m.args.has("film"):
		var open: Vector3 = _open_place(start, land)
		await _go(open - land * 7.0 + w.up_at(open) * 1.5)
		await CreatureFilm.new().run(m, open, land, m.args.shot)
	if m.args.has("only"):
		views = views.filter(func(v: Array) -> bool: return str(m.args.only).contains(v[0]))
	for v: Array in views:
		p.flying = true
		await _go(v[1] + w.up_at(v[1]) * 0.6)
		p.flying = false
		await get_tree().create_timer(6.0).timeout
		_look_at(v[2])
		await get_tree().process_frame
		await get_tree().process_frame
		p.marker.hide()
		await _look_photo(m.args.shot + "/look_%s.png" % v[0])
		print("photo %s, %d patches of grass" % [v[0], m.grass_views.shown.values().filter(func(g: Variant) -> bool: return g != null).size()])
	if m.args.has("only"):
		print("LOOK done")
		get_tree().quit()
		return
	# A cut through the ground
	for d: int in 4:
		for a: int in 6:
			m.session._apply(m.session.ops.size() + 1, DigRules.make_op(DigRules.DIG, pit - up * d * 2.2 + side.rotated(up, a * TAU / 6.0) * 2.5, 3.0))
	await _go(pit - up * 5.0)
	await get_tree().create_timer(5.0).timeout
	_look_at(p.head() + side * 5.0 + up * 1.5)
	await get_tree().process_frame
	await _look_photo(m.args.shot + "/look_7_pit.png")
	# Third person on the beach
	await _go(start + up * 0.6)
	p.third_person = true
	_look_at(start + sea.rotated(up, 0.6) * 20.0)
	await get_tree().create_timer(4.0).timeout
	await _look_photo(m.args.shot + "/look_8_person.png")
	p.third_person = false
	p.flying = true
	var deep: Vector3 = shore
	for i: int in 2000:
		var at: Vector3 = start + side.rotated(up, i * 2.4) * (20.0 + i * 0.6)
		if w.natural_height(at) < -8.0:
			deep = at
			sea = (at - start).normalized()
			break
	await _go(deep - w.up_at(deep) * (w.altitude(deep) + 3.5))
	await get_tree().create_timer(4.0).timeout
	_look_at(p.head() - sea * 10.0 - up * 2.0)
	await get_tree().process_frame
	await _look_photo(m.args.shot + "/look_9_underwater.png")
	print("LOOK done")
	get_tree().quit()


func _open_place(start: Vector3, away: Vector3) -> Vector3:
	var w: PlanetWorld = m.session.world
	# An open, fairly flat place with nothing in front of the camera
	var at: Vector3 = start
	var best: float = INF
	for i: int in 400:
		var spot: Vector3 = w.surface_near(start + away.rotated(w.up_at(start), i * 2.4) * (4.0 + i * 0.12))
		var rough: float = 0.0
		for k: int in 6:
			rough += absf(w.natural_height(spot + away.rotated(w.up_at(spot), k * TAU / 6.0) * 3.5) - w.natural_height(spot))
		if w.natural_height(spot) > 4.0 and not m.session.nature.blocked(spot, 5.0) and rough < best:
			best = rough
			at = spot
	return at


## Model files that James can choose from, one after the other at the same place. models=FILE.glb,FILE.glb
func _choice_photos(start: Vector3, away: Vector3, files: String) -> void:
	var w: PlanetWorld = m.session.world
	var at: Vector3 = _open_place(start, away)
	await _go(at - away * 7.0 + w.up_at(at) * 1.5)
	await get_tree().create_timer(8.0).timeout
	var up: Vector3 = w.up_at(at)
	var side: Vector3 = away.cross(up).normalized()
	var camera: Camera3D = Camera3D.new()
	camera.fov = 40.0
	m.add_child(camera)
	camera.make_current()
	var foot: Vector3 = w.ground_under(w.surface_near(at), 2.0, 2.0)
	# --long=7 --head=3.0,1.3: an animal 7 m long, head 3 m in front of its middle and 1.3 m high. A man stands beside it, for the size.
	var long: float = float(m.args.get("long", 3.4))
	var big: float = long / 3.4
	var face: PackedStringArray = str(m.args.get("head", "1.35,1.58")).split(",")
	var man: Node3D = null
	if m.args.has("long"):
		man = Node3D.new()
		m.add_child(man)
		var rig: BodyRig = BodyRig.new()
		rig.setup(1, false)
		rig.hold("spear", m.session.life.items)
		man.add_child(rig)
		rig.world = w
		man.global_transform = Transform3D(Basis.looking_at(-away, up), w.ground_under(w.surface_near(foot + (-side).rotated(up, 0.45) * long * 0.62), 2.0, 2.0) + up * 0.9)
		for i: int in 60:
			rig.animate(0.02, 0.0, 0, 0.0)
	for file: String in files.split(","):
		var doc: GLTFDocument = GLTFDocument.new()
		var state: GLTFState = GLTFState.new()
		if doc.append_from_file(file, state) != OK:
			print("cannot open ", file)
			continue
		var model: Node3D = doc.generate_scene(state)
		for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for i: int in part.mesh.get_surface_count():
				if part.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
					part.mesh.surface_get_material(i).vertex_color_use_as_albedo = true
		m.add_child(model)
		# It looks to the left and a little towards the camera.
		model.global_transform = Transform3D(Basis.looking_at((-side).rotated(up, 0.45), up), foot)
		var ahead: Vector3 = -model.global_basis.z
		var head: Vector3 = foot + ahead * float(face[0]) + up * float(face[1])
		for view: Array in [["body", foot - away * 4.2 * big + up * 1.65, foot + up * 0.95, 40.0], ["side", foot + ahead.cross(up) * -4.6 * big + up * 1.3, foot + up * 0.8, 40.0], ["head", head - away * 1.75 + ahead * 0.55 + up * 0.12, head - ahead * 0.05 + up * 0.03, 27.0]]:
			camera.fov = view[3]
			camera.look_at_from_position(view[1], view[2], up)
			await _look_photo(m.args.shot + "/%s_%s.png" % [file.get_file().get_basename(), view[0]])
		model.queue_free()
	if man != null:
		man.queue_free()
	m.player.camera.make_current()
	camera.queue_free()


## The man, the woman and a raptor together in the landscape.
func _cast_photo(start: Vector3, away: Vector3) -> void:
	var w: PlanetWorld = m.session.world
	var at: Vector3 = _open_place(start, away)
	await _go(at - away * 7.0 + w.up_at(at) * 1.5)
	await get_tree().create_timer(8.0).timeout
	var up: Vector3 = w.up_at(at)
	var side: Vector3 = away.cross(up).normalized()
	var made: Array[Node3D] = []
	for who: Array in [["man", -1.1, 0.0, 0.25], ["woman", 0.15, 0.2, -0.05], ["raptor", 2.5, 1.2, 0.75]]:
		var foot: Vector3 = w.ground_under(w.surface_near(at + side * who[1] + away * who[2]), 2.0, 2.0)
		var holder: Node3D = Node3D.new()
		m.add_child(holder)
		made.append(holder)
		var rig: BoneRig = RaptorRig.new() if who[0] == "raptor" else BodyRig.new()
		if rig is RaptorRig:
			rig.setup(0)
		else:
			rig.setup(1, who[0] == "woman")
			rig.hold("spear" if who[0] == "man" else "scanner", m.session.life.items)
		holder.add_child(rig)
		rig.world = w
		holder.global_transform = Transform3D(Basis.looking_at((-away).rotated(up, who[3]), up), foot + (Vector3.ZERO if rig is RaptorRig else up * 0.9))
		for i: int in 60:
			if rig is RaptorRig:
				rig.animate(0.02, 0.0, Creatures.IDLE)
			else:
				rig.animate(0.02, 0.0, 0, 0.0)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 45.0
	m.add_child(camera)
	camera.make_current()
	for view: Array in [["cast", side * 0.6 - away * 5.6 + up * 1.5, side * 0.6 + up * 0.95], ["cast_people", side * -0.45 - away * 2.9 + up * 1.60, side * -0.45 + up * 1.22], ["cast_raptor", side * 4.6 - away * 2.2 + up * 1.5, side * 2.5 + away * 1.2 + up * 1.0]]:
		var ground: Vector3 = w.ground_under(w.surface_near(at), 2.0, 2.0)
		camera.look_at_from_position(ground + view[1], ground + view[2], up)
		await _look_photo(m.args.shot + "/%s.png" % view[0])
	m.player.camera.make_current()
	camera.queue_free()
	for holder: Node3D in made:
		var rig: BoneRig = holder.get_child(0)
		var gaps: Array = []
		for foot: String in (["foot_l", "foot_r"] if rig is BodyRig else ["toes0", "toes1"]):
			var sole: Vector3 = rig.skeleton.global_transform * rig.spot(foot, Vector3(0, -rig.rest(foot).y, -0.04))
			gaps.append(snappedf((sole - w.ground_under(sole, 0.6, 0.6)).dot(up), 0.001))
		print("feet above the ground: ", gaps)
		holder.queue_free()


## Every tree, rock and plant in a row, the full models in front and the simple ones behind.
func _models_photo(at: Vector3, up: Vector3) -> void:
	var stage: Node3D = Node3D.new()
	m.add_child(stage)
	stage.global_transform = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), at)
	var x: float = 0.0
	for kind: String in ["conifer", "fern", "boulder", "metal_rock", "copper_marker", "silica_marker", "iron_marker", "gold_marker", "bush", "small_fern", "broadleaf", "flower", "pebble"]:
		for near: bool in [true, false]:
			var model: MeshInstance3D = MeshInstance3D.new()
			model.mesh = NatureModels.mesh(kind, 0, near)
			model.material_override = NatureModels.material(kind)
			stage.add_child(model)
			model.position = Vector3(x, 0, 0 if near else (-9 if x < 11.0 else -400))
			if near:
				print("model %s: %d triangles, %.1f m tall" % [kind, model.mesh.surface_get_array_len(0) / 3, model.mesh.get_aabb().end.y])
		x += 5.5 if x < 11.0 else (4.2 if x < 15.0 else (3.0 if x < 16.0 else 1.6))
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(120, 60)
	floor_mesh.mesh = plane
	stage.add_child(floor_mesh)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 55.0
	m.add_child(camera)
	camera.make_current()
	for view: Array in [["trees", Vector3(4, 4.5, 14), Vector3(4, 5.0, 0)], ["rocks", Vector3(16.8, 2.6, 8.8), Vector3(16.8, 0.7, 0)], ["small", Vector3(27.8, 1.6, 4.4), Vector3(27.8, 0.3, 0)]]:
		camera.look_at_from_position(stage.global_transform * view[1], stage.global_transform * view[2], up)
		await _look_photo(m.args.shot + "/models_%s.png" % view[0])
	m.player.camera.make_current()
	camera.queue_free()
	stage.queue_free()


func _look_photo(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i: int in 4:
		await get_tree().process_frame
	await photo(path)
	RenderingServer.render_loop_enabled = false


## A direction given relative to the sky, as it is above the player right now.
func _sky_way(way: Vector3) -> Vector3:
	return (m._sky_basis * way).normalized()
