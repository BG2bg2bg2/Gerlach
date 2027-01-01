extends SceneTree
## Raptors around several places on the planet, with a pretend player who walks around. Run through tools/herd_test.sh
## Nothing may stay inside the ground (half a second in total is allowed) or enter deep water, and they must keep moving.

func _initialize() -> void:
	var main: Node = Node.new()
	main.name = "Main"
	root.add_child(main)
	var s: Session = Session.new()
	s.name = "Session"
	main.add_child(s)
	await process_frame
	s.start_solo("round", 7)
	await create_timer(0.5).timeout
	var h: Creatures = s.creatures
	h.set_process(false)
	s.life.set_process(false)
	var bad: int = 0
	var think_us: int = 0
	var thinks: int = 0
	for place: Vector3 in [Vector3(0, 1, 0.1), Vector3(1, 0, 0.2), Vector3(0, -1, 0), Vector3(-1, -1, 1), Vector3(0.3, 0.2, -1)]:
		for id: int in h.beasts.keys():
			h._leave.rpc(id)
		var at: Vector3 = s.world.find_spawn(place)
		h._start = at + s.world.up_at(at) * 5000.0
		for i: int in 40:
			var spot: Vector3 = h._spawn_spot(at, {"spawn_near": 12, "spawn_far": 80, "safe_start": 0})
			if spot != Vector3.INF and h.beasts.size() < 10:
				h.spawn("raptor", spot)
		var buried: int = 0
		var wet: int = 0
		var bites: int = h.bites
		var states: Dictionary = {}
		var travelled: Dictionary = {}
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 5
		var way: Vector3 = Vector3.RIGHT
		for tick: int in 6000:  # five minutes
			var up: Vector3 = s.world.up_at(at)
			if tick % 60 == 0:
				way = up.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
			var next: Vector3 = s.world.ground_under(at + way * 0.25, 1.3, 3.0)
			if next != Vector3.INF and s.world.natural_height(next) > 1.0:
				at = next
			s.poses[1] = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), at + up * 0.9)
			s.life.players[1].stats.health = 100.0
			var t: int = Time.get_ticks_usec()
			for b: Creatures.Beast in h.beasts.values():
				var was: Vector3 = b.pos
				h._think(b, 0.05)
				travelled[b.id] = float(travelled.get(b.id, 0.0)) + was.distance_to(b.pos)
				states[b.state] = int(states.get(b.state, 0)) + 1
				var u: Vector3 = s.world.up_at(b.pos)
				buried += int(s.world.tool.get_voxel_f_interpolated(b.pos + u * 0.9) < 0.0)
				wet += int(s.world.is_water(b.pos + u * 0.9))
				thinks += 1
			think_us += Time.get_ticks_usec() - t
		var least: float = travelled.values().min() if not travelled.is_empty() else 0.0
		var good: bool = h.beasts.size() >= 5 and buried <= 10 and wet == 0 and h.bites > bites and least > 5.0
		bad += int(not good)
		print("%s %s: %d raptors, %d bites, buried %d, wet %d, least travelled %.0f m, states %s" % ["ok  " if good else "FAIL", place, h.beasts.size(), h.bites - bites, buried, wet, least, states])
	print("HERD %s, %.0f microseconds per raptor and tick" % ["ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad, float(think_us) / maxi(thinks, 1)])
	quit(bad)
