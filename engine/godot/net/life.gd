class_name Life
extends Node
## Health, food, items and death. The server decides; players ask and display.
## Players always keep everything they carry when they die (James, 31 December 2026).

signal changed                       # my stats or items changed
signal died(cause: String)
signal woke(at: Vector3)
signal hurt
signal world_items_changed
signal gained(item: String, count: int)
signal bar_came                      # my hotbar as the server remembers it
signal moved_to(at: Vector3)            # a gate took me somewhere else
signal start_at(pose: Dictionary)     # the server remembers where I was

const TICK: float = 0.25
const REACH: float = 4.5
const REGROW_MS: int = 180000
const DRINK: float = 25.0
const FILL_ORDER: Array[String] = ["dirt", "sand", "stone"]

var session: Session
var cfg: Dictionary
var items: Dictionary
var tools: Dictionary
var recipes: Dictionary
var held: Dictionary = {}            # peer id -> item in their hand
var pickups: Array[Dictionary] = []  # {item, pos}; the same list on every computer
var taken: Dictionary = {}           # pickup number -> true (server: time taken)
var stats: Dictionary = {}           # mine
var inventory: Dictionary = {}       # mine: item -> count
var alive: bool = true               # me
var my_key: String = ""
var my_bar: Array = []
var my_slot: int = 0
var _seen_items: bool = false
var start_pose: Dictionary = {}      # where the server says I was

# Server only
var players: Dictionary = {}         # peer id -> {stats, items, alive, pos, drank}
var away: Dictionary = {}            # player key -> saved player who is not here now
var _timer: float = 0.0


func setup() -> void:
	cfg = WorldPack.read("survival")
	items = WorldPack.read("items")
	tools = WorldPack.read("tools")
	recipes = WorldPack.read("recipes")
	if stats.is_empty():
		stats = SurvivalRules.fresh(cfg)
	_scatter()


## Berry bushes and stones around the starting beach.
func _scatter() -> void:
	var world: PlanetWorld = session.world
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world.world_seed * 7919 + 5
	var middle: Vector3 = world.find_spawn()
	var up: Vector3 = world.up_at(middle)
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var kinds: Array[String] = ["berry", "berry", "stone"]
	for i: int in 400:
		if pickups.size() >= 90:
			break
		var out: float = 6.0 + 130.0 * rng.randf()
		var at: Vector3 = world.surface_near(middle + side.rotated(up, rng.randf() * TAU) * out)
		if world.altitude(at) > 1.5 and absf(world.altitude(at) - world.natural_height(at)) < 2.5 and not session.nature.blocked(at, 1.2):
			pickups.append({"item": kinds[pickups.size() % kinds.size()], "pos": at - world.up_at(at) * 0.4})


func is_alive(id: int) -> bool:
	return players.has(id) and bool(players[id].alive)


func forget(id: int) -> void:
	if multiplayer.is_server() and players.has(id):
		away[players[id].key] = _pack(id)
		session.tames.pack_up(id)
	players.erase(id)
	held.erase(id)


## Server: things every player always has: the scanner and the drill.
func _give_kit(id: int) -> void:
	for item: String in items:
		if bool(items[item].get("kit", false)) and not players[id].items.has(item):
			players[id].items[item] = 1


## A player enters: give them back what they had, or start them fresh.
func introduce(id: int, key: String, player_name: String) -> void:
	# Two copies of the game on one computer share a key, so tell them apart.
	while players.values().any(func(p: Dictionary) -> bool: return p.key == key):
		key += "+"
	var old: Dictionary = away.get(key, {})
	away.erase(key)
	players[id] = {"key": key, "name": player_name, "stats": SurvivalRules.fresh(cfg), "items": {}, "alive": true, "pos": Vector3.ZERO, "drank": 0, "bar": ["", "", "", "", "", "", "", ""], "slot": 0, "tames": []}
	if _good_bar(old.get("bar", [])):
		players[id].bar = old.bar
		players[id].slot = clampi(int(old.get("slot", 0)), 0, Hands.SLOTS - 1)
	var pose: Dictionary = {}
	# Items stay with the player, also for someone who left while dead.
	for item: String in old.get("items", {}):
		if items.has(item):
			players[id].items[item] = int(old.items[item])
	if not old.is_empty() and bool(old.alive):
		players[id].stats.merge(old.stats, true)
		if old.pos.size() == 3:
			pose = {"pos": Vector3(old.pos[0], old.pos[1], old.pos[2]), "low": bool(old.get("low", false)), "flat": bool(old.get("flat", false))}
			players[id].pos = pose.pos
			players[id].last = pose
	_give_kit(id)
	_sync.rpc_id(id, PackedInt32Array(taken.keys()), key)
	_vitals.rpc_id(id, players[id].stats)
	_bar.rpc_id(id, players[id].bar, players[id].slot)
	_send_items(id)
	for other: int in held:
		_held_is.rpc_id(id, other, held[other])
	session.creatures.send_all_to(id)
	session.tames.introduce(id, old.get("tames", []))
	if id != 1:
		session.nature.send_all_to(id)
		session.drops.send_all_to(id)
		session.building.send_all_to(id)
	if not pose.is_empty():
		_start_at.rpc_id(id, pose)


# --- Saving, see spec/save.md ---

func _pack(id: int) -> Dictionary:
	var p: Dictionary = players[id]
	var pose: Dictionary = p.get("last", {})
	if session.poses.has(id):
		pose = {"pos": session.poses[id].origin, "low": int(session.flags.get(id, 0)) & Player.FLAG_CROUCH != 0, "flat": int(session.flags.get(id, 0)) & Player.FLAG_LIE != 0}
	var at: Array = [pose.pos.x, pose.pos.y, pose.pos.z] if pose.has("pos") else []
	return {"name": p.name, "stats": p.stats, "items": p.items, "alive": p.alive, "pos": at, "low": pose.get("low", false), "flat": pose.get("flat", false), "bar": p.bar, "slot": p.slot, "tames": p.get("tames", [])}


func to_save() -> Dictionary:
	var all: Dictionary = away.duplicate()
	for id: int in players:
		all[players[id].key] = _pack(id)
	var now: int = Time.get_ticks_msec()
	var saved_taken: Array = []
	for i: int in taken:
		saved_taken.append({"number": i, "back_in_s": maxf(0.0, (REGROW_MS - (now - int(taken[i]))) / 1000.0)})
	return {"players": all, "taken": saved_taken, "nature": session.nature.to_save(), "drops": session.drops.to_save(), "bases": session.building.to_save(),
		"boss": {"beaten": session.creatures.boss_beaten, "back_in_s": session.creatures.boss_back_s}}


func restore(save: Dictionary) -> void:
	away = save.get("players", {}).duplicate(true)
	session.nature.restore(save.get("nature", []))
	session.drops.restore(save.get("drops", []))
	session.building.restore(save.get("bases", []))
	session.creatures.boss_beaten = int(save.get("boss", {}).get("beaten", 0))
	session.creatures.boss_back_s = float(save.get("boss", {}).get("back_in_s", 0.0))
	for b: Dictionary in save.get("bags", []):
		# Until version 1.0 players dropped a bag when they died. Whoever lost it gets it back.
		var owner: Dictionary = away.get_or_add(str(b.owner_key), {"name": b.owner, "alive": false, "items": {}})
		for item: String in b.items:
			owner.items[item] = int(owner.items.get(item, 0)) + int(b.items[item])
	var now: int = Time.get_ticks_msec()
	for t: Dictionary in save.get("taken", []):
		if int(t.number) < pickups.size():
			taken[int(t.number)] = now - REGROW_MS + int(float(t.back_in_s) * 1000.0)


# --- Digging with tools and materials, see spec/ground.md ---

## What a hotbar slot really holds: nothing once the item has run out.
func held_from(bar: Array, slot: int, own: Dictionary) -> String:
	var item: String = str(bar[slot])
	return item if int(own.get(item, 0)) > 0 else ""


func held_by(id: int) -> String:
	return held_from(players[id].bar, players[id].slot, players[id].items) if players.has(id) else ""


func tool_of(item: String) -> Dictionary:
	return tools.get(item, tools.hands)


func _good_bar(bar: Array) -> bool:
	return bar.size() == Hands.SLOTS and bar.all(func(i: Variant) -> bool: return i is String and (i == "" or items.has(i)))


func send_bar(bar: Array[String], slot: int) -> void:
	if session.synced and session._online():
		_set_bar.rpc_id(1, bar, slot)


@rpc("any_peer", "call_local", "reliable")
func _set_bar(bar: Array, slot: int) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if multiplayer.is_server() and players.has(id) and _good_bar(bar) and slot >= 0 and slot < Hands.SLOTS:
		players[id].bar = bar.duplicate()
		players[id].slot = slot
		_show_held(id)


## Server: tells everyone when the item in someone's hand changes.
func _show_held(id: int) -> void:
	var item: String = held_by(id)
	if held.get(id, "") != item:
		_held_is.rpc(id, item)


## Server: sends a player their items after any change.
func _send_items(id: int) -> void:
	_items.rpc_id(id, players[id].items)
	_show_held(id)


@rpc("authority", "call_local", "reliable")
func _held_is(id: int, item: String) -> void:
	held[id] = item


@rpc("authority", "call_local", "reliable")
func _bar(bar: Array, slot: int) -> void:
	my_bar = bar
	my_slot = slot
	bar_came.emit()


## What a dig with this item in hand would do, how long it takes, and what stops it.
func dig_job(item: String, carried: Dictionary, op: PackedInt32Array) -> Dictionary:
	var world: PlanetWorld = session.world
	var radius: float = DigRules.radius(op)
	var ground: String
	if op[0] == DigRules.FILL:
		ground = world.ground_names[clampi(op[5], 0, world.ground_names.size() - 1)]
	else:
		ground = world.ground_near(DigRules.center(op))
	if ground == "":
		ground = "grass"
	var rules: Dictionary = world.grounds[ground]
	var tool: Dictionary = tool_of(item)
	var problem: String = "ok"
	if world.in_lair(DigRules.center(op)) or (world.lair != null and DigRules.center(op).distance_to(world.lair.gate) < Lair.ROOM + 2.0):
		problem = "heart"
	elif op[0] == DigRules.FILL:
		if not PlanetWorld.FILLABLE.has(op[5]) or int(carried.get(rules.gives, 0)) < GroundRules.amount(radius):
			problem = "no_material"
	elif not GroundRules.allowed(tool, rules):
		problem = "too_hard"
	return {"tool": tool, "ground": ground, "seconds": GroundRules.dig_seconds(tool, rules, radius), "problem": problem}


## The ground type someone would fill with: the material in their hand, or else whatever they carry most of.
## -1 for nothing.
func fill_choice(item_in_hand: String, carried: Dictionary) -> int:
	if item_in_hand in FILL_ORDER:
		return int(session.world.grounds[item_in_hand].index)
	var best: String = ""
	for item: String in FILL_ORDER:
		if int(carried.get(item, 0)) > int(carried.get(best, 0)):
			best = item
	return int(session.world.grounds[best].index) if best != "" else -1


## Server: hands over what a dig yields, or takes what a fill costs.
func settle_dig(id: int, op: PackedInt32Array) -> void:
	var grounds: Dictionary = session.world.grounds
	var amount: int = GroundRules.amount(DigRules.radius(op))
	if op[0] == DigRules.FILL:
		var item: String = grounds[session.world.ground_names[op[5]]].gives
		var mine: Dictionary = players[id].items
		mine[item] = int(mine.get(item, 0)) - amount
		if mine[item] <= 0:
			mine.erase(item)
		_send_items(id)
		return
	var hit: Dictionary = session.world.count_ground(op)
	var more: Dictionary = {}
	var shares: Dictionary = GroundRules.share_out(amount, hit.counts, hit.total)
	for ground: String in shares:
		var item: String = grounds[ground].gives
		more[item] = int(more.get(item, 0)) + int(shares[ground])
	if not more.is_empty():
		_give(id, more)


@rpc("authority", "call_local", "reliable")
func _start_at(pose: Dictionary) -> void:
	start_pose = pose
	start_at.emit(pose)


@rpc("authority", "call_local", "reliable")
func _sync(gone: PackedInt32Array, key: String) -> void:
	my_key = key
	if multiplayer.is_server():
		return  # The host already has the real lists.
	taken.clear()
	for i: int in gone:
		taken[i] = true
	world_items_changed.emit()


# --- Server clock ---

func _process(delta: float) -> void:
	if session == null or not session.synced or not session._online() or not multiplayer.is_server():
		return
	if session.creatures.frozen:
		return
	_timer += delta
	if _timer < TICK:
		return
	var dt: float = _timer
	_timer = 0.0
	for id: int in players:
		if session.poses.has(id) and players[id].alive:
			_tick_player(id, dt)
	var now: int = Time.get_ticks_msec()
	for i: int in taken.keys():
		if now - int(taken[i]) > REGROW_MS:
			_set_taken.rpc(i, false)


func _tick_player(id: int, dt: float) -> void:
	var p: Dictionary = players[id]
	var at: Vector3 = session.poses[id].origin
	var up: Vector3 = session.world.up_at(at)
	var moved: Vector3 = at - p.pos
	var speed: float = (moved - up * moved.dot(up)).length() / dt
	var full_speed: float = moved.length() / dt
	p.pos = at
	if int(session.flags.get(id, 0)) & Player.FLAG_FLYING or session.scenes.safe(at):
		return  # Flying is a test mode, so the body takes a break. So it does during a scene.
	var wet: bool = session.world.is_water(at + up * Player.CHEST)
	var limit: float = 3.8 if wet else 6.5
	var doing: int = int(session.flags.get(id, 0))
	var eye: float = Player.EYE_FLAT if doing & Player.FLAG_LIE else (Player.EYE_LOW if doing & Player.FLAG_CROUCH else Player.EYE)
	var input: Dictionary = {
		"running": speed > limit and speed < 16.0,
		"swimming": wet and full_speed > 0.8,
		"head_under": session.world.is_water(at + up * eye),
		"env_temp": session.world.temperature(at),
	}
	var sail: Dictionary = session.tames.abilities.sail_at(at)
	if not sail.is_empty():
		input.env_temp = clampf(input.env_temp, float(sail.low), float(sail.high))
		p.stats.warmth = Abilities.warmed(float(p.stats.warmth), sail, dt)
	p.stats = SurvivalRules.tick(p.stats, input, dt, cfg)
	if float(p.stats.health) > 0.0:
		p.stats.health = minf(100.0, float(p.stats.health) + session.tames.abilities.rest_heal(at, full_speed) * dt)
	if float(p.stats.health) <= 0.0:
		var why: PackedStringArray = SurvivalRules.causes(p.stats, cfg)
		_die(id, why[0] if why.size() > 0 else "injury")
	else:
		_vitals.rpc_id(id, p.stats)


func _die(id: int, cause: String) -> void:
	var p: Dictionary = players[id]
	p.alive = false
	p.stats.health = 0.0
	_vitals.rpc_id(id, p.stats)
	_you_died.rpc_id(id, cause)
	session.tames.call_back_all(id, true)


# --- Asking the server ---

func ask(what: String, number: int = 0, item: String = "") -> void:
	if session.synced and session._online():
		_request.rpc_id(1, what, number, item)


@rpc("any_peer", "call_local", "reliable")
func _request(what: String, number: int, item: String) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if not players.has(id) or not session.poses.has(id):
		return
	var p: Dictionary = players[id]
	var at: Vector3 = session.poses[id].origin
	if what == "wake":
		if not p.alive:
			p.stats = SurvivalRules.fresh(cfg)
			p.alive = true
			_give_kit(id)
			_send_items(id)
			_vitals.rpc_id(id, p.stats)
			var camp: Vector3 = session.tames.abilities.wake_place(id)
			_wake_up.rpc_id(id, camp if camp.is_finite() else session.world.find_spawn())
		return
	if not p.alive:
		return
	match what:
		"pickup":
			if number < 0 or number >= pickups.size() or taken.has(number) or at.distance_to(pickups[number].pos) > REACH:
				return
			_set_taken.rpc(number, true)
			var found: String = pickups[number].item
			var bundle: Dictionary = {found: int(items[found].pick)}
			bundle.merge(items[found].get("with", {}))
			_give(id, bundle)
		"drink":
			var now: int = Time.get_ticks_msec()
			if now - int(p.drank) > 700 and session.world.near_water(at):
				p.drank = now
				p.stats = SurvivalRules.eat(p.stats, {"water": DRINK})
				_vitals.rpc_id(id, p.stats)
		"eat":
			if items.has(item) and items[item].has("eat") and int(p.items.get(item, 0)) > 0:
				p.items[item] -= 1
				if p.items[item] == 0:
					p.items.erase(item)
				p.stats = SurvivalRules.eat(p.stats, items[item].eat)
				_vitals.rpc_id(id, p.stats)
				_send_items(id)
		"craft":
			var answer: String = CraftRules.check(p.items, item, recipes, items)
			if answer == "ok":
				p.items = CraftRules.craft(p.items, item, recipes)
				_send_items(id)
			else:
				session._tell_refused.rpc_id(id, answer)
		"feed", "summon", "call_back", "summon_all", "call_back_all", "saddle":
			session.tames.request(id, what, number)
		"drop":
			session.drops.pick_up(number, id, at)
		"boss_test":
			# For trying out the fight: healthy, armed and at the arena at once. Never in a version for everyone.
			var there: Lair = session.world.lair
			if not test_build() or there == null or session.world.in_lair(at):
				return
			p.stats = SurvivalRules.fresh(cfg)
			_vitals.rpc_id(id, p.stats)
			_give(id, {"claw_spear": 3, "raw_meat": 10})
			_take_to.rpc_id(id, there.arrival)
		"gate":
			# 0 leads down to the center of the Earth, 1 back up.
			var lair: Lair = session.world.lair
			if lair == null or at.distance_to(lair.gate if number == 0 else lair.arrival) > REACH + 1.0:
				return
			_take_to.rpc_id(id, lair.arrival if number == 0 else lair.gate)
		"gather":
			var loot: Dictionary = session.creatures.gather(number, at)
			if not loot.is_empty():
				_give(id, loot)


## Only a copy that someone works on, or a build with "Test" in the name of its file, has the boss test key.
static func test_build() -> bool:
	return not OS.has_feature("template") or OS.get_executable_path().get_file().contains("Test")


## Server: a creature hurt this player.
func hurt_player(id: int, damage: float, cause: String) -> void:
	if not is_alive(id) or not session.poses.has(id) or session.scenes.safe(session.poses[id].origin):
		return
	var p: Dictionary = players[id]
	p.stats.health = maxf(0.0, float(p.stats.health) - damage)
	if p.stats.health <= 0.0:
		_die(id, cause)
	else:
		_vitals.rpc_id(id, p.stats)


func _give(id: int, more: Dictionary) -> void:
	var mine: Dictionary = players[id].items
	for item: String in more:
		mine[item] = mini(int(mine.get(item, 0)) + int(more[item]), int(items[item].stack))
	_send_items(id)


## My computer felt the landing; the server decides what it costs.
func report_landing(speed: float) -> void:
	if speed > float(cfg.fall_safe_speed) and session.synced and session._online():
		_landed.rpc_id(1, speed)


@rpc("any_peer", "call_local", "reliable")
func _landed(speed: float) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not is_alive(id) or not session.poses.has(id) or not is_finite(speed) or session.scenes.safe(session.poses[id].origin):
		return
	var p: Dictionary = players[id]
	p.stats.health = maxf(0.0, float(p.stats.health) - SurvivalRules.fall_damage(speed, cfg))
	if p.stats.health <= 0.0:
		_die(id, "fall")
	else:
		_vitals.rpc_id(id, p.stats)


# --- News from the server ---

@rpc("authority", "call_local", "reliable")
func _vitals(now: Dictionary) -> void:
	if float(now.health) < float(stats.get("health", 100.0)) - 0.01:
		hurt.emit()
	stats = now.duplicate()
	changed.emit()


@rpc("authority", "call_local", "reliable")
func _items(now: Dictionary) -> void:
	# Tell the player what they just received, but not when they first enter the world.
	if _seen_items:
		for item: String in now:
			var more: int = int(now[item]) - int(inventory.get(item, 0))
			if more > 0:
				gained.emit(item, more)
	_seen_items = true
	inventory = now.duplicate()
	changed.emit()


@rpc("authority", "call_local", "reliable")
func _you_died(cause: String) -> void:
	alive = false
	died.emit(cause)


@rpc("authority", "call_local", "reliable")
func _wake_up(at: Vector3) -> void:
	alive = true
	woke.emit(at)


@rpc("authority", "call_local", "reliable")
func _take_to(at: Vector3) -> void:
	moved_to.emit(at)


@rpc("authority", "call_local", "reliable")
func _set_taken(number: int, gone: bool) -> void:
	if gone:
		taken[number] = Time.get_ticks_msec()
	else:
		taken.erase(number)
	world_items_changed.emit()
