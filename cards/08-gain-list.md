TASK: Write a Godot 4.7 typed GDScript control that shows short "+4 Raw meat" messages.
FILE TO WRITE: ui/gain_list.gd

RULES:
- First lines: `class_name GainList` then `extends VBoxContainer`
- func _init() -> void : mouse_filter = Control.MOUSE_FILTER_IGNORE, add_theme_constant_override("separation", 4), alignment = BoxContainer.ALIGNMENT_END
- func gained(title: String, count: int, icon: Texture2D) -> void
  If a row with the same title is still showing, add count to it and restart its time. Otherwise add a new row at the bottom. At most 6 rows; remove the oldest when there are more.
- A row is an HBoxContainer (separation 8, size_flags_horizontal = Control.SIZE_SHRINK_END, mouse_filter ignore) with a TextureRect (custom_minimum_size Vector2(30, 30), expand_mode TextureRect.EXPAND_IGNORE_SIZE, stretch_mode TextureRect.STRETCH_KEEP_ASPECT_CENTERED, mouse_filter ignore) and a Label "+%d %s" % [count, title], font size 18, font_outline_color Color(0, 0, 0, 0.8), outline_size 5, font_color Color("ffe9b0").
- Each row lives 3.5 seconds. In the last 0.8 seconds modulate.a goes from 1 to 0. Then remove it with queue_free().
- Do the timing in _process(delta). Keep rows in an Array of Dictionaries: {"title": String, "count": int, "left": float, "row": HBoxContainer, "label": Label}. Loop backwards when removing.
- Use explicit types. Never use := on a value read from a Dictionary or Array.

MUST NOT: use timers, tweens or signals.
OUTPUT: the full file only.
