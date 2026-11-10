class_name TutorialHand
extends Control
## Tutorial step 1: a cartoon hand that presses and drags across the lower
## screen to show "drag anywhere to move".

const LOOP := 2.2

var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t = fmod(_t + delta, LOOP)
	queue_redraw()


func _draw() -> void:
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
	# the hand (pointing finger), drawn just below the fingertip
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
