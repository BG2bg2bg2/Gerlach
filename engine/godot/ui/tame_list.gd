class_name TameList
extends VBoxContainer
## The tames in the inventory: call them out, call them back, and put a saddle on them.

signal wanted(what: String, tame: int)

var _rows: VBoxContainer
var _count: Label


func _init() -> void:
	add_theme_constant_override("separation", 10)
	var top: HBoxContainer = HBoxContainer.new()
	add_child(top)
	_count = Label.new()
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_count)
	top.add_child(_button("Summon all", "summon_all", 0))
	top.add_child(_button("Call all back", "call_back_all", 0))
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	add_child(_rows)


func show_tames(all: Array, kinds: Dictionary, saddles: int) -> void:
	_count.text = "%d tames" % all.size() if all.size() != 1 else "1 tame"
	for old: Node in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	if all.is_empty():
		var tip: Label = Label.new()
		tip.text = "No tames yet.\n\nEasy: throw tranquilizer darts until it\nsleeps, then feed it with E.\n\nHard: never hurt it, hold its food and\nfeed it by hand with E while it is awake."
		tip.modulate = Color(1, 1, 1, 0.75)
		_rows.add_child(tip)
	for t: Dictionary in all:
		var row: HBoxContainer = HBoxContainer.new()
		_rows.add_child(row)
		var what: Label = Label.new()
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.text = "%d  %s%s" % [int(t.id), "Young " if float(t.size) < 1.0 else "", str(kinds.get(t.kind, {}).get("name", t.kind))]
		if float(t.bonus) > 0.0:
			what.text += " +"
			what.tooltip_text = "Tamed by hand: 25% more health and damage"
			what.mouse_filter = Control.MOUSE_FILTER_PASS
		what.add_theme_color_override("font_color", Color("9be08a") if t.out else Color(1, 1, 1))
		row.add_child(what)
		if not t.saddle:
			var b: Button = _button("Saddle", "saddle", int(t.id))
			b.disabled = saddles < 1
			b.tooltip_text = "Craft a saddle first" if saddles < 1 else ""
			row.add_child(b)
		row.add_child(_button("Call back" if t.out else "Summon", "call_back" if t.out else "summon", int(t.id)))


func _button(text: String, what: String, tame: int) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 32
	b.pressed.connect(func() -> void: wanted.emit(what, tame))
	return b
