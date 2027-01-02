class_name BugSender
extends Node
## Keeps a copy of the report on this computer, then opens the GitHub page with the report filled in.
## Nothing is posted by the game: the player presses Create on GitHub, with their own account.

signal done(opened: bool, text: String)

var folder: String = BugReport.FOLDER
var last_copy: String = ""
var last_url: String = ""
var opener: Callable = OS.shell_open     # tests replace it, so no browser opens


func send(report: Dictionary) -> void:
	last_copy = BugReport.save_copy(report, folder)
	last_url = BugReport.issue_url(report)
	var opened: bool = opener.call(last_url) == OK
	done.emit(opened, "Your browser is opening GitHub with the report filled in. Check it there and press Create to post it. A copy is saved on this computer." if opened
		else "Your browser could not be opened, so the report was saved on this computer instead.")
