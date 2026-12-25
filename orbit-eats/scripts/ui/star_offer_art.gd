class_name StarOfferArt
extends Control
## The moving picture at the top of the "Free Star Token" pop-up: a big star
## with slow light rays on a night sky, and how many tokens the video gives.

const RADIUS := 36
const TOP := Color("#5B2FA0")
const BOTTOM := Color("#8E4FD6")

var tokens: int = 1
var _t: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	# Sky: rounded at the top to match the card, shaded down to a lighter purple.
	var pts := PackedVector2Array([Vector2(0, size.y)])
	pts.append_array(Ink.arc(Vector2(RADIUS, RADIUS), RADIUS, RADIUS, PI, PI * 1.5))
	pts.append_array(Ink.arc(Vector2(size.x - RADIUS, RADIUS), RADIUS, RADIUS, PI * 1.5, TAU))
	pts.append(size)
	var shades := PackedColorArray()
	for p in pts:
		shades.append(TOP.lerp(BOTTOM, p.y / size.y))
	draw_polygon(pts, shades)

	# Rays fade out before they reach the rounded corners.
	var c := size * 0.5 + Vector2(0, 4)
	var reach := size.x * 0.46
	for i in 12:
		var a := TAU * i / 12.0 + _t * 0.12
		draw_polygon(PackedVector2Array([c, c + Vector2.from_angle(a - 0.12) * reach, c + Vector2.from_angle(a + 0.12) * reach]),
				PackedColorArray([Color(1, 0.86, 0.45, 0.6), Color(1, 0.86, 0.45, 0.0), Color(1, 0.86, 0.45, 0.0)]))

	# Twinkles.
	var spots := [Vector3(0.12, 0.3, 13), Vector3(0.24, 0.74, 9), Vector3(0.86, 0.24, 11), Vector3(0.9, 0.7, 13), Vector3(0.3, 0.18, 7), Vector3(0.74, 0.84, 7)]
	for i in spots.size():
		var s: Vector3 = spots[i]
		Ink.sparkle(self, Vector2(s.x * size.x, s.y * size.y), s.z * (0.8 + 0.3 * sin(_t * 2.2 + i * 1.7)), Color("#FFF4D0"))

	# The star, gently bobbing.
	var at := c + Vector2(0, sin(_t * 2.0) * 5.0)
	Ink.poly(self, Ink.star(at, 112, 5, 0.54), Color("#FFC93C"), 11.0)
	Ink.poly(self, Ink.star(at - Vector2(2, 5), 64, 5, 0.54), Color("#FFE48A"), 0.0)

	# How many you get.
	var tag := at + Vector2(98, 62)
	Ink.disc(self, tag, 45, Color("#58B947"), 8.0)
	Ink.text(self, tag, "+%d" % tokens, 46, Color.WHITE, 10.0)


## A bar showing how close the player is to the next Boost upgrade.
class Meter extends Control:
	var have: int = 0
	var need: int = 1

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bar := Rect2(34, size.y * 0.5 - 21, size.x - 38, 42)
		Ink.box(self, bar, 21, Color("#E4DDF2"), 5.0)
		var full := clampf(float(have) / maxi(need, 1), 0.0, 1.0)
		if full > 0.0:
			Ink.box(self, Rect2(bar.position, Vector2(maxf(bar.size.x * full, 60.0), bar.size.y)), 21, Color("#FFC93C"), 5.0)
		Ink.text(self, bar.get_center() + Vector2(14, 0), "%d / %d" % [have, need], 30, Color.WHITE, 9.0)
		Ink.poly(self, Ink.star(Vector2(36, size.y * 0.5), 38, 5, 0.54), Color("#FFC93C"), 6.0)
