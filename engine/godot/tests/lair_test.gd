extends SceneTree
## The hollow center of the Earth: the recipe matches the formulas, the island is there, and the cave leads down to the gate.
## usage: godot --headless --path engine/godot -s tests/lair_test.gd

var bad: int = 0


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _initialize() -> void:
	await process_frame
	for s: int in [1, 2, 3, 4, 5, 7, 42, 999]:
		var w: PlanetWorld = PlanetWorld.new()
		root.add_child(w)
		var t0: int = Time.get_ticks_msec()
		w.setup("round", s)
		var l: Lair = w.lair
		var took: int = Time.get_ticks_msec() - t0
		var off: float = 0.0
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = s
		for i: int in 300:
			var way: Vector3 = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() if i > 150 else Vector3(rng.randf_range(-0.4, 0.4), 1.0, rng.randf_range(-0.4, 0.4)).normalized()
			var at: Vector3 = l.on_land(way)
			var real: Vector3 = w.ground_under(at, 3.0, 3.0)
			off = maxf(off, real.distance_to(at) if real.is_finite() else 99.0)
		ok(off < 0.8, "seed %d: the inner land is where the formula says, at most %.2f m off (%d ms to set up)" % [s, off, took])
		var room_up: float = -INF
		var lowest: float = INF
		var highest: float = -INF
		for i: int in 200:
			var way: Vector3 = Vector3(rng.randf_range(-0.19, 0.19), 1.0, rng.randf_range(-0.19, 0.19)).normalized()
			if Lair.from_middle(way) < 50.0:
				lowest = minf(lowest, l.height(way))
				highest = maxf(highest, l.height(way))
				room_up = maxf(room_up, -w.tool.get_voxel_f_interpolated(l.on_land(way) + way * 40.0))
		ok(lowest > 0.3 and highest < 4.5 and room_up < 0.0, "seed %d: the island is dry and fairly flat, %.1f to %.1f m, and open above" % [s, lowest, highest])
		ok(w.is_water(l.nest + w.up_at(l.nest)) and not w.is_water(l.arrival + w.up_at(l.arrival)), "seed %d: the boss waits in water %.1f m deep, players arrive on land" % [s, -l.height(l.nest)])
		ok(l.has_way_in(), "seed %d: there is a way in" % s)
		if l.has_way_in():
			# Walk down the tunnel over the real ground.
			var at: Vector3 = l.mouth
			var start: Vector3 = w.find_spawn()
			var steep: float = 0.0
			var open: bool = true
			var last: Vector3 = w.ground_under(at, 2.0, 8.0)
			for i: int in range(1, 51):
				var on: Vector3 = l.mouth.lerp(l.foot, i / 42.0) if i <= 42 else l.foot.lerp(l.room, (i - 42) / 8.0)
				var g: Vector3 = w.ground_under(on, 1.5, 9.0)
				open = open and g.is_finite() and w.tool.get_voxel_f_interpolated(on) > 1.0
				if g.is_finite() and last.is_finite():
					steep = maxf(steep, rad_to_deg(asin(clampf(absf((g - last).dot(w.up_at(g))) / maxf(g.distance_to(last), 0.01), 0.0, 1.0))))
				last = g
			var floor_at: Vector3 = w.ground_under(l.gate + w.up_at(l.gate), 1.0, 3.0)
			ok(open and steep < 50.0 and floor_at.distance_to(l.gate) < 0.3, "seed %d: cave %.0f m from the start, %.0f m above the sea, steepest %.0f degrees, gate floor %.2f m off" % [s, l.mouth.distance_to(start), w.altitude(l.mouth), steep, floor_at.distance_to(l.gate) if floor_at.is_finite() else 99.0])
			ok(not w.is_water(l.gate) and w.ground_near(l.on_land(Vector3.UP) - Vector3.UP * 2.0) == "heart", "seed %d: dry gate, and the island is made of %s" % [s, w.ground_near(l.on_land(Vector3.UP) - Vector3.UP * 2.0)])
		w.queue_free()
		await process_frame
	# A time period without a boss has no lair, and its ground stays as it was.
	WorldPack.use("late_triassic")
	var plain: PlanetWorld = PlanetWorld.new()
	root.add_child(plain)
	plain.setup("round", 7)
	ok(plain.lair == null and plain.tool.get_voxel_f(Vector3i(0, 290, 0)) < 0.0, "no lair in a period without a boss")
	plain.queue_free()
	await process_frame
	print("LAIR %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)
