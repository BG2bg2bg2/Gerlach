class_name Island extends RefCounted
## The starting island, made from a seed number: beach, jungle and one mountain, sea at height 0.

const SIZE := 1024
const HALF := 512
const RADIUS := 300.0
const LOW := -30.0

var world_seed: int
var heights := PackedFloat32Array()
var top := 0.0
var vein := FastNoiseLite.new()

func _init(s: int) -> void:
	world_seed = s
	var coast := _noise(s, 0.0055, 3)
	var hills := _noise(s + 1, 0.011, 4)
	var ridge := _noise(s + 2, 0.008, 4)
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	vein.seed = s + 3
	vein.frequency = 0.09
	heights.resize(SIZE * SIZE)
	for pz in SIZE:
		var z := pz if pz < HALF else pz - SIZE
		for px in SIZE:
			var x := px if px < HALF else px - SIZE
			var d := sqrt(float(x * x + z * z)) / RADIUS
			var t := 1.0 - d + coast.get_noise_2d(x, z) * 0.32 * smoothstep(1.35, 0.9, d)
			var h: float
			if t < 0.0:
				h = maxf(LOW, t * 110.0)
			else:
				h = minf(t, 0.14) * 24.0
				h += smoothstep(0.12, 0.45, t) * (7.0 + hills.get_noise_2d(x, z) * 9.0)
				h += pow(smoothstep(0.42, 0.98, t), 1.5) * (50.0 + ridge.get_noise_2d(x, z) * 22.0)
			heights[pz * SIZE + px] = h
			top = maxf(top, h)

func _noise(s: int, f: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = s
	n.frequency = f
	n.fractal_octaves = octaves
	return n

func image() -> Image:
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, heights.to_byte_array())

## The same land squeezed into 0..1, which is what the terrain generator wants.
## It skips everything outside [low(), low() + span()], so those must be the true limits.
func land_image() -> Image:
	var h := heights.duplicate()
	for i in h.size():
		h[i] = (h[i] - low()) / span()
	return Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, h.to_byte_array())

func low() -> float:
	return LOW - 2.0

func span() -> float:
	return top + 2.0 - low()

func _at(x: int, z: int) -> float:
	return heights[posmod(z, SIZE) * SIZE + posmod(x, SIZE)]

## Height of the untouched land.
func height(x: float, z: float) -> float:
	var ix := floori(x)
	var iz := floori(z)
	var fx := x - ix
	var fz := z - iz
	return lerpf(lerpf(_at(ix, iz), _at(ix + 1, iz), fx), lerpf(_at(ix, iz + 1), _at(ix + 1, iz + 1), fx), fz)

func on(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)

func steep(x: float, z: float) -> float:
	return Vector2(height(x + 1, z) - height(x - 1, z), height(x, z + 1) - height(x, z - 1)).length() * 0.5

## Where you wake up: the southern beach, a few steps from the water.
func spawn() -> Vector3:
	for z in range(HALF - 2, 0, -1):
		if height(0, z) > 1.3:
			return on(0, z)
	return on(0, 0)

func ground(p: Vector3) -> String:
	var s := height(p.x, p.z)
	return Ground.kind(s, s - p.y, vein.get_noise_3dv(p) * 1.6)
