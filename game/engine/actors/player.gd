class_name Player extends CharacterBody3D
## You: walking, swimming, digging, gathering, fighting and building.

const WALK := 4.4
const RUN := 7.4
const SWIM := 3.2
const JUMP := 6.2
const HOTBAR: Array[String] = ["hands", "pick", "spear", "campfire", "bed"]
const HANDS := {"name": "Bare Hands", "damage": 6, "gather": 1, "dig": 0.75}

var game: Game
var bag := Bag.new()
var vitals := Vitals.new()
var held := "hands"
var third := false
var crouching := false
var swimming := false
var pitch := 0.0
var yaw := 0.0
var cooldown := 0.0
var swing := 0.0
var walk := 0.0
var turn := 0 ## how the thing you are placing is turned (Q)
var last_hurt := ""
var fall := 0.0

var cam := Camera3D.new()
var arm := SpringArm3D.new()
var body: Node3D
var hand: MeshInstance3D
var body_hand: MeshInstance3D
var ghost: MeshInstance3D
var _good := StandardMaterial3D.new()
var _shape := CapsuleShape3D.new()
var _col := CollisionShape3D.new()

func setup(g: Game) -> void:
	game = g
	collision_layer = 8
	collision_mask = 1 | 2 | 16
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	_shape.radius = 0.34
	_shape.height = 1.8
	_col.shape = _shape
	_col.position.y = 0.9
	add_child(_col)
	body = Bodies.make("human")
	add_child(body)
	body_hand = MeshInstance3D.new()
	body_hand.position = Vector3(0, -0.29, -0.02)
	body_hand.rotation.x = -PI * 0.5
	body.get_node("armR/fore").add_child(body_hand)
	arm.collision_mask = 1 | 2
	arm.margin = 0.25
	add_child(arm)
	arm.add_child(cam)
	cam.fov = 72.0
	cam.near = 0.05
	cam.far = 1400.0
	hand = MeshInstance3D.new()
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(hand)
	var viewer := VoxelViewer.new()
	viewer.view_distance = 700
	add_child(viewer)
	ghost = MeshInstance3D.new()
	ghost.top_level = true
	ghost.visible = false
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_good.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_good.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost.material_override = _good
	add_child(ghost)
	hold("hands")
	look_again()

func tool() -> Dictionary:
	return HANDS if held == "hands" else Db.items[held]

func hold(id: String) -> void:
	if id != "hands" and bag.count(id) < 1:
		game.say("You have no %s yet. Press Tab to craft one." % Db.items[id].name)
		return
	held = id
	turn = 0
	var m: ArrayMesh = null if id == "hands" else Models.item(id)
	hand.mesh = m
	body_hand.mesh = m
	var big: bool = id == "campfire" or id == "bed"
	hand.scale = Vector3.ONE * (0.25 if big else 1.0)
	body_hand.scale = Vector3.ONE * (0.3 if big else 1.0)
	ghost.mesh = m if big else null

func look_again() -> void:
	arm.spring_length = 3.4 if third else 0.0
	body.visible = third
	hand.visible = not third

func _unhandled_input(e: InputEvent) -> void:
	if game.busy():
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.0024 * game.mouse_speed
		pitch = clampf(pitch - e.relative.y * 0.0024 * game.mouse_speed, -1.5, 1.5)

func hurt(n: float, why: String) -> void:
	if vitals.dead():
		return
	vitals.hurt(n)
	last_hurt = why
	game.hud.flash()
	if vitals.dead():
		game.on_death()

func eye() -> Vector3:
	return position + Vector3.UP * (1.05 if crouching else 1.66)

func _physics_process(dt: float) -> void:
	if not game.started:
		return
	_look(dt)
	if vitals.dead():
		velocity = Vector3(0, velocity.y - 18.0 * dt, 0)
		move_and_slide()
		return
	var busy := game.busy()
	var stick := Vector2.ZERO if busy else Input.get_vector("left", "right", "ahead", "back")
	var flat := Basis(Vector3.UP, yaw) * Vector3(stick.x, 0, stick.y)
	swimming = position.y < -1.15
	_crouch(not busy and Input.is_action_pressed("crouch") and not swimming)
	var running := not busy and Input.is_action_pressed("run") and stick.length() > 0.3 and not vitals.winded and not crouching
	if swimming:
		var way := (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)) * Vector3(stick.x, 0, stick.y)
		var rise := 0.0 if busy else Input.get_action_strength("jump") - Input.get_action_strength("crouch")
		var goal := way * SWIM * (1.6 if running else 1.0) + Vector3.UP * rise * 2.6
		if rise == 0.0 and stick == Vector2.ZERO:
			goal.y = clampf((-1.35 - position.y) * 2.0, 0.0, 1.8)
		velocity = velocity.move_toward(goal, 9.0 * dt)
		if position.y > -1.3 and velocity.y > 0.0 and not is_on_wall():
			velocity.y = minf(velocity.y, 0.6)
		elif is_on_wall() and rise > 0.0:
			velocity.y = 5.0 # climb out onto the shore
		fall = 0.0
	else:
		var speed := RUN if running else (2.0 if crouching else WALK)
		if position.y < -0.4:
			speed *= 0.6
		var grip := 40.0 if is_on_floor() else 9.0
		velocity.x = move_toward(velocity.x, flat.x * speed, grip * dt)
		velocity.z = move_toward(velocity.z, flat.z * speed, grip * dt)
		velocity.y = maxf(velocity.y - 18.0 * dt, -45.0)
		if is_on_floor() and not busy and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP
		fall = minf(fall, velocity.y)
	move_and_slide()
	if is_on_floor():
		if fall < -14.0:
			hurt((-fall - 14.0) * 6.0, "You fell too far.")
		fall = 0.0
	if vitals.dead():
		return
	_stay_in_world(dt)
	vitals.tick(dt, game.air(position), game.fire_near(position, 6.0), running)
	if vitals.dead():
		if vitals.cold:
			last_hurt = "The cold got you. A campfire keeps you warm."
		elif vitals.water <= 0.0:
			last_hurt = "You died of thirst. Press E at water to drink."
		else:
			last_hurt = "You starved. Berries and cooked meat keep you going."
		game.on_death()
		return
	var real := Vector2(velocity.x, velocity.z).length()
	walk += real * dt * 2.1
	cooldown -= dt
	swing = maxf(swing - dt / 0.38, 0.0)
	Bodies.pose(body, walk, clampf(real / RUN, 0.0, 1.0), 1.0 - swing if swing > 0.0 else 0.0, 0.0)
	_place_ghost()
	if not busy:
		_hands()

func _stay_in_world(dt: float) -> void:
	var out := Vector2(position.x, position.z)
	if out.length() > 470.0:
		velocity -= Vector3(out.x, 0, out.y).normalized() * 14.0 * dt
		game.say("The current pushes you back.")
	if position.y < -58.0:
		position = game.island.on(position.x, position.z) + Vector3.UP * 2.0
		velocity = Vector3.ZERO

func _crouch(on: bool) -> void:
	if on == crouching:
		return
	if not on: # is there room to stand up?
		var q := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 1.0, position + Vector3.UP * 1.95, 1 | 2 | 16)
		if get_world_3d().direct_space_state.intersect_ray(q):
			return
	crouching = on
	_shape.height = 1.15 if on else 1.8
	_col.position.y = _shape.height * 0.5

func _look(dt: float) -> void:
	arm.position = arm.position.lerp(Vector3(0.45 if third else 0.0, 1.05 if crouching else 1.66, 0), minf(1.0, dt * 14.0))
	arm.rotation = Vector3(pitch, yaw, 0)
	body.rotation.y = yaw
	var s := sin((1.0 - swing) * PI) if swing > 0.0 else 0.0
	var bob := sin(walk) * 0.012
	match held:
		"spear":
			hand.position = Vector3(0.28, -0.26 + bob, -0.45 - s * 0.7)
			hand.rotation = Vector3(-PI * 0.46, 0.06, 0)
		"pick":
			hand.position = Vector3(0.32, -0.26 + bob, -0.62 - s * 0.12)
			hand.rotation = Vector3(-0.15 - s * 1.25, 0.25, -0.1)
		_:
			hand.position = Vector3(0.36, -0.34 + bob, -0.75)
			hand.rotation = Vector3(0.1, 0.5, 0)

## What the crosshair is on.
func aim(mask: int, extra := 0.0) -> Dictionary:
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var reach := float(tool().get("reach", 3.1)) + extra + (from.distance_to(eye()) if third else 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)

func _hands() -> void:
	for i in HOTBAR.size():
		if Input.is_action_just_pressed("slot%d" % (i + 1)):
			hold(HOTBAR[i])
	if Input.is_action_just_pressed("eat"):
		eat_best()
	if Input.is_action_just_pressed("turn") and ghost.mesh:
		turn = (turn + 1) % 8
	if Input.is_action_just_pressed("camera"):
		third = not third
		look_again()
	if Input.is_action_just_pressed("touch"):
		touch()
	if Input.is_action_pressed("use") and cooldown <= 0.0:
		use()
	if Input.is_action_pressed("fill") and cooldown <= 0.0:
		fill()

func eat(id: String) -> void:
	if Db.items[id].has("food") and bag.take(id, 1):
		vitals.eat(Db.items[id])
		last_hurt = "Raw meat is a bad last meal."
		game.say("You eat: %s." % Db.items[id].name)
		if vitals.dead():
			game.on_death()

func eat_best() -> void:
	for id: String in ["cooked_meat", "berry", "raw_meat"]:
		if bag.count(id) > 0:
			eat(id)
			return
	game.say("You have nothing to eat. Bushes have berries.")

func use() -> void:
	if ghost.mesh:
		_put_down()
		return
	cooldown = 0.5
	swing = 1.0
	var t := tool()
	var hit := aim(1 | 2 | 4 | 16 | 32)
	if hit.is_empty():
		return
	var c: Object = hit.collider
	if c is Dino:
		if c.state == Dino.DEAD:
			c.harvest(bag)
		else:
			c.hurt(float(t.damage))
			game.puff(hit.position, Color("b3372d"))
	elif c.has_meta("flora"):
		if game.flora.gather(c.get_meta("flora"), t, bag):
			game.puff(hit.position, Color("c9a873"))
	elif c is Placed:
		pass
	elif t.has("dig"):
		game.dig(hit.position - hit.normal * 0.25, float(t.dig), t.get("hard", false), bag)

func fill() -> void:
	cooldown = 0.35
	if held != "hands" and held != "pick":
		return
	var hit := aim(1)
	if hit.is_empty():
		return
	var at: Vector3 = hit.position + hit.normal * 0.35
	if at.distance_to(position + Vector3.UP * 0.9) < 1.75 and at.y > position.y + 0.1:
		game.say("You are standing too close.")
		return
	for id: String in ["dirt", "sand", "stone"]:
		if bag.count(id) >= 3:
			if game.fill(at, 0.95):
				bag.take(id, 3)
				swing = 1.0
			return
	game.say("Dig up some dirt or sand first.")

func _place_ghost() -> void:
	ghost.visible = false
	if ghost.mesh == null or game.busy():
		return
	var hit := aim(1, 1.5)
	if hit.is_empty():
		return
	ghost.visible = true
	ghost.global_transform = Transform3D(Basis(Vector3.UP, yaw + turn * TAU / 8.0), hit.position)
	_good.albedo_color = Color(0.3, 1.0, 0.4, 0.5) if _why_not(hit) == "" else Color(1.0, 0.25, 0.2, 0.5)

func _why_not(hit: Dictionary) -> String:
	if hit.is_empty():
		return "Point at the ground."
	if hit.normal.y < 0.82:
		return "The ground is too steep."
	if hit.position.y < 0.15:
		return "It is too wet here."
	for p in game.placed:
		if p.position.distance_to(hit.position) < 1.7:
			return "Too close to something else."
	return ""

func _put_down() -> void:
	cooldown = 0.5
	var hit := aim(1, 1.5)
	var why := _why_not(hit)
	if why != "":
		game.say(why)
		return
	if bag.take(held, 1):
		game.put(held, hit.position, yaw + turn * TAU / 8.0)
		if bag.count(held) < 1:
			hold("hands")

## What E would do right now ("" = nothing).
func prompt() -> String:
	var hit := aim(1 | 2 | 4 | 16 | 32)
	if hit:
		var c: Object = hit.collider
		if c is Dino:
			return "E  Cut meat and hide" if c.state == Dino.DEAD and c.meat > 0 else String(c.info.name)
		if c is Placed:
			match c.kind:
				"campfire": return "E  Cook meat (%d raw)" % bag.count("raw_meat")
				"bed": return "E  Sleep until morning" if game.is_night() else "Leaf Bed: you wake up here"
				"pack": return "E  Take your things back"
		if c.has_meta("flora"):
			var k: String = game.flora.kinds[c.get_meta("flora")]
			if k == "bush" or k == "pebble":
				return "E  Pick up" if k == "pebble" else "E  Pick fiber and berries"
			return "%s: hit it%s" % [Db.nodes[k].name, " with a Stone Pick" if Db.nodes[k].get("needs_pick", false) else ""]
	if _at_water(hit):
		return "E  Drink"
	return ""

func _at_water(hit: Dictionary) -> bool:
	if swimming:
		return true
	var from := cam.global_position
	var dir := -cam.global_basis.z
	if dir.y > -0.05 or from.y < 0.0:
		return false
	var d := from.y / -dir.y
	return d < 4.5 + (3.4 if third else 0.0) and (hit.is_empty() or hit.position.y < 0.0)

func touch() -> void:
	var hit := aim(1 | 2 | 4 | 16 | 32)
	if hit:
		var c: Object = hit.collider
		if c is Dino:
			c.harvest(bag)
			return
		if c is Placed:
			game.touch(c)
			return
		if c.has_meta("flora"):
			var i: int = c.get_meta("flora")
			if game.flora.kinds[i] == "bush" or game.flora.kinds[i] == "pebble":
				game.flora.gather(i, tool(), bag)
			return
	if _at_water(hit):
		vitals.water = minf(vitals.water + 25.0, 100.0)
		game.say("You drink.")
