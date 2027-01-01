class_name Updater
extends Node
## Keeps the game up to date. Looks for a newer stable version, downloads it quietly and puts it in place when the game closes.
## Which version is stable is written in stable.json, in the GitHub release "dino-stable". Only tools/release.sh changes it.
## That address does not depend on a branch and still works when the GitHub project gets another name.

signal news(text: String, button: String)   # something to show in the start menu; no button when it is empty

const STABLE: String = "https://github.com/BG2bg2bg2/Gerlach/releases/download/dino-stable/stable.json"
const FOLDER: String = "user://update"

var ready_version: int = 0                # build number, downloaded, checked and waiting to be put in place
var _asked: Dictionary = {}               # a version that needs the player's permission
var _http: HTTPRequest
var _source: String = STABLE
var _exe: String = OS.get_executable_path()


## The name people see, such as 1.0. The number below only decides what is newer.
static func title() -> String:
	return str(ProjectSettings.get_setting("application/config/version_name", str(version())))


static func version() -> int:
	return int(str(ProjectSettings.get_setting("application/config/version", "0")))


## source and exe are only given by tests.
func start(source: String = "", exe: String = "") -> void:
	if source != "":
		_source = source
	if exe != "":
		_exe = exe
	# What was replaced last time
	if FileAccess.file_exists(_exe + ".old"):
		DirAccess.remove_absolute(_exe + ".old")
	_http = HTTPRequest.new()
	_http.timeout = 20.0
	_http.max_redirects = 8
	add_child(_http)
	_look()


func _look() -> void:
	if _http.request(_source) != OK:
		return
	var got: Array = await _http.request_completed
	if got[0] != HTTPRequest.RESULT_SUCCESS or got[1] != 200:
		return  # No internet, for example. Playing goes on as always.
	var found: Variant = JSON.parse_string(got[3].get_string_from_utf8())
	if not good(found) or int(found.version) <= version():
		return
	if int(found.terrain) != PlanetWorld.TERRAIN_VERSION:
		_asked = found
		news.emit("Version %s is out, with new ground. Your saved worlds will NOT open in it." % _name(found), "Get it anyway")
		return
	_download(found)


static func _name(found: Dictionary) -> String:
	return str(found.get("name", int(found.version))).left(20)


## Is this a complete description of a version?
static func good(found: Variant) -> bool:
	return found is Dictionary and found.get("version") is float and found.get("terrain") is float and found.get("zip") is String and found.get("sha256") is String \
		and found.sha256.length() == 64 and (found.zip.begins_with("https://github.com/") or found.zip.begins_with("http://127.0.0.1:"))


func _download(found: Dictionary) -> void:
	news.emit("Getting version %s ..." % _name(found), "")
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var zip: String = FOLDER + "/new.zip"
	_http.timeout = 0.0
	_http.download_file = zip
	if _http.request(str(found.zip)) != OK:
		_give_up(found)
		return
	var got: Array = await _http.request_completed
	if got[0] != HTTPRequest.RESULT_SUCCESS or got[1] != 200 or FileAccess.get_sha256(zip) != str(found.sha256).to_lower():
		_give_up(found)
		return
	if not _unpack(zip):
		_give_up(found)
		return
	ready_version = int(found.version)
	news.emit("Version %s is ready. It is used the next time you start the game." % _name(found), "Restart now")


func _unpack(zip: String) -> bool:
	var reader: ZIPReader = ZIPReader.new()
	if reader.open(zip) != OK:
		return false
	var done: bool = false
	for name_in_zip: String in reader.get_files():
		if name_in_zip.get_file() == "DinoSpaceGame.exe":
			var bytes: PackedByteArray = reader.read_file(name_in_zip)
			var f: FileAccess = FileAccess.open(_exe + ".new", FileAccess.WRITE)
			if f != null and bytes.size() > 1000:
				done = f.store_buffer(bytes)
				f.close()
				done = done and FileAccess.get_sha256(_exe + ".new") == _sha(bytes)
	reader.close()
	DirAccess.remove_absolute(zip)
	return done


static func _sha(bytes: PackedByteArray) -> String:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()


func _give_up(found: Dictionary) -> void:
	if FileAccess.file_exists(_exe + ".new"):
		DirAccess.remove_absolute(_exe + ".new")
	news.emit("Version %s is out, but it could not be installed here. Get it from the download page." % _name(found), "Open the page")


## The button in the start menu. True when the game should close now and start again.
func pressed() -> bool:
	if ready_version > 0:
		return true
	if not _asked.is_empty():
		var found: Dictionary = _asked
		_asked = {}
		_download(found)
	else:
		OS.shell_open("https://github.com/BG2bg2bg2/Gerlach/releases/tag/dino-stable")
	return false


## Call this when the game closes. A running program cannot be replaced on Windows, but it can be renamed.
func put_in_place() -> bool:
	if ready_version == 0 or not FileAccess.file_exists(_exe + ".new"):
		return false
	if DirAccess.rename_absolute(_exe, _exe + ".old") != OK:
		return false
	if DirAccess.rename_absolute(_exe + ".new", _exe) != OK:
		DirAccess.rename_absolute(_exe + ".old", _exe)  # Back to how it was
		return false
	ready_version = 0
	return true
