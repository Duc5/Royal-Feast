class_name Telemetry
extends Node
## Playtest logger for Level 4. Records what a player did and when, so the
## level's balance claims (about 2 minutes, at most one hint) can be checked
## against real sessions instead of guessed.
##
## Each session is appended to user://playtest_log.json as one object:
## {"started": unix time, "events": [{"t": seconds, "event": name, ...}],
##  "summary": {"hits": n, "undos": n, "resets": n, "scars": n, "hints": n,
##              "path_seconds": s, "glade_seconds": s, "choice": "kill"/"spare"}}

const LOG_PATH := "user://playtest_log.json"

var enabled: bool = true
var started: float = 0.0
var events: Array = []
var summary: Dictionary = {"hits": 0, "undos": 0, "resets": 0, "scars": 0, "hints": 0}
var written: bool = false


func _ready() -> void:
	started = Time.get_unix_time_from_system()
	# Tests and test scenes turn saving off; keep their runs out of the log.
	enabled = State.save_enabled


func seconds() -> float:
	return snappedf(Time.get_unix_time_from_system() - started, 0.1)


func log_event(name: String, details: Dictionary = {}) -> void:
	var entry := {"t": seconds(), "event": name}
	entry.merge(details)
	events.append(entry)
	match name:
		"hit": summary["hits"] += 1
		"undo": summary["undos"] += 1
		"reset": summary["resets"] += 1
		"scar": summary["scars"] += 1
		"hint": summary["hints"] += 1
		"briar_open": summary["path_seconds"] = seconds()
		"well_lit": summary["glade_seconds"] = seconds()
		"choice": summary["choice"] = details.get("choice", "")


func write() -> void:
	if not enabled or written or events.is_empty():
		return
	written = true
	var sessions: Array = []
	if FileAccess.file_exists(LOG_PATH):
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH))
		if old is Array:
			sessions = old
	sessions.append({"started": started, "events": events, "summary": summary})
	var file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(sessions, "  "))


func _exit_tree() -> void:
	write()
