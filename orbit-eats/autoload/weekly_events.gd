extends Node
## Weekly Events: one rotating challenge per week (global.json
## "weekly_events"), each with a modifier ("Double VIPs", "A rush every 3
## minutes"...) and a goal. Finishing the goal earns a limited-time cosmetic
## — only obtainable that week — handed out at once. Weeks start on Monday
## 00:00 UTC.
##
## Planets are one-way, so an event runs on whatever planet the player is
## on. Its "planet" is the one it was tuned for: "earn" targets scale by
## "earn_growth" per planet from there, and a goal that needs something the
## current planet lacks (Credit meteors, hot food) uses the event's
## "alt_goal" instead. Modifiers for missing mechanics simply do nothing.
## Progress lives in GameState.weekly = {"week", "progress", "claimed"} and
## resets when a new week starts.

signal progress_changed(progress: int, target: int)
signal completed(event: Dictionary)
signal claimed(event: Dictionary)

const WEEK := 604800

## Debug menu: skip ahead to later weeks' events (not saved).
var debug_week_offset: int = 0
## No event runs while true. Automated tests (except weekly_test) set it, so
## their payments and spawns don't change with the real calendar week.
var suppressed: bool = false
## weekly_events "enabled": false switches the whole feature off (no pill,
## no announcement, no modifiers). Tests of the feature itself set this.
var force_enabled: bool = false
var _announced_week: int = -1


func _ready() -> void:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/") and not arg.contains("weekly_test"):
			suppressed = true
	EventBus.customer_served.connect(_on_customer_served)
	EventBus.twist_success.connect(func(id: String) -> void:
		if id == "hot_food":
			_count("toasty", 1))
	EventBus.meteor_collected.connect(func(_amount: int) -> void: _count("meteors", 1))


func _cfg() -> Dictionary:
	return BalanceDB.get_global("weekly_events", {})


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func week_index() -> int:
	var offset := int(_cfg().get("week_start_offset_days", 3)) * 86400
	return floori(float(_now() + offset) / WEEK) + debug_week_offset


func seconds_left() -> int:
	var offset := int(_cfg().get("week_start_offset_days", 3)) * 86400
	var real_week := floori(float(_now() + offset) / WEEK)
	return (real_week + 1) * WEEK - offset - _now()


## This week's event definition (empty if none are configured).
func current() -> Dictionary:
	var events: Array = _cfg().get("events", [])
	if events.is_empty() or suppressed or not (force_enabled or bool(_cfg().get("enabled", true))):
		return {}
	return events[posmod(week_index(), events.size())]


func _state() -> Dictionary:
	var w := week_index()
	if int(GameState.weekly.get("week", -1)) != w:
		GameState.weekly = {"week": w, "progress": 0, "claimed": false}
	return GameState.weekly


func progress() -> int:
	return int(_state().get("progress", 0))


func target() -> int:
	return int(goal().get("target", 1))


## This week's goal as it applies on the current planet: {"type", "target"}.
func goal(ev: Dictionary = {}) -> Dictionary:
	if ev.is_empty():
		ev = current()
	var g: Dictionary = ev.get("goal", {})
	if not _goal_works_here(str(g.get("type", ""))):
		g = ev.get("alt_goal", {"type": "serve", "target": 150})
	g = g.duplicate()
	if str(g.get("type", "")) == "earn":
		var ids := BalanceDB.planet_ids()
		var steps := ids.find(GameState.current_planet) - ids.find(str(ev.get("planet", GameState.current_planet)))
		var t := float(g.get("target", 1)) * pow(float(_cfg().get("earn_growth", 4.0)), steps)
		g["target"] = _round_nice(t)
	return g


## Can this kind of goal be worked on the current planet?
func _goal_works_here(goal_type: String) -> bool:
	match goal_type:
		"meteors":
			return (BalanceDB.get_planet_value("rush", {}) as Dictionary).has("meteors")
		"toasty":
			return _has_hot_food()
	return true


func _has_hot_food() -> bool:
	var tw: Dictionary = BalanceDB.get_planet_value("twists", {})
	return str(tw.get("new", "")) == "hot_food" or str(tw.get("returning", "")) == "hot_food"


## Does this modifier do anything on the current planet?
func _modifier_works_here(key: String) -> bool:
	match key:
		"rush_interval":
			return not (BalanceDB.get_planet_value("rush", {}) as Dictionary).is_empty()
		"warmth_multiplier":
			return _has_hot_food()
	return true


## Two significant figures (a scaled 3,200,000 rather than 3,276,800).
static func _round_nice(x: float) -> int:
	if x < 100.0:
		return maxi(1, roundi(x))
	var mag := pow(10.0, floorf(log(x) / log(10.0)) - 1.0)
	return roundi(roundf(x / mag) * mag)


func is_complete() -> bool:
	return not current().is_empty() and progress() >= target()


func is_claimed() -> bool:
	return bool(_state().get("claimed", false))


func can_claim() -> bool:
	return is_complete() and not is_claimed()


## Is an event running here? (Every planet joins in: travel is one-way.)
func is_active_here() -> bool:
	return not current().is_empty()


## This week's modifier value, else `default`.
func modifier(key: String, default: Variant) -> Variant:
	if not is_active_here():
		return default
	return current().get("modifiers", {}).get(key, default)


func claim() -> bool:
	if not can_claim():
		return false
	var ev := current()
	var reward: Dictionary = ev.get("reward", {})
	_state()["claimed"] = true
	if reward.has("id"):
		GameState.cosmetics[str(reward["id"])] = true
	Analytics.log_event("weekly_claimed", {"event": ev.get("id", ""), "week": week_index()})
	claimed.emit(ev)
	return true


## Show the "this week's event" toast once per week (per session).
func should_announce() -> bool:
	if not is_active_here() or is_complete() or _announced_week == week_index():
		return false
	_announced_week = week_index()
	return true


func _on_customer_served(species_id: String, amount: int) -> void:
	_count("serve", 1)
	if not GameState.in_event():  # event Credits are on a different scale
		_count("earn", amount)
	if BalanceDB.get_species(species_id).has("ad_tip_multiplier"):
		_count("vip", 1)


func _count(goal_type: String, amount: int) -> void:
	if not is_active_here() or amount <= 0:
		return
	if str(goal().get("type", "")) != goal_type or is_complete():
		return
	var ev := current()
	var st := _state()
	st["progress"] = mini(int(st.get("progress", 0)) + amount, target())
	progress_changed.emit(int(st["progress"]), target())
	if int(st["progress"]) >= target():
		Analytics.log_event("weekly_completed", {"event": ev.get("id", ""), "week": week_index()})
		completed.emit(ev)
		claim()  # no map to claim it on: the reward is given right away


# --- Text for the UI ---------------------------------------------------------

func modifier_text(ev: Dictionary = {}) -> String:
	if ev.is_empty():
		ev = current()
	var parts: Array[String] = []
	var mods: Dictionary = ev.get("modifiers", {})
	for key: String in mods:
		if not _modifier_works_here(key):
			continue
		var v := float(mods[key])
		match key:
			"vip_weight":
				parts.append("VIPs visit %s× as often" % _num(v))
			"rush_interval":
				parts.append("A rush every %d minutes" % roundi(v / 60.0))
			"pay_multiplier":
				parts.append("+%d%% on every order" % roundi((v - 1.0) * 100.0))
			"spawn_multiplier":
				parts.append("Customers arrive %d%% faster" % roundi((1.0 / v - 1.0) * 100.0))
			"warmth_multiplier":
				parts.append("Hot food stays warm %d%% longer" % roundi((v - 1.0) * 100.0))
	return ", ".join(parts)


func goal_text(ev: Dictionary = {}) -> String:
	if ev.is_empty():
		ev = current()
	var g := goal(ev)
	var t := int(g.get("target", 0))
	match str(g.get("type", "")):
		"vip":
			return "Serve %d VIPs" % t
		"serve":
			return "Serve %d customers" % t
		"earn":
			return "Earn %s" % MenuPanel.money(t)
		"meteors":
			return "Grab %d Credit meteors" % t
		"toasty":
			return "Serve %d Toasty orders" % t
	return ""


func progress_text() -> String:
	if str(goal().get("type", "")) == "earn":
		return "%s / %s" % [MenuPanel.money(progress()), MenuPanel.money(target())]
	return "%d / %d" % [progress(), target()]


static func _num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
