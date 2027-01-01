extends SceneTree
## Two players and one raptor. The guest fights it, and both must see the same thing.
## Run through tools/net_hunt_test.sh   options: role=host|guest port=N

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
	s.creatures._spawn_timer = 1000000.0
	if who == "host":
		s.start_host("round", 7, int(a.port))
	else:
		s.start_join("127.0.0.1", int(a.port))
	ok(await until(func() -> bool: return s.synced), "in the world")
	var herd: Creatures = s.creatures
	var life: Life = s.life
	var w: PlanetWorld = s.world
	# The guest stands far away from the host, where the host has no terrain loaded.
	var up: Vector3 = Vector3(1, 0, 0.3).normalized()
	var ground: Vector3 = w.find_spawn(up)
	var spot: Vector3 = ground + w.up_at(ground) * 0.9
	if who == "host":
		s.send_pose(Transform3D(Basis.IDENTITY, w.find_spawn() + w.up_at(w.find_spawn()) * 0.9))
		ok(await until(func() -> bool: return life.players.size() == 2 and s.poses.size() == 2), "the guest is here")
		var guest: int = life.players.keys()[1]
		life.players[guest].items = {"spear": 1, "wood": 5, "hatchet": 1}
		life._send_items(guest)
		var id: int = 0
		for i: int in 60:
			var near: Vector3 = w.surface_near(ground + Vector3(sin(i), cos(i * 1.3), sin(i * 2.1)) * 9.0)
			if near.distance_to(ground) > 5.0 and near.distance_to(ground) < 12.0:
				id = herd.spawn("raptor", near)
				break
		ok(id > 0, "a raptor appeared")
		ok(await until(func() -> bool: return life.held.get(guest, "") == "spear"), "sees the spear in the guest's hand")
		ok(await until(func() -> bool: return herd.bites > 0), "it bites the guest")
		ok(await until(func() -> bool: return herd.beasts[id].state == Creatures.DEAD, 40.0), "the guest killed it")
		ok(await until(func() -> bool: return herd.beasts.is_empty()), "the guest gathered it")
		ok(await until(func() -> bool: return s.nature.cut.size() == 1), "sees the tree fall")
		await create_timer(2.0).timeout
		ok(int(life.players[guest].items.get("raw_meat", 0)) == 4, "the guest has %s" % life.players[guest].items)
	else:
		await stand(spot, 1.0)
		ok(await until(func() -> bool: return life.inventory.has("spear")), "got a spear")
		var bar: Array[String] = ["spear", "", "", "", "", "", "", ""]
		life.send_bar(bar, 0)
		ok(await until(func() -> bool: return herd.beasts.size() == 1), "sees the raptor")
		var b: Creatures.Beast = herd.beasts.values()[0]
		var first: Vector3 = b.pos
		var hits: Array = [0]
		herd.hit.connect(func(_id: int) -> void: hits[0] += 1)
		for i: int in 600:
			await stand(spot, 0.05)
			if float(life.stats.health) < 99.0:
				break
		ok(float(life.stats.health) < 99.0 and b.pos.distance_to(first) > 0.5, "it came to me and bit, health %.0f" % life.stats.health)
		# Asking far too often must not make hits come faster than the spear allows.
		var began: int = Time.get_ticks_msec()
		while b.state != Creatures.DEAD and Time.get_ticks_msec() - began < 30000:
			herd.ask_attack(b.id)
			await stand(spot, 0.05)
		var took: float = (Time.get_ticks_msec() - began) / 1000.0
		ok(b.state == Creatures.DEAD and hits[0] == 8 and took > 4.5, "killed it with %d hits in %.1f s" % [hits[0], took])
		life.ask("gather", b.id)
		await stand(b.pos + w.up_at(b.pos), 0.5)
		life.ask("gather", b.id)
		life.ask("gather", b.id)
		await stand(b.pos + w.up_at(b.pos), 1.0)
		ok(int(life.inventory.get("raw_meat", 0)) == 4 and int(life.inventory.get("claw", 0)) == 2, "gathered once: %s" % life.inventory)
		# Throw the spear, and pick it up again
		await stand(spot, 0.9)
		s.drops.ask_throw(spot + w.up_at(spot) * 0.7, w.up_at(spot).cross(Vector3.UP).normalized() + w.up_at(spot) * 0.2, 0.5)
		s.drops.ask_throw(spot + w.up_at(spot) * 0.7, w.up_at(spot).cross(Vector3.UP).normalized() + w.up_at(spot) * 0.2, 0.5)
		await stand(spot, 0.2)
		ok(s.drops.flying.size() + s.drops.lying.size() == 1 and not life.inventory.has("spear"), "threw one spear")
		for i: int in 200:
			await stand(spot, 0.05)
			if s.drops.lying.size() == 1:
				break
		var there: Vector3 = s.drops.lying.values()[0].pos
		await stand(there + w.up_at(there), 0.4)
		life.ask("drop", s.drops.lying.keys()[0])
		life.ask("drop", s.drops.lying.keys()[0])
		await stand(there + w.up_at(there), 0.5)
		ok(int(life.inventory.get("spear", 0)) == 1 and s.drops.lying.is_empty(), "picked it up once")
		# Chop a tree
		bar = ["hatchet", "", "", "", "", "", "", ""]
		life.send_bar(bar, 0)
		var id: int = s.nature.cells_near(spot, 400.0).filter(func(c: int) -> bool: return s.nature.standing(c) and not s.nature.thing(c).rock)[0]
		var t: Dictionary = s.nature.thing(id)
		var beside: Vector3 = t.pos + t.up + t.up.cross(Vector3.UP).normalized() * 1.8
		var wood: int = int(life.inventory.wood)
		for i: int in 400:
			s.nature.ask_work(id)
			await stand(beside, 0.05)
			if s.nature.cut.has(id):
				break
		await stand(beside, 0.3)
		ok(s.nature.cut.has(id) and int(life.inventory.wood) == wood + int(s.nature.gives(t).wood), "chopped a tree for %d wood" % int(s.nature.gives(t).wood))
		life.ask("craft", 0, "claw_spear")
		life.ask("craft", 0, "claw_spear")
		await stand(spot, 0.6)
		ok(int(life.inventory.get("claw_spear", 0)) == 1 and int(life.inventory.get("hide", 0)) == 2 and not life.inventory.has("claw"), "crafting twice gives one: %s" % life.inventory)
		await stand(spot, 1.0)
	print("DONE %s %d" % [who, bad])
	quit(bad)
