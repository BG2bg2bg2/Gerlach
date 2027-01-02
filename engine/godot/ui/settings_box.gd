class_name SettingsBox
extends VBoxContainer
## Window, resolution, graphics and sound. The start menu and the Esc menu both open it. Every choice counts at once.

signal closed
signal display_changed
signal preset_picked(preset: String)

var window_mode: OptionButton
var resolution: OptionButton
var graphics: OptionButton
var volume: HSlider
var _note: Label
var _sizes: Array[Vector2i] = []


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var title: Label = Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)
	window_mode = _choice("Window")
	for m: String in DisplaySettings.MODES:
		window_mode.add_item(DisplaySettings.TITLES[m])
	resolution = _choice("Resolution")
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 13)
	_note.modulate.a = 0.7
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(376, 38)
	add_child(_note)
	graphics = _choice("Graphics")
	for p: String in ["Low", "Medium", "High"]:
		graphics.add_item(p)
	volume = HSlider.new()
	volume.max_value = 1.0
	volume.step = 0.05
	_row("Sound", volume)
	var back: Button = Button.new()
	back.text = "Back"
	back.custom_minimum_size.y = 38
	back.pressed.connect(close)
	add_child(back)
	refresh()
	window_mode.item_selected.connect(func(i: int) -> void:
		DisplaySettings.mode = DisplaySettings.MODES[i]
		# Fullscreen starts as sharp as the screen can show; a window keeps a size that fits.
		DisplaySettings.size = DisplaySettings.start_size(get_window())
		_display())
	resolution.item_selected.connect(func(i: int) -> void:
		DisplaySettings.size = _sizes[i]
		_display())
	graphics.item_selected.connect(func(i: int) -> void:
		DisplaySettings.preset = ["low", "medium", "high"][i]
		DisplaySettings.save_all()
		preset_picked.emit(DisplaySettings.preset))
	volume.value_changed.connect(func(v: float) -> void:
		DisplaySettings.volume = v
		Sounds.use_volume(v))
	volume.drag_ended.connect(func(_changed: bool) -> void: DisplaySettings.save_all())


func _display() -> void:
	display_changed.emit()
	DisplaySettings.save_all()
	refresh()


## Shows what is chosen now.
func refresh() -> void:
	window_mode.select(DisplaySettings.MODES.find(DisplaySettings.mode))
	_sizes = DisplaySettings.choices_now(get_window())
	resolution.clear()
	for s: Vector2i in _sizes:
		resolution.add_item("%d x %d%s" % [s.x, s.y, " (4K)" if s == DisplaySettings.UHD else ""])
	resolution.select(_sizes.find(DisplaySettings.closest(DisplaySettings.size, _sizes)))
	_note.text = "The size of the window." if DisplaySettings.mode == "windowed" else "How sharp the world is drawn. Lower is faster; menus and text always stay sharp."
	var n: int = get_window().current_screen
	if DisplaySettings.share(DisplayServer.screen_get_size(n), DisplayServer.screen_get_usable_rect(n).size) > 1.001:
		_note.text = "Larger than fits here, so the world is drawn extra finely and shown smaller. Needs a fast graphics card."
	graphics.select(["low", "medium", "high"].find(DisplaySettings.preset))
	volume.set_value_no_signal(DisplaySettings.volume)


func close() -> void:
	DisplaySettings.save_all()
	closed.emit()


func _input(e: InputEvent) -> void:
	if is_visible_in_tree() and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _choice(title: String) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	_row(title, o)
	return o


func _row(title: String, what: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	add_child(row)
	var text: Label = Label.new()
	text.text = title
	text.custom_minimum_size.x = 130
	row.add_child(text)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.custom_minimum_size.y = 36
	row.add_child(what)
