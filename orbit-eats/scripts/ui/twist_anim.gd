class_name TwistAnim
extends Control
## The 3-second looping illustration on a twist card, drawn in 2D so it works
## in menus while the game is paused.

const LOOP := 3.0

@export var twist_id: String = "hot_food"

var _t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(200, 200)


func _process(delta: float) -> void:
	_t = fmod(_t + delta, LOOP)
	queue_redraw()


func _draw() -> void:
	draw_circle(size * 0.5, minf(size.x, size.y) * 0.48, Color(1, 0.956863, 0.878431))
	# The pictures are drawn for a 200 px circle: scale them to fit this one.
	var s := minf(size.x, size.y) / 200.0 * 0.8  # a little margin inside the circle
	draw_set_transform(size * 0.5 * (1.0 - s), 0.0, Vector2(s, s))
	match twist_id:
		"hot_food":
			_draw_hot_food()
		"ice_floor":
			_draw_ice()
		"low_gravity":
			_draw_gravity()
		"heat_tiles":
			_draw_heat()
		"tides":
			_draw_tides()
		"sandstorm":
			_draw_sandstorm()
		"power_outage":
			_draw_outage()
		"foraging":
			_draw_foraging()
		"conveyors":
			_draw_conveyors()
		"jelly_pads":
			_draw_jelly()
		"frogs":
			_draw_frogs()
		"prism":
			_draw_prism()
		"meteors":
			_draw_meteors()
		"wormholes":
			_draw_wormholes()


func _phase() -> float:
	return _t / LOOP


## Burger with rising steam; "+25%" pops up near the end of the loop.
func _draw_hot_food() -> void:
	var c := size * 0.5 + Vector2(0, 30)
	var bun := Palette.BUN
	draw_rect(Rect2(c + Vector2(-50, 10), Vector2(100, 18)), bun)
	draw_rect(Rect2(c + Vector2(-56, -6), Vector2(112, 16)), Palette.PATTY_GREEN)
	var top := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		top.append(c + Vector2(cos(a) * 52, -6 + sin(a) * 34))
	draw_colored_polygon(top, bun)
	for i in 3:
		var p := fmod(_phase() * 2.0 + i / 3.0, 1.0)
		var base := c + Vector2(-30 + i * 30, -50 - p * 50)
		var pts := PackedVector2Array()
		for k in 6:
			pts.append(base + Vector2(sin(k * 1.2 + p * TAU) * 6, -k * 6))
		draw_polyline(pts, Color(0.55, 0.6, 0.68, 1.0 - p), 5.0, true)
	if _phase() > 0.6:
		var s := clampf((_phase() - 0.6) * 6.0, 0.0, 1.0)
		var font := ThemeDB.fallback_font
		draw_string(font, c + Vector2(10, -90), "+25%", HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * s), Palette.DINER_RED)


func _draw_ice() -> void:
	var c := size * 0.5
	draw_rect(Rect2(c + Vector2(-70, 20), Vector2(140, 20)), Color("#8ECAE6"))
	var x := -50.0 + _phase() * 100.0
	draw_circle(c + Vector2(x, 0), 18, Palette.DINER_RED)
	draw_line(c + Vector2(x - 40, 0), c + Vector2(x - 22, 0), Color("#8ECAE6"), 4)


func _draw_gravity() -> void:
	var c := size * 0.5
	var p := _phase()
	draw_rect(Rect2(c + Vector2(-80, 40), Vector2(50, 14)), Color("#CDB4DB"))
	draw_rect(Rect2(c + Vector2(30, 40), Vector2(50, 14)), Color("#CDB4DB"))
	var pos := c + Vector2(-55 + p * 110, 30 - sin(p * PI) * 70)
	draw_circle(pos, 16, Palette.DINER_RED)


func _draw_heat() -> void:
	var c := size * 0.5
	var glow := 0.5 + 0.5 * sin(_phase() * TAU)
	for i in 3:
		var col := Color("#2B2D42").lerp(Color("#FF6B35"), glow if i == 1 else 0.0)
		draw_rect(Rect2(c + Vector2(-75 + i * 52, -20), Vector2(46, 46)), col)


# --- Planets 5-14 -----------------------------------------------------------------

const CHEF := Color("#E84855")


func _chef(pos: Vector2, r: float = 16.0) -> void:
	draw_circle(pos, r, CHEF)
	draw_circle(pos + Vector2(0, -r * 0.9), r * 0.55, Color.WHITE)


func _text(pos: Vector2, s: String, col: Color, fs: int = 30) -> void:
	draw_string(ThemeDB.fallback_font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, 120, fs, col)


## Tide washes in over the sand, then out, leaving a pearl.
func _draw_tides() -> void:
	var c := size * 0.5
	var p := _phase()
	draw_rect(Rect2(c + Vector2(-75, 10), Vector2(150, 40)), Color("#F2D7A6"))
	draw_rect(Rect2(c + Vector2(-12, 10), Vector2(24, 40)), Color("#A47148"))  # boardwalk
	var w := 0.5 - 0.5 * cos(p * TAU)
	var top := 50.0 - w * 44.0
	draw_rect(Rect2(c + Vector2(-75, top), Vector2(63, 50 - top)), Color(0.35, 0.7, 0.9, 0.85))
	draw_rect(Rect2(c + Vector2(12, top), Vector2(63, 50 - top)), Color(0.35, 0.7, 0.9, 0.85))
	if w < 0.25:
		draw_circle(c + Vector2(45, 38), 7, Color("#FFF5FA"))
	_chef(c + Vector2(-40, -2 + w * 6))


## Wind streaks blow the chef sideways; sand piles up on a stall.
func _draw_sandstorm() -> void:
	var c := size * 0.5
	var p := _phase()
	draw_rect(Rect2(c + Vector2(-75, 30), Vector2(150, 22)), Color("#E9C46A"))
	for i in 6:
		var x := fmod(p * 260.0 + i * 47.0, 200.0) - 100.0
		draw_line(c + Vector2(x, -60 + i * 16), c + Vector2(x + 30, -60 + i * 16), Color("#D4A373"), 4)
	draw_rect(Rect2(c + Vector2(30, -10), Vector2(36, 40)), Color("#8D99AE"))
	var pile := 10.0 + 20.0 * p
	draw_circle(c + Vector2(48, 30 - pile * 0.3), pile, Color("#E9C46A"))
	_chef(c + Vector2(-50 + p * 40, 12))


## A stall goes dark; the chef holds the breaker and it lights up again.
func _draw_outage() -> void:
	var c := size * 0.5
	var p := _phase()
	var on := p < 0.25 or p > 0.75
	draw_rect(Rect2(c + Vector2(-60, -30), Vector2(56, 60)), Color("#FFD166") if on else Color("#3D405B"))
	if on:
		draw_circle(c + Vector2(-32, -40), 8, Color("#FFF3B0"))
	draw_rect(Rect2(c + Vector2(30, -26), Vector2(30, 46)), Color("#2B2D42"))
	var lever_y := -14.0 if on else 10.0
	draw_rect(Rect2(c + Vector2(40, lever_y), Vector2(10, 14)), Color("#FF5D8F"))
	if not on:
		_text(c + Vector2(-92, 64), "Hold!", Color("#3D405B"), 26)
	_chef(c + Vector2(10, 30))


## The chef carries a golden truffle to a stall; the stall sparkles.
func _draw_foraging() -> void:
	var c := size * 0.5
	var p := _phase()
	draw_rect(Rect2(c + Vector2(30, -20), Vector2(44, 50)), Color("#A47148"))
	var x := -60.0 + minf(p, 0.6) / 0.6 * 70.0
	_chef(c + Vector2(x, 20))
	if p < 0.6:
		draw_circle(c + Vector2(x, -10), 9, Color("#FFD166"))
	else:
		_text(c + Vector2(-8, -40), "x2.5", Color("#E07A00"), 30)
		for i in 4:
			var a := TAU * i / 4.0 + p * 6.0
			draw_circle(c + Vector2(52 + cos(a) * 30, 5 + sin(a) * 30), 4, Color("#FFD166"))


## A belt loop carries the chef round; it runs backwards when it jams.
func _draw_conveyors() -> void:
	var c := size * 0.5
	var p := _phase()
	var rect := Rect2(c + Vector2(-70, -45), Vector2(140, 90))
	draw_rect(rect, Color("#2B2D42"))
	draw_rect(rect.grow(-22), Color(1, 0.956863, 0.878431))
	draw_rect(Rect2(c + Vector2(-24, -18), Vector2(48, 36)), Color("#FFB703"))
	var u := p / 0.7 * 0.6 if p < 0.7 else 0.6 - (p - 0.7) / 0.3 * 0.2
	for i in 8:
		draw_circle(_loop_point(rect.grow(-11), fposmod(i / 8.0 + u * 0.5, 1.0)), 3, Color("#FFB703"))
	_chef(_loop_point(rect.grow(-11), u), 12)
	if p >= 0.7:
		_text(c + Vector2(-60, 72), "Jam!", Color("#E84855"), 26)


func _loop_point(r: Rect2, u: float) -> Vector2:
	var d := fposmod(u, 1.0) * 2.0 * (r.size.x + r.size.y)
	if d < r.size.x:
		return r.position + Vector2(d, 0)
	d -= r.size.x
	if d < r.size.y:
		return r.position + Vector2(r.size.x, d)
	d -= r.size.y
	if d < r.size.x:
		return r.position + Vector2(r.size.x - d, r.size.y)
	d -= r.size.x
	return r.position + Vector2(0, r.size.y - d)


## The chef boings over a chocolate river from one jelly pad to the other.
func _draw_jelly() -> void:
	var c := size * 0.5
	var p := _phase()
	draw_rect(Rect2(c + Vector2(-80, 20), Vector2(160, 30)), Color("#7B4B2A"))
	var f := clampf((p - 0.15) / 0.6, 0.0, 1.0)
	var squash := 1.0 - 0.4 * clampf(1.0 - absf(p - 0.15) * 10.0, 0.0, 1.0)
	var pad := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pad.append(c + Vector2(-60, 14) + Vector2(cos(a) * 17, sin(a) * 14 * squash))
	draw_colored_polygon(pad, Color("#FF5D8F"))
	draw_circle(c + Vector2(60, 14), 14, Color("#FF5D8F"))
	_chef(c + Vector2(-60 + 120 * f, -sin(f * PI) * 80), 14)


## A frog hops to a stall and grabs food; the chef bumps it to get it back.
func _draw_frogs() -> void:
	var c := size * 0.5
	var p := _phase()
	draw_circle(c + Vector2(-50, 40), 26, Color("#76C893"))
	draw_rect(Rect2(c + Vector2(30, -40), Vector2(44, 40)), Color("#A47148"))
	var frog := c + Vector2(-40 + 90 * clampf(p / 0.5, 0.0, 1.0), 20 - absf(sin(p / 0.5 * PI * 3.0)) * 20)
	if p > 0.5:
		frog = c + Vector2(50 - (p - 0.5) * 80, 20)
	draw_circle(frog, 14, Color("#90BE6D"))
	draw_circle(frog + Vector2(-6, -10), 4, Color.WHITE)
	draw_circle(frog + Vector2(6, -10), 4, Color.WHITE)
	if p > 0.45 and p < 0.75:
		draw_circle(frog + Vector2(0, -22), 7, Color("#F4A261"))
	if p > 0.7:
		_chef(c + Vector2(0, 20))
	if p > 0.75:
		_text(c + Vector2(-60, -50), "Got it!", Color("#2A9D8F"), 26)


## A rainbow beam sweeps round a crystal; food it touches sparkles.
func _draw_prism() -> void:
	var c := size * 0.5
	var p := _phase()
	var a := p * TAU
	var cols := [Color("#FF6B6B"), Color("#FFD166"), Color("#06D6A0"), Color("#4CC9F0"), Color("#9B5DE5")]
	for i in cols.size():
		var aa := a + (i - 2) * 0.05
		draw_line(c, c + Vector2(cos(aa), sin(aa)) * 95, cols[i], 5)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -22), c + Vector2(18, 14), c + Vector2(-18, 14)]), Color("#CDE7FF"))
	var chef := c + Vector2(55, 35)
	_chef(chef, 13)
	var hit := fposmod(atan2(chef.y - c.y, chef.x - c.x), TAU) / TAU
	if p > hit:
		for i in 3:
			draw_circle(chef + Vector2(-10 + i * 10, -32 - sin(p * 20.0 + i) * 4), 3, Color("#FFD166"))
		_text(c + Vector2(-60, 82), "+50%", Color("#7B2CBF"), 26)


## A red circle warns, a meteor lands; the chef steps out just in time.
func _draw_meteors() -> void:
	var c := size * 0.5
	var p := _phase()
	var spot := c + Vector2(10, 30)
	if p < 0.55:
		draw_arc(spot, 26, 0, TAU, 28, Color("#FF3B3B"), 4)
		draw_circle(spot + Vector2(-70, -110) * (1.0 - p / 0.55), 10, Color("#FF7B00"))
	else:
		draw_circle(spot, 9, Color("#FF8FC0"))
		if p < 0.7:
			draw_arc(spot, 30 + (p - 0.55) * 200, 0, TAU, 28, Color(1, 0.7, 0.2, 1.0 - (p - 0.55) * 6.0), 4)
	_chef(c + Vector2(10 - minf(p * 2.0, 1.0) * 60, 30))


## Two portals of the same colour: in one, out of the other. Then they reshuffle.
func _draw_wormholes() -> void:
	var c := size * 0.5
	var p := _phase()
	var col := Color("#4CC9F0") if p < 0.85 else Color("#FF6B6B")
	for x in [-50.0, 50.0]:
		draw_arc(c + Vector2(x, 10), 24, 0, TAU, 28, col, 6)
		draw_arc(c + Vector2(x, 10), 12, p * TAU, p * TAU + 4.0, 16, col.lightened(0.4), 3)
	if p < 0.4:
		_chef(c + Vector2(-90 + p / 0.4 * 40, 10), 13)
	elif p < 0.75:
		_chef(c + Vector2(50 + (p - 0.4) / 0.35 * 30, 10), 13)
