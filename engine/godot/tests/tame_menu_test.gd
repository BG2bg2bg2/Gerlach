extends SceneTree
## The Tames page and the dart throw, without graphics.
## usage: godot --headless --path engine/godot -s tests/tame_menu_test.gd

const DT: float = 0.05

var bad: int = 0
var done: int = 0                   # a part that breaks off must not count as good


## Hands that only write down what they would throw.
class TestHands extends Hands:
	var thrown: Array = []
	func _throw_now(weapon: Dictionary, power: float) -> void:
		_rest = float(weapon.seconds)
		thrown.append(power)
	## Returns in how many steps the hands were free for something else, for example a stab.
	func hold(seconds: float, weapon: Dictionary, left: bool, right: bool) -> int:
		var free_steps: int = 0
		for i: int in roundi(seconds / DT):
			_rest = maxf(0.0, _rest - DT)
			free_steps += int(not _throwing(DT, weapon, left, right))
		return free_steps


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _initialize() -> void:
	await process_frame
	_throws()
	await _clicks()
	ok(done == 2, "every part ran to its end")
	print("TAME MENU %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)


func _throws() -> void:
	var weapons: Dictionary = WorldPack.read("weapons")
	var dart: Dictionary = weapons.tranq_dart
	var spear: Dictionary = weapons.spear
	var h: TestHands = TestHands.new()
	h.hold(0.05, dart, true, false)
	ok(h.thrown == [1.0], "a left click throws a dart at once")
	h.hold(1.0, dart, false, false)
	h.thrown.clear()
	h.hold(0.3, dart, false, true)
	ok(h.thrown.is_empty() and h.pull > 0.3, "holding right aims the dart")
	h.hold(0.05, dart, false, false)
	ok(h.thrown.size() == 1 and h.thrown[0] > 0.4 and h.thrown[0] < 1.0, "letting go throws it, with the power of the pull")
	h.hold(1.0, dart, false, false)
	h.thrown.clear()
	h.hold(0.5, dart, false, true)
	var stabs: int = h.hold(2.0, dart, true, true)
	ok(h.thrown.is_empty() and stabs == 0, "left while holding right cancels, without a throw or a stab")
	h.hold(1.0, dart, true, false)
	ok(h.thrown.is_empty(), "also when right is let go first")
	h.hold(0.1, dart, false, false)
	h.hold(0.05, dart, true, false)
	ok(h.thrown == [1.0], "the next left click throws again")
	h.free()
	h = TestHands.new()
	ok(h.hold(0.3, spear, true, false) == 6 and h.thrown.is_empty(), "a spear stabs with the left button and is not thrown")
	h.hold(0.7, spear, false, true)
	h.hold(0.05, spear, false, false)
	ok(h.thrown == [1.0], "a spear is thrown by letting go of the right button")
	h.hold(3.0, spear, false, false)
	h.thrown.clear()
	h.hold(0.5, spear, false, true)
	ok(h.hold(0.5, spear, true, true) == 10 and h.thrown.is_empty(), "left cancels the throw of a spear and stabs, as before")
	h.free()
	done += 1


func _clicks() -> void:
	root.size = Vector2i(1280, 720)
	var list: TameList = TameList.new()
	list.position = Vector2(100, 100)
	list.size = Vector2(460, 300)
	root.add_child(list)
	var heard: Array = []
	list.wanted.connect(func(what: String, tame: int) -> void: heard.append([what, tame]))
	var all: Array = []
	for i: int in 10:
		all.append({"id": i + 1, "kind": "raptor", "size": 1.0, "bonus": 0.0, "saddle": false, "out": false})
	var show: Callable = func(saddles: int) -> void: list.show_tames(all.duplicate(true), {"raptor": {"name": "Deinonychus", "saddle": {"size": 1.0}}}, saddles)
	show.call(1)
	await create_timer(0.5).timeout
	var tries: Array = [["Summon", "summon", 3], ["Saddle", "saddle", 2], ["Summon all", "summon_all", 0]]
	for t: Array in tries:
		heard.clear()
		var b: Button = _find(list, t[0], t[2])
		var at: Vector2 = b.get_global_rect().get_center()
		_button(at, true)
		# Half a second of news while the button is down, as from a server
		for i: int in 10:
			all[9].bonus = 0.01 * i
			all[0].out = i % 2 == 0
			show.call(1 + i)
			await process_frame
		_button(at, false)
		await process_frame
		ok(heard == [[t[1], t[2]]] and b == _find(list, t[0], t[2]), "a slow click on %s is heard once while the list is refreshed: %s" % [t[0], heard])
	# A new tame joins while the button of another one is down
	heard.clear()
	var at: Vector2 = _find(list, "Summon", 3).get_global_rect().get_center()
	_button(at, true)
	all.append({"id": 11, "kind": "raptor", "size": 1.0, "bonus": 0.0, "saddle": false, "out": true})
	show.call(1)
	await process_frame
	_button(at, false)
	await process_frame
	ok(heard == [["summon", 3]], "also when a new tame joins in between")
	list.scroll.scroll_vertical = 150
	await process_frame
	var was: int = list.scroll.scroll_vertical
	for i: int in 10:
		show.call(i)
		await process_frame
	ok(was > 0 and list.scroll.scroll_vertical == was, "the list stays where it was scrolled, %d" % was)
	list.free()
	done += 1


func _find(list: TameList, text: String, tame: int) -> Button:
	for b: Node in list.find_children("*", "Button", true, false):
		if b.text == text and (tame == 0 or list._by_id[tame].box.is_ancestor_of(b)):
			return b
	return null


func _button(at: Vector2, down: bool) -> void:
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move)
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e)
