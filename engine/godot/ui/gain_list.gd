class_name GainList
extends VBoxContainer

const MAX_ROWS: int = 6
const LIFETIME: float = 3.5
const FADE_TIME: float = 0.8

var _entries: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	alignment = BoxContainer.ALIGNMENT_END


func gained(title: String, count: int, icon: Texture2D) -> void:
	for entry: Dictionary in _entries:
		if String(entry["title"]) == title:
			var total: int = int(entry["count"]) + count
			entry["count"] = total
			entry["left"] = LIFETIME
			var existing_label: Label = entry["label"]
			existing_label.text = "+%d %s" % [total, title]
			var existing_row: HBoxContainer = entry["row"]
			existing_row.modulate.a = 1.0
			return
	_add_row(title, count, icon)


func _add_row(title: String, count: int, icon: Texture2D) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var texture: TextureRect = TextureRect.new()
	texture.custom_minimum_size = Vector2(30.0, 30.0)
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture.texture = icon
	row.add_child(texture)

	var label: Label = Label.new()
	label.text = "+%d %s" % [count, title]
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_color", Color("ffe9b0"))
	row.add_child(label)

	add_child(row)

	var entry: Dictionary = {
		"title": title,
		"count": count,
		"left": LIFETIME,
		"row": row,
		"label": label,
	}
	_entries.append(entry)

	while _entries.size() > MAX_ROWS:
		var oldest: Dictionary = _entries[0]
		var oldest_row: HBoxContainer = oldest["row"]
		_entries.remove_at(0)
		oldest_row.queue_free()


func _process(delta: float) -> void:
	for index: int in range(_entries.size() - 1, -1, -1):
		var entry: Dictionary = _entries[index]
		var left: float = float(entry["left"]) - delta
		entry["left"] = left
		var row: HBoxContainer = entry["row"]
		if left <= FADE_TIME:
			row.modulate.a = clampf(left / FADE_TIME, 0.0, 1.0)
		if left <= 0.0:
			_entries.remove_at(index)
			row.queue_free()
