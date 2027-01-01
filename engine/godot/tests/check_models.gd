extends SceneTree
## Do all 3D models have their colors? On a fresh computer they once came without. Run through tools/test.sh


func _initialize() -> void:
	var bad: int = 0
	var seen: int = 0
	for file: String in DirAccess.get_files_at("res://art/models"):
		if not file.ends_with(".glb"):
			continue
		seen += 1
		var packed: PackedScene = load("res://art/models/" + file)
		var missing: PackedStringArray = []
		if packed == null:
			missing.append("the model itself")
		else:
			var model: Node = packed.instantiate()
			for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				for i: int in m.mesh.get_surface_count():
					var skin: BaseMaterial3D = m.mesh.surface_get_material(i) as BaseMaterial3D
					if skin == null or skin.albedo_texture == null:
						missing.append("color of part %d" % i)
					elif skin.normal_enabled and skin.normal_texture == null:
						missing.append("bumps of part %d" % i)
					elif not skin.albedo_texture is CompressedTexture2D or (skin.albedo_texture as CompressedTexture2D).get_width() < 8:
						missing.append("a real color picture for part %d" % i)
			model.free()
		if not missing.is_empty():
			bad += 1
			print("MODEL %s is missing: %s" % [file, ", ".join(missing)])
	print("MODELS: %d checked, %d with problems" % [seen, bad])
	quit(1 if bad > 0 or seen == 0 else 0)
