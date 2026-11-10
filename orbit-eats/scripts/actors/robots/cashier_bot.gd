class_name CashierBot
extends Robot
## Stands behind the counter and serves customers, so the captain doesn't
## have to. It only counts as a server once it's standing in the serve zone.


func _ready() -> void:
	super()
	is_server = true


func _job(_delta: float) -> void:
	if not _should_think():
		return
	var counter: Counter = _first_in_group("counter")
	if counter == null:
		return
	var spot := counter.cashier_spot()
	var d := spot - global_position
	d.y = 0.0
	if d.length() > 0.4 and not is_moving():
		go_to(spot)
	elif not is_moving():
		model.rotation.y = lerp_angle(model.rotation.y, PI, 0.5)  # face the customers
