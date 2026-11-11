class_name HotFoodTwist
extends TwistModule
## Hot food: hot products steam for `warmth_time` seconds after they're
## picked up. Served while warm they pay +warm_bonus (the Toasty Bonus);
## served cold they pay cold_multiplier (1.0 on the Moon: no penalty).
## Items on a counter with a Heat Lamp stop cooling.


func warmth_time() -> float:
	return float(cfg.get("warmth_time", 30.0)) * float(WeeklyEvents.modifier("warmth_multiplier", 1.0))


func is_hot(product_id: String) -> bool:
	return bool(BalanceDB.get_product(product_id).get("hot", false))


func on_item_picked_up(item: FoodItem, carrier: Node) -> void:
	if not item.hot:
		return
	item.start_warmth()
	if carrier.get("is_robot"):
		return
	# Teaching moment: the very first hot pickup pulses the steam, shows the
	# hint and earns the first Field Manual card.
	if not GameState.field_manual.has(id):
		item.pulse_steam()
		TwistManager.show_hint(id, str(cfg.get("hint", TwistManager.def(id).get("hint", ""))), true)
		TwistManager.mark_seen(id)
	else:
		TwistManager.show_hint(id, str(cfg.get("hint", TwistManager.def(id).get("hint", ""))))


func serve_multiplier(product_id: String, item_state: Dictionary) -> float:
	if not is_hot(product_id):
		return 1.0
	if item_state.get("warm", false):
		return 1.0 + float(cfg.get("warm_bonus", 0.25))
	return float(cfg.get("cold_multiplier", 1.0))
