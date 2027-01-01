extends Driver
## Takes pictures of the game for people to look at.
## godot --path game -- --shots <folder> [--only=name,name]

var folder := ""
var only: PackedStringArray = []

func prepare() -> bool:
	var a := OS.get_cmdline_user_args()
	folder = a[a.find("--shots") + 1]
	for x in a:
		if x.begins_with("--only="):
			only = x.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(folder)
	game.save_dir = "user://shots"
	for f: String in ["world.json", "world.json.old", "land.sqlite"]:
		DirAccess.remove_absolute(game.save_dir + "/" + f)
	game.new_seed = 7
	get_window().set_flag(Window.FLAG_NO_FOCUS, true)
	run.call_deferred()
	return true

func want(name_: String) -> bool:
	return only.is_empty() or only.has(name_)

func snap(name_: String) -> void:
	await frames(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder + "/" + name_ + ".png")
	print("SHOT ", name_)

func run() -> void:
	await until(func() -> bool: return game.started, 90)
	var p := game.player
	game.graphics = 1
	game.clock = 10.0
	for d in dinos():
		d.set_physics_process(false)
	await frames(150)
	if want("beach"):
		p.pitch = -0.02
		await snap("beach")
	if want("sea"):
		p.yaw = 2.4
		await snap("sea")
		p.yaw = 0.0
	if want("third"):
		p.bag.add("spear", 1)
		p.hold("spear")
		p.third = true
		p.look_again()
		p.yaw = 0.6
		p.pitch = -0.12
		press("ahead")
		await frames(50)
		await snap("third")
		press("ahead", false)
		p.pitch = 0.1
		p.yaw = 0.6
		p.third = false
		p.look_again()
	if want("hunter") or want("grazer"):
		for k: String in ["deinonychus", "protoceratops"]:
			var d: Dino = null
			for x in dinos():
				if x.kind == k:
					d = x
					break
			var at := _open(d.position)
			await travel(at + Vector3(0, 0, 2.6))
			d.visible = true
			p.hold("hands")
			d.position = Vector3(at.x, ground_y(at), at.z)
			for v: Array in [["side", PI * 0.5, 0.9, 1.0, 0.0], ["front", PI + 0.5, 2.2, 0.4, 0.0], ["bite", PI + 1.0, 0.0, 0.0, 0.5]]:
				d.rotation.y = v[1]
				Bodies.pose(d.body, v[2], v[3], v[4], 1.0)
				await look_at_point(d.position + Vector3.UP * 0.75)
				await snap(k + "_" + v[0])
	if want("jungle"):
		var best := Vector3.ZERO
		var most := 0
		for s in game.flora.spots:
			var n := 0
			for q in game.flora.spots:
				if q.distance_squared_to(s) < 900.0:
					n += 1
			if n > most and s.y > 8.0:
				most = n
				best = s
		await stand_by(best, 9.0)
		await look_at_point(best + Vector3.UP * 2.0)
		await frames(60)
		await snap("jungle")
	if want("low"):
		game.set_graphics(0)
		await travel(_open(game.spawn_at + Vector3(0, 0, -30)))
		p.yaw = 0.3
		p.pitch = -0.02
		await frames(60)
		await snap("low")
		game.set_graphics(1)
	if want("items"):
		await travel(_open(game.spawn_at + Vector3(0, 0, -16)))
		for id: String in ["pick", "spear"]:
			p.bag.add(id, 1)
			p.hold(id)
			p.pitch = -0.05
			await snap("hold_" + id)
			p.swing = 0.55
			p.set_physics_process(false)
			p._look(0.016)
			await snap("swing_" + id)
			p.set_physics_process(true)
		p.hold("hands")
		for id: String in ["campfire", "bed"]:
			var at := p.position + Vector3(-1.2 if id == "bed" else 1.3, 0, -2.6)
			at.y = ground_y(at)
			game.put(id, at, 0.5)
		p.yaw = 0.0
		p.pitch = -0.42
		await frames(30)
		await snap("placed")
		p.bag.add("campfire", 1)
		p.hold("campfire")
		p.yaw = 1.5
		p.pitch = -0.5
		await snap("ghost")
		p.hold("hands")
	if want("hole"):
		p.hold("pick")
		var at := _open(Vector3(-30, 0, 190))
		await travel(at)
		for i in 9:
			var q := game.island.on(at.x + 0.3 * (i % 3), at.z - 3.6 - 0.8 * (i / 3.0))
			game.dig(q + Vector3.DOWN * (0.3 + 0.7 * (i % 4)), 1.15, true, p.bag)
		await look_at_point(at + Vector3(0, -1.4, -4.2))
		await frames(90)
		await snap("hole")
	if want("bag"):
		for id: String in Db.items:
			p.bag.add(id, 3)
		await tap("bag")
		await frames(20)
		game.hud._chosen = "cooked_meat"
		await snap("bag")
		await tap("bag")
	if want("pause"):
		await tap("pause")
		await snap("pause")
		await tap("pause")
	if want("night"):
		await travel(_open(game.spawn_at + Vector3(14, 0, -14)))
		game.clock = 22.5
		var at := p.position + Vector3(0.5, 0, -3.4)
		at.y = ground_y(at)
		game.put("campfire", at, 0.0)
		p.yaw = 0.0
		p.pitch = -0.05
		await frames(120)
		await snap("night")
	if want("dusk"):
		await travel(game.spawn_at)
		game.clock = 19.0
		p.yaw = 1.5
		p.pitch = 0.08
		await frames(40)
		await snap("dusk")
		game.clock = 12.0
	if want("under"):
		p.position = game.spawn_at + Vector3(0, -4.5, 22)
		p.yaw = 0.5
		p.pitch = 0.05
		await frames(20)
		await snap("under")
	if want("view"):
		p.third = false
		p.look_again()
		await travel(_open(Vector3(0, 0, 90)))
		p.yaw = PI
		p.pitch = -0.25
		await frames(60)
		await snap("view")
	if want("death"):
		p.hurt(500.0, "A Deinonychus got you.")
		await snap("death")
	get_tree().quit()

## Somewhere level with nothing growing near it.
func _open(c: Vector3) -> Vector3:
	var best := game.island.on(c.x, c.z)
	var cost := 1e9
	for x in range(-16, 17, 2):
		for z in range(-16, 17, 2):
			var q := game.island.on(c.x + x, c.z + z)
			var k := game.island.steep(q.x, q.z) * 20.0 + (100.0 if q.y < 1.2 else 0.0)
			for s in game.flora.spots:
				if s.distance_to(q) < 6.0:
					k += 10.0
			if k < cost:
				cost = k
				best = q
	return best
