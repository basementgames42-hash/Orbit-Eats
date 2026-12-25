class_name ZoneTwist
extends TwistModule
## What an active ZoneFloor lane does to the captain, by the twist config's
## "effect":
##  slow   – wade/trudge at `slow` × speed (tides, goo, snowdrifts)
##  push   – carried along the lane at `push_speed` m/s (wind, currents, belts)
##  boost  – zoom at `boost` × speed (sugar lanes, jet streams)
##  stun   – frozen for `stun_seconds` and drop one item (lightning)
##  stick  – glued for `stun_seconds`, items kept (goo)
##  bounce – hop back off the lane and drop one item (like heat tiles)
## The first time it happens a short shout ("Splash!") and the twist hint
## show, and the Field Manual card is earned.

var _last_safe: Vector3 = Vector3.INF
var _stun_left: float = 0.0
var _immune_left: float = 0.0
var _was_in: bool = false


func modify_velocity(captain: Captain, _desired: Vector3, current: Vector3, delta: float) -> Vector3:
	_immune_left = maxf(_immune_left - delta, 0.0)
	if _stun_left > 0.0:
		_stun_left -= delta
		return Vector3.ZERO
	var zone := captain.get_tree().get_first_node_in_group("zone_floor") as ZoneFloor
	if zone == null:
		return current
	var pos := captain.global_position
	if not zone.is_hot(pos):
		_last_safe = pos
		_was_in = false
		return current
	if not _was_in:
		_was_in = true
		_first_contact(captain, pos)
	match str(cfg.get("effect", "slow")):
		"slow":
			return current.limit_length(captain.move_speed * float(cfg.get("slow", 0.45)))
		"boost":
			if current.length() < 0.1:
				return current
			return current.normalized() * captain.move_speed * float(cfg.get("boost", 1.6))
		"stun", "stick":
			if _immune_left <= 0.0:
				_stun_left = float(cfg.get("stun_seconds", 0.8))
				_immune_left = _stun_left + 1.2
				if str(cfg.get("effect")) == "stun":
					_drop_item(captain, pos)
					EventBus.camera_shake.emit(0.12)
				return Vector3.ZERO
			return current
		"bounce":
			var back := (_last_safe - pos) if _last_safe != Vector3.INF else -current
			back.y = 0.0
			captain.start_jump(zone.escape_point(pos, back, 1.0), 0.3, 0.45, false)
			_drop_item(captain, pos)
			return Vector3.ZERO
	return current


func push_velocity(captain: Captain) -> Vector3:
	if str(cfg.get("effect", "")) != "push":
		return Vector3.ZERO
	var zone := captain.get_tree().get_first_node_in_group("zone_floor") as ZoneFloor
	if zone == null or not zone.is_hot(captain.global_position):
		return Vector3.ZERO
	return zone.lane_dir(captain.global_position) * float(cfg.get("push_speed", 3.0))


func _drop_item(captain: Captain, pos: Vector3) -> void:
	var item := captain.carry.take()
	if item:
		Juice.dust_puff(captain.get_parent(), pos, 0.6, 8)
		item.release()


func _first_contact(captain: Captain, pos: Vector3) -> void:
	var shout := str(cfg.get("shout", ""))
	if not shout.is_empty():
		FloatingText.spawn(captain.get_parent(), pos + Vector3.UP * 2.0, shout, Color(str(cfg.get("look", {}).get("accent", "#FFFFFF"))), 80)
	EventBus.sfx_requested.emit(str(cfg.get("sfx", "jump")))
	if not GameState.field_manual.has(id):
		TwistManager.mark_seen(id)
	var key := id + "_contact"
	if not GameState.hints_seen.has(key):
		GameState.hints_seen[key] = true
		TwistManager.show_hint(id, str(cfg.get("contact_hint", cfg.get("hint", ""))), true)
