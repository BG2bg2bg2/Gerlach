extends Node3D
## First hunt. Command line options go after "--":
##   --boss[=look] --shot=FOLDER   down the cave and through the whole boss fight, or only photos of it
##   --tame_play[=menu] --shot=FOLDER   tames a raptor and uses the Tames page with real keys, or only the page
##   --boss=film --fixed-fps 24    films the entrance of the boss picture by picture
##   --keys --shot=FOLDER   presses real keys and drags real items
##   --scan --shot=FOLDER   tries the scanner at several places
##   --look --shot=FOLDER [--seed=N] [--preset=P]   the same views every time, to compare graphics
##   --portraits --shot=FOLDER   close-up photos of the raptor in every pose
##   --hunt --shot=FOLDER   from empty hands to hunting a raptor and crafting the claw spear
##   --marathon=SECONDS [--seed=N] [--at=X,Y,Z]   plays at random, looking for falls through the ground
##   --save_test=1|2 [--shot=FOLDER]   makes and saves a world, then (2) checks it after a restart
##   --life --shot=FOLDER   plays through eating, swimming, drowning and falling
##   --walk=flat|round --shot=FOLDER [--at=X,Y,Z]   automatic player with photos
##   --bench=flat|round  --preset=low|medium|high  --out=FILE  --shot=FILE  --seconds=N

var session: Session
var player: Player
var world_items: WorldItems
var nature_views: NatureViews
var creature_views: CreatureViews
var scanner: Scanner
var grass_views: GrassViews
var lair_views: LairViews
var sounds: Sounds
var movie: MovieScene
var _swings: int = 0
var scan_choices: Array[String] = [""]   # in the order of the wheel, "" is all ore
var target: Dictionary = {}   # what E would do now
var died_at: int = 0
var hud: TestHud
var sun: DirectionalLight3D
var env: Environment
const SHOW_IN_SKY: Vector3 = Vector3(0.28, 0.46, -0.84)   # where the ringed planet is, relative to the sky
const HAZE: Color = Color(0.72, 0.72, 0.69)
const SUNLIGHT: float = 1.9

var presets: Dictionary
var preset: String = "medium"
var args: Dictionary = {}
var avatars: Dictionary = {}
var outdoor_sounds: OutdoorSounds
var frames: PackedFloat32Array = PackedFloat32Array()
var hosting: String = ""
var _hud_timer: float = 0.0
var _sky_basis: Basis = Basis.IDENTITY
var _sun_basis: Basis
var updater: Updater
var _view: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var bits: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[bits[0]] = bits[1] if bits.size() > 1 else "1"
	if args.has("pack") and not WorldPack.use(args.pack):
		push_error("There is no time period called " + args.pack)
	presets = GraphicsSettings.load_presets("res://shared/data/graphics_presets.json")
	# Automatic players always run with the same settings, whatever is chosen on this computer.
	var by_hand: bool = not _automatic() and not args.has("keys") and not args.has("tame_play") and not args.has("menu_shot") and DisplayServer.get_name() != "headless"
	if by_hand:
		DisplaySettings.load_all()
		DisplaySettings.apply(get_window())
	preset = args.get("preset", DisplaySettings.preset)
	_make_sky()
	get_window().size_changed.connect(_scale_text)
	_scale_text()
	session = Session.new()
	session.name = "Session"
	add_child(session)
	session.world_ready.connect(_on_world_ready)
	session.refused.connect(func(r: String) -> void:
		if Session.REFUSALS.has(r):
			hud.say(Session.REFUSALS[r], 1.0))
	hud = TestHud.new()
	add_child(hud)
	session.status.connect(func(t: String) -> void: hud.say(t, 5.0))
	session.host_left.connect(_on_host_left)
	hud.chosen.connect(_on_chosen)
	hud.resume.connect(_set_paused.bind(false))
	hud.preset_picked.connect(use_preset)
	hud.settings.display_changed.connect(func() -> void:
		DisplaySettings.apply(get_window())
		_use_sharpness())
	hud.leave.connect(_leave)
	_setup_bug_reports()
	# Only the real program updates itself, never a copy that someone works on.
	if OS.has_feature("template") and not _automatic() and not args.has("no_update"):
		updater = Updater.new()
		add_child(updater)
		updater.news.connect(hud.show_update)
		hud.update_pressed.connect(func() -> void:
			if updater.pressed():
				_close(true))
		updater.start()
	hud.worlds.create_requested.connect(_on_new_world)
	hud.worlds.delete_requested.connect(func(id: String) -> void:
		WorldSave.delete(id)
		hud.worlds.show_worlds(WorldSave.list()))
	hud.worlds.show_worlds(WorldSave.list())
	get_tree().auto_accept_quit = false
	session.life.start_at.connect(_on_start_at)
	session.life.died.connect(_on_died)
	session.life.woke.connect(_on_woke)
	session.life.changed.connect(func() -> void: hud.show_life(session.life))
	session.life.moved_to.connect(_on_gate)
	session.tames.news.connect(func(t: String) -> void: hud.say(t, 5.0))
	session.creatures.boss_fell.connect(_on_boss_fell)
	session.life.hurt.connect(_on_hurt)
	var autoplay: Autoplay = Autoplay.new()
	autoplay.m = self
	add_child(autoplay)
	# These tests are about something else, so keep raptors out of them.
	for quiet: String in ["bench", "walk", "life", "tour", "save_test"]:
		if args.has(quiet) and not args.has("wild"):
			session.creatures.enabled = false
	if args.has("bench"):
		session.start_solo(args.bench, 7)
		autoplay.bench()
	elif args.has("walk"):
		session.start_solo(args.walk, 7)
		autoplay.walk_test()
	elif args.has("life"):
		session.start_solo("round", 7)
		autoplay.life_test()
	elif args.has("tour"):
		session.start_solo("round", int(args.get("seed", "7")))
		autoplay.tour()
	elif args.has("keys"):
		session.creatures.enabled = false
		session.start_solo("round", 7)
		autoplay.keys_test()
	elif args.has("scan"):
		session.creatures.enabled = false
		session.start_solo("round", int(args.get("seed", "7")))
		autoplay.scan_test()
	elif args.has("look"):
		session.creatures.enabled = false
		session.start_solo("round", int(args.get("seed", "7")))
		autoplay.look_tour()
	elif args.has("portraits"):
		session.creatures.enabled = false
		session.start_solo("round", 7)
		autoplay.portraits()
	elif args.has("boss"):
		session.start_solo("round", int(args.get("seed", "7")))
		var play: BossPlay = BossPlay.new()
		play.m = self
		play.a = autoplay
		add_child(play)
		play.run()
	elif args.has("tame_play"):
		session.start_solo("round", int(args.get("seed", "7")))
		var taming: TamePlay = TamePlay.new()
		taming.m = self
		taming.a = autoplay
		add_child(taming)
		taming.run()
	elif args.has("hunt"):
		session.start_solo("round", int(args.get("seed", "7")))
		autoplay.hunt_test()
	elif args.has("marathon"):
		session.start_solo("round", int(args.get("seed", "7")))
		autoplay.marathon()
	elif args.has("save_test"):
		autoplay.save_test()
	elif args.has("join_shot"):
		autoplay.join_test()
	elif args.has("menu_shot"):
		await get_tree().create_timer(1.0).timeout
		await autoplay.photo(args.menu_shot)
		get_tree().quit()


## Keeps text and bars readable on any screen, from small laptops to 4K.
func _scale_text() -> void:
	get_window().content_scale_factor = clampf(get_window().size.y / 760.0, 0.75, 4.0)


func _make_sky() -> void:
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -35, 0)
	_sun_basis = sun.basis
	sun.light_energy = SUNLIGHT
	sun.light_color = Color(1.0, 0.87, 0.70)
	sun.light_angular_distance = 0.6
	add_child(sun)
	env = Environment.new()
	env.sky = Looks.sky(sun.basis.z, SHOW_IN_SKY.normalized())
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_light_color = HAZE
	env.fog_density = 0.0006
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.10
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = 0.12
	env.fog_aerial_perspective = 0.55
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _on_chosen(mode: String, kind: String, address: String) -> void:
	var err: Error = OK
	var typed: String = hud.player_name.text.strip_edges()
	session.my_name = typed if typed != "" else "Player"
	session.my_woman = hud.woman.button_pressed
	hud.save_me()
	if mode == "join" and address == "":
		hud.say("Type the host's address first.", 4.0)
		return
	var save: Dictionary = {}
	if mode != "join":
		var id: String = hud.worlds.selected_id()
		if id == "":
			id = WorldSave.create("My world")
		save = WorldSave.read(id)
		if save.is_empty():
			hud.say("That world could not be opened.", 6.0)
			return
		if int(save.get("terrain", 0)) != PlanetWorld.TERRAIN_VERSION:
			hud.say("That world was made by a different version of the game.", 6.0)
			return
		session.save_id = id
	match mode:
		"solo":
			session.start_solo(kind, int(save.seed), save)
		"host":
			err = session.start_host(kind, int(save.seed), Session.PORT, save)
			if err == OK:
				hosting = "\nHosting. Your friend joins with: " + "  or  ".join(Session.my_addresses())
		"join":
			var bits: PackedStringArray = address.split(":")
			err = session.start_join(bits[0], int(bits[1]) if bits.size() > 1 else Session.PORT)
			hud.say("Connecting to %s..." % address, 10.0)
	if err != OK:
		hud.say("That did not work (error %d)." % err, 5.0)


func _on_world_ready() -> void:
	use_preset(preset)
	world_items = WorldItems.new()
	add_child(world_items)
	world_items.setup(session.life)
	creature_views = CreatureViews.new()
	creature_views.name = "CreatureViews"
	add_child(creature_views)
	creature_views.setup(session.creatures)
	player = Player.new()
	player.session = session
	add_child(player)
	hud.setup_items(session.life, player.hands)
	nature_views = NatureViews.new()
	nature_views.name = "NatureViews"
	add_child(nature_views)
	nature_views.setup(session.nature, player)
	nature_views.use(float(presets[preset].nature_distance), float(presets[preset].model_distance))
	var drop_views: DropViews = DropViews.new()
	add_child(drop_views)
	drop_views.setup(session.drops)
	grass_views = GrassViews.new()
	grass_views.name = "GrassViews"
	add_child(grass_views)
	grass_views.setup(session.world, player)
	grass_views.use(float(presets[preset].grass_distance), float(presets[preset].grass_density))
	lair_views = LairViews.new()
	lair_views.name = "LairViews"
	add_child(lair_views)
	lair_views.setup(session.world)
	lair_views.use_detail(int(presets[preset].detail))
	sounds = Sounds.new()
	sounds.name = "Sounds"
	add_child(sounds)
	var lair_sounds: LairSounds = LairSounds.new()
	add_child(lair_sounds)
	lair_sounds.setup(sounds, creature_views)
	movie = MovieScene.new()
	add_child(movie)
	movie.setup(self)
	session.scenes.enabled = args.has("scenes") or not _automatic()
	outdoor_sounds = OutdoorSounds.new()
	add_child(outdoor_sounds)
	outdoor_sounds.setup(sounds, session, player, creature_views, avatars)
	scanner = Scanner.new()
	add_child(scanner)
	scanner.setup(session, player)
	player.hands.scan_wanted.connect(scanner.scan)
	var names: Array[String] = ["All ore"]
	var colors: Array[Color] = [Color("8fa3ad")]
	for ore: String in session.world.ores:
		scan_choices.append(ore)
		names.append(str(session.world.grounds[ore].name))
		colors.append(Color(str(session.life.items[session.world.grounds[ore].gives].color)))
	hud.wheel.setup(names, colors)
	scanner.done.connect(func(found: int) -> void:
		var what: String = str(session.world.grounds[scanner.wanted].name).to_lower() if scanner.wanted != "" else "ore"
		hud.say("Marked %d %s deposits for a minute." % [found, what] if found > 0 else "No %s within reach. Try again somewhere else." % what, 4.0))
	var near: Vector3 = Vector3(0, 1, 0.1)
	if args.has("at"):
		var c: PackedStringArray = args.at.split(",")
		near = Vector3(float(c[0]), float(c[1]), float(c[2]))
	var at: Vector3 = session.world.find_spawn(near)
	# Spread players out a little so that they do not appear inside each other.
	at = session.world.surface_near(at + Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3)))
	player.place(at + session.world.up_at(at) * 2.0)
	player.active = true
	if not session.life.start_pose.is_empty():
		_on_start_at(session.life.start_pose)
	hud.in_game(true)
	hud.show_life(session.life)
	if not _automatic():
		_set_paused(false)


func _on_new_world(world_name: String) -> void:
	var id: String = WorldSave.create(world_name, -1, hud.worlds.selected_pack())
	hud.worlds.show_worlds(WorldSave.list())
	hud.worlds.select_id(id)


## The server remembers this player, so go back to where they were.
func _on_start_at(pose: Dictionary) -> void:
	if player == null:
		return
	if bool(pose.low) or bool(pose.get("flat", false)):
		player.place_low(pose.pos, bool(pose.get("flat", false)))
	else:
		player.place(pose.pos)


func _leave(quit: bool) -> void:
	session.save_now()
	if quit:
		_close()
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().reload_current_scene()


## A new version that is waiting takes its place now.
func _close(again: bool = false) -> void:
	if updater != null and updater.put_in_place() and again:
		OS.create_process(OS.get_executable_path(), [])
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if session != null:
			session.save_now()
		_close()


func _automatic() -> bool:
	return args.has("bench") or args.has("walk") or args.has("life") or args.has("join_shot") or args.has("save_test") or args.has("marathon") or args.has("tour") or args.has("hunt") or args.has("boss") or args.has("portraits") or args.has("look") or args.has("scan")


func use_preset(p: String) -> void:
	preset = p
	_view = 0
	GraphicsSettings.apply(presets[p], get_viewport(), sun, env, session.world.terrain if session.world else null)
	_use_sharpness()
	var detail: int = int(presets[p].detail)
	env.glow_enabled = detail >= 1
	env.ssao_enabled = detail >= 2
	if session.world != null:
		session.world.use_detail(detail)
	if nature_views != null:
		nature_views.use(float(presets[p].nature_distance), float(presets[p].model_distance))
	if lair_views != null:
		lair_views.use_detail(detail)
	if grass_views != null:
		grass_views.use(float(presets[p].grass_distance), float(presets[p].grass_density))
	hud.say("Graphics: " + p, 1.5)


## In fullscreen the chosen resolution says how finely the world is drawn, on top of the graphics setting.
func _use_sharpness() -> void:
	var n: int = get_window().current_screen
	var screen: Vector2i = DisplayServer.screen_get_size(n)
	var room: Vector2i = DisplayServer.screen_get_usable_rect(n).size
	get_viewport().scaling_3d_scale = clampf(float(presets[preset].render_scale) * DisplaySettings.share(screen, room), 0.25, 2.0)


## Alone, the world really stops while the menu is open. With friends it keeps going.
func _set_paused(on: bool) -> void:
	_show_bag(false)
	hud.settings_panel.hide()
	hud.bug_panel.hide()
	hud.pause_box.visible = on
	session.creatures.frozen = on and multiplayer.get_peers().is_empty() and multiplayer.is_server()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


## The report window asks what to send; the player decides what goes along. See core/bug_report.gd.
func _setup_bug_reports() -> void:
	var sender: BugSender = BugSender.new()
	sender.name = "BugSender"
	add_child(sender)
	hud.bug.context = _bug_context
	hud.bug.send_requested.connect(sender.send)
	sender.done.connect(hud.bug.show_result)


func _bug_context() -> Dictionary:
	var names: Array = session.names.values()
	names.append(hud.player_name.text)
	names.append(session.my_name)
	var c: Dictionary = {"pack": WorldPack.current, "graphics": preset, "names": names}
	if player != null and session.world != null:
		c["world"] = {"kind": session.world.kind, "seed": session.world.world_seed, "played_s": session.played,
			"position": player.global_position, "together": not multiplayer.get_peers().is_empty()}
	return c


func _show_bag(on: bool) -> void:
	hud.bag.visible = on
	hud.bag.hovered = ""
	if on:
		hud.bag.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


## Tab normally moves between buttons, so it is caught before the menus see it.
func _input(e: InputEvent) -> void:
	if player == null or _automatic() or hud.pause_box.visible or hud.settings_panel.visible or hud.bug_panel.visible or player.dead or not (e is InputEventKey and e.pressed and not e.echo):
		return
	if e.physical_keycode == KEY_TAB:
		_show_bag(not hud.bag.visible)
		get_viewport().set_input_as_handled()
	elif e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_8:
		var n: int = e.physical_keycode - KEY_1
		if hud.bag.visible and hud.bag.hovered != "":
			player.hands.put(n, hud.bag.hovered)
		else:
			player.hands.select(n)
		get_viewport().set_input_as_handled()


func _unhandled_input(e: InputEvent) -> void:
	if player == null or _automatic():
		return
	var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if e is InputEventMouseMotion and captured:
		if hud.wheel.visible:
			hud.wheel.move(e.relative)
		else:
			player.look(e.relative)
	elif e is InputEventMouseButton and e.pressed and captured:
		var turn: int = int(e.button_index == MOUSE_BUTTON_WHEEL_DOWN) - int(e.button_index == MOUSE_BUTTON_WHEEL_UP)
		if turn != 0 and hud.wheel.visible:
			hud.wheel.step(turn)
		elif turn != 0 and e.shift_pressed:
			player.wanted_brush = clampf(player.brush - turn * 0.25, 0.5, player.max_brush)
		elif turn != 0:
			player.zoom(turn)
	elif e is InputEventKey and e.pressed and not e.echo and player.dead and e.physical_keycode != KEY_ESCAPE:
		if e.physical_keycode == KEY_SPACE and Time.get_ticks_msec() - died_at > 1500:
			session.life.ask("wake")
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE:
				if hud.bag.visible:
					_show_bag(false)
				else:
					_set_paused(captured)
			KEY_F:
				player.flying = not player.flying
			KEY_V:
				player.third_person = not player.third_person
			KEY_X:
				player.lie_down(not player.wants_flat)
			KEY_E:
				use_target()
			KEY_H:
				hud.help.visible = not hud.help.visible
			KEY_R:
				if captured and _holds_scanner():
					hud.wheel.open(scan_choices.find(player.hands.scan_for))
			KEY_U:
				player.rescue()
			KEY_T:
				_jump_to_friend()
			KEY_B:
				_jump_to_boss()


func _process(delta: float) -> void:
	if player == null:
		return
	frames.append(delta * 1000.0)
	if not args.has("bench") and frames.size() > 600:
		frames = frames.slice(frames.size() - 300)
	_update_wheel()
	_use_hands(delta)
	_update_sky()
	target = find_target()
	hud.prompt.text = str(target.get("text", ""))
	env.ambient_light_energy = lerpf(0.42, 0.1, player.covered)
	# Underground, the sky should not light or reflect on the rock.
	env.ambient_light_sky_contribution = 1.0 - player.covered
	env.ambient_light_color = Color(0.62, 0.58, 0.52)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if player.covered > 0.5 else Environment.REFLECTION_SOURCE_SKY
	sun.light_energy = lerpf(SUNLIGHT, SUNLIGHT if sun.shadow_enabled else 0.15, player.covered)
	_update_lair(delta)
	_update_sound()
	_update_avatars(delta)
	_hud_timer += delta
	if _hud_timer > 0.25:
		_hud_timer = 0.0
		hud.stats.text = "%d FPS   slowest frame %.1f ms\n%s   %s   %s\nDigs %d   Size %.2f m   Players %d%s%s" % [
			Engine.get_frames_per_second(), _slowest(), RenderingServer.get_video_adapter_name(),
			preset, _doing_text(), session.ops.size(), player.brush, maxi(1, session.poses.size()), _raptor_hint() + _lair_hint(), hosting]


## Light, shaking and the boss at the center of the Earth.
func _update_lair(delta: float) -> void:
	if lair_views.inside > 0.0:
		env.ambient_light_energy = 1.35
		env.ambient_light_sky_contribution = 0.0
		env.ambient_light_color = Color(0.42, 0.52, 0.60)
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		sun.light_energy = 0.0
		if not player.eye_under:
			env.fog_density = 0.0065
			env.fog_light_color = Color(0.25, 0.40, 0.46)
	sun.visible = lair_views.inside < 0.5
	hud.boss_bar.show_boss(session.creatures.the_boss() if session.world.in_lair(player.global_position) else null, session.creatures.kinds.get(WorldPack.boss(), {}), delta)
	var shake: float = creature_views.effects.shake
	player.camera.h_offset = sin(Time.get_ticks_msec() * 0.061) * shake * 0.22
	player.camera.v_offset = sin(Time.get_ticks_msec() * 0.083 + 1.0) * shake * 0.22


func _update_sound() -> void:
	Sounds.use_place(player.eye_under, lair_views.inside > 0.0)
	if player.hands.swings + player.hands.throws != _swings:
		_swings = player.hands.swings + player.hands.throws
		sounds.play("swing", player.head() - player.camera.global_basis.z * 0.8, player)


## Hunger and cold hurt a little all the time. Only a real blow is heard.
func _on_hurt() -> void:
	hud.flash()
	var before: float = float(session.life.stats.get("health", 100.0))
	await get_tree().process_frame
	if sounds != null and before - float(session.life.stats.get("health", 100.0)) > 4.0:
		sounds.play_flat("ouch")


## A gate took me somewhere else: dark for a moment, until the ground there is ready.
func _on_gate(at: Vector3) -> void:
	hud.travelling = true
	sounds.play_flat("gate")
	await get_tree().create_timer(0.35).timeout
	player.flying = false
	player.place(at + session.world.up_at(at) * 1.3)
	# Look away from the gate, into the place.
	if session.world.in_lair(at):
		player.global_basis = Basis.looking_at((Lair.UP * at.length() - at).normalized(), session.world.up_at(at)).orthonormalized()
		player.pitch = 0.0
	var limit: int = Time.get_ticks_msec() + 15000
	while not player.settled and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	hud.travelling = false
	if session.world.in_lair(at):
		hud.say("The center of the Earth", 4.0)


func _on_boss_fell(_id: int) -> void:
	hud.say("%s is beaten!" % session.creatures.kinds[WorldPack.boss()].name, 8.0)


## Where the way down is, until players have real clues to follow.
func _lair_hint() -> String:
	var l: Lair = session.world.lair
	if l == null or not l.has_way_in() or session.world.in_lair(player.global_position):
		return ""
	return "\nPillar of light: " + _way_to(l.mouth)


func _way_to(at: Vector3) -> String:
	var to: Vector3 = at - player.global_position
	var side: float = to.dot(player.global_basis.x)
	var ahead: float = -to.dot(player.global_basis.z)
	var way: String = ("ahead" if ahead > 0.0 else "behind you") if absf(ahead) > absf(side) else ("to your right" if side > 0.0 else "to your left")
	return "%d m, %s" % [roundi(to.length()), way]


## A pointer to the closest raptor, to help with testing.
func _raptor_hint() -> String:
	var best: float = INF
	var to: Vector3 = Vector3.ZERO
	for b: Creatures.Beast in session.creatures.beasts.values():
		if b.kind == "raptor" and b.owner == 0 and b.state != Creatures.DEAD and b.pos.distance_to(player.global_position) < best:
			best = b.pos.distance_to(player.global_position)
			to = b.pos - player.global_position
	if best > 250.0:
		return "\nNo Deinonychus nearby yet"
	var side: float = to.dot(player.global_basis.x)
	var ahead: float = -to.dot(player.global_basis.z)
	var way: String = ("ahead" if ahead > 0.0 else "behind you") if absf(ahead) > absf(side) else ("to your right" if side > 0.0 else "to your left")
	return "\nNearest Deinonychus: %d m, %s" % [roundi(best), way]


func _holds_scanner() -> bool:
	return not player.dead and session.life.items.get(player.hands.held(), {}).has("scan")


## The ore wheel stays open while R is down.
func _update_wheel() -> void:
	if hud.wheel.visible and not (Input.is_physical_key_pressed(KEY_R) and _holds_scanner() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		player.hands.scan_for = scan_choices[hud.wheel.close()]
	# The wheel or the inventory covers the middle of the screen.
	for l: Control in [hud.cross, hud.ground, hud.prompt]:
		l.visible = not hud.wheel.visible and not hud.bag.visible


func _doing_text() -> String:
	if player.flying:
		return "flying"
	if player.swimming:
		return "swimming"
	return "lying down" if player.lying else ("crouching" if player.crouching else "walking")


## The thing or water that E would use: the closest one in front of the player.
func find_target() -> Dictionary:
	var life: Life = session.life
	if player.dead or player.flying:
		return {}
	var here: Vector3 = player.global_position
	var ahead: Vector3 = -player.camera.global_basis.z
	var best: Dictionary = {}
	var best_score: float = 1000.0
	for b: Creatures.Beast in session.creatures.beasts.values():
		if b.owner != 0:
			continue
		if b.state != Creatures.DEAD:
			var offer: String = _feeding_text(b)
			var off: float = here.distance_to(b.pos)
			if offer != "" and off < session.tames.reach_of(b.kind) - 0.3 and off < best_score:
				best_score = off
				best = {"what": "feed", "number": b.id, "text": offer}
		else:
			var near: float = _reach_score(here, ahead, b.pos + (here - b.pos).limit_length(float(session.creatures.kinds[b.kind].get("body_size", 0.0))))
			if near < best_score:
				best_score = near
				best = {"what": "gather", "number": b.id, "text": "E   Gather from the " + str(session.creatures.kinds[b.kind].name).to_lower()}
	for n: int in session.drops.lying:
		var close: float = _reach_score(here, ahead, session.drops.lying[n].pos)
		if close < best_score:
			best_score = close
			best = {"what": "drop", "number": n, "text": "E   Pick up " + str(life.items[session.drops.lying[n].item].name).to_lower()}
	for i: int in life.pickups.size():
		if life.taken.has(i):
			continue
		var score: float = _reach_score(here, ahead, life.pickups[i].pos)
		if score < best_score:
			best_score = score
			best = {"what": "pickup", "number": i, "text": "E   Pick up " + str(life.items[life.pickups[i].item].name).to_lower()}
	var l: Lair = session.world.lair
	if l != null and l.has_way_in():
		for i: int in 2:
			if here.distance_to([l.gate, l.arrival][i]) < 4.2 and best.is_empty():
				best = {"what": "gate", "number": i, "text": ["E   Go down to the center of the Earth", "E   Go back up"][i]}
	if best.is_empty() and float(life.stats.get("water", 100.0)) < 99.0 and session.world.near_water(here):
		best = {"what": "drink", "number": 0, "text": "E   Drink"}
	return best


## What feeding this animal would do: a sleeping one, or an awake one while you hold its food.
func _feeding_text(b: Creatures.Beast) -> String:
	var t: Tames = session.tames
	var held: String = player.hands.held()
	var food: String = t.food_for(b.kind, held, session.life.inventory)
	var called: String = str(session.creatures.kinds[b.kind].name)
	if b.state == Creatures.ASLEEP:
		var left: int = ceili(t.sleep_left(b))
		var clock: String = "It sleeps for %d:%02d more" % [left / 60, left % 60]
		if food == "":
			return "The %s eats %s  (%d of %d)\n%s" % [called, t.food_name(b.kind), b.fed, t.need(b, "food"), clock]
		return "E   Feed the %s  (%d of %d)\n%s" % [called, b.fed, t.need(b, "food"), clock]
	if held != "" and food == held:
		return "E   Feed the %s by hand  (trust %d of %d)" % [called, b.trust, t.need(b, "trust")]
	return ""


func _reach_score(here: Vector3, ahead: Vector3, at: Vector3) -> float:
	var away: float = here.distance_to(at)
	if away > 3.6:
		return 1000.0
	var facing: float = (at - player.head()).normalized().dot(ahead)
	return away + (1.0 - facing) * 3.0 if facing > 0.6 or away < 1.6 else 1000.0


func use_target() -> void:
	if not target.is_empty():
		session.life.ask(target.what, target.number)


func _on_died(cause: String) -> void:
	died_at = Time.get_ticks_msec()
	_show_bag(false)
	player.dead = true
	player.flying = false
	hud.show_death(cause)


func _on_woke(at: Vector3) -> void:
	hud.hide_death()
	player.dead = false
	player.pitch = 0.0
	player.place(at + session.world.up_at(at) * 1.5)


func _jump_to_boss() -> void:
	if not Life.test_build() or session.world.lair == null or session.world.in_lair(player.global_position):
		return
	session.life.ask("boss_test")
	var limit: int = Time.get_ticks_msec() + 3000
	while not session.life.inventory.has("claw_spear") and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	if not session.life.inventory.has("claw_spear"):
		return
	if player.hands.bar.find("claw_spear") < 0:
		player.hands.put(0, "claw_spear")
	player.hands.select(player.hands.bar.find("claw_spear"))


func _jump_to_friend() -> void:
	for id: int in session.poses:
		if id != multiplayer.get_unique_id():
			var t: Transform3D = session.poses[id]
			player.place(t.origin + t.basis.y * 0.3)
			return
	hud.say("Nobody else is here yet.", 2.0)


func _on_host_left() -> void:
	player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.say("The host left. Returning to the menu...", 4.0)
	await get_tree().create_timer(3.0).timeout
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	get_tree().reload_current_scene()


## Keeps the sky and sun upright for this player, and shows more of the planet from high up.
func _update_sky() -> void:
	var up: Vector3 = session.world.up_at(player.global_position)
	if not _sky_basis.y.is_equal_approx(up):
		_sky_basis = (PlanetWorld.turn_to(_sky_basis.y.normalized(), up) * _sky_basis).orthonormalized()
		env.sky_rotation = _sky_basis.get_euler()
		sun.global_basis = _sky_basis * _sun_basis
	var high: float = player.altitude()
	var under: bool = player.eye_under
	env.fog_density = 0.055 if under else 0.0006 * clampf(1.0 - (high - 150.0) / 900.0, 0.0, 1.0)
	# No daylight haze inside caves.
	env.fog_light_color = Color(0.05, 0.27, 0.36) if under else HAZE.lerp(Color(0.02, 0.022, 0.026), player.covered)
	env.fog_sky_affect = 1.0 if under else 0.0
	env.fog_aerial_perspective = 0.0 if under else 0.55 * (1.0 - player.covered)
	env.fog_sun_scatter = 0.0 if under else 0.12 * (1.0 - player.covered)
	hud.water_tint.visible = under
	# The sea is one big sheet, so hide it inside caves and tunnels under the land.
	var eye: Vector3 = player.camera.global_position
	session.world.material.set_shader_parameter("deep_view", clampf((session.world.natural_height(eye) - session.world.altitude(eye) - 4.0) / 4.0, 0.0, 1.0))
	session.world.water_mesh.visible = under or session.world.altitude(eye) > minf(0.0, session.world.natural_height(eye) - 1.0)
	var view: int = int(presets[preset].view_distance)
	while high > 200.0 and view < high * 2.5 and view < 24000:
		view *= 2
	if view != _view:
		_view = view
		session.world.terrain.view_distance = view


func _use_hands(delta: float) -> void:
	if player.watching:
		return
	var left: bool = int(player.auto.get("hold", -1)) == DigRules.DIG
	var right: bool = int(player.auto.get("hold", -1)) == DigRules.FILL
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		left = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not hud.wheel.visible
		right = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var hands: Hands = player.hands
	hands.use(delta, left, right)
	hud.ground.text = hands.ground_text
	hud.dig_bar.visible = hands.progress > 0.0
	hud.dig_bar.value = hands.progress
	creature_views.aimed = hands.foe


func _slowest() -> float:
	var worst: float = 0.0
	for i: int in range(maxi(0, frames.size() - 120), frames.size()):
		worst = maxf(worst, frames[i])
	return worst


func _update_avatars(delta: float) -> void:
	var me: int = multiplayer.get_unique_id()
	for id: int in session.poses:
		if id == me:
			continue
		if not avatars.has(id):
			var rig: BodyRig = BodyRig.new()
			rig.world = session.world
			rig.setup(id, bool(session.women.get(id, false)))
			var holder: Node3D = Node3D.new()
			var tag: Label3D = Label3D.new()
			tag.text = session.names.get(id, "Player")
			tag.position.y = 1.45
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.pixel_size = 0.006
			tag.outline_size = 10
			holder.add_child(tag)
			holder.add_child(rig)
			add_child(holder)
			holder.global_transform = session.poses[id]
			avatars[id] = {"node": holder, "rig": rig, "follow": Follower.new()}
		if avatars[id].rig.woman != bool(session.women.get(id, false)):
			avatars[id].rig.setup(id, not avatars[id].rig.woman)
		var node: Node3D = avatars[id].node
		if node.global_position.distance_to(session.poses[id].origin) > 12.0:
			avatars[id].follow.jump(node, session.poses[id])
		avatars[id].follow.move(node, session.poses[id], delta)
		var speed: float = avatars[id].follow.speed
		avatars[id].rig.hold(str(session.life.held.get(id, "")), session.life.items)
		avatars[id].rig.animate(delta, speed, int(session.flags.get(id, 0)), float(session.pitches.get(id, 0.0)))
	for id: int in avatars.keys():
		if not session.poses.has(id):
			avatars[id].node.queue_free()
			avatars.erase(id)
