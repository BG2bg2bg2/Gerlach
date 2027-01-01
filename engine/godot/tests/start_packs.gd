extends SceneTree
## Starts a new world in every time period, stands in it for a while and saves it. Run through tools/check.sh


func _initialize() -> void:
	await process_frame
	var bad: int = 0
	for info: Dictionary in WorldPack.list():
		var s: Session = Session.new()
		s.name = "Session"
		root.add_child(s)
		var id: String = WorldSave.create("check", 7, info.id)
		var save: Dictionary = WorldSave.read(id)
		s.save_id = id
		s.start_solo("round", int(save.seed), save)
		await _until(func() -> bool: return s.synced)
		s.poses[1] = Transform3D(Basis.IDENTITY, s.world.find_spawn() if s.synced else Vector3.ZERO)
		for i: int in 240:
			await process_frame
		s.save_now()
		var after: Dictionary = WorldSave.read(id)
		var right: bool = s.synced and WorldPack.current == info.id and after.get("pack", "") == info.id
		print("PACK %s %s: %d creatures known, %d around" % [info.id, "starts" if right else "FAILS", s.creatures.kinds.size(), s.creatures.beasts.size()])
		bad += int(not right)
		WorldSave.delete(id)
		s.free()
		await process_frame
	quit(1 if bad > 0 else 0)


func _until(done: Callable) -> void:
	for i: int in 3000:
		if done.call():
			return
		await process_frame
