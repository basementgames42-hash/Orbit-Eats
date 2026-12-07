class_name UnlockDirector
extends Node3D
## Walks the planet's unlock_order: shows only the next unlock pad, marks it
## with GuideArrows (bouncing arrow + floor arrow by the captain), and keeps
## the HUD goal hint up to date. The tutorial can take over the arrows while
## it points at other things (EventBus.tutorial_guidance).
## Optional "side_unlocks" (e.g. the Cook-bot) get their own pads that appear
## once their "after" unlock is owned; they're never part of the guided chain.

@export var pads_root_path: NodePath
@export var captain_path: NodePath
## Show the floor guide arrow when the captain is farther than this.
@export var guide_distance: float = 4.0

var _pads: Dictionary = {}  # unlock_id -> UnlockPad
var _side_entries: Dictionary = {}  # unlock_id -> side unlock entry
var _current: Dictionary = {}
var _current_pad: UnlockPad
var _captain: Node3D
var _arrows: GuideArrows
var _suppressed: bool = false
## True while the next unlock is rocket fuel but the stations are below the
## level it needs (GameState.fuel_level_required).
var _waiting_for_levels: bool = false


func _ready() -> void:
	_captain = get_node_or_null(captain_path)
	for entry: Dictionary in BalanceDB.get_planet_value("side_unlocks", []):
		_side_entries[entry["id"]] = entry
	for pad in get_node(pads_root_path).get_children():
		if pad is UnlockPad:
			_pads[pad.unlock_id] = pad
			pad.hide_pad()
			pad.purchased.connect(_on_pad_purchased)
	_arrows = GuideArrows.new()
	_arrows.guide_distance = guide_distance
	_arrows.captain = _captain
	add_child(_arrows)
	EventBus.tutorial_guidance.connect(func(active: bool) -> void:
		_suppressed = active
		_point_arrows())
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
		if _current_pad and not _current.is_empty():
			_current_pad.setup(GameState.discounted(int(_current["cost"])), str(_current.get("name", _current["id"])))
			_update_goal())
	EventBus.unlock_purchased.connect(func(_id: String) -> void:
		_refresh_side_pads()
		if _current_pad and not _current.is_empty() and GameState.is_unlocked(_current["id"]):
			_current_pad.hide_pad()
			_current_pad = null
			_advance())
	_advance.call_deferred()
	_refresh_side_pads.call_deferred()
	if not AudioManager.is_music_playing():
		AudioManager.play_music(BalanceDB.current_planet_id)


func _refresh_side_pads() -> void:
	for id: String in _side_entries:
		var pad: UnlockPad = _pads.get(id)
		if pad == null:
			continue
		var entry: Dictionary = _side_entries[id]
		var available := GameState.is_unlocked(str(entry.get("after", ""))) or not entry.has("after")
		if GameState.is_unlocked(id) or not available:
			if pad.visible:
				pad.hide_pad()
		elif not pad.visible:
			pad.setup(GameState.discounted(int(entry["cost"])), str(entry.get("name", id)))
			pad.show_pad()


func _advance() -> void:
	_current = GameState.next_unlock_entry()
	_current_pad = null
	_waiting_for_levels = false
	if _current.is_empty():
		_point_arrows()
		_update_goal()
		return
	if GameState.is_fuel_entry(_current) and not GameState.fuel_unlocked():
		# Rocket fuel waits until every station reaches the planet's level.
		_waiting_for_levels = true
		var waiting_pad: UnlockPad = _pads.get(_current["id"])
		if waiting_pad:
			waiting_pad.hide_pad()
		_point_arrows()
		_update_goal()
		EventBus.onboarding_hint.emit("fuel_levels", "Rocket fuel needs every station at Lv %d. Level them up in Upgrades!" % GameState.fuel_level_required())
		return
	var pad: UnlockPad = _pads.get(_current["id"])
	if pad == null:
		push_warning("UnlockDirector: no pad for '%s', skipping" % _current["id"])
		GameState.unlock_entry(_current)
		_advance()
		return
	_current_pad = pad
	pad.setup(GameState.discounted(int(_current["cost"])), str(_current.get("name", _current["id"])))
	pad.show_pad()
	_point_arrows()
	_update_goal()


func _on_pad_purchased(pad: UnlockPad) -> void:
	if _side_entries.has(pad.unlock_id):
		var side: Dictionary = _side_entries[pad.unlock_id]
		pad.hide_pad()
		GameState.unlock_entry(side)
		EventBus.toast_requested.emit(str(side.get("toast", "%s unlocked!" % side.get("name", side["id"]))))
		return
	if pad != _current_pad:
		return
	var entry := _current
	pad.hide_pad()
	_current_pad = null
	_point_arrows()
	GameState.unlock_entry(entry)
	EventBus.toast_requested.emit(str(entry.get("toast", "%s unlocked!" % entry.get("name", entry["id"]))))
	get_tree().create_timer(0.5).timeout.connect(_advance)


func _debug_unlock_next() -> void:
	if _current.is_empty():
		return
	if _waiting_for_levels:
		for st: Dictionary in BalanceDB.get_planet_value("stations", []):
			while GameState.station_level(st["id"]) < GameState.fuel_level_required():
				GameState.upgrade_station(st["id"])
		return
	if _current_pad:
		GameState.pad_paid.erase(_current_pad.pad_id)
		_on_pad_purchased(_current_pad)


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
	var cost := GameState.discounted(int(_current["cost"]))
	var paid := _current_pad.paid() if _current_pad else 0
	var symbol: String = BalanceDB.get_global("currency_symbol", "")
	var text: String = _current.get("goal", "Unlock the %s" % _current.get("name", _current["id"]))
	EventBus.goal_changed.emit("%s  %s%s" % [text, symbol, HUD.format_number(cost)],
		clampf(float(GameState.credits + paid) / float(maxi(cost, 1)), 0.0, 1.0))


func _point_arrows() -> void:
	_arrows.point_at(null if _suppressed or _current_pad == null else _current_pad)
