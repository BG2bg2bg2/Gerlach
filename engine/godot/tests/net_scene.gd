extends SceneTree
## Two players see the entrance of the boss together, and skip it together. Run through tools/net_scene_test.sh   options: role=host|guest port=N

var s: Session
var bad: int = 0
var who: String = ""
var here: Vector3
var heard: Array = []
var votes: Array = []


func ok(good: bool, what: String) -> void:
	print("%s %s: %s" % ["ok  " if good else "FAIL", who, what])
	bad += int(not good)


func until(ready: Callable, seconds: float = 25.0) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		if here.is_finite() and s.synced:
			s.send_pose(Transform3D(PlanetWorld.turn_to(Vector3.UP, s.world.up_at(here)), here), 0, 0.0)
		if ready.call():
			return true
		await create_timer(0.03).timeout
	return false


func _initialize() -> void:
	var a: Dictionary = {}
	for x: String in OS.get_cmdline_user_args():
		a[x.get_slice("=", 0)] = x.get_slice("=", 1)
	who = a.role
	here = Vector3.INF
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
	s.scenes.enabled = true
	s.scenes.began.connect(func(film: String, _actor: int) -> void: heard.append(film))
	s.scenes.ended.connect(func(cut: bool) -> void: heard.append("cut" if cut else "end"))
	s.scenes.votes_came.connect(func(have: int, need: int) -> void: votes.append("%d of %d" % [have, need]))
	if who == "host":
		s.start_host("round", 7, int(a.port))
	else:
		s.start_join("127.0.0.1", int(a.port))
	ok(await until(func() -> bool: return s.synced), "in the world")
	var c: Creatures = s.creatures
	var l: Lair = s.world.lair
	here = l.gate + s.world.up_at(l.gate) * 0.9
	ok(await until(func() -> bool: return s.poses.size() == 2 and (who == "guest" or s.life.players.size() == 2)), "both are here")
	await until(func() -> bool: return false, 1.0)
	here = l.on_land((Lair.UP * Lair.SEA + Vector3(-8.0 if who == "host" else 8.0, 0, 20)).normalized())
	here += s.world.up_at(here) * 0.9
	# First time: one vote is not enough, two are.
	ok(await until(func() -> bool: return heard == ["boss_entrance"]), "sees the entrance begin")
	ok(await until(func() -> bool: return votes == ["0 of 2"], 3.0), "two votes are needed")
	if who == "host":
		ok(s.scenes.viewers.size() == 2, "both watch")
		await until(func() -> bool: return false, 0.5)
		s.scenes.ask_skip()
	else:
		ok(await until(func() -> bool: return votes.has("1 of 2"), 5.0), "sees the vote of the host")
		await until(func() -> bool: return false, 0.8)
		ok(heard.size() == 1, "one vote does not skip it")
		s.scenes.ask_skip()
	ok(await until(func() -> bool: return heard == ["boss_entrance", "cut"], 5.0), "two votes skip it for both")
	ok(await until(func() -> bool: return c.the_boss() != null and c.the_boss().state == Creatures.ALERT, 3.0), "then the boss gives its warning")
	# Second time: the guest leaves the game in the middle.
	if who == "host":
		await until(func() -> bool: return false, 0.5)
		c._leave.rpc(c.the_boss().id)
	heard.clear()
	votes.clear()
	ok(await until(func() -> bool: return heard == ["boss_entrance"]), "a new boss, a new entrance")
	if who == "host":
		ok(await until(func() -> bool: return s.scenes.viewers == [1], 10.0), "the guest left, I still watch")
		ok(votes[-1] == "0 of 1" and await until(func() -> bool: return heard[-1] == "end", 10.0), "and it ends by itself")
	else:
		await until(func() -> bool: return false, 1.0)
		multiplayer_close()
	print("DONE %s %d" % [who, bad])
	quit(bad)


func multiplayer_close() -> void:
	s.multiplayer.multiplayer_peer.close()
