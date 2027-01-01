class_name BossBar
extends VBoxContainer
## The name and health of a boss at the top of the screen, with marks where a new stage begins.

var _name: Label
var _bar: ProgressBar
var _hint: Label
var _sleep: ProgressBar            # how sleepy darts have made it
var _marks: Array[ColorRect] = []


func _ready() -> void:
	add_theme_constant_override("separation", 3)
	_name = Label.new()
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 22)
	_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_name.add_theme_constant_override("outline_size", 6)
	add_child(_name)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.custom_minimum_size = Vector2(520, 16)
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.03, 0.03, 0.8)
	back.set_border_width_all(2)
	back.border_color = Color(0, 0, 0, 0.9)
	back.set_corner_radius_all(3)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color(0.86, 0.27, 0.10)
	fill.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	add_child(_bar)
	_sleep = ProgressBar.new()
	_sleep.show_percentage = false
	_sleep.max_value = 1.0
	_sleep.step = 0.0
	_sleep.custom_minimum_size = Vector2(520, 9)
	var purple: StyleBoxFlat = fill.duplicate()
	purple.bg_color = Color(0.66, 0.42, 0.95)
	_sleep.add_theme_stylebox_override("background", back)
	_sleep.add_theme_stylebox_override("fill", purple)
	add_child(_sleep)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_hint.add_theme_constant_override("outline_size", 5)
	add_child(_hint)
	hide()


func show_boss(b: Creatures.Beast, rules: Dictionary, delta: float) -> void:
	visible = b != null and not b.state in [Creatures.IDLE, Creatures.ROAM]
	if not visible:
		_bar.value = 1.0
		return
	_name.text = str(rules.name).to_upper()
	if _marks.is_empty():
		for limit: float in rules.stages:
			var mark: ColorRect = ColorRect.new()
			mark.color = Color(0, 0, 0, 0.7)
			mark.size = Vector2(3, 16)
			mark.position = Vector2(520.0 * limit - 1.5, 0)
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_bar.add_child(mark)
			_marks.append(mark)
	# The bar runs after the real value, so that every hit can be seen.
	_bar.value = lerpf(_bar.value, b.health / b.max_health, 1.0 - exp(-delta * 7.0))
	_sleep.visible = b.torpor > 0.0
	_sleep.value = b.torpor / float(rules.get("tame", {}).get("torpor", Tames.DEFAULTS.torpor))
	_hint.text = "Worn out: hit it now!" if b.state == Creatures.WORN_OUT else ""
