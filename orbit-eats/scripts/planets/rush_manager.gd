class_name RushManager
extends Node
## Timed rush events from the planet's "rush" config (Frostbite Station's
## Blizzard, later Lightning Rush and Eruption): every interval[0..1] seconds
## a rush lasts `duration` seconds, customers arrive spawn_multiplier× as
## often and tips are multiplied by tip_multiplier. Other systems read
## Economy.rush_active (e.g. the ice gets slipperier).

var active: bool = false
var time_left: float = 0.0
var _until_next: float = 0.0
var _cfg: Dictionary = {}


func _ready() -> void:
	add_to_group("rush_manager")
	_cfg = BalanceDB.get_planet_value("rush", {})
	if _cfg.is_empty():
		set_process(false)
		return
	_schedule()
	EventBus.debug_rush_requested.connect(start_rush)
	tree_exiting.connect(func() -> void: Economy.rush_active = false)


func _schedule() -> void:
	var iv: Array = _cfg.get("interval", [480, 600])
	_until_next = randf_range(float(iv[0]), float(iv[1]))
	var weekly: Variant = WeeklyEvents.modifier("rush_interval", null)
	if weekly != null:
		_until_next = float(weekly)  # weekly event: rushes come on a fixed timer


func start_rush() -> void:
	if active or _cfg.is_empty():
		return
	active = true
	time_left = float(_cfg.get("duration", 45))
	Economy.rush_active = true
	EventBus.rush_changed.emit(true)
	EventBus.toast_requested.emit(str(_cfg.get("banner", "Rush!")))
	EventBus.camera_shake.emit(0.2)
	Analytics.log_event("rush_started", {"name": _cfg.get("name", "rush"), "planet": BalanceDB.current_planet_id})


func _process(delta: float) -> void:
	if active:
		time_left -= delta
		if time_left <= 0.0:
			active = false
			Economy.rush_active = false
			EventBus.rush_changed.emit(false)
			_schedule()
		return
	_until_next -= delta
	if _until_next <= 0.0:
		start_rush()


func display_name() -> String:
	return str(_cfg.get("name", "Rush"))
