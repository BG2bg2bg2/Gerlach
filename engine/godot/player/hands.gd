class_name Hands
extends Node
## The hotbar and whatever the player is holding: digging, filling, eating and attacking.

signal changed
signal scan_wanted(distance: float, ore: String)

const SLOTS: int = 8

var session: Session
var player: Player
var builder: Builder
var bar: Array[String] = ["", "", "", "", "", "", "", ""]
var slot: int = 0
var busy: bool = false             # swinging or digging right now
var progress: float = 0.0          # 0 to 1 for the current dig
var ground_text: String = ""
var foe: int = 0                   # creature under the crosshair
var thing: int = -1                # tree or rock under the crosshair
var pull: float = 0.0              # 0 to 1 while pulling back to throw
var scan_for: String = ""          # the ore to scan for, "" for all
var swings: int = 0
var throws: int = 0
var _timer: float = 0.0
var _kind: int = -1
var _rest: float = 0.0
var _swing_left: float = 0.0
var _used: bool = false            # the button must be let go before eating again
var _known: Dictionary = {}
var _pull_time: float = 0.0
var _pull_off: bool = false        # cancelled; wait until the right button is let go
var _left_off: bool = false        # the left button cancelled a dart; it must be let go before it throws


func setup(p_session: Session, p_player: Player) -> void:
	session = p_session
	player = p_player
	session.life.changed.connect(_on_items)
	session.life.bar_came.connect(_use_saved_bar)
	builder = Builder.new()
	builder.name = "Builder"
	builder.session = session
	builder.player = player
	player.add_child.call_deferred(builder)
	_use_saved_bar()


## The server remembers the hotbar. It can arrive before or after this player exists.
func _use_saved_bar() -> void:
	for i: int in session.life.my_bar.size():
		bar[i] = str(session.life.my_bar[i])
	slot = session.life.my_slot
	_known = {}
	_on_items()


func held() -> String:
	return session.life.held_from(bar, slot, session.life.inventory)


func select(n: int) -> void:
	slot = posmod(n, SLOTS)
	_timer = 0.0
	_tell()


## Puts an item in a slot. If it was already on the bar, the two slots trade places.
func put(n: int, item: String) -> void:
	var old: int = bar.find(item) if item != "" else -1
	if old >= 0:
		bar[old] = bar[n]
	bar[n] = item
	_tell()


func swap(a: int, b: int) -> void:
	var item: String = bar[a]
	bar[a] = bar[b]
	bar[b] = item
	_tell()


func _tell() -> void:
	session.life.send_bar(bar, slot)
	changed.emit()


func _handy(item: String) -> bool:
	return session.life.tools.has(item) or session.creatures.weapons.has(item) or session.life.items[item].has("eat") or session.life.items[item].has("scan") or session.life.items[item].has("build")


## New things go to the first free slot by themselves: tools, weapons and food first.
## Raw materials only while there is plenty of room.
func _on_items() -> void:
	var life: Life = session.life
	var fresh: Array = life.inventory.keys().filter(func(item: String) -> bool: return not _known.has(item))
	fresh = fresh.filter(_handy) + fresh.filter(func(item: String) -> bool: return not _handy(item))
	var moved: bool = false
	for item: String in fresh:
		_known[item] = true
		var free: int = _free_slot()
		if bar.has(item) or free < 0 or (not _handy(item) and free > 5):
			continue
		bar[free] = item
		moved = true
	for item: String in _known.keys():
		if not life.inventory.has(item):
			_known.erase(item)
	if moved:
		_tell()
	else:
		changed.emit()


func _free_slot() -> int:
	for i: int in SLOTS:
		if bar[i] == "":
			return i
	return -1


## Call every frame. left and right are the mouse buttons.
func use(delta: float, left: bool, right: bool) -> void:
	var life: Life = session.life
	var item: String = held()
	var weapon: Dictionary = session.creatures.weapons.get(item, session.creatures.weapons.hands)
	var tool: Dictionary = life.tool_of(item)
	player.reach = float(tool.reach)
	player.max_brush = float(tool.max_radius)
	_rest = maxf(0.0, _rest - delta)
	_swing_left = maxf(0.0, _swing_left - delta)
	foe = session.creatures.aimed_at(player.head(), -player.camera.global_basis.z, float(weapon.range))
	if not left:
		_used = false
	thing = session.nature.aimed_at(player.head(), -player.camera.global_basis.z, float(weapon.range) + 0.4) if foe == 0 else -1
	if player.dead or player.flying and not player.auto.has("hold"):
		_stop()
		_let_go()
		if builder.is_inside_tree():
			builder.hide_all()
		return
	if _throwing(delta, weapon, left, right):
		return
	if life.items.get(item, {}).has("build"):
		player.show_marker = false
		if builder.is_inside_tree():
			builder.use(left, right)
		ground_text = builder.text
		_stop()
		return
	if builder.is_inside_tree():
		builder.hide_all()
	if life.items.get(item, {}).has("scan"):
		player.show_marker = false
		ground_text = "Left click to scan for %s   Hold R to choose" % (str(session.world.grounds[scan_for].name).to_lower() if scan_for != "" else "all ore")
		if left and not _used:
			_used = true
			_swing_left = 0.3
			scan_wanted.emit(float(life.items[item].scan), scan_for)
		_stop()
		return
	var fights: bool = foe != 0 or bool(weapon.get("only_attacks", false)) or thing >= 0
	player.show_marker = not fights and not life.items.get(item, {}).has("eat")
	ground_text = "Left click to throw, or hold right click to aim" if weapon.get("quick", false) else ""
	if thing >= 0:
		ground_text = session.nature.describe(thing, weapon)
	if left and life.items.get(item, {}).has("eat"):
		if not _used:
			_used = true
			_swing_left = 0.3
			life.ask("eat", 0, item)
		_stop()
		return
	if left and fights:
		_attack(weapon)
		return
	_dig(delta, item, DigRules.DIG if left else (DigRules.FILL if right else -1))


## Hold the right button to pull back, let go to throw. A very short press, or the left button, cancels.
func _throwing(delta: float, weapon: Dictionary, left: bool, right: bool) -> bool:
	if not right:
		_pull_off = false
	if not left:
		_left_off = false
	if not weapon.has("throw"):
		_let_go()
		return false
	if weapon.get("quick", false) and left and _pull_time == 0.0:
		# Darts also fly with a simple left click.
		_stop()
		if _rest <= 0.0 and not _left_off:
			_throw_now(weapon, 1.0)
		return true
	if right and not left and not _pull_off and _rest <= 0.0:
		_stop()
		_pull_time += delta
		pull = clampf(_pull_time / 0.6, 0.05, 1.0)
		progress = pull
		ground_text = "Let go to throw"
		return true
	if _pull_time > 0.0:
		var power: float = lerpf(0.4, 1.0, clampf(_pull_time / 0.6, 0.0, 1.0))
		var cancelled: bool = left or _pull_time < 0.15
		_pull_off = right
		_let_go()
		progress = 0.0
		if not cancelled:
			_throw_now(weapon, power)
			return true
		if weapon.get("quick", false):
			_left_off = left
			return true
	return false


func _throw_now(weapon: Dictionary, power: float) -> void:
	_rest = float(weapon.seconds)
	_swing_left = 0.2
	throws += 1
	# Aim from the head at whatever is under the crosshair, in either camera.
	var ahead: Vector3 = -player.camera.global_basis.z
	var point: Vector3 = player.camera.global_position + ahead * 40.0
	session.drops.ask_throw(player.head(), point - player.head(), power)


func _let_go() -> void:
	_pull_time = 0.0
	pull = 0.0


func _attack(weapon: Dictionary) -> void:
	_stop()
	if _rest > 0.0:
		return
	_rest = float(weapon.seconds)
	_swing_left = 0.32
	swings += 1
	if foe != 0:
		session.creatures.ask_attack(foe)
	elif thing >= 0 and weapon.has(session.nature.rules.kinds[session.nature.thing(thing).kind].by):
		session.nature.ask_work(thing)


## Puts everything down at once, without throwing it.
func rest() -> void:
	_swing_left = 0.0
	_let_go()
	_stop()


func _stop() -> void:
	_timer = 0.0
	_kind = -1
	progress = 0.0
	busy = _swing_left > 0.0


## Digging takes time: hold the button until the bar is full. Letting go starts over.
func _dig(delta: float, item: String, kind: int) -> void:
	var seconds: float = 1.0
	var problem: String = "ok"
	var life: Life = session.life
	if player.marker_on:
		var at: Vector3 = player.marker.global_position
		var fill: int = maxi(1, life.fill_choice(item, life.inventory))
		var job: Dictionary = life.dig_job(item, life.inventory, DigRules.make_op(maxi(kind, DigRules.DIG), at, player.brush, fill))
		seconds = float(job.seconds)
		problem = job.problem
		if player.show_marker or kind >= 0:
			ground_text = "%s   %s" % [session.world.grounds[job.ground].name, Session.REFUSALS[problem] if problem != "ok" else job.tool.name]
	if kind < 0 or kind != _kind or not player.marker_on or problem != "ok":
		_timer = 0.0
	else:
		_timer += delta
		if _timer >= seconds:
			_timer = 0.0
			player.use_tool(kind)
	_kind = kind
	progress = _timer / seconds
	busy = _swing_left > 0.0 or _timer > 0.0
