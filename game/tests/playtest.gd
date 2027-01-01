extends Driver
## Plays the beach slice from start to finish and prints PASS or FAIL for every step.
## godot --headless --path game -- --playtest
## The first process only runs the others one after another, so "saves and reloads" really is a fresh start.

const FOLDER := "user://playtest"
const PARTS: Array[String] = ["play", "reload", "walk"]

var part := ""
var bad := 0

func prepare() -> bool:
	for p in PARTS:
		if OS.get_cmdline_user_args().has("--part=" + p):
			part = p
	if part == "":
		_run_all.call_deferred()
		return false
	game.save_dir = FOLDER
	game.new_seed = 7
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	get_tree().create_timer(600.0, true, false, true).timeout.connect(func() -> void:
		check("finished in time", false)
		get_tree().quit(1))
	call(part)
	return true

func _run_all() -> void:
	var fails := 0
	var passes := 0
	for p in PARTS:
		if p != "reload": # a clean folder, never the real save
			var dir := DirAccess.open(FOLDER)
			if dir:
				for f in dir.get_files():
					dir.remove(f)
		var args := PackedStringArray(["--path", ProjectSettings.globalize_path("res://")])
		if DisplayServer.get_name() == "headless":
			args.append("--headless")
		args.append_array(["--", "--playtest", "--part=" + p])
		var out := []
		var code := OS.execute(OS.get_executable_path(), args, out, true)
		var finished := false
		print("--- ", p)
		for line: String in "".join(out).split("\n"):
			line = line.strip_edges()
			if line.begins_with("PASS"):
				passes += 1
			elif line.begins_with("FAIL") or line.contains("ERROR:"):
				fails += 1
			elif line == "PART DONE":
				finished = true
				continue
			elif line == "" or line.begins_with("Godot Engine") or line.begins_with("Vulkan") or line.begins_with("D3D12"):
				continue
			print(line)
		if code != 0 or not finished:
			fails += 1
			print("FAIL %s ended early (exit code %d)" % [p, code])
		if fails and p == "play":
			print("The rest may fail because of this.")
	print("PLAYTEST: %d passed, %d failed" % [passes, fails])
	get_tree().quit(1 if fails else 0)

func check(what: String, ok: bool, more: Variant = "") -> void:
	print("%s %s%s" % ["PASS" if ok else "FAIL", what, "  [" + str(more) + "]" if str(more) != "" else ""])
	if not ok:
		bad += 1

func leave() -> void:
	print("PART DONE")
	game.notification(NOTIFICATION_WM_CLOSE_REQUEST) # the same as closing the window

# ---------------------------------------------------------------- part 1: play

func play() -> void:
	await until(func() -> bool: return game.started, 90)
	var p := game.player
	await until(func() -> bool: return p.is_on_floor(), 3)
	check("loads, and you stand on the beach", game.started and p.is_on_floor() and absf(p.position.y - game.island.height(p.position.x, p.position.z)) < 0.3 and p.position.distance_to(game.spawn_at) < 2.0, p.position)
	await _ui("playing")
	await _moving()
	await _digging()
	await _gathering()
	await _crafting()
	await _hunting()
	await _camp()
	await _dying()
	await _sleeping()
	await _menus()
	await _leave_marks()
	leave()

func _moving() -> void:
	var p := game.player
	var a := p.position
	await hold_for("ahead", 1.5)
	var walked := a.distance_to(p.position)
	check("walks with W", walked > 4.5 and walked < 8.0 and p.position.z < a.z, "%.1f m" % walked)
	a = p.position
	press("run")
	await hold_for("ahead", 1.5)
	press("run", false)
	var ran := a.distance_to(p.position)
	check("runs with Shift, and it costs stamina", ran > walked * 1.3 and p.vitals.stamina < 95.0, "%.1f m" % ran)
	press("jump")
	var high := p.position.y
	var top := high
	for i in 30:
		await get_tree().physics_frame
		top = maxf(top, p.position.y)
	press("jump", false)
	check("jumps with Space", top - high > 0.7, "%.2f m" % (top - high))
	press("crouch")
	await frames(10)
	check("crouches with Ctrl", p.crouching)
	press("crouch", false)
	await frames(10)
	check("stands up again", not p.crouching)
	await tap("camera")
	check("V switches to third person", p.third and p.body.visible)
	await tap("camera")
	p.yaw = PI # towards the sea
	press("ahead")
	var wet: bool = await until(func() -> bool: return p.swimming, 20)
	await frames(60)
	press("ahead", false)
	await until(func() -> bool: return p.eye().y > 0.2, 5)
	check("swims, and floats with the head above water", wet and p.swimming and p.eye().y > -0.1, "feet %.2f" % p.position.y)
	var deep := p.position.y
	await hold_for("crouch", 0.8)
	check("dives with Ctrl", p.position.y < deep - 0.5, "%.2f" % p.position.y)
	p.vitals.water = 50.0
	await tap("touch")
	check("drinks with E", p.vitals.water > 70.0)
	p.yaw = 0.0
	press("ahead")
	var out: bool = await until(func() -> bool: return p.is_on_floor() and p.position.y > 1.2, 30)
	press("ahead", false)
	check("walks back out of the sea", out, p.position)

func _digging() -> void:
	var p := game.player
	await travel(game.spawn_at)
	var spot := game.island.on(p.position.x + 0.4, p.position.z - 1.7)
	var before := ground_y(spot)
	p.bag = Bag.new()
	for x: float in [-0.7, 0.7, 0.0]:
		await look_at_point(spot + Vector3.RIGHT * x)
		await hold_for("use", 1.6)
	await frames(20)
	var after := ground_y(spot)
	check("digs a hole by hand, and the ground is really gone", before - after > 0.8 and game.spade.get_voxel_f(Vector3i((spot + Vector3.DOWN * 0.5).round())) > 0.0, "%.2f m deep" % (before - after))
	check("digging sand gives sand", p.bag.count("sand") >= 3, p.bag.items)
	check("bare hands cannot dig stone", not game.dig(spot + Vector3.DOWN * 6.0, 0.75, false, p.bag) and p.bag.count("stone") == 0)
	var sand := p.bag.count("sand")
	await look_at_point(Vector3(spot.x, after + 0.1, spot.z))
	await hold_for("fill", 0.6)
	await frames(20)
	var filled := ground_y(spot)
	check("right click puts the ground back", filled - after > 0.5 and p.bag.count("sand") <= sand - 3, "up %.2f m, %d sand left" % [filled - after, p.bag.count("sand")])

func _take(kind: String, item: String, want: int, action: String) -> void:
	var p := game.player
	for n in 14:
		if p.bag.count(item) >= want:
			return
		var i := nearest(kind)
		var at: Vector3 = game.flora.spots[i]
		await stand_by(at, 1.9 if kind != "boulder" else 2.6)
		await look_at_point(at + Vector3.UP * (1.2 if kind == "tree" or kind == "palm" else 0.3))
		for tries in 12:
			if game.flora.gone.has(i) or p.bag.count(item) >= want:
				break
			await tap(action)
			await frames(28 if action == "use" else 1)

func _gathering() -> void:
	var p := game.player
	await _take("bush", "fiber", 19, "touch")
	check("E picks fiber and berries from bushes", p.bag.count("fiber") >= 19 and p.bag.count("berry") > 0, p.bag.items)
	await _take("pebble", "stone", 9, "touch")
	check("E picks up loose stones", p.bag.count("stone") == 9, p.bag.count("stone"))
	await _take("tree", "wood", 14, "use")
	check("hitting trees by hand gives wood", p.bag.count("wood") >= 14, p.bag.count("wood"))
	var had := p.bag.count("stone")
	var i := nearest("boulder")
	await stand_by(game.flora.spots[i], 2.6)
	await look_at_point(game.flora.spots[i] + Vector3.UP * 0.4)
	check("the boulder is in reach", p.prompt().begins_with("Boulder"), p.prompt())
	await tap("use")
	check("boulders need a pick", p.bag.count("stone") == had and game.flora.hits[i] == 8)
	check("the first goal is done", game.done.has("gather"))

func _crafting() -> void:
	var p := game.player
	await tap("bag")
	await frames(5)
	check("Tab opens the bag", game.hud.menu == "bag")
	await _ui("bag")
	var all := p.bag.items.duplicate()
	for id: String in ["pick", "spear", "campfire", "bed"]:
		await click(game.hud.craft_buttons[id])
		check("clicking Make gives a %s" % Db.items[id].name, p.bag.count(id) == 1)
		for part: String in Db.recipes[id]:
			all[part] -= int(Db.recipes[id][part])
	check("crafting used exactly what it says", p.bag.count("wood") == all.wood and p.bag.count("stone") == all.stone and p.bag.count("fiber") == all.fiber, p.bag.items)
	await click(game.hud.craft_buttons["bed"])
	check("no second bed without the parts", p.bag.count("bed") == 1)
	await tap("bag")
	check("Tab closes the bag", game.hud.menu == "")
	await tap("slot2")
	check("2 holds the pick", p.held == "pick")
	var i := nearest("boulder")
	await stand_by(game.flora.spots[i], 2.6)
	await look_at_point(game.flora.spots[i] + Vector3.UP * 0.4)
	var had := p.bag.count("stone")
	await frames(20)
	await tap("use")
	check("the pick breaks boulders", p.bag.count("stone") == had + 3, "%s %s %s" % [p.bag.items, game.flora.spots[i], p.position])
	var hill := Vector3.ZERO
	var flat := 9.0
	for x in range(-200, 201, 8): # the flattest ground high enough to dig a dry shaft
		for z in range(-200, 201, 8):
			var q := game.island.on(x, z)
			if q.y > 12.0 and q.y < 40.0 and game.island.steep(q.x, q.z) < flat:
				flat = game.island.steep(q.x, q.z)
				hill = q
	await travel(hill)
	var top := p.position.y
	p.pitch = -1.5
	press("use")
	await until(func() -> bool: return p.position.y < top - 5.0, 30)
	press("use", false)
	check("the pick digs down through dirt into stone", p.position.y < top - 4.5 and p.bag.count("dirt") > 0 and p.bag.count("stone") > had + 3, "%.1f m down, %s" % [top - p.position.y, p.bag.items])

func _hunting() -> void:
	var p := game.player
	await tap("slot3")
	check("3 holds the spear", p.held == "spear")
	var d: Dino = null
	for x in dinos():
		if x.info.hunts:
			d = x
			break
	await stand_by(d.position, 14.0)
	p.vitals.health = 100.0
	var came: bool = await until(func() -> bool: return d.state == Dino.HUNT, 10)
	check("a %s sees you and hunts you" % d.info.name, came)
	var blows := 0
	for i in 1200:
		if d.state == Dino.DEAD or p.vitals.dead():
			break
		var aim := d.position + Vector3.UP * 0.8 - p.eye()
		p.yaw = atan2(-aim.x, -aim.z)
		p.pitch = atan2(aim.y, Vector2(aim.x, aim.z).length())
		if i % 6 == 0:
			var was := d.health
			if aim.length() < 4.0:
				await tap("use")
				if d.health < was:
					blows += 1
		await get_tree().physics_frame
	check("the spear kills it", d.state == Dino.DEAD and blows == 3, "%d blows, you have %d health left" % [blows, p.vitals.health])
	await frames(40)
	var meat := p.bag.count("raw_meat")
	await stand_by(d.position, 1.6)
	for i in 7:
		if not is_instance_valid(d) or d.meat <= 0:
			break
		await look_at_point(d.position + Vector3.UP * 0.35)
		await tap("touch")
	check("E cuts meat and hide from it", p.bag.count("raw_meat") == meat + 3 and p.bag.count("hide") == 2, p.bag.items)
	await frames(150)
	check("the body goes away, and another will come later", not is_instance_valid(d) and game.away.size() == 1)
	var g: Dino = null
	for x in dinos():
		if not x.info.hunts:
			g = x
	g.hurt(5)
	await frames(3)
	check("a %s runs away when hurt" % g.info.name, g.state == Dino.FLEE)

func _camp() -> void:
	var p := game.player
	await travel(_flat_near(game.spawn_at + Vector3(0, 0, -18)))
	await tap("slot4")
	p.yaw = 0.4
	p.pitch = -0.55
	await frames(3)
	check("a see-through campfire shows where it goes", p.ghost.visible)
	var yaw := p.ghost.global_rotation.y
	await tap("turn")
	check("Q turns it", absf(angle_difference(p.ghost.global_rotation.y, yaw + TAU / 8.0)) < 0.01)
	await tap("use")
	var fire: Placed = game.placed.back() if game.placed else null
	check("left click places it, turned", fire != null and fire.kind == "campfire" and absf(angle_difference(fire.rotation.y, yaw + TAU / 8.0)) < 0.01 and p.bag.count("campfire") == 0)
	check("it stands on the ground", absf(fire.position.y - ground_y(fire.position)) < 0.06)
	var raw := p.bag.count("raw_meat")
	await look_at_point(fire.position + Vector3.UP * 0.3)
	await tap("touch")
	check("E cooks the meat", raw == 3 and p.bag.count("raw_meat") == 0 and p.bag.count("cooked_meat") == raw)
	p.vitals.food = 40.0
	await tap("eat")
	check("F eats cooked meat first", p.bag.count("cooked_meat") == raw - 1 and p.vitals.food > 77.0, "food %d" % p.vitals.food)
	game.clock = 2.0
	p.vitals.health = 80.0
	await frames(60)
	check("the fire keeps you warm at night", not p.vitals.cold and p.vitals.health >= 80.0)
	await travel(_flat_near(p.position + Vector3(0, 0, -14)))
	p.vitals.health = 80.0
	await frames(60)
	check("away from it the cold hurts", p.vitals.cold and p.vitals.health < 80.0)
	game.clock = 12.0

func _flat_near(c: Vector3) -> Vector3:
	var best := game.island.on(c.x, c.z)
	var cost := 1e9
	for x in range(-10, 11, 2):
		for z in range(-10, 11, 2):
			var q := game.island.on(c.x + x, c.z + z)
			var k := game.island.steep(q.x, q.z) * 10.0 + (100.0 if q.y < 1.0 else 0.0)
			for s in game.flora.spots:
				if s.distance_to(q) < 4.0:
					k += 10.0
			if k < cost:
				cost = k
				best = q
	return best

func _dying() -> void:
	var p := game.player
	var all := p.bag.items.duplicate()
	var fell := p.position
	p.hurt(500.0, "A test got you.")
	await frames(10)
	check("at zero health you die and see why", p.vitals.dead() and game.hud.menu == "dead" and game.hud._death_text.text == "A test got you.")
	await _ui("death")
	var pack: Placed = game.placed.back()
	var packs := game.placed.size()
	check("everything you had is in one pack", p.bag.items.is_empty() and pack.kind == "pack" and pack.bag.items == all, all)
	await click(game.hud.wake_button)
	await until(func() -> bool: return game.started, 30)
	await frames(30)
	check("you wake up on the beach, healthy, with empty hands", not p.vitals.dead() and p.vitals.health == 100.0 and p.position.distance_to(game.spawn_at) < 3.0 and p.bag.items.is_empty())
	check("the screen points to the pack", game.hud._pack_box.visible and game.hud._pack_text.text.contains(str(roundi(pack.position.distance_to(p.position)))), game.hud._pack_text.text)
	await _ui("pack marker")
	await stand_by(fell, 1.8)
	await look_at_point(pack.position + Vector3.UP * 0.2)
	await tap("touch")
	check("E gives it all back, nothing lost or doubled", p.bag.items == all and game.placed.size() == packs - 1, p.bag.items)

func _sleeping() -> void:
	var p := game.player
	await tap("slot5")
	await travel(_flat_near(p.position))
	p.pitch = -0.5
	for i in 16: # find a side with room
		p.yaw = TAU * i / 16.0
		await frames(3)
		if p._why_not(p.aim(1, 1.5)) == "":
			break
	await tap("use")
	var b: Placed = game.placed.back()
	check("the bed is placed", b.kind == "bed")
	await stand_by(b.position, 2.0)
	await look_at_point(b.position + Vector3.UP * 0.2)
	game.clock = 22.0
	var today := game.day
	await tap("touch")
	check("E sleeps through the night", absf(game.clock - Climate.MORNING) < 0.1 and game.day == today + 1, "day %d, %.1f h" % [game.day, game.clock])
	p.hurt(500.0, "A test got you.")
	await frames(5)
	await click(game.hud.wake_button)
	await until(func() -> bool: return game.started, 30)
	check("after that you wake up at the bed", p.position.distance_to(b.position) < 2.5, p.position.distance_to(b.position))
	var pack: Placed = game.placed.back()
	var packs := game.placed.size()
	await stand_by(pack.position, 1.5)
	await look_at_point(pack.position + Vector3.UP * 0.2)
	await tap("touch")
	check("and the pack comes back again", p.bag.count("pick") == 1 and p.bag.count("spear") == 1 and game.placed.size() == packs - 1)
	check("all six first steps are done", game.done.size() == Db.goals.size(), game.done.keys())

func _menus() -> void:
	await tap("pause")
	check("Esc pauses", game.hud.menu == "pause" and get_tree().paused)
	await _ui("pause")
	var t := game.clock
	await frames(30)
	check("time stands still while paused", game.clock == t)
	for i in 3:
		await click(game.hud.level_buttons[i])
		check("graphics %s can be chosen" % Game.GRAPHICS[i], game.graphics == i)
	await click(game.hud.resume_button)
	check("Resume goes on", game.hud.menu == "" and not get_tree().paused)

## Nothing may be cut off, leave the window or cover other text, at any window shape.
func _ui(name_: String) -> void:
	var w := get_window()
	var was := w.size
	var wrong := []
	for s: Vector2i in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(1920, 1080), Vector2i(1720, 720)]:
		w.size = s
		await frames(6)
		var view := game.hud.root.get_global_rect()
		var list: Array[Label] = []
		for n in game.hud.root.find_children("*", "Label", true, false):
			if n.is_visible_in_tree() and n.text != "":
				list.append(n)
		for i in list.size():
			var r := list[i].get_global_rect()
			if not view.encloses(r.grow(-1)):
				wrong.append("%s leaves the window at %s" % [list[i].text, s])
			if list[i].get_visible_line_count() < list[i].get_line_count():
				wrong.append("%s is cut off at %s" % [list[i].text, s])
			var up := list[i].get_parent()
			while up is Control:
				if (up is Button or up is PanelContainer) and not up.get_global_rect().encloses(r.grow(-1)):
					wrong.append("%s sticks out of its box at %s" % [list[i].text, s])
				up = up.get_parent()
			for k in range(i + 1, list.size()):
				if r.grow(-1).intersects(list[k].get_global_rect().grow(-1)):
					wrong.append("%s covers %s at %s" % [list[i].text, list[k].text, s])
	w.size = was
	await frames(4)
	check("all text fits on the %s screen" % name_, wrong.is_empty(), wrong if wrong else "")

func _leave_marks() -> void:
	var p := game.player
	await travel(game.spawn_at + Vector3(7, 0.5, -3))
	await tap("slot2")
	var hole := game.island.on(p.position.x + 0.3, p.position.z - 2.3)
	await look_at_point(hole)
	await hold_for("use", 1.8)
	await frames(30)
	var fire: Placed = null
	for t in game.placed:
		if t.kind == "campfire":
			fire = t
	var gone := game.flora.gone.keys()
	gone.sort()
	var d := {"hole": [hole.x, hole.y, hole.z], "floor": ground_y(hole), "bag": p.bag.items, "at": [p.position.x, p.position.y, p.position.z],
		"fire": [fire.position.x, fire.position.y, fire.position.z, fire.rotation.y], "placed": game.placed.size(), "gone": gone, "day": game.day, "food": p.vitals.food, "goals": game.done.size()}
	check("leaves a second hole to find later", hole.y - d.floor > 0.8, "%.2f m deep" % (hole.y - d.floor))
	var f := FileAccess.open(FOLDER + "/expected.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "", true, true))
	f.close()

# ---------------------------------------------------------------- part 2: reload

func reload() -> void:
	await until(func() -> bool: return game.started, 90)
	var p := game.player
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "/expected.json"))
	await frames(60)
	check("a new process loads the save, and you are where you were", game.started and p.position.distance_to(Vector3(d.at[0], d.at[1], d.at[2])) < 0.5, p.position)
	var hole := Vector3(d.hole[0], d.hole[1], d.hole[2])
	check("the hole is unchanged", absf(ground_y(hole) - d.floor) < 0.05, "%.3f m, was %.3f m" % [hole.y - ground_y(hole), hole.y - d.floor])
	var same: bool = p.bag.items.size() == d.bag.size()
	for k: String in d.bag:
		same = same and p.bag.count(k) == int(d.bag[k])
	check("the bag is unchanged", same, p.bag.items)
	var fire: Placed = null
	for t in game.placed:
		if t.kind == "campfire":
			fire = t
	check("the campfire is unchanged", fire != null and fire.position.distance_to(Vector3(d.fire[0], d.fire[1], d.fire[2])) < 0.01 and absf(angle_difference(fire.rotation.y, d.fire[3])) < 0.01 and game.placed.size() == int(d.placed))
	var gone := game.flora.gone.keys()
	gone.sort()
	var was := []
	for x in d.gone:
		was.append(int(x))
	check("gathered plants and stones are still gone", gone == was, gone.size())
	check("day, food and goals are unchanged", game.day == int(d.day) and absf(p.vitals.food - d.food) < 1.0 and game.done.size() == int(d.goals))
	check("no grass grows in the hole", game.grass.dug.has(Vector2i(floori(hole.x), floori(hole.z))))
	var size := FileAccess.open(FOLDER + "/land.sqlite", FileAccess.READ).get_length()
	check("only changed land is stored", size < 6000000, "%d KB" % (size / 1024.0))
	leave()

# ---------------------------------------------------------------- part 3: a long walk

func walk() -> void:
	await until(func() -> bool: return game.started, 90)
	var p := game.player
	Engine.time_scale = 3.0
	Engine.physics_ticks_per_second = 180 # three times the speed, same careful steps
	Engine.max_physics_steps_per_frame = 24
	var lowest := 1e9
	var under := 0
	var lost := 0
	var unready := 0
	var total := 0.0
	var last := p.position
	var stuck := 0
	var stops: Array[Vector3] = []
	for i in 12: # round the island through jungle and hills, then over the mountain
		var a := PI * 0.5 + TAU * i / 12.0
		var r := 250.0 if i % 2 else 150.0
		while game.island.height(cos(a) * r, sin(a) * r) < 2.0:
			r -= 10.0
		stops.append(game.island.on(cos(a) * r, sin(a) * r))
	stops.append(game.island.on(0, 0))
	press("ahead")
	press("run")
	var turn := 0.0
	var reached := 0
	for s in stops:
		for i in 60 * 75:
			var d := s - p.position
			if Vector2(d.x, d.z).length() < 6.0:
				reached += 1
				break
			p.vitals.health = 100.0
			p.vitals.stamina = 100.0
			p.vitals.food = 100.0
			p.vitals.water = 100.0
			p.yaw = atan2(-d.x, -d.z) + turn
			await get_tree().physics_frame
			var over := p.position.y - game.island.height(p.position.x, p.position.z)
			lowest = minf(lowest, over)
			if over < -1.0:
				under += 1
			if not game.ready_at(p.position):
				unready += 1
			if i % 60 == 59:
				var step := last.distance_to(p.position)
				total += step
				last = p.position
				if step < 1.5: # a tree in the way: hop and go round
					stuck += 1
					turn = 1.1 if stuck % 2 else -1.1
					press("jump")
				else:
					turn = 0.0
					press("jump", false)
				for x in dinos():
					if x.position.y < game.island.height(x.position.x, x.position.z) - 1.5:
						lost += 1
	check("a long run across the island", total > 1800.0, "%d m, %d of %d places reached" % [total, reached, stops.size()])
	check("nobody falls through the ground", under == 0, "lowest %.2f m" % lowest)
	check("the ground is always loaded in time", unready == 0, "%d steps without ground" % unready)
	check("no dinosaur falls through the ground", lost == 0, lost)
	leave()
