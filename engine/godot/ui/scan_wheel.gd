class_name ScanWheel
extends Control
## A round menu to pick what to scan for. Move the mouse or scroll to choose.

var names: Array[String] = []
var colors: Array[Color] = []
var chosen: int = 0
var _pointer: Vector2 = Vector2.ZERO

const INNER: float = 62.0
const OUTER: float = 170.0
const DEAD_ZONE: float = 22.0
const MAX_POINTER: float = 80.0
const GAP: float = 0.02
const ARC_STEPS: int = 16
const DOT_RADIUS: float = 13.0
const DOT_LIFT: float = 14.0
const LABEL_DROP: float = 24.0
const LABEL_WIDTH: float = 110.0
const LABEL_SIZE: int = 15
const CENTRE_WIDTH: float = 120.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func setup(p_names: Array[String], p_colors: Array[Color]) -> void:
	names.clear()
	for entry: String in p_names:
		names.append(entry)
	colors.clear()
	for entry: Color in p_colors:
		colors.append(entry)
	chosen = 0


func open(current: int) -> void:
	chosen = current
	_pointer = Vector2.ZERO
	show()
	queue_redraw()


func close() -> int:
	hide()
	return chosen


func move(relative: Vector2) -> void:
	_pointer = _pointer + relative
	_pointer = _pointer.limit_length(MAX_POINTER)
	if names.size() > 0 and _pointer.length() > DEAD_ZONE:
		chosen = segment_at(_pointer.normalized(), names.size())
	queue_redraw()


func step(turn: int) -> void:
	if names.size() < 1:
		return
	chosen = posmod(chosen + turn, names.size())
	_pointer = Vector2.ZERO
	queue_redraw()


static func segment_at(direction: Vector2, count: int) -> int:
	if count < 1:
		return 0
	var slice: float = TAU / float(count)
	var angle: float = atan2(direction.y, direction.x) + (PI * 0.5)
	var index: int = int(floor((angle + slice * 0.5) / slice))
	return posmod(index, count)


func _draw() -> void:
	if names.size() < 1:
		return
	var centre: Vector2 = size * 0.5
	var count: int = names.size()
	var slice: float = TAU / float(count)
	var mid_radius: float = (INNER + OUTER) * 0.5
	var font: Font = get_theme_default_font()
	for i: int in count:
		var start: float = -PI * 0.5 + (float(i) - 0.5) * slice + GAP
		var end: float = -PI * 0.5 + (float(i) + 0.5) * slice - GAP
		var outer: float = OUTER
		var fill: Color = Color(0.06, 0.07, 0.08, 0.72)
		var tint: Color = Color.WHITE
		if i < colors.size():
			tint = colors[i]
		if i == chosen:
			outer = OUTER + 10.0
			var dark: Color = tint.darkened(0.35)
			fill = Color(dark.r, dark.g, dark.b, 0.92)
		var points: PackedVector2Array = PackedVector2Array()
		for s: int in ARC_STEPS + 1:
			var a: float = start + (end - start) * float(s) / float(ARC_STEPS)
			points.append(centre + Vector2(cos(a), sin(a)) * outer)
		for s: int in ARC_STEPS + 1:
			var b: float = end + (start - end) * float(s) / float(ARC_STEPS)
			points.append(centre + Vector2(cos(b), sin(b)) * INNER)
		draw_colored_polygon(points, fill)
		var mid_angle: float = (start + end) * 0.5
		var mid: Vector2 = centre + Vector2(cos(mid_angle), sin(mid_angle)) * mid_radius
		draw_circle(mid + Vector2(0.0, -DOT_LIFT), DOT_RADIUS, tint)
		draw_string(font, mid + Vector2(-LABEL_WIDTH * 0.5, LABEL_DROP), names[i], HORIZONTAL_ALIGNMENT_CENTER, LABEL_WIDTH, LABEL_SIZE, Color.WHITE)
	draw_string(font, centre + Vector2(-CENTRE_WIDTH * 0.5, -6.0), "Scan for", HORIZONTAL_ALIGNMENT_CENTER, CENTRE_WIDTH, 14, Color(0.78, 0.78, 0.8))
	if chosen >= 0 and chosen < names.size():
		draw_string(font, centre + Vector2(-CENTRE_WIDTH * 0.5, 16.0), names[chosen], HORIZONTAL_ALIGNMENT_CENTER, CENTRE_WIDTH, 16, Color.WHITE)
