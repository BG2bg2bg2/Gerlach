class_name TamePlay
extends Node
## An automatic player who tames a wild raptor with the real keys and mouse, and uses every button of the Tames page.
##   --tame_play --shot=FOLDER        the whole way: craft, throw, feed, saddle, summon, die
##   --tame_play=menu --shot=FOLDER   only the window with many tames, to try other screen sizes

const MEAT: Dictionary = {"raw_meat": 12}

var m: Node
var a: Autoplay
var bad: PackedStringArray = PackedStringArray()
var safe: bool = true              # nothing can kill the test player while this is on
var _photo_number: int = 0


func ok(good: bool, what: String) -> void:
	print("  ", "ok   " if good else "FAIL ", what)
	if not good:
		bad.append(what)


func _process(_delta: float) -> void:
	if safe and m.session.life.is_alive(1):
		m.session.life.players[1].stats.merge({"health": 100.0, "food": 90.0, "water": 90.0, "breath": 100.0}, true)


func run() -> void:
	var life: Life = m.session.life
	var herd: Creatures = m.session.creatures
	var tames: Tames = m.session.tames
	await a._until(func() -> bool: return m.player != null and m.player.settled, 60.0)
	RenderingServer.render_loop_enabled = false  # only draw the frames that are photographed
	herd._spawn_timer = 1000000.0
	await _to_open_place()
	if str(m.args.tame_play) == "menu":
		await _have({"saddle": 2, "raw_meat": 7, "berry": 20, "fiber": 30, "stone": 12, "wood": 9, "hide": 6})
		await _many(12)
		await _try_list()
	else:
		await _darts()
		var b: Creatures.Beast = await _put_to_sleep()
		if b.state != Creatures.ASLEEP:
			print("TAMEPLAY stopped, the rest needs a sleeping raptor")
			get_tree().quit(1)
			return
		await _feed(b)
		await _saddle()
		await _back_and_out()
		await _many(10)
		await _try_list()
		await _die()
	ok(m.player.rescues == 0, "never fell through the ground")
	ok(tames.mine.size() >= 10 and life.players[1].tames.size() == tames.mine.size(), "no tame was lost, %d in the list" % tames.mine.size())
	print("TAMEPLAY %s" % ("ALL GOOD" if bad.is_empty() else "%d PROBLEMS: %s" % [bad.size(), "; ".join(bad)]))
	get_tree().quit(bad.size())


# --- The steps ---

func _darts() -> void:
	await _have({"berry": 9, "fiber": 12, "stone": 3, "wood": 2, "hide": 5})
	await a._press(KEY_TAB)
	var bag: InventoryWindow = m.hud.bag
	ok(bag.visible and bag.tabs.current_tab == 0, "Tab opens the inventory on the Craft page")
	await _wait(0.4)
	await _photo("craft_page")
	_check_layout()
	for i: int in 2:
		await _click(await _scrolled_to(bag.crafts._rows.tranq_dart.button))
	ok(int(m.session.life.inventory.get("tranq_dart", 0)) == 12, "two clicks craft 12 darts from berries, fiber and stone")
	await _photo("darts_crafted")
	await a._press(KEY_TAB)
	ok(not bag.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Tab closes it again")


func _put_to_sleep() -> Creatures.Beast:
	var p: Player = m.player
	var herd: Creatures = m.session.creatures
	var w: PlanetWorld = m.session.world
	await _take("tranq_dart")
	await _wait(0.3)
	print("       hint with a dart in hand: \"%s\"" % m.hud.ground.text)
	ok(m.hud.ground.text != "", "a hint says how to throw a dart")
	var b: Creatures.Beast = herd.beasts[herd.spawn("raptor", w.surface_near(p.global_position - p.global_basis.z * 15.0))]
	await _aim(func() -> Vector3: return herd.middle(b), 0.3)
	await _photo("wild_raptor")
	var shot_bar: bool = false
	var right_used: bool = false
	var limit: int = Time.get_ticks_msec() + 300000  # a busy computer draws one picture a second
	while b.state != Creatures.ASLEEP and m.session.life.inventory.has("tranq_dart") and Time.get_ticks_msec() < limit:
		var far: float = b.pos.distance_to(p.head())
		# A dart falls a little on its way, and the animal keeps moving.
		await _aim(func() -> Vector3: return herd.middle(b) + p.up_now() * (4.9 * pow(far / 30.0, 2.0)), 0.12)
		if not right_used and p.hands.throws >= 1:
			# The other way: hold the right button and let go.
			right_used = true
			await a._until(func() -> bool: return p.hands._rest <= 0.0, 5.0)
			await a._mouse(MOUSE_BUTTON_RIGHT, _middle(), true)
			# In game time: on a slow computer a second on the clock is much less in the game.
			var thrown: int = p.hands.throws
			await a._until(func() -> bool: return p.hands.pull > 0.0, 10.0)
			await a._mouse(MOUSE_BUTTON_LEFT, _middle(), true)
			await _wait(1.0)
			ok(p.hands.pull == 0.0 and p.hands.throws == thrown, "the left button cancels it, and does not throw while it is held")
			await a._mouse(MOUSE_BUTTON_LEFT, _middle(), false)
			await a._mouse(MOUSE_BUTTON_RIGHT, _middle(), false)
			await _wait(0.5)
			ok(p.hands.throws == thrown, "letting go after that throws nothing")
			await a._mouse(MOUSE_BUTTON_RIGHT, _middle(), true)
			var pull_limit: int = Time.get_ticks_msec() + 120000
			while p.hands.pull < 1.0 and Time.get_ticks_msec() < pull_limit:
				await _aim(func() -> Vector3: return herd.middle(b), 0.05)
			ok(p.hands.pull == 1.0, "holding the right button aims the dart, pulled back %.2f" % p.hands.pull)
			await a._mouse(MOUSE_BUTTON_RIGHT, _middle(), false)
			await a._until(func() -> bool: return p.hands.throws > thrown, 5.0)
			ok(p.hands.throws == thrown + 1, "letting go throws it, %d thrown" % (p.hands.throws - thrown))
		else:
			await a._mouse(MOUSE_BUTTON_LEFT, _middle(), true)
			await a._mouse(MOUSE_BUTTON_LEFT, _middle(), false)
		await _wait(0.5)
		if b.torpor > 0.0 and b.state != Creatures.ASLEEP and not shot_bar:
			shot_bar = true
			await _aim(func() -> Vector3: return herd.middle(b), 0.1)
			await _photo("drugged")
	ok(b.state == Creatures.ASLEEP, "the raptor sleeps after %d darts, %d left" % [p.hands.throws, int(m.session.life.inventory.get("tranq_dart", 0))])
	return b


func _feed(b: Creatures.Beast) -> void:
	var p: Player = m.player
	var tames: Tames = m.session.tames
	await _walk_to(b)
	await _wait(1.0)
	ok(m.hud.prompt.text.contains("sleeps") and m.hud.prompt.text.contains("meat"), "without food the prompt says what it eats: \"%s\"" % m.hud.prompt.text)
	await _photo("asleep_no_food")
	m.session.life._give(1, MEAT)
	await _wait(0.3)
	ok(m.hud.prompt.text.begins_with("E   Feed"), "with food it says: \"%s\"" % m.hud.prompt.text)
	var before: String = m.hud.prompt.text
	await _wait(2.5)
	ok(m.hud.prompt.text != before, "and the time it still sleeps runs down: \"%s\"" % m.hud.prompt.text)
	await _photo("feed_prompt")
	for i: int in tames.need(b, "food"):
		ok(m.target.get("what", "") == "feed", "meal %d: \"%s\"" % [i + 1, m.hud.prompt.text])
		await a._press(KEY_E)
		await _wait(0.45)
	ok(b.owner == 1 and tames.mine.size() == 1, "it is mine now: \"%s\"" % m.hud.message.text)
	await _wait(1.0)
	await _photo("tamed")
	ok(p.hands.held() == "tranq_dart", "feeding did not change what I hold")


func _saddle() -> void:
	var bag: InventoryWindow = m.hud.bag
	await a._press(KEY_TAB)
	await _click(await _scrolled_to(bag.crafts._rows.saddle.button))
	ok(int(m.session.life.inventory.get("saddle", 0)) == 1, "crafted a saddle")
	await _open_tames()
	await _photo("tames_page")
	# Slowly, as people click. The list hears news several times a second.
	await _click(_button("Saddle", 1), 0.7)
	ok(m.session.tames.mine[0].saddle and not m.session.life.inventory.has("saddle"), "a slow click on Saddle puts it on")
	await _photo("saddled")


func _back_and_out() -> void:
	var tames: Tames = m.session.tames
	await _click(_button("Call back", 1), 0.7)
	ok(tames.bodies(1).is_empty() and not tames.mine[0].out, "Call back puts it in the inventory")
	await _photo("called_back")
	await _click(_button("Summon", 1), 0.7)
	ok(tames.bodies(1).size() == 1 and tames.mine[0].out, "Summon brings it out")
	await a._press(KEY_TAB)
	m.player.third_person = true
	await _aim(func() -> Vector3: return m.session.creatures.middle(tames.bodies(1)[0]), 1.5)
	await _photo("summoned")
	m.player.third_person = false


## The others join without darts, that would take all day.
func _many(count: int) -> void:
	var tames: Tames = m.session.tames
	var herd: Creatures = m.session.creatures
	for i: int in range(tames.mine.size(), count):
		var kind: String = ["raptor", "tenontosaurus", "raptor"][i % 3]
		tames.give(herd.beasts[herd.spawn(kind, tames.spot_near(1, kind), 0.5 if i % 6 == 1 else 1.0)], 1, 0.25 if i % 4 == 3 else 0.0)
	await _wait(0.3)
	await a._press(KEY_TAB)
	await _open_tames()
	await _click(m.hud.bag.tames.all_back)
	ok(tames.bodies(1).is_empty() and tames.mine.all(func(t: Dictionary) -> bool: return not t.out), "Call all back: %d tames are in the inventory" % count)
	await _photo("all_back")
	_check_layout()
	await _click(m.hud.bag.tames.all_out)
	ok(tames.bodies(1).size() == count, "Summon all: %d of %d are out" % [tames.bodies(1).size(), count])
	await _wait(0.3)
	await _photo("all_out")


## The long list: it scrolls, stays where it is, and the last button works.
func _try_list() -> void:
	var tames: Tames = m.session.tames
	var scroll: ScrollContainer = m.hud.bag.tames.scroll
	var last: int = int(tames.mine[-1].id)
	await _scrolled_to(_button("Call back", last))
	var at: int = scroll.scroll_vertical
	ok(at > 0, "the mouse wheel scrolls the list, to %d" % at)
	await _wait(1.5)
	m.session.life._give(1, {"stone": 1})
	await _wait(0.3)
	ok(scroll.scroll_vertical == at, "it stays there while news comes in, %d" % scroll.scroll_vertical)
	await _photo("list_end")
	_check_layout()
	await _click(_button("Call back", last), 0.7)
	ok(tames.body_of(1, last) == null and scroll.scroll_vertical == at, "the last one is called back, and the list does not jump")
	await _click(_button("Summon", last), 0.7)
	ok(tames.body_of(1, last) != null and scroll.scroll_vertical == at, "and comes out again")
	await a._press(KEY_TAB)
	m.player.third_person = true
	m.player.camera_distance = 5.0
	await _wait(3.0)
	await _photo("pack")
	m.player.third_person = false


func _die() -> void:
	var p: Player = m.player
	var tames: Tames = m.session.tames
	await a._press(KEY_TAB)
	safe = false
	m.session.life.hurt_player(1, 1000.0, "raptor")
	await _wait(0.3)
	ok(p.dead and m.hud.death_box.visible and not m.hud.bag.visible, "dying closes the window")
	ok(tames.mine.size() == 10 and tames.mine.all(func(t: Dictionary) -> bool: return not t.out) and tames.bodies(1).is_empty(), "all ten are in the inventory")
	await _wait(1.6)
	await _photo("dead")
	await a._press(KEY_SPACE)
	await a._until(func() -> bool: return not p.dead and p.settled, 40.0)
	safe = true
	await _wait(0.5)
	await a._press(KEY_TAB)
	await _open_tames()
	ok(_row_count() == 10, "after waking up all ten are in the list")
	await _photo("after_death")
	await _click(m.hud.bag.tames.all_out)
	ok(tames.bodies(1).size() == 10 and tames.bodies(1).any(func(b: Creatures.Beast) -> bool: return b.saddle), "all ten come out again, one with its saddle")
	await a._press(KEY_TAB)
	p.third_person = true
	p.camera_distance = 5.0
	await _wait(2.5)
	await _photo("pack_again")
	p.third_person = false


# --- Hands and eyes ---

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _photo(file: String) -> void:
	_photo_number += 1
	await a._look_photo("%s/tame_%02d_%s.png" % [m.args.get("shot", "."), _photo_number, file])


func _middle() -> Vector2:
	return m.get_window().size * 0.5


## Gives the player exactly these things. They keep their place on the bar.
func _have(things: Dictionary) -> void:
	m.session.life.players[1].items = things.duplicate()
	m.session.life._give_kit(1)
	m.session.life._send_items(1)
	await _wait(0.3)


func _take(item: String) -> void:
	var n: int = m.player.hands.bar.find(item)
	ok(n >= 0, "%s went to the bar by itself" % item)
	await a._press((KEY_1 + n) as Key)
	ok(m.player.hands.held() == item, "%d takes it in the hand" % (n + 1))


## Turns to something with real mouse movements, and keeps following it for a while.
func _aim(where: Callable, seconds: float) -> void:
	var p: Player = m.player
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while true:
		var to: Vector3 = (p.global_basis.inverse() * (where.call() - p.camera.global_position)).normalized()
		var by: Vector2 = Vector2(atan2(to.x, -to.z), p.pitch - asin(clampf(to.y, -1.0, 1.0))) / p.mouse_speed
		if by.length() > 1.0:
			await a._move_mouse(by)
			await get_tree().physics_frame
		else:
			await get_tree().process_frame
		if Time.get_ticks_msec() >= limit:
			return


func _walk_to(b: Creatures.Beast) -> void:
	var p: Player = m.player
	var limit: int = Time.get_ticks_msec() + 20000
	await a._key(KEY_W, true)
	while p.global_position.distance_to(b.pos) > 2.6 and Time.get_ticks_msec() < limit:
		await _aim(func() -> Vector3: return b.pos + p.up_now() * 0.4, 0.05)
	await a._key(KEY_W, false)
	ok(p.global_position.distance_to(b.pos) <= 2.7, "walked up to it, %.1f m away" % p.global_position.distance_to(b.pos))


func _on_screen(c: Control) -> Vector2:
	return c.get_global_rect().get_center() * m.get_window().content_scale_factor


func _point(at: Vector2) -> void:
	var e: InputEventMouseMotion = InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	await get_tree().process_frame


func _click(c: Control, seconds: float = 0.05) -> void:
	if c == null or not c.is_visible_in_tree():
		ok(false, "there is a button to click")
		return
	var at: Vector2 = _on_screen(c)
	await _point(at)
	await a._mouse(MOUSE_BUTTON_LEFT, at, true)
	await _wait(seconds)
	await a._mouse(MOUSE_BUTTON_LEFT, at, false)
	await _wait(0.2)


func _open_tames() -> void:
	var bar: TabBar = m.hud.bag.tabs.get_tab_bar()
	var at: Vector2 = (bar.get_global_rect().position + bar.get_tab_rect(1).get_center()) * m.get_window().content_scale_factor
	await _point(at)
	await a._mouse(MOUSE_BUTTON_LEFT, at, true)
	await a._mouse(MOUSE_BUTTON_LEFT, at, false)
	await _wait(0.2)
	ok(m.hud.bag.tames.is_visible_in_tree(), "a click opens the Tames page")


func _row_count() -> int:
	return m.hud.bag.tames._rows.get_children().filter(func(r: Node) -> bool: return r.visible and r.has_meta("tame")).size()


## The button with this text in the row of this tame.
func _button(text: String, tame: int) -> Button:
	for row: Node in m.hud.bag.tames._rows.get_children():
		if int(row.get_meta("tame", 0)) == tame:
			for b: Node in row.find_children("*", "Button", true, false):
				if b.text == text and b.visible:
					return b
	return null


## Turns the mouse wheel until this can be seen completely.
func _scrolled_to(c: Control) -> Control:
	if c == null:
		return null
	var up: Node = c.get_parent()
	while not up is ScrollContainer:
		up = up.get_parent()
	var box: Rect2 = up.get_global_rect()
	for i: int in 60:
		var r: Rect2 = c.get_global_rect()
		if r.position.y >= box.position.y and r.end.y <= box.end.y:
			break
		await _point(box.get_center() * m.get_window().content_scale_factor)
		for down: bool in [true, false]:  # a real wheel also lets go
			await a._mouse(MOUSE_BUTTON_WHEEL_DOWN if r.end.y > box.end.y else MOUSE_BUTTON_WHEEL_UP, box.get_center() * m.get_window().content_scale_factor, down)
	return c


## Everything fits on the screen, above the bar, and no text is cut off.
func _check_layout() -> void:
	var bag: InventoryWindow = m.hud.bag
	var screen: Rect2 = bag.get_viewport_rect()
	var box: Rect2 = bag.get_global_rect()
	ok(screen.encloses(box), "the window fits: %s in %s" % [box, screen.size])
	ok(box.end.y <= m.hud.hotbar.get_global_rect().position.y, "and leaves the bar free, %.0f to spare" % (m.hud.hotbar.get_global_rect().position.y - box.end.y))
	var cut: PackedStringArray = PackedStringArray()
	for c: Control in bag.find_children("*", "Label", true, false) + bag.find_children("*", "Button", true, false):
		if not c.is_visible_in_tree() or c.text == "":
			continue
		var r: Rect2 = c.get_global_rect()
		var wide: float = c.get_theme_font("font").get_multiline_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x
		var wraps: bool = c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF
		if r.position.x < box.position.x or r.end.x > box.end.x or (wide > r.size.x + 1.0 and not wraps):
			cut.append(c.text)
	ok(cut.is_empty(), "no text is cut off %s" % cut)
	if not bag.tames.is_visible_in_tree():
		return
	var list: TameList = bag.tames
	var view: Rect2 = list.scroll.get_global_rect()
	var bar: VScrollBar = list.scroll.get_v_scroll_bar()
	print("       window %s, list %s, rows %.0f high, scroll bar %s" % [box, view, list._rows.size.y, bar.get_global_rect()])
	for b: Button in [list.all_out, list.all_back]:
		print("       button \"%s\" %s %s" % [b.text, b.get_global_rect(), "disabled" if b.disabled else "enabled"])
		ok(box.encloses(b.get_global_rect()) and b.get_global_rect().end.y <= view.position.y, "\"%s\" is completely inside the window, above the list" % b.text)
	ok(not list.all_out.get_global_rect().intersects(list.all_back.get_global_rect()), "the two buttons do not overlap")
	ok(box.encloses(view), "the list is inside the window")
	if list._rows.size.y > view.size.y:
		ok(bar.is_visible_in_tree() and bar.size.x >= 6.0 and box.encloses(bar.get_global_rect()), "a long list shows its scroll bar, %.0f wide" % bar.size.x)
		for row: Node in list._rows.get_children():
			if row.get_global_rect().end.x > bar.get_global_rect().position.x:
				ok(false, "the scroll bar covers a row")
				break


func _to_open_place() -> void:
	var w: PlanetWorld = m.session.world
	var start: Vector3 = m.player.global_position
	var up: Vector3 = w.up_at(start)
	var side: Vector3 = up.cross(Vector3.RIGHT).normalized()
	var best: Vector3 = start
	var flattest: float = INF
	for i: int in 48:
		var at: Vector3 = start + side.rotated(up, i * TAU / 16.0) * (70.0 + 25.0 * (i / 16))
		var here: float = w.natural_height(at)
		var rough: float = 0.0
		for k: int in 12:
			rough += absf(w.natural_height(at + side.rotated(up, k * TAU / 6.0) * (8.0 if k < 6 else 16.0)) - here)
		if here > 4.0 and here < 40.0 and rough < flattest:
			flattest = rough
			best = at
	var ground: Vector3 = w.surface_near(best)
	await a._go(ground + w.up_at(ground) * 1.2)
