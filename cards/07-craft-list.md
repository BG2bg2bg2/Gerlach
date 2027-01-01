TASK: Write a Godot 4.7 typed GDScript control that lists crafting recipes.
FILE TO WRITE: ui/craft_list.gd

CONTEXT: another script calls setup once and show_owned whenever the player's items change.
recipes: {"spear": {"makes": 1, "needs": {"wood": 3, "stone": 2}}}
items: {"spear": {"name": "Stone spear", "stack": 1}, "wood": {"name": "Wood", "stack": 999}}
own: item name -> count, for example {"wood": 3}
A script class CraftRules already exists with: static func check(own: Dictionary, recipe: String, recipes: Dictionary, items: Dictionary) -> String, returning "ok", "missing", "full" or "unknown".

RULES:
- First lines: `class_name CraftList` then `extends VBoxContainer`
- signal craft_requested(recipe: String)
- func setup(recipes: Dictionary, items: Dictionary) -> void
  Removes old children, then builds one row per recipe, in dictionary order. add_theme_constant_override("separation", 10) on this control.
- One row is a PanelContainer holding a MarginContainer (all four margins 10) holding an HBoxContainer (separation 12) with:
  1. TextureRect, custom_minimum_size Vector2(48, 48), expand_mode = TextureRect.EXPAND_IGNORE_SIZE, stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
  2. VBoxContainer that expands horizontally, with a Label for the item name (font size 17) and a Label for the ingredients (font size 14)
  3. Button "Craft", minimum size Vector2(84, 38), size_flags_vertical = Control.SIZE_SHRINK_CENTER, focus_mode = Control.FOCUS_NONE
- func show_owned(own: Dictionary) -> void
  Ingredient text looks like "Wood 1/3   Stone 2/2" (owned/needed, item display names, three spaces between).
  The ingredient label colour ("font_color" override) is Color("9be08a") when check gives "ok" or "full", otherwise Color("ff9a8a").
  The button is disabled unless check gives "ok". Button text is "Have it" when check gives "full", otherwise "Craft".
- func set_icon(item: String, icon: Texture2D) -> void : sets the TextureRect texture of the row that makes this item, if there is one.
- Pressing the button emits craft_requested(recipe).
- Keep rows in a Dictionary: recipe -> {"icon": TextureRect, "needs": Label, "button": Button}
- When connecting the button inside a loop, use craft_requested.emit.bind(recipe).
- Use explicit types. Never use := on a value read from a Dictionary.

MUST NOT: use _process, load files, or change item counts.
OUTPUT: the full file only.
