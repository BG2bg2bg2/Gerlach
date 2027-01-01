extends SceneTree
## Reporting a bug: what goes along (only what the player ticks), what is taken out of the log, where it goes,
## the GitHub page it opens, and the real menus. No window, no browser and no internet needed.

const COPIES: String = "user://bug_reports_test"

var bad: int = 0
var _opened: Array[String] = []     # addresses the game tried to open in a browser
var _open_result: Error = OK


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _initialize() -> void:
	_rules()
	_log_tail()
	_links()
	_copies()
	await _in_the_menu()
	_clean(COPIES)
	print("BUG REPORTS %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)


const LOG: String = """Godot Engine v4.7.2.stable.custom_build - https://godotengine.org
Vulkan 1.3 - Forward+ - Using Device #0: NVIDIA - GeForce RTX 3060
Loading C:\\Users\\JamesG\\AppData\\Roaming\\DinoSpaceGame\\worlds\\1767-ab12\\world.json
Loading /home/brett/.local/share/DinoSpaceGame/worlds/x/world.json
Joined 192.168.1.20 as Rexy at 10:23:45
IPv6 host fe80::1c2:33ff:fe44:5566 answered
Contact me@example.com
SCRIPT ERROR: Invalid access to property 'hp' on a base object of type 'Nil'.
"""


func _context(more: Dictionary = {}) -> Dictionary:
	var c: Dictionary = {"pack": "early_cretaceous", "graphics": "medium", "log_text": LOG, "names": ["Rexy"],
		"world": {"kind": "round", "seed": 42, "played_s": 600.0, "position": Vector3(1.234, 2, 3), "together": false}}
	c.merge(more, true)
	return c


func _rules() -> void:
	var r: Dictionary = BugReport.make("  The boss got stuck in the wall.  ", false, false, _context())
	ok(not r.has("log") and not r.has("world"), "nothing extra goes along unless it is ticked")
	ok(r.description == "The boss got stuck in the wall." and r.kind == BugReport.KIND and r.schema == 1, "the player's words go along, trimmed")
	ok(r.game.version == Updater.title() and int(r.game.build) == Updater.version() and r.period == "early_cretaceous", "with the version and the time period")
	ok(not JSON.stringify(r).contains("Rexy") and not JSON.stringify(r).contains("42"), "no name and no world details in a plain report")
	ok(BugReport.make("x".repeat(5000), false, false, _context()).description.length() == BugReport.MAX_TEXT, "a very long text is cut")
	r = BugReport.make("Crash", true, false, _context())
	var l: String = r.log
	ok(r.has("log") and not r.has("world"), "ticking the log adds only the log")
	ok(not l.contains("JamesG") and not l.contains("brett") and l.contains("Users\\<user>") and l.contains("/home/<user>"), "user folder names are taken out")
	ok(not l.contains("192.168.1.20") and not l.contains("fe80::") and l.count("<address>") == 2, "network addresses are taken out")
	ok(not l.contains("me@example.com") and l.contains("<email>"), "e-mail addresses are taken out")
	ok(not l.contains("Rexy") and l.contains("<player>"), "player names are taken out")
	ok(l.contains("v4.7.2.stable") and l.contains("10:23:45") and l.contains("SCRIPT ERROR: Invalid access"), "but versions, times and errors stay")
	r = BugReport.make("Fell", false, true, _context())
	ok(r.has("world") and not r.has("log") and r.world.seed == 42 and r.world.played_min == 10 and is_equal_approx(float(r.world.position[0]), 1.2) and r.world.position.size() == 3, "ticking the world adds only the world")
	ok(not BugReport.make("Fell", false, true, _context({"world": {}})).has("world"), "no world details from the start menu")


func _log_tail() -> void:
	var path: String = "user://bug_test_log.txt"
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	for i: int in 3000:
		f.store_line("line %d of a long log with some words in it" % i)
	f.close()
	var tail: String = BugReport.log_tail(path)
	ok(tail.length() <= BugReport.MAX_LOG and tail.begins_with("line ") and tail.strip_edges().ends_with("line 2999 of a long log with some words in it"), "only the end of a long log, from a whole line")
	ok(BugReport.log_tail("user://no_such_log.txt") == "", "no log file is no problem")
	DirAccess.remove_absolute(path)


func _fields(url: String) -> Dictionary:
	var out: Dictionary = {}
	for part: String in url.split("?", true, 1)[1].split("&"):
		var kv: PackedStringArray = part.split("=", true, 1)
		out[kv[0]] = kv[1].uri_decode()
	return out


func _links() -> void:
	var plain: String = BugReport.issue_url(BugReport.make("The boss got stuck\nin the wall", false, false, _context()))
	var f: Dictionary = _fields(plain)
	ok(plain.begins_with("https://github.com/BG2bg2bg2/Gerlach/issues/new?template=4-player-report.yml&"), "the report opens the game's GitHub form")
	ok(f.title == "Player report: The boss got stuck" and f.what == "The boss got stuck\nin the wall", "with a title and the player's words filled in")
	ok(str(f.version).contains(Updater.title()) and f.has("computer") and not f.has("log") and not f.has("world"), "no log and no world details unless ticked")
	ok(not plain.to_lower().contains("token") and not plain.contains("key="), "the address holds no key of any kind")
	var long_log: String = ""
	for i: int in 2000:
		long_log += "line %d of the log from C:\\Users\\JamesG\\game\n" % i
	var big: String = BugReport.issue_url(BugReport.make("Crash", true, true, _context({"log_text": long_log})))
	f = _fields(big)
	ok(big.length() <= BugReport.MAX_URL, "a long log still fits in a web address (%d letters)" % big.length())
	ok(str(f.log).contains("line 1999 ") and not str(f.log).contains("line 5 ") and not str(f.log).contains("JamesG"), "only the newest lines go along, cleaned")
	ok(str(f.world).contains("seed: 42"), "ticked world details are filled in too")
	var text: String = BugReport.issue_text(BugReport.make("Fell", false, false, _context()))
	ok(text.begins_with("Everything below will be public") and text.contains("What happened?") and not text.contains("End of the game log"), "the preview says it is public and shows only what goes along")


func _copies() -> void:
	_clean(COPIES)
	for i: int in BugReport.KEEP + 5:
		BugReport.save_copy({"n": i}, COPIES)
	ok(DirAccess.get_files_at(COPIES).size() == BugReport.KEEP, "only the newest %d copies are kept" % BugReport.KEEP)
	_clean(COPIES)


## Uses the real menus. The browser is replaced, so the test only sees which page would open.
func _in_the_menu() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i: int in 5:
		await process_frame
	var h: TestHud = main.hud
	var sender: BugSender = main.get_node("BugSender")
	sender.folder = COPIES
	sender.opener = func(url: String) -> Error:
		_opened.append(url)
		return _open_result
	var c: Dictionary = main._bug_context()
	ok(c.has("pack") and c.has("graphics") and c.names is Array and not c.has("world"), "in the start menu the game offers no world details")
	h.open_bug(false)
	var b: BugBox = h.bug
	ok(h.bug_panel.visible and not h.menu.visible, "opens from the start menu")
	ok(not b.with_log.button_pressed and not b.with_world.button_pressed, "both extras start unticked")
	ok(b.send_button.disabled, "the button waits until something is written")
	var says: String = ""
	for n: Node in b.get_children():
		if n is Label:
			says += (n as Label).text + " "
	ok(says.contains("PUBLIC") and says.contains("press Create"), "the window says plainly that reports are public and nothing posts by itself")
	b.context = _context   # a known log, so the test can look for what must be taken out
	b.text.text = "The raptor walked through a tree."
	b.text.text_changed.emit()
	ok(not b.send_button.disabled, "then it can be pressed")
	b.preview_button.pressed.emit()
	ok(b.preview.visible and b.preview.text == BugReport.issue_text(b.report()), "the player can see exactly what will be posted")
	ok(not b.preview.text.contains("End of the game log"), "and it shows no log while that is unticked")
	b.send_button.pressed.emit()
	await process_frame
	ok(_opened.size() == 1, "one GitHub page opens")
	var first: Dictionary = _fields(_opened[0])
	ok(first.what == "The raptor walked through a tree." and not first.has("log") and not first.has("world") and not _opened[0].contains("Rexy"), "without ticks: no log, no world and no name")
	ok(b.status.text.contains("press Create") and b.text.text == "" and not b.with_log.button_pressed, "the player is told to check it on GitHub and the window is empty again")
	ok(not sender.last_copy.is_empty() and FileAccess.file_exists(sender.last_copy), "a copy stays on this computer")
	b.text.text = "It crashed when I opened the bag."
	b.text.text_changed.emit()
	b.with_log.button_pressed = true
	ok(not b.preview.visible, "the preview closed with the last report")
	b.preview_button.pressed.emit()
	ok(b.preview.text.contains("<player>") and not b.preview.text.contains("192.168.1.20"), "the preview shows the cleaned log once it is ticked")
	b.send_button.pressed.emit()
	await process_frame
	var second: Dictionary = _fields(_opened[1])
	ok(second.has("log") and not second.has("world") and not str(second.log).contains("JamesG") and not str(second.log).contains("me@example.com"), "with the log ticked, only the cleaned log goes along")
	_open_result = FAILED
	b.text.text = "Water is black."
	b.text.text_changed.emit()
	b.send_button.pressed.emit()
	await process_frame
	ok(b.status.text.contains("could not be opened") and b.folder_button.visible and b.text.text == "Water is black.", "without a browser the player is told, keeps the text, and the report is saved")
	ok(DirAccess.get_files_at(COPIES).size() == 3, "every report was saved on this computer")
	var esc: InputEventKey = InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	await process_frame
	ok(not h.bug_panel.visible and h.menu.visible, "Esc goes back to the start menu")
	h.menu.hide()
	h.pause_box.show()
	h.open_bug(true)
	ok(h.bug_panel.visible and not h.pause_box.visible, "opens from the Esc menu too")
	h.bug.close()
	ok(h.pause_box.visible and not h.bug_panel.visible, "and Back returns there")
	main.queue_free()


func _clean(folder: String) -> void:
	if DirAccess.dir_exists_absolute(folder):
		for f: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(f))
		DirAccess.remove_absolute(folder)
