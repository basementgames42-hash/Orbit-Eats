extends Node
## Weekend Diner: a small themed event map that opens every weekend
## (global.json "weekend_event": by default Friday 00:00 UTC for 72 hours).
## Maps rotate from weekend to weekend. Each has its own Credits, unlocks and
## station levels (GameState.weekend), all reset when the next weekend opens.
## Buying the map's last unlock wins an exclusive cosmetic plus Star Gems.
## Captain upgrades, Gear and boosts come along from home.
##
## While inside, GameState.event_home holds the home planet. Saves always
## record the home planet, so a restart lands back home; the event's
## progress waits in GameState.weekend for the next visit.

signal changed
signal prize_won(map: Dictionary)

const WEEK := 604800
const MAP_DIR := "res://scenes/planets/%s.tscn"

## Debug menu: open the event now, whatever the day (not saved).
var debug_open: bool = false
## Debug menu: this map id instead of the weekly rotation ("" = rotation; not saved).
var debug_map: String = ""
## Tests: pretend it's this unix time (-1 = the real clock).
var now_override: int = -1


func _ready() -> void:
	EventBus.planet_completed.connect(_on_planet_completed)


func _cfg() -> Dictionary:
	return BalanceDB.get_global("weekend_event", {})


func _now() -> int:
	return now_override if now_override >= 0 else int(Time.get_unix_time_from_system())


## Seconds from the Unix epoch (a Thursday) to the first opening.
func _start_offset() -> int:
	var weekday := int(_cfg().get("opens_weekday", 5))  # 0 = Sunday
	return posmod(weekday - 4, 7) * 86400 + int(_cfg().get("opens_hour_utc", 0)) * 3600


func _open_seconds() -> int:
	return int(_cfg().get("hours", 72)) * 3600


## Seconds since this week's opening time.
func _into_week() -> int:
	return posmod(_now() - _start_offset(), WEEK)


## Which weekend it is (counts up by one each week, at opening time).
func instance() -> int:
	return floori(float(_now() - _start_offset()) / WEEK)


func is_open() -> bool:
	return debug_open or _into_week() < _open_seconds()


## Seconds until the event closes (0 when closed).
func seconds_left() -> int:
	if _into_week() < _open_seconds():
		return _open_seconds() - _into_week()
	return _open_seconds() if debug_open else 0


func seconds_until_open() -> int:
	return 0 if is_open() else WEEK - _into_week()


## This weekend's map: {"id", "planet", "name", "start_credits", "gems", "prize"}.
func map() -> Dictionary:
	var maps: Array = _cfg().get("maps", [])
	if maps.is_empty():
		return {}
	if not debug_map.is_empty():
		for m: Dictionary in maps:
			if str(m.get("id", "")) == debug_map:
				return m
	return maps[posmod(instance(), maps.size())]


## The map entry that uses this event planet ({} if none).
func map_for(planet: String) -> Dictionary:
	for m: Dictionary in _cfg().get("maps", []):
		if str(m.get("planet", "")) == planet:
			return m
	return {}


func maps() -> Array:
	return _cfg().get("maps", [])


func planet_id() -> String:
	return str(map().get("planet", ""))


func map_name() -> String:
	return str(map().get("name", "Weekend Diner"))


## Can the player go there now? (Open, the tutorial done, a map configured.)
func available() -> bool:
	return is_open() and GameState.tutorial_done and not planet_id().is_empty() \
		and ResourceLoader.exists(MAP_DIR % planet_id())


func inside() -> bool:
	return GameState.in_event()


## This weekend's saved state; a new weekend starts it over.
func _state() -> Dictionary:
	if int(GameState.weekend.get("instance", -999999)) != instance():
		GameState.weekend = {"instance": instance(), "credits": int(map().get("start_credits", 0)),
			"complete": false, "planet": {}, "visited": false}
	return GameState.weekend


func is_complete() -> bool:
	return bool(_state().get("complete", false))


func has_visited() -> bool:
	return bool(_state().get("visited", false))


## 0..1 through the map's unlock order (works from home too).
func progress() -> float:
	if inside():
		return GameState.planet_progress()
	var order: Array = BalanceDB.planet_config(planet_id()).get("unlock_order", [])
	if order.size() <= 1:
		return 0.0
	var owned: Array = (_state().get("planet", {}) as Dictionary).get("unlocked", [])
	var done := 0
	for entry: Dictionary in order:
		if owned.has(entry["id"]):
			done += 1
	return clampf(float(done - 1) / float(order.size() - 1), 0.0, 1.0)


func prize_name() -> String:
	return str(map().get("prize", {}).get("name", "a prize"))


func prize_text() -> String:
	var gems := int(map().get("gems", 0))
	return prize_name() + (" + %d Star Gems" % gems if gems > 0 else "")


## Into the event diner (with a fade). Saves first.
func enter(tree: SceneTree) -> void:
	if inside() or not available():
		return
	var st := _state()
	st["visited"] = true
	GameState.enter_event(planet_id(), st)
	SaveManager.save_game()
	Analytics.log_event("weekend_entered", {"map": map().get("id", ""), "instance": instance()})
	changed.emit()
	_go(tree, GameState.current_planet)


## Back to the home planet (with a fade). Saves the event's progress.
func leave(tree: SceneTree) -> void:
	if not inside():
		return
	GameState.leave_event()
	SaveManager.save_game()
	changed.emit()
	_go(tree, GameState.current_planet)


func _go(tree: SceneTree, planet: String) -> void:
	tree.paused = false
	EventBus.fade_out_requested.emit()
	AudioManager.play_music(planet)
	await tree.create_timer(0.45).timeout
	Travel.arriving = true
	tree.change_scene_to_file(MAP_DIR % planet)


## Buying the map's last unlock wins the prize (once per weekend).
func _on_planet_completed(id: String) -> void:
	if not inside() or id != GameState.current_planet or is_complete():
		return
	var st := _state()
	st["complete"] = true
	var m := map()
	var prize: Dictionary = m.get("prize", {})
	if prize.has("id"):
		GameState.cosmetics[str(prize["id"])] = true
	GameState.add_gems(int(m.get("gems", 0)))
	Analytics.log_event("weekend_completed", {"map": m.get("id", ""), "instance": instance()})
	SaveManager.save_game()
	prize_won.emit(m)
	changed.emit()


## "2d 5h", "5h 12m", "12m".
static func time_text(seconds: int) -> String:
	seconds = maxi(seconds, 0)
	var d := seconds / 86400
	var h := (seconds % 86400) / 3600
	var m := (seconds % 3600) / 60
	if d > 0:
		return "%dd %dh" % [d, h]
	if h > 0:
		return "%dh %dm" % [h, m]
	return "%dm" % maxi(m, 1)
