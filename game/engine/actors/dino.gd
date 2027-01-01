class_name Dino extends CharacterBody3D
## One wild dinosaur: wanders, flees or hunts, and leaves meat and hide behind.

enum { WANDER, FLEE, HUNT, DEAD }

var game: Game
var kind: String
var info: Dictionary
var home: Vector3
var health: float
var state := WANDER
var body: Node3D
var target := Vector3.ZERO
var think := 0.0
var walk := 0.0
var strike := -1.0 ## seconds since the attack began
var rest := 0.0
var meat := 0
var since := 0.0
var landed := false

func setup(g: Game, k: String, at: Vector3) -> Dino:
	game = g
	kind = k
	info = Db.creatures[k]
	home = at
	position = at + Vector3.UP * 0.2
	target = at
	health = info.health
	collision_layer = 4
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(58)
	floor_snap_length = 0.5
	body = Bodies.make(k)
	add_child(body)
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.36
	s.height = 1.3 if info.hunts else 1.1
	c.shape = s
	c.position.y = s.height * 0.5
	add_child(c)
	return self

func hurt(n: float) -> void:
	if state == DEAD:
		return
	health -= n
	body.scale = Vector3(1.08, 0.94, 1.08)
	create_tween().tween_property(body, "scale", Vector3.ONE, 0.15)
	if health <= 0.0:
		_die()
	else:
		state = HUNT if info.hunts else FLEE
		think = 6.0

func _die() -> void:
	state = DEAD
	meat = 4
	since = 0.0
	collision_mask = 1
	create_tween().tween_property(body, "rotation:z", PI * 0.47, 0.4)
	game.on_kill(self)

## One cut from the body. Returns false when nothing is left.
func harvest(bag: Bag) -> bool:
	if state != DEAD or meat <= 0:
		return false
	meat -= 1
	for id: String in info.drops:
		var n := int(info.drops[id])
		game.gain(bag, id, floori(n * (4 - meat) / 4.0) - floori(n * (3 - meat) / 4.0))
	if meat <= 0:
		since = 1000.0
	return true

func _physics_process(dt: float) -> void:
	var p := game.player
	var gap := position.distance_to(p.position)
	if state == DEAD:
		since += dt
		if since > 1000.0:
			body.scale = Vector3.ONE * maxf(0.01, 1.0 - (since - 1000.0))
			if since > 1001.0:
				game.dino_gone(self)
				queue_free()
		elif since > 180.0:
			since = 1000.0
		_move(dt, Vector3.ZERO, 0.0, gap)
		return
	visible = gap < 260.0
	if gap > 170.0:
		return
	_decide(dt, gap)
	var dir := target - position
	dir.y = 0.0
	var speed := 0.0
	if dir.length() > 0.8:
		speed = float(info.walk if state == WANDER else info.run)
	if state == HUNT and gap < float(info.reach) * 0.75:
		speed = 0.0
	if strike >= 0.0:
		speed *= 0.35
	dir = _steer(dir.normalized())
	_move(dt, dir, speed, gap)
	if dir.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, dt * 6.0))
	var real := Vector2(velocity.x, velocity.z).length()
	walk += real * dt * (3.0 if info.hunts else 4.2)
	_strike(dt, gap)
	Bodies.pose(body, walk, clampf(real / float(info.run), 0.0, 1.0) if real > 0.2 else 0.0, strike / 0.7 if strike >= 0.0 else 0.0, game.clock * 150.0 + home.x)

func _decide(dt: float, gap: float) -> void:
	var p := game.player
	think -= dt
	var sight := float(info.sight) * (1.35 if game.is_night() and info.hunts else 1.0) * (0.55 if p.crouching else 1.0)
	if info.hunts:
		var safe := p.vitals.dead() or game.fire_near(p.position, 7.0) or p.position.y < -1.0
		if safe:
			if state == HUNT:
				state = FLEE
				think = 4.0
		elif gap < sight or (state == HUNT and gap < sight * 1.8):
			state = HUNT
	elif gap < sight * 0.5 and not p.crouching:
		state = FLEE
		think = 3.0
	match state:
		HUNT:
			target = p.position
			if gap > sight * 1.8:
				state = WANDER
		FLEE:
			target = position + (position - p.position).normalized() * 12.0
			if think <= 0.0:
				state = WANDER
		WANDER:
			if think <= 0.0:
				think = randf_range(3.0, 9.0)
				var a := randf() * TAU
				target = position if randf() < 0.4 else home + Vector3(cos(a), 0, sin(a)) * randf_range(3, 22)

## Turn away from the sea and from fire.
func _steer(dir: Vector3) -> Vector3:
	for turn: float in [0.0, 0.7, -0.7, 1.5, -1.5, 2.6]:
		var d := dir.rotated(Vector3.UP, turn)
		var a := position + d * 3.0
		if game.island.height(a.x, a.z) > 0.3 and not game.fire_near(a, 5.0):
			return d
	return dir

func _move(dt: float, dir: Vector3, speed: float, gap: float) -> void:
	if gap > 60.0 or not game.ready_at(position):
		# far away: glide over the untouched land, no physics
		landed = false
		position += dir * speed * dt
		position.y = game.island.height(position.x, position.z)
		velocity = dir * speed
		return
	if not landed:
		landed = true
		position.y += 0.4
	velocity.x = move_toward(velocity.x, dir.x * speed, 22.0 * dt)
	velocity.z = move_toward(velocity.z, dir.z * speed, 22.0 * dt)
	velocity.y = maxf(velocity.y - 18.0 * dt, -30.0)
	if is_on_wall() and is_on_floor() and speed > 0.0:
		velocity.y = 6.0
	move_and_slide()
	if position.y < -45.0:
		position = game.island.on(home.x, home.z) + Vector3.UP

func _strike(dt: float, gap: float) -> void:
	rest -= dt
	if strike >= 0.0:
		var was := strike
		strike += dt
		if was < 0.4 and strike >= 0.4 and gap < float(info.reach):
			game.player.hurt(float(info.damage), "A %s got you." % info.name)
		if strike > 0.7:
			strike = -1.0
	elif state == HUNT and rest <= 0.0 and gap < float(info.reach) * 0.9:
		strike = 0.0
		rest = 1.5
