extends SceneTree
## Builds a small house in the real game with only the mouse and Q, lives in it, saves, and (phase 2) checks it after a restart.
## Run through tools/build_test.sh. options: phase=1|2 [pack=ID] [shot=FOLDER]

const NOTE: String = "user://build_test.json"

var bad: int = 0
var main: Node
var p: Player
var s: Session
var args: Dictionary = {}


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


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


## Where a player stands relative to the first floor: x and z in cells, height in metres above the floor.
func _spot(x: float, z: float, high: float = 0.2) -> Vector3:
	return _base_at() * Vector3(x * BuildRules.CELL, high, z * BuildRules.CELL)


func _base_at() -> Transform3D:
	return s.building.bases.values()[0].at


func _stand(at: Vector3) -> void:
	p.place(at)
	await physics_frame
	await _until(func() -> bool: return p.settled, 20.0)
	await create_timer(0.5).timeout


func _look_at(point: Vector3) -> void:
	var up: Vector3 = p.up_now()
	var away: Vector3 = point - p.head()
	var flat: Vector3 = (away - up * away.dot(up)).normalized()
	p.global_basis = Basis.looking_at(flat, up)
	p.pitch = asin(clampf(away.normalized().dot(up), -1.0, 1.0))
	# The camera turns in the physics step, and without a window many frames can pass before one.
	for i: int in 2:
		await physics_frame
	await _frames(2)


func _click(button: int) -> void:
	p.auto = {"dir": Vector2.ZERO, "hold": button}
	await _frames(2)
	p.auto = {"dir": Vector2.ZERO}
	await _frames(2)


## Right click until this part is chosen.
func _choose(kind: String) -> void:
	var b: Builder = p.hands.builder
	for i: int in b.choices().size():
		if b.kind() == kind:
			return
		await _click(DigRules.FILL)
	ok(b.kind() == kind, "chose %s with right clicks" % kind)


## Looks at the place, presses Q until the preview shows it, and clicks. Returns how many times Q was pressed.
func _build(kind: String, want: Dictionary) -> int:
	await _choose(kind)
	var b: Builder = p.hands.builder
	var at: Transform3D = _base_at()
	await _look_at(at * BuildRules.middle(want))
	var presses: int = 0
	while presses < 6 and (not b.target.has("p") or BuildRules.key(b.target.p) != BuildRules.key(want)):
		b.next_snap()
		presses += 1
		await _frames(2)
	var before: int = s.building.piece_count()
	var said: String = str(b.target.get("said", "nothing"))
	if not b.target.has("p") or BuildRules.key(b.target.p) != BuildRules.key(want):
		var ahead: Vector3 = -p.camera.global_basis.z
		var wanted: Vector3 = ((at * BuildRules.middle(want)) - p.head()).normalized()
		print("     aim is off by %.1f degrees; preview shows %s; local head %s" % [rad_to_deg(ahead.angle_to(wanted)), BuildRules.key(b.target.p) if b.target.has("p") else "nothing", at.affine_inverse() * p.head()])
		ok(false, "the preview never showed %s" % BuildRules.key(want))
		return presses
	await _click(DigRules.DIG)
	var done: bool = await _until(func() -> bool: return s.building.piece_count() > before, 15.0)
	ok(done, "built %s at %s (Q pressed %d times, preview said %s)" % [kind, BuildRules.key(want), presses, said])
	return presses


func _initialize() -> void:
	for x: String in OS.get_cmdline_user_args():
		args[x.get_slice("=", 0)] = x.get_slice("=", 1)
	await process_frame
	WorldPack.use(str(args.get("pack", WorldPack.FIRST)))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.hud.menu.hide()
	s = main.session
	if args.get("phase", "1") == "1":
		await _phase_one()
	else:
		await _phase_two()
	print("BUILD TEST %s: %s" % [args.get("phase", "1"), "ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad])
	quit(0 if bad == 0 else 1)


func _phase_one() -> void:
	s.save_id = WorldSave.create("Building test", 7, WorldPack.current)
	var save: Dictionary = WorldSave.read(s.save_id)
	s.start_solo("round", int(save.seed), save)
	ok(await _until(func() -> bool: return main.player != null and main.player.settled, 90.0), "the game starts")
	p = main.player
	p.auto = {"dir": Vector2.ZERO}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # with a window the game catches the mouse, and then ignores the test's clicks
	s.creatures.enabled = false
	for id: int in s.creatures.beasts.keys():
		s.creatures._leave.rpc(id)
	var life: Life = s.life
	life.players[1].items = {"fiber": 19, "wood": 47}
	life._give_kit(1)
	life._send_items(1)
	await create_timer(0.3).timeout
	life.ask("craft", 0, "build_plan")
	ok(await _until(func() -> bool: return life.inventory.has("build_plan"), 15.0), "crafted a building plan from fiber")
	await _frames(3)
	ok(p.hands.bar.has("build_plan"), "the plan went onto the hotbar by itself")
	p.hands.select(p.hands.bar.find("build_plan"))
	await _frames(3)

	# The first floor: look at the ground a few metres ahead and click.
	var w: PlanetWorld = s.world
	# Pick the flattest dry ground around the player, as a player would.
	var up: Vector3 = p.up_now()
	var ground: Vector3 = Vector3.INF
	var flattest: float = 99.0
	var stand_at: Vector3 = Vector3.INF
	var home: Vector3 = p.global_position
	for r: float in [4.5, 10.0, 20.0, 30.0, 45.0]:
		for i: int in 16:
			var way: Vector3 = (-p.global_basis.z).rotated(up, i * TAU / 16.0)
			var spot: Vector3 = w.surface_near(home + way * r)
			var u: Vector3 = w.up_at(spot)
			way = (way - u * way.dot(u)).normalized()
			var right: Vector3 = way.cross(u).normalized()
			var low: float = 1e9
			var high: float = -1e9
			var dry: bool = true
			# The whole house with a margin: 2 x 2 cells of 3 m, walls on every edge.
			for a: int in 6:
				for c: int in 6:
					var q: Vector3 = w.surface_near(spot + right * (a * 1.5 - 2.5) + way * (c * 1.5 - 6.0))
					if a > 0 and a < 5 and c > 0 and c < 5:
						low = minf(low, w.altitude(q))
						high = maxf(high, w.altitude(q))
					for h: float in [1.0, 2.5, 4.0]:
						dry = dry and not s.nature.blocked(q + u * h, 1.5)
					dry = dry and not w.is_water(q + u * 0.3)
			if dry and high - low < flattest - 0.2:
				flattest = high - low
				ground = spot
				stand_at = w.surface_near(spot - way * 4.5) + u * 1.0
	print("     building on ground that rises %.1f m across the house" % flattest)
	ok(ground != Vector3.INF, "found dry ground to build on")
	await _stand(stand_at)
	await create_timer(1.0).timeout
	# The quick surface guess can float above the real ground, so find the ground itself.
	var real: Dictionary = p.hands.builder._ray(ground + up * 3.0, ground - up * 6.0)
	if not real.is_empty():
		ground = real.position
	await _look_at(ground)
	for i: int in 5:
		if p.hands.builder.target.has("p"):
			break
		await create_timer(0.5).timeout
		await _look_at(ground)
	var b: Builder = p.hands.builder
	if not b.target.has("p"):
		var ray: Dictionary = b._ray(p.head(), ground + (ground - p.head()).normalized())
		var down: Dictionary = b._ray(ground + up * 2.0, ground - up * 2.0)
		print("     straight down at the spot hits %s; ready %s; solid below %s; head solid %s" % [down.get("position", "nothing"), w.ready_at(ground), w.tool.get_voxel_f_interpolated(ground - up * 0.3), w.tool.get_voxel_f_interpolated(p.head())])
		print("     first floor: ground %.1f m from the head, %.1f m below the feet, ray hit %s, settled %s" % [p.head().distance_to(ground), (p.global_position - ground).dot(up), ray.get("position", "nothing"), p.settled])
	ok(b.kind() == "wood_floor" and str(b.target.get("said", "")) == "ok", "a wood floor fits on the ground: %s" % b.text)
	await _click(DigRules.DIG)
	ok(await _until(func() -> bool: return s.building.bases.size() == 1, 15.0), "the first floor starts a base")
	var at: Transform3D = _base_at()
	ok(at.basis.y.dot(w.up_at(at.origin)) > 0.999, "the base lies flat on the round planet")
	ok(s.building.bases.values()[0].pieces.values()[0].g, "the first floor touches the ground")

	# Three more floors, standing on the first one.
	await _stand(_spot(0.0, 0.0, 0.3))
	for c: Vector2i in [Vector2i(1, 0), Vector2i(0, -1), Vector2i(1, -1)]:
		await _build("wood_floor", {"kind": "wood_floor", "x": c.x, "y": 0, "z": c.y, "side": -1})
	await _choose("wood_wall")
	await _look_at(_spot(0.0, -1.5, 1.5))
	await _photo("1_wall_preview")
	# The walls, from the middle of the house. The doorway faces where the player came from.
	await _stand(_spot(0.5, -0.5, 0.3))
	ok(p.is_on_floor() and (p.global_position - at.origin).dot(at.basis.y) > -0.1, "standing on the wooden floor, %.2f m above it" % (p.global_position - at.origin).dot(at.basis.y))
	var qs: int = 0
	for e: Array in [[0, -1, 0], [1, -1, 0], [0, 0, 1], [0, -1, 1], [2, 0, 1], [2, -1, 1], [1, 1, 0]]:
		qs += await _build("wood_wall", {"kind": "wood_wall", "x": e[0], "y": 0, "z": e[1], "side": e[2]})
	qs += await _build("wood_doorway", {"kind": "wood_doorway", "x": 0, "y": 0, "z": 1, "side": 0})
	await _choose("thatch_roof")
	await _look_at(_spot(0.0, 0.0, BuildRules.HIGH))
	await _photo("2_roof_preview")
	for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(1, -1)]:
		qs += await _build("thatch_roof", {"kind": "thatch_roof", "x": c.x, "y": 1, "z": c.y, "side": -1})
	ok(s.building.piece_count() == 16, "the house has 16 parts")
	ok(life.inventory.get("wood", 0) == 0 and life.inventory.get("fiber", 0) == 0, "it cost exactly the wood and fiber in the part list: %s" % life.inventory)
	print("     Q was pressed %d times for 12 parts" % qs)

	# Things that must be refused.
	await _choose("wood_wall")
	var west: Dictionary = {"kind": "wood_wall", "x": 0, "y": 0, "z": 0, "side": 1}
	await _look_at(at * BuildRules.middle(west))
	var offered: Array = []
	for i: int in 6:
		if b.target.has("p"):
			offered.append(BuildRules.key(b.target.p))
		b.next_snap()
		await _frames(2)
	ok(not offered.has(BuildRules.key(west)), "a place with a wall already in it is never offered (offered %s)" % [offered])
	await _choose(Builder.TAKE_DOWN)
	await _look_at(at * Vector3(0, -0.1, 0))
	ok(b.target.has("piece") and b.target.said == "holds_up", "the floor under the walls cannot be taken down: %s" % b.text)
	var digs: int = s.ops.size()
	s._request_dig(DigRules.make_op(DigRules.DIG, _spot(0.5, -1.0, 1.5), 1.0))
	await _frames(5)
	ok(s.ops.size() == digs, "digging into the house is refused")

	# Take down one roof and put it back: everything it cost comes back.
	for i: int in 5:
		await _look_at(_spot(0.0, 0.0, BuildRules.HIGH + 0.1))
		if b.target.has("piece") and b.target.p.kind == "thatch_roof":
			break
		print("     looking up at the roof found %s, pitch %.2f; again" % [b.text, p.pitch])
		await create_timer(0.3).timeout
	ok(b.target.has("piece") and b.target.said == "ok", "a roof can be taken down: %s" % b.text)
	await _click(DigRules.DIG)
	ok(await _until(func() -> bool: return s.building.piece_count() == 15, 15.0) and life.inventory.get("fiber", 0) == 4, "taking it down gave back its cost %s" % life.inventory)
	await _build("thatch_roof", {"kind": "thatch_roof", "x": 0, "y": 1, "z": 0, "side": -1})

	# Live in it: walls stop you, the doorway lets you in, the roof keeps the sky away.
	await _look_at(_spot(0.5, -3.0, 1.6))
	p.auto = {"dir": Vector2(0, -1)}
	await create_timer(2.5).timeout
	p.auto = {"dir": Vector2.ZERO}
	var local: Vector3 = at.affine_inverse() * p.global_position
	ok(local.z > -1.5 * BuildRules.CELL and p.rescues == 0, "the back wall stops the player (%.1f m from it)" % (local.z + 1.5 * BuildRules.CELL))
	await _stand(_spot(0.0, 2.3, 1.0))
	await _look_at(_spot(0.0, -0.5, 1.6))
	# The floor can lie a little above the slope, so hop up onto it like a player would.
	p.auto = {"dir": Vector2(0, -1), "jump": true}
	await create_timer(2.0).timeout
	p.auto = {"dir": Vector2(0, -1)}
	await create_timer(1.0).timeout
	p.auto = {"dir": Vector2.ZERO}
	await create_timer(0.5).timeout
	local = at.affine_inverse() * p.global_position
	ok(local.z < 0.6 * BuildRules.CELL and local.z > -1.5 * BuildRules.CELL and local.y > 0.5 and local.y < 2.0, "walked in through the doorway (at %.1f, %.1f, %.1f)" % [local.x, local.y, local.z])
	ok(await _until(func() -> bool: return p.covered > 0.9, 4.0), "the roof covers the player")

	p.hands.select(7)   # an empty hand, so that no preview shows in the pictures
	await _stand(_spot(2.6, 3.0, 1.0))
	await _look_at(_spot(0.5, -0.5, 1.0))
	await _photo("3_house", true)
	await _stand(_spot(-1.6, -3.2, 1.0))
	await _look_at(_spot(0.5, -0.5, 1.5))
	await _photo("4_house_back", true)
	await _stand(_spot(0.0, -0.3, 1.0))
	p.hands.select(p.hands.bar.find("build_plan"))
	s.save_now()
	var note: Dictionary = {"id": s.save_id, "bases": s.building.to_save(), "items": life.inventory, "pos": local}
	var f: FileAccess = FileAccess.open(NOTE, FileAccess.WRITE)
	f.store_string(JSON.stringify(note, "", true, true))
	f.close()


func _phase_two() -> void:
	if not FileAccess.file_exists(NOTE):
		ok(false, "phase 1 left its notes")
		return
	var note: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NOTE))
	s.save_id = str(note.id)
	var save: Dictionary = WorldSave.read(s.save_id)
	s.start_solo("round", int(save.seed), save)
	ok(await _until(func() -> bool: return main.player != null and main.player.settled, 90.0), "the game starts again")
	p = main.player
	p.auto = {"dir": Vector2.ZERO}
	s.creatures.enabled = false
	await create_timer(2.0).timeout
	var same: Callable = func(v: Variant) -> String: return JSON.stringify(JSON.parse_string(JSON.stringify(v, "", true, true)), "", true, true)
	ok(same.call(s.building.to_save()) == same.call(note.bases), "the house is exactly the same after a restart")
	ok(s.building.piece_count() == 16, "all 16 parts are back")
	ok(main.get_node("BuildingViews").shown.size() == 1, "and drawn")
	var local: Vector3 = _base_at().affine_inverse() * p.global_position
	ok(local.z < 0.6 * BuildRules.CELL and local.z > -1.5 * BuildRules.CELL and local.y > 0.5 and local.y < 2.0 and p.rescues == 0, "back inside the house (%.1f, %.1f, %.1f)" % [local.x, local.y, local.z])
	await _look_at(_spot(0.0, 1.5, 1.4))
	await _photo("5_inside_after_restart")

	# How much building costs a computer: the same house redrawn, and frames with a full base.
	var views: BuildingViews = main.get_node("BuildingViews")
	var t0: int = Time.get_ticks_usec()
	for i: int in 20:
		views._redraw(1)
	var redraw_ms: float = (Time.get_ticks_usec() - t0) / 20000.0
	var quiet: float = await _frame_ms(3.0)
	_fill_base()
	t0 = Time.get_ticks_usec()
	views._redraw(1)
	var big_redraw: float = (Time.get_ticks_usec() - t0) / 1000.0
	var full: float = await _frame_ms(3.0)
	print("FRAME redraw of the house %.2f ms; a full base of %d parts: redraw %.1f ms; frames %.2f ms before, %.2f ms with it (no graphics card, processor only)" % [redraw_ms, s.building.piece_count(), big_redraw, quiet, full])
	ok(big_redraw < 250.0 and full < quiet + 4.0, "a full base stays light for the processor")
	var f: Dictionary = s.building.bases.values()[0]
	ok(f.pieces.size() <= BuildRules.MOST_PARTS, "the base stops at %d parts" % BuildRules.MOST_PARTS)
	WorldSave.delete(s.save_id)
	s.save_id = ""
	DirAccess.remove_absolute(NOTE)


## Fills the base up to its limit, straight into the list, to measure the worst case.
func _fill_base() -> void:
	var pieces: Dictionary = s.building.bases[1].pieces
	var n: int = 1000
	for y: int in BuildRules.LEVELS:
		for x: int in range(-4, 5):
			for z: int in range(-4, 5):
				for part: Array in [["stone_floor", -1], ["stone_wall", 0], ["stone_wall", 1]]:
					if pieces.size() >= BuildRules.MOST_PARTS:
						return
					var q: Dictionary = {"kind": part[0], "x": x, "y": y, "z": z, "side": part[1], "g": y == 0}
					if not pieces.values().any(func(o: Dictionary) -> bool: return BuildRules.key(o) == BuildRules.key(q)):
						pieces[n] = q
						n += 1


func _frame_ms(seconds: float) -> float:
	var frames: int = 0
	var t0: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < int(seconds * 1000000.0):
		await process_frame
		frames += 1
	return (Time.get_ticks_usec() - t0) / 1000.0 / frames


func _photo(name_: String, outside: bool = false) -> void:
	if not args.has("shot") or DisplayServer.get_name() == "headless":
		return
	main.hud.help.visible = false
	p.third_person = outside
	if outside:
		p.zoom(4)
	await create_timer(1.5).timeout
	get_root().get_texture().get_image().save_png(str(args.shot) + "/" + name_ + ".png")
	if outside:
		p.zoom(-4)
	p.third_person = false
	await _frames(2)
