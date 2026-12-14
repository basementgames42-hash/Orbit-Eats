class_name TutorialHand
extends Control
## A cartoon tutorial hand. Step 1: it presses and drags across the lower
## screen to show "drag anywhere to move". With `tap_target` set it taps
## that button instead (the "buy" step: tap Upgrades).

const LOOP := 2.2
const TAP_LOOP := 1.2

var _t: float = 0.0
## A button to tap on; null for the drag gesture.
var tap_target: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t = fmod(_t + delta, TAP_LOOP if _tapping() else LOOP)
	queue_redraw()


func _tapping() -> bool:
	return tap_target != null and is_instance_valid(tap_target) and tap_target.is_visible_in_tree()


func _draw() -> void:
	if _tapping():
		_draw_tap()
		return
	var p := _t / LOOP
	var start := Vector2(size.x * 0.5, size.y * 0.72)
	var end := start + Vector2(size.x * 0.22, -size.y * 0.06)
	# 0-0.2 press, 0.2-0.75 drag, 0.75-1 lift and fade
	var drag := clampf((p - 0.2) / 0.55, 0.0, 1.0)
	drag = drag * drag * (3.0 - 2.0 * drag)
	var tip := start.lerp(end, drag)
	var alpha := 1.0 if p < 0.8 else 1.0 - (p - 0.8) / 0.2
	var pressed := p > 0.12 and p < 0.8
	# joystick ghost + trail
	draw_arc(start, 120, 0, TAU, 48, Color(1, 1, 1, 0.35 * alpha), 6, true)
	if pressed:
		draw_line(start, tip, Color(1, 1, 1, 0.6 * alpha), 10, true)
		draw_circle(tip, 46, Color(1, 0.956863, 0.878431, 0.8 * alpha))
	_draw_hand(tip, pressed, alpha)


## Taps the middle of `tap_target`: the finger dips, a ring ripples out.
func _draw_tap() -> void:
	var p := _t / TAP_LOOP
	var r := tap_target.get_global_rect()
	var spot := r.get_center() - get_global_rect().position + Vector2(0, -6)
	var pressed := p > 0.25 and p < 0.5
	# Down onto the button (0-0.25), held (0.25-0.5), back up (0.5-1).
	var lift := 0.0
	if p < 0.25:
		lift = 30.0 * (1.0 - p / 0.25)
	elif p >= 0.5:
		lift = 30.0 * (p - 0.5) / 0.5
	if p >= 0.25:
		var ring := clampf((p - 0.25) / 0.6, 0.0, 1.0)
		draw_arc(spot, 30.0 + ring * 70.0, 0, TAU, 48, Color(1, 1, 1, 0.8 * (1.0 - ring)), 8, true)
	_draw_hand(spot + Vector2(0, -lift), pressed, 1.0)


## The hand (a pointing finger), drawn just below the fingertip at `tip`.
func _draw_hand(tip: Vector2, pressed: bool, alpha: float) -> void:
	var s := 1.0 if pressed else 1.1
	var glove := Color(1, 1, 1, alpha)
	var outline := Color(0.168627, 0.176471, 0.258824, alpha)
	var finger := Rect2(tip + Vector2(-20, 0) * s, Vector2(40, 90) * s)
	var palm := Rect2(tip + Vector2(-48, 70) * s, Vector2(110, 100) * s)
	for r: Rect2 in [palm.grow(5), finger.grow(5)]:
		draw_rect(r, outline)
	draw_rect(palm, glove)
	draw_rect(finger, glove)
	draw_circle(tip + Vector2(0, 2) * s, 20 * s + 5, outline)
	draw_circle(tip + Vector2(0, 2) * s, 20 * s, glove)
	draw_rect(Rect2(palm.position + Vector2(-26, 22) * s, Vector2(34, 46) * s), glove)
