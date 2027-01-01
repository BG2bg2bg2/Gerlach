TASK: Write a Godot 4.7 typed GDScript control that lists saved worlds for a game menu.
FILE TO WRITE: ui/world_list.gd

CONTEXT: another script calls show_worlds(list). list is an Array of Dictionaries: {"id": "abc", "name": "My world", "info": "2 h played, saved today"}

RULES:
- First lines: `class_name WorldList` then `extends VBoxContainer`
- signal create_requested(world_name: String)
- signal delete_requested(id: String)
- Everything is built in code in _ready(). No scene files. add_theme_constant_override("separation", 8)
- From top to bottom:
  1. An ItemList, custom_minimum_size Vector2(0, 150), size_flags_horizontal = Control.SIZE_EXPAND_FILL, select_mode single, allow_reselect true.
  2. A Label with text "No worlds yet. Type a name and make one." visible only when the list is empty. When the list is empty the ItemList is hidden.
  3. An HBoxContainer with a LineEdit (placeholder "Name for a new world", max_length 30, expands horizontally) and a Button "New world".
  4. A Button "Delete selected world", visible only when a world is selected.
- func show_worlds(list: Array) -> void : clears and refills the ItemList with "name   (info)". Remembers the ids in the same order. Selects the first entry if there is one.
- func select_id(id: String) -> void : selects the entry with that id, if it exists.
- func selected_id() -> String : id of the selected entry, or "".
- "New world" button, or Enter in the LineEdit (signal text_submitted): emit create_requested with the trimmed text, or "My world" if it is empty. Then clear the LineEdit.
- Delete needs two clicks: the first click changes the button text to "Really delete it? Click again". The second click emits delete_requested(selected id). Selecting another entry, or calling show_worlds, puts the button text back.
- Use explicit types. Never use := on a value read from a Dictionary or Array.

MUST NOT: read or write files, use timers, use _process.
OUTPUT: the full file only.
