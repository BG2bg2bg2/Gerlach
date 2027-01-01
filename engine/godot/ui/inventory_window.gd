class_name InventoryWindow
extends PanelContainer
## Everything the player carries, and what they can craft. Opened with Tab.

const COLUMNS: int = 6

var life: Life
var hands: Hands
var icons: ItemIcons
var hovered: String = ""           # item under the mouse, for the 1 to 8 keys
var crafts: CraftList
var _grid: GridContainer
var _slots: Array[ItemSlot] = []


func _init() -> void:
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	margin.add_child(columns)
	var left: VBoxContainer = _column(columns, "Inventory")
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	left.add_child(_grid)
	var tip: Label = Label.new()
	tip.text = "Drag items onto the bar below,\nor point at one and press 1 to 8."
	tip.add_theme_font_size_override("font_size", 14)
	tip.modulate = Color(1, 1, 1, 0.7)
	left.add_child(tip)
	var right: VBoxContainer = _column(columns, "Craft")
	crafts = CraftList.new()
	crafts.custom_minimum_size.x = 340
	right.add_child(crafts)


func _column(parent: Control, title: String) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	parent.add_child(box)
	var l: Label = Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 22)
	box.add_child(l)
	return box


func setup(p_life: Life, p_hands: Hands, p_icons: ItemIcons) -> void:
	life = p_life
	hands = p_hands
	icons = p_icons
	crafts.setup(life.recipes, life.items)
	crafts.craft_requested.connect(func(recipe: String) -> void: life.ask("craft", 0, recipe))
	for i: int in COLUMNS * 3:
		var slot: ItemSlot = ItemSlot.new()
		slot.dropped.connect(_on_dropped)
		slot.mouse_entered.connect(func() -> void: hovered = slot.item)
		slot.mouse_exited.connect(func() -> void: hovered = "")
		_grid.add_child(slot)
		_slots.append(slot)
	refresh()


func refresh() -> void:
	if life == null:
		return
	var own: Array = life.items.keys().filter(func(item: String) -> bool: return life.inventory.has(item))
	for i: int in _slots.size():
		var item: String = own[i] if i < own.size() else ""
		_slots[i].place = {"own": item}
		_slots[i].show_item(item, life.items[item].name if item != "" else "", int(life.inventory.get(item, 0)), icons.icons.get(item))
	crafts.show_owned(life.inventory)
	for item: String in icons.icons:
		crafts.set_icon(item, icons.icons[item])


## Dragging from the bar into the inventory takes it off the bar.
func _on_dropped(from: Dictionary, _onto: Dictionary) -> void:
	if from.has("bar"):
		hands.put(int(from.bar), "")
