class_name ItemSlot
extends PanelContainer
## One square that can hold an item. Used by the hotbar and the inventory. Items can be dragged between them.

signal dropped(from: Dictionary, onto: Dictionary)
signal clicked(place: Dictionary)

var place: Dictionary = {}         # {"bar": number} or {"own": item name}
var item: String = ""
var _icon: TextureRect
var _count: Label
var _key: Label
var _name: Label
var _box: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = Vector2(60, 60)
	_box = StyleBoxFlat.new()
	_box.bg_color = Color(0.07, 0.08, 0.09, 0.62)
	_box.set_corner_radius_all(7)
	_box.set_border_width_all(2)
	_box.border_color = Color(1, 1, 1, 0.16)
	_box.set_content_margin_all(3)
	add_theme_stylebox_override("panel", _box)
	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_icon)
	_name = _text(11, HORIZONTAL_ALIGNMENT_CENTER, VERTICAL_ALIGNMENT_CENTER)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_key = _text(12, HORIZONTAL_ALIGNMENT_LEFT, VERTICAL_ALIGNMENT_TOP)
	_key.modulate = Color(1, 1, 1, 0.65)
	_count = _text(14, HORIZONTAL_ALIGNMENT_RIGHT, VERTICAL_ALIGNMENT_BOTTOM)
	for c: Control in [_icon, _name, _key, _count]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _text(size: int, across: HorizontalAlignment, down: VerticalAlignment) -> Label:
	var l: Label = Label.new()
	l.horizontal_alignment = across
	l.vertical_alignment = down
	l.size_flags_vertical = Control.SIZE_FILL
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	add_child(l)
	return l


func show_item(p_item: String, title: String, count: int, icon: Texture2D, key: String = "", chosen: bool = false) -> void:
	item = p_item
	tooltip_text = title
	_icon.texture = icon if item != "" else null
	_name.text = title if icon == null else ""
	_count.text = str(count) if count > 1 else ""
	_key.text = key
	var there: float = 1.0 if count > 0 else 0.28
	_icon.modulate.a = there
	_name.modulate.a = there
	_box.border_color = Color("ffd27a") if chosen else Color(1, 1, 1, 0.16)
	_box.bg_color = Color(0.2, 0.17, 0.1, 0.75) if chosen else Color(0.07, 0.08, 0.09, 0.62)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(place)


func _get_drag_data(_at: Vector2) -> Variant:
	if item == "":
		return null
	var ghost: TextureRect = TextureRect.new()
	ghost.texture = _icon.texture
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.size = Vector2(52, 52)
	ghost.position = Vector2(-26, -26)
	var holder: Control = Control.new()
	holder.add_child(ghost)
	set_drag_preview(holder)
	return place


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data.has("bar") or data.has("own"))


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(data, place)
