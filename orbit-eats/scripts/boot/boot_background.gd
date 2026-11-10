class_name BootBackground
extends Control
## Planet art for the boot screens: a starry sky, a big Moon with craters and
## the little diner dome sitting on it. Drawn in 2D so it shows instantly
## while the 3D planet is still loading.

var _stars: Array[Vector3] = []  # x, y (0..1), phase
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 90:
		_stars.append(Vector3(rng.randf(), rng.randf() * 0.7, rng.randf() * TAU))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var s := size
	# Sky gradient (top navy → bottom violet) in horizontal bands.
	var bands := 24
	for i in bands:
		var c := Color("#14162B").lerp(Color("#3B2F63"), float(i) / bands)
		draw_rect(Rect2(0, s.y * i / bands, s.x, s.y / bands + 1), c)
	for st in _stars:
		var a := 0.45 + 0.4 * sin(_t * 2.0 + st.z)
		draw_circle(Vector2(st.x * s.x, st.y * s.y), 2.5 + (st.z / TAU) * 2.0, Color(1, 1, 1, a))
	# Earth in the sky.
	var earth := Vector2(s.x * 0.8, s.y * 0.16)
	draw_circle(earth, s.x * 0.09, Palette.EARTH_BLUE)
	draw_circle(earth + Vector2(-s.x * 0.02, -s.x * 0.015), s.x * 0.035, Palette.BLORP_GREEN.darkened(0.2))
	# The Moon, rising from the bottom of the screen.
	var moon_c := Vector2(s.x * 0.5, s.y * 1.18)
	var moon_r := s.x * 0.95
	draw_circle(moon_c, moon_r, Palette.CRATER_GREY)
	for c in [Vector3(-0.35, -0.82, 0.08), Vector3(0.3, -0.86, 0.06), Vector3(0.05, -0.7, 0.1), Vector3(-0.15, -0.95, 0.04)]:
		draw_circle(moon_c + Vector2(c.x, c.y) * moon_r, c.z * moon_r, Palette.CRATER_GREY.darkened(0.18))
	# The diner: glass dome over a red-and-cream building.
	var base := Vector2(s.x * 0.5, moon_c.y - moon_r + s.y * 0.012)
	draw_circle(base, s.x * 0.17, Color(Palette.DOME_BLUE, 0.45))
	draw_rect(Rect2(base + Vector2(-s.x * 0.11, -s.x * 0.08), Vector2(s.x * 0.22, s.x * 0.08)), Palette.DINER_RED)
	draw_rect(Rect2(base + Vector2(-s.x * 0.11, -s.x * 0.055), Vector2(s.x * 0.22, s.x * 0.015)), Palette.CREAM)
	var glow := 0.6 + 0.4 * sin(_t * 3.0)
	draw_rect(Rect2(base + Vector2(-s.x * 0.03, -s.x * 0.11), Vector2(s.x * 0.06, s.x * 0.03)), Color(Palette.COIN_GOLD, glow))
