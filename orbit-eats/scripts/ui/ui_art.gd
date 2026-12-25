class_name UiArt
extends Control
## A small cartoon picture for menus, drawn in code with Ink: gems, crates,
## the boost coin, and the little scenes on the "How to play" page. Drawn on a
## 100 x 100 board (scenes: 120 x 100) scaled to fit the control.

var kind: String = "gem"
## The colour behind a scene's rounded corners.
var mat_color: Color = Color.WHITE


static func make(k: String, sz: Vector2) -> UiArt:
	var a := UiArt.new()
	a.kind = k
	a.custom_minimum_size = sz
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return a


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


const SCENES := ["cook", "cash", "streak", "upgrade", "robots", "rocket", "gems_from", "thief"]


func _draw() -> void:
	var board := Vector2(120, 100) if kind in SCENES else Vector2(100, 100)
	var s := minf(size.x / board.x, size.y / board.y)
	draw_set_transform((size - board * s) * 0.5, 0.0, Vector2(s, s))
	if kind in SCENES:
		_scene()
		Ink.frame(self, Rect2(Vector2.ZERO, board), 14.0, mat_color, 3.2)
		return
	match kind:
		"gem":
			Ink.gem(self, Vector2(50, 50), 46, Color("#4FD8EE"), 6.0)
		"gems_small":
			_shade(Vector2(50, 88), 34)
			Ink.gem(self, Vector2(33, 62), 24)
			Ink.gem(self, Vector2(67, 64), 22, Color("#4FD8EE").lightened(0.1))
			Ink.gem(self, Vector2(50, 40), 26)
		"gems_medium":
			_shade(Vector2(50, 92), 42)
			for g: Vector3 in [Vector3(30, 40, 19), Vector3(70, 40, 19), Vector3(50, 28, 22), Vector3(42, 46, 17), Vector3(62, 47, 17)]:
				Ink.gem(self, Vector2(g.x, g.y), g.z)
			_open_box(Color("#C98B4B"), Color("#8A5A2B"))
		"gems_large":
			_shade(Vector2(50, 95), 46)
			for g: Vector3 in [Vector3(22, 40, 17), Vector3(78, 40, 17), Vector3(36, 26, 20), Vector3(65, 26, 20), Vector3(50, 14, 17), Vector3(50, 42, 20)]:
				Ink.gem(self, Vector2(g.x, g.y), g.z)
			_open_box(Color("#FFC93C"), Color("#E63946"))
			Ink.sparkle(self, Vector2(90, 16), 9, Color.WHITE, 2.0)
			Ink.sparkle(self, Vector2(10, 20), 7, Color.WHITE, 2.0)
		"stars_small":
			_shade(Vector2(50, 88), 34)
			_star(Vector2(31, 62), 23)
			_star(Vector2(69, 64), 21)
			_star(Vector2(50, 40), 27)
		"stars_medium":
			_shade(Vector2(50, 92), 42)
			for g: Vector3 in [Vector3(29, 40, 19), Vector3(71, 40, 19), Vector3(50, 27, 23), Vector3(42, 46, 17), Vector3(62, 47, 17)]:
				_star(Vector2(g.x, g.y), g.z)
			_open_box(Color("#5FA8D3"), Color("#2B5C86"), true)
		"stars_large":
			_shade(Vector2(50, 95), 46)
			for g: Vector3 in [Vector3(21, 40, 18), Vector3(79, 40, 18), Vector3(35, 26, 21), Vector3(66, 26, 21), Vector3(50, 15, 18), Vector3(50, 42, 21)]:
				_star(Vector2(g.x, g.y), g.z)
			_open_box(Color("#9B5DE5"), Color("#5B2FA0"), true)
			Ink.sparkle(self, Vector2(92, 14), 9, Color.WHITE, 2.0)
			Ink.sparkle(self, Vector2(9, 18), 7, Color.WHITE, 2.0)
		"gear_crate":
			_shade(Vector2(50, 90), 42)
			Ink.crate(self, Vector2(50, 88), 88, Color("#5FA8D3"), Color("#C9D3E6"), "gear")
		"super_crate":
			_shade(Vector2(50, 90), 42)
			for i in 8:
				var a := TAU * i / 8.0 + 0.2
				Ink.poly(self, PackedVector2Array([Vector2(50, 48), Vector2(50, 48) + Vector2(cos(a - 0.14), sin(a - 0.14)) * 52, Vector2(50, 48) + Vector2(cos(a + 0.14), sin(a + 0.14)) * 52]), Color(1, 0.85, 0.35, 0.45), 0.0)
			Ink.crate(self, Vector2(50, 88), 88, Color("#9B5DE5"), Color("#FFC93C"), "star")
		"mystery_crate":
			_shade(Vector2(50, 92), 42)
			Ink.crate(self, Vector2(50, 90), 90, Color("#7B4FBF"), Color("#FFC93C"), "?")
		"tent":
			_shade(Vector2(50, 92), 42)
			draw_line(Vector2(50, 22), Vector2(50, 6), Ink.LINE, 5.0, true)
			Ink.poly(self, PackedVector2Array([Vector2(50, 5), Vector2(74, 11), Vector2(50, 18)]), Color("#FFC93C"), 3.6)
			for i in 6:
				Ink.poly(self, PackedVector2Array([Vector2(14 + i * 12, 50), Vector2(26 + i * 12, 50), Vector2(27 + i * 11.2 - (3 - i) * 1.4, 90), Vector2(15.8 + i * 11.2 - (3 - i) * 1.4, 90)]), Color("#FFF4E0") if i % 2 == 0 else Color("#7B2CBF"), 0.0)
				Ink.poly(self, PackedVector2Array([Vector2(50, 20), Vector2(8 + i * 14 + 14, 52), Vector2(8 + i * 14, 52)]), Color("#7B2CBF") if i % 2 == 0 else Color("#FFF4E0"), 0.0)
			Ink.poly(self, PackedVector2Array([Vector2(39, 90), Vector2(50, 56), Vector2(61, 90)]), Color("#3B1A5C"), 3.6)
			Ink.outline(self, PackedVector2Array([Vector2(50, 20), Vector2(92, 52), Vector2(84, 53), Vector2(86, 90), Vector2(14, 90), Vector2(16, 53), Vector2(8, 52)]), Ink.LINE, 5.0)
			draw_line(Vector2(9, 52), Vector2(91, 52), Ink.LINE, 4.0, true)
		"boost", "boost_big":
			_shade(Vector2(48, 92), 34)
			if kind == "boost_big":
				Ink.coin(self, Vector2(28, 62), 24)
			Ink.coin(self, Vector2(50, 54), 34)
			var up := PackedVector2Array([Vector2(78, 14), Vector2(98, 38), Vector2(87, 38), Vector2(87, 62), Vector2(69, 62), Vector2(69, 38), Vector2(58, 38)])
			Ink.poly(self, up, Color("#7BC950"), 4.5)
		"video":
			_shade(Vector2(50, 90), 36)
			for sx: float in [-1.0, 1.0]:
				Ink.stroke(self, PackedVector2Array([Vector2(50, 26), Vector2(50 + sx * 16, 9)]), 3, Color("#5C677D"), 2.5)
			Ink.box(self, Rect2(12, 24, 76, 58), 13, Color("#5C677D"), 4.5)
			Ink.box(self, Rect2(20, 32, 60, 42), 7, Color("#8FE3F2"), 3.0)
			Ink.poly(self, PackedVector2Array([Vector2(42, 40), Vector2(64, 53), Vector2(42, 66)]), Color("#E63946"), 4.0)
		"no_ads":
			_shade(Vector2(50, 92), 36)
			Ink.box(self, Rect2(14, 22, 72, 56), 12, Color("#5C677D"), 4.5)
			Ink.box(self, Rect2(22, 30, 56, 40), 7, Color("#C9D3E6"), 3.0)
			Ink.text(self, Vector2(50, 50), "AD", 28, Color("#5C677D"), 0.0)
			draw_arc(Vector2(50, 50), 39, 0, TAU, 40, Ink.LINE, 15.0, true)
			Ink.stroke(self, PackedVector2Array([Vector2(24, 24), Vector2(76, 76)]), 8, Color("#E63946"), 3.6)
			draw_arc(Vector2(50, 50), 39, 0, TAU, 40, Color("#E63946"), 8.0, true)
		"wardrobe":
			_shade(Vector2(50, 92), 34)
			Ink.stroke(self, PackedVector2Array([Vector2(50, 24), Vector2(50, 15), Vector2(57, 10)]), 4, Color("#C9D3E6"), 2.5)
			var coat := PackedVector2Array([Vector2(38, 26), Vector2(62, 26), Vector2(90, 42), Vector2(80, 58), Vector2(71, 53), Vector2(74, 88), Vector2(26, 88), Vector2(29, 53), Vector2(20, 58), Vector2(10, 42)])
			Ink.poly(self, coat, Color("#E63946"), 5.0)
			Ink.poly(self, PackedVector2Array([Vector2(38, 26), Vector2(62, 26), Vector2(50, 44)]), Color("#F8EFE0"), 4.0)
			for y: float in [56.0, 70.0]:
				draw_circle(Vector2(50, y), 3.6, Color("#FFC93C"), true, -1.0, true)
		"gift":
			_shade(Vector2(50, 92), 38)
			Ink.box(self, Rect2(16, 44, 68, 44), 6, Color("#2EC4B6"), 4.5)
			Ink.box(self, Rect2(10, 32, 80, 18), 6, Color("#5FDBD0"), 4.5)
			Ink.box(self, Rect2(43, 32, 14, 56), 1, Color("#FFC93C"), 3.5)
			for sx: float in [-1.0, 1.0]:
				Ink.poly(self, Ink.oval(Vector2(50 + sx * 14, 22), 14, 8.5, sx * -0.45), Color("#FFC93C"), 4.0)
			Ink.disc(self, Vector2(50, 27), 6.5, Color("#FFE48A"), 4.0)
		"alien":
			_shade(Vector2(50, 95), 30)
			Ink.alien(self, Vector2(50, 95), 94, Color("#7BC950"))
		"chef":
			_shade(Vector2(50, 97), 28)
			Ink.chef(self, Vector2(50, 97), 92)
		"star":
			Ink.poly(self, Ink.star(Vector2(50, 53), 44, 5, 0.52), Color("#FFC93C"), 6.0)
			Ink.poly(self, Ink.star(Vector2(48, 50), 24, 5, 0.52), Color("#FFE48A"), 0.0)
		"book":
			_shade(Vector2(50, 90), 38)
			Ink.poly(self, PackedVector2Array([Vector2(50, 28), Vector2(88, 20), Vector2(88, 76), Vector2(50, 86), Vector2(12, 76), Vector2(12, 20)]), Color("#E63946"), 5.0)
			Ink.poly(self, PackedVector2Array([Vector2(50, 30), Vector2(82, 24), Vector2(82, 70), Vector2(50, 79)]), Color("#FFF4E0"), 3.0)
			Ink.poly(self, PackedVector2Array([Vector2(50, 30), Vector2(18, 24), Vector2(18, 70), Vector2(50, 79)]), Color("#FFFBF2"), 3.0)
			for y: float in [38.0, 48.0, 58.0]:
				draw_line(Vector2(26, y - 1), Vector2(43, y + 3), Color("#B8C4CC"), 3.5, true)
				draw_line(Vector2(57, y + 3), Vector2(74, y - 1), Color("#B8C4CC"), 3.5, true)
		"twist":
			_shade(Vector2(50, 92), 28)
			Ink.poly(self, PackedVector2Array([Vector2(50, 8), Vector2(92, 80), Vector2(8, 80)]), Color("#FFC93C"), 6.0)
			Ink.stroke(self, PackedVector2Array([Vector2(50, 34), Vector2(50, 54)]), 9, Ink.LINE, 0.0)
			draw_circle(Vector2(50, 68), 5.5, Ink.LINE, true, -1.0, true)


## A Star Token.
func _star(c: Vector2, r: float) -> void:
	Ink.poly(self, Ink.star(c, r, 5, 0.52), Color("#FFC93C"), 4.0)
	Ink.poly(self, Ink.star(c - Vector2(0.5, 1.0), r * 0.52, 5, 0.52), Color("#FFE48A"), 0.0)


func _shade(c: Vector2, r: float) -> void:
	Ink.poly(self, Ink.oval(c, r, r * 0.16), Color(0.17, 0.18, 0.26, 0.16), 0.0)


## The front of an open box, in front of the gems heaped in it.
func _open_box(color: Color, band: Color, star_badge: bool = false) -> void:
	Ink.box(self, Rect2(12, 54, 76, 38), 6, color, 4.5)
	draw_rect(Rect2(15, 82, 70, 7), color.darkened(0.14))
	Ink.box(self, Rect2(8, 48, 84, 13), 5, color.lightened(0.18), 4.5)
	for x: float in [22.0, 68.0]:
		Ink.box(self, Rect2(x, 48, 10, 44), 1.5, band, 3.2)
	Ink.disc(self, Vector2(50, 72), 9, Color("#FFF4E0"), 3.4)
	if star_badge:
		Ink.poly(self, Ink.star(Vector2(50, 72.5), 7.0, 5, 0.52), Color("#FFC93C"), 1.6)
	else:
		Ink.gem(self, Vector2(50, 72.5), 6, Color("#4FD8EE"), 1.6)


# --- "How to play" scenes --------------------------------------------------------

func _scene() -> void:
	var full := Rect2(0, 0, 120, 100)
	match kind:
		"cook":
			_room(Color("#8AD6CB"), Color("#C9EFE8"), Color("#F2C583"))
			Ink.stall(self, Vector2(34, 86), 48, Color("#E63946"))
			Ink.chef(self, Vector2(84, 91), 64, 0.8, 1.0, 0.0, "burger")
		"cash":
			_room(Color("#F6C177"), Color("#FCE3B4"), Color("#C98B4B"))
			Ink.box(self, Rect2(4, 58, 60, 30), 5, Color("#2EC4B6"), 3.0)
			Ink.box(self, Rect2(0, 50, 68, 11), 4, Color("#FFF4E0"), 3.0)
			for c: Vector3 in [Vector3(20, 41, 9), Vector3(38, 41, 9), Vector3(29, 28, 9)]:
				Ink.coin(self, Vector2(c.x, c.y), c.z)
			Ink.chef(self, Vector2(90, 91), 64, -0.8)
		"thief":
			_room(Color("#6C5FB0"), Color("#A99BE0"), Color("#4A4F7A"))
			Ink.alien(self, Vector2(70, 90), 62, Color("#9B5DE5"), 1.0, 1.0, -0.6)
			Ink.box(self, Rect2(52, 52, 36, 11), 5, Color("#2B2D42"), 0.0)
			for sx: float in [63.0, 77.0]:
				draw_circle(Vector2(sx, 57.5), 3.8, Color.WHITE, true, -1.0, true)
				draw_circle(Vector2(sx - 1.2, 57.5), 2.0, Ink.LINE, true, -1.0, true)
			Ink.poly(self, Ink.smooth(PackedVector2Array([Vector2(24, 62), Vector2(40, 62), Vector2(50, 78), Vector2(42, 91), Vector2(20, 91), Vector2(12, 78)]), 5), Color("#C98B4B"), 3.0)
			Ink.stroke(self, PackedVector2Array([Vector2(24, 62), Vector2(40, 62)]), 3, Color("#FFF4E0"), 2.0)
			Ink.coin(self, Vector2(31, 77), 8)
		"streak":
			_room(Color("#FF9E8A"), Color("#FFD9C2"), Color("#E9A24E"))
			for i in 3:
				Ink.alien(self, Vector2(22 + i * 25, 90), 46, [Color("#7BC950"), Color("#5FA8D3"), Color("#FF8FC0")][i])
				Ink.heart(self, Vector2(22 + i * 25, 34 - i * 5), 7)
			Ink.poly(self, Ink.star(Vector2(99, 40), 19, 10, 0.78), Color("#FFC93C"), 3.0)
			Ink.text(self, Vector2(99, 40), "+25%", 11, Color.WHITE, 5.0)
		"upgrade":
			_room(Color("#8FC5F0"), Color("#D5ECFB"), Color("#E9B872"))
			Ink.stall(self, Vector2(48, 88), 62, Color("#9B5DE5"))
			Ink.poly(self, PackedVector2Array([Vector2(97, 22), Vector2(115, 44), Vector2(105, 44), Vector2(105, 74), Vector2(89, 74), Vector2(89, 44), Vector2(79, 44)]), Color("#7BC950"), 3.6)
		"robots":
			_room(Color("#C9B8F0"), Color("#EFE8FC"), Color("#A99BC9"))
			Ink.robot(self, Vector2(36, 91), 70, "burger")
			Ink.robot(self, Vector2(88, 89), 58, "", Color("#FFB703"))
		"rocket":
			Ink.blend(self, full, Color("#1D1B45"), Color("#6B4FA8"))
			for i in 14:
				var at := Vector2(fposmod(0.3 + i * 0.7548777, 1.0) * 120.0, fposmod(0.6 + i * 0.5698403, 1.0) * 70.0)
				if absf(at.x - 85.0) > 17.0 or absf(at.y - 52.0) > 9.0:   # not behind the word
					draw_circle(at, 1.0 + (i % 3) * 0.4, Color(1, 1, 1, 0.8), true, -1.0, true)
			Ink.disc(self, Vector2(98, 26), 13, Color("#FF8C6B"), 2.6)
			draw_arc(Vector2(98, 26), 8, PI * 1.05, PI * 1.6, 10, Color("#FFC2A8"), 3.0, true)
			Ink.poly(self, Ink.oval(Vector2(60, 104), 78, 22), Color("#C9CCDA"), 3.0)
			Ink.rocket(self, Vector2(50, 84), 68, 0.0)
			Ink.box(self, Rect2(76, 62, 18, 26), 5, Color("#F2F4F7"), 3.0)
			Ink.box(self, Rect2(79.5, 65.5, 11, 19), 3, Color("#2EC4B6"), 0.0)
			Ink.text(self, Vector2(85, 56), "MAX", 11, Color("#FFC93C"), 5.0)
		"gems_from":
			_room(Color("#5FC9BE"), Color("#B9EDE4"), Color("#E9B872"))
			Ink.crate(self, Vector2(40, 88), 58, Color("#E63946"), Color("#FFC93C"), "star")
			Ink.gem(self, Vector2(88, 66), 19)
			Ink.gem(self, Vector2(98, 34), 12)
			Ink.gem(self, Vector2(76, 30), 9)


func _room(wall: Color, glow: Color, ground: Color) -> void:
	Ink.blend(self, Rect2(0, 0, 120, 78), wall, glow)
	draw_rect(Rect2(0, 78, 120, 22), ground)
	draw_line(Vector2(0, 78), Vector2(120, 78), Ink.LINE, 2.6, true)
