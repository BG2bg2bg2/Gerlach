class_name CraftList
extends VBoxContainer

signal craft_requested(recipe: String)

var _recipes: Dictionary = {}
var _items: Dictionary = {}
var _rows: Dictionary = {}


func setup(recipes: Dictionary, items: Dictionary) -> void:
	_recipes = recipes
	_items = items
	_rows = {}

	for node: Node in get_children():
		remove_child(node)
		node.queue_free()

	add_theme_constant_override("separation", 10)

	for recipe: String in _recipes:
		add_child(_build_row(recipe))


func show_owned(own: Dictionary) -> void:
	for recipe: String in _rows:
		var row: Dictionary = _rows[recipe]
		var needs_label: Label = row["needs"]
		var button: Button = row["button"]

		var recipe_entry: Dictionary = _recipes.get(recipe, {})
		var needs: Dictionary = recipe_entry.get("needs", {})
		var status: String = CraftRules.check(own, recipe, _recipes, _items)

		var parts: PackedStringArray = PackedStringArray()
		for ing: String in needs:
			var need: int = int(needs[ing])
			var have: int = 0
			if own.has(ing):
				have = int(own[ing])
			parts.append("%s %d/%d" % [_display_name(ing), have, need])

		needs_label.text = "   ".join(parts)

		if status == "ok" or status == "full":
			needs_label.add_theme_color_override("font_color", Color("9be08a"))
		else:
			needs_label.add_theme_color_override("font_color", Color("ff9a8a"))

		button.disabled = status != "ok"
		if status == "full":
			button.text = "Have it"
		else:
			button.text = "Craft"


func set_icon(item: String, icon: Texture2D) -> void:
	if not _rows.has(item):
		return
	var row: Dictionary = _rows[item]
	var icon_rect: TextureRect = row["icon"]
	icon_rect.texture = icon


func _build_row(recipe: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 10)

	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)

	var icon: TextureRect = TextureRect.new()
	icon.custom_minimum_size = Vector2(48, 48)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var name_label: Label = Label.new()
	var makes: int = int(_recipes[recipe].get("makes", 1))
	name_label.text = _display_name(recipe) + ("  x%d" % makes if makes > 1 else "")
	name_label.add_theme_font_size_override("font_size", 17)

	var needs_label: Label = Label.new()
	needs_label.text = ""
	needs_label.add_theme_font_size_override("font_size", 14)

	column.add_child(name_label)
	column.add_child(needs_label)

	var button: Button = Button.new()
	button.text = "Craft"
	button.custom_minimum_size = Vector2(84, 38)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(craft_requested.emit.bind(recipe))

	box.add_child(icon)
	box.add_child(column)
	box.add_child(button)

	margin.add_child(box)
	panel.add_child(margin)

	_rows[recipe] = {"icon": icon, "needs": needs_label, "button": button}
	return panel


func _display_name(id: String) -> String:
	var info: Dictionary = _items.get(id, {})
	if info.has("name"):
		return String(info["name"])
	return id
