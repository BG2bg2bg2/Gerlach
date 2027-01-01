extends Driver
## Measures the frame rate in a real window.
## godot --path game -- --bench --level=0      (0 Low, 1 Medium, 2 High)

var times := PackedFloat32Array()
var last := 0
var work := 0.0 ## milliseconds the graphics card really needs, even when something caps the frame rate
var counting := false
var level := 0

func prepare() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			level = int(a.trim_prefix("--level="))
	game.save_dir = "user://bench"
	for f: String in ["world.json", "world.json.old", "land.sqlite"]:
		DirAccess.remove_absolute(game.save_dir + "/" + f)
	game.new_seed = 7
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	run.call_deferred()
	return true

func _process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	if counting:
		times.append((now - last) / 1000.0)
		work += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	last = now

func report(name_: String) -> void:
	counting = false
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	var n := times.size()
	print("%-8s %5.0f FPS average, %5.0f FPS in the slowest 1%%, longest frame %.0f ms, graphics work %.1f ms, %d draw calls" % [name_, 1000.0 * n / sum, 1000.0 / times[int(n * 0.99)], times[n - 1], work / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	times.clear()
	work = 0.0

func run() -> void:
	await until(func() -> bool: return game.started, 120)
	print("%s, %s, %s" % [RenderingServer.get_video_adapter_name(), Game.GRAPHICS[level], get_window().size])
	game.set_graphics(level)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	game.clock = 10.0
	var p := game.player
	await frames(180)
	counting = true
	for i in 300: # the whole view round
		p.yaw = TAU * i / 300.0
		await get_tree().physics_frame
	report("beach")
	await travel(game.island.on(40, 190))
	p.yaw = 0.9
	await frames(120)
	press("ahead")
	press("run")
	counting = true
	for i in 480:
		p.vitals.health = 100.0
		p.yaw += 0.004
		await get_tree().physics_frame
	report("jungle")
	press("ahead", false)
	press("run", false)
	await travel(game.island.on(30, 230))
	p.bag.add("pick", 1)
	p.hold("pick")
	p.pitch = -0.9
	press("use")
	counting = true
	await frames(300)
	report("digging")
	press("use", false)
	counting = true
	for i in 3:
		game.save()
		await frames(20)
	report("saving")
	get_tree().quit()
