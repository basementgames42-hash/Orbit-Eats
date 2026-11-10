extends Node
## Event logging wrapper. Gameplay code calls `Analytics.log_event()` (or
## the hooks below fire from EventBus); this forwards to every backend.
##
## Backends today: a local JSON-lines log in user:// (skipped for test runs)
## plus an in-memory ring buffer. GameAnalytics or Firebase plug in as
## another backend later, so no gameplay code changes.
##
## Events tracked (from the design doc):
##   tutorial_step {step}             planet_intro, hot_food_hint, ...
##   unlock {id, seconds_since_install, planet}
##   ad_watched {type, placement, completed}
##   session_start {session, days_since_install} / session_end {seconds}
##   planet_reached {planet}
##   return_day {day}                 day 1 and day 7 retention

const RING_SIZE := 200

var recent: Array[Dictionary] = []
var _session_start_ms: int = 0
var _session_open: bool = false
var _file_enabled: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Same switch as saving: test runs and "--no-save" runs never write files.
	_file_enabled = SaveManager.enabled
	_connect_hooks()
	_start_session.call_deferred()


func _connect_hooks() -> void:
	EventBus.unlock_purchased.connect(_on_unlock)
	EventBus.field_manual_updated.connect(func(id: String) -> void:
		log_event("tutorial_step", {"step": id + "_hint"}))


# --- Logging -----------------------------------------------------------------

func log_event(event_name: String, params: Dictionary = {}) -> void:
	var entry := {"event": event_name, "t": int(Time.get_unix_time_from_system()), "params": params}
	recent.append(entry)
	if recent.size() > RING_SIZE:
		recent.pop_front()
	EventBus.analytics_event.emit(event_name, params)
	if OS.is_debug_build():
		print_verbose("[analytics] ", event_name, " ", params)
	# Only keep a log (and, later, send to a provider) with the player's OK.
	if bool(GameState.consent.get("analytics", false)):
		_write(entry)


func _write(entry: Dictionary) -> void:
	if not _file_enabled:
		return
	var cfg: Dictionary = BalanceDB.get_global("analytics", {})
	var path := str(cfg.get("log_file", "user://analytics_log.jsonl"))
	if FileAccess.file_exists(path):
		if _file_size(path) > int(cfg.get("max_log_bytes", 524288)):
			DirAccess.rename_absolute(path, path + ".old")
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(JSON.stringify(entry))
	f.close()


func _file_size(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var n := f.get_length()
	f.close()
	return n


## Most recent events named `event_name` (newest last), for tests/debug.
func events_named(event_name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in recent:
		if e["event"] == event_name:
			out.append(e)
	return out


# --- Sessions, retention, planets ------------------------------------------

func _start_session() -> void:
	_session_start_ms = Time.get_ticks_msec()
	_session_open = true
	var n := int(GameState.analytics.get("sessions", 0)) + 1
	GameState.analytics["sessions"] = n
	log_event("session_start", {"session": n, "days_since_install": days_since_install()})
	check_retention()
	check_planet_reached()


func _end_session() -> void:
	if not _session_open:
		return
	_session_open = false
	log_event("session_end", {"seconds": int((Time.get_ticks_msec() - _session_start_ms) / 1000.0)})


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED:
			_end_session()
		NOTIFICATION_APPLICATION_RESUMED:
			_start_session()


func days_since_install() -> int:
	return maxi(0, floori((Time.get_unix_time_from_system() - GameState.install_time) / 86400.0))


## Logs return_day once for each tracked day (1 and 7) the player comes back on.
func check_retention() -> void:
	var day := days_since_install()
	var logged: Array = GameState.analytics.get("return_days", [])
	for d in BalanceDB.get_global("analytics", {}).get("retention_days", [1, 7]):
		if day == int(d) and not logged.has(int(d)):
			logged.append(int(d))
			log_event("return_day", {"day": int(d)})
	GameState.analytics["return_days"] = logged


func check_planet_reached() -> void:
	var planets: Array = GameState.analytics.get("planets", [])
	var id := BalanceDB.current_planet_id
	if not planets.has(id):
		planets.append(id)
		GameState.analytics["planets"] = planets
		log_event("planet_reached", {"planet": id})


func _on_unlock(id: String) -> void:
	# unlock_purchased also fires for granted ids (e.g. table_1); only log the
	# purchasable entries themselves.
	var entries: Array = BalanceDB.get_planet_value("unlock_order", []) + BalanceDB.get_planet_value("side_unlocks", [])
	for e: Dictionary in entries:
		if e["id"] == id:
			log_event("unlock", {"id": id, "seconds_since_install": int(Time.get_unix_time_from_system()) - GameState.install_time,
				"planet": BalanceDB.current_planet_id})
			return
