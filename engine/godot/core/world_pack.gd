class_name WorldPack
extends RefCounted
## One time period of the game: its dinosaurs, plants, boss and special rules, in worlds/ID/.
## Files in data/ are shared by all periods. A period may add to them or change them with a file of the same name in worlds/ID/data/.

const FIRST: String = "early_cretaceous"
const SHARED: String = "res://shared/data/"
const FOLDER: String = "res://shared/worlds/"

static var current: String = FIRST


## All periods in the order of the story: [{id, name, order, years, status}]
static func list() -> Array:
	var out: Array = []
	for id: String in DirAccess.get_directories_at(FOLDER):
		var info: Dictionary = about(id)
		if not info.is_empty():
			out.append(info)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.order) < int(b.order))
	return out


static func about(id: String) -> Dictionary:
	var info: Dictionary = _json(FOLDER + id + "/world.json") if id.is_valid_filename() else {}
	if not info.is_empty():
		info["id"] = id
	return info


## False when this build does not have that period.
static func use(id: String) -> bool:
	if about(id).is_empty():
		return false
	current = id
	return true


## The creature that waits at the center of the Earth in this period, or "" while there is none yet.
static func boss(id: String = "") -> String:
	return str(about(id if id != "" else current).get("lair", ""))


## A content file such as "creatures", the shared one combined with the one of this period.
static func read(file: String, id: String = "") -> Dictionary:
	return combine(_json(SHARED + file + ".json"), _json(FOLDER + (id if id != "" else current) + "/data/" + file + ".json"))


## Dictionaries are combined key by key. Anything else is replaced, and null takes a shared entry away.
static func combine(shared: Dictionary, own: Dictionary) -> Dictionary:
	var out: Dictionary = shared.duplicate(true)
	for key: Variant in own:
		if own[key] == null:
			out.erase(key)
		elif own[key] is Dictionary and out.get(key) is Dictionary:
			out[key] = combine(out[key], own[key])
		else:
			out[key] = own[key]
	return out


static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	push_error("This file is broken: " + path)
	return {}
