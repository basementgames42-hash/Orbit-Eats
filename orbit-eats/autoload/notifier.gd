extends Node
## "Come back" notifications for phone builds (opt-in, at most
## notifications.max_per_day a day, never in quiet hours):
##  - offline earnings are full (the planet's offline cap is reached),
##  - tomorrow's free Mystery Crate is ready,
##  - the weekly event ends soon and isn't finished.
## Everything is scheduled when the app goes to the background and cancelled
## when it comes back. The player is asked once, in-game, before the OS
## permission prompt (HUD calls should_ask / answer_ask).

var backend: NotificationBackend


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A real local-notification plugin slots in here for store builds:
	#   if Engine.has_singleton(<plugin>): backend = PluginNotificationBackend.new()
	var mock := MockNotificationBackend.new()
	mock.supported = OS.has_feature("mobile")
	backend = mock
	add_child(backend)


func _cfg() -> Dictionary:
	return BalanceDB.get_global("notifications", {})


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			schedule_all()
		NOTIFICATION_APPLICATION_RESUMED:
			backend.cancel_all()


func enabled() -> bool:
	return backend.is_supported() and backend.has_permission() and bool(GameState.get_setting("notifications", false))


## The in-game ask: once, on a phone, from the second session after the tutorial.
func should_ask() -> bool:
	return backend.is_supported() and GameState.tutorial_done and not GameState.hints_seen.has("notifications_asked") \
		and int(GameState.analytics.get("sessions", 0)) >= int(_cfg().get("ask_from_session", 2))


func answer_ask(yes: bool) -> void:
	GameState.hints_seen["notifications_asked"] = true
	set_wanted(yes)
	Analytics.log_event("notifications_opt_in", {"yes": yes})


## The Settings toggle and the ask both land here.
func set_wanted(on: bool) -> void:
	GameState.set_setting("notifications", on)
	if on and backend.is_supported() and not backend.has_permission():
		backend.request_permission()


## What would be sent if the player left now: [{id, title, body, delay}],
## sorted by time, moved out of quiet hours, capped per day.
func plan(now: int = -1) -> Array[Dictionary]:
	if now < 0:
		now = int(Time.get_unix_time_from_system())
	var cfg := _cfg()
	var out: Array[Dictionary] = []
	# Offline earnings full.
	if GameState.avg_income_per_min > 0.0:
		var cap := int(Economy.offline_cap_hours() * 3600.0)
		out.append({"id": "offline_full", "title": "Your diner is packed with cash!",
			"body": "Offline earnings are full. Come collect them, Captain!", "delay": cap})
	# Tomorrow's free crate, mid-morning.
	var morning := int(float(cfg.get("crate_hour", 10.0)) * 3600.0)
	out.append({"id": "daily_crate", "title": "A free Mystery Crate is waiting",
		"body": "Open today's free crate: gems, boosts or even a Star Token!", "delay": Daily.seconds_to_reset() + morning})
	# Weekly event ending.
	var left := WeeklyEvents.seconds_left()
	var warn := int(float(cfg.get("weekly_warn_hours", 6.0)) * 3600.0)
	if not WeeklyEvents.is_complete() and left > warn:
		out.append({"id": "weekly_ending", "title": "The weekly event ends soon",
			"body": "Finish it to win its reward before time runs out!", "delay": left - warn})
	for n in out:
		n["delay"] = _out_of_quiet_hours(now, int(n["delay"]), cfg)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["delay"]) < int(b["delay"]))
	# At most max_per_day in any 24 hours.
	var keep: Array[Dictionary] = []
	var per_day := int(cfg.get("max_per_day", 2))
	for n in out:
		var close := keep.filter(func(k: Dictionary) -> bool: return absi(int(k["delay"]) - int(n["delay"])) < 86400)
		if close.size() < per_day:
			keep.append(n)
	return keep


## Pushes `delay` past quiet hours (local quiet_start..quiet_end) to quiet_end.
func _out_of_quiet_hours(now: int, delay: int, cfg: Dictionary) -> int:
	var start := int(float(cfg.get("quiet_start_hour", 21.0)) * 3600.0)
	var end := int(float(cfg.get("quiet_end_hour", 9.0)) * 3600.0)
	var local := now + delay + Daily._utc_offset()
	var tod := posmod(local, 86400)
	if tod >= start:
		return delay + (86400 - tod) + end
	if tod < end:
		return delay + (end - tod)
	return delay


func schedule_all() -> void:
	backend.cancel_all()
	if not enabled():
		return
	for n in plan():
		backend.schedule(n["id"], n["title"], n["body"], int(n["delay"]))
