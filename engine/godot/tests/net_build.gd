extends SceneTree
## Building between a host, a guest, and a player who joins late. Run through tools/net_build_test.sh
## options: role=host|guest|late port=N

var s: Session
var bad: int = 0
var who: String = ""


func ok(good: bool, what: String) -> void:
	print("%s %s: %s" % ["ok  " if good else "FAIL", who, what])
	bad += int(not good)


func until(ready: Callable, seconds: float = 25.0) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		if ready.call():
			return true
		await process_frame
	return false


func stand(at: Vector3, seconds: float) -> void:
	for i: int in int(seconds / 0.05):
		s.send_pose(Transform3D(PlanetWorld.turn_to(Vector3.UP, s.world.up_at(at)), at), 0, 0.0)
		await create_timer(0.05).timeout


func _initialize() -> void:
	var a: Dictionary = {}
	for x: String in OS.get_cmdline_user_args():
		a[x.get_slice("=", 0)] = x.get_slice("=", 1)
	who = a.role
	var main: Node = Node.new()
	main.name = "Main"
	root.add_child(main)
	s = Session.new()
	s.name = "Session"
	main.add_child(s)
	s.my_name = who
	s.my_token = who
	await process_frame
	s.creatures.enabled = false
	if who == "host":
		s.start_host("round", 7, int(a.port))
	else:
		s.start_join("127.0.0.1", int(a.port))
	ok(await until(func() -> bool: return s.synced), "in the world")
	var life: Life = s.life
	var b: Building = s.building
	var w: PlanetWorld = s.world
	var spawn: Vector3 = w.find_spawn()
	var up: Vector3 = w.up_at(spawn)
	# A spot a few metres from the spawn, and a base lying flat there, facing the same way on every computer.
	var spot: Vector3 = w.surface_near(spawn + up.cross(Vector3.FORWARD).normalized() * 6.0)
	var back: Vector3 = up.cross(Vector3.RIGHT).normalized()
	var at: Transform3D = Transform3D(Basis(up.cross(back).normalized(), up, back), spot + up * 0.15)
	var me: Vector3 = spot + back * 5.0 + up * 0.9
	match who:
		"host":
			ok(await until(func() -> bool: return life.players.size() == 2, 20.0), "the guest joined")
			var guest: int = life.players.keys().filter(func(id: int) -> bool: return id != 1)[0]
			life.players[guest].items = {"build_plan": 1, "wood": 11}
			life._send_items(guest)
			life.players[guest].bar = ["build_plan", "", "", "", "", "", "", ""]
			life._show_held(guest)
			await stand(me + back * 20.0, 1.0)
			ok(await until(func() -> bool: return b.piece_count() == 2, 20.0), "sees the guest's floor and wall")
			# The host may not take down what others built while it holds a wall up, and never without the plan.
			var had: int = b.piece_count()
			b._remove(1, b.bases[1].pieces.keys()[0])
			await stand(me + back * 20.0, 0.5)
			ok(b.piece_count() >= had, "nothing is taken down by someone without a plan or out of reach")
			ok(await until(func() -> bool: return b.piece_count() == 3, 25.0), "sees the guest's second wall")
			ok(await until(func() -> bool: return life.players.size() == 3, 20.0), "someone joins late")
			await stand(me + back * 20.0, 6.0)
		"guest":
			ok(await until(func() -> bool: return life.inventory.has("build_plan") and life.inventory.has("wood"), 15.0), "got a plan and wood")
			await stand(me, 0.6)
			var first: Dictionary = {"kind": "wood_floor", "x": 0, "y": 0, "z": 0, "side": -1}
			ok(b.check(0, at, first, life.inventory, [me]) == "ok", "the floor fits: %s" % b.check(0, at, first, life.inventory, [me]))
			b.ask_place(0, at, first)
			await stand(me, 0.6)
			b.ask_place(0, at, first)   # twice in a row: the second is refused
			await stand(me, 0.6)
			ok(b.piece_count() == 1 and b.bases.has(1), "one floor, not two")
			var wall: Dictionary = {"kind": "wood_wall", "x": 0, "y": 0, "z": 0, "side": 0}
			b.ask_place(1, at, wall)
			ok(await until(func() -> bool: return b.piece_count() == 2), "built a wall on it")
			ok(life.inventory.get("wood", 0) == 4, "paid 4 and 3 wood, 4 left: %s" % life.inventory)
			b.ask_place(1, at, {"kind": "wood_wall", "x": 0, "y": 0, "z": 1, "side": 0})
			await stand(me, 0.6)
			ok(b.piece_count() == 3 and life.inventory.get("wood", 0) == 1, "a second wall: %s" % life.inventory)
			b.ask_place(1, at, {"kind": "wood_wall", "x": 0, "y": 0, "z": 0, "side": 1})
			await stand(me, 0.6)
			ok(b.piece_count() == 3 and life.inventory.get("wood", 0) == 1, "no wall without enough wood")
			ok(await until(func() -> bool: return s.names.size() == 2, 20.0), "sees the late player arrive")
			await stand(me, 1.0)
			# Take down a wall: the wood comes back, and nothing can be taken down twice.
			var n: int = b.bases[1].pieces.keys()[2]
			b.ask_remove(1, n)
			b.ask_remove(1, n)
			await stand(me, 0.8)
			ok(b.piece_count() == 2 and life.inventory.get("wood", 0) == 4, "took a wall down and got its wood back once: %s" % life.inventory)
			await stand(me, 3.0)
		"late":
			ok(await until(func() -> bool: return b.piece_count() == 3, 15.0), "finds the base already built")
			ok(await until(func() -> bool: return b.piece_count() == 2, 15.0), "sees a wall taken down")
			ok(b.bases[1].at.origin.distance_to(at.origin) < 0.01, "in the same place")
	var sum: String = JSON.stringify(b.to_save())
	print("BASES %s %s" % [who, sum.sha256_text().left(12)])
	print("DONE %s %d" % [who, bad])
	quit()
