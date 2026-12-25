class_name TutorialHand
extends Control
## A cartoon tutorial hand. Step 1: it presses and drags across the lower
## screen to show "drag anywhere to move". With `tap_target` set it taps
## that button instead (the "buy" step: tap Upgrades).

const LOOP := 2.2
const TAP_LOOP := 1.2
const LEAN := -0.48   # radians: the hand points up and to the left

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


## The hand: a cartoon glove pointing with its index finger, fingertip at
## `tip`. It leans, the index finger is at the edge beside a stuck-out thumb,
## and the other three fingers are clearly curled up, so it can't be read as
## any other gesture.
func _draw_hand(tip: Vector2, pressed: bool, alpha: float) -> void:
	var s := 0.92 if pressed else 1.0
	var glove := Color(1, 1, 1, alpha)
	var ink := Color(0.168627, 0.176471, 0.258824, alpha)
	var cuff := Color(0.92, 0.27, 0.33, alpha)
	var shadow := Color(0, 0, 0, 0.2 * alpha)
	# Shapes in the hand's own space: the fingertip at (0, 0), y down.
	var index := Rect2(-17, -4, 34, 100)
	var palm := Rect2(-17, 66, 110, 74)
	var curled := [Rect2(15, 48, 31, 46), Rect2(41, 53, 30, 44), Rect2(66, 61, 27, 40)]
	var thumb := [Vector2(-4, 112), Vector2(-42, 82)]
	var wrist := Rect2(-4, 134, 84, 28)
	for pass_i in 3:
		var grow: float = [5.0, 5.5, 0.0][pass_i]
		var col: Color = [shadow, ink, glove][pass_i]
		var off := Vector2(7, 9) if pass_i == 0 else Vector2.ZERO
		draw_set_transform(tip + off, LEAN, Vector2.ONE * s)
		_round_rect(wrist.grow(grow), 9.0 + grow, cuff if pass_i == 2 else col)
		_capsule(thumb[0], thumb[1], 28.0 + grow * 2.0, col)
		_round_rect(palm.grow(grow), 32.0 + grow, col)
		for r: Rect2 in curled:
			_round_rect(r.grow(grow), 14.0 + grow, col)
		_round_rect(index.grow(grow), 17.0 + grow, col)
	# The creases between the fingers, and the soft shade under the knuckles.
	var crease := Color(ink.r, ink.g, ink.b, 0.9 * alpha)
	for c: Array in [[Vector2(16, 60), Vector2(16, 92)], [Vector2(43, 66), Vector2(43, 92)], [Vector2(68, 74), Vector2(68, 93)]]:
		_capsule(c[0], c[1], 4.5, crease)
	draw_arc(Vector2(-6, 100), 19.0, -0.2, 1.3, 12, crease, 4.5, true)
	_round_rect(Rect2(6, 116, 74, 13), 6.5, Color(0.85, 0.88, 0.95, alpha))
	_round_rect(Rect2(4, 140, 68, 6), 3.0, Color(1, 1, 1, 0.55 * alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _capsule(from: Vector2, to: Vector2, width: float, col: Color) -> void:
	var along := to - from
	var pts := PackedVector2Array()
	for i in 21:
		var a := along.angle() + PI * 0.5 + PI * minf(i, 10) / 10.0 if i <= 10 else along.angle() - PI * 0.5 + PI * (i - 11) / 9.0
		pts.append((from if i <= 10 else to) + Vector2.from_angle(a) * width * 0.5)
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, col, 1.0, true)


func _round_rect(r: Rect2, radius: float, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(minf(radius, minf(r.size.x, r.size.y) * 0.5)))
	sb.anti_aliasing = true
	sb.corner_detail = 8
	draw_style_box(sb, r)
