class_name WorldList
extends VBoxContainer

signal create_requested(world_name: String)
signal delete_requested(id: String)

const DELETE_TEXT: String = "Delete selected world"
const DELETE_CONFIRM_TEXT: String = "Really delete it? Click again"
const DEFAULT_WORLD_NAME: String = "My world"
const EMPTY_HINT: String = "No worlds yet. Type a name and make one."

var _items: ItemList
var _empty_label: Label
var _name_edit: LineEdit
var _period: OptionButton
var _delete_button: Button

var _ids: Array[String] = []
var _delete_armed: bool = false
var _last_selected_index: int = -1


func _ready() -> void:
	add_theme_constant_override("separation", 8)

	_items = ItemList.new()
	_items.custom_minimum_size = Vector2(0, 150)
	_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items.select_mode = ItemList.SELECT_SINGLE
	_items.allow_reselect = true
	_items.item_selected.connect(_on_item_selected)
	add_child(_items)

	_empty_label = Label.new()
	_empty_label.text = EMPTY_HINT
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.visible = false
	add_child(_empty_label)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name for a new world"
	_name_edit.max_length = 30
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_submitted.connect(_on_name_submitted)
	add_child(_name_edit)
	move_child(_name_edit, row.get_index())  # its own line, so that the name has room

	_period = OptionButton.new()
	for info: Dictionary in WorldPack.list():
		_period.add_item(str(info.name) + ("" if info.get("status", "") == "playable" else " (in progress)"))
		_period.set_item_metadata(_period.item_count - 1, info.id)
		if info.id == WorldPack.current:
			_period.select(_period.item_count - 1)
	_period.visible = _period.item_count > 1
	_period.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_period)

	var create_button: Button = Button.new()
	create_button.text = "New world"
	create_button.pressed.connect(_on_create_pressed)
	create_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(create_button)

	_delete_button = Button.new()
	_delete_button.text = DELETE_TEXT
	_delete_button.visible = false
	_delete_button.pressed.connect(_on_delete_pressed)
	add_child(_delete_button)

	show_worlds([])


func show_worlds(list: Array) -> void:
	_ids.clear()
	_items.clear()

	for entry: Variant in list:
		if not (entry is Dictionary):
			continue
		var world: Dictionary = entry as Dictionary
		var id: String = str(world.get("id", ""))
		var world_name: String = str(world.get("name", ""))
		var info: String = str(world.get("info", ""))
		var entry_text: String = world_name
		if not info.is_empty():
			entry_text = world_name + "   (" + info + ")"
		_items.add_item(entry_text)
		_ids.append(id)

	_reset_delete_state()
	_refresh_visibility()

	if _items.item_count > 0:
		_items.select(0)

	_update_delete_button()


func select_id(id: String) -> void:
	var index: int = _ids.find(id)
	if index < 0:
		return
	_reset_delete_state()
	_items.select(index)
	_items.ensure_cursor_is_visible()
	_update_delete_button()


## The time period for a new world.
func selected_pack() -> String:
	return str(_period.get_selected_metadata()) if _period.selected >= 0 else WorldPack.FIRST


func selected_id() -> String:
	var selected: PackedInt32Array = _items.get_selected_items()
	if selected.is_empty():
		return ""
	var index: int = int(selected[0])
	if index < 0 or index >= _ids.size():
		return ""
	return _ids[index]


func _on_item_selected(index: int) -> void:
	if index != _last_selected_index:
		_last_selected_index = index
		_set_delete_armed(false)
	_update_delete_button()


func _on_name_submitted(_text: String) -> void:
	_submit_name()


func _on_create_pressed() -> void:
	_submit_name()


func _on_delete_pressed() -> void:
	var id: String = selected_id()
	if id.is_empty():
		return
	if not _delete_armed:
		_set_delete_armed(true)
		return
	_set_delete_armed(false)
	delete_requested.emit(id)


func _submit_name() -> void:
	var typed: String = _name_edit.text.strip_edges()
	var world_name: String = DEFAULT_WORLD_NAME
	if not typed.is_empty():
		world_name = typed
	create_requested.emit(world_name)
	_name_edit.text = ""


func _set_delete_armed(armed: bool) -> void:
	_delete_armed = armed
	if _delete_button == null:
		return
	if armed:
		_delete_button.text = DELETE_CONFIRM_TEXT
	else:
		_delete_button.text = DELETE_TEXT


func _reset_delete_state() -> void:
	_set_delete_armed(false)
	_last_selected_index = -1


func _refresh_visibility() -> void:
	var is_empty: bool = _items.item_count == 0
	_empty_label.visible = is_empty
	_items.visible = not is_empty


func _update_delete_button() -> void:
	_delete_button.visible = not selected_id().is_empty()
