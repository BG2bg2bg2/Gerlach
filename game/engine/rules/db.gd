class_name Db extends RefCounted
## Everything in data/ (items, recipes, creatures, things that grow). Plain JSON, no engine needed.

static var items := {}
static var recipes := {}
static var creatures := {}
static var nodes := {}
static var goals := []

static func read(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(d is Dictionary, "Cannot read " + path)
	return d

static func load_all() -> void:
	items = read("res://data/items.json")
	recipes = read("res://data/recipes.json")
	creatures = read("res://data/creatures.json")
	nodes = read("res://data/nodes.json")
	goals = JSON.parse_string(FileAccess.get_file_as_string("res://data/goals.json"))
