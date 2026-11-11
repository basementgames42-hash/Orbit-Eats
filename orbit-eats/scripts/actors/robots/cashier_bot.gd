class_name CashierBot
extends Robot
## Stands behind a counter and serves customers, so the captain doesn't
## have to. It only counts as a server once it's standing in the serve zone.
## On planets with several counters each Cashier-bot takes one (by
## instance_index, main counter first) and waits at home while it's closed.


func _ready() -> void:
	super()
	is_server = true


func _job(_delta: float) -> void:
	if not _should_think():
		return
	var counter := _my_counter()
	var spot := counter.cashier_spot() if counter else home
	var d := spot - global_position
	d.y = 0.0
	if d.length() > 0.4 and not is_moving():
		go_to(spot)
	elif not is_moving() and counter:
		# Face the customers (the counter's queue side).
		var face := counter.global_transform.basis.z
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-face.x, -face.z), 0.5)


func _my_counter() -> Counter:
	var all: Array[Counter] = []
	for c in get_tree().get_nodes_in_group("counter"):
		if (c as Counter).is_main:
			all.push_front(c)
		else:
			all.append(c)
	if instance_index >= all.size():
		return null
	var mine := all[instance_index]
	return mine if mine.is_open() else null
