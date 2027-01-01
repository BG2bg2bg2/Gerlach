class_name Bag extends RefCounted
## What someone carries: item id -> how many.

var items := {}

func _init(from: Dictionary = {}) -> void:
	for k: String in from:
		add(k, int(from[k]))

func count(id: String) -> int:
	return items.get(id, 0)

func add(id: String, n: int) -> void:
	if n > 0:
		items[id] = count(id) + n

func take(id: String, n: int) -> bool:
	if n < 0 or count(id) < n:
		return false
	if count(id) == n:
		items.erase(id)
	else:
		items[id] -= n
	return true

func can_craft(cost: Dictionary) -> bool:
	for k: String in cost:
		if count(k) < int(cost[k]):
			return false
	return true

func craft(cost: Dictionary, makes: String) -> bool:
	if not can_craft(cost):
		return false
	for k: String in cost:
		take(k, int(cost[k]))
	add(makes, 1)
	return true

func pour_into(other: Bag) -> void:
	for k: String in items:
		other.add(k, items[k])
	items.clear()
