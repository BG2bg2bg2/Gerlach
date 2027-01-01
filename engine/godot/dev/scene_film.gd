class_name SceneFilm
extends RefCounted
## Films the entrance of the boss the way a player sees it, picture by picture, without a graphics card.
## Run with --fixed-fps 24, so that every picture is 1/24 s, however long it takes to draw.
## With --empty the animal is invisible. The difference between both films shows exactly where it is, see tools/scene_contrast.py.


func run(m: Node, folder: String) -> void:
	var tree: SceneTree = m.get_tree()
	var s: Session = m.session
	await CreatureFilm._wait(tree, 12.0)
	s.scenes.enabled = true
	s.creatures.enabled = true
	while s.creatures.the_boss() == null:
		await tree.process_frame
	for i: int in 24:
		await tree.process_frame
	_stand_in_sight(m, s.creatures.the_boss())
	for i: int in 12:
		await tree.process_frame
	s.creatures.the_boss().clock_awake = 1000.0
	var limit: int = Time.get_ticks_msec() + 30000
	while not m.movie.playing and Time.get_ticks_msec() < limit:
		await tree.process_frame
	if m.args.has("empty"):
		m.creature_views.rigs[s.creatures.the_boss().id].model.visible = false
	var frame: int = 0
	var after: int = 0
	RenderingServer.render_loop_enabled = true
	while after < 12 and frame < 400:
		await RenderingServer.frame_post_draw
		m.get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [folder, frame], 0.93)
		if frame % 12 == 0 and m.movie.playing:
			_measure(m, frame)
		frame += 1
		after += int(not m.movie.playing)
	RenderingServer.render_loop_enabled = false
	print("FILM %d pictures, the player is back: %s, boss state %d" % [frame, not m.player.watching and m.hud.visible and m.player.camera.current, s.creatures.the_boss().state])


## The player waits on dry land from where the boss can be seen, as somebody does who walks up to it.
func _stand_in_sight(m: Node, b: Creatures.Beast) -> void:
	var w: PlanetWorld = m.session.world
	var up: Vector3 = w.up_at(b.pos)
	for away: float in [30.0, 36.0, 42.0, 50.0, 58.0]:
		for i: int in 24:
			var at: Vector3 = w.lair.on_land((b.pos + b.dir.rotated(up, TAU * i / 24.0) * away).normalized())
			var head: Vector3 = at + w.up_at(at) * 1.6
			if absf(at.distance_to(b.pos) - away) < 8.0 and w.sea_height(at) > 0.3 and w.clear_line(head, b.pos + up * 2.5):
				m.player.place(at + w.up_at(at))
				return
	print("FILM no place from where the boss can be seen")


## Where the animal is in the picture (0 to 1, from the top left), and how far its parts are above the water. Numbers see what eyes miss.
func _measure(m: Node, frame: int) -> void:
	var b: Creatures.Beast = m.session.creatures.the_boss()
	var rig: SuchomimusRig = m.creature_views.rigs[b.id]
	var w: PlanetWorld = m.session.world
	var eye: Camera3D = m.movie.camera
	var screen: Vector2 = m.get_viewport().get_visible_rect().size
	var line: String = "%3d  eye %.1f m up, %.1f m above ground |" % [frame, w.sea_height(eye.global_position), w.sea_height(eye.global_position) - w.lair.height(eye.global_position)]
	for part: Array in [["snout", "head", Vector3(0, 0, -1.5)], ["head", "head", Vector3.ZERO], ["back", "chest", Vector3(0, 0.6, 0)], ["hips", "body", Vector3(0, 0.6, 0)], ["tail", "tail3", Vector3(0, 0, 1.2)]]:
		var at: Vector3 = rig.model.global_transform * rig.spot(part[1], part[2])
		var on: Vector2 = eye.unproject_position(at) / screen
		line += " %s %.2f,%.2f (%+.1f m)%s" % [part[0], on.x, on.y, w.sea_height(at), " BEHIND" if eye.is_position_behind(at) else ""]
	var me: Vector3 = m.player.head()
	var middle: Vector3 = b.pos + w.up_at(b.pos) * 2.0
	line += " | the player is %.0f m away and %s it" % [me.distance_to(b.pos), "sees" if w.clear_line(me, middle) else "does not see"]
	print(line)
