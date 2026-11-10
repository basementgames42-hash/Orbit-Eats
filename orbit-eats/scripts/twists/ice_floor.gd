class_name IceFloorTwist
extends TwistModule
## Ice floors (Frostbite Station): on ice the captain keeps momentum —
## acceleration drops to acceleration_multiplier and they slide about
## slide_distance metres after the thumb is released. Carrying more than
## drop_carry_threshold items on ice risks dropping (and shattering) the top
## item. Robots aren't affected. During a Blizzard the ice is slipperier.

var _drop_hint_shown: bool = false


## Captain movement modifier (see Captain.movement_modifiers).
func modify_velocity(captain: Captain, desired: Vector3, current: Vector3, delta: float) -> Vector3:
	var ice := captain.get_tree().get_first_node_in_group("ice_floor") as IceFloor
	if ice == null or not ice.is_icy(captain.global_position):
		return current
	if not GameState.field_manual.has(id):
		TwistManager.mark_seen(id)  # first steps on ice earn the Field Manual card
	var slip := 1.0
	if Economy.rush_active:
		slip = float(BalanceDB.get_planet_value("rush", {}).get("ice_slip_multiplier", 1.0))
	var horizontal := Vector3(captain.velocity.x, 0, captain.velocity.z)
	var result: Vector3
	if desired.length() > 0.01:
		result = horizontal.move_toward(desired, captain.acceleration * float(cfg.get("acceleration_multiplier", 0.3)) / slip * delta)
	else:
		# Decelerate so that sliding from full speed covers slide_distance (v² = 2·a·d).
		var slide := float(cfg.get("slide_distance", 1.5)) * slip
		var decel := captain.move_speed * captain.move_speed / (2.0 * maxf(slide, 0.1))
		result = horizontal.move_toward(Vector3.ZERO, decel * delta)
	_maybe_drop(captain, delta)
	return result


func _maybe_drop(captain: Captain, delta: float) -> void:
	if captain.carry.count() <= int(cfg.get("drop_carry_threshold", 6)):
		return
	if randf() >= float(cfg.get("drop_chance_per_second", 0.05)) * delta:
		return
	var item := captain.carry.take()
	if item == null:
		return
	Shards.spawn(captain.get_parent(), captain.global_position + Vector3.UP * 0.8, item.product_id)
	item.release()
	EventBus.item_shattered.emit(captain.global_position)
	EventBus.sfx_requested.emit("drop")
	if not GameState.hints_seen.has("ice_drop"):
		GameState.hints_seen["ice_drop"] = true
		TwistManager.show_hint(id, str(cfg.get("drop_hint", "")), true)
