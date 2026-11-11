class_name HeatTilesTwist
extends TwistModule
## Heat-cycle tiles (Magma Market): stepping on a Hot magma tile bounces the
## captain back about bounce_distance metres off the tile and drops one item
## (no damage or health: it stays casual). Heat Shield Boots (an unlock) let
## the captain cross Hot tiles without bouncing, at boots_speed_multiplier
## speed. Robots wait for tiles to cool (see Robot); the Golem-bot ignores them.

var _last_safe: Vector3 = Vector3.INF


func boots_on() -> bool:
	return GameState.is_unlocked(str(cfg.get("boots_unlock", "heat_shield_boots")))


## Captain movement modifier (see Captain.movement_modifiers).
func modify_velocity(captain: Captain, _desired: Vector3, current: Vector3, _delta: float) -> Vector3:
	var heat := captain.get_tree().get_first_node_in_group("heat_floor") as HeatFloor
	if heat == null:
		return current
	var pos := captain.global_position
	if not heat.is_hot(pos):
		_last_safe = pos
		return current
	if boots_on():
		return current.limit_length(captain.move_speed * float(cfg.get("boots_speed_multiplier", 0.5)))
	_bounce(captain, heat)
	return Vector3.ZERO


func _bounce(captain: Captain, heat: HeatFloor) -> void:
	var pos := captain.global_position
	var back := Vector3.ZERO
	if _last_safe != Vector3.INF:
		back = _last_safe - pos
		back.y = 0.0
	var target := heat.escape_point(pos, back, float(cfg.get("bounce_distance", 1.0)))
	captain.start_jump(target, 0.3, 0.45, false)
	EventBus.camera_shake.emit(0.15)
	EventBus.sfx_requested.emit("sad")
	EventBus.captain_bounced.emit(pos)
	FloatingText.spawn(captain.get_parent(), pos + Vector3.UP * 2.0, "Too hot!", Color("#FF6B35"), 80)
	var item := captain.carry.take()
	if item:
		Juice.dust_puff(captain.get_parent(), pos, 0.6, 8)
		item.release()
	if not GameState.field_manual.has(id):
		TwistManager.mark_seen(id)
	if not GameState.hints_seen.has("heat_bounce"):
		GameState.hints_seen["heat_bounce"] = true
		TwistManager.show_hint(id, str(cfg.get("bounce_hint", "")), true)
