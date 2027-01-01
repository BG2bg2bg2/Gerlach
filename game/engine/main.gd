class_name Game extends Node3D
## The beach slice: one island, one player, and everything that ties them together.

const GRAPHICS: Array[String] = ["Low", "Medium", "High"]
const AUTOSAVE := 45.0
const BACK_IN := 300.0 ## seconds until another dinosaur takes a dead one's place

var save_dir := "user://world"
var automated := false ## tests and screenshots: leave the mouse and keyboard of whoever uses this PC alone
var new_seed := 0 ## 0 = random

var island: Island
var spawn_at := Vector3.ZERO
var player: Player
var flora: Flora
var grass: Grass
var hud: Hud
var sky: DaySky
var terrain: VoxelLodTerrain
var spade: VoxelTool
var placed: Array[Placed] = []
var clock := 8.0
var day := 1
var bed: Variant = null ## where you wake up, if you have a bed
var done := {} ## goals reached
var homes: Array[Dictionary] = [] ## where each dinosaur belongs
var away := {} ## home number -> seconds until a new one comes
var started := false
var loaded := false
var mouse_speed := 1.0
var graphics := 1
var _crumb := BoxMesh.new() ## one shared piece of dust: a new material for each puff would stutter
var _warm: Placed
var _autosave := 0.0
var _slow := 0.0
var _waiting := 0.0
var _quitting := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	get_tree().auto_accept_quit = false
	Db.load_all()
	Keys.setup()
	for mode: String in ["playtest", "shots", "bench"]:
		if args.has("--" + mode):
			automated = true
			var t: Node = load("res://tests/%s.gd" % mode).new()
			t.set("game", self)
			add_child(t)
			if not t.call("prepare"): # this process only starts others
				return
	player = Player.new()
	flora = Flora.new()
	grass = Grass.new()
	hud = Hud.new()
	sky = DaySky.new()
	terrain = VoxelLodTerrain.new()
	_load_settings()
	add_child(hud)
	hud.setup(self)
	hud.loading("Growing an island...")
	begin()

func begin() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_dir))
	var old := _read_save()
	var s := int(old.get("seed", new_seed if new_seed else randi_range(1, 999999)))
	var made := [null, null]
	var work := func() -> void:
		made[0] = Island.new(s)
		made[1] = made[0].land_image()
	var job := WorkerThreadPool.add_task(work)
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	island = made[0]
	spawn_at = island.spawn()
	hud.loading("Filling the sea...")
	await get_tree().process_frame
	_make_land(made[1])
	flora.setup(self)
	add_child(flora)
	grass.setup(self)
	add_child(grass)
	add_child(player)
	player.setup(self)
	player.position = spawn_at + Vector3.UP * 0.3
	_find_homes()
	if not old.is_empty():
		_restore(old)
	for i in homes.size():
		if not away.has(i):
			_arrive(i)
	set_graphics(graphics)
	_crumb.size = Vector3.ONE * 0.07
	var dust := StandardMaterial3D.new()
	dust.vertex_color_use_as_albedo = true
	dust.vertex_color_is_srgb = true
	_crumb.material = dust
	# draw fire and dust once behind the loading screen, so the first real ones do not stutter
	var ahead := player.eye() - Basis(Vector3.UP, player.yaw).z * 3.0
	_warm = Placed.new().setup("campfire", ahead, 0.0)
	add_child(_warm)
	puff(ahead, Color.WHITE)
	loaded = true
	if player.vitals.dead():
		respawn()
	hud.loading("Waking up...")

func _make_land(shape: Image) -> void:
	var surface := ImageTexture.create_from_image(island.image())
	add_child(sky)
	sky.setup(surface)
	var maker := VoxelGeneratorImage.new()
	maker.image = shape
	maker.channel = VoxelBuffer.CHANNEL_SDF
	maker.height_start = island.low()
	maker.height_range = island.span()
	var store := VoxelStreamSQLite.new()
	store.database_path = ProjectSettings.globalize_path(save_dir + "/land.sqlite")
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://engine/world/land.gdshader")
	paint.set_shader_parameter("surface", surface)
	terrain.generator = maker
	terrain.stream = store
	terrain.mesher = VoxelMesherTransvoxel.new()
	terrain.material = paint
	terrain.mesh_block_size = 32
	terrain.lod_count = 5
	terrain.lod_distance = 48.0
	terrain.view_distance = 800
	terrain.collision_layer = 1
	terrain.collision_mask = 0
	terrain.collision_lod_count = 2
	terrain.voxel_bounds = AABB(Vector3(-512, -64, -512), Vector3(1024, 256, 1024))
	add_child(terrain)
	spade = terrain.get_voxel_tool()
	spade.channel = VoxelBuffer.CHANNEL_SDF

# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	if not loaded:
		return
	if not started:
		_wait_for_ground(dt)
	var cam := get_viewport().get_camera_3d()
	var diving := cam != null and cam.global_position.y < 0.0
	hud.wet(diving)
	sky.tick(dt, clock, diving)
	grass.tick(player.position)
	if started:
		pass_time(dt)
		_autosave += dt
		if _autosave > AUTOSAVE:
			save()
	_slow += dt
	if _slow > 0.5:
		_slow = 0.0
		_settle()

func pass_time(dt: float) -> void:
	clock += dt / Climate.DAY_SECONDS * 24.0
	if clock >= 24.0:
		clock -= 24.0
		day += 1
	flora.tick(dt)
	for i: int in away.keys():
		away[i] -= dt
		if away[i] <= 0.0 and player.position.distance_to(homes[i].at) > 70.0:
			away.erase(i)
			_arrive(i)

## Nobody moves until there is solid ground to stand on.
func _wait_for_ground(dt: float) -> void:
	_waiting += dt
	var p := player.position
	if not ready_at(p):
		return
	var floor_ := floor_under(p + Vector3.UP * 0.8, 70.0)
	if floor_ == Vector3.INF:
		if _waiting > 8.0: # somehow inside or under the land: back to the surface
			player.position = island.on(p.x, p.z) + Vector3.UP * 1.5
			_waiting = 0.0
		return
	if _warm:
		if _waiting < 0.7:
			return
		_warm.queue_free()
		_warm = null
	started = true
	_waiting = 0.0
	hud.loading("")

func floor_under(p: Vector3, far: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * far, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else Vector3.INF

## Things standing on ground that was dug away come down with it.
func _settle() -> void:
	for t in placed:
		if t.position.distance_to(player.position) > 40.0 or not ready_at(t.position):
			continue
		var f := floor_under(t.position + Vector3.UP * 0.5, 60.0)
		if f == Vector3.INF:
			continue
		if t.kind == "pack":
			f.y = maxf(f.y, -0.3) # packs float
		if f.y < t.position.y - 0.12:
			if bed is Vector3 and t.kind == "bed" and t.position.distance_to(bed) < 0.5:
				bed = f
			t.position = f

# ---------------------------------------------------------------- questions others ask

func busy() -> bool:
	return not started or hud.menu != ""

func is_night() -> bool:
	return Climate.night(clock)

func air(p: Vector3) -> float:
	return Climate.air(clock, p.y)

func fire_near(p: Vector3, far: float) -> bool:
	for t in placed:
		if t.kind == "campfire" and t.position.distance_to(p) < far:
			return true
	return false

func ready_at(p: Vector3) -> bool:
	return terrain.is_area_meshed(AABB(p - Vector3(1, 2, 1), Vector3(2, 4, 2)), 0)

# ---------------------------------------------------------------- telling the player

func say(text: String) -> void:
	hud.message(text)

func gain(bag: Bag, id: String, n: int) -> void:
	if n <= 0:
		return
	bag.add(id, n)
	hud.gained(id, n)
	if not done.has("gather"):
		if bag.can_craft(Db.recipes.pick):
			reach("gather")

func reach(goal: String) -> void:
	if not done.has(goal):
		done[goal] = true
		hud.goals_changed()

func puff(at: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.mesh = _crumb
	p.color = color
	p.amount = 10
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)

# ---------------------------------------------------------------- the ground

func _editable(at: Vector3, radius: float) -> bool:
	var r := Vector3.ONE * (radius + 2.0)
	return spade.is_area_editable(AABB(at - r, r * 2.0))

func dig(at: Vector3, radius: float, hard: bool, bag: Bag) -> bool:
	var what := island.ground(at)
	if not hard and (what == "stone" or what == "ore"):
		say("Too hard for bare hands. Make a Stone Pick.")
		return false
	if at.y < -50.0:
		say("You cannot dig any deeper.")
		return false
	if not _editable(at, radius):
		return false
	spade.mode = VoxelTool.MODE_REMOVE
	spade.do_sphere(at, radius)
	gain(bag, what, Ground.gives(radius))
	flora.loosen(at, radius, bag)
	grass.mark(at, radius)
	puff(at, {"sand": Color("e0c98e"), "dirt": Color("6d4a2e"), "stone": Color("8d9096"), "ore": Color("e58b3a")}[what])
	return true

func fill(at: Vector3, radius: float) -> bool:
	for t in placed:
		if t.position.distance_to(at) < radius + 0.9:
			say("Something is in the way.")
			return false
	if not _editable(at, radius):
		return false
	spade.mode = VoxelTool.MODE_ADD
	spade.do_sphere(at, radius)
	grass.mark(at, radius)
	return true

# ---------------------------------------------------------------- things you make

func craft(id: String) -> bool:
	if not player.bag.craft(Db.recipes[id], id):
		say("You do not have enough for that yet.")
		return false
	say("You made a %s. Press %d to hold it." % [Db.items[id].name, Player.HOTBAR.find(id) + 1])
	reach("gather")
	if id == "pick" or id == "spear":
		reach(id)
	return true

func put(kind: String, at: Vector3, yaw: float) -> Placed:
	var t := Placed.new().setup(kind, at, yaw)
	add_child(t)
	placed.append(t)
	if kind != "pack":
		grass.mark(at, 0.6) # flattened, so nothing grows through it
	if kind == "bed":
		bed = at
		say("You will wake up here from now on.")
		reach("bed")
	elif kind == "campfire":
		reach("campfire")
	return t

func touch(t: Placed) -> void:
	match t.kind:
		"campfire":
			var n := player.bag.count("raw_meat")
			if n < 1:
				say("You have no raw meat to cook.")
			elif player.bag.take("raw_meat", n):
				gain(player.bag, "cooked_meat", n)
				reach("cook")
		"bed":
			bed = t.position
			if not is_night():
				say("You will wake up here. You can sleep when it gets dark.")
				return
			var wait := Climate.until_morning(clock)
			if clock > Climate.MORNING:
				day += 1
			clock = Climate.MORNING
			player.vitals.sleep(wait)
			flora.tick(wait)
			for i: int in away:
				away[i] -= wait
			hud.blink()
			say("You slept until morning.")
			save()
		"pack":
			for id: String in t.bag.items:
				hud.gained(id, t.bag.items[id])
			t.bag.pour_into(player.bag)
			placed.erase(t)
			t.queue_free()
			say("You have your things back.")

# ---------------------------------------------------------------- dinosaurs

func _find_homes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = island.world_seed + 55
	for kind: String in Db.creatures:
		var info: Dictionary = Db.creatures[kind]
		var n := 0
		for tries in 6000:
			if n >= int(info.count):
				break
			var close: bool = not info.hunts and n < 3 # a few gentle ones near the beach
			var p := island.on(rng.randf_range(-300, 300), rng.randf_range(-300, 300))
			if close:
				p = island.on(spawn_at.x + rng.randf_range(-60, 60), spawn_at.z - rng.randf_range(15, 75))
			var gap := p.distance_to(spawn_at)
			if p.y < 2.0 or p.y > 40.0 or island.steep(p.x, p.z) > 0.5 or gap < (130.0 if info.hunts else 18.0):
				continue
			homes.append({"kind": kind, "at": p})
			n += 1

func _arrive(i: int) -> void:
	var d := Dino.new().setup(self, homes[i].kind, homes[i].at)
	d.set_meta("home", i)
	add_child(d)

func on_kill(d: Dino) -> void:
	away[d.get_meta("home")] = BACK_IN
	say("%s down. Press E on it to cut meat and hide." % d.info.name)

## The body is gone. Its replacement is already on the way (see on_kill).
func dino_gone(_d: Dino) -> void:
	pass

# ---------------------------------------------------------------- dying

func on_death() -> void:
	if hud.menu == "dead":
		return
	var at := player.position
	if not player.bag.items.is_empty():
		var f := floor_under(at + Vector3.UP * 0.5, 80.0)
		if f != Vector3.INF:
			at = f
		at.y = maxf(at.y, -0.3) if at.y < 0.0 and island.height(at.x, at.z) < 0.0 else at.y
		var pack := put("pack", at, player.yaw)
		player.bag.pour_into(pack.bag)
	player.hold("hands")
	hud.died(player.last_hurt)
	save()

func respawn() -> void:
	player.vitals = Vitals.new()
	player.last_hurt = ""
	player.velocity = Vector3.ZERO
	player.fall = 0.0
	player.position = (bed if bed is Vector3 else spawn_at) + Vector3.UP * 0.5
	started = false
	_waiting = 0.0
	hud.open("")
	hud.loading("Waking up...")

# ---------------------------------------------------------------- saving

func save() -> void:
	if not loaded:
		return
	_autosave = 0.0
	var things := []
	for t in placed:
		things.append({"kind": t.kind, "at": _list(t.position), "yaw": t.rotation.y, "bag": t.bag.items})
	var dug := []
	for c: Vector2i in grass.dug:
		dug.append_array([c.x, c.y])
	var gone := {}
	for i: int in away:
		gone[str(i)] = away[i]
	var d := {
		"version": 1, "seed": island.world_seed, "clock": clock, "day": day,
		"player": {"at": _list(player.position), "yaw": player.yaw, "pitch": player.pitch, "held": player.held, "third": player.third},
		"bag": player.bag.items, "vitals": player.vitals.save(), "bed": _list(bed) if bed is Vector3 else [],
		"placed": things, "flora": flora.save(), "dug": dug, "away": gone, "goals": done.keys(),
	}
	# write beside the old file first, so a crash half way never loses the old save
	var path := save_dir + "/world.json"
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(d, " ", true, true)):
		say("Could not save the game. Is the disk full?")
		return
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".old")
	DirAccess.rename_absolute(path + ".new", path)
	terrain.save_modified_blocks()

func save_and_quit() -> void:
	if _quitting:
		return
	_quitting = true
	if loaded:
		hud.loading("Saving...")
		save()
		var t := terrain.save_modified_blocks()
		var until := Time.get_ticks_msec() + 15000
		while not t.is_complete() and not t.is_aborted() and Time.get_ticks_msec() < until:
			await get_tree().process_frame
		terrain.stream.flush()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_and_quit()

func _list(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _read_save() -> Dictionary:
	var path := save_dir + "/world.json"
	for p: String in [path, path + ".old"]:
		if FileAccess.file_exists(p):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary and d.has("seed"):
				return d
	return {}

func _restore(d: Dictionary) -> void:
	clock = d.clock
	day = int(d.day)
	player.position = _vec(d.player.at) + Vector3.UP * 0.05
	player.yaw = d.player.yaw
	player.pitch = d.player.pitch
	player.third = d.player.third
	player.bag = Bag.new(d.bag)
	player.vitals.restore(d.vitals)
	player.hold(d.player.held)
	player.look_again()
	for t: Dictionary in d.placed:
		var p := Placed.new().setup(t.kind, _vec(t.at), t.yaw)
		p.bag = Bag.new(t.bag)
		add_child(p)
		placed.append(p)
	bed = _vec(d.bed) if d.bed.size() == 3 else null
	flora.restore(d.flora)
	for i in range(0, d.dug.size(), 2):
		grass.dug[Vector2i(int(d.dug[i]), int(d.dug[i + 1]))] = true
	for k: String in d.away:
		away[int(k)] = float(d.away[k])
	for g: String in d.goals:
		done[g] = true
	hud.goals_changed()

# ---------------------------------------------------------------- settings

func _load_settings() -> void:
	var weak := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	graphics = 0 if weak else 1
	var c := ConfigFile.new()
	if not automated and c.load("user://settings.cfg") == OK:
		graphics = clampi(int(c.get_value("game", "graphics", graphics)), 0, 2)
		mouse_speed = clampf(float(c.get_value("game", "mouse_speed", 1.0)), 0.2, 3.0)

func save_settings() -> void:
	if automated:
		return
	var c := ConfigFile.new()
	c.set_value("game", "graphics", graphics)
	c.set_value("game", "mouse_speed", mouse_speed)
	c.save("user://settings.cfg")

func set_graphics(level: int) -> void:
	graphics = level
	var v := get_viewport()
	v.scaling_3d_scale = [0.85, 1.0, 1.0][level]
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]
	sky.light.shadow_enabled = true
	sky.light.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][level]
	sky.light.directional_shadow_max_distance = [35.0, 90.0, 160.0][level]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level], true)
	grass.reach = [16.0, 26.0, 38.0][level]
	flora.see([0.55, 0.8, 1.2][level])
	save_settings()
