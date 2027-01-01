extends SceneTree
## Window modes, resolutions and remembering them. With a real window it also switches through all modes.
## options: shot=FOLDER

var bad: int = 0


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _initialize() -> void:
	var big: Vector2i = Vector2i(3840, 2160)
	var small: Vector2i = Vector2i(1366, 768)
	var c: Array[Vector2i] = DisplaySettings.choices("fullscreen", big, big)
	ok(c.back() == big and c.has(Vector2i(1920, 1080)) and c.has(Vector2i(2560, 1440)) and not c.has(Vector2i(1920, 1200)), "a 4K screen offers its own shape only: %s" % [c])
	c = DisplaySettings.choices("windowed", big, Vector2i(3840, 2064))
	ok(c.has(Vector2i(1920, 1200)) and not c.has(big), "a window is never larger than the screen")
	ok(DisplaySettings.choices("windowed", small, Vector2i(1366, 720)).size() == 1, "a small laptop still gets one size")
	ok(DisplaySettings.choices("borderless", small, small).back() == small, "and its own size in fullscreen")
	ok(DisplaySettings.closest(big, DisplaySettings.choices("fullscreen", Vector2i(1920, 1080), Vector2i(1920, 1040))) == Vector2i(1920, 1080), "4K becomes 1080p on a 1080p screen")
	DisplaySettings.mode = "fullscreen"
	DisplaySettings.size = Vector2i(1920, 1080)
	ok(is_equal_approx(DisplaySettings.share(big), 0.5), "1080p on a 4K screen draws at half the sharpness")
	DisplaySettings.file = "user://settings_test.json"
	DisplaySettings.preset = "high"
	DisplaySettings.volume = 0.35
	DisplaySettings.save_all()
	DisplaySettings.mode = "windowed"
	DisplaySettings.size = Vector2i(1280, 720)
	DisplaySettings.preset = "low"
	DisplaySettings.volume = 1.0
	ok(DisplaySettings.share(big) == 1.0, "a window is always fully sharp")
	DisplaySettings.load_all()
	ok(DisplaySettings.mode == "fullscreen" and DisplaySettings.size == Vector2i(1920, 1080) and DisplaySettings.preset == "high" and is_equal_approx(DisplaySettings.volume, 0.35), "remembers everything")
	var f: FileAccess = FileAccess.open(DisplaySettings.file, FileAccess.WRITE)
	f.store_string('{"mode": "sideways", "width": -5, "height": "x", "preset": 7, "volume": 99}')
	f.close()
	DisplaySettings.load_all()
	ok(DisplaySettings.mode == "fullscreen" and DisplaySettings.size == Vector2i(1920, 1080) and DisplaySettings.preset == "high" and DisplaySettings.volume == 1.0, "a damaged file does no harm")
	await _in_the_menu()
	DirAccess.remove_absolute(DisplaySettings.file)
	print("SETTINGS %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)


## Uses the real menus.
func _in_the_menu() -> void:
	DisplaySettings.mode = "windowed"
	DisplaySettings.size = Vector2i(1280, 720)
	DisplaySettings.preset = "medium"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i: int in 5:
		await process_frame
	var h: TestHud = main.hud
	h.open_settings(false)
	ok(h.settings_panel.visible and not h.menu.visible, "opens from the start menu")
	await _photo("settings_window")
	h.settings.graphics.item_selected.emit(0)
	ok(main.preset == "low" and is_equal_approx(main.get_viewport().scaling_3d_scale, 0.75), "graphics change at once")
	h.settings.graphics.item_selected.emit(1)
	h.settings.volume.value = 0.5
	ok(is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)), "so does the sound")
	if DisplayServer.get_name() != "headless":
		for i: int in [2, 1, 0]:
			h.settings.window_mode.item_selected.emit(i)
			for k: int in 20:
				await process_frame
			var want: int = [Window.MODE_WINDOWED, Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN][i]
			ok(root.mode == want, "%s works" % DisplaySettings.TITLES[DisplaySettings.MODES[i]])
			if i == 2:
				h.settings.resolution.item_selected.emit(0)
				await process_frame
				ok(main.get_viewport().scaling_3d_scale < 0.99, "a lower resolution draws the world less finely: %.2f" % main.get_viewport().scaling_3d_scale)
				await _photo("settings_fullscreen")
		h.settings.resolution.item_selected.emit(0)
		for k: int in 20:
			await process_frame
		ok(root.size == DisplaySettings.size and is_equal_approx(main.get_viewport().scaling_3d_scale, 1.0), "the window has the chosen size, %s" % root.size)
	var esc: InputEventKey = InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	await process_frame
	ok(h.menu.visible and not h.settings_panel.visible, "Esc goes back to the start menu")
	await _photo("start_menu")
	h.menu.hide()
	h.pause_box.show()
	await _photo("pause_menu")
	h.open_settings(true)
	h.settings.close()
	ok(h.pause_box.visible and not h.settings_panel.visible and not h.menu.visible, "and from the Esc menu back to that")
	main.queue_free()
	await process_frame


func _photo(file: String) -> void:
	for x: String in OS.get_cmdline_user_args():
		if x.begins_with("shot=") and DisplayServer.get_name() != "headless":
			for i: int in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(x.trim_prefix("shot=") + "/" + file + ".png")
