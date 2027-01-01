class_name BugReport
extends RefCounted
## A bug report that a player writes in the game. Nothing leaves the computer unless the player presses Send,
## and the game log and world details only go along when the player ticks them. See tools/bug_inbox/README.md.
##
## Reports go to the project's public GitHub Issues: the game opens the "new issue" page in the player's browser with the
## report filled in, and the player presses Create there. So the game holds no key, and the player sees everything first.

const SCHEMA: int = 1
const KIND: String = "dino-bug-report"
const MAX_TEXT: int = 2000          # letters a player can write
const MAX_LOG: int = 48000          # bytes from the end of the game log
const FOLDER: String = "user://bug_reports"
const KEEP: int = 20                # saved copies on this computer
const LOG_FILE: String = "user://logs/godot.log"
const ISSUES: String = "https://github.com/BG2bg2bg2/Gerlach/issues/new"
const TEMPLATE: String = "4-player-report.yml"
const MAX_URL: int = 7500          # browsers and GitHub refuse much longer addresses

static var _ipv4: RegEx
static var _ipv6: RegEx
static var _email: RegEx
static var _homes: RegEx


## Everything that would be sent, exactly. context comes from the game:
##   pack, graphics: always.  log_text: the log to use (tests), or read from the log file when missing.
##   world: {kind, seed, played_s, position, together}.  names: player names to take out of the log.
static func make(description: String, with_log: bool, with_world: bool, context: Dictionary) -> Dictionary:
	var report: Dictionary = {
		"schema": SCHEMA,
		"kind": KIND,
		"description": description.strip_edges().left(MAX_TEXT),
		"game": {"version": Updater.title(), "build": Updater.version(), "network": Session.VERSION},
		"period": str(context.get("pack", WorldPack.current)),
		"computer": {"system": OS.get_name(), "graphics": str(context.get("graphics", ""))},
	}
	if with_log:
		var text: String = str(context.log_text) if context.has("log_text") else log_tail(LOG_FILE)
		report["log"] = scrub(text, context.get("names", []))
	if with_world and context.get("world") is Dictionary and not context.world.is_empty():
		var w: Dictionary = context.world
		var at: Vector3 = w.get("position", Vector3.ZERO)
		report["world"] = {
			"kind": str(w.get("kind", "")), "seed": int(w.get("seed", 0)),
			"played_min": roundi(float(w.get("played_s", 0.0)) / 60.0),
			"position": [snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1)],
			"together": bool(w.get("together", false)),
		}
	return report


## The last part of the log, starting at a whole line.
static func log_tail(path: String, limit: int = MAX_LOG) -> String:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var size: int = f.get_length()
	f.seek(maxi(0, size - limit))
	var text: String = f.get_buffer(mini(size, limit)).get_string_from_utf8()
	if size > limit:
		var cut: int = text.find("\n")
		text = text.substr(cut + 1) if cut >= 0 else text
	return text


## Takes out what could say who or where the player is: user folders, network addresses, e-mail addresses and names.
static func scrub(text: String, names: Array = []) -> String:
	if _ipv4 == null:
		_ipv4 = RegEx.create_from_string("\\b(?:\\d{1,3}\\.){3}\\d{1,3}\\b")
		_ipv6 = RegEx.create_from_string("(?i)\\b(?:[0-9a-f]{0,4}:){3,7}[0-9a-f]{1,4}\\b|::1\\b")
		_email = RegEx.create_from_string("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}")
		# C:\Users\NAME, C:/Users/NAME, /home/NAME, /Users/NAME
		_homes = RegEx.create_from_string("(?i)([A-Z]:[\\\\/]+Users[\\\\/]+|/home/|/Users/)[^\\\\/\\s\"']+")
	for key: String in ["USERPROFILE", "HOME"]:
		var home: String = OS.get_environment(key)
		if home.length() > 3:
			text = text.replace(home, "~").replace(home.replace("\\", "/"), "~")
	text = _homes.sub(text, "$1<user>", true)
	for key: String in ["USERNAME", "USER", "COMPUTERNAME", "HOSTNAME"]:
		var who: String = OS.get_environment(key)
		if who.length() >= 3:
			text = _replace_word(text, who, "<user>")
	text = _email.sub(text, "<email>", true)
	text = _ipv4.sub(text, "<address>", true)
	text = _ipv6.sub(text, "<address>", true)
	for n: Variant in names:
		var s: String = str(n).strip_edges()
		if s.length() >= 2 and s != "Player":
			text = _replace_word(text, s, "<player>")
	return text


static func _replace_word(text: String, word: String, with: String) -> String:
	var r: RegEx = RegEx.create_from_string("(?i)(?<![A-Za-z0-9])" + _escape(word) + "(?![A-Za-z0-9])")
	return r.sub(text, with, true) if r.is_valid() else text.replacen(word, with)


static func _escape(s: String) -> String:
	var out: String = ""
	for c: String in s:
		out += ("\\" + c) if "\\^$.|?*+()[]{}/-".contains(c) else c
	return out


## The GitHub page that opens with the report filled in. The player checks it and presses Create there,
## so the game never holds a key or password. Everything on it is public. Fields match .github/ISSUE_TEMPLATE/4-player-report.yml.
static func issue_url(report: Dictionary) -> String:
	var f: Dictionary = issue_fields(report)
	var url: String = ISSUES + "?template=" + TEMPLATE
	for key: String in ["title", "what", "version", "computer", "world"]:
		if f.has(key):
			url += "&%s=%s" % [key, str(f[key]).uri_encode()]
	if f.has("log"):
		# A web address has a length limit, so only the newest lines that fit go along.
		var lines: PackedStringArray = str(f.log).split("\n")
		var room: int = MAX_URL - url.length() - 5
		var start: int = 0
		while start < lines.size() and "\n".join(lines.slice(start)).uri_encode().length() > room:
			start += maxi(1, (lines.size() - start) / 8)
		if start < lines.size():
			url += "&log=" + "\n".join(lines.slice(start)).uri_encode()
	return url


## The report as the fields of the GitHub form, exactly as the player will see them.
static func issue_fields(report: Dictionary) -> Dictionary:
	var first: String = str(report.description).split("\n")[0].strip_edges()
	var f: Dictionary = {
		"title": "Player report: " + (first.left(60) + ("..." if first.length() > 60 else "")),
		"what": str(report.description),
		"version": "%s (build %d), %s" % [report.game.version, int(report.game.build), report.period],
		"computer": "%s, graphics %s" % [report.computer.system, report.computer.graphics],
	}
	if report.has("world"):
		var w: Dictionary = report.world
		f["world"] = "kind: %s\nseed: %d\nplayed: %d min\nposition: %s\nplaying together: %s" % [w.kind, int(w.seed), int(w.played_min), str(w.position), "yes" if w.together else "no"]
	if report.has("log"):
		f["log"] = str(report.log)
	return f


## What the preview shows: the same fields, in the order of the form.
static func issue_text(report: Dictionary) -> String:
	var f: Dictionary = issue_fields(report)
	var names: Dictionary = {"title": "Title", "what": "What happened?", "version": "Game version", "computer": "Computer and graphics",
		"world": "World details", "log": "End of the game log"}
	var out: String = "Everything below will be public on GitHub.\n"
	for key: String in names:
		if f.has(key):
			out += "\n--- %s ---\n%s\n" % [names[key], f[key]]
	return out


## Keeps a copy on this computer, so a report is never lost. Returns the file, or "" if that failed.
static func save_copy(report: Dictionary, folder: String = FOLDER) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var stamp: String = Time.get_datetime_string_from_system(true).replace(":", "-")
	var path: String = "%s/%s-%04x.json" % [folder, stamp, randi() % 65536]
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	var old: PackedStringArray = DirAccess.get_files_at(folder)
	old.sort()
	for i: int in maxi(0, old.size() - KEEP):
		DirAccess.remove_absolute(folder.path_join(old[i]))
	return path
