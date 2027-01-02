extends SceneTree
## How long until a raptor finds a player who stands still inland, on several planets?
## Nobody may be hunted on the starting beach. Run: godot --headless --path engine/godot -s tests/meet.gd

func _initialize() -> void:
	var bad: int = 0
	for world_seed: int in [860710, 7, 21, 42, 99]:
		var main: Node = Node.new()
		root.add_child(main)
		var s: Session = Session.new()
		main.add_child(s)
		await process_frame
		s.start_solo("round", world_seed)
		await create_timer(0.3).timeout
		var h: Creatures = s.creatures
		h.set_process(false)
		s.life.set_process(false)
		var w: PlanetWorld = s.world
		var start: Vector3 = w.find_spawn()
		var up: Vector3 = w.up_at(start)
		var inland: Vector3 = start
		for i: int in 400:
			var at: Vector3 = w.surface_near(start + up.cross(Vector3.RIGHT).normalized().rotated(up, i * 2.4) * (95.0 + i * 0.2))
			if w.natural_height(at) > 5.0 and absf(w.altitude(at) - w.natural_height(at)) < 2.0:
				inland = at
				break
		var line: String = "seed %d:" % world_seed
		for place: Array in [["beach", start], ["inland", inland]]:
			for id: int in h.beasts.keys():
				h._leave.rpc(id)
			s.poses[1] = Transform3D(PlanetWorld.turn_to(Vector3.UP, w.up_at(place[1])), place[1] + w.up_at(place[1]) * 0.9)
			var found: float = -1.0
			var seen: float = -1.0
			for tick: int in 6000:
				if tick % 300 == 120:
					h._populate()
				for b: Creatures.Beast in h.beasts.values():
					h._think(b, 0.05)
					if b.state == Creatures.ALERT and b.herd == 0 and found < 0.0:  # a grazing animal that looks up hunts nobody
						found = tick / 20.0
				if seen < 0.0 and tick % 20 == 0:
					for b: Creatures.Beast in h.beasts.values():
						if w.clear_line(b.pos + w.up_at(b.pos) * 1.2, s.poses[1].origin + w.up_at(b.pos) * 0.7):
							seen = tick / 20.0
				if found >= 0.0:
					break
			var kinds: Dictionary = {}
			for b: Creatures.Beast in h.beasts.values():
				kinds[b.kind] = int(kinds.get(b.kind, 0)) + 1
			line += "   %s: in view after %.0f s, hunted after %.0f s, around: %s" % [place[0], seen, found, kinds]
			bad += int((found >= 0.0) == (place[0] == "beach"))
		print(line, "   (-1 = not within 5 minutes)")
		main.free()
		await process_frame
	print("MEET %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)
