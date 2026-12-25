extends Node
## All runtime state: credits, unlocks, upgrades, staff, current planet, Codex.
##
## Progress that belongs to one planet (unlocks, partly paid pads, station
## tiers, robot levels, uncollected cash, income rate, completion) lives in
## `planets[planet_id]`; the properties below always read and write the
## *current* planet's copy. Credits, captain upgrades, the Codex, recipes and
## settings are shared across planets.

var credits: int = 0
var gems: int = 0                       # Star Gems: premium currency, never reset
var gear: Dictionary = {}               # Captain Gear: item id -> {"level", "copies"} (never reset)
var gear_equipped: Dictionary = {}      # gear slot -> item id
var current_planet: String = "moon"
var visited: Array = []                 # planet ids in the order first reached
var planets: Dictionary = {}            # planet_id -> per-planet state

var unlocked: Dictionary:               # unlock id or granted id -> true
	get:
		return _p()["unlocked"]
	set(value):
		_p()["unlocked"] = value
var pad_paid: Dictionary:               # pad id -> credits already paid into it
	get:
		return _p()["pad_paid"]
	set(value):
		_p()["pad_paid"] = value
var station_levels: Dictionary:         # station_id -> level (1..max_level; missing = 1)
	get:
		return _p()["station_levels"]
	set(value):
		_p()["station_levels"] = value
var robot_levels: Dictionary:           # staff_id -> upgrade level (0..3)
	get:
		return _p()["robot_levels"]
	set(value):
		_p()["robot_levels"] = value
var cash_piles: Dictionary:             # cash pile save id -> uncollected credits
	get:
		return _p()["cash_piles"]
	set(value):
		_p()["cash_piles"] = value
var planet_complete: bool:
	get:
		return bool(_p()["complete"])
	set(value):
		_p()["complete"] = value
var avg_income_per_min: float:          # moving average of active income (Economy)
	get:
		return float(_p()["avg_income"])
	set(value):
		_p()["avg_income"] = value

var discovered_recipes: Dictionary = {} # product_id -> true
var captain_levels: Dictionary = {"move_speed": 0, "carry_capacity": 0, "pickup_time": 0}
var codex_seen: Dictionary = {}        # species_id -> true
var total_served: int = 0
var install_time: int = 0              # unix seconds of first launch
var codex_new: Dictionary = {}         # species_id -> true (card not viewed yet)
var cosmetics: Dictionary = {}         # cosmetic id -> true (Codex rewards, events)
var settings: Dictionary = {}          # see global.json default_settings
var field_manual: Dictionary = {}      # twist_id -> true (card earned)
var field_manual_new: Dictionary = {}  # twist_id -> true (card not viewed yet)
var intros_seen: Dictionary = {}       # planet_id -> true
var boost_until: int = 0               # unix seconds: ×2 earnings boost (rewarded ad)
var staff_boost_until: int = 0         # unix seconds: robot speed boost (rewarded ad)
var last_interstitial_at: int = 0      # unix seconds
var remove_ads: bool = false           # "Remove Forced Ads" purchase (interstitials only)
var analytics: Dictionary = {}         # sessions, retention days logged, planets reached
var title_seen: bool = false           # title screen shows on first launch only
var tutorial_done: bool = false
var tutorial_step: String = ""         # current step, so a restart resumes it
var consent: Dictionary = {}           # {"asked", "personalized_ads", "analytics", "version"}
var hints_seen: Dictionary = {}        # one-time hints / practice steps already shown
var planets_reached: Array = []        # every planet ever reached

var lifetime_credits: int = 0          # every Credit ever earned
var star_tokens: int = 0               # unspent
var weekly: Dictionary = {}            # weekly event: {"week", "progress", "claimed"}
var weekend: Dictionary = {}           # weekend event diner (WeekendEvent): {"instance", "credits", "complete", "planet"}
## Set only while inside the weekend event diner: the home planet and its
## Credits, put back on the way out. Saves always record the home planet.
var event_home: String = ""
var event_home_credits: int = 0
var equipped: Dictionary = {}          # Wardrobe: slot -> cosmetic id
var purchases: Dictionary = {}         # in-app purchases owned: product id -> true
var daily: Dictionary = {}             # Daily quests, login track and Mystery Crate (see Daily)
var upgrade_levels_total: int = 0      # every station, captain and robot level ever bought (never reset)
var upgrade_stars_awarded: int = 0     # Star Tokens already given for those levels
var ad_boost_level: int = 0            # permanent ad boost upgrades bought with Star Tokens (never reset)


static func _fresh_planet_state() -> Dictionary:
	return {"unlocked": {}, "pad_paid": {}, "station_levels": {}, "robot_levels": {},
		"cash_piles": {}, "complete": false, "avg_income": 0.0, "chests": []}


func _p() -> Dictionary:
	if not planets.has(current_planet):
		planets[current_planet] = _fresh_planet_state()
	return planets[current_planet]


func _ready() -> void:
	reset()


## Back to a fresh install (used on first launch and by the debug menu).
func reset() -> void:
	credits = int(BalanceDB.get_global("starting_credits", 0))
	gems = int(BalanceDB.get_global("gems", {}).get("starting", 0))
	gear = {}
	gear_equipped = {}
	planets = {}
	current_planet = BalanceDB.first_planet_id()
	visited = [current_planet]
	if BalanceDB.current_planet_id != current_planet:
		BalanceDB.load_planet(current_planet)
	discovered_recipes = {}
	captain_levels = {"move_speed": 0, "carry_capacity": 0, "pickup_time": 0}
	codex_seen = {}
	total_served = 0
	cosmetics = {}
	install_time = int(Time.get_unix_time_from_system())
	codex_new = {}
	field_manual = {}
	field_manual_new = {}
	intros_seen = {}
	boost_until = 0
	staff_boost_until = 0
	last_interstitial_at = 0
	remove_ads = false
	analytics = {}
	title_seen = false
	tutorial_done = false
	tutorial_step = ""
	consent = {}
	hints_seen = {}
	planets_reached = [current_planet]
	lifetime_credits = 0
	star_tokens = 0
	weekly = {}
	weekend = {}
	event_home = ""
	event_home_credits = 0
	equipped = {}
	purchases = {}
	daily = {}
	upgrade_levels_total = 0
	upgrade_stars_awarded = 0
	ad_boost_level = 0
	settings = (BalanceDB.get_global("default_settings", {}) as Dictionary).duplicate()
	_grant_free_entries()


## Anything that costs nothing in the planet's unlock order is owned from the
## start.
func _grant_free_entries() -> void:
	for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if int(entry.get("cost", 0)) == 0:
			_grant(entry, false)


# --- Planets ---------------------------------------------------------------

func has_visited(planet_id: String) -> bool:
	return visited.has(planet_id)


## Makes `planet_id` the current planet (first visit starts it fresh).
## The scene change itself is done by the travel screen.
func switch_planet(planet_id: String) -> void:
	if planet_id == current_planet:
		return
	current_planet = planet_id
	BalanceDB.load_planet(planet_id)
	var first_visit := not planets.has(planet_id)
	_p()
	if not visited.has(planet_id):
		visited.append(planet_id)
	if not planets_reached.has(planet_id):
		planets_reached.append(planet_id)
	if first_visit:
		_grant_free_entries()
	TwistManager.reload()
	EventBus.planet_changed.emit(planet_id)


## Test helper: this planet starts over as if just reached (one stall, no
## levels, twist pop-up again). Credits and every other planet are untouched.
func restart_planet() -> void:
	planets[current_planet] = _fresh_planet_state()
	intros_seen.erase(current_planet)
	_grant_free_entries()


# --- Weekend event diner ---------------------------------------------------------
# The event diner is a planet of its own (balance/planet_<id>.json) with its
# own Credits and progress. While inside, `event_home` remembers where the
# player came from; travel and offline earnings keep using home.

func in_event() -> bool:
	return not event_home.is_empty()


## Moves into the event diner `planet_id`, restoring its saved progress from
## `state` ({"credits", "planet"}; an empty "planet" starts it fresh).
func enter_event(planet_id: String, state: Dictionary) -> void:
	if in_event() or planet_id == current_planet:
		return
	event_home = current_planet
	event_home_credits = credits
	current_planet = planet_id
	BalanceDB.load_planet(planet_id)
	var saved: Dictionary = state.get("planet", {}) if state.get("planet") is Dictionary else {}
	planets[planet_id] = _fresh_planet_state() if saved.is_empty() else _planet_from_dict(saved)
	credits = int(state.get("credits", 0))
	if saved.is_empty():
		_grant_free_entries()
	TwistManager.reload()
	EventBus.planet_changed.emit(planet_id)
	EventBus.credits_changed.emit(credits, 0)


## Back to the home planet: the event's Credits and progress go into `weekend`.
func leave_event() -> void:
	if not in_event():
		return
	weekend = weekend_for_save()
	planets.erase(current_planet)
	current_planet = event_home
	credits = event_home_credits
	event_home = ""
	event_home_credits = 0
	BalanceDB.load_planet(current_planet)
	TwistManager.reload()
	EventBus.planet_changed.emit(current_planet)
	EventBus.credits_changed.emit(credits, 0)


## The weekend state with the live event progress folded in while inside.
func weekend_for_save() -> Dictionary:
	var w := weekend.duplicate()
	if in_event() and planets.has(current_planet):
		w["credits"] = credits
		w["planet"] = _planet_to_dict(planets[current_planet])
	return w


# --- Save data -------------------------------------------------------------

## Everything that persists, as plain JSON-friendly data.
func to_dict() -> Dictionary:
	var planet_data := {}
	for id: String in planets:
		if in_event() and id == current_planet:
			continue  # the event diner's progress is saved in "weekend"
		planet_data[id] = _planet_to_dict(planets[id])
	return {
		"current_planet": event_home if in_event() else current_planet,
		"visited": visited,
		"planets": planet_data,
		"credits": event_home_credits if in_event() else credits,
		"weekend": weekend_for_save(),
		"gems": gems,
		"gear": gear,
		"gear_equipped": gear_equipped,
		"discovered_recipes": discovered_recipes.keys(),
		"captain_levels": captain_levels,
		"codex_seen": codex_seen.keys(),
		"total_served": total_served,
		"cosmetics": cosmetics.keys(),
		"install_time": install_time,
		"codex_new": codex_new.keys(),
		"field_manual": field_manual.keys(),
		"field_manual_new": field_manual_new.keys(),
		"intros_seen": intros_seen.keys(),
		"boost_until": boost_until,
		"staff_boost_until": staff_boost_until,
		"last_interstitial_at": last_interstitial_at,
		"remove_ads": remove_ads,
		"analytics": analytics,
		"title_seen": title_seen,
		"tutorial_done": tutorial_done,
		"tutorial_step": tutorial_step,
		"consent": consent,
		"hints_seen": hints_seen.keys(),
		"settings": settings,
		"planets_reached": planets_reached,
		"lifetime_credits": lifetime_credits,
		"star_tokens": star_tokens,
		"weekly": weekly,
		"equipped": equipped,
		"purchases": purchases.keys(),
		"daily": daily,
		"upgrade_levels_total": upgrade_levels_total,
		"upgrade_stars_awarded": upgrade_stars_awarded,
		"ad_boost_level": ad_boost_level,
	}


## Restores state saved by to_dict(). Missing keys keep their fresh defaults,
## so older saves keep loading after new fields are added. Single-planet
## saves from before per-planet progress are moved into the Moon's slot.
func from_dict(d: Dictionary) -> void:
	reset()
	var planet_data: Dictionary = d.get("planets", {}) if d.get("planets") is Dictionary else {}
	if planet_data.is_empty() and d.has("unlocked"):
		planet_data = {str(d.get("planet_id", "moon")): {
			"unlocked": d.get("unlocked", []), "pad_paid": d.get("pad_paid", {}),
			"station_tiers": d.get("station_tiers", {}), "robot_levels": d.get("robot_levels", {}),
			"cash_piles": d.get("cash_piles", {}), "complete": d.get("planet_complete", false),
			"avg_income": d.get("avg_income_per_min", 0.0)}}
	planets = {}
	for id in planet_data:
		planets[str(id)] = _planet_from_dict(planet_data[id])
	visited = []
	for id in d.get("visited", planets.keys()):
		visited.append(str(id))
	var cur := str(d.get("current_planet", d.get("planet_id", BalanceDB.first_planet_id())))
	current_planet = cur
	if BalanceDB.current_planet_id != cur:
		BalanceDB.load_planet(cur)
	if not visited.has(cur):
		visited.append(cur)
	planets_reached = []
	for id in d.get("planets_reached", visited):
		planets_reached.append(str(id))
	for id in visited:
		if not planets_reached.has(id):
			planets_reached.append(id)
	_p()
	_grant_free_entries()
	credits = int(d.get("credits", credits))
	gems = int(d.get("gems", gems))
	gear = {}
	var g: Variant = d.get("gear", {})
	if g is Dictionary:
		for id in g:
			if g[id] is Dictionary:
				gear[str(id)] = {"level": int(g[id].get("level", 1)), "copies": int(g[id].get("copies", 0))}
	gear_equipped = {}
	var ge: Variant = d.get("gear_equipped", {})
	if ge is Dictionary:
		for slot in ge:
			if gear.has(str(ge[slot])):
				gear_equipped[str(slot)] = str(ge[slot])
	for id in d.get("discovered_recipes", []):
		discovered_recipes[str(id)] = true
	captain_levels.merge(_int_values(d.get("captain_levels", {})), true)
	for id in d.get("codex_seen", []):
		codex_seen[str(id)] = true
	total_served = int(d.get("total_served", 0))
	for id in d.get("cosmetics", []):
		cosmetics[str(id)] = true
	install_time = int(d.get("install_time", install_time))
	for id in d.get("codex_new", []):
		codex_new[str(id)] = true
	for id in d.get("field_manual", []):
		field_manual[str(id)] = true
	for id in d.get("field_manual_new", []):
		field_manual_new[str(id)] = true
	for id in d.get("intros_seen", []):
		intros_seen[str(id)] = true
	boost_until = int(d.get("boost_until", 0))
	staff_boost_until = int(d.get("staff_boost_until", 0))
	last_interstitial_at = int(d.get("last_interstitial_at", 0))
	remove_ads = bool(d.get("remove_ads", false))
	var a: Variant = d.get("analytics", {})
	analytics = a if a is Dictionary else {}
	title_seen = bool(d.get("title_seen", false))
	tutorial_done = bool(d.get("tutorial_done", false))
	tutorial_step = str(d.get("tutorial_step", ""))
	var c: Variant = d.get("consent", {})
	consent = c if c is Dictionary else {}
	for h in d.get("hints_seen", []):
		hints_seen[str(h)] = true
	lifetime_credits = int(d.get("lifetime_credits", maxi(credits, 0)))
	star_tokens = int(d.get("star_tokens", 0))
	var wk: Variant = d.get("weekly", {})
	weekly = wk if wk is Dictionary else {}
	var wkd: Variant = d.get("weekend", {})
	weekend = wkd if wkd is Dictionary else {}
	var dl: Variant = d.get("daily", {})
	daily = dl if dl is Dictionary else {}
	ad_boost_level = int(d.get("ad_boost_level", 0))
	upgrade_stars_awarded = int(d.get("upgrade_stars_awarded", 0))
	if d.has("upgrade_levels_total"):
		upgrade_levels_total = int(d["upgrade_levels_total"])
	else:
		# Saves from before upgrade Stars: count the station levels already bought.
		upgrade_levels_total = 0
		for id: String in planets:
			for sid: String in planets[id]["station_levels"]:
				upgrade_levels_total += maxi(0, int(planets[id]["station_levels"][sid]) - 1)
	purchases = {}
	for id in d.get("purchases", []):
		purchases[str(id)] = true
	equipped = {}
	var eq: Variant = d.get("equipped", {})
	if eq is Dictionary:
		for k in eq:
			equipped[str(k)] = str(eq[k])
	var saved_settings: Variant = d.get("settings", {})
	if saved_settings is Dictionary:
		for k in saved_settings:
			if settings.has(k):
				settings[k] = saved_settings[k]
	for k in settings:
		_apply_engine_setting(k)
		EventBus.setting_changed.emit(k, settings[k])
	TwistManager.reload()
	EventBus.credits_changed.emit(credits, 0)


## One planet's progress as plain JSON-friendly data (and back).
func _planet_to_dict(ps: Dictionary) -> Dictionary:
	return {
		"unlocked": (ps["unlocked"] as Dictionary).keys(),
		"pad_paid": ps["pad_paid"],
		"station_levels": ps["station_levels"],
		"robot_levels": ps["robot_levels"],
		"cash_piles": ps["cash_piles"],
		"complete": ps["complete"],
		"avg_income": ps["avg_income"],
		"chests": ps.get("chests", []),
	}


func _planet_from_dict(src: Dictionary) -> Dictionary:
	var ps := _fresh_planet_state()
	for u in src.get("unlocked", []):
		ps["unlocked"][str(u)] = true
	ps["pad_paid"] = _int_values(src.get("pad_paid", {}))
	if src.has("station_levels"):
		ps["station_levels"] = _int_values(src.get("station_levels", {}))
	else:
		ps["station_levels"] = _levels_from_tiers(_int_values(src.get("station_tiers", {})))
	ps["robot_levels"] = _int_values(src.get("robot_levels", {}))
	ps["cash_piles"] = _int_values(src.get("cash_piles", {}))
	ps["complete"] = bool(src.get("complete", false))
	ps["avg_income"] = float(src.get("avg_income", 0.0))
	var chests: Array = []
	for c in src.get("chests", []):
		chests.append(int(c))
	ps["chests"] = chests
	return ps


## Saves from before station levels stored a tier (0..3); each tier maps to
## the level whose milestone gives the same kind of bonus.
func _levels_from_tiers(tiers: Dictionary) -> Dictionary:
	var map: Array = _station_levels_cfg().get("legacy_tier_levels", [1, 5, 10, 25])
	var out := {}
	for id: String in tiers:
		var tier := clampi(tiers[id], 0, map.size() - 1)
		if int(map[tier]) > 1:
			out[id] = int(map[tier])
	return out


static func _int_values(src: Variant) -> Dictionary:
	var out: Dictionary = {}
	if src is Dictionary:
		for k in src:
			out[str(k)] = int(src[k])
	return out


# --- Credits ---------------------------------------------------------------

func add_credits(amount: int) -> void:
	if amount == 0:
		return
	credits += amount
	if amount > 0 and not in_event():  # event Credits can't feed Star Tokens
		lifetime_credits += amount
	EventBus.credits_changed.emit(credits, amount)


func try_spend(amount: int) -> bool:
	if amount > credits or amount < 0:
		return false
	credits -= amount
	EventBus.credits_changed.emit(credits, -amount)
	return true


# --- Star Gems -------------------------------------------------------------

func add_gems(amount: int) -> void:
	if amount <= 0:
		return
	gems += amount
	EventBus.gems_changed.emit(gems, amount)


func try_spend_gems(amount: int) -> bool:
	if amount > gems or amount < 0:
		return false
	gems -= amount
	EventBus.gems_changed.emit(gems, -amount)
	return true


# --- Unlocks ---------------------------------------------------------------

func is_unlocked(unlock_id: String) -> bool:
	return unlocked.has(unlock_id)


## Completes an entry from the planet's unlock_order (and everything it grants).
func unlock_entry(entry: Dictionary) -> void:
	if unlocked.has(entry["id"]):
		return
	if entry.get("completes_planet", false):
		planet_complete = true  # before the grant, so its listeners see a finished planet
	_grant(entry, true)
	if entry.get("completes_planet", false):
		EventBus.planet_completed.emit(BalanceDB.current_planet_id)


## A save that owns every unlock here but was never marked complete (from an
## older version) is put right, so the way to the next planet opens.
func ensure_complete() -> void:
	if planet_complete or in_event():
		return
	for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if entry.get("completes_planet", false) and is_unlocked(entry["id"]):
			planet_complete = true
			EventBus.planet_completed.emit(BalanceDB.current_planet_id)
			return


func _grant(entry: Dictionary, announce: bool) -> void:
	var ids: Array = [entry["id"]]
	for g: String in entry.get("grants", []):
		if not ids.has(g):
			ids.append(g)
	for id: String in ids:
		unlocked[id] = true
	if announce:
		for id: String in ids:
			EventBus.unlock_purchased.emit(id)


## The first entry in the unlock order that hasn't been bought, or {}.
func next_unlock_entry() -> Dictionary:
	for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if not unlocked.has(entry["id"]):
			return entry
	return {}


## 0..1 progress through the planet's unlock order.
func planet_progress() -> float:
	var order: Array = BalanceDB.get_planet_value("unlock_order", [])
	if order.size() <= 1:
		return 0.0
	var done := 0
	for entry: Dictionary in order:
		if unlocked.has(entry["id"]):
			done += 1
	return clampf(float(done - 1) / float(order.size() - 1), 0.0, 1.0)


# --- Planet chests -----------------------------------------------------------
# Rewards at points along the planet's unlock order (global "planet_chests"):
# each opens once per planet, from the progress bar under the goal.

func planet_chests() -> Array:
	if in_event():
		return []  # the event diner has its own prize instead
	return BalanceDB.get_global("planet_chests", [])


func chest_claimed(index: int) -> bool:
	return (_p().get("chests", []) as Array).has(index)


func chest_ready(index: int) -> bool:
	var chests := planet_chests()
	if index < 0 or index >= chests.size() or chest_claimed(index):
		return false
	return planet_progress() >= float((chests[index] as Dictionary).get("at", 1.0)) - 0.0001


func any_chest_ready() -> bool:
	for i in planet_chests().size():
		if chest_ready(i):
			return true
	return false


## What a chest gives, with its text.
static func chest_reward_text(chest: Dictionary) -> String:
	var parts: Array[String] = []
	if int(chest.get("gems", 0)) > 0:
		parts.append("+%d Star Gems" % int(chest["gems"]))
	if int(chest.get("crate", 0)) > 0:
		parts.append("a Mystery Crate")
	if int(chest.get("boost_minutes", 0)) > 0:
		parts.append("%d min of ×2 boost" % int(chest["boost_minutes"]))
	return " + ".join(parts)


## Opens a ready chest and pays it out. Returns the chest ({} if not ready).
func claim_chest(index: int) -> Dictionary:
	if not chest_ready(index):
		return {}
	var chest: Dictionary = planet_chests()[index]
	if not _p().has("chests"):
		_p()["chests"] = []
	(_p()["chests"] as Array).append(index)
	if int(chest.get("gems", 0)) > 0:
		add_gems(int(chest["gems"]))
	if int(chest.get("crate", 0)) > 0:
		Daily.add_bonus_rolls(int(chest["crate"]))
		Daily.changed.emit()
	if int(chest.get("boost_minutes", 0)) > 0:
		Economy.add_boost_seconds(int(chest["boost_minutes"]) * 60)
	Analytics.log_event("planet_chest", {"planet": current_planet, "index": index})
	SaveManager.queue_save()
	return chest


# --- Stations & recipes ----------------------------------------------------

## Products the diner can currently make (from unlocked stations).
func available_products() -> Array[String]:
	var out: Array[String] = []
	for station: Dictionary in BalanceDB.get_planet_value("stations", []):
		if is_unlocked(station["id"]):
			out.append(station["product"])
	return out


## Station levels (global.json "station_levels"): every station starts at
## Lv 1 and levels up to max_level. Each level adds price_per_level of the
## base sell price; milestone levels add a big one-off effect (faster
## cooking, a bigger pile, or a price multiplier).
func _station_levels_cfg() -> Dictionary:
	return BalanceDB.get_global("station_levels", {})


func station_level(station_id: String) -> int:
	return clampi(int(station_levels.get(station_id, 1)), 1, station_max_level())


## Stations top out lower on early planets: Lv 25 on the first, then +10 per
## planet (35, 45...), never above max_level.
func station_max_level(planet_id: String = "") -> int:
	var cfg := _station_levels_cfg()
	var top := maxi(1, int(cfg.get("max_level", 100)))
	var id := planet_id if not planet_id.is_empty() else current_planet
	var index := maxi(0, BalanceDB.planet_ids().find(id))
	return mini(top, int(cfg.get("planet_cap_base", 25)) + int(cfg.get("planet_cap_step", 10)) * index)


func station_milestones() -> Array:
	return _station_levels_cfg().get("milestones", [])


## The next milestone above the station's level, or {} when none is left.
func next_station_milestone(station_id: String) -> Dictionary:
	var level := station_level(station_id)
	for m: Dictionary in station_milestones():
		if int(m["level"]) > level and int(m["level"]) <= station_max_level():
			return m
	return {}


## The milestone exactly at `level`, or {}.
func station_milestone_at(level: int) -> Dictionary:
	for m: Dictionary in station_milestones():
		if int(m["level"]) == level:
			return m
	return {}


## Price of going from `level` to `level + 1` (before any partial pad payment).
## Every station on a planet costs the same at the same level ("same_price"),
## so the player picks which to level; same_price false gives per-station prices.
func station_level_cost(station_id: String, level: int) -> int:
	var base := planet_level_base_cost()
	if not bool(_station_levels_cfg().get("same_price", true)):
		var cfg := BalanceDB.get_station(station_id)
		base = float(cfg.get("upgrade_base_cost", cfg.get("unlock_cost", 0))) \
			* float(BalanceDB.get_planet_value("station_level_cost_multiplier", 1.0))
	var lv := _station_levels_cfg()
	var growth := float(lv.get("cost_growth", 1.08))
	# Cheap early levels, a steeper climb past steep_from_level (Lv 25).
	var knee := int(lv.get("steep_from_level", 0))
	var mult := pow(growth, level - 1)
	if knee > 0 and level > knee:
		mult = pow(growth, knee - 1) * pow(float(lv.get("steep_growth", growth)), level - knee)
	return maxi(1, roundi(base * mult))


func station_pad_id(station_id: String) -> String:
	return "upgrade_" + station_id


## Total price of the next `count` levels, minus what's already been paid
## into the station's upgrade pad. Stops at max level. Returns
## {"levels": how many, "cost": total}.
func station_upgrade_quote(station_id: String, count: int) -> Dictionary:
	var level := station_level(station_id)
	var n := mini(count, station_max_level() - level)
	var cost := 0
	for i in n:
		cost += station_level_cost(station_id, level + i)
	if n > 0:
		cost = maxi(0, cost - int(pad_paid.get(station_pad_id(station_id), 0)))
	return {"levels": maxi(n, 0), "cost": cost}


## How many levels the player can afford right now (at least 1 if any are
## left, so the menu can show the next price), capped at max level.
func station_affordable_levels(station_id: String) -> int:
	var level := station_level(station_id)
	var left := station_max_level() - level
	if left <= 0:
		return 0
	var budget := credits + int(pad_paid.get(station_pad_id(station_id), 0))
	var n := 0
	while n < left:
		var c := station_level_cost(station_id, level + n)
		if c > budget:
			break
		budget -= c
		n += 1
	return maxi(n, 1)


## Buys up to `count` levels from the menu. Returns how many were bought.
func buy_station_levels(station_id: String, count: int) -> int:
	var quote := station_upgrade_quote(station_id, count)
	if int(quote["levels"]) <= 0 or not try_spend(int(quote["cost"])):
		return 0
	pad_paid.erase(station_pad_id(station_id))
	for i in int(quote["levels"]):
		upgrade_station(station_id)
	return int(quote["levels"])


## Adds one level (the menu has already been paid).
func upgrade_station(station_id: String) -> void:
	if station_level(station_id) >= station_max_level():
		return
	station_levels[station_id] = station_level(station_id) + 1
	EventBus.station_upgraded.emit(station_id, station_levels[station_id])
	count_upgrade_levels(1)


# --- Upgrade Stars ---------------------------------------------------------

## Upgrade levels per Star Token (station, captain and robot levels all count).
func levels_per_star() -> int:
	return maxi(1, int(_station_levels_cfg().get("levels_per_star", 50)))


## Levels still to buy before the next upgrade Star.
func levels_to_next_star() -> int:
	return _star_threshold(stars_for_levels(upgrade_levels_total) + 1) - upgrade_levels_total


## Star Tokens earned by `total` upgrade levels: the first early_stars come
## every early_star_levels (25), then one every levels_per_star (50).
func stars_for_levels(total: int) -> int:
	var e_lv := maxi(1, int(_station_levels_cfg().get("early_star_levels", levels_per_star())))
	var e_n := int(_station_levels_cfg().get("early_stars", 0))
	if total <= e_lv * e_n:
		return total / e_lv
	return e_n + (total - e_lv * e_n) / levels_per_star()


## Total upgrade levels needed for the `n`th Star Token.
func _star_threshold(n: int) -> int:
	var e_lv := maxi(1, int(_station_levels_cfg().get("early_star_levels", levels_per_star())))
	var e_n := int(_station_levels_cfg().get("early_stars", 0))
	if n <= e_n:
		return n * e_lv
	return e_lv * e_n + (n - e_n) * levels_per_star()


## Counts bought upgrade levels; every levels_per_star of them gives a Star Token.
func count_upgrade_levels(n: int) -> void:
	upgrade_levels_total += maxi(n, 0)
	var due := stars_for_levels(upgrade_levels_total) - upgrade_stars_awarded
	if due > 0:
		upgrade_stars_awarded += due
		add_star_tokens(due)
		EventBus.toast_requested.emit("★ +%d Star Token%s for %d upgrade levels!" % [due, "s" if due > 1 else "", upgrade_levels_total])
		EventBus.sfx_requested.emit("unlock")
		Analytics.log_event("upgrade_star", {"levels": upgrade_levels_total})


## Adds spendable Star Tokens.
func add_star_tokens(amount: int) -> void:
	if amount <= 0:
		return
	star_tokens += amount
	EventBus.star_tokens_changed.emit(star_tokens, amount)


func try_spend_star_tokens(amount: int) -> bool:
	if amount < 0 or amount > star_tokens:
		return false
	star_tokens -= amount
	EventBus.star_tokens_changed.emit(star_tokens, -amount)
	return true


# --- Ad boost upgrades -----------------------------------------------------

func _boost_upgrade_cfg() -> Dictionary:
	return BalanceDB.get_global("ads", {}).get("boost_upgrade", {})


func ad_boost_max_level() -> int:
	return int(_boost_upgrade_cfg().get("max_level", 30))


## Star Token cost of the next ad boost upgrade, or -1 when maxed.
func ad_boost_upgrade_cost(level: int = -1) -> int:
	var lv := ad_boost_level if level < 0 else level
	if lv >= ad_boost_max_level():
		return -1
	var cfg := _boost_upgrade_cfg()
	return roundi(float(cfg.get("base_cost", 20)) * pow(float(cfg.get("cost_growth", 1.25)), lv))


## The rewarded-ad boost multiplier at an upgrade level (2.0, 2.1, 2.2...).
func ad_boost_multiplier_at(level: int) -> float:
	var base := float(BalanceDB.get_global("ads", {}).get("boost_multiplier", 2.0))
	return base + float(_boost_upgrade_cfg().get("step", 0.1)) * level


func buy_ad_boost_upgrade() -> bool:
	var cost := ad_boost_upgrade_cost()
	if cost < 0 or not try_spend_star_tokens(cost):
		return false
	ad_boost_level += 1
	EventBus.boost_changed.emit()
	Analytics.log_event("ad_boost_upgrade", {"level": ad_boost_level})
	return true


# --- Maxing out a planet ---------------------------------------------------
# The way to the next planet (the rocket fuel, or Magma Market's beacon) goes
# on sale only when everything the Upgrades menu sells on this planet is at
# MAX: every unlock bought, and every station, robot and captain stat at its
# top level for this planet.

## True for the unlocks that lead on to the next planet: each rocket fuel, or
## whatever completes the planet. (The weekend diners' prize isn't one.)
func is_finale_entry(entry: Dictionary) -> bool:
	if entry.is_empty() or in_event():
		return false
	return str(entry.get("id", "")).begins_with("fuel_") or bool(entry.get("completes_planet", false))


## Everything that has to reach MAX here, as {"kind": "station", "robot",
## "captain" or "unlock", "id", "name", "have", "need"}. Robots count 1 for
## being hired plus their levels.
func max_out_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sold: Array[Dictionary] = []
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if not is_finale_entry(e):
			sold.append(e)
	for e: Dictionary in BalanceDB.get_planet_value("side_unlocks", []):
		sold.append(e)
	var on_sale := {}  # every id those unlocks give (some staff are never sold here)
	for e in sold:
		on_sale[str(e["id"])] = true
		for g in e.get("grants", []):
			on_sale[str(g)] = true
	var counted := {}
	for st: Dictionary in BalanceDB.get_planet_value("stations", []):
		var id := str(st["id"])
		counted[id] = true
		out.append(_max_item("station", id, str(st.get("name", id)), station_level(id) if is_unlocked(id) else 0, station_max_level()))
	var robot_top := (BalanceDB.get_global("robot_upgrade_levels", []) as Array).size() + 1
	for s: Dictionary in BalanceDB.get_planet_value("staff", []):
		var id := str(s["id"])
		if on_sale.has(id) or is_unlocked(id):
			counted[id] = true
			out.append(_max_item("robot", id, str(s.get("name", id)), robot_level(id) + 1 if is_unlocked(id) else 0, robot_top))
	for stat: String in captain_levels:
		out.append(_max_item("captain", stat, stat.capitalize(), captain_level(stat), captain_max_level()))
	for e in sold:
		if not counted.has(str(e["id"])):
			out.append(_max_item("unlock", str(e["id"]), str(e.get("name", e["id"])), 1 if is_unlocked(e["id"]) else 0, 1))
	return out


static func _max_item(kind: String, id: String, item_name: String, have: int, need: int) -> Dictionary:
	return {"kind": kind, "id": id, "name": item_name, "have": mini(have, need), "need": need}


## {"done", "total"} things at MAX, "fraction" of all their levels, and the
## ones "left".
func max_out_progress() -> Dictionary:
	var left: Array[Dictionary] = []
	var items := max_out_items()
	var sum := 0.0
	for it in items:
		sum += float(it["have"]) / float(maxi(it["need"], 1))
		if int(it["have"]) < int(it["need"]):
			left.append(it)
	return {"done": items.size() - left.size(), "total": items.size(), "left": left,
		"fraction": sum / float(maxi(items.size(), 1))}


## True once nothing on this planet can be bought or upgraded any further, so
## the rocket fuel (or beacon) can go on sale.
func maxed_out() -> bool:
	for it in max_out_items():
		if int(it["have"]) < int(it["need"]):
			return false
	return true


## Production-time multiplier from the station's "time" milestones.
func station_time_multiplier(station_id: String) -> float:
	var mod := 0.0
	for m: Dictionary in station_milestones():
		if int(m["level"]) <= station_level(station_id) and m["effect"] == "time":
			mod += float(m["value"])
	return maxf(0.1, 1.0 + mod) / (1.0 + Gear.bonus("cook_speed"))


## Pile capacity after "capacity" milestones (they set a new size).
func station_capacity(station_id: String, base_capacity: int) -> int:
	var cap := base_capacity
	for m: Dictionary in station_milestones():
		if int(m["level"]) <= station_level(station_id) and m["effect"] == "capacity":
			cap = maxi(cap, int(m["value"]))
	return cap


## Sell-price multiplier from a station's level: +price_per_level per level
## above 1, times every "price" milestone reached.
func station_price_multiplier(station_id: String) -> float:
	var level := station_level(station_id)
	var mult := 1.0 + float(_station_levels_cfg().get("price_per_level", 0.0)) * (level - 1)
	for m: Dictionary in station_milestones():
		if int(m["level"]) <= level and m["effect"] == "price":
			mult *= float(m["value"])
	return mult


## Sell-price multiplier from the level of the station that makes it.
func product_price_multiplier(product_id: String) -> float:
	for station: Dictionary in BalanceDB.get_planet_value("stations", []):
		if station["product"] == product_id:
			return station_price_multiplier(station["id"])
	return 1.0


func discover_recipe(product_id: String) -> void:
	if discovered_recipes.has(product_id):
		return
	discovered_recipes[product_id] = true
	EventBus.recipe_discovered.emit(product_id)


# --- Robots ----------------------------------------------------------------

func robot_level(staff_id: String) -> int:
	return int(robot_levels.get(staff_id, 0))


func upgrade_robot(staff_id: String) -> void:
	robot_levels[staff_id] = robot_level(staff_id) + 1
	EventBus.robot_upgraded.emit(staff_id, robot_levels[staff_id])


# --- Captain & codex -------------------------------------------------------

## Captain stat interpolated between base and max by upgrade level.
func captain_stat(stat: String) -> float:
	return captain_stat_at(stat, captain_level(stat))


func captain_stat_at(stat: String, level: int) -> float:
	var cfg: Dictionary = BalanceDB.get_global("captain", {}).get(stat, {})
	var t := clampf(float(level) / float(_captain_top_level()), 0.0, 1.0)
	return lerpf(float(cfg.get("base", 0.0)), float(cfg.get("max", 0.0)), t)


func captain_level(stat: String) -> int:
	return int(captain_levels.get(stat, 0))


func _captain_top_level() -> int:
	return maxi(1, int(BalanceDB.get_global("captain", {}).get("upgrade_levels", 1)))


## Like the stations, the captain tops out lower on the first planets (Lv 3 on
## the Moon, 4 on the second, then all 5), and keeps every level when moving on.
func captain_max_level(planet_id: String = "") -> int:
	var cfg: Dictionary = BalanceDB.get_global("captain", {})
	var id := planet_id
	if id.is_empty():
		id = event_home if in_event() else current_planet
	var index := maxi(0, BalanceDB.planet_ids().find(id))
	var cap := int(cfg.get("planet_cap_base", _captain_top_level())) + int(cfg.get("planet_cap_step", 1)) * index
	return clampi(cap, 1, _captain_top_level())


## Cost of the next captain level for `stat`, or -1 when maxed.
func captain_upgrade_cost(stat: String) -> int:
	var costs: Array = BalanceDB.get_global("captain", {}).get("upgrade_costs", {}).get(stat, [])
	var level := captain_level(stat)
	if level >= captain_max_level() or level >= costs.size():
		return -1
	return int(costs[level])


func buy_captain_upgrade(stat: String) -> bool:
	var cost := captain_upgrade_cost(stat)
	if cost < 0 or not try_spend(cost):
		return false
	captain_levels[stat] = captain_level(stat) + 1
	EventBus.captain_upgraded.emit(stat, captain_levels[stat])
	count_upgrade_levels(1)
	return true


## Cost of the next robot level (multiplier × hire cost), or -1 when maxed.
func robot_upgrade_cost(staff_id: String) -> int:
	var levels: Array = BalanceDB.get_global("robot_upgrade_levels", [])
	var level := robot_level(staff_id)
	if level >= levels.size():
		return -1
	for s: Dictionary in BalanceDB.get_planet_value("staff", []):
		if s["id"] == staff_id:
			return roundi(float(s["hire_cost"]) * float(levels[level]["cost_multiplier"]))
	return -1


func buy_robot_upgrade(staff_id: String) -> bool:
	var cost := robot_upgrade_cost(staff_id)
	if cost < 0 or not try_spend(cost):
		return false
	upgrade_robot(staff_id)
	count_upgrade_levels(1)
	return true


# --- Privacy ---------------------------------------------------------------

func needs_consent() -> bool:
	return not bool(consent.get("asked", false))


func set_consent(personalized_ads: bool, share_analytics: bool) -> void:
	consent = {"asked": true, "personalized_ads": personalized_ads, "analytics": share_analytics, "version": 1}
	EventBus.consent_changed.emit()


# --- Settings --------------------------------------------------------------

func get_setting(key: String, default: Variant = null) -> Variant:
	return settings.get(key, default)


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_apply_engine_setting(key)
	EventBus.setting_changed.emit(key, value)


func _apply_engine_setting(key: String) -> void:
	if key == "battery_saver":
		Engine.max_fps = 30 if bool(settings.get(key, false)) else 60


# --- Codex -----------------------------------------------------------------

func mark_served(species_id: String) -> void:
	total_served += 1
	if not codex_seen.has(species_id):
		codex_seen[species_id] = true
		codex_new[species_id] = true
		EventBus.codex_card_unlocked.emit(species_id)
		_check_codex_rewards()


## Filling in all of a planet's species cards unlocks its cosmetic rewards.
func _check_codex_rewards() -> void:
	for planet_id in visited:
		var cfg := BalanceDB.planet_config(planet_id)
		var rewards: Array = cfg.get("codex_rewards", [])
		if rewards.is_empty():
			continue
		var complete := true
		for sp: Dictionary in cfg.get("customers", []):
			if not codex_seen.has(sp["id"]):
				complete = false
		if not complete:
			continue
		for r: Dictionary in rewards:
			if not cosmetics.has(r["id"]):
				cosmetics[r["id"]] = true
				EventBus.cosmetic_unlocked.emit(r["id"], str(r.get("name", r["id"])))


func mark_codex_viewed() -> void:
	if codex_new.is_empty():
		return
	codex_new.clear()
	EventBus.codex_viewed.emit()


func mark_field_manual_viewed() -> void:
	if field_manual_new.is_empty():
		return
	field_manual_new.clear()
	EventBus.codex_viewed.emit()

## Level 1→2 price shared by every station on this planet: the starter
## station's price (scaled per planet), lowered by first_level_multiplier.
func planet_level_base_cost() -> float:
	var stations: Array = BalanceDB.get_planet_value("stations", [])
	var first: Dictionary = stations[0] if not stations.is_empty() else {}
	return float(first.get("upgrade_base_cost", first.get("unlock_cost", 0))) \
		* float(BalanceDB.get_planet_value("station_level_cost_multiplier", 1.0)) \
		* float(_station_levels_cfg().get("first_level_multiplier", 0.75))


## Complaints, walk-out penalties and cash theft start only after the
## tutorial and once the planet's "penalties_after" unlock is owned (the
## Moon waits for its first tables; later planets start with them on).
func penalties_active() -> bool:
	if not tutorial_done:
		return false
	var gate := str(BalanceDB.get_planet_value("penalties_after", ""))
	return gate.is_empty() or is_unlocked(gate)
