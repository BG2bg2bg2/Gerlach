class_name SurvivalBars
extends VBoxContainer

const ROW_ORDER: Array[String] = ["breath", "health", "stamina", "food", "water"]

const ROW_TITLES: Dictionary = {
	"breath": "Breath",
	"health": "Health",
	"stamina": "Stamina",
	"food": "Food",
	"water": "Water",
}

const ROW_COLORS: Dictionary = {
	"breath": Color("a8e4f0"),
	"health": Color("d64545"),
	"stamina": Color("e0c341"),
	"food": Color("d98a3d"),
	"water": Color("3d8fd9"),
}

const BAR_MIN_VALUE: float = 0.0
const BAR_MAX_VALUE: float = 100.0
const BAR_STEP: float = 0.0
const BAR_SIZE: Vector2 = Vector2(180.0, 14.0)
const CORNER_RADIUS: int = 4
const BACKGROUND_COLOR: Color = Color(0.0, 0.0, 0.0, 0.45)

const LABEL_MIN_WIDTH: float = 76.0
const LABEL_FONT_SIZE: int = 15
const LABEL_OUTLINE_COLOR: Color = Color(0.0, 0.0, 0.0, 0.8)
const LABEL_OUTLINE_SIZE: int = 5
const LOW_COLOR: Color = Color("ff8a7a")
const OK_COLOR: Color = Color.WHITE

const LOW_THRESHOLD: float = 20.0
const BREATH_HIDE_BELOW: float = 99.5

var rows: Dictionary = {}
var temperature_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)

	for key: String in ROW_ORDER:
		var title: String = String(ROW_TITLES[key])
		var color: Color = Color(ROW_COLORS[key])
		rows[key] = _build_row(title, color)

	temperature_label = Label.new()
	temperature_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	temperature_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	temperature_label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	temperature_label.add_theme_color_override("font_outline_color", LABEL_OUTLINE_COLOR)
	temperature_label.add_theme_constant_override("outline_size", LABEL_OUTLINE_SIZE)
	temperature_label.text = "0°C Comfortable"
	add_child(temperature_label)

	_ignore_mouse_recursive(self)


func show_stats(stats: Dictionary) -> void:
	for key: String in ROW_ORDER:
		var entry: Dictionary = rows[key]
		var label: Label = entry["label"]
		var bar: ProgressBar = entry["bar"]
		var value: float = float(stats.get(key, BAR_MIN_VALUE))
		bar.value = clampf(value, BAR_MIN_VALUE, BAR_MAX_VALUE)
		if value < LOW_THRESHOLD:
			label.add_theme_color_override("font_color", LOW_COLOR)
		else:
			label.add_theme_color_override("font_color", OK_COLOR)

	var breath_entry: Dictionary = rows["breath"]
	var breath_row: HBoxContainer = breath_entry["row"]
	var breath: float = float(stats.get("breath", BAR_MIN_VALUE))
	breath_row.visible = breath < BREATH_HIDE_BELOW

	var warmth: float = float(stats.get("warmth", 0.0))
	var rounded: int = int(round(warmth))
	temperature_label.text = "%d°C %s" % [rounded, _temperature_word(warmth)]


func _build_row(title: String, color: Color) -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size = Vector2(LABEL_MIN_WIDTH, 0.0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.text = title
	label.add_theme_font_size_override("font_size", LABEL_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", LABEL_OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", LABEL_OUTLINE_SIZE)
	label.add_theme_color_override("font_color", OK_COLOR)
	row.add_child(label)

	var bar: ProgressBar = ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.min_value = BAR_MIN_VALUE
	bar.max_value = BAR_MAX_VALUE
	bar.step = BAR_STEP
	bar.show_percentage = false
	bar.custom_minimum_size = BAR_SIZE
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value = BAR_MAX_VALUE
	bar.add_theme_stylebox_override("fill", _make_stylebox(color))
	bar.add_theme_stylebox_override("background", _make_stylebox(BACKGROUND_COLOR))
	row.add_child(bar)

	return {"row": row, "label": label, "bar": bar}


func _make_stylebox(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = CORNER_RADIUS
	style.corner_radius_top_right = CORNER_RADIUS
	style.corner_radius_bottom_left = CORNER_RADIUS
	style.corner_radius_bottom_right = CORNER_RADIUS
	return style


func _temperature_word(warmth: float) -> String:
	if warmth <= -4.0:
		return "Freezing"
	if warmth < 8.0:
		return "Cold"
	if warmth <= 36.0:
		return "Comfortable"
	if warmth >= 46.0:
		return "Burning"
	return "Hot"


func _ignore_mouse_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_mouse_recursive(child)
