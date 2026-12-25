class_name TwistAnim
extends Control
## The looping cartoon on a twist card: a little scene that shows what the
## twist does and what to do about it. Drawn in 2D with Ink, so it works in
## menus while the game is paused, and only redrawn while it's on screen.

const LOOP := 4.5
const FPS := 30.0
const W := 240.0
const H := 200.0
const FLOOR := 172.0

@export var twist_id: String = "hot_food"
## The colour behind the picture's rounded corners.
@export var mat_color: Color = Color.WHITE

var _t: float = 0.0
var _since: float = 0.0
var _p: float = 0.0   # where we are in the loop, 0..1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(264, 220)
	_t = LOOP * 0.3


func _process(delta: float) -> void:
	_t = fmod(_t + delta, LOOP)
	_since += delta
	if _since >= 1.0 / FPS:
		_since = 0.0
		if is_visible_in_tree() and get_global_rect().intersects(get_viewport_rect()):
			queue_redraw()


func _draw() -> void:
	_p = _t / LOOP
	var s := minf(size.x / W, size.y / H)
	draw_set_transform((size - Vector2(W, H) * s) * 0.5, 0.0, Vector2(s, s))
	match twist_id:
		"hot_food": _hot_food()
		"ice_floor": _ice()
		"low_gravity": _gravity()
		"heat_tiles": _heat()
		"tides": _tides()
		"sandstorm": _sandstorm()
		"power_outage": _outage()
		"foraging": _foraging()
		"conveyors": _conveyors()
		"jelly_pads": _jelly()
		"frogs": _frogs()
		"prism": _prism()
		"meteors": _meteors()
		"wormholes": _wormholes()
	Ink.frame(self, Rect2(0, 0, W, H), 26.0, mat_color, 5.0)


# --- Timing ---------------------------------------------------------------------

## 0..1 between two moments of the loop, eased.
func _k(from: float, to: float) -> float:
	return smoothstep(from, to, _p)


## 0..1 between two moments, at a steady pace.
func _lin(from: float, to: float) -> float:
	return clampf((_p - from) / (to - from), 0.0, 1.0)


## 0 -> 1 -> 0, a hop between two moments.
func _hop(from: float, to: float) -> float:
	return sin(_lin(from, to) * PI)


## Something that pops up at `from` and is gone by `to`: its size.
func _pop(from: float, to: float) -> float:
	if _p < from or _p > to:
		return 0.0
	var q := (_p - from) / 0.07
	return minf(1.0, q) + 0.25 * maxf(0.0, sin(minf(q, 2.0) * PI * 0.5)) * float(q < 2.0)


func _shout(at: Vector2, s: String, font_size: int, color: Color, from: float, to: float) -> void:
	var k := _pop(from, to)
	if k > 0.05:
		Ink.text(self, at - Vector2(0, 8.0 * _lin(from, to)), s, maxi(4, roundi(font_size * k)), color, 10.0 * k)


## The little bounce of someone walking.
func _step(on: bool = true) -> float:
	return absf(sin(_t * 9.0)) * 5.0 if on else 0.0


func _steam(at: Vector2, w: float) -> void:
	for i in 3:
		var q := fposmod(_t * 0.9 + i * 0.37, 1.0)
		var pts := PackedVector2Array()
		for k in 7:
			pts.append(at + Vector2((i - 1) * w * 0.5 + sin(k * 1.1 + q * 7.0) * 3.0, -q * 16.0 - k * 3.4))
		draw_polyline(pts, Color(1, 1, 1, 0.95 * sin(q * PI)), 4.6, true)


func _floor(color: Color, y: float = 142.0) -> void:
	draw_rect(Rect2(0, y, W, H - y), color)
	draw_line(Vector2(0, y), Vector2(W, y), Ink.LINE, 4.0, true)


func _sky(top: Color, bottom: Color, to_y: float = H) -> void:
	Ink.blend(self, Rect2(0, 0, W, to_y), top, bottom)


## Stars spread evenly over the sky, twinkling a little.
func _stars(n: int, to_y: float) -> void:
	for i in n:
		var at := Vector2(fposmod(0.3 + i * 0.7548777, 1.0) * W, fposmod(0.6 + i * 0.5698403, 1.0) * to_y)
		draw_circle(at, 1.3 + (i % 3) * 0.6, Color(1, 1, 1, 0.65 + 0.3 * sin(_t * 2.8 + i * 1.7)), true, -1.0, true)


func _shadow(at: Vector2, r: float) -> void:
	Ink.poly(self, Ink.oval(at, r, r * 0.22, 0.0, 18), Color(0.1, 0.1, 0.2, 0.2), 0.0)


# --- Planets 1-4 ------------------------------------------------------------------

## The chef rushes a steaming burger to a customer, who tips extra.
func _hot_food() -> void:
	_sky(Color("#4FB9AE"), Color("#A5E2D8"), 142)
	_floor(Color("#F2C583"))
	for i in 5:
		draw_rect(Rect2(i * 60 - 20, 158, 30, 18), Color("#E9AE62"))
	var served := _p > 0.5
	var walking := _p < 0.42
	var x := lerpf(28.0, 104.0, _k(0.0, 0.42)) - 22.0 * _k(0.8, 1.0)
	var glad := _hop(0.52, 0.62) + _hop(0.62, 0.7) * 0.6
	_shadow(Vector2(190, FLOOR + 8), 28)
	Ink.alien(self, Vector2(190, FLOOR + 8 - glad * 14.0), 104, Color("#8CD655"), 1.0, 1.0, -0.8)
	_shadow(Vector2(x, FLOOR + 10), 24)
	Ink.chef(self, Vector2(x, FLOOR + 10 - _step(walking)), 104, 0.8, 1.0, 0.0, "burger" if _p < 0.44 else "empty")
	if _p < 0.44:
		_steam(Vector2(x + 27, 130 - _step(walking)), 14)
	elif not served:
		var q := _lin(0.44, 0.5)
		Ink.food(self, "burger", Vector2(lerpf(x + 27, 176, q), 142 - sin(q * PI) * 26), 28)
	else:
		Ink.food(self, "burger", Vector2(184, 160 - glad * 14.0), 30)
	_shout(Vector2(168, 50), "+25%", 38, Color("#FFD93C"), 0.54, 0.94)
	for i in 3:  # and the tip flies over to the chef
		var q := _lin(0.58 + i * 0.06, 0.74 + i * 0.06)
		if q > 0.0 and q < 1.0:
			Ink.coin(self, Vector2(lerpf(166, x + 14, q), lerpf(108, 118, q) - sin(q * PI) * 30), 10)


## The chef can't stop on the ice until the snow mat.
func _ice() -> void:
	_sky(Color("#7EC8F2"), Color("#DDF3FF"), 132)
	for m: Array in [[Vector2(40, 132), 74.0], [Vector2(196, 132), 92.0], [Vector2(122, 132), 56.0]]:
		var c: Vector2 = m[0]
		var h: float = m[1]
		Ink.poly(self, PackedVector2Array([c + Vector2(-h * 0.8, 0), c + Vector2(0, -h), c + Vector2(h * 0.8, 0)]), Color("#A9D8F2"), 3.0, Color("#6FA9CC"))
		Ink.poly(self, PackedVector2Array([c + Vector2(-h * 0.26, -h * 0.68), c + Vector2(0, -h), c + Vector2(h * 0.26, -h * 0.68), c + Vector2(h * 0.1, -h * 0.58), c + Vector2(-h * 0.06, -h * 0.7)]), Color.WHITE, 0.0)
	_floor(Color("#A6E1FA"), 132)
	for s: Vector3 in [Vector3(20, 150, 34), Vector3(92, 186, 48), Vector3(120, 146, 26), Vector3(30, 178, 20)]:
		draw_line(Vector2(s.x, s.y), Vector2(s.x + s.z, s.y - 7), Color(1, 1, 1, 0.85), 4.0, true)
	Ink.poly(self, PackedVector2Array([Vector2(160, 160), Vector2(228, 160), Vector2(236, 188), Vector2(150, 188)]), Color("#FFF4E0"), 4.0)
	Ink.poly(self, PackedVector2Array([Vector2(168, 166), Vector2(221, 166), Vector2(226, 182), Vector2(161, 182)]), Color("#E63946"), 0.0)
	Ink.poly(self, PackedVector2Array([Vector2(172, 170), Vector2(218, 170), Vector2(221, 178), Vector2(167, 178)]), Color("#FFF4E0"), 0.0)
	var sliding := _p < 0.52
	var x := lerpf(-24.0, 192.0, pow(_lin(0.0, 0.52), 0.8))
	var wobble := sin(_t * 16.0) * 0.07 if sliding else 0.0
	var stop := _hop(0.52, 0.62)
	if sliding:
		for i in 4:
			draw_line(Vector2(x - 34 - i * 7, 98 + i * 17), Vector2(x - 58 - i * 9, 98 + i * 17), Color.WHITE, 4.0, true)
		for i in 3:
			draw_circle(Vector2(x - 16 - i * 9, 176 - (i % 2) * 6), 4.5 - i, Color.WHITE, true, -1.0, true)
	_shadow(Vector2(x, 178), 24)
	Ink.chef(self, Vector2(x, 178), 104, 0.8, 1.0 + stop * 0.16, (-0.24 + wobble if sliding else stop * 0.16))
	_shout(Vector2(92, 60), "Phew!", 34, Color.WHITE, 0.58, 0.92)


## Off the jump pad and across the gap in one long floaty leap.
func _gravity() -> void:
	_sky(Color("#8F7BE0"), Color("#FBD3E4"))
	Ink.cloud(self, Vector2(60 + sin(_t * 1.4) * 5, 44), 62, Color(1, 1, 1, 0.8), 0.0)
	Ink.cloud(self, Vector2(188 - sin(_t * 1.4) * 5, 30), 48, Color(1, 1, 1, 0.65), 0.0)
	Ink.cloud(self, Vector2(120, 190 + sin(_t * 1.4) * 3), 130, Color(1, 1, 1, 0.9), 0.0)
	for r: Rect2 in [Rect2(-20, 150, 98, 18), Rect2(164, 150, 100, 18)]:
		Ink.box(self, Rect2(r.position + Vector2(8, 12), r.size + Vector2(-16, 6)), 8, Color("#8C7BC9"), 4.0)
		Ink.box(self, r, 8, Color("#F4EEFF"), 4.0)
	var push := _hop(0.12, 0.24)
	Ink.poly(self, Ink.oval(Vector2(48, 148 + push * 3), 26, 7), Color("#2EC4B6"), 4.0)
	Ink.poly(self, Ink.oval(Vector2(48, 146 + push * 3), 15, 3.6), Color("#A8FFF2"), 0.0)
	for i in 2:
		var q := fposmod(_t * 1.2 + i * 0.5, 1.0)
		draw_arc(Vector2(48, 142 - q * 26), 18.0, PI * 0.12, PI * 0.88, 10, Color(0.66, 1, 0.95, (1.0 - q) * 0.9), 4.0, true)
	var f := _lin(0.2, 0.74)
	for i in 9:
		var q := (i + 0.5) / 9.0
		if q < f:
			draw_circle(Vector2(lerpf(48, 196, q), 122 - sin(q * PI) * 50), 3.4, Color(1, 1, 1, 0.85), true, -1.0, true)
	var at := Vector2(lerpf(48, 196, f), 148 - sin(f * PI) * 50)
	var land := _hop(0.74, 0.84)
	Ink.chef(self, at, 86, 0.8, 1.0 + push * 0.18 + land * 0.18, sin(f * TAU) * 0.22)


## Wait while the tile glows, run across when it's cool.
func _heat() -> void:
	_sky(Color("#5B2333"), Color("#C2532F"), 124)
	for m: Vector3 in [Vector3(50, 124, 80), Vector3(190, 124, 104)]:
		Ink.poly(self, PackedVector2Array([Vector2(m.x - m.z * 0.7, m.y), Vector2(m.x - 14, m.y - m.z * 0.72), Vector2(m.x + 14, m.y - m.z * 0.72), Vector2(m.x + m.z * 0.7, m.y)]), Color("#4A2433"), 0.0)
	_floor(Color("#3A2A38"), 124)
	var heat := 1.0 - _k(0.38, 0.5) + _k(0.92, 1.0)
	for i in 3:
		var x0 := 6.0 + i * 78.0
		var tile := PackedVector2Array([Vector2(x0 + 8, 142), Vector2(x0 + 66, 142), Vector2(x0 + 72, 190), Vector2(x0, 190)])
		var c := Color("#8A8298")
		if i == 1:
			c = c.lerp(Color("#FF6A2B"), heat)
			if heat > 0.1:
				for g in 3:
					Ink.poly(self, Ink.oval(Vector2(x0 + 36, 166), 44 + g * 10, 28 + g * 8), Color(1, 0.55, 0.2, 0.12 * heat), 0.0)
		Ink.poly(self, tile, c, 4.0)
		draw_line(Vector2(x0 + 14, 148), Vector2(x0 + 44, 148), Color(1, 1, 1, 0.3), 3.5, true)
		if i == 1 and heat > 0.1:
			for f in 3:
				Ink.flame(self, Vector2(x0 + 16 + f * 20, 180 - (f % 2) * 12), (30.0 + 6.0 * sin(_t * 11.0 + f)) * heat, sin(_t * 9.0 + f), 2.6)
	var waiting := _p < 0.5
	var x := lerpf(38.0, 202.0, _k(0.52, 0.82))
	var running := _p > 0.52 and _p < 0.8
	_shadow(Vector2(x, 180), 22)
	Ink.chef(self, Vector2(x, 180 - _step(running) * 1.4), 98, 0.9, 1.0, 0.12 if running else (-0.05 if waiting else 0.0))
	if waiting and _p > 0.06:
		Ink.disc(self, Vector2(40, 48), 21, Color("#E63946"), 4.0)
		Ink.box(self, Rect2(32, 40, 5.5, 16), 2, Color.WHITE, 0.0)
		Ink.box(self, Rect2(42.5, 40, 5.5, 16), 2, Color.WHITE, 0.0)
	_shout(Vector2(76, 46), "Go!", 40, Color("#8CF06A"), 0.52, 0.8)


# --- Planets 5-14 -----------------------------------------------------------------

## The sea washes over the sand; the boardwalk stays dry.
func _tides() -> void:
	_sky(Color("#7FD4F5"), Color("#D8F4FF"), 52)
	Ink.disc(self, Vector2(202, 28), 13, Color("#FFE48A"), 0.0)
	draw_rect(Rect2(0, 52, W, 34), Color("#2F9CC4"))
	draw_rect(Rect2(0, 82, W, H - 82), Color("#F7DFA3"))
	for d: Vector2 in [Vector2(28, 184), Vector2(120, 178), Vector2(206, 186), Vector2(168, 104), Vector2(40, 104)]:
		Ink.poly(self, Ink.oval(d, 8, 2.4, 0.0, 12), Color("#E8C57C"), 0.0)
	# A clam with a pearl that low tide uncovers.
	var clam := Vector2(196, 184)
	Ink.poly(self, Ink.arc(clam, 18, 20, PI, TAU, 20), Color("#FF9EB5"), 3.0)
	for i in 3:
		draw_line(clam + Vector2(-8 + i * 8, -4), clam + Vector2(-11 + i * 11, -14), Color("#E0708F"), 2.4, true)
	Ink.poly(self, Ink.arc(clam, 18, 9, 0.0, PI, 20), Color("#FFC2D1"), 3.0)
	Ink.disc(self, clam + Vector2(0, -3), 7.0, Color("#FFFDF7"), 2.4)
	var wet := 0.5 - 0.5 * cos(_p * TAU)
	var front := lerpf(92.0, 216.0, wet)
	var sea := PackedVector2Array([Vector2(0, 60), Vector2(W, 60)])
	var foam := PackedVector2Array()
	for i in 13:
		var x := W - i * W / 12.0
		foam.append(Vector2(x, front + sin(x * 0.07 + _t * 2.8) * 5.0))
	sea.append_array(foam)
	draw_colored_polygon(sea, Color(0.24, 0.68, 0.87, 0.86))
	draw_polyline(foam, Color.WHITE, 8.0, true)
	for i in 4:
		var y := 74.0 + i * 32.0
		if y < front - 12.0:
			draw_line(Vector2(24 + (i % 2) * 96, y), Vector2(58 + (i % 2) * 96, y), Color(1, 1, 1, 0.55), 3.6, true)
	for x: float in [18.0, 92.0, 166.0, 228.0]:
		Ink.box(self, Rect2(x - 5, 144, 10, 24), 3, Color("#8A5A2B"), 3.0)
	for i in 8:
		Ink.box(self, Rect2(-6 + i * 32, 124, 32, 25), 3, Color("#D9A066") if i % 2 == 0 else Color("#CB9055"), 3.0)
	var x := lerpf(-20.0, 262.0, _p)
	Ink.chef(self, Vector2(x, 140 - _step()), 92, 0.8, 1.0, 0.0, "burger")
	if wet < 0.3:
		Ink.sparkle(self, clam + Vector2(17, -18), 8.0 * (1.0 - wet / 0.3), Color.WHITE, 1.6)


## The storm shoves the chef and buries a stall; stand there to dig it out.
func _sandstorm() -> void:
	_sky(Color("#F0A85B"), Color("#FBE0A6"), 150)
	Ink.poly(self, Ink.oval(Vector2(60, 162), 110, 42), Color("#EDBE6A"), 0.0)
	Ink.poly(self, Ink.oval(Vector2(206, 158), 96, 34), Color("#E6B25A"), 0.0)
	_floor(Color("#F3CE82"), 146)
	var storm := 1.0 - _k(0.44, 0.54) + _k(0.96, 1.0)
	var dug := _lin(0.62, 0.86)
	var bury := _k(0.05, 0.4) * (1.0 - dug)
	Ink.stall(self, Vector2(184, 176), 74, Color("#2EC4B6"), true)
	if bury > 0.03:
		Ink.poly(self, Ink.smooth(PackedVector2Array([Vector2(118, 182), Vector2(148, 180 - bury * 46), Vector2(182, 176 - bury * 66), Vector2(222, 180 - bury * 48), Vector2(250, 182), Vector2(186, 190)]), 6), Color("#F0C068"), 4.0)
	var x := lerpf(28.0, 92.0, _k(0.0, 0.44)) + 34.0 * _k(0.54, 0.62)
	var digging := _p > 0.62 and _p < 0.86
	_shadow(Vector2(x, 182), 22)
	Ink.chef(self, Vector2(x, 182 - (_step() if _p > 0.54 else 0.0)), 98, 0.9, 1.0, 0.22 * storm + (sin(_t * 18.0) * 0.08 if digging else 0.0))
	if digging:
		for i in 5:
			var q := fposmod(_t * 2.2 + i * 0.2, 1.0)
			draw_circle(Vector2(152 - q * 40, 160 - sin(q * PI) * 40 + i * 2), 4.6, Color("#D99F3E"), true, -1.0, true)
	if storm > 0.02:
		for i in 7:
			var sx := fposmod(_t * (330.0 + i * 24.0) + i * 71.0, 330.0) - 60.0
			var sy := 22.0 + i * 23.0
			draw_polyline(PackedVector2Array([Vector2(sx, sy), Vector2(sx + 20, sy - 4), Vector2(sx + 42, sy + 2), Vector2(sx + 60, sy - 2)]), Color(1, 0.97, 0.86, 0.95 * storm), 5.0, true)
	for i in 3:
		Ink.sparkle(self, Vector2(150 + i * 34, 70 + (i % 2) * 18), 10.0 * _hop(0.86, 0.98), Color.WHITE, 2.0)


## Everything stops until the chef holds the breaker.
func _outage() -> void:
	var on := _p < 0.18 or _p > 0.74
	var flash := _hop(0.72, 0.82)
	var dark := 0.0 if on else 1.0
	_sky(Color("#4A56B8").lerp(Color("#15162E"), dark), Color("#8C7BE8").lerp(Color("#262848"), dark), 146)
	for i in 3:
		var bx := 22.0 + i * 78.0
		Ink.box(self, Rect2(bx, 18, 42, 9), 4, Color("#8CF5FF") if on else Color("#3A3F66"), 3.0)
		if on:
			Ink.poly(self, PackedVector2Array([Vector2(bx + 2, 29), Vector2(bx + 40, 29), Vector2(bx + 64, 146), Vector2(bx - 22, 146)]), Color(0.6, 0.95, 1.0, 0.12), 0.0)
	_floor(Color("#6E74B8").lerp(Color("#34375E"), dark), 146)
	Ink.stall(self, Vector2(62, 178), 82, Color("#FF5DA2"), on)
	if on:
		_steam(Vector2(62, 100), 12)
	Ink.box(self, Rect2(163, 62, 50, 64), 8, Color("#FFC93C") if on else Color("#C79A35"), 4.0)
	Ink.box(self, Rect2(171, 70, 34, 48), 5, Color("#2B2D42"), 0.0)
	Ink.stroke(self, PackedVector2Array([Vector2(188, 94), Vector2(188, 80 if on else 110)]), 6, Color("#C9D3E6"), 2.0)
	Ink.disc(self, Vector2(188, 80 if on else 110), 7.5, Color("#8CF06A") if on else Color("#E63946"), 3.0)
	var x := lerpf(112.0, 140.0, _k(0.24, 0.42))
	_shadow(Vector2(x, 184), 22)
	Ink.chef(self, Vector2(x, 184 - _step(_p > 0.24 and _p < 0.42)), 96, 0.9)
	var hold := _lin(0.44, 0.72)
	if hold > 0.0 and _p < 0.74:
		draw_arc(Vector2(188, 94), 43, 0, TAU, 36, Color(0, 0, 0, 0.35), 9.0, true)
		draw_arc(Vector2(188, 94), 43, -PI * 0.5, -PI * 0.5 + TAU * hold, 36, Color("#8CF06A"), 9.0, true)
	if not on and _p < 0.44:
		Ink.bolt(self, Vector2(62, 46), 44, Color("#FFD93C"), 3.6)
		Ink.stroke(self, PackedVector2Array([Vector2(42, 28), Vector2(82, 66)]), 5, Color("#E63946"), 3.0)
	if flash > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 1, 0.9, 0.4 * flash))


## A golden truffle makes a stall cook much faster.
func _foraging() -> void:
	_sky(Color("#8FD08A"), Color("#E3F6C4"), 146)
	for t: Vector3 in [Vector3(18, 150, 92), Vector3(112, 148, 66), Vector3(226, 150, 104)]:
		Ink.mushroom(self, Vector2(t.x, t.y), t.z, Color("#D9607A") if t.x > 100.0 and t.x < 200.0 else Color("#8E6BD0"))
	_floor(Color("#84C267"), 146)
	for g: float in [30.0, 92.0, 150.0]:
		for k in 3:
			draw_line(Vector2(g + k * 5, 194), Vector2(g + k * 6 - 1, 184), Color("#5A9A45"), 3.4, true)
	var fed := _p > 0.58
	var fast := fed and _p < 0.97
	Ink.stall(self, Vector2(182, 178) + (Vector2(sin(_t * 40.0) * 1.6, 0) if fast else Vector2.ZERO), 82, Color("#E9843A"), true)
	if fed:
		for i in 4:
			var a := _t * 3.0 + TAU * i / 4.0
			Ink.sparkle(self, Vector2(182 + cos(a) * 50, 124 + sin(a) * 36), 8, Color("#FFE04A"), 2.0)
		_steam(Vector2(182, 92), 18)
	var x := lerpf(22.0, 56.0, _k(0.0, 0.14)) + lerpf(0.0, 64.0, _k(0.2, 0.52))
	var has := _p > 0.16
	if not has:
		Ink.food(self, "truffle", Vector2(74, 188), 32)
	_shadow(Vector2(x, 184), 22)
	Ink.chef(self, Vector2(x, 184 - _step(_p < 0.52)), 96, 0.9)
	if has and not fed:
		var q := _lin(0.52, 0.58)
		Ink.food(self, "truffle", Vector2(lerpf(x + 2, 182, q), 88 - sin(q * PI) * 18 + q * 30), 32)
	_shout(Vector2(178, 44), "×2.5", 40, Color("#FFD93C"), 0.62, 0.96)


## The belt carries you along, then jams and runs backwards.
func _conveyors() -> void:
	_sky(Color("#C98F5A"), Color("#F2DBB6"))
	var jam := _p > 0.62
	var u := _lin(0.0, 0.6) - 0.6 * _lin(0.68, 1.0)
	Ink.gear(self, Vector2(52, 66), 44, Color("#B8763E"), 4.0, 10, u * 5.0, Color("#E5C08E"))
	Ink.gear(self, Vector2(118, 40), 27, Color("#8D99AE"), 4.0, 8, -u * 8.0 + 0.2, Color("#E5C08E"))
	draw_rect(Rect2(0, 176, W, 24), Color("#7A5A44"))
	Ink.box(self, Rect2(-14, 142, 268, 40), 18, Color("#3A3F55"), 4.0)
	Ink.box(self, Rect2(-14, 142, 268, 24), 11, Color("#565D7A"), 3.0)
	for i in 6:
		Ink.disc(self, Vector2(12 + i * 44, 173), 7, Color("#C9D3E6"), 3.0)
	for i in 7:
		var cx := fposmod(i * 42.0 + u * 150.0, 294.0) - 28.0
		var dir := -1.0 if jam else 1.0
		draw_polyline(PackedVector2Array([Vector2(cx - 7 * dir, 147), Vector2(cx + 5 * dir, 154), Vector2(cx - 7 * dir, 161)]), Color("#FF6B5E") if jam else Color("#FFC93C"), 5.0, true)
	Ink.chef(self, Vector2(52.0 + u * 150.0, 155), 98, -0.8 if jam and _p > 0.68 else 0.8, 1.0, 0.16 * _hop(0.6, 0.72))
	var lamp := Color("#E63946") if jam and fposmod(_t * 3.0, 1.0) < 0.6 else (Color("#7A2B33") if jam else Color("#7BC950"))
	if jam and lamp.r > 0.8:
		draw_circle(Vector2(208, 34), 26, Color(0.95, 0.25, 0.3, 0.35), true, -1.0, true)
	Ink.box(self, Rect2(196, 44, 24, 10), 3, Color("#5C677D"), 3.0)
	Ink.poly(self, Ink.arc(Vector2(208, 44), 13, 17, PI, TAU, 12), lamp, 3.4)
	_shout(Vector2(150, 88) if u < 0.5 else Vector2(82, 100), "JAM!", 38, Color("#FF6B5E"), 0.62, 0.94)


## One boing on the jelly pad and over the chocolate river.
func _jelly() -> void:
	_sky(Color("#FF9CC2"), Color("#FFE9D2"))
	Ink.poly(self, Ink.oval(Vector2(66, 158), 84, 52), Color("#FFC4DB"), 0.0)
	Ink.poly(self, Ink.oval(Vector2(206, 160), 78, 64), Color("#FFD3E4"), 0.0)
	for l: Vector2 in [Vector2(16, 112), Vector2(222, 104)]:
		draw_line(l, l + Vector2(0, 54), Color("#FFF7F0"), 7.0, true)
		Ink.disc(self, l, 18, Color("#7FD8E8"), 3.6)
		draw_arc(l, 10, 0.4, 4.6, 14, Color.WHITE, 4.4, true)
	draw_rect(Rect2(0, 164, W, 36), Color("#6B3A22"))
	for i in 5:
		var rx := fposmod(_t * 46.0 + i * 58.0, 280.0) - 30.0
		Ink.poly(self, Ink.oval(Vector2(rx, 176 + (i % 2) * 11), 15, 3.2, 0.0, 14), Color("#9A5B38"), 0.0)
	for r: Rect2 in [Rect2(-20, 156, 100, 60), Rect2(166, 156, 100, 60)]:
		Ink.box(self, r, 12, Color("#FFF1DC"), 4.0)
		var icing := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0)])
		for i in 6:
			var ex := r.end.x - (i + 0.5) * r.size.x / 6.0
			icing.append(Vector2(ex, r.position.y + (17.0 if i % 2 == 0 else 10.0)))
		Ink.poly(self, icing, Color("#FF7FB0"), 0.0)
	var squeeze := _hop(0.1, 0.24)
	var wobble := sin(_t * 26.0) * 0.12 * (1.0 - _lin(0.24, 0.5)) if _p > 0.24 else 0.0
	var ph := 26.0 * (1.0 - squeeze * 0.55 + wobble)
	Ink.poly(self, Ink.arc(Vector2(48, 157), 27 * (1.0 + squeeze * 0.12), ph, PI, TAU, 16), Color("#FF4F93"), 4.0)
	draw_arc(Vector2(48, 157), ph * 0.66, PI * 1.12, PI * 1.45, 8, Color(1, 1, 1, 0.75), 4.0, true)
	var f := _lin(0.24, 0.66)
	var land := _hop(0.66, 0.76)
	var at := Vector2(lerpf(48, 200, f), lerpf(157 - ph, 157, f) - sin(f * PI) * 52)
	Ink.chef(self, at, 84, 0.8, 1.0 + squeeze * 0.2 - sin(f * PI) * 0.1 + land * 0.2, sin(f * PI) * 0.24)
	_shout(Vector2(124, 128), "Boing!", 36, Color.WHITE, 0.26, 0.62)


## A frog makes off with a burger; bump it to get the food back.
func _frogs() -> void:
	_sky(Color("#6FB98A"), Color("#D3EDB4"), 142)
	for r: float in [14.0, 30.0, 106.0, 120.0]:
		Ink.stroke(self, PackedVector2Array([Vector2(r, 150), Vector2(r + 3, 92)]), 4, Color("#4E8F5A"), 0.0)
		Ink.stroke(self, PackedVector2Array([Vector2(r + 3, 92), Vector2(r + 3, 76)]), 9, Color("#8A5A2B"), 0.0)
	_floor(Color("#8CC26E"), 142)
	Ink.poly(self, Ink.oval(Vector2(44, 178), 62, 20), Color("#3E9C92"), 4.0)
	Ink.poly(self, Ink.oval(Vector2(30, 180), 24, 7), Color("#6FC266"), 3.0)
	Ink.stall(self, Vector2(196, 176), 74, Color("#B067C9"), true, "burger" if _p < 0.36 or _p > 0.97 else "")
	var fx := lerpf(34.0, 146.0, _lin(0.02, 0.3)) - 56.0 * _lin(0.42, 0.6)
	var hops := absf(sin(_lin(0.02, 0.3) * PI * 2.0)) * 40.0 + absf(sin(_lin(0.42, 0.6) * PI)) * 26.0
	var bumped := _p > 0.66
	if bumped:
		fx = lerpf(90.0, 30.0, _lin(0.66, 0.8))
		hops = _hop(0.66, 0.8) * 46.0
	var frog := Vector2(fx, 182 - hops)
	if _p > 0.3 and _p < 0.36:  # the tongue
		Ink.stroke(self, PackedVector2Array([frog + Vector2(14, -22), Vector2(196, 126)]), 5, Color("#FF7F9C"), 2.0)
	var chef_x := lerpf(262.0, 122.0, _k(0.46, 0.66))
	if _p > 0.44:
		_shadow(Vector2(chef_x, 186), 22)
		Ink.chef(self, Vector2(chef_x, 186 - _step(_p < 0.66)), 94, -0.9, 1.0, -0.14 * _hop(0.62, 0.74), "burger" if _p > 0.76 else "")
	Ink.frog(self, frog, 44, 1.0 if _p < 0.4 or bumped else -1.0, 1.0 + 0.12 * _hop(0.3, 0.38))
	if _p > 0.36 and not bumped:
		Ink.food(self, "burger", frog + Vector2(0, -36), 26)
	elif bumped and _p < 0.76:
		var q := _lin(0.66, 0.76)
		Ink.food(self, "burger", Vector2(lerpf(90, 98, q), 140 - sin(q * PI) * 50), 26)
	_shout(Vector2(112, 40), "Got it!", 36, Color.WHITE, 0.72, 0.97)


## Carry food through the rainbow and it sells for more.
func _prism() -> void:
	_sky(Color("#4B3B94"), Color("#A48BE6"), 148)
	for c: Vector3 in [Vector3(16, 150, 54), Vector3(222, 150, 66), Vector3(200, 150, 40)]:
		Ink.crystal(self, Vector2(c.x, c.y), c.z, Color("#8E78DB"), 0.0)
	_floor(Color("#7C66C4"), 148)
	var from := Vector2(70, 62)
	var a := lerpf(-0.35, 1.45, _lin(0.04, 0.96))
	const BANDS := ["#FF5D5D", "#FFA13C", "#FFE04A", "#6BE07A", "#4CC3FF", "#A06BFF"]
	for i in BANDS.size():
		var a0 := a + (i - 3) * 0.05
		draw_colored_polygon(PackedVector2Array([from, from + Vector2(cos(a0), sin(a0)) * 270, from + Vector2(cos(a0 + 0.05), sin(a0 + 0.05)) * 270]), Color(Color(BANDS[i]), 0.85))
	Ink.box(self, Rect2(48, 140, 44, 18), 5, Color("#5C4AA0"), 4.0)
	Ink.crystal(self, Vector2(70, 142), 118, Color("#BFE9FF"), 4.0)
	var chef := Vector2(168, 186)
	_shadow(chef, 24)
	Ink.chef(self, chef, 100, 0.8, 1.0, 0.0, "burger")
	var lit := _p > 0.52
	if lit and _p < 0.97:
		for i in 5:
			var b := _t * 2.6 + TAU * i / 5.0
			Ink.sparkle(self, chef + Vector2(27 + cos(b) * 24, -48 + sin(b) * 19), 7.5, Color("#FFE04A"), 2.0)
	_shout(Vector2(176, 46), "+50%", 40, Color("#FFD93C"), 0.56, 0.95)


## Out of the red circle before the meteor lands, back for the stardust.
func _meteors() -> void:
	_sky(Color("#23174A"), Color("#8A4796"), 146)
	_stars(20, 140.0)
	_floor(Color("#565C92"), 146)
	for i in 4:
		draw_line(Vector2(12 + i * 72, 146), Vector2(-14 + i * 84, 200), Color("#454A7C"), 4.0, true)
	var spot := Vector2(152, 176)
	var fall := _lin(0.2, 0.52)
	var hit := _p > 0.52
	if not hit:
		var r := 40.0 + sin(_t * 12.0) * 2.0
		Ink.poly(self, Ink.oval(spot, r, r * 0.36), Color(1, 0.25, 0.25, 0.35), 0.0)
		draw_polyline(Ink._closed(Ink.oval(spot, r, r * 0.36)), Color("#FF4545"), 5.0, true)
	else:
		Ink.poly(self, Ink.oval(spot, 26, 8), Color("#33375F"), 0.0)
	var taken := _p > 0.86
	if hit and not taken:
		var c := spot + Vector2(0, -12 - absf(sin(_t * 4.0)) * 5.0)
		Ink.poly(self, Ink.star(c, 15, 5, 0.5, sin(_t * 2.0) * 0.2), Color("#FF9FD6"), 3.4)
	var x := 152.0 - 96.0 * _k(0.1, 0.4) + 74.0 * _k(0.66, 0.86)
	var moving := (_p > 0.1 and _p < 0.4) or (_p > 0.66 and _p < 0.86)
	_shadow(Vector2(x, 184), 22)
	Ink.chef(self, Vector2(x, 184 - _step(moving)), 98, -0.9 if _p < 0.44 else 0.9)
	if fall > 0.0 and not hit:
		var m := spot + Vector2(74, -210) * (1.0 - fall) + Vector2(0, -10)
		var back := Vector2(74, -210).normalized()
		var side := back.orthogonal() * 13.0
		Ink.poly(self, PackedVector2Array([m + side, m + back * 74, m - side]), Color("#FF8A2B"), 0.0)
		Ink.poly(self, PackedVector2Array([m + side * 0.55, m + back * 46, m - side * 0.55]), Color("#FFE48A"), 0.0)
		Ink.disc(self, m, 15, Color("#8A5A5A"), 4.0)
		draw_circle(m + Vector2(-4, -3), 3.6, Color("#6B4247"), true, -1.0, true)
		draw_circle(m + Vector2(5, 4), 2.8, Color("#6B4247"), true, -1.0, true)
	if hit and _p < 0.64:
		var q := _lin(0.52, 0.64)
		Ink.poly(self, Ink.star(spot + Vector2(0, -14), 30.0 + q * 22.0, 9, 0.55, 0.2), Color(1, 0.75, 0.25, 1.0 - q), 0.0)
		for i in 5:
			var b := PI + PI * (i + 0.5) / 5.0
			draw_circle(spot + Vector2(cos(b) * (18 + q * 38), sin(b) * (12 + q * 28)), 7.0 * (1.0 - q), Color("#C9C2E8"), true, -1.0, true)
	if taken:
		Ink.coin(self, Vector2(166, 74 - _lin(0.86, 1.0) * 14), 13)
		Ink.coin(self, Vector2(190, 84 - _lin(0.86, 1.0) * 20), 10)


## In one portal, out of the one with the same colour. Then they change.
func _wormholes() -> void:
	_sky(Color("#120E2C"), Color("#46307F"), 150)
	_stars(20, 144.0)
	_floor(Color("#2C2450"), 150)
	draw_line(Vector2(0, 156), Vector2(W, 156), Color("#7C6BE0"), 3.0, true)
	var swap := _p > 0.84
	var flicker := _p > 0.76 and _p < 0.88 and fposmod(_t * 9.0, 1.0) < 0.4
	var near := Color("#3FD0FF") if not swap else Color("#FF9A3C")
	var far := Color("#3FD0FF") if not swap else Color("#C36BFF")
	if flicker:
		near = near.lightened(0.6)
		far = far.lightened(0.6)
	Ink.portal(self, Vector2(56, 116), 32, 46, near, _t * 3.2)
	Ink.portal(self, Vector2(184, 116), 32, 46, far, _t * 3.2)
	var into := _k(0.2, 0.36)
	var out := _k(0.4, 0.54)
	if into < 1.0:
		var h := 96.0 * (1.0 - into * 0.9)
		Ink.chef(self, Vector2(lerpf(106, 56, _k(0.04, 0.3)), lerpf(188, 122, into) - _step(_p < 0.2)), h, -0.9, 1.0, into * 3.0)
	if out > 0.0:
		var h := 96.0 * maxf(0.1, out)
		var x := lerpf(184, 140, _k(0.5, 0.66))
		Ink.chef(self, Vector2(x, lerpf(122, 188, out) - _step(_p > 0.52 and _p < 0.66)), h, -0.6, 1.0, (1.0 - out) * -3.0)
	if _p > 0.36 and _p < 0.44:
		for i in 6:
			var b := TAU * i / 6.0 + _t
			var d := 20.0 + _lin(0.36, 0.44) * 30.0
			Ink.sparkle(self, Vector2(184 + cos(b) * d, 116 + sin(b) * d), 7, Color("#A8F0FF"), 0.0)
