extends SceneTree
## Updates a pretend program from a pretend download page. Arguments: SOURCE EXE. Run through tools/update_test.sh


func _initialize() -> void:
	await process_frame
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var u: Updater = Updater.new()
	root.add_child(u)
	u.news.connect(func(text: String, button: String) -> void: print("NEWS %s [%s]" % [text, button]))
	u.start(a[0], a[1])
	if a.size() > 2:  # permission
		for i: int in 200:
			await create_timer(0.05).timeout
			if not u._asked.is_empty():
				u.pressed()
				break
	for i: int in 200:
		await create_timer(0.05).timeout
		if u.ready_version > 0:
			break
	print("READY %d" % u.ready_version)
	print("PLACED %s" % u.put_in_place())
	quit()
