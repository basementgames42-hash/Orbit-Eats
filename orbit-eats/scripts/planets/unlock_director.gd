class_name UnlockDirector
extends Node3D
## Walks the planet's unlock_order and keeps the HUD goal hint up to date.
## Unlocks are bought from the HUD's buy card (BuyCard), never by walking:
## `offers()` lists what can be bought right now (the next unlock in the
## chain plus any side unlocks) and `buy(id)` pays for one.
## Optional "side_unlocks" (e.g. the Cook-bot) become available once their
## "after" unlock is owned; they're never part of the guided chain.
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
## True while the next unlock is rocket fuel but the stations are below the
## level it needs (GameState.fuel_level_required).
var _waiting_for_levels: bool = false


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
	_refund_pad_payments()
	EventBus.credits_changed.connect(func(_c: int, _d: int) -> void: _update_goal())
	EventBus.debug_unlock_next_requested.connect(_debug_unlock_next)
	EventBus.station_upgraded.connect(func(_id: String, _lvl: int) -> void:
		if _waiting_for_levels:
			if GameState.fuel_unlocked():
				EventBus.toast_requested.emit("Every station at Lv %d: rocket fuel is on sale!" % GameState.fuel_level_required())
				_advance()
			else:
				_update_goal())
	EventBus.franchise_changed.connect(func() -> void:  # Bulk Deals changes prices
		_update_goal()
		offers_changed.emit())
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == str(BalanceDB.get_planet_value("penalties_after", "")):
			EventBus.onboarding_hint.emit("penalties_on", "Busy diner! Serve customers before they get grumpy, and grab cash before it gets swiped.")
		if not _current.is_empty() and GameState.is_unlocked(_current["id"]):
			_advance()
		offers_changed.emit())
	_advance.call_deferred()
	if not AudioManager.is_music_playing():
		AudioManager.play_music(BalanceDB.current_planet_id)


## Credits an old save paid into floor pads (unlock or station upgrade pads)
## go back to the player.
func _refund_pad_payments() -> void:
	var total := 0
	for k in GameState.pad_paid:
		total += int(GameState.pad_paid[k])
	if total <= 0:
		return
	GameState.pad_paid.clear()
	GameState.credits += total
	EventBus.credits_changed.emit(GameState.credits, total)


func price_of(entry: Dictionary) -> int:
	return GameState.discounted(int(entry.get("cost", 0)))


## The next unlock in the chain ({} when done or waiting for station levels).
func current_entry() -> Dictionary:
	return {} if _waiting_for_levels else _current


## Everything that can be bought right now, next chain unlock first.
func offers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _current.is_empty() and not _waiting_for_levels and not GameState.is_unlocked(_current["id"]):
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
		if not GameState.try_spend(price_of(entry)):
			return false
		_complete(entry)
		_showcase(entry)
		return true
	return false


func _complete(entry: Dictionary) -> void:
	GameState.unlock_entry(entry)
	EventBus.sfx_requested.emit("unlock")
	EventBus.toast_requested.emit(str(entry.get("toast", "%s unlocked!" % entry.get("name", entry["id"]))))
	Analytics.log_event("unlock_bought", {"id": entry["id"]})


func _advance() -> void:
	_current = GameState.next_unlock_entry()
	_waiting_for_levels = false
	if not _current.is_empty() and int(_current.get("cost", 0)) <= 0:
		# Free entries (an old save reaching a now-free unlock) are just granted.
		GameState.unlock_entry(_current)  # its unlock_purchased advances again
		return
	if not _current.is_empty() and GameState.is_fuel_entry(_current) and not GameState.fuel_unlocked():
		# Rocket fuel waits until every station reaches the planet's level.
		_waiting_for_levels = true
		EventBus.onboarding_hint.emit("fuel_levels", "Rocket fuel needs every station at Lv %d. Level them up in Upgrades!" % GameState.fuel_level_required())
	_update_goal()
	offers_changed.emit()


func _debug_unlock_next() -> void:
	if _current.is_empty():
		return
	if _waiting_for_levels:
		for st: Dictionary in BalanceDB.get_planet_value("stations", []):
			while GameState.station_level(st["id"]) < GameState.fuel_level_required():
				GameState.upgrade_station(st["id"])
		return
	_complete(_current)


func _update_goal() -> void:
	if _current.is_empty():
		if GameState.planet_complete:
			var done_text := str(BalanceDB.get_planet_value("complete_goal", ""))
			if done_text.is_empty():
				done_text = "Rocket fueled! Next stop: %s" % BalanceDB.get_planet_value("next_planet_name", "the stars")
			EventBus.goal_changed.emit(done_text, -1.0)
		return
	if _waiting_for_levels:
		var p := GameState.fuel_level_progress()
		EventBus.goal_changed.emit("Level all stations to Lv %d  (%d/%d)" % [GameState.fuel_level_required(), p.x, p.y],
			float(p.x) / float(maxi(p.y, 1)))
		return
	var cost := price_of(_current)
	var symbol: String = BalanceDB.get_global("currency_symbol", "")
	var text: String = _current.get("goal", "Unlock the %s" % _current.get("name", _current["id"]))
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
	return null
