class_name LowGravityTwist
extends TwistModule
## Low gravity (Nimbus Station): the diner is split into floating platforms.
## Walking into a Jump Pad floats the captain across the gap in an arc of
## about float_time seconds while the tray's stack drifts apart. Landing with
## more than float_away_threshold items has a float_away_chance of one item
## floating off; it can be caught within catch_window seconds.
## Gravity Boots (an unlock) shorten the float and stop items floating away.
## During a Lightning Rush, pads launch the captain jump_multiplier× farther.

var _float_hint_shown: bool = false


func boots_on() -> bool:
	return GameState.is_unlocked(str(cfg.get("boots_unlock", "gravity_boots")))


func float_time() -> float:
	var t := float(cfg.get("float_time", 1.2))
	if boots_on():
		t *= float(cfg.get("boots_float_multiplier", 0.6))
	return t


func arc_height() -> float:
	var h := float(cfg.get("arc_height", 2.2))
	return h * 0.7 if boots_on() else h


## Where a jump from the pad at `from` towards the pad at `to` lands: just
## past the far pad (so it doesn't fire straight back), and farther still
## during a rush.
func landing_point(from: Vector3, to: Vector3) -> Vector3:
	var dir := to - from
	dir.y = 0.0
	var dist := dir.length()
	dir = dir.normalized()
	var extra := float(cfg.get("landing_offset", 1.1))
	if Economy.rush_active:
		var mult := float(BalanceDB.get_planet_value("rush", {}).get("jump_multiplier", 1.0))
		extra += dist * (mult - 1.0)
	return to + dir * extra


## Called by a JumpPad when the captain walks into it.
func on_jump(_captain: Captain) -> void:
	if not GameState.field_manual.has(id):
		TwistManager.mark_seen(id)  # the first jump earns the Field Manual card


func on_captain_landed(captain: Captain) -> void:
	TwistManager.register_success(id)
	if boots_on() or captain.carry.count() <= int(cfg.get("float_away_threshold", 8)):
		return
	if randf() >= float(cfg.get("float_away_chance", 0.1)):
		return
	var item := captain.carry.take()
	if item == null:
		return
	FloatingItem.spawn(captain, item, float(cfg.get("catch_window", 2.0)), float(cfg.get("catch_radius", 1.4)))
	EventBus.item_floated_away.emit(captain.global_position)
	EventBus.sfx_requested.emit("popup")
	if not GameState.hints_seen.has("float_away"):
		# Teaching moment: slow time down for a moment so it can be caught.
		GameState.hints_seen["float_away"] = true
		TwistManager.show_hint(id, str(cfg.get("float_hint", "")), true)
		var tree := captain.get_tree()
		Engine.time_scale = float(cfg.get("slowmo_scale", 0.3))
		tree.create_timer(float(cfg.get("slowmo_seconds", 0.8)), true, false, true).timeout.connect(
			func() -> void: Engine.time_scale = 1.0)
