class_name CraftRules
extends RefCounted


static func check(own: Dictionary, recipe: String, recipes: Dictionary, items: Dictionary) -> String:
	if not recipes.has(recipe):
		return "unknown"

	var entry: Dictionary = recipes[recipe]
	var needs: Dictionary = entry.get("needs", {})

	for key in needs:
		var want: int = int(needs[key])
		var have: int = int(own.get(key, 0))
		if have < want:
			return "missing"

	var makes: int = int(entry.get("makes", 1))
	var stack: int = 1
	if items.has(recipe):
		var item: Dictionary = items[recipe]
		stack = int(item.get("stack", 1))

	var owned: int = int(own.get(recipe, 0))
	if owned + makes > stack:
		return "full"

	return "ok"


static func craft(own: Dictionary, recipe: String, recipes: Dictionary) -> Dictionary:
	var out: Dictionary = own.duplicate(true)
	if not recipes.has(recipe):
		return out

	var entry: Dictionary = recipes[recipe]
	var needs: Dictionary = entry.get("needs", {})

	for key in needs:
		var want: int = int(needs[key])
		var have: int = int(out.get(key, 0))
		var left: int = have - want
		if left <= 0:
			out.erase(key)
		else:
			out[key] = left

	var makes: int = int(entry.get("makes", 1))
	var current: int = int(out.get(recipe, 0))
	out[recipe] = current + makes

	return out
