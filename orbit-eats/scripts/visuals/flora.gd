class_name Flora
extends RefCounted
## Plants and other natural bits, drawn into a PropKit: mushrooms, palms,
## round trees, reeds, lily pads, shells. Each takes the kit first, so
## several can go into one mesh.

const CREAM := Color("#FFF3DE")


static func _p(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


## `s` is the radius of the cap; it stands about 2.4 s tall. `lean` bends the
## stem sideways, `turn` picks which way.
static func mushroom(k: PropKit, foot: Vector3, s: float, cap: Color, lean: float = 0.2, turn: float = 0.0, tall: float = 1.5,
		spots: Color = Color("#FFF8EA"), glow: float = 0.0) -> void:
	var had := k.detail
	if s < 0.4:
		k.detail = minf(had, 0.6)   # little ones don't need to be so finely round
	k.push(foot, Vector3(0, turn, 0), Vector3.ONE * s)
	var top := Vector3(lean, tall, 0)
	k.tube(PackedVector3Array([Vector3(0, -0.05, 0), Vector3(-lean * 0.15, tall * 0.45, 0), top]), 0.34, CREAM, 0.0, 0.24)
	k.push(top, Vector3(0, 0, -lean * 0.5))
	k.lathe(_p([0, -0.1, 0.55, -0.12, 0.9, -0.07, 1.0, 0.06, 0.97, 0.24, 0.8, 0.5, 0.5, 0.7, 0, 0.78]), Vector3.ZERO, cap, glow)
	k.lathe(_p([0, -0.135, 0.5, -0.15, 0.8, -0.1]), Vector3.ZERO, CREAM.darkened(0.12))
	if spots.a > 0.0:
		k.ball(0.17, Vector3(0, 0.75, 0), spots, Vector3(1, 0.35, 1), glow)
		for i in 5:
			var a := TAU * i / 5.0 + 0.4
			var up := 0.42 if i % 2 == 0 else 0.3
			var r := 0.78 if i % 2 == 0 else 0.93
			k.ball(0.12 + 0.03 * (i % 2), Vector3(cos(a) * r * 0.97, up, sin(a) * r * 0.97), spots, Vector3(1, 0.75, 1), glow)
	k.pop()
	k.pop()
	k.detail = had


## A coconut palm, `h` metres to the crown, bending `lean` metres over.
static func palm(k: PropKit, foot: Vector3, h: float, lean: float = 0.6, turn: float = 0.0, green: Color = Color("#3FA65A"), fronds: int = 9) -> void:
	k.push(foot, Vector3(0, turn, 0))
	var trunk := Color("#A9774A")
	var pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(lean * 0.12, h * 0.33, 0), Vector3(lean * 0.45, h * 0.7, 0), Vector3(lean, h, 0)])
	k.tube(pts, 0.17, trunk, 0.0, 0.1)
	k.lathe(_p([0, 0, 0.27, 0, 0.24, 0.1, 0.17, 0.24, 0, 0.26]), Vector3.ZERO, trunk.darkened(0.08))
	for i in 6:   # rings of old leaf scars
		var f := (i + 1) / 7.0
		var at := _along(pts, f)
		k.torus(lerpf(0.168, 0.11, f), 0.018, at, trunk.darkened(0.18), 0.0, Vector3(0, 0, -lean / h * (0.4 + f)))
	var crown := Vector3(lean, h, 0)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		k.ball(0.11, crown + Vector3(cos(a) * 0.14, -0.1, sin(a) * 0.14), Color("#7A4E2D"))
	for i in fronds:
		var up := i % 2 == 0
		var a := TAU * i / fronds
		k.leaf(1.35 if up else 1.15, 0.42, 1.5 if up else 1.9, crown + Vector3(0, 0.04, 0), Vector3(-0.55 if up else -0.05, a, 0), green, green.lightened(0.24), 0.3, 7, 0.9)
	k.ball(0.13, crown + Vector3(0, 0.03, 0), green.darkened(0.1))
	k.pop()


## The point a share `f` of the way along a smooth path.
static func _along(p: PackedVector3Array, f: float) -> Vector3:
	var x := f * (p.size() - 1)
	var i := mini(int(x), p.size() - 2)
	return p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], x - i)


## A cartoon tree: a short trunk under a cloud of leaves, `h` metres tall.
static func tree(k: PropKit, foot: Vector3, h: float, leaves: Color, turn: float = 0.0, bark: Color = Color("#8A5A3C")) -> void:
	k.push(foot, Vector3(0, turn, 0), Vector3.ONE * h)
	k.lathe(_p([0, 0, 0.12, 0, 0.085, 0.06, 0.06, 0.16, 0.055, 0.42, 0, 0.42]), Vector3.ZERO, bark)
	k.tube(PackedVector3Array([Vector3(0, 0.28, 0), Vector3(0.09, 0.38, 0.03), Vector3(0.15, 0.5, 0.05)]), 0.03, bark, 0.0, 0.02)
	k.ball(0.25, Vector3(0, 0.62, 0), leaves, Vector3(1.05, 0.95, 1.05))
	k.ball(0.17, Vector3(0.2, 0.52, 0.06), leaves.darkened(0.06))
	k.ball(0.16, Vector3(-0.2, 0.54, 0.05), leaves.darkened(0.03))
	k.ball(0.16, Vector3(0.02, 0.51, 0.2), leaves.lightened(0.05))
	k.ball(0.16, Vector3(-0.03, 0.53, -0.19), leaves.darkened(0.08))
	k.ball(0.17, Vector3(0.07, 0.81, 0.03), leaves.lightened(0.1))
	k.pop()


## A clump of grass or fern blades.
static func tuft(k: PropKit, foot: Vector3, s: float, green: Color, blades: int = 7, turn: float = 0.0) -> void:
	for i in blades:
		var a := turn + TAU * i / blades
		var tall := 1.0 if i % 2 == 0 else 0.75
		k.leaf(s * tall, s * 0.26, 0.9, foot, Vector3(-1.15 if i % 2 == 0 else -0.8, a, 0), green, green.lightened(0.22), 0.25)


## A frilly fern: arching fronds from one root.
static func fern(k: PropKit, foot: Vector3, s: float, green: Color, fronds: int = 8, turn: float = 0.0) -> void:
	for i in fronds:
		var a := turn + TAU * i / fronds
		var up := i % 2 == 0
		k.leaf(s * (1.0 if up else 0.8), s * 0.32, 1.5, foot, Vector3(-1.0 if up else -0.55, a, 0), green, green.lightened(0.2), 0.3, 8, 0.8)


## Reeds and bulrushes round `foot`.
static func reeds(k: PropKit, foot: Vector3, h: float, count: int = 4, turn: float = 0.0) -> void:
	for i in count:
		var a := turn + TAU * i / count
		var way := Vector3(cos(a), 0, sin(a))
		var tall := h * (1.0 - 0.13 * (i % 3))
		var tip := foot + way * 0.14 + Vector3.UP * tall
		k.tube(PackedVector3Array([foot + way * 0.05, foot + way * 0.07 + Vector3.UP * tall * 0.5, tip]), 0.02, Color("#6E8B3D"), 0.0, 0.013)
		if i % 3 != 2:
			k.cyl(0.05, 0.045, 0.24, tip - Vector3.UP * 0.12, Color("#7A4A28"), 0.0, Vector3.ZERO, 0.02)
			k.cyl(0.01, 0.004, 0.1, tip + Vector3.UP * 0.04, Color("#6E8B3D"))
		k.leaf(tall * 0.7, 0.07, 0.8, foot + way * 0.04, Vector3(-1.25, a + 0.7, 0), Color("#5F8F3A"), Color("#A5C95A"), 0.2)


## A lily pad with its notch, flat on the water.
static func lily(k: PropKit, at: Vector3, r: float, turn: float, flower: Color = Color(0, 0, 0, 0)) -> void:
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in 17:
		pts.append(Vector2.from_angle(lerpf(0.3, TAU - 0.3, i / 16.0)) * r)
	k.plate(pts, 0.025, at, Color("#6FBF3F"), 0.008, 0.0, Vector3(-PI * 0.5, turn, 0))
	if flower.a > 0.0:
		var c := at + Vector3(cos(turn), 0, -sin(turn)) * -r * 0.3
		for i in 7:
			k.leaf(r * 0.62, r * 0.32, -0.5, c + Vector3(0, 0.02, 0), Vector3(-0.55, TAU * i / 7.0, 0), flower, flower.lightened(0.5), 0.3)
		k.ball(r * 0.17, c + Vector3(0, 0.06, 0), Color("#FFD23F"), Vector3(1, 0.7, 1))


## A five-armed starfish, `r` across the arms' half, lying flat.
static func starfish(k: PropKit, at: Vector3, r: float, color: Color, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.ball(r * 0.42, Vector3(0, r * 0.08, 0), color, Vector3(1, 0.45, 1))
	for i in 5:
		var a := TAU * i / 5.0
		var way := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([way * r * 0.2 + Vector3.UP * r * 0.1, way * r * 0.62 + Vector3.UP * r * 0.1, way.rotated(Vector3.UP, 0.12) * r + Vector3.UP * r * 0.05]), r * 0.24, color, 0.0, r * 0.09)
		for j in 2:
			k.ball(r * 0.06, way * r * (0.38 + 0.26 * j) + Vector3.UP * r * (0.33 - 0.07 * j), color.lightened(0.45))
	k.ball(r * 0.08, Vector3(0, r * 0.27, 0), color.lightened(0.45))
	k.pop()


## A sea rock with branching coral on it.
static func reef(k: PropKit, at: Vector3, r: float, stone: Color, coral: Color, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.rock(r, Vector3(0, r * 0.28, 0), stone, Vector3(1.3, 0.78, 1.0), int(turn * 7.0))
	k.rock(r * 0.5, Vector3(r * 0.95, r * 0.12, r * 0.45), stone.lightened(0.07), Vector3(1.1, 0.8, 1), int(turn * 5.0) + 2)
	for i in 5:
		var a := TAU * i / 5.0
		var foot := Vector3(cos(a) * r * 0.42, r * 0.9, sin(a) * r * 0.32)
		var way := Vector3(cos(a) * 0.32, 1.0, sin(a) * 0.32).normalized()
		var tall := r * (0.62 if i % 2 == 0 else 0.45)
		var bend := foot + way * tall * 0.55 + Vector3(sin(a) * 0.05, 0, 0)
		k.tube(PackedVector3Array([foot, bend, foot + way * tall]), r * 0.075, coral, 0.0, r * 0.05)
		k.ball(r * 0.085, foot + way * tall, coral.lightened(0.35))
		k.tube(PackedVector3Array([bend, bend + (way + Vector3(cos(a + 1.2), 0.3, sin(a + 1.2)) * 0.9).normalized() * tall * 0.42]), r * 0.055, coral, 0.0, r * 0.04)
		k.ball(r * 0.065, bend + (way + Vector3(cos(a + 1.2), 0.3, sin(a + 1.2)) * 0.9).normalized() * tall * 0.42, coral.lightened(0.35))
	k.pop()


## A ribbed cactus with two arms and a flower on top.
static func cactus(k: PropKit, foot: Vector3, h: float, turn: float = 0.0, green: Color = Color("#4FA45A")) -> void:
	k.push(foot, Vector3(0, turn, 0))
	var r := h * 0.15
	k.lathe(_p([0, 0, r * 0.85, 0, r, h * 0.15, r * 1.05, h * 0.55, r * 0.92, h * 0.85, r * 0.55, h * 0.97, 0, h]), Vector3.ZERO, green)
	for i in 7:
		var a := TAU * i / 7.0
		k.tube(PackedVector3Array([Vector3(cos(a) * r * 0.95, h * 0.06, sin(a) * r * 0.95), Vector3(cos(a) * r * 1.03, h * 0.55, sin(a) * r * 1.03), Vector3(cos(a) * r * 0.55, h * 0.95, sin(a) * r * 0.55)]), r * 0.12, green.lightened(0.16))
	for s in [-1.0, 1.0]:
		var y := h * (0.42 if s < 0.0 else 0.56)
		k.tube(PackedVector3Array([Vector3(s * r * 0.8, y, 0), Vector3(s * r * 2.0, y + h * 0.02, 0), Vector3(s * r * 2.35, y + h * 0.12, 0), Vector3(s * r * 2.35, y + h * 0.28, 0)]), r * 0.5, green.darkened(0.04))
		k.ball(r * 0.5, Vector3(s * r * 2.35, y + h * 0.28, 0), green.darkened(0.04))
	for i in 5:
		k.leaf(r * 0.7, r * 0.5, 0.5, Vector3(0, h * 0.985, 0), Vector3(-0.8, TAU * i / 5.0, 0), Color("#FF7EB6"), Color("#FFC2DC"), 0.3, 0, 1.4)
	k.ball(r * 0.18, Vector3(0, h + r * 0.1, 0), Color("#FFD166"))
	k.pop()


## A five-petal flower facing up (turn it with `rot`).
static func flower(k: PropKit, at: Vector3, s: float, color: Color, rot: Vector3 = Vector3.ZERO) -> void:
	var had := k.detail
	if s < 0.2:
		k.detail = minf(had, 0.6)
	k.push(at, rot)
	for i in 5:
		var a := TAU * i / 5.0
		k.ball(s * 0.52, Vector3(cos(a) * s * 0.62, 0, sin(a) * s * 0.62), color, Vector3(1, 0.34, 1))
	k.ball(s * 0.4, Vector3(0, s * 0.12, 0), Color("#FFD04A"), Vector3(1, 0.7, 1))
	k.pop()
	k.detail = had


## Strands of hanging moss, `h` metres long, from `at`.
static func moss(k: PropKit, at: Vector3, h: float, strands: int = 4, green: Color = Color("#A9BE7C"), turn: float = 0.0) -> void:
	for i in strands:
		var a := turn + TAU * i / strands
		var tall := h * (0.7 + 0.3 * float((i * 3) % 4) / 3.0)
		k.leaf(tall, 0.17, 0.15, at + Vector3(cos(a), 0, sin(a)) * 0.07, Vector3(PI * 0.5 - 0.1, a, 0), green.darkened(0.14), green.lightened(0.12), 0.25, 4, 1.4)


## A swamp cypress: a flared trunk, layered clouds of leaves, trailing moss.
static func cypress(k: PropKit, foot: Vector3, h: float, leaves: Color, turn: float = 0.0, bark: Color = Color("#8B6A4F")) -> void:
	k.push(foot, Vector3(0, turn, 0))
	k.lathe(_p([0, 0, 0.62, 0, 0.44, h * 0.08, 0.32, h * 0.2, 0.25, h * 0.6, 0.18, h * 0.9, 0, h * 0.92]), Vector3.ZERO, bark)
	for i in 6:   # buttress roots
		var a := TAU * i / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([out * 0.24 + Vector3(0, h * 0.24, 0), out * 0.5 + Vector3(0, h * 0.1, 0), out * 0.95 + Vector3(0, -0.05, 0)]), 0.17, bark.darkened(0.08 * (i % 2)), 0.0, 0.07)
	for i in 5:   # shelves of leaves, wide ones low down
		var f := i / 4.0
		var a := i * 2.4
		var r := lerpf(1.0, 0.75, f)
		var at := Vector3(cos(a) * 0.85 * (1.0 - f), h * (0.62 + f * 0.36), sin(a) * 0.85 * (1.0 - f))
		if i < 4:
			k.tube(PackedVector3Array([Vector3(0, at.y - 0.55, 0), Vector3(at.x * 0.6, at.y - 0.2, at.z * 0.6), at]), 0.1, bark, 0.0, 0.05)
		k.rock(r, at, leaves.lightened(0.07 * i), Vector3(1.35, 0.52, 1.35), i, a)
		k.rock(r * 0.62, at + Vector3(cos(a + 1.8) * 0.75, 0.22, sin(a + 1.8) * 0.75), leaves.lightened(0.05 + 0.07 * i), Vector3(1.2, 0.6, 1.2), i + 1, a)
		for j in 3:
			var b := a + j * 2.1
			moss(k, at + Vector3(cos(b) * r, -0.12, sin(b) * r), 0.85, 3, Color("#B3C489"), b)
	k.pop()


## A fan shell, standing up a little.
static func shell(k: PropKit, at: Vector3, r: float, color: Color, turn: float = 0.0) -> void:
	k.push(at, Vector3(-0.5, turn, 0))
	for i in 7:
		var a := lerpf(-1.05, 1.05, i / 6.0)
		k.tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(sin(a) * r * 0.55, cos(a) * r * 0.55, r * 0.1), Vector3(sin(a) * r, cos(a) * r, 0)]), r * 0.05, color if i % 2 == 0 else color.lightened(0.3), 0.0, r * 0.18)
	k.ball(r * 0.18, Vector3.ZERO, color.darkened(0.1))
	k.pop()
