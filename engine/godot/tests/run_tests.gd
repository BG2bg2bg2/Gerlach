extends SceneTree
## Fast checks with no graphics. Run through tools/test.sh

var failed: int = 0
var passed: int = 0


func ok(cond: bool, what: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", what)


func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _initialize() -> void:
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://shared/spec/dig_cases.json"))
	for c: Dictionary in cases:
		var players: Array = c.players.map(func(p: Array) -> Vector3: return v3(p))
		var got: String = DigRules.check(PackedInt32Array(c.op), v3(c.eye), int(c.since_ms), players)
		ok(got == c.expect, "dig case '%s': got %s, expected %s" % [c.name, got, c.expect])

	var presets: Dictionary = GraphicsSettings.load_presets("res://shared/data/graphics_presets.json")
	ok(presets.size() == 3, "three graphics presets load")
	for key: String in presets:
		ok(GraphicsSettings.problems(presets[key]).is_empty(), "preset %s is valid" % key)
	var bad: Dictionary = presets["low"].duplicate()
	bad.erase("fog")
	bad["msaa"] = 3
	bad["render_scale"] = 9.0
	ok(GraphicsSettings.problems(bad).size() == 3, "bad preset gives three problems")
	var env: Environment = Environment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var terrain: VoxelLodTerrain = VoxelLodTerrain.new()
	ok(GraphicsSettings.apply(presets["medium"], null, sun, env, terrain), "medium preset applies")
	ok(sun.shadow_enabled and env.fog_enabled and terrain.view_distance == 768 and is_equal_approx(terrain.lod_distance, 48.0), "medium preset values reach the engine")
	sun.free()
	terrain.free()

	for kind: String in ["flat", "round"]:
		var a: PlanetWorld = PlanetWorld.new()
		root.add_child(a)
		a.setup(kind, 7)
		await process_frame
		var spot: Vector3 = a.surface_near(Vector3(20, 0, 30) if kind == "flat" else Vector3(0.2, 1, 0.1))
		print(kind, " surface: ", spot)
		var inside: Vector3i = Vector3i((spot - a.up_at(spot) * 3.0).round())
		ok(a.tool.get_voxel_f(inside) < 0.0, kind + ": ground is solid before digging")
		var op: PackedInt32Array = DigRules.make_op(DigRules.DIG, Vector3(inside), 2.5)
		var before: PackedInt32Array = a.sample([op])
		a.apply_op(op)
		ok(a.tool.get_voxel_f(inside) > 0.0, kind + ": digging removes ground")
		ok(a.sample([op]) != before, kind + ": the sample notices a dig")
		# Far from any player: this is what multiplayer needs.
		var far: Vector3 = a.surface_near(Vector3(700, 0, -650) if kind == "flat" else Vector3(0, -1, 0.2))
		var far_in: Vector3i = Vector3i((far - a.up_at(far) * 3.0).round())
		a.apply_op(DigRules.make_op(DigRules.DIG, Vector3(far_in), 2.5))
		ok(a.tool.get_voxel_f(far_in) > 0.0, kind + ": digging works far from players")
		a.apply_op(DigRules.make_op(DigRules.FILL, Vector3(inside), 2.5))
		ok(a.tool.get_voxel_f(inside) < 0.0, kind + ": filling puts ground back")
		a.queue_free()
		await process_frame
	for s: int in range(1, 6):
		var w: PlanetWorld = PlanetWorld.new()
		root.add_child(w)
		w.setup("round", s)
		var t0: int = Time.get_ticks_msec()
		var at: Vector3 = w.find_spawn()
		var h: float = at.length() - PlanetWorld.ROUND_RADIUS
		print("seed %d starts %.1f m above the sea (%d ms)" % [s, h, Time.get_ticks_msec() - t0])
		ok(h > 2.5 and h < 7.0, "seed %d starts on a beach" % s)
		ok(at == w.find_spawn(), "seed %d always starts in the same place" % s)
		w.queue_free()
		await process_frame
	for d: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3(1, -2, 3).normalized()]:
		ok((PlanetWorld.turn_to(Vector3.UP, d) * Vector3.UP).is_equal_approx(d), "turning up toward %s" % d)
	var cfg: Dictionary = WorldPack.read("survival")
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://shared/spec/survival_cases.json")):
		var s: Dictionary = c.stats.duplicate()
		var copy: Dictionary = s.duplicate()
		for i: int in int(c.ticks):
			s = SurvivalRules.tick(s, c.input, float(c.dt), cfg)
		var wrong: String = ""
		for key: String in c.expect:
			if absf(float(s[key]) - float(c.expect[key])) > 0.002:
				wrong += " %s=%s wanted %s" % [key, s[key], c.expect[key]]
		ok(wrong == "" and c.stats == copy, "survival case '%s':%s" % [c.name, wrong])
	ok(is_equal_approx(SurvivalRules.fall_damage(20.0, cfg), 42.0) and SurvivalRules.fall_damage(14.0, cfg) == 0.0, "fall damage")
	var fed: Dictionary = SurvivalRules.eat({"food": 95.0, "water": 10.0}, {"food": 12, "water": 6, "nonsense": 3})
	ok(fed == {"food": 100.0, "water": 16.0}, "eating")
	var g: Dictionary = WorldPack.read("ground")
	var t: Dictionary = WorldPack.read("tools")
	var gc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://shared/spec/ground_cases.json"))
	for c: Dictionary in gc.seconds:
		ok(absf(GroundRules.dig_seconds(t[c.tool], g[c.ground], c.radius) - float(c.expect)) < 0.001, "dig time %s" % c)
	for c: Dictionary in gc.allowed:
		ok(GroundRules.allowed(t[c.tool], g[c.ground]) == c.expect, "allowed %s" % c)
	for c: Dictionary in gc.amount:
		ok(GroundRules.amount(c.radius) == int(c.expect), "amount %s" % c)
	for c: Dictionary in gc.split:
		var got: Dictionary = GroundRules.share_out(int(c.amount), c.counts, int(c.total))
		var same: bool = got.size() == c.expect.size()
		for k: String in c.expect:
			same = same and int(got.get(k, 0)) == int(c.expect[k])
		ok(same, "sharing %s got %s" % [c, got])

	var pts: Dictionary = {Vector3i(0, 0, 0): "copper", Vector3i(1, 1, 1): "copper", Vector3i(2, 1, 1): "copper", Vector3i(3, 1, 1): "gold", Vector3i(5, 1, 1): "copper", Vector3i(-1, 0, 0): "iron"}
	var groups: Array = OreGroups.group(pts)
	var sizes: Array = groups.map(func(x: Dictionary) -> String: return "%s%d" % [x.ore, x.points.size()])
	sizes.sort()
	ok(sizes == ["copper1", "copper3", "gold1", "iron1"] and pts.size() == 6, "ore groups %s" % [sizes])
	ok(OreGroups.center_point([Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(2, 0, 0)]) == Vector3i(1, 0, 0), "middle of a group")
	ok(OreGroups.group({}).is_empty(), "no ore, no groups")
	var grid: SphereGrid = SphereGrid.new(5000.0, 12.0)
	var same: bool = true
	for way: Vector3 in [Vector3(0.1, 1, 0.2), Vector3(-1, 0.3, 0.9), Vector3(0.2, -0.4, -1), Vector3(1, 1, 0.99)]:
		var id: int = grid.cell_of(way * 5000.0)
		same = same and grid.cell_of(grid.inside(id, 0.5, 0.5)) == id and grid.near(way.normalized() * 5000.0, 40.0).has(id)
	ok(same, "cells on a ball")
	for part: String in ["res://main.gd", "res://dev/autoplay.gd", "res://net/session.gd", "res://world/grass_views.gd", "res://world/nature_views.gd", "res://world/nature_models.gd", "res://world/world_items.gd"]:
		var code: GDScript = load(part)
		ok(code != null and code.can_instantiate(), "%s compiles" % part)
	var ways: Array = [Vector2(0, -1), Vector2(1, -0.3), Vector2(0.6, 1), Vector2(-0.6, 1), Vector2(-1, -0.3), Vector2(-0.1, -1)]
	ok(ways.map(func(v: Vector2) -> int: return ScanWheel.segment_at(v, 5)) == [0, 1, 2, 3, 4, 0], "directions on the wheel")

	var recipes: Dictionary = WorldPack.read("recipes")
	var item_list: Dictionary = WorldPack.read("items")
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://shared/spec/crafting_cases.json")):
		var own: Dictionary = c.own.duplicate()
		var said: String = CraftRules.check(own, c.recipe, recipes, item_list)
		var after: Dictionary = CraftRules.craft(own, c.recipe, recipes) if said == "ok" else own
		var right: bool = said == c.expect and after.size() == c.after.size() and own == c.own
		for k: String in c.after:
			right = right and int(after.get(k, 0)) == int(c.after[k])
		ok(right, "crafting %s got %s %s" % [c, said, after])
	for name_of: String in recipes:
		ok(item_list.has(name_of) and recipes[name_of].needs.keys().all(func(n: String) -> bool: return item_list.has(n)), "recipe %s uses real items" % name_of)

	# Snap-together building, see spec/building.md
	var parts: Dictionary = WorldPack.read("parts")
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://shared/spec/building_cases.json")):
		var built: Dictionary = {}
		for i: int in c.pieces.size():
			built[i] = c.pieces[i]
		var said: String = BuildRules.check_place(built, parts, c.place, bool(c.grounded)) if c.has("place") else BuildRules.check_remove(built, parts, int(c.remove))
		ok(said == c.expect, "building case '%s': got %s, expected %s" % [c.name, said, c.expect])
	var one_floor: Dictionary = {0: {"kind": "wood_floor", "x": 0, "y": 0, "z": 0, "side": -1, "g": true}}
	var spots: Array[Dictionary] = BuildRules.snaps(one_floor, parts, "wood_wall", Vector3(0, 1.5, -1.6))
	ok(spots.size() >= 3 and BuildRules.key(spots[0]) == "w,0,0,0,0", "the wall place nearest the aim comes first: %s" % [spots.slice(0, 1)])
	ok(BuildRules.snaps(one_floor, parts, "wood_floor", Vector3(3.2, 0, 0)).all(func(q: Dictionary) -> bool: return BuildRules.key(q) != "f,0,0,0"), "a taken place is never offered")
	ok(BuildRules.key(BuildRules.snaps(one_floor, parts, "wood_floor", Vector3(3.2, 0, 0))[0]) == "f,1,0,0", "the floor place nearest the aim comes first")
	for p: Dictionary in WorldPack.list():
		var own_parts: Dictionary = WorldPack.read("parts", p.id)
		var own_items: Dictionary = WorldPack.read("items", p.id)
		for k: String in own_parts:
			var part: Dictionary = own_parts[k]
			ok(part.get("slot") in ["floor", "wall"] and not BuildRules.boxes(str(part.get("shape", ""))).is_empty() and int(part.get("span", 0)) >= 1 and part.get("look") in ["wood", "stone", "thatch"], "%s: part %s is complete" % [p.id, k])
			ok(part.get("needs", {}).size() > 0 and part.needs.keys().all(func(n: String) -> bool: return own_items.has(n)), "%s: part %s costs real items" % [p.id, k])
		ok(own_items.values().any(func(it: Dictionary) -> bool: return it.has("build")), "%s: something to build with" % p.id)

	ok(WorldPack.combine({"a": 1, "b": {"c": 1, "d": 2}, "e": 3}, {"b": {"c": 9}, "e": null, "f": 4}) == {"a": 1, "b": {"c": 9, "d": 2}, "f": 4}, "a period changes only what it names")
	var packs: Array = WorldPack.list()
	ok(packs.size() >= 2 and packs.any(func(p: Dictionary) -> bool: return p.id == WorldPack.FIRST), "the time periods are found")
	ok(not WorldPack.use("../../data") and not WorldPack.use("nothing") and WorldPack.current == WorldPack.FIRST, "an unknown period is refused")
	for p: Dictionary in packs:
		var things: Dictionary = WorldPack.read("items", p.id)
		var beasts: Dictionary = WorldPack.read("creatures", p.id)
		for beast: String in beasts:
			var boss: bool = beasts[beast].has("attacks")
			for key: String in ["name", "health", "walk", "run", "turn", "loot", "body_s"] + (["health_per_friend", "stages", "haste", "roar_s", "patience_s", "arena", "forget_s", "miss_rest", "worn_out_s", "worn_out_damage", "parts", "returns_s", "wade_slow", "sight"] if boss else ["herd", "scare", "scare_crouched", "scare_lying", "scare_hunter", "notice", "alert_s", "run_s", "tail", "roam", "apart", "most_herds", "spawn_near", "spawn_far", "spawn_every_s", "leave_beyond", "safe_start"] if beasts[beast].has("herd") else ["sight", "bite_damage", "near_player", "spawn_near", "spawn_far", "spawn_every_s", "leave_beyond", "most"]):
				ok(beasts[beast].has(key), "%s: creature %s has %s" % [p.id, beast, key])
			ok(CreatureViews.RIGS.has(beasts[beast].get("rig", beast)), "%s: %s has a body" % [p.id, beast])
			for attack: String in beasts[beast].get("attacks", {}):
				ok(attack in ["bite", "claw", "tail", "charge", "stomp"] and ["damage", "windup", "rest", "every", "reach"].all(func(k: String) -> bool: return beasts[beast].attacks[attack].has(k)), "%s: %s can %s" % [p.id, beast, attack])
			for item: String in beasts[beast].get("loot", {}):
				ok(things.has(item), "%s: %s drops a real item (%s)" % [p.id, beast, item])
		var heard: Dictionary = WorldPack.read("sounds", p.id)
		for name_: String in heard:
			ok(heard[name_].files.size() > 0 and heard[name_].files.all(func(f: String) -> bool: return ResourceLoader.exists(Sounds.FOLDER + f + ".ogg")), "%s: sound %s has its recordings" % [p.id, name_])
		if WorldPack.boss(p.id) != "":
			for what: String in LairSounds.WARNINGS.values() + LairSounds.STRIKES.values() + ["step", "splash", "death", "fall", "breath", "hurt"]:
				ok(heard.has(WorldPack.boss(p.id) + "_" + what) or heard.has(what), "%s: the boss has a sound for %s" % [p.id, what])
		ok(WorldPack.boss(p.id) == "" or beasts.get(WorldPack.boss(p.id), {}).has("attacks"), "%s: the boss of this period exists" % p.id)
		var plans: Dictionary = WorldPack.read("recipes", p.id)
		for made: String in plans:
			ok(things.has(made) and plans[made].needs.keys().all(func(n: String) -> bool: return things.has(n)), "%s: recipe %s uses real items" % [p.id, made])

	ok(Updater.version() >= 18 and Updater.title().contains("."), "the game knows its version")
	var v: Dictionary = {"version": 99.0, "terrain": 2.0, "zip": "https://github.com/a/b/releases/download/c/d.zip", "sha256": "0".repeat(64)}
	ok(Updater.good(v), "a good update is accepted")
	for wrong: Dictionary in [{"zip": "https://example.com/d.zip"}, {"zip": "https://github.com.example.com/d.zip"}, {"zip": "http://github.com/d.zip"}, {"sha256": "abc"}, {"version": "99"}, {"terrain": null}]:
		ok(not Updater.good(v.merged(wrong, true)), "a strange update is refused %s" % wrong)

	var old_world: Session = Session.new()
	root.add_child(old_world)
	await process_frame
	old_world.life.restore({"players": {"k1": {"name": "J", "alive": true, "items": {"wood": 5.0}, "pos": []}}, "bags": [
		{"number": 1, "pos": [0, 0, 0], "owner": "J", "owner_key": "k1", "items": {"wood": 7.0, "claw": 2.0}}, {"number": 2, "pos": [0, 0, 0], "owner": "B", "owner_key": "k2", "items": {"stone": 4.0}}]})
	ok(old_world.life.away.k1.items == {"wood": 12, "claw": 2} and old_world.life.away.k1.alive and old_world.life.away.k2.items == {"stone": 4}, "bags from old worlds go back to their owners %s" % old_world.life.away)
	old_world.queue_free()

	var id: String = WorldSave.create("Test \"quotes\"", 42, "late_triassic")
	var w1: Dictionary = WorldSave.read(id)
	ok(w1.name == "Test \"quotes\"" and int(w1.seed) == 42 and w1.ops.is_empty() and w1.pack == "late_triassic", "a new world saves and loads, with its time period")
	w1.erase("pack")
	WorldSave.write(id, w1, PackedInt32Array())
	w1 = WorldSave.read(id)
	ok(w1.pack == WorldPack.FIRST, "worlds from before the time periods still open")
	var some: PackedInt32Array = PackedInt32Array([0, -5, 80000, 7, 24, 2, 1, 1, 2, 3, 30, 3])
	w1["players"] = {"abc": {"name": "J", "pos": [1.25, 5000.123, -3.5]}}
	ok(WorldSave.write(id, w1, some) == OK, "writes")
	var w2: Dictionary = WorldSave.read(id)
	ok(w2.ops == some and is_equal_approx(w2.players.abc.pos[1], 5000.123), "digs and players survive")
	var broken: String = "%s/%s/" % [WorldSave.FOLDER, id]
	WorldSave.write(id, w2, some)
	FileAccess.open(broken + "world.json", FileAccess.WRITE).store_string("{ half a fi")
	ok(WorldSave.read(id).get("ops", PackedInt32Array()) == some, "a broken file falls back to the backup")
	WorldSave.write(id, w2, some)
	FileAccess.open(broken + "digs.bin", FileAccess.WRITE).store_string("DIG")
	ok(WorldSave.read(id).get("ops", PackedInt32Array()) == some, "broken digs fall back to the backup")
	ok(WorldSave.list().any(func(e: Dictionary) -> bool: return e.id == id), "the world is listed")
	WorldSave.delete(id)
	ok(not DirAccess.dir_exists_absolute(broken), "deleting removes it")
	WorldSave.delete("")
	ok(DirAccess.dir_exists_absolute(WorldSave.FOLDER), "deleting nothing deletes nothing")

	var hw: PlanetWorld = PlanetWorld.new()
	root.add_child(hw)
	hw.setup("round", 7)
	await process_frame
	var close: int = 0
	for i: int in 60:
		var at: Vector3 = hw.surface_near(Vector3(sin(i * 1.3), cos(i * 0.7), sin(i * 2.1 + 1.0)))
		if absf(hw.altitude(at) - hw.natural_height(at)) < 2.5:
			close += 1
	ok(close > 50, "ground height formula matches the real ground at %d of 60 places" % close)
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
