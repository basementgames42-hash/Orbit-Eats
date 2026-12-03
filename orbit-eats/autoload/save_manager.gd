extends Node
## Autosave, load, backup file and offline time calculation.
##
## File format (user://save.json):
##   {"version": 1, "saved_at": <unix seconds>, "checksum": <md5 of data>, "data": {...}}
## Every save first writes a temp file, then moves the previous save to
## save_backup.json, then renames the temp file into place. A save that fails
## to parse or whose checksum doesn't match falls back to the backup.
##
## Saving is disabled when running a scene from res://tests/ (or with the
## "--no-save" user argument) so tests never touch the player's save.

signal loaded
signal offline_earnings_ready(amount: int, seconds_away: float)

const VERSION := 2  # 2: per-planet progress (version 1 saves migrate on load)

var save_path: String = "user://save.json"
var enabled: bool = true
var has_loaded_save: bool = false
var last_saved_at: int = 0
## Offline earnings waiting for the player to collect (shown by the HUD).
var pending_offline: int = 0
var pending_offline_seconds: float = 0.0
var pending_offline_boosted: float = 0.0  # seconds of that a ×2 boost covered
## How long the player was away before this session/resume (for the
## 7-day twist refresher).
var last_away_seconds: float = 0.0

var _autosave_timer: float = 0.0
var _save_queued: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			enabled = false
	if OS.get_cmdline_user_args().has("--no-save"):
		enabled = false
	if enabled:
		load_game()
	# Save right after anything important is bought.
	for sig: Signal in [EventBus.unlock_purchased, EventBus.station_upgraded, EventBus.robot_upgraded]:
		sig.connect(func(_a: Variant = null, _b: Variant = null) -> void: queue_save())


func backup_path() -> String:
	return save_path.get_basename() + "_backup.json"


func _temp_path() -> String:
	return save_path.get_basename() + ".tmp"


func _process(delta: float) -> void:
	if not enabled or get_tree().paused:
		return
	_autosave_timer += delta
	if _autosave_timer >= _cfg("autosave_interval", 10.0):
		_autosave_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if not enabled:
		return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# Focus-out also covers a browser tab being switched away from.
			save_game()
		NOTIFICATION_APPLICATION_RESUMED:
			# Mobile: the app was backgrounded. Pay out the time away.
			_check_offline(int(Time.get_unix_time_from_system()) - last_saved_at)


## Debounced save (several unlocks in one frame write once).
func queue_save() -> void:
	if not enabled or _save_queued:
		return
	_save_queued = true
	(func() -> void:
		_save_queued = false
		save_game()).call_deferred()


func save_game() -> bool:
	if not enabled:
		return false
	var now := int(Time.get_unix_time_from_system())
	# Normalise through JSON first (ints become floats, keys become strings)
	# so the checksum matches what load_game() will read back.
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict(), "", true, true))
	var payload := {
		"version": VERSION,
		"saved_at": now,
		"checksum": _checksum(data),
		"data": data,
	}
	var f := FileAccess.open(_temp_path(), FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: can't write %s (%s)" % [_temp_path(), error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(payload, "\t", false, true))
	f.close()
	# Only a valid save may become the backup, so one corrupted file can never
	# overwrite the last good copy.
	if not _read_valid(save_path).is_empty():
		DirAccess.copy_absolute(save_path, backup_path())
	var err := DirAccess.rename_absolute(_temp_path(), save_path)
	if err != OK:
		push_error("SaveManager: rename failed (%s)" % error_string(err))
		return false
	last_saved_at = now
	return true


## Loads the main save, falling back to the backup. Returns true if a save was
## restored. Queues offline earnings for the time since it was written.
func load_game() -> bool:
	var payload := _read_valid(save_path)
	if payload.is_empty():
		payload = _read_valid(backup_path())
		if not payload.is_empty():
			push_warning("SaveManager: main save unreadable, restored the backup")
	if payload.is_empty():
		has_loaded_save = false
		last_saved_at = int(Time.get_unix_time_from_system())
		return false
	GameState.from_dict(payload["data"])
	has_loaded_save = true
	last_saved_at = int(payload.get("saved_at", Time.get_unix_time_from_system()))
	loaded.emit()
	_check_offline(int(Time.get_unix_time_from_system()) - last_saved_at)
	return true


## Returns the parsed payload if the file exists, parses, and its checksum
## matches; otherwise {}.
func _read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	var parsed: Variant = json.data
	if not (parsed is Dictionary) or not parsed.has("data") or not (parsed["data"] is Dictionary):
		return {}
	if int(parsed.get("version", 0)) > VERSION:
		return {}
	if str(parsed.get("checksum", "")) != _checksum(parsed["data"]):
		return {}
	return parsed


func _checksum(data: Dictionary) -> String:
	# Sorted keys and full float precision so the hash survives a round trip.
	return JSON.stringify(data, "", true, true).md5_text()


func _check_offline(seconds_away: int) -> void:
	seconds_away = maxi(0, seconds_away)  # clocks can go backwards
	last_away_seconds = seconds_away
	if seconds_away < _cfg("offline_min_minutes", 2.0) * 60.0:
		return
	var amount := Economy.offline_earnings(seconds_away)
	if amount <= 0:
		return
	pending_offline += amount
	pending_offline_seconds += seconds_away
	pending_offline_boosted += Economy.offline_boosted_seconds(seconds_away)
	offline_earnings_ready.emit(pending_offline, pending_offline_seconds)


## Pays out pending offline earnings (multiplier is for the rewarded-ad ×3).
func collect_offline(multiplier: int = 1) -> int:
	var amount := pending_offline * multiplier
	pending_offline = 0
	pending_offline_seconds = 0.0
	pending_offline_boosted = 0.0
	GameState.add_credits(amount)
	save_game()
	return amount


## Wipes both save files and returns the game to a fresh install.
func reset_save() -> void:
	for p in [save_path, backup_path(), _temp_path()]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	pending_offline = 0
	pending_offline_seconds = 0.0
	has_loaded_save = false
	GameState.reset()
	last_saved_at = int(Time.get_unix_time_from_system())


## Debug: pretend the player was away for `seconds`.
func debug_skip_time(seconds: int) -> void:
	_check_offline(seconds)


func _cfg(key: String, default: float) -> float:
	return float(BalanceDB.get_global("save", {}).get(key, default))
