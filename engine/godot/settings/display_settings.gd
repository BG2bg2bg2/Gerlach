class_name DisplaySettings
extends RefCounted
## Window, size and the other choices of this computer, kept in user://settings.json.
## In a window the size is the size of the window. In both fullscreen modes the picture always fills the screen and the size
## says how finely the 3D world is drawn; the desktop itself is never changed, and text stays sharp.

const FILE: String = "user://settings.json"
const MODES: Array[String] = ["windowed", "borderless", "fullscreen"]
const TITLES: Dictionary = {"windowed": "Windowed", "borderless": "Windowed fullscreen", "fullscreen": "Fullscreen"}
const SIZES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(2560, 1080),
	Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 2160), Vector2i(5120, 1440),
]
## Always offered, on every screen and in every mode.
const UHD: Vector2i = Vector2i(3840, 2160)

static var mode: String = "windowed"
static var size: Vector2i = Vector2i(1280, 720)
static var preset: String = "medium"
static var volume: float = 0.8
static var file: String = FILE


static func load_all() -> void:
	if not FileAccess.file_exists(file):
		return
	var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not all is Dictionary:
		return
	if str(all.get("mode", "")) in MODES:
		mode = str(all.mode)
	var wide: int = int(all.get("width", 0))
	var high: int = int(all.get("height", 0))
	if wide >= 640 and high >= 360 and wide <= 16384 and high <= 16384:
		size = Vector2i(wide, high)
	if str(all.get("preset", "")) in ["low", "medium", "high"]:
		preset = str(all.preset)
	volume = clampf(float(all.get("volume", volume)), 0.0, 1.0)


static func save_all() -> void:
	var f: FileAccess = FileAccess.open(file, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"mode": mode, "width": size.x, "height": size.y, "preset": preset, "volume": volume}))


## The sizes to pick from. 4K is always there: where it does not fit, the world is drawn finer than the screen or window shows.
static func choices(for_mode: String, screen: Vector2i, room: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = fitting(for_mode, screen, room)
	if not out.has(UHD):
		out.append(UHD)
	return out


## The sizes that fit: a window with its title bar on the screen; fullscreen ends with the screen's own size.
static func fitting(for_mode: String, screen: Vector2i, room: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for s: Vector2i in SIZES:
		if for_mode == "windowed":
			if s.x <= room.x and s.y <= room.y - 40:
				out.append(s)
		elif s.x < screen.x and s.y < screen.y and absf(float(s.x) / s.y - float(screen.x) / screen.y) < 0.03:
			out.append(s)
	if for_mode != "windowed" or out.is_empty():
		out.append(screen if for_mode != "windowed" else Vector2i(mini(1280, room.x), mini(720, room.y - 40)))
	return out


## The choice that comes closest to what was asked, for another screen or another mode.
static func closest(want: Vector2i, from: Array[Vector2i]) -> Vector2i:
	var best: Vector2i = from[0]
	for s: Vector2i in from:
		if absi(s.y - want.y) * 10 + absi(s.x - want.x) < absi(best.y - want.y) * 10 + absi(best.x - want.x):
			best = s
	return best


## The real size of a window: what was asked, or the largest of the same shape that fits with its title bar.
static func window_size(want: Vector2i, room: Vector2i) -> Vector2i:
	var fit: float = minf(1.0, minf(float(room.x) / want.x, float(room.y - 40) / want.y))
	return want if fit >= 1.0 or fit <= 0.0 else Vector2i(Vector2(want) * fit)


## How finely the 3D world is drawn compared with the screen or the window. The engine can do at most 2.
static func share(screen: Vector2i, room: Vector2i = Vector2i.ZERO) -> float:
	var shown: int = window_size(size, room).y if mode == "windowed" else screen.y
	return 1.0 if shown <= 0 else clampf(float(size.y) / shown, 0.25, 2.0)


## Where to start after a change of mode: the screen's own size in fullscreen, a window that really fits otherwise.
static func start_size(window: Window) -> Vector2i:
	var n: int = window.current_screen
	var screen: Vector2i = DisplayServer.screen_get_size(n)
	return screen if mode != "windowed" else closest(size, fitting(mode, screen, DisplayServer.screen_get_usable_rect(n).size))


static func choices_now(window: Window) -> Array[Vector2i]:
	var n: int = window.current_screen
	return choices(mode, DisplayServer.screen_get_size(n), DisplayServer.screen_get_usable_rect(n).size)


static func apply(window: Window) -> void:
	size = closest(size, choices_now(window))
	match mode:
		"fullscreen":
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		"borderless":
			window.mode = Window.MODE_FULLSCREEN
		_:
			window.mode = Window.MODE_WINDOWED
			# The system needs a moment to bring the window back before it can get a new size.
			await window.get_tree().process_frame
			await window.get_tree().process_frame
			if mode != "windowed":
				return
			window.borderless = false
			var room: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
			var real: Vector2i = window_size(size, room.size)
			window.size = real
			window.position = room.position + Vector2i((room.size.x - real.x) / 2, maxi(32, (room.size.y - real.y) / 2))
