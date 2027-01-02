class_name TameList
extends VBoxContainer
## The tames in the inventory: call them out, call them back, and put a saddle on them.
## News comes in several times a second, so rows are kept and only changed where needed.
## A new row under the mouse would swallow the click, and the list would jump.

signal wanted(what: String, tame: int)

const OUT: Color = Color("9be08a")
const CALM_MS: int = 350             # a double click must not summon and call back at once

var scroll: ScrollContainer
var all_out: Button
var all_back: Button
var _rows: VBoxContainer
var _count: Label
var _tip: Label
var _by_id: Dictionary = {}          # number of the tame -> its row, see _make_row


func _init() -> void:
	add_theme_constant_override("separation", 10)
	var top: HBoxContainer = HBoxContainer.new()
	add_child(top)
	_count = Label.new()
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_count)
	all_out = _button("Summon all", func() -> void: wanted.emit("summon_all", 0))
	all_back = _button("Call all back", func() -> void: wanted.emit("call_back_all", 0))
	top.add_child(all_out)
	top.add_child(all_back)
	_tip = Label.new()
	_tip.text = "No tames yet.\n\nEasy: throw tranquilizer darts until it\nsleeps, then feed it with E.\n\nHard: never hurt it, hold its food and\nfeed it by hand with E while it is awake."
	_tip.modulate = Color(1, 1, 1, 0.75)
	add_child(_tip)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)


func show_tames(all: Array, kinds: Dictionary, saddles: int) -> void:
	var out: int = all.filter(func(t: Dictionary) -> bool: return t.out).size()
	_count.text = "%d tame%s, %d out" % [all.size(), "" if all.size() == 1 else "s", out]
	_tip.visible = all.is_empty()
	all_out.disabled = out == all.size()
	all_back.disabled = out == 0
	var here: Dictionary = {}
	for t: Dictionary in all:
		var id: int = int(t.id)
		here[id] = true
		if not _by_id.has(id):
			_by_id[id] = _make_row(id)
		_fill(_by_id[id], t, str(kinds.get(t.kind, {}).get("name", t.kind)), saddles)
		_by_id[id].saddle.visible = not t.saddle and kinds.get(t.kind, {}).has("saddle")  # some animals cannot carry one
		var skill: Dictionary = kinds.get(t.kind, {}).get("ability", {})
		_by_id[id].skill.visible = not skill.is_empty()
		_by_id[id].skill.text = "%s: %s" % [skill.get("name", ""), skill.get("text", "")]
	for id: int in _by_id.keys():
		if not here.has(id):
			_by_id[id].box.queue_free()
			_by_id.erase(id)


func _fill(row: Dictionary, t: Dictionary, kind: String, saddles: int) -> void:
	row.title.text = "%d  %s%s" % [int(t.id), "Young " if float(t.size) < 1.0 else "", kind]
	var notes: PackedStringArray = PackedStringArray(["Out" if t.out else "In inventory"])
	if t.saddle:
		notes.append("saddle")
	if float(t.bonus) > 0.0:
		notes.append("%d%% stronger" % roundi(float(t.bonus) * 100.0))
	row.notes.text = ", ".join(notes)
	row.notes.add_theme_color_override("font_color", OUT if t.out else Color(1, 1, 1, 0.65))
	row.saddle.visible = not t.saddle
	row.saddle.disabled = saddles < 1
	row.saddle.tooltip_text = "Craft a saddle first" if saddles < 1 else ""
	if row.out != bool(t.out):
		row.out = bool(t.out)
		row.since = Time.get_ticks_msec()
	row.go.text = "Call back" if t.out else "Summon"


func _make_row(id: int) -> Dictionary:
	var box: PanelContainer = PanelContainer.new()
	box.set_meta("tame", id)
	_rows.add_child(box)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10 if side in ["left", "right"] else 6)
	box.add_child(margin)
	var line: HBoxContainer = HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	margin.add_child(line)
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	line.add_child(words)
	var title: Label = Label.new()
	title.add_theme_font_size_override("font_size", 17)
	words.add_child(title)
	var notes: Label = Label.new()
	notes.add_theme_font_size_override("font_size", 14)
	words.add_child(notes)
	var skill: Label = Label.new()
	skill.add_theme_font_size_override("font_size", 13)
	skill.add_theme_color_override("font_color", Color("ffd98a"))
	skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(skill)
	var row: Dictionary = {"skill": skill, "box": box, "title": title, "notes": notes, "out": false, "since": -CALM_MS}
	row.saddle = _button("Saddle", func() -> void: wanted.emit("saddle", id))
	row.go = _button("Summon", func() -> void:
		if Time.get_ticks_msec() - int(row.since) >= CALM_MS:
			wanted.emit("call_back" if row.out else "summon", id))
	row.go.custom_minimum_size.x = 92
	line.add_child(row.saddle)
	line.add_child(row.go)
	return row


func _button(text: String, pressed: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.65))  # the normal grey is hard to read here
	b.custom_minimum_size.y = 34
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(pressed)
	return b
