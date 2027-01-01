TASK: Write a Godot 4.7 typed GDScript file: a round selection wheel drawn over a first-person game.
FILE TO WRITE: ui/scan_wheel.gd

RULES:
- First lines: `class_name ScanWheel` then `extends Control`
- var names: Array[String] = [] ; var colors: Array[Color] = [] ; var chosen: int = 0 ; var _pointer: Vector2 = Vector2.ZERO
- const INNER: float = 62.0 ; const OUTER: float = 170.0 ; const DEAD_ZONE: float = 22.0 ; const MAX_POINTER: float = 80.0
- func _ready() -> void: set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT), mouse_filter = Control.MOUSE_FILTER_IGNORE, hide().
- func setup(p_names: Array[String], p_colors: Array[Color]) -> void: stores copies, sets chosen = 0.
- func open(current: int) -> void: chosen = current, _pointer = Vector2.ZERO, show(), queue_redraw().
- func close() -> int: hide() and return chosen.
- func move(relative: Vector2) -> void: adds to _pointer, limits it with limit_length(MAX_POINTER). If its length is above DEAD_ZONE, chosen becomes the segment it points at. Then queue_redraw().
- func step(turn: int) -> void: chosen = posmod(chosen + turn, names.size()); _pointer = Vector2.ZERO; queue_redraw(). Do nothing if names is empty.
- static func segment_at(direction: Vector2, count: int) -> int:
  Segment 0 is centred straight up (direction (0, -1)); numbers go clockwise; every segment is TAU / count wide. Right is (1, 0), down is (0, 1). Return 0 if count < 1.
- func _draw() -> void: nothing if names is empty. Centre is size * 0.5. For every segment draw:
  - a filled ring piece between INNER and OUTER as one polygon (draw_colored_polygon, 16 steps per arc, a gap of 0.02 radians on both sides), color Color(0.06, 0.07, 0.08, 0.72); the chosen one is colors[i] darkened by 0.35 with alpha 0.92, and its outer radius is OUTER + 10.
  - a filled circle of radius 13 in colors[i] at the middle radius, 14 px above the middle point.
  - the name, centred horizontally on the middle point, baseline 24 px below it, font size 15, white, using get_theme_default_font(), draw_string with HORIZONTAL_ALIGNMENT_CENTER and a width of 110.
  Then in the centre of the wheel the text "Scan for" (font size 14, light grey, baseline 6 px above the centre) and names[chosen] (font size 16, white, baseline 16 px below the centre), both centred with a width of 120.
- Use explicit types everywhere. Never use := .

MUST NOT: print, load files, read input, handle events, use signals.
OUTPUT: the full file only.
