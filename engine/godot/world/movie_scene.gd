class_name MovieScene
extends CanvasLayer
## The movie camera: plays the shots of a MovieScript in the real world, with black bars, and then glides back to the player.
## The server says when a scene begins and ends (net/scenes.gd). It always ends by itself: its own clock is the time limit.

const HOME_S: float = 0.9            # gliding back into the player
const HOME_CUT_S: float = 0.4        # the same after skipping
const BAR: float = 0.115             # height of each black bar, as a share of the screen

var m: Node                          # Main
var script_now: MovieScript
var playing: bool = false
var clock: float = 0.0
var camera: Camera3D
var _actor: int = 0
var _home_at: float = 0.0            # when the glide back begins
var _home_s: float = HOME_S
var _going_home: bool = false
var _base: Transform3D               # the actor's place when the scene began
var _home_from: Vector3              # seen from the player
var _bars: Array[ColorRect] = []
var _dark: ColorRect
var _hint: Label
var _asked: bool = false


func _ready() -> void:
	layer = 20
	process_priority = 100  # after everything that moves the actors
	_dark = _box()
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	for i: int in 2:
		_bars.append(_box())
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.62))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bars[1].add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint.offset_right = -26
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 3000.0
	add_child(camera)
	hide()


func _box() -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func setup(main: Node) -> void:
	m = main
	var s: Session = m.session
	s.scenes.began.connect(begin)
	s.scenes.votes_came.connect(_show_votes)
	s.scenes.ended.connect(_on_ended)
	s.life.died.connect(func(_cause: String) -> void: stop())
	s.host_left.connect(stop)
	s.creatures.left.connect(func(id: int) -> void:
		if playing and id == _actor:
			stop())


func begin(film: String, actor: int) -> void:
	stop()
	var p: Player = m.player
	if p.dead or m.hud.pause_box.visible or m.hud.settings_panel.visible or not m.creature_views.rigs.has(actor):
		m.session.scenes.leave()
		return
	_actor = actor
	script_now = Scenes.FILMS[film].new()
	script_now.movie = self
	script_now.rig = m.creature_views.rigs[actor]
	script_now.beast = m.session.creatures.beasts[actor]
	var b: Creatures.Beast = script_now.beast
	var up: Vector3 = m.session.world.up_at(b.pos)
	_base = Transform3D(Basis.looking_at((b.dir - up * b.dir.dot(up)).normalized(), up), b.pos + up * maxf(0.0, -m.session.world.sea_height(b.pos)))
	# Let go of everything the player was doing.
	if m.hud.bag.visible:
		m._show_bag(false)
	if m.hud.wheel.visible:
		m.hud.wheel.close()
	p.hands.rest()
	p.watching = true
	m.hud.hide()
	script_now.begin()
	clock = 0.0
	_home_at = script_now.length()
	_home_s = HOME_S
	_going_home = false
	_asked = false
	playing = true
	show()
	camera.make_current()
	_film(0.0)


## The player is in charge again, at once.
func stop() -> void:
	if not playing:
		return
	playing = false
	script_now.finish()
	script_now = null
	m.session.scenes.leave()
	hide()
	m.hud.show()
	m.player.watching = false
	m.player.camera.make_current()


func _on_ended(cut: bool) -> void:
	if playing and not _going_home:
		_home_s = HOME_CUT_S if cut else HOME_S * 0.6
		_home_at = clock
		_go_home()


func _show_votes(have: int, needed: int) -> void:
	if _going_home:
		return
	if needed <= 1:
		_hint.text = "Space   skip"
	else:
		_hint.text = "%s   %d of %d" % ["Waiting for the others to skip" if _asked else "Space   skip", have, needed]


## Nothing reaches the game while a scene plays, except Esc: that leaves the scene and opens the menu.
func _input(e: InputEvent) -> void:
	if not playing or not (e is InputEventKey or e is InputEventMouse):
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE:
			stop()
			return
		if e.physical_keycode == KEY_SPACE and clock > 0.4 and not _going_home:
			_asked = true
			m.session.scenes.ask_skip()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not playing:
		return
	clock += delta
	if not _going_home and clock >= _home_at:
		_go_home()
	if clock >= _home_at + _home_s:
		stop()
		return
	_film(delta)


func _film(delta: float) -> void:
	if not _going_home:
		script_now.act(clock, delta)
		_use_shot()
	else:
		var k: float = smoothstep(0.0, 1.0, (clock - _home_at) / _home_s)
		var eye: Camera3D = m.player.camera
		var from: Transform3D = m.player.global_transform * Transform3D(Basis.IDENTITY, _home_from)
		camera.global_transform = from.interpolate_with(eye.global_transform.orthonormalized(), k)
		camera.fov = lerpf(58.0, eye.fov, k)
	var shake: float = m.creature_views.effects.shake
	camera.h_offset = sin(clock * 61.0) * shake * 0.16
	camera.v_offset = sin(clock * 83.0 + 1.0) * shake * 0.16
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var open: float = smoothstep(0.0, 1.0, clampf((_home_at + _home_s - clock) / 0.4, 0.0, 1.0))
	var high: float = screen.y * BAR
	for i: int in 2:
		_bars[i].size = Vector2(screen.x, high)
		_bars[i].position = Vector2(0, -high * (1.0 - open) if i == 0 else screen.y - high * open)
	_dark.color.a = clampf(1.0 - clock / 0.35, 0.0, 1.0)


func _use_shot() -> void:
	var t: float = clock
	var shot: Dictionary = script_now.shots[-1]
	for s: Dictionary in script_now.shots:
		if t < float(s.seconds):
			shot = s
			break
		t -= float(s.seconds)
	var k: float = smoothstep(0.0, 1.0, clampf(t / float(shot.seconds), 0.0, 1.0))
	var from: Vector3 = _clear(_base * shot.from[0].lerp(shot.from[1], k))
	var look: Vector3 = _base * shot.look[0].lerp(shot.look[1], k)
	if script_now.rig.has_method("mouth"):
		look = look.lerp(script_now.rig.mouth(), float(shot.get("mouth", 0.0)))
	camera.fov = lerpf(shot.fov[0], shot.fov[1], k)
	camera.look_at_from_position(from, look, m.session.world.up_at(from))


## Never in the ground or the water.
func _clear(at: Vector3) -> Vector3:
	var w: PlanetWorld = m.session.world
	var up: Vector3 = w.up_at(at)
	var ground: Vector3 = w.ground_under(at, 4.0, 1.0)
	if ground.is_finite():
		at += up * maxf(0.0, 0.5 - (at - ground).dot(up))
	if w.is_water(at - up * 0.3):
		at += up * (0.3 - w.sea_height(at))
	return at


## The last move: from behind the player's shoulder into the player's eyes, looking at the one the scene was about.
func _go_home() -> void:
	_going_home = true
	_home_at = clock
	_hint.text = ""
	script_now.finish()
	var p: Player = m.player
	var up: Vector3 = p.up_now()
	var way: Vector3 = _base.origin - p.global_position
	way -= up * way.dot(up)
	if way.length() > 1.0 and not p.flying:
		p.global_basis = Basis.looking_at(way.normalized(), up)
		p.pitch = 0.0
		p._place_camera(0.0)
	_home_from = Vector3(0.7, 1.0, 3.6)
	var hit: Dictionary = p._ray(p.head(), p.global_transform * _home_from)
	if not hit.is_empty():
		_home_from = p.global_transform.affine_inverse() * p.head().lerp(hit.position, 0.85)
