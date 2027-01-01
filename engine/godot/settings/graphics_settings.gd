class_name GraphicsSettings
extends RefCounted

const KEY_RENDER_SCALE: String = "render_scale"
const KEY_VIEW_DISTANCE: String = "view_distance"
const KEY_LOD_DISTANCE: String = "lod_distance"
const KEY_SHADOWS: String = "shadows"
const KEY_SHADOW_DISTANCE: String = "shadow_distance"
const KEY_MSAA: String = "msaa"
const KEY_FOG: String = "fog"

const MIN_RENDER_SCALE: float = 0.25
const MAX_RENDER_SCALE: float = 2.0
const MIN_VIEW_DISTANCE: float = 64.0
const MAX_VIEW_DISTANCE: float = 4096.0
const MIN_LOD_DISTANCE: float = 16.0
const MAX_LOD_DISTANCE: float = 128.0
const MIN_SHADOW_DISTANCE: float = 0.0
const MAX_SHADOW_DISTANCE: float = 1000.0


## Reads a JSON file holding { preset_name: preset } and returns it.
static func load_presets(path: String) -> Dictionary:
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("GraphicsSettings: cannot read presets file '%s' (error %d)." % [path, FileAccess.get_open_error()])
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("GraphicsSettings: '%s' is not a JSON object of presets." % path)
		return {}
	return parsed as Dictionary


## Returns one message per problem found in a preset, empty when the preset is fine.
static func problems(preset: Dictionary) -> PackedStringArray:
	var issues: PackedStringArray = PackedStringArray()

	var message: String = _range_problem(KEY_RENDER_SCALE, preset.get(KEY_RENDER_SCALE), MIN_RENDER_SCALE, MAX_RENDER_SCALE)
	if not message.is_empty():
		issues.append(message)

	message = _range_problem(KEY_VIEW_DISTANCE, preset.get(KEY_VIEW_DISTANCE), MIN_VIEW_DISTANCE, MAX_VIEW_DISTANCE)
	if not message.is_empty():
		issues.append(message)

	message = _range_problem(KEY_LOD_DISTANCE, preset.get(KEY_LOD_DISTANCE), MIN_LOD_DISTANCE, MAX_LOD_DISTANCE)
	if not message.is_empty():
		issues.append(message)

	message = _bool_problem(KEY_SHADOWS, preset.get(KEY_SHADOWS))
	if not message.is_empty():
		issues.append(message)

	message = _range_problem(KEY_SHADOW_DISTANCE, preset.get(KEY_SHADOW_DISTANCE), MIN_SHADOW_DISTANCE, MAX_SHADOW_DISTANCE)
	if not message.is_empty():
		issues.append(message)

	message = _msaa_problem(KEY_MSAA, preset.get(KEY_MSAA))
	if not message.is_empty():
		issues.append(message)

	message = _bool_problem(KEY_FOG, preset.get(KEY_FOG))
	if not message.is_empty():
		issues.append(message)

	return issues


## Applies a validated preset; null targets are skipped.
static func apply(preset: Dictionary, viewport: Viewport, sun: DirectionalLight3D, env: Environment, terrain: Object) -> bool:
	var issues: PackedStringArray = problems(preset)
	if not issues.is_empty():
		push_error("GraphicsSettings: invalid preset, %d problem(s): %s" % [issues.size(), "; ".join(issues)])
		return false

	var render_scale: float = float(preset[KEY_RENDER_SCALE])
	var view_distance: int = int(preset[KEY_VIEW_DISTANCE])
	var lod_distance: float = float(preset[KEY_LOD_DISTANCE])
	var shadows: bool = bool(preset[KEY_SHADOWS])
	var shadow_distance: float = float(preset[KEY_SHADOW_DISTANCE])
	var msaa: int = int(preset[KEY_MSAA])
	var fog: bool = bool(preset[KEY_FOG])

	if viewport != null:
		viewport.scaling_3d_scale = render_scale
		viewport.msaa_3d = _msaa_mode(msaa)

	if sun != null:
		sun.shadow_enabled = shadows
		if shadows:
			sun.directional_shadow_max_distance = shadow_distance

	if env != null:
		env.fog_enabled = fog

	if terrain != null:
		terrain.set("view_distance", view_distance)
		terrain.set("lod_distance", lod_distance)

	return true


static func _range_problem(key: String, value: Variant, low: float, high: float) -> String:
	if value == null:
		return "'%s' is missing." % key
	if not (value is int) and not (value is float):
		return "'%s' must be a number, got %s." % [key, type_string(typeof(value))]
	var number: float = float(value)
	if number < low or number > high:
		return "'%s' must be between %s and %s, got %s." % [key, low, high, number]
	return ""


static func _bool_problem(key: String, value: Variant) -> String:
	if value == null:
		return "'%s' is missing." % key
	if not (value is bool):
		return "'%s' must be true or false, got %s." % [key, type_string(typeof(value))]
	return ""


static func _msaa_problem(key: String, value: Variant) -> String:
	if value == null:
		return "'%s' is missing." % key
	if not (value is int) and not (value is float):
		return "'%s' must be a number, got %s." % [key, type_string(typeof(value))]
	var number: int = int(value)
	if number != 0 and number != 2 and number != 4 and number != 8:
		return "'%s' must be 0, 2, 4 or 8, got %d." % [key, number]
	return ""


static func _msaa_mode(msaa: int) -> int:
	match msaa:
		2:
			return Viewport.MSAA_2X
		4:
			return Viewport.MSAA_4X
		8:
			return Viewport.MSAA_8X
	return Viewport.MSAA_DISABLED
