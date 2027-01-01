class_name Ground extends RefCounted
## What the ground is made of. surface = height of the untouched land there, depth = metres below it.

## How many pieces one dig gives. Never more than filling the same hole costs, so nobody gets rich by digging in circles.
static func gives(radius: float) -> int:
	return maxi(1, roundi(2.0 * radius * radius * radius))

static func kind(surface: float, depth: float, vein := 0.0) -> String:
	if surface > 58.0 or depth > 3.0:
		return "ore" if depth > 9.0 and vein > 0.55 else "stone"
	return "sand" if surface < 3.4 else "dirt"
