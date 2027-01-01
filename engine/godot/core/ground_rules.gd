class_name GroundRules
extends RefCounted


static func allowed(tool: Dictionary, ground: Dictionary) -> bool:
	var tool_level: float = float(tool["level"])
	var ground_level: float = float(ground["level"])
	return tool_level >= ground_level


static func _radius_factor(radius: float) -> float:
	var scaled: float = radius / 1.5
	return scaled * scaled


static func dig_seconds(tool: Dictionary, ground: Dictionary, radius: float) -> float:
	var hardness: float = float(ground["hardness"])
	var speed: float = float(tool["speed"])
	var factor: float = _radius_factor(radius)
	var floored: float = maxf(0.35, factor)
	return 1.92 * hardness / speed * floored


static func amount(radius: float) -> int:
	var value: float = 3.0 * _radius_factor(radius)
	var whole: int = roundi(value)
	return maxi(whole, 1)


static func share_out(total_amount: int, counts: Dictionary, total: int) -> Dictionary:
	var result: Dictionary = {}
	if counts.is_empty() or total <= 0:
		return result
	var top_name: String = ""
	var top_count: int = 0
	for key in counts.keys():
		var ground_name: String = str(key)
		var raw: float = float(counts[key])
		var count: int = roundi(raw)
		if count > top_count:
			top_count = count
			top_name = ground_name
		if count <= 0:
			continue
		var share: float = float(total_amount) * float(count) / float(total)
		var whole: int = roundi(share)
		if whole > 0:
			result[ground_name] = whole
	if result.is_empty() and top_count > 0:
		result[top_name] = 1
	return result
