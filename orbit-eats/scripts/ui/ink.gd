class_name Ink
extends RefCounted
## Cartoon drawing helpers for the pictures drawn in code (menu icons, twist
## pictures, the travel screen): filled shapes with a smooth dark outline.
## Every function takes the CanvasItem that is drawing itself.

const LINE := Color("#2B2D42")
const SHARP := 3.0


# --- Shapes (points) -----------------------------------------------------------

static func oval(c: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


## The part of an oval from angle a0 to a1 (0 = right, PI / 2 = down).
static func arc(c: Vector2, rx: float, ry: float, a0: float, a1: float, n: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


static func rrect(r: Rect2, radius: float, seg: int = 5) -> PackedVector2Array:
	var k := minf(radius, minf(r.size.x, r.size.y) * 0.49)
	var pts := PackedVector2Array()
	for i in 4:
		var corner: Vector2 = [Vector2(r.end.x - k, r.position.y + k), Vector2(r.end.x - k, r.end.y - k),
			Vector2(r.position.x + k, r.end.y - k), Vector2(r.position.x + k, r.position.y + k)][i]
		for j in seg + 1:
			var a := -PI * 0.5 + i * PI * 0.5 + PI * 0.5 * j / seg
			pts.append(corner + Vector2(cos(a), sin(a)) * k)
	return pts


static func star(c: Vector2, r: float, points: int = 5, inner: float = 0.5, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := -PI * 0.5 + PI * i / points + rot
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * inner))
	return pts


## A round-cornered version of a few points (Catmull-Rom).
static func smooth(pts: PackedVector2Array, steps: int = 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in n:
		var p0 := pts[(i - 1 + n) % n]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n]
		for j in steps:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(j) / steps))
	return out


# --- Drawing -------------------------------------------------------------------

## A filled shape; `width` 0 leaves the outline off.
static func poly(ci: CanvasItem, pts: PackedVector2Array, fill: Color, width: float = 4.0, line: Color = LINE) -> void:
	ci.draw_colored_polygon(pts, fill)
	outline(ci, pts, line if width > 0.0 else fill, width if width > 0.0 else 1.2)


static func outline(ci: CanvasItem, pts: PackedVector2Array, color: Color, width: float) -> void:
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, color, width, true)
	if pts.size() <= 14 and width > 2.0:  # round off the corners
		for p in pts:
			ci.draw_circle(p, width * 0.5, color, true, -1.0, true)


static func disc(ci: CanvasItem, c: Vector2, r: float, fill: Color, width: float = 4.0, line: Color = LINE) -> void:
	if width > 0.0:
		ci.draw_circle(c, r + width * 0.5, line, true, -1.0, true)
		ci.draw_circle(c, r - width * 0.5, fill, true, -1.0, true)
	else:
		ci.draw_circle(c, r, fill, true, -1.0, true)


static func box(ci: CanvasItem, r: Rect2, radius: float, fill: Color, width: float = 4.0, line: Color = LINE) -> void:
	poly(ci, rrect(r, radius), fill, width, line)


## A thick rounded stroke, outlined when `width` > 0.
static func stroke(ci: CanvasItem, pts: PackedVector2Array, thick: float, fill: Color, width: float = 4.0, line: Color = LINE) -> void:
	if width > 0.0:
		_round_line(ci, pts, thick + width * 2.0, line)
	_round_line(ci, pts, thick, fill)


static func _round_line(ci: CanvasItem, pts: PackedVector2Array, thick: float, color: Color) -> void:
	if pts.size() >= 2:
		ci.draw_polyline(pts, color, thick, true)
	for i in ([0, pts.size() - 1] if pts.size() > 8 else range(pts.size())):
		ci.draw_circle(pts[i], thick * 0.5, color, true, -1.0, true)


## Outlined lettering centred on `c`.
static func text(ci: CanvasItem, c: Vector2, s: String, font_size: int, fill: Color, width: float = 8.0, line: Color = LINE) -> void:
	var f: Font = Fonts.heavy
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := c + Vector2(-w * 0.5, (f.get_ascent(font_size) - f.get_descent(font_size)) * 0.5)
	# Pictures are drawn small and scaled up, so ask for sharper letters.
	if width > 0.0:
		ci.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, roundi(width), line, 3, 0, 0, SHARP)
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill, 3, 0, 0, SHARP)


## Finishes a picture: `mat` covers its corners so it looks rounded, with an
## outline all round.
static func frame(ci: CanvasItem, r: Rect2, radius: float, mat: Color, width: float) -> void:
	for i in 4:
		var side := Vector2(1 if i < 2 else -1, -1 if i % 3 == 0 else 1)
		var corner := r.get_center() + r.size * 0.5 * side
		var mid := corner - side * radius
		var pts := PackedVector2Array([corner + side * 2.0])
		for k in 9:
			var a := -PI * 0.5 + i * PI * 0.5 + PI * 0.5 * k / 8.0
			pts.append(mid + Vector2(cos(a), sin(a)) * radius)
		ci.draw_colored_polygon(pts, mat)
	# Anything that sticks out past the edges.
	const OUT := 60.0
	for edge: Rect2 in [Rect2(r.position - Vector2(OUT, OUT), Vector2(OUT, r.size.y + OUT * 2.0)), Rect2(Vector2(r.end.x, r.position.y - OUT), Vector2(OUT, r.size.y + OUT * 2.0)),
			Rect2(r.position - Vector2(0, OUT), Vector2(r.size.x, OUT)), Rect2(Vector2(r.position.x, r.end.y), Vector2(r.size.x, OUT))]:
		ci.draw_rect(edge, mat)
	ci.draw_polyline(_closed(rrect(r.grow(-width * 0.5), radius - width * 0.5, 8)), LINE, width, true)


## A soft vertical blend, for skies and floors.
static func blend(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


# --- Small props shared by several pictures ------------------------------------

## The captain, standing with his feet at `feet`; `h` is his full height.
## `look`: -1..1 turns the face, `squash` > 1 flattens him, `hop` lifts him.
static func chef(ci: CanvasItem, feet: Vector2, h: float, look: float = 0.0, squash: float = 1.0, lean: float = 0.0, tray: String = "") -> void:
	var u := h / 100.0
	var xf := Transform2D(lean, Vector2(squash, 1.0 / squash), 0.0, feet)
	var lw := 3.4 * u
	var put := func(pts: PackedVector2Array) -> PackedVector2Array: return xf * pts
	var at := func(p: Vector2) -> Vector2: return xf * p
	# Shoes, then the red coat with its cream apron band.
	for sx: float in [-9.0, 9.0]:
		poly(ci, put.call(oval(Vector2(sx, -4) * u, 9 * u, 5 * u)), Color("#3A3F55"), lw)
	var coat := smooth(PackedVector2Array([Vector2(-15, -52), Vector2(15, -52), Vector2(22, -28), Vector2(20, -7), Vector2(0, -4), Vector2(-20, -7), Vector2(-22, -28)]), 5)
	for i in coat.size():
		coat[i] *= u
	poly(ci, put.call(coat), Color("#E63946"), lw)
	var band := PackedVector2Array([Vector2(-21.5, -26), Vector2(0, -23), Vector2(21.5, -26), Vector2(21, -17), Vector2(0, -14), Vector2(-21, -17)])
	for i in band.size():
		band[i] *= u
	poly(ci, put.call(band), Color("#F8EFE0"), 0.0)
	# Head and face.
	disc(ci, at.call(Vector2(0, -58) * u), 17.5 * u, Color("#F6C9A0"), lw)
	for sx: float in [-6.5, 6.5]:
		ci.draw_circle(at.call(Vector2(sx + look * 6.0, -58) * u), 2.7 * u, LINE, true, -1.0, true)
	ci.draw_arc(at.call(Vector2(look * 6.0, -55) * u), 4.6 * u, 0.35, PI - 0.35, 10, LINE, 2.0 * u, true)
	for sx: float in [-11.0, 11.0]:
		ci.draw_circle(at.call(Vector2(sx + look * 4.0, -52.5) * u), 3.0 * u, Color(1, 0.45, 0.4, 0.45), true, -1.0, true)
	# Teal scarf, then the hat.
	poly(ci, put.call(oval(Vector2(0, -43) * u, 14 * u, 4.6 * u)), Color("#2EC4B6"), lw)
	for p: Vector3 in [Vector3(-11, -86, 9.5), Vector3(11, -86, 9.5), Vector3(0, -91, 11.5)]:
		disc(ci, at.call(Vector2(p.x, p.y) * u), p.z * u, Color.WHITE, lw)
	for p: Vector3 in [Vector3(-10, -84, 8.5), Vector3(10, -84, 8.5), Vector3(0, -86, 11)]:
		ci.draw_circle(at.call(Vector2(p.x, p.y) * u), p.z * u, Color.WHITE, true, -1.0, true)
	poly(ci, put.call(rrect(Rect2(Vector2(-14, -80) * u, Vector2(28, 12) * u), 3 * u, 3)), Color("#F2F4F7"), lw)
	if not tray.is_empty():
		var hand: Vector2 = at.call(Vector2(26 * signf(look if look != 0.0 else 1.0), -34) * u)
		poly(ci, oval(hand, 15 * u, 4 * u), Color("#C9D3E6"), lw)
		food(ci, tray, hand + Vector2(0, -2 * u), 24 * u)


## A little food standing on `at`, about `w` wide.
static func food(ci: CanvasItem, kind: String, at: Vector2, w: float) -> void:
	var u := w / 60.0
	var lw := maxf(1.6, 3.6 * u)
	match kind:
		"burger":
			poly(ci, rrect(Rect2(at + Vector2(-27, -13) * u, Vector2(54, 13) * u), 6 * u, 3), Color("#E9A24E"), lw)
			poly(ci, rrect(Rect2(at + Vector2(-29, -22) * u, Vector2(58, 10) * u), 5 * u, 3), Color("#7A4327"), lw)
			var leaf := PackedVector2Array()
			for i in 13:
				leaf.append(at + Vector2(-31 + 62.0 * i / 12.0, -22.0 + (4.0 if i % 2 == 1 else -1.0)) * u)
			leaf.append(at + Vector2(31, -28) * u)
			leaf.append(at + Vector2(-31, -28) * u)
			poly(ci, leaf, Color("#7BC950"), lw)
			var bun := arc(at + Vector2(0, -27) * u, 29 * u, 22 * u, PI, TAU, 16)
			poly(ci, bun, Color("#F2B45E"), lw)
			ci.draw_arc(at + Vector2(0, -27) * u, 20 * u, PI * 1.12, PI * 1.45, 8, Color(1, 1, 1, 0.5), 3.4 * u, true)
			for s: Vector2 in [Vector2(-8, -40), Vector2(4, -43), Vector2(14, -37), Vector2(-1, -35)]:
				poly(ci, oval(at + s * u, 2.6 * u, 1.7 * u, 0.4, 8), Color("#FFF3D6"), 0.0)
		"truffle":
			disc(ci, at + Vector2(0, -20) * u, 20 * u, Color("#FFC93C"), lw)
			for s: Vector3 in [Vector3(-7, -24, 4), Vector3(7, -16, 5), Vector3(4, -30, 3), Vector3(-9, -13, 3)]:
				ci.draw_circle(at + Vector2(s.x, s.y) * u, s.z * u, Color("#E09B1A"), true, -1.0, true)
			ci.draw_arc(at + Vector2(0, -20) * u, 13 * u, PI * 1.1, PI * 1.5, 8, Color(1, 1, 1, 0.7), 3.4 * u, true)


## A four-point sparkle.
static func sparkle(ci: CanvasItem, c: Vector2, r: float, color: Color = Color("#FFE48A"), width: float = 0.0) -> void:
	poly(ci, star(c, r, 4, 0.36), color, width)


## A food stall seen from the front, standing on `foot`.
static func stall(ci: CanvasItem, foot: Vector2, w: float, color: Color, lit: bool = true, item: String = "burger") -> void:
	var u := w / 80.0
	var lw := 3.4 * u
	var dim := Color.WHITE if lit else Color(0.42, 0.44, 0.58)
	for sx: float in [-33.0, 33.0]:
		ci.draw_line(foot + Vector2(sx, -40) * u, foot + Vector2(sx, -78) * u, LINE, 5.0 * u, true)
	box(ci, Rect2(foot + Vector2(-38, -42) * u, Vector2(76, 42) * u), 6 * u, color * dim, lw)
	box(ci, Rect2(foot + Vector2(-42, -48) * u, Vector2(84, 11) * u), 4 * u, Color("#F8EFE0") * dim, lw)
	if not item.is_empty():
		food(ci, item, foot + Vector2(0, -48) * u, 26 * u)
	for i in 6:
		var x := -48.0 + 16.0 * i
		var flap := PackedVector2Array([foot + Vector2(x, -96) * u, foot + Vector2(x + 16, -96) * u])
		flap.append_array(arc(foot + Vector2(x + 8, -80) * u, 8 * u, 7 * u, 0.0, PI, 7))
		poly(ci, flap, (Color("#F8EFE0") if i % 2 == 0 else color) * dim, lw * 0.8)


## The game's gold coin with its currency sign.
static func coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	var dark := Color("#6B3F06")
	ci.draw_circle(c + Vector2(0, r * 0.08), r, dark, true, -1.0, true)
	ci.draw_circle(c, r, dark, true, -1.0, true)
	ci.draw_circle(c, r * 0.9, Color("#D98E12"), true, -1.0, true)
	ci.draw_circle(c, r * 0.76, Color("#FFC22E"), true, -1.0, true)
	ci.draw_arc(c, r * 0.83, PI * 1.05, PI * 1.75, 20, Color("#FFE48A"), r * 0.11, true)
	var s := str(BalanceDB.get_global("currency_symbol", "₡"))
	var fs := maxi(8, roundi(r * 1.3))
	text(ci, c + Vector2(0, r * 0.05), s, fs, Color("#FFE48A"), 0.0)
	text(ci, c, s, fs, Color("#A8620A"), 0.0)


## A cut gem, `r` from the middle to its sides.
static func gem(ci: CanvasItem, c: Vector2, r: float, color: Color = Color("#4FD8EE"), width: float = 4.0) -> void:
	var at := func(list: Array) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for p: Vector2 in list:
			pts.append(c + p * r)
		return pts
	var tl := Vector2(-0.52, -0.74)
	var tr := Vector2(0.52, -0.74)
	var l := Vector2(-0.96, -0.2)
	var rt := Vector2(0.96, -0.2)
	var ml := Vector2(-0.36, -0.2)
	var mr := Vector2(0.36, -0.2)
	var tip := Vector2(0, 0.92)
	var whole: PackedVector2Array = at.call([tl, tr, rt, tip, l])
	poly(ci, whole, color, width)
	for f: Array in [[[tl, tr, mr, ml], color.lightened(0.55)], [[tl, ml, l], color.lightened(0.25)], [[tr, rt, mr], color.darkened(0.04)],
			[[l, ml, tip], color.darkened(0.08)], [[ml, mr, tip], color.lightened(0.22)], [[mr, rt, tip], color.darkened(0.22)]]:
		ci.draw_colored_polygon(at.call(f[0]), f[1])
	outline(ci, whole, LINE, width)
	ci.draw_line(c + Vector2(-0.36, -0.58) * r, c + Vector2(-0.08, -0.58) * r, Color(1, 1, 1, 0.9), r * 0.09, true)


static func gear_shape(c: Vector2, r: float, teeth: int = 8, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in teeth:
		for k: Vector2 in [Vector2(-0.28, 0.76), Vector2(-0.18, 1.0), Vector2(0.18, 1.0), Vector2(0.28, 0.76)]:
			var a := TAU * (i + k.x) / teeth + rot
			pts.append(c + Vector2(cos(a), sin(a)) * r * k.y)
	return pts


static func gear(ci: CanvasItem, c: Vector2, r: float, color: Color, width: float = 4.0, teeth: int = 8, rot: float = 0.0, hole: Color = Color("#F8EFE0")) -> void:
	poly(ci, gear_shape(c, r, teeth, rot), color, width)
	disc(ci, c, r * 0.36, hole, width)


## A closed crate standing on `foot` with a badge on the front.
static func crate(ci: CanvasItem, foot: Vector2, w: float, color: Color, band: Color, badge: String = "gear") -> void:
	var u := w / 80.0
	var lw := 3.6 * u
	box(ci, Rect2(foot + Vector2(-34, -46) * u, Vector2(68, 46) * u), 6 * u, color, lw)
	ci.draw_rect(Rect2(foot + Vector2(-32, -10) * u, Vector2(64, 8) * u), color.darkened(0.16))
	for x: float in [-26.0, 16.0]:
		box(ci, Rect2(foot + Vector2(x, -46) * u, Vector2(10, 46) * u), 1.5 * u, band, lw * 0.75)
	box(ci, Rect2(foot + Vector2(-38, -63) * u, Vector2(76, 20) * u), 7 * u, color.lightened(0.14), lw)
	for x: float in [-26.0, 16.0]:
		box(ci, Rect2(foot + Vector2(x, -63) * u, Vector2(10, 20) * u), 1.5 * u, band, lw * 0.75)
	ci.draw_line(foot + Vector2(-11, -58) * u, foot + Vector2(10, -58) * u, Color(1, 1, 1, 0.5), 3 * u, true)
	disc(ci, foot + Vector2(0, -34) * u, 15 * u, Color("#FFF4E0"), lw)
	if badge == "?":
		text(ci, foot + Vector2(0, -34) * u, "?", roundi(24 * u), Color("#7B4FBF"), 0.0)
	elif badge == "star":
		poly(ci, star(foot + Vector2(0, -33.5) * u, 11 * u), Color("#FFC93C"), lw * 0.7)
	else:
		gear(ci, foot + Vector2(0, -34) * u, 10.5 * u, Color("#8D99AE"), lw * 0.7, 8, 0.2)


static func bolt(ci: CanvasItem, c: Vector2, h: float, color: Color = Color("#FFD93C"), width: float = 4.0) -> void:
	var pts := PackedVector2Array()
	for p: Vector2 in [Vector2(0.14, -1), Vector2(-0.5, 0.14), Vector2(-0.06, 0.14), Vector2(-0.2, 1), Vector2(0.5, -0.24), Vector2(0.08, -0.24), Vector2(0.4, -1)]:
		pts.append(c + p * h * 0.5)
	poly(ci, pts, color, width)


static func heart(ci: CanvasItem, c: Vector2, r: float, color: Color = Color("#FF5D73"), width: float = 3.0) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(16.0 * pow(sin(a), 3.0), -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))) / 16.0 * r)
	poly(ci, pts, color, width)


static func cloud(ci: CanvasItem, c: Vector2, w: float, fill: Color = Color.WHITE, width: float = 3.0, line: Color = LINE) -> void:
	var u := w / 100.0
	var puffs: Array[Vector3] = [Vector3(-31, 4, 15), Vector3(-11, -9, 21), Vector3(14, -5, 18), Vector3(33, 5, 14)]
	var base := Rect2(c + Vector2(-45, 1) * u, Vector2(91, 18) * u)
	if width > 0.0:
		for p in puffs:
			ci.draw_circle(c + Vector2(p.x, p.y) * u, p.z * u + width, line, true, -1.0, true)
		poly(ci, rrect(base.grow(width), 12 * u), line, 0.0)
	for p in puffs:
		ci.draw_circle(c + Vector2(p.x, p.y) * u, p.z * u, fill, true, -1.0, true)
	poly(ci, rrect(base, 9 * u), fill, 0.0)


## A friendly alien standing on `feet`; `mood` below 0 makes it cross.
static func alien(ci: CanvasItem, feet: Vector2, h: float, color: Color, mood: float = 1.0, squash: float = 1.0, look: float = 0.0) -> void:
	var u := h / 100.0
	var xf := Transform2D(0.0, Vector2(squash, 1.0 / squash) * u, 0.0, feet)
	var lw := 3.4 * u
	for sx: float in [-1.0, 1.0]:
		stroke(ci, xf * PackedVector2Array([Vector2(sx * 9, -66), Vector2(sx * 17, -88)]), 4 * u, color, lw)
		disc(ci, xf * Vector2(sx * 18, -91), 6.5 * u, color.lightened(0.35), lw)
	poly(ci, xf * smooth(PackedVector2Array([Vector2(0, -75), Vector2(22, -63), Vector2(28, -33), Vector2(24, -5), Vector2(0, -1), Vector2(-24, -5), Vector2(-28, -33), Vector2(-22, -63)]), 5), color, lw)
	poly(ci, xf * oval(Vector2(0, -20), 15, 14), color.lightened(0.32), 0.0)
	for sx: float in [-10.0, 10.0]:
		disc(ci, xf * Vector2(sx, -52), 9 * u, Color.WHITE, lw * 0.8)
		ci.draw_circle(xf * Vector2(sx + look * 3.5, -51), 4.4 * u, LINE, true, -1.0, true)
		ci.draw_circle(xf * Vector2(sx + look * 3.5 - 1.4, -53), 1.5 * u, Color.WHITE, true, -1.0, true)
		if mood < 0.0:
			ci.draw_line(xf * Vector2(sx - signf(sx) * 8, -60), xf * Vector2(sx + signf(sx) * 7, -66), LINE, 4.0 * u, true)
	if mood >= 0.0:
		poly(ci, xf * arc(Vector2(look * 3.0, -39), 7, 7, 0.0, PI, 8), Color("#7A2B3A"), lw * 0.6)
	else:
		ci.draw_arc(xf * Vector2(look * 3.0, -32), 6 * u, PI * 1.15, PI * 1.85, 8, LINE, 3.2 * u, true)


## The round waiter robot.
static func robot(ci: CanvasItem, feet: Vector2, h: float, tray: String = "", color: Color = Color("#2EC4B6")) -> void:
	var u := h / 100.0
	var lw := 3.4 * u
	disc(ci, feet + Vector2(0, -9) * u, 9 * u, Color("#3A3F55"), lw)
	disc(ci, feet + Vector2(0, -9) * u, 3.4 * u, Color("#C9D3E6"), 0.0)
	box(ci, Rect2(feet + Vector2(-20, -54) * u, Vector2(40, 40) * u), 13 * u, color, lw)
	box(ci, Rect2(feet + Vector2(-10, -42) * u, Vector2(20, 14) * u), 4 * u, Color("#F8EFE0"), lw * 0.7)
	stroke(ci, PackedVector2Array([feet + Vector2(0, -84) * u, feet + Vector2(0, -95) * u]), 3 * u, Color("#C9D3E6"), lw * 0.7)
	disc(ci, feet + Vector2(0, -97) * u, 4.6 * u, Color("#FFC93C"), lw * 0.8)
	box(ci, Rect2(feet + Vector2(-20, -86) * u, Vector2(40, 30) * u), 11 * u, Color("#F2F4F7"), lw)
	box(ci, Rect2(feet + Vector2(-14, -80) * u, Vector2(28, 18) * u), 6 * u, Color("#2B2D42"), 0.0)
	for sx: float in [-6.0, 6.0]:
		poly(ci, oval(feet + Vector2(sx, -71) * u, 2.8 * u, 4.4 * u, 0.0, 14), Color("#7FF5E6"), 0.0)
	if not tray.is_empty():
		var hand := feet + Vector2(27, -44) * u
		stroke(ci, PackedVector2Array([feet + Vector2(17, -36) * u, hand]), 4 * u, Color("#C9D3E6"), lw * 0.7)
		poly(ci, oval(hand, 15 * u, 4 * u), Color("#C9D3E6"), lw)
		food(ci, tray, hand + Vector2(0, -2) * u, 24 * u)


## The rocket standing on `base` (its engine), pointing up before `rot`.
static func rocket(ci: CanvasItem, base: Vector2, h: float, flame: float = 0.0, rot: float = 0.0) -> void:
	var u := h / 100.0
	var lw := 3.6 * u
	var xf := Transform2D(rot, Vector2.ONE * u, 0.0, base)
	if flame > 0.0:
		poly(ci, xf * smooth(PackedVector2Array([Vector2(-10, -12), Vector2(10, -12), Vector2(12, 4 + flame * 6), Vector2(0, 8 + flame * 34), Vector2(-12, 4 + flame * 6)]), 4), Color("#FF7A2F"), lw * 0.8)
		poly(ci, xf * smooth(PackedVector2Array([Vector2(-5, -10), Vector2(5, -10), Vector2(6, 2 + flame * 3), Vector2(0, 4 + flame * 19), Vector2(-6, 2 + flame * 3)]), 4), Color("#FFE48A"), 0.0)
	for sx: float in [-1.0, 1.0]:
		poly(ci, xf * PackedVector2Array([Vector2(sx * 15, -44), Vector2(sx * 33, -18), Vector2(sx * 33, -2), Vector2(sx * 12, -13)]), Color("#E63946"), lw)
	poly(ci, xf * PackedVector2Array([Vector2(-9, -14), Vector2(9, -14), Vector2(12, -5), Vector2(-12, -5)]), Color("#5C677D"), lw)
	var hull := smooth(PackedVector2Array([Vector2(0, -101), Vector2(13, -82), Vector2(20, -54), Vector2(17, -14), Vector2(-17, -14), Vector2(-20, -54), Vector2(-13, -82)]), 6)
	poly(ci, xf * hull, Color("#FFF4E0"), lw)
	poly(ci, xf * PackedVector2Array([Vector2(-18.6, -30), Vector2(18.6, -30), Vector2(17.4, -20), Vector2(-17.4, -20)]), Color("#2EC4B6"), 0.0)
	var nose := PackedVector2Array()
	for p in hull:
		if p.y <= -76.0:
			nose.append(p)
	nose.sort()  # left to right along the tip
	poly(ci, xf * nose, Color("#E63946"), 0.0)
	outline(ci, xf * hull, LINE, lw)
	disc(ci, xf * Vector2(0, -56), 9.5 * u, Color("#8FE3F2"), lw)
	ci.draw_arc(xf * Vector2(0, -56), 6 * u, PI + rot, PI * 1.5 + rot, 8, Color(1, 1, 1, 0.9), 2.4 * u, true)


## A swirling portal; `t` turns it.
static func portal(ci: CanvasItem, c: Vector2, rx: float, ry: float, color: Color, t: float) -> void:
	poly(ci, oval(c, rx + 6, ry + 6), Color(color, 0.28), 0.0)
	poly(ci, oval(c, rx, ry), Color("#1B1238"), 4.0, color.darkened(0.35))
	for i in 3:
		var arm := PackedVector2Array()
		for k in 11:
			var q := k / 10.0
			var a := t + TAU * i / 3.0 + q * 3.4
			arm.append(c + Vector2(cos(a) * rx, sin(a) * ry) * (0.92 - q * 0.8))
		ci.draw_polyline(arm, color.lightened(0.15 * i), 4.5, true)
	ci.draw_polyline(_closed(oval(c, rx, ry)), color, 5.0, true)
	ci.draw_circle(c, minf(rx, ry) * 0.16, Color.WHITE, true, -1.0, true)


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


static func frog(ci: CanvasItem, feet: Vector2, h: float, look: float = 1.0, squash: float = 1.0) -> void:
	var u := h / 100.0
	var xf := Transform2D(0.0, Vector2(squash, 1.0 / squash) * u, 0.0, feet)
	var lw := 5.0 * u
	var green := Color("#7BC950")
	for sx: float in [-1.0, 1.0]:
		poly(ci, xf * oval(Vector2(sx * 42, -14), 24, 13), green.darkened(0.12), lw)
	poly(ci, xf * oval(Vector2(0, -36), 46, 35), green, lw)
	poly(ci, xf * oval(Vector2(0, -22), 28, 18), Color("#E4F5B8"), 0.0)
	for sx: float in [-1.0, 1.0]:
		disc(ci, xf * Vector2(sx * 22, -70), 16 * u, green, lw)
		disc(ci, xf * Vector2(sx * 22 + look * 3.0, -71), 10 * u, Color.WHITE, lw * 0.6)
		ci.draw_circle(xf * Vector2(sx * 22 + look * 6.0, -71), 5.5 * u, LINE, true, -1.0, true)
	ci.draw_arc(xf * Vector2(look * 4.0, -52), 17 * u, 0.3, PI - 0.3, 12, LINE, 5.0 * u, true)


static func flame(ci: CanvasItem, foot: Vector2, h: float, sway: float = 0.0, width: float = 3.0) -> void:
	var u := h / 100.0
	var pts := smooth(PackedVector2Array([Vector2(-22, -4), Vector2(-30, -34), Vector2(-14, -58), Vector2(sway * 14, -100), Vector2(18, -56), Vector2(30, -32), Vector2(20, -4)]), 4)
	poly(ci, Transform2D(0.0, Vector2.ONE * u, 0.0, foot) * pts, Color("#FF7A2F"), width)
	var core := smooth(PackedVector2Array([Vector2(-11, -5), Vector2(-14, -26), Vector2(sway * 6, -56), Vector2(14, -24), Vector2(10, -5)]), 4)
	poly(ci, Transform2D(0.0, Vector2.ONE * u, 0.0, foot) * core, Color("#FFE48A"), 0.0)


static func mushroom(ci: CanvasItem, foot: Vector2, h: float, cap: Color = Color("#E84855")) -> void:
	var u := h / 100.0
	var lw := 4.0 * u
	poly(ci, Transform2D(0.0, Vector2.ONE * u, 0.0, foot) * smooth(PackedVector2Array([Vector2(-13, 0), Vector2(-10, -50), Vector2(10, -50), Vector2(13, 0)]), 4), Color("#FFF1D6"), lw)
	var top := arc(foot + Vector2(0, -46) * u, 44 * u, 50 * u, PI, TAU, 18)
	poly(ci, top, cap, lw)
	for d: Vector3 in [Vector3(-18, -66, 8), Vector3(10, -76, 9), Vector3(26, -56, 5)]:
		ci.draw_circle(foot + Vector2(d.x, d.y) * u, d.z * u, Color("#FFF4E0"), true, -1.0, true)


static func crystal(ci: CanvasItem, foot: Vector2, h: float, color: Color = Color("#BFE9FF"), width: float = 3.4) -> void:
	var u := h / 100.0
	var P := func(list: Array) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for p: Vector2 in list:
			pts.append(foot + p * u)
		return pts
	var whole: PackedVector2Array = P.call([Vector2(-22, 0), Vector2(-28, -62), Vector2(-4, -100), Vector2(24, -68), Vector2(20, 0)])
	poly(ci, whole, color, width)
	ci.draw_colored_polygon(P.call([Vector2(-22, 0), Vector2(-28, -62), Vector2(-4, -100), Vector2(-6, -56), Vector2(-5, 0)]), color.lightened(0.45))
	ci.draw_colored_polygon(P.call([Vector2(8, 0), Vector2(8, -60), Vector2(-4, -100), Vector2(24, -68), Vector2(20, 0)]), color.darkened(0.16))
	outline(ci, whole, LINE, width)
