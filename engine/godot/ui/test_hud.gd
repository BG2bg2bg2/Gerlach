class_name TestHud
extends CanvasLayer
## Start menu, survival display, death screen and help text.

signal chosen(mode: String, kind: String, address: String)
signal resume
signal preset_picked(preset: String)
signal leave(quit: bool)
signal update_pressed

const DEATHS: Dictionary = {
	"hunger": "You starved.", "thirst": "You died of thirst.", "drowning": "You drowned.",
	"cold": "You froze.", "heat": "You overheated.", "fall": "You fell too far.", "injury": "You died.",
	"raptor": "A Deinonychus got you.",
	"tenontosaurus": "The tail of a Tenontosaurus hit you.",
}

var menu: PanelContainer
var pause_box: PanelContainer
var stats: Label
var help: Label
var message: Label
var address: LineEdit
var player_name: LineEdit
var woman: Button                  # pressed when you play the woman
var cross: Label
var dig_bar: ProgressBar
var ground: Label
var worlds: WorldList
var bars: SurvivalBars
var hotbar: Hotbar
var bag: InventoryWindow
var wheel: ScanWheel
var boss_bar: BossBar
var fade: ColorRect                # black while a gate takes you somewhere
var icons: ItemIcons
var gains: GainList
var prompt: Label
var water_tint: ColorRect
var red: ColorRect
var death_box: PanelContainer
var death_text: Label
var travelling: bool = false
var settings: SettingsBox
var settings_panel: PanelContainer
var bug: BugBox
var bug_panel: PanelContainer
var _from_pause: bool = false
var _message_left: float = 0.0
var _update_text: Label
var _update_button: Button


func _ready() -> void:
	water_tint = _screen(Color(0.05, 0.35, 0.5, 0.22))
	red = _screen(Color(0.8, 0.05, 0.02, 0.0))
	red.show()
	stats = _label(16)
	stats.position = Vector2(14, 10)
	help = _label(15)
	help.position = Vector2(14, 128)
	help.text = "H   hide this list\nWASD   move\nShift   run\nSpace   jump, swim up\nC   crouch, dive\nX   lie down, stand up\nLeft mouse   use what you hold\nRight mouse   fill with sand, dirt or stone\n   with a spear or dart: hold to aim, let go to throw\n1 to 8   switch items\nTab   inventory, crafting and tames\nE   pick up, gather, drink, feed\nWheel   zoom, first or third person\nShift + wheel   hole size\nR   with the scanner: hold to choose an ore\nEsc   menu\n\nTest keys\nF fly   U unstuck   T to friend" + ("\nB   go to the boss with spears" if Life.test_build() else "")
	message = _label(20)
	message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	message.grow_horizontal = Control.GROW_DIRECTION_BOTH
	message.position.y = 118
	cross = _label(22)
	cross.text = "+"
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dig_bar = ProgressBar.new()
	dig_bar.show_percentage = false
	dig_bar.max_value = 1.0
	dig_bar.step = 0.0
	dig_bar.custom_minimum_size = Vector2(90, 8)
	add_child(dig_bar)
	dig_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dig_bar.position.y += 34
	dig_bar.hide()
	ground = _label(14)
	ground.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ground.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ground.position.y += 44
	bars = SurvivalBars.new()
	var corner: VBoxContainer = VBoxContainer.new()
	corner.add_theme_constant_override("separation", 8)
	add_child(corner)
	gains = GainList.new()
	corner.add_child(gains)
	corner.add_child(bars)
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.position -= Vector2(18, 14)
	prompt = _label(20)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.position.y += 74
	boss_bar = BossBar.new()
	add_child(boss_bar)
	boss_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	boss_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_bar.position.y = 22
	fade = _screen(Color(0.0, 0.02, 0.03, 0.0))
	fade.show()
	wheel = ScanWheel.new()
	add_child(wheel)
	icons = ItemIcons.new()
	add_child(icons)
	hotbar = Hotbar.new()
	add_child(hotbar)
	hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hotbar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hotbar.position.y -= 14
	bag = InventoryWindow.new()
	add_child(bag)
	bag.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	bag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bag.grow_vertical = Control.GROW_DIRECTION_BOTH
	bag.position.y -= 45
	bag.hide()
	death_box = _panel()
	var box3: VBoxContainer = death_box.get_child(0).get_child(0)
	death_text = _label(26, " ", false)
	box3.add_child(death_text)
	box3.add_child(_label(16, "You keep everything you carry, and your tames.", false))
	box3.add_child(_label(18, "Press Space to wake up on the beach", false))
	death_box.hide()
	menu = _panel()
	var box: VBoxContainer = menu.get_child(0).get_child(0)
	box.add_child(_label(26, "Dino Space Game"))
	box.add_child(_label(13, "Version " + Updater.title(), false))
	_update_text = _label(15, " ", false)
	_update_text.hide()
	box.add_child(_update_text)
	_update_button = _button(box, "Restart now", func() -> void: update_pressed.emit())
	_update_button.hide()
	worlds = WorldList.new()
	box.add_child(worlds)
	_who_am_i(box)
	_button(box, "Play the selected world alone", func() -> void: chosen.emit("solo", "round", ""))
	box.add_child(HSeparator.new())
	box.add_child(_label(15, "Play together: one of you hosts, the other joins", false))
	player_name = LineEdit.new()
	player_name.placeholder_text = "Your name"
	player_name.max_length = 20
	box.add_child(player_name)
	_load_me()
	_button(box, "Host the selected world", func() -> void: chosen.emit("host", "round", ""))
	address = LineEdit.new()
	address.placeholder_text = "Host's address, for example 192.168.1.20"
	box.add_child(address)
	_button(box, "Join", func() -> void: chosen.emit("join", "", address.text.strip_edges()))
	_button(box, "Settings", open_settings.bind(false))
	_button(box, "Report a bug", open_bug.bind(false))
	pause_box = _panel()
	var box2: VBoxContainer = pause_box.get_child(0).get_child(0)
	box2.add_child(_label(26, "Paused"))
	_button(box2, "Keep playing", func() -> void: resume.emit())
	_button(box2, "Settings", open_settings.bind(true))
	_button(box2, "Report a bug", open_bug.bind(true))
	_button(box2, "Save and go to the menu", func() -> void: leave.emit(false))
	_button(box2, "Save and quit", func() -> void: leave.emit(true))
	pause_box.hide()
	settings_panel = _panel()
	settings = SettingsBox.new()
	settings_panel.get_child(0).get_child(0).add_child(settings)
	settings.preset_picked.connect(func(p: String) -> void: preset_picked.emit(p))
	settings.closed.connect(close_settings)
	settings_panel.hide()
	bug_panel = _panel()
	bug = BugBox.new()
	bug_panel.get_child(0).get_child(0).add_child(bug)
	bug.closed.connect(close_bug)
	bug_panel.hide()
	Sounds.use_volume(DisplaySettings.volume)
	in_game(false)


func open_settings(from_pause: bool) -> void:
	_from_pause = from_pause
	(pause_box if from_pause else menu).hide()
	settings.refresh()
	settings_panel.show()


func close_settings() -> void:
	if settings_panel.visible:
		settings_panel.hide()
		(pause_box if _from_pause else menu).show()


func open_bug(from_pause: bool) -> void:
	_from_pause = from_pause
	(pause_box if from_pause else menu).hide()
	bug_panel.show()
	bug.text.grab_focus()


func close_bug() -> void:
	if bug_panel.visible:
		bug_panel.hide()
		(pause_box if _from_pause else menu).show()


## News about a newer version, in the start menu.
func show_update(text: String, button: String) -> void:
	_update_text.text = text
	_update_text.show()
	_update_button.text = button
	_update_button.visible = button != ""


func in_game(on: bool) -> void:
	for l: Control in [stats, help, cross, bars, prompt, ground, hotbar]:
		l.visible = on
	menu.visible = not on
	settings_panel.hide()
	bug_panel.hide()


func setup_items(life: Life, hands: Hands) -> void:
	hotbar.setup(life, hands, icons)
	bag.setup(life, hands, icons)
	hands.changed.connect(hotbar.refresh)
	hands.changed.connect(bag.refresh)
	icons.ready_now.connect(hotbar.refresh)
	icons.ready_now.connect(bag.refresh)
	icons.make(life.items)
	life.gained.connect(func(item: String, count: int) -> void: gains.gained(str(life.items[item].name), count, icons.icons.get(item)))


func show_life(life: Life) -> void:
	bars.show_stats(life.stats)


func show_death(cause: String) -> void:
	var killer: String = str(WorldPack.read("creatures").get(cause, {}).get("name", ""))
	death_text.text = DEATHS.get(cause, "%s got you." % killer if killer != "" else "You died.")
	death_box.show()


func hide_death() -> void:
	death_box.hide()


func flash() -> void:
	red.color.a = 0.32


func _screen(color: Color) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.hide()
	return r


func say(text: String, seconds: float = 3.0) -> void:
	message.text = text
	_message_left = seconds


func _process(delta: float) -> void:
	# While the inventory is open, messages stand above it, and the list of keys does not shine through.
	message.position.y = bag.position.y - 32.0 if bag.visible else 118.0
	help.modulate.a = 0.0 if bag.visible else 1.0
	red.color.a = move_toward(red.color.a, 0.0, delta * 0.7)
	fade.color.a = move_toward(fade.color.a, 1.0 if travelling else 0.0, delta * (4.0 if travelling else 1.1))
	if _message_left > 0.0:
		_message_left -= delta
		if _message_left <= 0.0:
			message.text = ""


func _label(size: int, text: String = "", attach: bool = true) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	if attach and text == "":
		add_child(l)
	return l


func _panel() -> PanelContainer:
	var holder: PanelContainer = PanelContainer.new()
	holder.custom_minimum_size = Vector2(420, 0)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	holder.add_child(margin)
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	holder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.grow_vertical = Control.GROW_DIRECTION_BOTH
	return holder


func _button(box: VBoxContainer, text: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.y = 38
	b.pressed.connect(action)
	box.add_child(b)
	return b


const ME: String = "user://me.json"


## Two buttons to choose the man or the woman.
func _who_am_i(box: VBoxContainer) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	var text: Label = _label(15, "Play as", false)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var one_of: ButtonGroup = ButtonGroup.new()
	for title: String in ["Man", "Woman"]:
		var b: Button = Button.new()
		b.text = title
		b.toggle_mode = true
		b.button_group = one_of
		b.custom_minimum_size = Vector2(110, 34)
		b.button_pressed = title == "Man"
		row.add_child(b)
		woman = b


## Remembers your name and body for next time.
func save_me() -> void:
	var f: FileAccess = FileAccess.open(ME, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"name": player_name.text.strip_edges(), "woman": woman.button_pressed}))


func _load_me() -> void:
	if not FileAccess.file_exists(ME):
		return
	var me: Variant = JSON.parse_string(FileAccess.get_file_as_string(ME))
	if me is Dictionary:
		player_name.text = str(me.get("name", ""))
		if bool(me.get("woman", false)):
			woman.button_pressed = true
