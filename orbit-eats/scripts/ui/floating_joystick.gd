class_name FloatingJoystick
extends Control
## Floating joystick: appears wherever the thumb touches the lower part of the
## screen and reports its direction through EventBus.joystick_input.

@export var radius: float = 140.0
@export var dead_zone: float = 0.12
## Fraction of screen height (from the bottom) that accepts touches.
@export var active_fraction: float = 0.6

## Controls (buttons, bars) whose area never starts the joystick.
var blockers: Array[Control] = []

var _touch_index: int = -1
var _origin: Vector2
var _knob: Vector2
var _value: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var pos := _to_local(t.position)
		if t.pressed and _touch_index == -1 and pos.y >= size.y * (1.0 - active_fraction) and not _is_blocked(t.position):
			_touch_index = t.index
			_origin = pos
			_knob = pos
			queue_redraw()
		elif not t.pressed and t.index == _touch_index:
			_touch_index = -1
			_set_value(Vector2.ZERO)
			queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _touch_index:
			return
		var offset := (_to_local(d.position) - _origin).limit_length(radius)
		_knob = _origin + offset
		var v := offset / radius
		_set_value(Vector2.ZERO if v.length() < dead_zone else v)
		queue_redraw()


func _is_blocked(screen_pos: Vector2) -> bool:
	for c in blockers:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(screen_pos):
			return true
	return false


## Drop the current touch (e.g. when a menu opens mid-drag).
func reset() -> void:
	_touch_index = -1
	_set_value(Vector2.ZERO)
	queue_redraw()


func _to_local(screen_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * screen_pos


func _set_value(v: Vector2) -> void:
	if v != _value:
		_value = v
		EventBus.joystick_input.emit(v)


func _draw() -> void:
	if _touch_index == -1:
		return
	draw_circle(_origin, radius, Color(1, 1, 1, 0.18))
	draw_arc(_origin, radius, 0, TAU, 48, Color(1, 1, 1, 0.5), 6.0, true)
	draw_circle(_knob, radius * 0.42, Color(1, 0.956863, 0.878431, 0.85))
