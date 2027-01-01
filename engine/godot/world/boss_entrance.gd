class_name BossEntrance
extends MovieScript
## The boss of a lair wakes: still dark water, then it rises out of it and calls.

const SECONDS: float = 7.7           # with the glide back
const RISE: float = 2.3              # when it comes up
const CALL: float = 4.4

var _depth: float = 0.0
var _light: float = 1.0
var _splashed: int = 0
var _called: bool = false


func begin() -> void:
	shots = [
		{"seconds": RISE, "from": [Vector3(2.6, 0.55, -12.0), Vector3(1.7, 0.45, -9.0)], "look": [Vector3(0, 0.3, -4.0), Vector3(0, 0.3, -4.0)], "fov": [40.0, 36.0]},
		{"seconds": CALL - RISE, "from": [Vector3(-6.4, 0.5, -6.6), Vector3(-5.8, 0.55, -7.4)], "look": [Vector3(0, 0.5, -1.9), Vector3(0, 1.3, -2.2)], "fov": [50.0, 46.0]},
		{"seconds": SECONDS - MovieScene.HOME_S - CALL, "from": [Vector3(2.6, 0.5, -9.2), Vector3(2.2, 0.45, -8.2)], "look": [Vector3(0, 1.8, -2.5), Vector3(0, 1.9, -2.5)], "fov": [54.0, 52.0], "mouth": 0.5},
	]
	movie.m.session.world.lair_water.material_override.set_shader_parameter("murk", 1.0)
	_light = movie.m.env.tonemap_exposure
	_depth = maxf(0.0, -movie.m.session.world.sea_height(beast.pos))


func act(t: float, _delta: float) -> void:
	var views: CreatureViews = movie.m.creature_views
	views.acting[beast.id] = Creatures.BRACE if t < RISE else (Creatures.IDLE if t < CALL else Creatures.ALERT)
	# Under water first, then only the eyes and the snout, then all of it.
	var hidden: float = 3.9 - _depth
	var peek: float = 2.15 - _depth
	# In deep water it stands a little higher than it really would, so that more of it can be seen.
	var tall: float = minf(0.0, 1.9 - _depth)
	var dip: float = lerpf(hidden, peek, smoothstep(0.5, RISE, t))
	rig.dip = lerpf(dip, tall, smoothstep(RISE, RISE + 1.5, t))
	# The water is dark at first. The light comes back while it rises.
	movie.m.env.tonemap_exposure = _light * lerpf(0.5, 1.0, smoothstep(RISE - 0.3, CALL + 0.3, t))
	var at: Vector3 = beast.pos + beast.dir * 1.5
	if _splashed < 4 and t > RISE + _splashed * 0.3:
		_spray(views.effects._dust(at + beast.dir * (_splashed - 1.5), 40, 3.0))
		if _splashed == 0:
			movie.m.sounds.play(beast.kind + "_splash", at, null, 4.0)
		_splashed += 1
	if not _called and t > CALL + 0.1:
		_called = true
		movie.m.sounds.play(beast.kind + "_roar", at + beast.dir * 3.0)
	if t > CALL + 0.35:
		views.effects._shake_from(beast.pos, 0.3, 70.0)


## The camera is much closer than a player ever is, so the splash needs many small drops instead of a few big ones.
func _spray(p: CPUParticles3D) -> void:
	p.amount = 260
	p.spread = 50.0
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.18
	# Drops right in front of the lens would be huge discs.
	var look: StandardMaterial3D = p.mesh.surface_get_material(0)
	look.billboard_keep_scale = true
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 2.5
	look.distance_fade_max_distance = 5.0
	p.restart()


func finish() -> void:
	movie.m.creature_views.acting.erase(beast.id)
	movie.m.env.tonemap_exposure = _light
	movie.m.session.world.lair_water.material_override.set_shader_parameter("murk", 0.0)
	if is_instance_valid(rig):
		rig.dip = 0.0
