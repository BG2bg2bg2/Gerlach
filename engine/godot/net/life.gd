class_name Life
extends Node
## Health, food, items, death and bags. The server decides; players ask and display.

signal changed                       # my stats or items changed
signal died(cause: String)
signal woke(at: Vector3)
signal hurt
signal world_items_changed
signal gained(item: String, count: int)
signal bar_came                      # my hotbar as the server remembers it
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
var bags: Dictionary = {}            # bag number -> {pos, owner, owner_key}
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
var bag_items: Dictionary = {}       # bag number -> {item: count}
var away: Dictionary = {}            # player key -> saved player who is not here now
var _next_bag: int = 1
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
	players[id] = {"key": key, "name": player_name, "stats": SurvivalRules.fresh(cfg), "items": {}, "alive": true, "pos": Vector3.ZERO, "drank": 0, "bar": ["", "", "", "", "", "", "", ""], "slot": 0}
	if _good_bar(old.get("bar", [])):
		players[id].bar = old.bar
		players[id].slot = clampi(int(old.get("slot", 0)), 0, Hands.SLOTS - 1)
	var pose: Dictionary = {}
	if not old.is_empty() and bool(old.alive):
		players[id].stats.merge(old.stats, true)
		for item: String in old.items:
			if items.has(item):
				players[id].items[item] = int(old.items[item])
		if old.pos.size() == 3:
			pose = {"pos": Vector3(old.pos[0], old.pos[1], old.pos[2]), "low": bool(old.get("low", false)), "flat": bool(old.get("flat", false))}
			players[id].pos = pose.pos
			players[id].last = pose
	_give_kit(id)
	_sync.rpc_id(id, PackedInt32Array(taken.keys()), bags, key)
	_vitals.rpc_id(id, players[id].stats)
	_bar.rpc_id(id, players[id].bar, players[id].slot)
	_send_items(id)
	for other: int in held:
		_held_is.rpc_id(id, other, held[other])
	session.creatures.send_all_to(id)
	if id != 1:
		session.nature.send_all_to(id)
		session.drops.send_all_to(id)
	if not pose.is_empty():
		_start_at.rpc_id(id, pose)


# --- Saving, see spec/save.md ---

func _pack(id: int) -> Dictionary:
	var p: Dictionary = players[id]
	var pose: Dictionary = p.get("last", {})
	if session.poses.has(id):
		pose = {"pos": session.poses[id].origin, "low": int(session.flags.get(id, 0)) & Player.FLAG_CROUCH != 0, "flat": int(session.flags.get(id, 0)) & Player.FLAG_LIE != 0}
	var at: Array = [pose.pos.x, pose.pos.y, pose.pos.z] if pose.has("pos") else []
	return {"name": p.name, "stats": p.stats, "items": p.items, "alive": p.alive, "pos": at, "low": pose.get("low", false), "flat": pose.get("flat", false), "bar": p.bar, "slot": p.slot}


func to_save() -> Dictionary:
	var all: Dictionary = away.duplicate()
	for id: int in players:
		all[players[id].key] = _pack(id)
	var saved_bags: Array = []
	for n: int in bags:
		var at: Vector3 = bags[n].pos
		saved_bags.append({"number": n, "pos": [at.x, at.y, at.z], "owner": bags[n].owner, "owner_key": bags[n].owner_key, "items": bag_items[n]})
	var now: int = Time.get_ticks_msec()
	var saved_taken: Array = []
	for i: int in taken:
		saved_taken.append({"number": i, "back_in_s": maxf(0.0, (REGROW_MS - (now - int(taken[i]))) / 1000.0)})
	return {"players": all, "bags": saved_bags, "taken": saved_taken, "nature": session.nature.to_save(), "drops": session.drops.to_save()}


func restore(save: Dictionary) -> void:
	away = save.get("players", {}).duplicate(true)
	session.nature.restore(save.get("nature", []))
	session.drops.restore(save.get("drops", []))
	for b: Dictionary in save.get("bags", []):
		var n: int = int(b.number)
		bags[n] = {"pos": Vector3(b.pos[0], b.pos[1], b.pos[2]), "owner": b.owner, "owner_key": b.owner_key}
		bag_items[n] = {}
		for item: String in b.items:
			bag_items[n][item] = int(b.items[item])
		_next_bag = maxi(_next_bag, n + 1)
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
	if op[0] == DigRules.FILL:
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
func _sync(gone: PackedInt32Array, all_bags: Dictionary, key: String) -> void:
	my_key = key
	if multiplayer.is_server():
		return  # The host already has the real lists.
	taken.clear()
	for i: int in gone:
		taken[i] = true
	bags = all_bags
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
	if int(session.flags.get(id, 0)) & Player.FLAG_FLYING:
		return  # Flying is a test mode, so the body takes a break.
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
	p.stats = SurvivalRules.tick(p.stats, input, dt, cfg)
	if float(p.stats.health) <= 0.0:
		var why: PackedStringArray = SurvivalRules.causes(p.stats, cfg)
		_die(id, why[0] if why.size() > 0 else "injury")
	else:
		_vitals.rpc_id(id, p.stats)


func _die(id: int, cause: String) -> void:
	var p: Dictionary = players[id]
	p.alive = false
	p.stats.health = 0.0
	_drop_bag(id, session.poses[id].origin)
	p.items = {}
	_vitals.rpc_id(id, p.stats)
	_send_items(id)
	_you_died.rpc_id(id, cause)


func _drop_bag(id: int, at: Vector3) -> void:
	var inside: Dictionary = players[id].items.duplicate()
	for item: String in inside.keys():
		if bool(items[item].get("kit", false)):
			inside.erase(item)
	if inside.is_empty():
		return
	var spot: Vector3 = session.world.resting_place(at)
	var owner_name: String = session.my_name if id == 1 else str(session.names.get(id, "Player"))
	bag_items[_next_bag] = inside
	_set_bag.rpc(_next_bag, {"pos": spot, "owner": owner_name, "owner_key": players[id].key})
	_next_bag += 1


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
			_wake_up.rpc_id(id, session.world.find_spawn())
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
		"bag":
			if not bags.has(number) or at.distance_to(bags[number].pos) > REACH:
				return
			var inside: Dictionary = bag_items[number]
			bag_items.erase(number)
			_remove_bag.rpc(number)
			_give(id, inside)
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
		"drop":
			session.drops.pick_up(number, id, at)
		"gather":
			var loot: Dictionary = session.creatures.gather(number, at)
			if not loot.is_empty():
				_give(id, loot)


## Server: a creature hurt this player.
func hurt_player(id: int, damage: float, cause: String) -> void:
	if not is_alive(id) or not session.poses.has(id):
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
	if not multiplayer.is_server() or not is_alive(id) or not session.poses.has(id) or not is_finite(speed):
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
func _set_taken(number: int, gone: bool) -> void:
	if gone:
		taken[number] = Time.get_ticks_msec()
	else:
		taken.erase(number)
	world_items_changed.emit()


@rpc("authority", "call_local", "reliable")
func _set_bag(number: int, bag: Dictionary) -> void:
	bags[number] = bag
	world_items_changed.emit()


@rpc("authority", "call_local", "reliable")
func _remove_bag(number: int) -> void:
	bags.erase(number)
	world_items_changed.emit()
