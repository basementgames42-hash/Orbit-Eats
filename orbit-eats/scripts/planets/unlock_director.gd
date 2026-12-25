class_name UnlockDirector
extends Node3D
## Walks the planet's unlock_order and keeps the HUD goal hint up to date.
## Unlocks are bought from the Upgrades menu (UpgradesMenu), never by walking:
## `offers()` lists what can be bought right now (the next unlock in the
## chain plus any side unlocks) and `buy(id)` pays for one.
## Optional "side_unlocks" (e.g. the Cook-bot) become available once their
## "after" unlock is owned; they're never part of the guided chain.
## What leads on to the next planet (rocket fuel, or the HQ beacon) stays off
## sale until everything else here is at MAX (GameState.maxed_out).
## The old floor UnlockPads stay in the scenes only as hidden markers; any
## credits an old save had paid into them are refunded.

signal offers_changed

@export var pads_root_path: NodePath
@export var captain_path: NodePath
## Kept for scene compatibility (the floor arrow is no longer used).
@export var guide_distance: float = 4.0

var _side_entries: Dictionary = {}  # unlock_id -> side unlock entry
var _current: Dictionary = {}
var _captain: Node3D
## True while the next unlock is the way to the next planet (rocket fuel, or
## the HQ beacon) and something here isn't at MAX yet.
var _waiting_for_max: bool = false
## True while a weekend diner's prize is next but side unlocks are still
## unbought: the prize is always the very last purchase.
var _waiting_for_extras: bool = false
## Floor pads by the rocket, one per fuel level (unlock_id -> UnlockPad). The
## fuel level on sale shows its glowing circle; the captain stands on it to
## pay, like the old floor pads.
var _fuel_pads: Dictionary = {}


func _ready() -> void:
	add_to_group("unlock_director")
	_captain = get_node_or_null(captain_path)
	for entry: Dictionary in BalanceDB.get_planet_value("side_unlocks", []):
		_side_entries[entry["id"]] = entry
	var root := get_node_or_null(pads_root_path)
	if root:
		for pad in root.get_children():
			if pad is UnlockPad:
				pad.hide_pad()
				if str(pad.unlock_id).begins_with("fuel_") or _wants_pad(str(pad.unlock_id)):
					_fuel_pads[str(pad.unlock_id)] = pad
					pad.purchased.connect(_on_fuel_pad_purchased)
	_refund_pad_payments()
	EventBus.credits_changed.connect(func(_c: int, _d: int) -> void: _update_goal())
	EventBus.debug_unlock_next_requested.connect(_debug_unlock_next)
	for upgraded: Signal in [EventBus.station_upgraded, EventBus.robot_upgraded, EventBus.captain_upgraded]:
		upgraded.connect(func(_id: String, _lvl: int) -> void: _check_maxed_out())
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == str(BalanceDB.get_planet_value("penalties_after", "")):
			EventBus.onboarding_hint.emit("penalties_on", "Busy diner! Serve customers before they get grumpy, and grab cash before it gets swiped.")
		if not _current.is_empty() and GameState.is_unlocked(_current["id"]):
			_advance()
		elif _waiting_for_max:
			_check_maxed_out()
		elif _waiting_for_extras:
			if _unowned_extras().is_empty():
				EventBus.toast_requested.emit("Diner complete: %s is on sale!" % _finale_name())
				_advance()
			else:
				_update_goal()
		offers_changed.emit())
	_advance.call_deferred()
	if not AudioManager.is_music_playing():
		AudioManager.play_music(BalanceDB.current_planet_id)


## Puts the rocket fuel (or beacon) on sale once the last thing hits MAX.
func _check_maxed_out() -> void:
	if not _waiting_for_max:
		return
	if GameState.maxed_out():
		EventBus.toast_requested.emit("Everything's at MAX: %s is on sale!" % _finale_name())
		_advance()
	else:
		_update_goal()


## Credits an old save paid into floor pads (unlock or station upgrade pads)
## go back to the player. Fuel pads are in use, so their payments stay.
func _refund_pad_payments() -> void:
	var total := 0
	for k in GameState.pad_paid.keys():
		if _fuel_pads.has(str(k)):
			continue
		total += int(GameState.pad_paid[k])
		GameState.pad_paid.erase(k)
	if total <= 0:
		return
	GameState.credits += total
	EventBus.credits_changed.emit(GameState.credits, total)


func price_of(entry: Dictionary) -> int:
	return int(entry.get("cost", 0))


## True when this fuel level is bought by standing on its floor pad (so the
## Upgrades menu leaves it out).
func has_fuel_pad(entry: Dictionary) -> bool:
	return _fuel_pads.has(str(entry.get("id", "")))


## Unlocks bought on a floor circle besides rocket fuel: entries with
## "pad": true (the event diners' Grand Prize).
func _wants_pad(id: String) -> bool:
	for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if str(entry["id"]) == id:
			return bool(entry.get("pad", false))
	return false


## Shows the circle for the fuel level on sale; hides the others.
func _refresh_fuel_pads() -> void:
	var on_sale := current_entry()
	var fuel_count := _fuel_pads.keys().filter(func(k: String) -> bool: return k.begins_with("fuel_")).size()
	for id: String in _fuel_pads:
		var pad: UnlockPad = _fuel_pads[id]
		if not on_sale.is_empty() and str(on_sale["id"]) == id and not GameState.is_unlocked(id):
			var fuel := id.begins_with("fuel_")
			pad.setup(price_of(on_sale), "Rocket Fuel %s/%d" % [id.trim_prefix("fuel_"), fuel_count] if fuel else str(on_sale.get("name", id)))
			if not pad.visible:
				pad.show_pad()
				if fuel:
					EventBus.onboarding_hint.emit("fuel_pad", "Rocket fuel is ready! Stand on the glowing circle by the rocket to fill it up.")
				elif on_sale.has("pad_hint"):
					EventBus.onboarding_hint.emit("pad_" + id, str(on_sale["pad_hint"]))
		elif pad.visible:
			pad.hide_pad()


## The captain paid off a fuel pad.
func _on_fuel_pad_purchased(pad: UnlockPad) -> void:
	var entry := current_entry()
	if entry.is_empty() or str(entry["id"]) != str(pad.unlock_id):
		return
	pad.hide_pad()
	_complete(entry)
	_showcase(entry)


## The next unlock in the chain ({} when done or while it's held back).
func current_entry() -> Dictionary:
	return {} if _waiting_for_max or _waiting_for_extras else _current


## Side unlocks not bought yet, in config order.
func _unowned_extras() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in _side_entries:
		if not GameState.is_unlocked(id):
			out.append(_side_entries[id])
	return out


## Everything that can be bought right now, next chain unlock first.
func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _current.is_empty() and not _waiting_for_max and not _waiting_for_extras and not GameState.is_unlocked(_current["id"]):
		out.append(_current)
	for id: String in _side_entries:
		var entry: Dictionary = _side_entries[id]
		var available := not entry.has("after") or GameState.is_unlocked(str(entry.get("after", "")))
		if available and not GameState.is_unlocked(id):
			out.append(entry)
	return out


## Pays for an offered unlock. Returns false if it isn't offered or affordable.
func buy(unlock_id: String) -> bool:
	for entry in offers():
		if entry["id"] != unlock_id:
			continue
		# A fuel level partly paid on its pad only costs the rest.
		var paid := int(GameState.pad_paid.get(str(entry["id"]), 0))
		if not GameState.try_spend(maxi(price_of(entry) - paid, 0)):
			return false
		GameState.pad_paid.erase(str(entry["id"]))
		_complete(entry)
		_showcase(entry)
		return true
	return false


func _complete(entry: Dictionary) -> void:
	GameState.unlock_entry(entry)
	EventBus.sfx_requested.emit("unlock")
	EventBus.toast_requested.emit(str(entry.get("toast", "%s unlocked!" % entry.get("name", entry["id"]))))
	Analytics.log_event("unlock_bought", {"id": entry["id"]})


## What finishes this map, for messages (rocket fuel; the maps without a
## rocket name their own with "finale_name").
func _finale_name() -> String:
	return str(BalanceDB.get_planet_value("finale_name", "rocket fuel"))


func _advance() -> void:
	_current = GameState.next_unlock_entry()
	_waiting_for_max = false
	_waiting_for_extras = false
	if _current.is_empty():
		GameState.ensure_complete()
	if not _current.is_empty() and int(_current.get("cost", 0)) <= 0:
		# Free entries (an old save reaching a now-free unlock) are just granted.
		GameState.unlock_entry(_current)  # its unlock_purchased advances again
		return
	if GameState.is_finale_entry(_current):
		if not GameState.maxed_out():
			_waiting_for_max = true
			EventBus.onboarding_hint.emit("max_out", "Next stop: %s! It goes on sale when everything in Upgrades is at MAX." % _finale_name())
	elif not _current.is_empty() and bool(_current.get("completes_planet", false)) and not _unowned_extras().is_empty():
		# A weekend diner's prize comes last: every side unlock first.
		_waiting_for_extras = true
		EventBus.onboarding_hint.emit("finish_extras", "Almost there! Buy everything under New for your diner in Upgrades, then %s goes on sale." % _finale_name())
	_update_goal()
	_refresh_fuel_pads()
	offers_changed.emit()


func _debug_unlock_next() -> void:
	if _current.is_empty():
		return
	if _waiting_for_max:
		debug_max_out()
		return
	if _waiting_for_extras:
		for entry in _unowned_extras():
			_complete(entry)  # the last one's unlock_purchased advances
		return
	_complete(_current)


## Test helper: buys and levels up everything the planet asks for, for free.
func debug_max_out() -> void:
	for entry in _unowned_extras():
		_complete(entry)
	for it in GameState.max_out_items():
		for i in int(it["need"]) - int(it["have"]):
			match str(it["kind"]):
				"station":
					GameState.upgrade_station(it["id"])
				"robot":
					GameState.upgrade_robot(it["id"])
				"captain":
					GameState.captain_levels[it["id"]] = GameState.captain_level(it["id"]) + 1
					EventBus.captain_upgraded.emit(it["id"], GameState.captain_level(it["id"]))


func _update_goal() -> void:
	if _current.is_empty():
		if GameState.planet_complete:
			var done_text := str(BalanceDB.get_planet_value("complete_goal", ""))
			if done_text.is_empty():
				done_text = "FUELED! NEXT STOP: %s" % str(BalanceDB.get_planet_value("next_planet_name", "the stars")).to_upper()
			EventBus.goal_changed.emit(done_text, -1.0)
		return
	if _waiting_for_max:
		var p := GameState.max_out_progress()
		EventBus.goal_changed.emit("MAX everything for %s  (%d/%d)" % [_finale_name(), p["done"], p["total"]], p["fraction"])
		return
	if _waiting_for_extras:
		var left := _unowned_extras()
		var total := _side_entries.size()
		var nxt: Dictionary = left.front() if not left.is_empty() else {}
		EventBus.goal_changed.emit("Buy the %s before %s  (%d/%d)" % [nxt.get("name", "upgrades"), _finale_name(), total - left.size(), total],
			float(total - left.size()) / float(maxi(total, 1)))
		return
	var cost := price_of(_current)
	if has_fuel_pad(_current):  # what's still owed after paying into the circle
		cost = maxi(cost - int(GameState.pad_paid.get(str(_current["id"]), 0)), 0)
	var symbol: String = BalanceDB.get_global("currency_symbol", "")
	var text: String = _current.get("goal", "Unlock the %s" % _current.get("name", _current["id"]))
	if has_fuel_pad(_current):
		text += ": stand on the pad"
	EventBus.goal_changed.emit("%s  %s%s" % [text, symbol, HUD.format_number(cost)],
		clampf(float(GameState.credits) / float(maxi(cost, 1)), 0.0, 1.0))


## After buying from the card: the camera glides to the new station, table,
## robot or rocket tank for a moment (it drops in with dust), then returns.
## Off with Reduce Motion.
func _showcase(entry: Dictionary) -> void:
	if bool(GameState.get_setting("reduce_motion", false)):
		return
	await get_tree().process_frame  # robots spawn on unlock_purchased
	var target := _showcase_target(entry)
	var cam := get_viewport().get_camera_3d()
	var rig := cam.get_parent() as CameraRig if cam else null
	if target == null or rig == null or rig._cine_target != null:
		return
	rig.cinematic(target, float(BalanceDB.get_global("unlock_showcase", {}).get("distance", 9.0)))
	await get_tree().create_timer(float(BalanceDB.get_global("unlock_showcase", {}).get("seconds", 1.6))).timeout
	if is_instance_valid(rig) and rig._cine_target == target:
		rig.cinematic(null)


func _showcase_target(entry: Dictionary) -> Node3D:
	var ids: Array = [str(entry["id"])]
	ids.append_array(entry.get("grants", []))
	for s in get_tree().get_nodes_in_group("stations"):
		if ids.has(str(s.get("station_id"))):
			return s
	for t in get_tree().get_nodes_in_group("tables"):
		if ids.has(str(t.get("table_id"))):
			return t
	var bay := get_parent().get_node_or_null("ChargingBay") as ChargingBay
	if bay:
		for id in ids:
			if bay.robots.has(id):
				var r: Variant = bay.robots[id]
				if r is Array:
					r = (r as Array).front() if not (r as Array).is_empty() else null
				if r is Node3D:
					return r
	if str(entry["id"]).begins_with("fuel"):
		return get_parent().get_node_or_null("RocketPad") as Node3D
	if entry.has("showcase"):  # a named node, e.g. the event diners' Prize Booth
		return get_parent().find_child(str(entry["showcase"]), true, false) as Node3D
	return null
