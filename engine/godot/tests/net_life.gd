extends SceneTree
## Items, death and bags between a host and two joining players. Run through tools/net_life_test.sh
## options: role=host|guest|late|back port=N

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


## Stands somewhere, repeating the position like a real player does.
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
	s.my_woman = who == "guest"
	s.my_token = "guest" if who == "back" else who
	await process_frame
	s.creatures.enabled = false
	if who == "host":
		s.start_host("round", 7, int(a.port))
	else:
		s.start_join("127.0.0.1", int(a.port))
	ok(await until(func() -> bool: return s.synced), "in the world")
	var life: Life = s.life
	var spot: Vector3 = life.pickups[0].pos + s.world.up_at(life.pickups[0].pos)
	match who:
		"host":
			ok(await until(func() -> bool: return life.taken.has(0)), "sees the guest take the berries")
			ok(s.women.values() == [true], "sees that the guest plays the woman")
			await stand(spot, 0.3)
			life.ask("pickup", 0)
			await stand(spot, 0.4)
			ok(life.inventory == {"scanner": 1, "drill": 1}, "cannot take the same berries again")
			ok(await until(func() -> bool: return life.bags.size() == 1), "sees the bag of the guest")
			ok(life.bags.values()[0].owner == "guest", "the bag has the right name")
			ok(await until(func() -> bool: return life.bags.is_empty()), "sees the bag being taken")
			ok(await until(func() -> bool: return life.away.size() == 1), "remembers the guest who left")
			ok(life.away.values()[0].items == {"scanner": 1, "drill": 1, "berry": 3, "fiber": 2}, "with their things: %s" % life.away.values()[0].items)
			ok(await until(func() -> bool: return life.away.is_empty() or life.players.size() == 3), "the guest comes back")
			await create_timer(6.0).timeout
		"guest":
			ok(s.women.get(1, true) == false, "sees that the host plays the man")
			await stand(spot + s.world.up_at(spot) * 30.0, 0.4)
			life.ask("pickup", 0)
			await stand(spot, 0.6)
			ok(life.inventory == {"scanner": 1, "drill": 1}, "cannot pick up from far away")
			life.ask("pickup", 0)
			await stand(spot, 0.6)
			ok(life.inventory == {"scanner": 1, "drill": 1, "berry": 3, "fiber": 2}, "picked up berries %s" % life.inventory)
			await stand(spot, 1.0)
			life.report_landing(50.0)
			ok(await until(func() -> bool: return not life.alive), "died from a fall")
			ok(life.inventory.is_empty(), "dropped everything")
			await stand(spot, 1.0)
			life.ask("wake")
			ok(await until(func() -> bool: return life.alive and float(life.stats.health) > 99.0), "woke up healthy")
			var second: Vector3 = life.pickups[1].pos + s.world.up_at(life.pickups[1].pos)
			await stand(second, 0.5)
			life.ask("pickup", 1)
			await stand(second, 3.0)
			ok(life.inventory == {"scanner": 1, "drill": 1, "berry": 3, "fiber": 2}, "picked more berries before leaving")
		"back":
			ok(await until(func() -> bool: return life.inventory == {"scanner": 1, "drill": 1, "berry": 3, "fiber": 2}), "got my berries back %s" % life.inventory)
			var second: Vector3 = life.pickups[1].pos + s.world.up_at(life.pickups[1].pos)
			ok(life.start_pose.has("pos") and life.start_pose.pos.distance_to(second) < 0.1, "and my place in the world")
		"late":
			ok(life.taken.has(0) and life.bags.size() == 1, "sees what happened before joining")
			var bag: int = life.bags.keys()[0]
			await stand(life.bags[bag].pos, 0.5)
			life.ask("bag", bag)
			await stand(life.bags.get(bag, {"pos": spot}).pos, 0.6)
			ok(life.inventory == {"scanner": 1, "drill": 1, "berry": 3, "fiber": 2}, "took the bag %s" % life.inventory)
			await stand(spot, 12.0)
	print("DONE %s %d" % [who, bad])
	quit(bad)
