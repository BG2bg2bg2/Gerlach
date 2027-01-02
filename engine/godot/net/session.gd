class_name Session
extends Node
## Solo play is a private server with one player, so solo and multiplayer share this code.
## The server checks and numbers every dig, then everyone applies them in order.

signal world_ready
signal refused(reason: String)
signal status(text: String)
signal host_left
signal saved

const PORT: int = 24565
const MAX_PLAYERS: int = 8
const SAVE_EVERY: float = 30.0
const DIGS_PER_FRAME: int = 1500  # when rebuilding a world, so the window keeps responding
const VERSION: int = 17  # raise when players need the same new build

const REFUSALS: Dictionary = {
	"too_far": "Too far away",
	"blocked": "Too close to you or another player",
	"bad_radius": "Too big for this tool",
	"too_hard": "Too hard for this tool",
	"no_material": "Not enough sand, dirt or stone to fill with",
	"missing": "You do not have the ingredients",
	"full": "You cannot carry more of that",
	"no_food": "You need the right food for that",
	"not_hungry": "Give it a moment before the next bite",
	"no_saddle": "Craft a saddle first",
	"no_ground": "There is no dry ground near you to summon it on",
	"missing_tame": "That tame cannot come here",
	"heart": "Nothing can change the heart of the Earth",
	"in_building": "A building is in the way",
	"no_room": "Something is already there",
	"no_support": "Nothing holds it up",
	"holds_up": "Other parts rest on it",
	"too_many": "Too many building parts",
	"too_big": "Too far from the rest of the base",
	"unknown": "That does not fit there",
	"first_floor": "Start with a floor",
	"near_base": "Too close to another base. Build onto it instead",
	"in_ground": "The ground is in the way",
	"tree": "A tree or rock is in the way",
}

var world: PlanetWorld
var creatures: Creatures
var nature: Nature
var drops: Drops
var tames: Tames
var building: Building
var life: Life
var scenes: Scenes
var ops: Array[PackedInt32Array] = []
var synced: bool = false
var poses: Dictionary = {}      # peer id -> Transform3D
var flags: Dictionary = {}      # peer id -> what they are doing, see Player.FLAG_*
var pitches: Dictionary = {}    # peer id -> how far up or down they look
var last_dig: Dictionary = {}   # peer id -> time in ms
var names: Dictionary = {}      # peer id -> player name
var my_name: String = "Player"
var my_woman: bool = false       # which body I chose
var women: Dictionary = {}       # peer id -> true for players who chose the woman
var testing: bool = false        # automatic tests: quick, free digging with any tool
var my_token: String = ""        # this computer's secret, see spec/save.md
var save_id: String = ""         # which saved world this is; empty for tests
var world_name: String = ""
var played: float = 0.0
var loading: bool = false
var _waiting: Array = []         # digs that arrived while loading
var _save_timer: float = 0.0


func _ready() -> void:
	if my_token == "":
		my_token = _load_token()
	life = Life.new()
	life.name = "Life"
	life.session = self
	add_child(life)
	creatures = Creatures.new()
	creatures.name = "Creatures"
	creatures.session = self
	add_child(creatures)
	nature = Nature.new()
	nature.name = "Nature"
	nature.session = self
	add_child(nature)
	drops = Drops.new()
	drops.name = "Drops"
	drops.session = self
	add_child(drops)
	tames = Tames.new()
	tames.name = "Tames"
	tames.session = self
	add_child(tames)
	scenes = Scenes.new()
	scenes.name = "Scenes"
	scenes.session = self
	add_child(scenes)
	building = Building.new()
	building.name = "Building"
	building.session = self
	add_child(building)
	multiplayer.peer_connected.connect(_on_joined)
	multiplayer.peer_disconnected.connect(_on_left)
	multiplayer.connected_to_server.connect(func() -> void: status.emit("Connected. Receiving the world..."))
	multiplayer.connection_failed.connect(func() -> void: status.emit("Could not connect."))
	multiplayer.server_disconnected.connect(func() -> void: host_left.emit())


func start_solo(kind: String, world_seed: int, save: Dictionary = {}) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_open(kind, world_seed, save.get("ops", PackedInt32Array()), save)


func start_host(kind: String, world_seed: int, port: int = PORT, save: Dictionary = {}) -> Error:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	_open(kind, world_seed, save.get("ops", PackedInt32Array()), save)
	return OK


func start_join(address: String, port: int = PORT) -> Error:
	var peer: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, port)
	if err == OK:
		multiplayer.multiplayer_peer = peer
	return err


## Builds the world, repeats every dig made so far, then lets players in.
func _open(kind: String, world_seed: int, all_ops: PackedInt32Array, save: Dictionary) -> void:
	world_name = str(save.get("name", ""))
	played = float(save.get("played_s", 0.0))
	if not WorldPack.use(str(save.get("pack", WorldPack.current))):
		status.emit("This version of the game does not have that time period.")
		return
	loading = true
	world = PlanetWorld.new()
	world.name = "World"
	add_child(world)
	world.setup(kind, world_seed)
	creatures.setup()
	nature.setup()
	building.setup()
	life.setup()  # Before the digs, so that everyone scatters the same pickups.
	for i: int in range(0, all_ops.size(), DigRules.SIZE):
		var op: PackedInt32Array = all_ops.slice(i, i + DigRules.SIZE)
		ops.append(op)
		world.apply_op(op)
		if ops.size() % DIGS_PER_FRAME == 0:
			status.emit("Rebuilding the world... %d%%" % (100.0 * i / all_ops.size()))
			await get_tree().process_frame
	nature.forget_ground()  # The digs may have changed what is under the trees.
	loading = false
	synced = true
	for w: Array in _waiting:
		_apply(w[0], w[1])
	_waiting.clear()
	if multiplayer.is_server():
		life.restore(save)
		life.introduce(1, key_of(my_token), my_name)
	world_ready.emit()


func all_ops() -> PackedInt32Array:
	var flat: PackedInt32Array = PackedInt32Array()
	for op: PackedInt32Array in ops:
		flat.append_array(op)
	return flat


func _process(delta: float) -> void:
	if not synced or save_id == "" or not multiplayer.is_server():
		return
	played += delta
	_save_timer += delta
	if _save_timer > SAVE_EVERY:
		save_now()


func save_now() -> void:
	_save_timer = 0.0
	if not synced or save_id == "" or not multiplayer.is_server():
		return
	var data: Dictionary = {"name": world_name, "pack": WorldPack.current, "kind": world.kind, "seed": world.world_seed, "terrain": PlanetWorld.TERRAIN_VERSION, "played_s": played}
	data.merge(life.to_save())
	var err: Error = WorldSave.write(save_id, data, all_ops())
	if err == OK:
		saved.emit()
	else:
		status.emit("The world could not be saved! (%s)" % error_string(err))


func _load_token() -> String:
	var path: String = "user://player_key.txt"
	var token: String = FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""
	if token.length() < 32:
		token = Crypto.new().generate_random_bytes(24).hex_encode()
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(token)
	return token


## A short public name for a secret token. Safe to store and share.
static func key_of(token: String) -> String:
	return token.sha256_text().left(16)


func _on_joined(id: int) -> void:
	# Only the host learns the token.
	_hello.rpc_id(id, my_name, VERSION, my_token if id == 1 else "", my_woman)


func _send_world(id: int, token: String) -> void:
	while not synced:
		await get_tree().process_frame
	if not multiplayer.get_peers().has(id):
		return
	var raw: PackedByteArray = all_ops().to_byte_array()
	_receive_world.rpc_id(id, WorldPack.current, world.kind, world.world_seed, raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD) if raw.size() > 0 else raw)
	life.introduce(id, key_of(token), names[id])


func _on_left(id: int) -> void:
	status.emit("%s left" % names.get(id, "A player"))
	names.erase(id)
	women.erase(id)
	life.forget(id)
	poses.erase(id)
	flags.erase(id)
	pitches.erase(id)
	last_dig.erase(id)


@rpc("authority", "reliable")
func _receive_world(pack: String, kind: String, world_seed: int, size: int, packed: PackedByteArray) -> void:
	var raw: PackedByteArray = packed.decompress(size, FileAccess.COMPRESSION_ZSTD) if size > 0 else packed
	_open(kind, world_seed, raw.to_int32_array(), {"pack": pack})


@rpc("any_peer", "reliable")
func _hello(player_name: String, version: int, token: String, woman: bool) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	women[id] = woman
	names[id] = player_name.strip_edges().left(20)
	if version != VERSION:
		status.emit("%s has a different version of the game. You both need the same one." % names[id])
		return
	status.emit("%s joined" % names[id])
	if multiplayer.is_server():
		_send_world(id, token)


## Home network and VPN addresses of this computer, best guess first.
static func my_addresses() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for ip: String in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168."):
			out.insert(0, ip)
		else:
			out.append(ip)
	return out


func ask_dig(op: PackedInt32Array) -> void:
	if synced and _online():
		_request_dig.rpc_id(1, op)


func _online() -> bool:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


@rpc("any_peer", "call_local", "reliable")
func _request_dig(op: PackedInt32Array) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if not poses.has(id) or not life.is_alive(id):
		return
	if op.size() != DigRules.SIZE or op[4] < DigRules.MIN_R or op[4] > DigRules.MAX_R:
		_tell_refused.rpc_id(id, "bad_radius")
		return
	var pose: Transform3D = poses[id]
	var now: int = Time.get_ticks_msec()
	var middles: Array = poses.values().map(func(t: Transform3D) -> Vector3: return t.origin)
	var since: int = now - int(last_dig.get(id, -100000))
	var job: Dictionary = life.dig_job(life.held_by(id), life.players[id].items, op)
	var tool: Dictionary = job.tool
	var wait_ms: int = 90 if testing else int(float(job.seconds) * 1000.0 * DigRules.COOLDOWN_SHARE)
	var reach: float = DigRules.REACH if testing else float(tool.reach) + 2.0
	var max_r: int = DigRules.MAX_R if testing else int(float(tool.max_radius) * DigRules.UNIT)
	var result: String = DigRules.check(op, pose.origin + pose.basis.y * 0.7, since, middles, wait_ms, reach, max_r)
	if result == "ok" and not testing:
		result = str(job.problem)
	if result == "ok" and building.touches_dig(DigRules.center(op), DigRules.radius(op)):
		result = "in_building"
	if result != "ok":
		_tell_refused.rpc_id(id, result)
		return
	last_dig[id] = now
	if not testing:
		life.settle_dig(id, op)
	_apply.rpc(ops.size() + 1, op)


@rpc("authority", "call_local", "reliable")
func _apply(number: int, op: PackedInt32Array) -> void:
	if loading:
		_waiting.append([number, op])
		return
	if not synced:
		return  # The world copy we are about to receive already includes this dig.
	if number != ops.size() + 1:
		push_error("Dig %d arrived but %d was expected" % [number, ops.size() + 1])
		return
	ops.append(op)
	world.apply_op(op)
	nature.on_dig(DigRules.center(op), DigRules.radius(op))
	drops.on_dig(DigRules.center(op), DigRules.radius(op))


@rpc("authority", "call_local", "reliable")
func _tell_refused(reason: String) -> void:
	refused.emit(reason)


func send_pose(t: Transform3D, doing: int = 0, pitch: float = 0.0) -> void:
	if synced and _online():
		_pose.rpc(t, doing, pitch)


@rpc("any_peer", "call_local", "unreliable_ordered")
func _pose(t: Transform3D, doing: int, pitch: float) -> void:
	if t.is_finite() and is_finite(pitch):
		var id: int = multiplayer.get_remote_sender_id()
		poses[id] = t
		flags[id] = doing
		pitches[id] = clampf(pitch, -1.6, 1.6)


func checksum() -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(world.sample(ops).to_byte_array())
	return ctx.finish().hex_encode().left(16)
