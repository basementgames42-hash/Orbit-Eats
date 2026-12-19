class_name PrismTwist
extends TwistModule
## Prism Peak: food that sparkled in a prism beam sells for `bonus` more
## (PrismBeams does the crystal, the beams and the sparkling).


func serve_multiplier(_product_id: String, item_state: Dictionary) -> float:
	return 1.0 + float(cfg.get("bonus", 0.5)) if item_state.get("sparkle", false) else 1.0
