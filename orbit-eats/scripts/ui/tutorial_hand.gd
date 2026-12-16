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
	var start := Vector2(size.x * 0.5, size.y * 0.62)  # clear of the tip box above the bottom bar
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


## The hand: a rounded cartoon glove pointing up, fingertip at `tip`.
## Soft shadow, dark outline, a curled thumb and folded fingers, and a
## coloured cuff at the wrist.
func _draw_hand(tip: Vector2, pressed: bool, alpha: float) -> void:
	var s := 0.92 if pressed else 1.0
	var glove := Color(1, 1, 1, alpha)
	var shade := Color(0.86, 0.88, 0.94, alpha)
	var outline := Color(0.168627, 0.176471, 0.258824, alpha)
	var cuff := Color(0.92, 0.27, 0.33, alpha)
	var shadow := Color(0, 0, 0, 0.22 * alpha)
	# Shapes, relative to the fingertip (y down), scaled.
	var finger := Rect2(Vector2(-17, -4), Vector2(34, 86))
	var palm := Rect2(Vector2(-40, 52), Vector2(92, 78))
	var knuckles := [Rect2(Vector2(14, 46), Vector2(30, 34)), Rect2(Vector2(26, 60), Vector2(30, 34))]
	var thumb := Rect2(Vector2(-58, 70), Vector2(36, 26))
	var wrist := Rect2(Vector2(-30, 124), Vector2(76, 26))
	var parts: Array = [[palm, 34, glove], [finger, 17, glove], [knuckles[0], 15, glove], [knuckles[1], 15, glove],
		[thumb, 13, glove], [wrist, 8, cuff]]
	# Drop shadow, then outline, then fill.
	for pass_i in 3:
		for part: Array in parts:
			var r: Rect2 = part[0]
			var rr := Rect2(tip + r.position * s, r.size * s)
			var radius := float(part[1]) * s
			match pass_i:
				0:
					_round_rect(Rect2(rr.position + Vector2(6, 8), rr.size).grow(4.0 * s), radius + 4.0, shadow)
				1:
					_round_rect(rr.grow(5.0 * s), radius + 5.0 * s, outline)
				2:
					_round_rect(rr, radius, part[2])
	# A soft shade on the palm side and a fingernail highlight.
	_round_rect(Rect2(tip + Vector2(-34, 98) * s, Vector2(80, 22) * s), 11.0 * s, shade)
	_round_rect(Rect2(tip + Vector2(-8, 4) * s, Vector2(16, 18) * s), 8.0 * s, Color(1, 1, 1, 0.9 * alpha))
	draw_line(tip + Vector2(-17, 56) * s, tip + Vector2(17, 56) * s, Color(outline.r, outline.g, outline.b, 0.25 * alpha), 3.0 * s, true)


func _round_rect(r: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(minf(radius, minf(r.size.x, r.size.y) * 0.5)))
	sb.anti_aliasing = true
	sb.corner_detail = 8
	draw_style_box(sb, r)
