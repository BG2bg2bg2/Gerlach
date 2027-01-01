class_name WorldSave
extends RefCounted
## Saved worlds on this computer, in the format from spec/save.md.

const FORMAT: int = 1
const FOLDER: String = "user://worlds"
const MAGIC: String = "DIGS"


static func list() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(FOLDER):
		return out
	for id: String in DirAccess.get_directories_at(FOLDER):
		var head: Dictionary = _read_json("%s/%s/world.json" % [FOLDER, id])
		if head.is_empty():
			continue
		var hours: float = float(head.get("played_s", 0.0)) / 3600.0
		var played: String = "%d min" % roundi(hours * 60.0) if hours < 1.0 else "%.1f h" % hours
		var period: String = str(WorldPack.about(str(head.get("pack", WorldPack.FIRST))).get("name", "unknown period"))
		out.append({"id": id, "name": str(head.name), "info": "%s, %s played, %d digs" % [period, played, int(head.get("digs", 0))], "saved_at": float(head.get("saved_at", 0.0))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.saved_at > b.saved_at)
	return out


static func create(world_name: String, world_seed: int = -1, pack: String = WorldPack.FIRST) -> String:
	var id: String = "%d-%04x" % [int(Time.get_unix_time_from_system()), randi() % 65536]
	var data: Dictionary = {
		"name": world_name, "pack": pack, "kind": "round", "seed": world_seed if world_seed >= 0 else randi() % 1000000,
		"terrain": PlanetWorld.TERRAIN_VERSION, "played_s": 0.0, "players": {}, "bags": [], "taken": [],
	}
	return id if write(id, data, PackedInt32Array()) == OK else ""


## {} if the world cannot be read. Otherwise its data, with the digs under "ops".
static func read(id: String) -> Dictionary:
	var folder: String = "%s/%s" % [FOLDER, id]
	for ending: String in ["", ".bak"]:
		var data: Dictionary = _read_json(folder + "/world.json" + ending, false)
		if data.is_empty() or int(data.get("format", 0)) != FORMAT:
			continue
		# The two files are swapped one after the other, so look for the digs that belong to this one.
		for other: String in ["", ".bak"]:
			var ops: Variant = _read_digs(folder + "/digs.bin" + other, int(data.digs))
			if ops != null:
				data["ops"] = ops
				data["pack"] = str(data.get("pack", WorldPack.FIRST))  # worlds from before there were periods
				return data
	return {}


static func write(id: String, data: Dictionary, ops: PackedInt32Array) -> Error:
	var folder: String = "%s/%s" % [FOLDER, id]
	DirAccess.make_dir_recursive_absolute(folder)
	data = data.duplicate()
	data.erase("ops")
	data["format"] = FORMAT
	data["saved_at"] = Time.get_unix_time_from_system()
	data["digs"] = ops.size() / DigRules.SIZE
	var f: FileAccess = FileAccess.open(folder + "/digs.bin.new", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(FORMAT)
	f.store_32(int(data.digs))
	f.store_buffer(ops.to_byte_array())
	var err: Error = f.get_error()
	f.close()
	var j: FileAccess = FileAccess.open(folder + "/world.json.new", FileAccess.WRITE)
	if err != OK or j == null:
		return err if err != OK else FileAccess.get_open_error()
	j.store_string(JSON.stringify(data, " ", true, true))
	err = j.get_error()
	j.close()
	if err != OK:
		return err  # For example a full disk. The old files are untouched.
	for file: String in ["digs.bin", "world.json"]:
		var path: String = folder + "/" + file
		if FileAccess.file_exists(path):
			if FileAccess.file_exists(path + ".bak"):
				DirAccess.remove_absolute(path + ".bak")
			DirAccess.rename_absolute(path, path + ".bak")
		err = DirAccess.rename_absolute(path + ".new", path)
		if err != OK:
			return err
	return OK


static func delete(id: String) -> void:
	var folder: String = "%s/%s" % [FOLDER, id]
	if id == "" or id.contains("/") or id.contains(".") or not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + file)
	DirAccess.remove_absolute(folder)


static func _read_json(path: String, try_backup: bool = true) -> Dictionary:
	if FileAccess.file_exists(path):
		var json: JSON = JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and json.data is Dictionary and json.data.has("seed"):
			return json.data
	return _read_json(path + ".bak", false) if try_backup else {}


static func _read_digs(path: String, wanted: int) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var raw: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if raw.size() != 12 + wanted * DigRules.SIZE * 4 or raw.slice(0, 4).get_string_from_ascii() != MAGIC:
		return null
	if raw.decode_u32(4) != FORMAT or raw.decode_u32(8) != wanted:
		return null
	return raw.slice(12).to_int32_array()
