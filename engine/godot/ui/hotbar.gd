class_name Hotbar
extends VBoxContainer
## The eight slots at the bottom of the screen.

var hands: Hands
var life: Life
var icons: ItemIcons
var _slots: Array[ItemSlot] = []
var _title: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_title.add_theme_constant_override("outline_size", 5)
	add_child(_title)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	add_child(row)
	for i: int in Hands.SLOTS:
		var slot: ItemSlot = ItemSlot.new()
		slot.place = {"bar": i}
		slot.dropped.connect(_on_dropped)
		slot.clicked.connect(func(place: Dictionary) -> void: hands.select(int(place.bar)))
		row.add_child(slot)
		_slots.append(slot)


func setup(p_life: Life, p_hands: Hands, p_icons: ItemIcons) -> void:
	life = p_life
	hands = p_hands
	icons = p_icons
	refresh()


func refresh() -> void:
	if hands == null:
		return
	for i: int in _slots.size():
		var item: String = hands.bar[i]
		_slots[i].show_item(item, life.items[item].name if item != "" else "", int(life.inventory.get(item, 0)), icons.icons.get(item), str(i + 1), i == hands.slot)
	var now: String = hands.held()
	_title.text = life.items[now].name if now != "" else "Hands"


func _on_dropped(from: Dictionary, onto: Dictionary) -> void:
	if from.has("bar"):
		hands.swap(int(from.bar), int(onto.bar))
	else:
		hands.put(int(onto.bar), str(from.own))
