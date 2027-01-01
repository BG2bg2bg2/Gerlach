TASK: Write a Godot 4.7 typed GDScript Control that shows survival bars.
FILE TO WRITE: ui/survival_bars.gd

CONTEXT: another script calls show_stats(stats) about 10 times a second. stats is a Dictionary of floats:
{"health": 100, "stamina": 100, "food": 100, "water": 100, "breath": 100, "warmth": 24.0, "rest": 0.0}

RULES:
- First lines: `class_name SurvivalBars` then `extends VBoxContainer`
- Everything is built in code in _ready(). No scene files, images or fonts.
- Five rows, top to bottom: breath, health, stamina, food, water. Then one Label for temperature.
- Each row is an HBoxContainer with a Label (minimum width 76, text "Breath", "Health", "Stamina", "Food", "Water") and a ProgressBar.
- ProgressBar: min_value 0, max_value 100, step 0.0, show_percentage false, custom_minimum_size Vector2(180, 14), size_flags_vertical = Control.SIZE_SHRINK_CENTER
- Bar colours using add_theme_stylebox_override with StyleBoxFlat: "fill" is the row colour, "background" is Color(0, 0, 0, 0.45). Corner radius 4 on all corners for both.
  health Color("d64545"), stamina Color("e0c341"), food Color("d98a3d"), water Color("3d8fd9"), breath Color("a8e4f0")
- All labels: font size 15, font_outline_color Color(0, 0, 0, 0.8), outline_size 5.
- func show_stats(stats: Dictionary) -> void
  Set each bar's value. The breath row is visible only when breath is below 99.5.
  When a stat is below 20, that row's label colour becomes Color("ff8a7a"), otherwise Color.WHITE (add_theme_color_override "font_color").
  Temperature label text: "%d°C" of the rounded warmth, then a space and one word: "Freezing" if warmth <= -4, "Cold" if below 8, "Comfortable" up to 36, "Hot" above 36, "Burning" at 46 or more.
- mouse_filter must be Control.MOUSE_FILTER_IGNORE on this control and every child.
- Keep the rows in a Dictionary variable: name -> {"row": HBoxContainer, "label": Label, "bar": ProgressBar}
- Use explicit types. Never use := on a value read from a Dictionary.

MUST NOT: use _process, signals, or load any file.
OUTPUT: the full file only.
