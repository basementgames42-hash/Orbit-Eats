class_name FloatingItem
extends Node3D
## An item that floated off the captain's tray in low gravity. It drifts up
## and away; walking under it within `catch_window` seconds puts it back on
## the tray, otherwise it drifts off into the clouds.

var item: FoodItem
var captain: Captain
var catch_window: float = 2.0
var catch_radius: float = 1.4
var _age: float = 0.0
var _drift: Vector3
var _gone: bool = false


static func spawn(p_captain: Captain, p_item: FoodItem, window: float, radius: float) -> FloatingItem:
	var f := FloatingItem.new()
	f.name = "FloatingItem"
	f.captain = p_captain
	f.item = p_item
	f.catch_window = window
	f.catch_radius = radius
	p_captain.get_parent().add_child(f)
	# It pops off the tray to one side, just out of reach, and keeps drifting
	# away: the captain has to step after it.
	var a := randf() * TAU
	var dir := Vector3(cos(a), 0, sin(a))
	f.global_position = p_captain.global_position + dir * (radius + 0.4) + Vector3.UP * 1.5
	f._drift = dir * 0.45
	p_item.reparent(f, true)
	p_item.create_tween().tween_property(p_item, "position", Vector3.ZERO, 0.25) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return f


func _process(delta: float) -> void:
	if _gone:
		return
	_age += delta
	# Drift up and sideways, wobbling.
	global_position += (_drift + Vector3.UP * 0.4) * delta
	item.rotation = Vector3(sin(_age * 4.0) * 0.4, _age * 2.0, cos(_age * 3.0) * 0.3)
	if is_instance_valid(captain) and not captain.jumping and captain.carry.can_accept():
		var to := global_position - captain.global_position
		to.y = 0.0
		if to.length() < catch_radius:
			_caught()
			return
	if _age >= catch_window:
		_drift_off()


func time_left() -> float:
	return maxf(0.0, catch_window - _age)


func _caught() -> void:
	_gone = true
	item.rotation = Vector3.ZERO
	captain.carry.push(item)
	item = null
	EventBus.item_caught.emit(global_position)
	EventBus.sfx_requested.emit("pickup")
	FloatingText.spawn(get_parent(), global_position + Vector3.UP * 0.5, "Caught!", Palette.ROBOT_TEAL, 70)
	queue_free()


func _drift_off() -> void:
	_gone = true
	var t := create_tween().set_parallel()
	t.tween_property(self, "global_position", global_position + Vector3.UP * 3.0 + _drift * 4.0, 1.0)
	t.tween_property(item, "scale", Vector3.ONE * 0.05, 1.0)
	t.chain().tween_callback(func() -> void:
		item.release()
		item = null
		queue_free())
