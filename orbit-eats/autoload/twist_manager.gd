extends Node
## Active twists per planet, recap cards, contextual hint counts and the
## Field Manual.
##
## The planet config names one "new" and one "returning" twist; each active
## twist gets a TwistModule. Contextual hints follow the doc: a hint bubble
## shows (for hint_duration seconds) when a twist matters, at most once per
## hint_cooldown, and stops for the session after
## hint_max_successes_per_session successful uses.

const MODULES := {
	"hot_food": preload("res://scripts/twists/hot_food.gd"),
	"ice_floor": preload("res://scripts/twists/ice_floor.gd"),
	"low_gravity": preload("res://scripts/twists/low_gravity.gd"),
	"heat_tiles": preload("res://scripts/twists/heat_tiles.gd"),
	"tides": preload("res://scripts/twists/tide_twist.gd"),
	"sandstorm": preload("res://scripts/twists/sandstorm_twist.gd"),
	"power_outage": preload("res://scripts/twists/outage_twist.gd"),
	"foraging": preload("res://scripts/twists/forage_twist.gd"),
	"conveyors": preload("res://scripts/twists/conveyor_twist.gd"),
	"jelly_pads": preload("res://scripts/twists/jelly_twist.gd"),
	"frogs": preload("res://scripts/twists/frog_twist.gd"),
	"prism": preload("res://scripts/twists/prism_twist.gd"),
	"meteors": preload("res://scripts/twists/meteor_twist.gd"),
	"wormholes": preload("res://scripts/twists/wormhole_twist.gd"),
}

var modules: Dictionary = {}  # twist_id -> TwistModule
var _session_successes: Dictionary = {}  # twist_id -> int
var _last_hint_time: Dictionary = {}  # twist_id -> msec


func _ready() -> void:
	reload()
	EventBus.item_picked_up.connect(func(item: Node3D, carrier: Node) -> void:
		for m: TwistModule in modules.values():
			m.on_item_picked_up(item as FoodItem, carrier))


## Rebuilds modules from the current planet config (call after a planet change).
func reload() -> void:
	modules.clear()
	for id in active_twists():
		var cfg: Variant = BalanceDB.get_planet_value(id, {})
		if MODULES.has(id):
			modules[id] = MODULES[id].new(id, cfg)
		elif cfg is Dictionary and (cfg as Dictionary).has("effect"):
			# Planets 5+: zone-lane twists described entirely in config.
			modules[id] = ZoneTwist.new(id, cfg)


## How far a twist raises the floor at a spot (Coral Cove's boardwalks).
func floor_height(world_pos: Vector3) -> float:
	var h := 0.0
	for m: TwistModule in modules.values():
		h = maxf(h, m.floor_height(world_pos))
	return h


func _cfg() -> Dictionary:
	return BalanceDB.get_global("twists", {})


## [new, returning] twist ids for the current planet (nulls skipped).
func active_twists() -> Array[String]:
	var out: Array[String] = []
	var t: Dictionary = BalanceDB.get_planet_value("twists", {})
	for key in ["new", "returning"]:
		if t.get(key) != null:
			out.append(str(t[key]))
	return out


func is_new_twist(id: String) -> bool:
	return BalanceDB.get_planet_value("twists", {}).get("new") == id


func is_active(id: String) -> bool:
	return modules.has(id)


func all_twist_ids() -> Array:
	return (_cfg().get("defs", {}) as Dictionary).keys()


## Card data for a twist: global def with the planet's overrides on top.
func def(id: String) -> Dictionary:
	var d: Dictionary = (_cfg().get("defs", {}).get(id, {}) as Dictionary).duplicate()
	var planet_cfg: Variant = BalanceDB.get_planet_value(id, {})
	if planet_cfg is Dictionary:
		for k in ["name", "rule", "hint"]:
			if planet_cfg.has(k):
				d[k] = planet_cfg[k]
	return d


# --- Hot food helpers (used by items and payments) --------------------------

func hot_food() -> HotFoodTwist:
	return modules.get("hot_food")


func serve_multiplier(product_id: String, item_state: Dictionary) -> float:
	var mult := 1.0
	for m: TwistModule in modules.values():
		mult *= m.serve_multiplier(product_id, item_state)
	return mult


# --- Hints -------------------------------------------------------------------

## Shows a contextual hint unless the player has already succeeded enough
## times this session, or one was shown recently. `force` skips both checks
## (used for first-time teaching).
func show_hint(id: String, text: String, force: bool = false) -> void:
	if text.is_empty():
		return
	var cfg := _cfg()
	if not force:
		if int(_session_successes.get(id, 0)) >= int(cfg.get("hint_max_successes_per_session", 3)):
			return
		var since := (Time.get_ticks_msec() - int(_last_hint_time.get(id, -1000000))) / 1000.0
		if since < float(cfg.get("hint_cooldown", 20.0)):
			return
	_last_hint_time[id] = Time.get_ticks_msec()
	EventBus.hint_requested.emit(text, float(cfg.get("hint_duration", 3.0)))


func register_success(id: String) -> void:
	_session_successes[id] = int(_session_successes.get(id, 0)) + 1
	EventBus.twist_success.emit(id)


func session_successes(id: String) -> int:
	return int(_session_successes.get(id, 0))


# --- Field Manual, intro and refresher -------------------------------------

func mark_seen(id: String) -> void:
	if GameState.field_manual.has(id):
		return
	GameState.field_manual[id] = true
	GameState.field_manual_new[id] = true
	EventBus.field_manual_updated.emit(id)


func needs_intro() -> bool:
	return not GameState.intros_seen.has(BalanceDB.current_planet_id)


## The intro card only introduces the twists; their Field Manual cards are
## earned the first time the twist actually matters in play.
func mark_intro_seen() -> void:
	GameState.intros_seen[BalanceDB.current_planet_id] = true
	Analytics.log_event("tutorial_step", {"step": "planet_intro", "planet": BalanceDB.current_planet_id})


## True when the player was away long enough to deserve a twist refresher.
func needs_refresher(seconds_away: float) -> bool:
	return seconds_away >= float(_cfg().get("recap_after_days", 7)) * 86400.0
