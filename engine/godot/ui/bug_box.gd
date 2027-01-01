class_name BugBox
extends VBoxContainer
## "Report a bug": the player writes what went wrong and chooses what goes along. Both extras are off until ticked,
## the report is public, and the player can see exactly what will be posted before opening it on GitHub. The start menu and the Esc menu both open it.

signal closed
signal send_requested(report: Dictionary)

const PUBLIC: String = "Reports are PUBLIC: they go to the game's page on GitHub, where anyone can read them. Your browser opens the report filled in, and nothing is posted until you press Create there with a free GitHub account, which shows your GitHub name."
const ALWAYS: String = "Always in it: what you write, the game version, the time period, your kind of computer (for example Windows) and your graphics setting."
const IF_TICKED: String = "Only if you tick it: the end of the game's log, with your computer's user name, network and e-mail addresses and player names taken out, and the world details above."
const NEVER: String = "Never in it: your player name, other players' names, your saved worlds or any other file."

var text: TextEdit
var with_log: CheckBox
var with_world: CheckBox
var preview: TextEdit
var preview_button: Button
var send_button: Button
var folder_button: Button
var status: Label
var context: Callable = func() -> Dictionary: return {}   # set by the game: see BugReport.make


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size.x = 520
	var title: Label = Label.new()
	title.text = "Report a bug"
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)
	text = TextEdit.new()
	text.placeholder_text = "What happened? What did you expect? What were you doing just before?"
	text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text.custom_minimum_size.y = 120
	text.text_changed.connect(_on_text)
	add_child(text)
	with_log = _tick("Add my game log (helps a lot with crashes)")
	with_world = _tick("Add details of this world (seed, play time, where you stand)")
	for line: String in [PUBLIC, ALWAYS, IF_TICKED, NEVER]:
		var l: Label = Label.new()
		l.text = line
		l.add_theme_font_size_override("font_size", 13)
		l.modulate.a = 0.75
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 520
		add_child(l)
	preview_button = _button("Show exactly what will be posted", func() -> void:
		preview.visible = not preview.visible
		preview_button.text = "Hide it" if preview.visible else "Show exactly what will be posted"
		_update_preview())
	preview = TextEdit.new()
	preview.editable = false
	preview.custom_minimum_size.y = 200
	preview.hide()
	add_child(preview)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 15)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 520
	add_child(status)
	folder_button = _button("Open the folder with saved reports", func() -> void:
		DirAccess.make_dir_recursive_absolute(BugReport.FOLDER)
		OS.shell_open(ProjectSettings.globalize_path(BugReport.FOLDER)))
	folder_button.hide()
	send_button = _button("Open it on GitHub", func() -> void: send_requested.emit(report()))
	_button("Back", close)
	reset()


## Clears everything, with both extras off again.
func reset() -> void:
	text.text = ""
	with_log.button_pressed = false
	with_world.button_pressed = false
	preview.hide()
	preview_button.text = "Show exactly what will be posted"
	status.text = ""
	folder_button.hide()
	send_button.disabled = true


## What Send would send right now.
func report() -> Dictionary:
	return BugReport.make(text.text, with_log.button_pressed, with_world.button_pressed, context.call())


## The game tells the window how sending went.
func show_result(sent: bool, message: String) -> void:
	status.text = message
	folder_button.visible = not sent
	if sent:
		var keep: String = message
		reset()
		status.text = keep
	else:
		send_button.disabled = text.text.strip_edges() == ""


func close() -> void:
	closed.emit()


func _on_text() -> void:
	if text.text.length() > BugReport.MAX_TEXT:
		text.text = text.text.left(BugReport.MAX_TEXT)
		text.set_caret_column(text.get_line(text.get_line_count() - 1).length(), false)
		text.set_caret_line(text.get_line_count() - 1)
	send_button.disabled = text.text.strip_edges() == ""
	_update_preview()


func _update_preview() -> void:
	if preview.visible:
		preview.text = BugReport.issue_text(report())


func _input(e: InputEvent) -> void:
	if is_visible_in_tree() and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _tick(title: String) -> CheckBox:
	var c: CheckBox = CheckBox.new()
	c.text = title
	c.button_pressed = false
	c.toggled.connect(func(_on: bool) -> void: _update_preview())
	add_child(c)
	return c


func _button(title: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = title
	b.custom_minimum_size.y = 36
	b.pressed.connect(action)
	add_child(b)
	return b
