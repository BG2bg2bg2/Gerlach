extends SceneTree
## Takes the pictures out of the 3D models before the engine imports them. The engine skips this itself on a fresh computer,
## because it finds the settings of the pictures (.png.import) and thinks the pictures are there too. Used by tools/import.sh


func _initialize() -> void:
	var folder: String = ProjectSettings.globalize_path("res://art/models/")
	for file: String in DirAccess.get_files_at(folder):
		if not file.ends_with(".glb"):
			continue
		var f: FileAccess = FileAccess.open(folder + file, FileAccess.READ)
		if f == null or f.get_32() != 0x46546C67:
			print("Not a model file: ", file)
			continue
		f.seek(12)
		var size: int = f.get_32()
		f.get_32()
		var about: Variant = JSON.parse_string(f.get_buffer(size).get_string_from_utf8())
		var data: int = 20 + size + 8
		if not about is Dictionary:
			continue
		for picture: Dictionary in about.get("images", []):
			var out: String = "%s%s_%s.png" % [folder, file.get_basename(), picture.get("name", "")]
			if not picture.has("bufferView") or not FileAccess.file_exists(out + ".import"):
				continue  # A new model: the engine unpacks it and makes the settings.
			var view: Dictionary = about.bufferViews[int(picture.bufferView)]
			f.seek(data + int(view.get("byteOffset", 0)))
			var bytes: PackedByteArray = f.get_buffer(int(view.byteLength))
			if FileAccess.file_exists(out) and FileAccess.get_file_as_bytes(out) == bytes:
				continue
			var w: FileAccess = FileAccess.open(out, FileAccess.WRITE)
			w.store_buffer(bytes)
			w.close()
			print("Unpacked ", out.get_file())
	quit()
