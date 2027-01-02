class_name Player
extends CharacterBody3D
## The player on this computer: walking, running, jumping, crouching, swimming and both cameras.
## Works at any angle, because down is always toward the middle of the planet.

const WALK: float = 5.0
const RUN: float = 9.0
const SNEAK: float = 2.4
const CRAWL: float = 1.3
const SWIM: float = 3.0
const SWIM_FAST: float = 4.8
const FLY: float = 40.0
const JUMP: float = 7.0
const GRAVITY: float = 18.0
const FALL_LIMIT: float = 55.0
const TALL: float = 1.8
const LOW: float = 1.1
const FLAT: float = 0.8            # lying down
const EYE: float = 0.7
const EYE_LOW: float = 0.0
const EYE_FLAT: float = -0.45
const NEAREST: float = 1.8         # camera distances in third person
const FURTHEST: float = 8.0
const CHEST: float = 0.25          # swimming starts when water reaches here
const FLOAT_AT: float = -0.45      # height of the body's middle when floating
const FLAG_FLYING: int = 1
const FLAG_CROUCH: int = 2
const FLAG_SWIM: int = 4
const FLAG_AIR: int = 8
const FLAG_DEAD: int = 16
const FLAG_WORK: int = 32           # swinging or digging
const FLAG_AIM: int = 64            # pulling back to throw
const FLAG_LIE: int = 128

var session: Session
var camera: Camera3D
var body: BodyRig
var hands: Hands
var view_item: Node3D               # the held item in first person
var active: bool = false
var flying: bool = false
var crouching: bool = false
var lying: bool = false
var wants_flat: bool = false       # X was pressed
var height: float = TALL
var swimming: bool = false
var eye_under: bool = false
var third_person: bool = false
var camera_distance: float = 3.4
var dead: bool = false
var watching: bool = false         # a scene plays: no controls, and the body is filmed from outside
var tired: bool = false
var pitch: float = 0.0
var yaw_input: float = 0.0
var wanted_brush: float = 1.5      # hole size picked with the mouse wheel
var max_brush: float = 1.5         # largest hole for the tool in use
var brush: float:
	get: return minf(wanted_brush, max_brush)
var reach: float = 6.0
var mouse_speed: float = 0.0022
var marker: MeshInstance3D
var marker_on: bool = false        # aiming at ground within reach
var show_marker: bool = true
var auto: Dictionary = {}          # used by automatic tests
var rescues: int = 0
var settled: bool = false          # false until solid ground is found after appearing somewhere
var covered: float = 0.0           # 0 = open sky, 1 = underground
var lamp: OmniLight3D
var _capsule: CapsuleShape3D
var _shape: CollisionShape3D
var _eye: float = EYE
var _back: float = 0.0             # how far behind the head the camera is now
var _hold: float = 0.0
var _not_ready: float = 0.0
var _buried: int = 0
var _trail: Array[Vector3] = []    # recent places where the body was in the open
var _safe_time: int = 0
var _held_up: bool = false
var held_frames: int = 0           # how often the ground was not solid yet
var caught: int = 0                # how often the safety net was needed
var _since_floor: float = 0.0
var _pose_timer: float = 0.0


func _ready() -> void:
	_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.4
	_capsule.height = TALL
	_shape.shape = _capsule
	add_child(_shape)
	collision_mask = 1 | 2 | BuildingViews.LAYER  # ground, tree trunks and buildings
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.4
	body = BodyRig.new()
	body.world = session.world
	body.setup(1, session.my_woman)
	add_child(body)
	camera = Camera3D.new()
	camera.position = Vector3(0, EYE, 0)
	camera.near = 0.08
	camera.far = 60000.0
	camera.fov = 75.0
	add_child(camera)
	view_item = Node3D.new()
	camera.add_child(view_item)
	hands = Hands.new()
	add_child(hands)
	hands.setup(session, self)
	var viewer: VoxelViewer = VoxelViewer.new()
	viewer.view_distance = 32768
	add_child(viewer)
	lamp = OmniLight3D.new()
	lamp.omni_range = 24.0
	lamp.omni_attenuation = 0.55
	lamp.light_specular = 0.1
	lamp.light_color = Color(1.0, 0.86, 0.66)
	lamp.position = Vector3(0.3, 0.5, 0)
	lamp.light_energy = 0.0
	add_child(lamp)
	marker = MeshInstance3D.new()
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	marker.mesh = ball
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.75, 0.2, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = mat
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.top_level = true
	add_child(marker)


func look(delta: Vector2) -> void:
	yaw_input -= delta.x * mouse_speed
	pitch = clampf(pitch - delta.y * mouse_speed, -1.5, 1.5)


func up_now() -> Vector3:
	return session.world.up_at(global_position)


func head() -> Vector3:
	return global_position + global_basis.y * _eye


## What the crosshair points at, within reach of the head in either camera.
func aim() -> Dictionary:
	var ahead: Vector3 = -camera.global_basis.z
	var from: Vector3 = camera.global_position + ahead * maxf(0.0, (head() - camera.global_position).dot(ahead))
	var hit: Dictionary = _ray(from, from + ahead * reach)
	if not hit.is_empty() and head().distance_to(hit.position) > reach:
		return {}
	return hit


func use_tool(kind: int) -> void:
	var hit: Dictionary = aim()
	if not hit.is_empty() and not dead:
		session.ask_dig(tool_op(kind, hit.position))


## The dig or fill the player would make here.
func tool_op(kind: int, at: Vector3) -> PackedInt32Array:
	var ground: int = 2
	if kind == DigRules.FILL:
		ground = maxi(1, session.life.fill_choice(hands.held(), session.life.inventory))
	return DigRules.make_op(kind, at, brush, ground)


func doing() -> int:
	return (FLAG_FLYING if flying else 0) | (FLAG_CROUCH if crouching else 0) | (FLAG_SWIM if swimming else 0) \
		| (FLAG_AIR if _since_floor > 0.25 else 0) | (FLAG_DEAD if dead else 0) | (FLAG_WORK if hands.busy else 0) | (FLAG_AIM if hands.pull > 0.0 else 0) \
		| (FLAG_LIE if lying else 0)


func altitude() -> float:
	return session.world.altitude(global_position)


func _physics_process(delta: float) -> void:
	if not active:
		return
	var up: Vector3 = up_now()
	global_basis = (PlanetWorld.turn_to(global_basis.y.normalized(), up) * global_basis).orthonormalized()
	if not dead:
		global_basis = (Basis(up, yaw_input) * global_basis).orthonormalized()
	yaw_input = 0.0
	up_direction = up
	var keys: Dictionary = _read_keys()
	if flying:
		_fly(delta, up, keys)
	elif not settled:
		_wait_for_ground(delta, up)
	elif _ground_ready(delta):
		swimming = session.world.is_water(global_position + up * CHEST)
		floor_snap_length = 0.0 if swimming else 0.4
		if swimming or dead:
			wants_flat = false
		_set_height(TALL if swimming else (FLAT if wants_flat else (LOW if keys.low else TALL)), up)
		if swimming:
			_swim(delta, up, keys)
		else:
			_walk(delta, up, keys)
		_keep_out_of_bodies(delta, up)
		if altitude() > 3000.0 or altitude() < (-220.0 if session.world.kind == "flat" else -1500.0) and not session.world.in_lair(global_position):
			rescue()
		_check_buried()
	_check_cover(delta, up)
	_place_camera(delta)
	var film: Camera3D = get_viewport().get_camera_3d() if watching else camera
	eye_under = session.world.is_water(film.global_position)
	var hit: Dictionary = aim()
	marker_on = not hit.is_empty() and not dead
	marker.visible = marker_on and show_marker and not watching
	if marker_on:
		marker.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * brush), hit.position)
	body.visible = third_person or dead or (watching and film.global_position.distance_to(head()) > 1.0)
	body.hold(hands.held(), session.life.items)
	body.animate(delta, velocity.length(), doing(), pitch)
	_show_view_item(delta)
	_pose_timer += delta
	if _pose_timer >= 0.05:
		_pose_timer = 0.0
		session.send_pose(global_transform, doing(), pitch)


var _shown_item: String = "?"
var _swing: float = 0.0
var _sway: float = 0.0


## The held item in front of the camera, with a stab for spears and a chop for everything else.
func _show_view_item(delta: float) -> void:
	var item: String = hands.held()
	if item != _shown_item:
		_shown_item = item
		for old: Node in view_item.get_children():
			old.queue_free()
		if item != "":
			view_item.add_child(ItemModels.held(item, Color(str(session.life.items[item].color))))
	view_item.visible = not third_person and not dead and not watching
	_swing = _swing + delta * 7.5 if hands.busy else move_toward(_swing, 0.0, delta * 20.0)
	_sway += delta * velocity.length()
	var push: float = absf(sin(_swing)) if hands.busy else 0.0
	var bob: Vector3 = Vector3(sin(_sway * 0.9) * 0.012, -absf(cos(_sway * 0.9)) * 0.014, 0)
	if session.creatures.weapons.get(item, {}).get("only_attacks", false):
		# Held well back, so that it does not fill the view. Its real reach is in data/weapons.json.
		var pull: float = hands.pull
		view_item.position = Vector3(0.3, -0.3 + pull * 0.16, 0.29 - push * 0.45 + pull * 0.4) + bob
		view_item.rotation = Vector3(-1.42 - pull * 0.06, 0.1, 0)
	else:
		view_item.position = Vector3(0.34, -0.34, -0.62) + bob
		view_item.rotation = Vector3(-0.35 - push * 1.0, -0.15, 0)


func _read_keys() -> Dictionary:
	var k: Dictionary = {"dir": Vector2.ZERO, "fast": false, "jump": false, "low": false}
	if dead or watching:
		return k
	if not auto.is_empty():
		k.merge(auto, true)
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var x: float = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		var y: float = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		k.dir = Vector2(x, y).limit_length(1.0)
		k.fast = Input.is_physical_key_pressed(KEY_SHIFT)
		k.jump = Input.is_physical_key_pressed(KEY_SPACE)
		k.low = Input.is_physical_key_pressed(KEY_C)
	# Once worn out, rest a little before running again.
	var stamina: float = float(session.life.stats.get("stamina", 100.0))
	if stamina < 1.0:
		tired = true
	elif stamina > 20.0:
		tired = false
	if tired and not flying:
		k.fast = false
	return k


func _fly(delta: float, up: Vector3, keys: Dictionary) -> void:
	var move: Vector3 = Basis(global_basis.x, pitch) * global_basis * Vector3(keys.dir.x, 0, keys.dir.y)
	if keys.jump:
		move += up
	if keys.low:
		move -= up
	global_position += move * FLY * (1.0 + maxf(altitude(), 0.0) / 120.0) * (3.0 if keys.fast else 1.0) * delta
	velocity = Vector3.ZERO
	swimming = false


func _walk(delta: float, up: Vector3, keys: Dictionary) -> void:
	var fall: float = velocity.dot(up)
	var speed: float = CRAWL if lying else (SNEAK if crouching else (RUN if keys.fast else WALK))
	var wish: Vector3 = global_basis * Vector3(keys.dir.x, 0, keys.dir.y) * speed
	var on_floor: bool = grounded()
	var flat: Vector3 = (velocity - up * fall).lerp(wish, clampf(delta * (12.0 if on_floor else 3.0), 0.0, 1.0))
	if on_floor:
		fall = JUMP if keys.jump and height == TALL else minf(fall, 0.0)
	else:
		fall = maxf(fall - GRAVITY * delta, -FALL_LIMIT)
	velocity = flat + up * fall
	var before: Vector3 = global_position
	move_and_slide()
	_hold_on_ground(up)
	if grounded() and not on_floor:
		session.life.report_landing(-fall)
	_since_floor = 0.0 if grounded() else _since_floor + delta
	if _since_floor < 0.25 and not keys.jump:
		_step_over(wish, before, delta, up)


## Big animals are solid: they push players aside.
func _keep_out_of_bodies(delta: float, up: Vector3) -> void:
	for b: Creatures.Beast in session.creatures.beasts.values():
		if not session.creatures.kinds[b.kind].has("parts") or b.state == Creatures.DEAD or b.pos.distance_to(global_position) > 12.0:
			continue
		for part: Array in session.creatures.part_places(b):
			# The closest place on the line from feet to head.
			var to: Vector3 = part[0] - global_position
			var off: Vector3 = global_position + up * clampf(to.dot(up), -0.5, 0.5) - part[0]
			var deep: float = float(part[1]) + 0.4 - off.length()
			if deep > 0.0:
				var way: Vector3 = (off - up * off.dot(up))
				way = way.normalized() if way.length() > 0.05 else b.dir.cross(up)
				move_and_collide(way * minf(deep, delta * 9.0))


func grounded() -> bool:
	return is_on_floor() or _held_up


## Ground that was just loaded can be visible before it is solid. The world knows where it really is,
## so hold the player on it until the physics engine catches up.
func _hold_on_ground(up: Vector3) -> void:
	var was_held: bool = _held_up
	_held_up = false
	if is_on_floor() or velocity.dot(up) > 0.5:
		return
	var ground: Vector3 = session.world.ground_under(global_position, 0.0, 0.9)
	if ground == Vector3.INF:
		return
	var sunk: float = 0.9 - (global_position - ground).dot(up)
	# Once held, stay exactly on the ground until there is something solid below, instead of bobbing.
	var still_soft: bool = was_held and _ray(global_position, global_position - up * 1.4).is_empty()
	if sunk > (-0.1 if still_soft else 0.2):
		global_position += up * sunk
		velocity -= up * velocity.dot(up)
		_held_up = true
		held_frames += 1


func _swim(delta: float, up: Vector3, keys: Dictionary) -> void:
	var high: float = session.world.sea_height(global_position)
	var at_surface: bool = high > FLOAT_AT - 0.35
	var wish: Vector3 = Basis(global_basis.x, pitch) * global_basis * Vector3(keys.dir.x, 0, keys.dir.y)
	if at_surface and pitch > -0.5 and not keys.low:
		wish -= up * wish.dot(up)  # Swim along the top unless looking well down.
	if keys.jump:
		wish += up
	if keys.low:
		wish -= up
	wish = wish.limit_length(1.0) * (SWIM_FAST if keys.fast else SWIM)
	if wish.dot(up) > -0.3 and not (keys.jump and not at_surface):
		wish += up * clampf((FLOAT_AT - high) * 2.0, -1.5, 0.9)
	velocity = velocity.lerp(wish, clampf(delta * 4.0, 0.0, 1.0))
	if keys.jump and at_surface:
		velocity += up * maxf(0.0, 5.5 - velocity.dot(up))  # Hop out onto a ledge or beach.
	var before: Vector3 = global_position
	move_and_slide()
	_since_floor = 0.0
	if at_surface:
		_step_over(wish - up * wish.dot(up), before, delta, up)


## Stands up, crouches or lies down. Getting taller only works where there is room.
func _set_height(want: float, up: Vector3) -> void:
	if want == height:
		return
	if want > height and test_move(global_transform, up * (want - height)):
		return
	_use_height(want)


func _use_height(want: float) -> void:
	height = want
	crouching = want == LOW
	lying = want == FLAT
	_capsule.height = want
	_shape.position.y = -(TALL - want) * 0.5


func lie_down(on: bool) -> void:
	wants_flat = on and not swimming and not flying and not dead


## Scrolling out goes from first to third person and further back. Scrolling in does the opposite.
func zoom(steps: int) -> void:
	if not third_person:
		if steps > 0:
			third_person = true
			camera_distance = NEAREST
		return
	camera_distance += steps * 0.7
	if camera_distance < NEAREST - 0.01:
		third_person = false
		camera_distance = 3.4
	camera_distance = minf(camera_distance, FURTHEST)


func _place_camera(delta: float) -> void:
	var eye: float = EYE
	if dead:
		eye = EYE - 1.2
	elif lying:
		eye = EYE_FLAT
	elif crouching:
		eye = EYE_LOW
	_eye = move_toward(_eye, eye, delta * 5.0)
	camera.rotation = Vector3(pitch, 0, 0)
	var pivot: Vector3 = Vector3(0, _eye, 0)
	if not third_person and not dead:
		_back = 0.0
		camera.position = pivot
		return
	var offset: Vector3 = Basis(Vector3.RIGHT, pitch) * Vector3(0.45, 0.25, camera_distance)
	var from: Vector3 = global_transform * pivot
	var to: Vector3 = global_transform * (pivot + offset)
	var hit: Dictionary = _ray(from, to + (to - from).normalized() * 0.3)
	var room: float = 1.0
	if not hit.is_empty():
		room = clampf((from.distance_to(hit.position) - 0.3) / from.distance_to(to), 0.05, 1.0)
	# Come closer at once when something is in the way, and ease back out.
	_back = room if room < _back else move_toward(_back, room, delta * 3.0)
	camera.position = pivot + offset * _back


## Climbs small ledges, like the lips left behind by digging, instead of getting stuck.
func _step_over(wish: Vector3, before: Vector3, delta: float, up: Vector3) -> void:
	if wish.length() < 0.5:
		return
	var moved: Vector3 = global_position - before
	if (moved - up * moved.dot(up)).length() > wish.length() * delta * 0.3:
		return
	var ahead: Vector3 = wish.normalized() * 0.25
	for height: float in [0.25, 0.5, 0.75]:
		if test_move(global_transform, up * height):
			return
		if not test_move(global_transform.translated(up * height), ahead):
			global_position += up * height + ahead
			move_and_collide(-up * height)
			return


## Moves the player somewhere and holds them there until the ground is solid.
func place(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	settled = false
	_hold = 0.0
	_buried = 0
	_trail.clear()


## Starts crouched or lying, for players who were saved in a low tunnel. They get up once there is room.
func place_low(at: Vector3, flat: bool) -> void:
	_use_height(FLAT if flat else LOW)
	wants_flat = flat
	place(at)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	q.collision_mask = 1 | BuildingViews.LAYER  # ground and buildings
	return get_world_3d().direct_space_state.intersect_ray(q)


func _wait_for_ground(delta: float, up: Vector3) -> void:
	_hold += delta
	var found: bool = session.world.is_water(global_position) or not _ray(global_position, global_position - up * 12.0).is_empty()
	# After 20 seconds let go anyway, for example when a friend was flying.
	settled = (found and session.world.ready_at(global_position)) or _hold > 20.0


## Ground that was just dug is redrawn for a moment, but the old ground still holds, so keep moving.
## Anywhere else, unfinished ground is still loading and would let the player fall through, so wait.
func _ground_ready(delta: float) -> bool:
	_not_ready = 0.0 if session.world.ready_at(global_position) else _not_ready + delta
	return _not_ready == 0.0 or (_not_ready < 0.25 and session.world.just_dug(global_position))


## The physics engine can squeeze a body through thin walls in tight holes. The world knows where solid
## ground really is, so step back along the player's own trail, further each time it happens again.
func _check_buried() -> void:
	var open: float = session.world.tool.get_voxel_f_interpolated(global_position)
	if open >= 0.0:
		_safe_time += 1
		if _safe_time > 60:
			_buried = 0
		if open > 0.3 and (_trail.is_empty() or _trail[-1].distance_to(global_position) > 0.3):
			_trail.append(global_position)
			if _trail.size() > 40:
				_trail.pop_front()
		return
	_safe_time = 0
	_buried += 1
	if _trail.is_empty() or _buried > 120:
		rescue()
		return
	caught += 1
	global_position = _trail[-1]
	velocity = Vector3.ZERO
	if _buried % 3 == 0:
		_trail.pop_back()


func _check_cover(delta: float, up: Vector3) -> void:
	var roof: bool = not _ray(head(), head() + up * 80.0).is_empty()
	# Some caves are taller than that, so far below the natural ground always counts as underground.
	roof = roof or (session.world.natural_height(global_position) - altitude() > 25.0 and not session.world.is_water(head()))
	covered = move_toward(covered, 1.0 if roof else 0.0, delta * 1.5)
	lamp.light_energy = covered * 0.55


func rescue() -> void:
	rescues += 1
	if not auto.is_empty():
		var recent: Array = []
		for op: PackedInt32Array in session.ops.slice(-3):
			recent.append("kind %d r %.1f at %.1f m" % [op[0], DigRules.radius(op), DigRules.center(op).distance_to(global_position)])
		print("RESCUE at %.1f m, speed %.1f, swimming %s, crouching %s, not ready %.2f s, since ground %.2f s, last digs %s" % [altitude(), velocity.length(), swimming, crouching, _not_ready, _since_floor, recent])
	var at: Vector3 = session.world.surface_near(global_position)
	place(at + session.world.up_at(at) * 2.0)
