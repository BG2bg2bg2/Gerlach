extends SceneTree
## One side of the two-player digging test. Run through tools/net_test.sh
## options: role=host|join name=X digs=N kind=flat|round address=X out=FILE port=N

var a: Dictionary = {}


func _initialize() -> void:
	for s: String in OS.get_cmdline_user_args():
		var b: PackedStringArray = s.split("=", true, 1)
		a[b[0]] = b[1]
	var main: Node = Node.new()
	main.name = "Main"
	root.add_child(main)
	var s: Session = Session.new()
	s.name = "Session"
	main.add_child(s)
	s.my_name = a.name
	s.testing = true
	s.my_token = a.name
	var refusals: Array = [0]
	var why: Dictionary = {}
	s.refused.connect(func(r: String) -> void:
		refusals[0] += 1
		why[r] = int(why.get(r, 0)) + 1)
	await process_frame
	s.creatures.enabled = false
	var port: int = int(a.get("port", "24565"))
	if a.role == "host":
		if s.start_host(a.kind, 7, port) != OK:
			print("could not host")
			quit(2)
			return
	else:
		s.start_join(a.get("address", "127.0.0.1"), port)
	var limit: int = Time.get_ticks_msec() + 60000
	while not s.synced and Time.get_ticks_msec() < limit:
		await process_frame
	if not s.synced:
		print("never received the world")
		quit(2)
		return
	print("%s joined with %d digs already made" % [a.name, s.ops.size()])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(a.name)
	# Everyone digs in the same small area so that holes overlap and order matters.
	var base: Vector3 = s.world.surface_near(Vector3(20, 0, 30) if s.world.kind == "flat" else Vector3(0.2, 1, 0.1))
	var up: Vector3 = s.world.up_at(base)
	var stand: Transform3D = Transform3D(Basis(Quaternion(Vector3.UP, up)), base + up * 4.8)
	s.send_pose(stand)
	await create_timer(0.3).timeout
	for i: int in int(a.digs):
		var kind: int = DigRules.FILL if i % 3 == 2 else DigRules.DIG
		var c: Vector3 = base + Vector3(rng.randf_range(-3, 3), rng.randf_range(-3, 1), rng.randf_range(-3, 3))
		s.ask_dig(DigRules.make_op(kind, c, rng.randf_range(0.6, 2.5), rng.randi_range(1, 3)))
		s.send_pose(stand)
		await create_timer(0.13).timeout
	# Finished when no new digs have arrived for a while.
	var last: int = -1
	while s.ops.size() != last:
		last = s.ops.size()
		await create_timer(5.0).timeout
	print("CHECK name=%s digs=%d refused=%d %s checksum=%s" % [a.name, s.ops.size(), refusals[0], why, s.checksum()])
	if a.has("out"):
		FileAccess.open(a.out, FileAccess.WRITE).store_buffer(s.world.sample(s.ops).to_byte_array())
	await create_timer(4.0).timeout
	quit()
