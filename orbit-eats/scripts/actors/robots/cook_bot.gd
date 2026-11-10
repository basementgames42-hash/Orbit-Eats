class_name CookBot
extends Robot
## Works one station (config "station"). While it's standing at the station
## and the pile is low, the station cooks faster ("boost"), keeping it running.

var _station: Station


func _job(_delta: float) -> void:
	if not _should_think():
		return
	if _station == null or not _station.is_active():
		_station = _find_station()
		if _station == null:
			return
	var spot := _station.cook_spot()
	var d := spot - global_position
	d.y = 0.0
	var arrived := d.length() < 0.5
	if not arrived and not is_moving():
		go_to(spot)
	_station.set_cook(self if arrived else null,
		float(staff_cfg.get("boost", 2.0)), float(staff_cfg.get("low_pile_fraction", 0.5)))
	if arrived:
		var face := _station.global_position - global_position
		model.rotation.y = atan2(-face.x, -face.z)


func _find_station() -> Station:
	var wanted: String = staff_cfg.get("station", "")
	var fallback: Station = null
	for s: Station in get_tree().get_nodes_in_group("stations"):
		if not s.is_active():
			continue
		if s.station_id == wanted:
			return s
		if fallback == null:
			fallback = s
	return fallback
