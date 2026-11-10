class_name TwistModule
extends RefCounted
## Base for planet twist modules (HotFood, IceFloor, LowGravity, MagmaTile).
## TwistManager creates one per active twist from the planet config and
## forwards game events to it. Movement twists will also act as captain
## movement modifiers (see Captain.movement_modifiers).

var id: String = ""
## The planet's config block for this twist (e.g. planet_moon.json "hot_food").
var cfg: Dictionary = {}


func _init(p_id: String, p_cfg: Dictionary) -> void:
	id = p_id
	cfg = p_cfg


## An item left a station pile and is now carried.
func on_item_picked_up(_item: FoodItem, _carrier: Node) -> void:
	pass


## Payment multiplier for one served item.
func serve_multiplier(_product_id: String, _item_state: Dictionary) -> float:
	return 1.0
