class_name Sounds
extends Node3D
## Plays all sounds. What there is, how loud and how far it carries: data/sounds.json and worlds/ID/data/sounds.json.
## {"files": [...] one is picked at random, "volume": dB, "size": metres at which it has its full loudness,
##  "far": metres after which it is silent, "pitch": how much the pitch varies}

const FOLDER: String = "res://art/sounds/"
const VOICES: int = 28              # as many sounds at the same time; the oldest one makes room
const BUS: StringName = &"World"
const LOUDNESS: float = -7.0       # measured: a whole boss fight is then about as loud as in other games

var book: Dictionary = {}
var played: Dictionary = {}         # name -> how often. For tests.
var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer3D] = []
var _follows: Dictionary = {}       # voice -> [node, place seen from it]
var _flat: Array[AudioStreamPlayer] = []
var _next: int = 0
var _next_flat: int = 0
var _last: Dictionary = {}          # name -> number of the file that was used last


func _ready() -> void:
	make_buses()
	book = WorldPack.read("sounds")
	for name_: String in book:
		for file: String in book[name_].files:
			var s: AudioStream = load(FOLDER + file + ".ogg")
			if s == null:
				push_error("There is no sound called " + file)
				continue
			if s is AudioStreamOggVorbis:
				s.loop = file.ends_with("_loop")
			_streams[file] = s
	for i: int in VOICES:
		var v: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		v.bus = BUS
		add_child(v)
		_voices.append(v)
	for i: int in 4:
		var f: AudioStreamPlayer = AudioStreamPlayer.new()
		f.bus = BUS
		add_child(f)
		_flat.append(f)


## One bus for everything in the world: dull under water, with an echo in the hollow center of the Earth.
static func make_buses() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	var n: int = AudioServer.bus_count
	AudioServer.add_bus(n)
	AudioServer.set_bus_name(n, BUS)
	AudioServer.set_bus_volume_db(n, LOUDNESS)
	var dull: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	dull.cutoff_hz = 650.0
	AudioServer.add_bus_effect(n, dull)
	var echo: AudioEffectReverb = AudioEffectReverb.new()
	echo.room_size = 0.85
	echo.damping = 0.55
	echo.wet = 0.20
	echo.dry = 0.85
	echo.hipass = 0.15
	AudioServer.add_bus_effect(n, echo)
	# Many loud things at once must not crackle.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	use_place(false, false)


static func use_place(under_water: bool, hollow: bool) -> void:
	var n: int = AudioServer.get_bus_index(BUS)
	if n >= 0 and (AudioServer.is_bus_effect_enabled(n, 0) != under_water or AudioServer.is_bus_effect_enabled(n, 1) != hollow):
		AudioServer.set_bus_effect_enabled(n, 0, under_water)
		AudioServer.set_bus_effect_enabled(n, 1, hollow)


## 0 is silent, 1 is full.
static func use_volume(share: float) -> void:
	AudioServer.set_bus_mute(0, share < 0.01)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(share, 0.001)))


func has(what: String) -> bool:
	return book.has(what)


func _pick(what: String) -> AudioStream:
	var files: Array = book[what].files
	var i: int = randi() % files.size()
	if files.size() > 1 and i == int(_last.get(what, -1)):
		i = (i + 1) % files.size()
	_last[what] = i
	played[what] = int(played.get(what, 0)) + 1
	return _streams.get(files[i])


## Plays a sound at a place. With "follow" it stays with that node while it moves.
func play(what: String, at: Vector3, follow: Node3D = null, louder_db: float = 0.0) -> void:
	if not book.has(what):
		return
	var rules: Dictionary = book[what]
	var v: AudioStreamPlayer3D = null
	for i: int in VOICES:
		var one: AudioStreamPlayer3D = _voices[(_next + i) % VOICES]
		if not one.playing:
			v = one
			_next = (_next + i + 1) % VOICES
			break
	if v == null:
		v = _voices[_next]
		_next = (_next + 1) % VOICES
	_follows.erase(v)
	if follow != null:
		_follows[v] = [follow, follow.to_local(at)]
	_set_up(v, rules)
	v.volume_db += louder_db
	v.stream = _pick(what)
	v.global_position = at
	v.play()


## A sound of my own, without a place.
func play_flat(what: String) -> void:
	if not book.has(what):
		return
	var f: AudioStreamPlayer = _flat[_next_flat]
	_next_flat = (_next_flat + 1) % _flat.size()
	f.volume_db = float(book[what].get("volume", 0.0))
	f.stream = _pick(what)
	f.play()


## A sound without end at a place. Whoever asked for it decides how loud it is.
func endless(what: String, at: Vector3) -> AudioStreamPlayer3D:
	var v: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	v.bus = BUS
	add_child(v)
	_set_up(v, book[what])
	v.pitch_scale = 1.0
	v.stream = _pick(what)
	v.global_position = at
	return v


## The same without a place, like the wind.
func endless_flat(what: String) -> AudioStreamPlayer:
	var f: AudioStreamPlayer = AudioStreamPlayer.new()
	f.bus = BUS
	add_child(f)
	f.volume_db = float(book[what].get("volume", 0.0))
	f.stream = _pick(what)
	return f


func _set_up(v: AudioStreamPlayer3D, rules: Dictionary) -> void:
	v.volume_db = float(rules.get("volume", 0.0))
	v.unit_size = float(rules.get("size", 6.0))
	v.max_distance = float(rules.get("far", 80.0))
	v.pitch_scale = 1.0 + randf_range(-1.0, 1.0) * float(rules.get("pitch", 0.05))
	v.max_db = 6.0


func _process(_delta: float) -> void:
	for v: AudioStreamPlayer3D in _follows.keys():
		var f: Array = _follows[v]
		if not v.playing or not is_instance_valid(f[0]):
			_follows.erase(v)
		else:
			v.global_position = (f[0] as Node3D).to_global(f[1])
