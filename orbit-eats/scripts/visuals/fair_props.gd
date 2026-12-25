class_name FairProps
extends RefCounted
## Props for the weekend diners, drawn with PropKit: the Comet Carnival's big
## tops, Ferris wheel and carousel, the Starlight Drive-In's convertibles and
## snacks, and the Night Market's lanterns, shops and pagoda. Each function
## adds its shapes to the kit it is given, standing on `at`.

const GOLD := Color("#FFD15C")
const CREAM := Color("#FFF3E0")
const RED := Color("#F2545B")
const CHROME := Color("#C4D0E4")
const WOOD := Color("#9A6240")


static func _p(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


# --- Comet Carnival ------------------------------------------------------------------------

## A striped circus tent, `r` metres from pole to wall and `h` tall, its door
## facing +z (before `turn`).
static func big_top(k: PropKit, at: Vector3, r: float, h: float, color: Color, turn: float = 0.0) -> void:
	var stripes: Array[Color] = [color, CREAM]
	var eave := h * 0.4
	k.push(at, Vector3(0, turn, 0))
	k.rough = 0.85
	k.gores(_p([r * 0.98, 0, r, eave]), 16, Vector3.ZERO, stripes)
	k.gores(_p([r * 1.13, eave - 0.03, r * 1.15, eave + 0.03, r * 0.8, eave + h * 0.14, r * 0.48, eave + h * 0.3, r * 0.2, eave + h * 0.47, r * 0.05, h * 0.99, 0, h]), 16, Vector3.ZERO, stripes)
	for j in 32:   # the scalloped edge, two to a stripe
		var b := TAU * (j + 0.5) / 32.0
		k.plate(PropKit.circle(r * 0.115, 14), 0.06, Vector3(cos(b) * r * 1.14, eave, -sin(b) * r * 1.14), stripes[(j / 2 + 1) % 2], 0.02, 0.0, Vector3(0, b + PI * 0.5, 0))
	k.torus(r * 1.15, 0.045, Vector3(0, eave + 0.04, 0), GOLD)
	# The door: a dark arch with its curtains tied back.
	var w := r * 0.3
	var t := eave * 0.9
	k.plate(_p([-w, 0, w, 0, w, t * 0.55, w * 0.6, t * 0.86, 0, t, -w * 0.6, t * 0.86, -w, t * 0.55]), 0.06, Vector3(0, 0, r * 0.985), Color("#2B1B3D"), 0.02)
	for s: float in [-1.0, 1.0]:
		k.plate(_p([s * w * 1.12, 0.02, s * w * 0.72, 0.02, s * w * 0.62, t * 0.42, s * w * 0.12, t * 0.98, s * w * 0.68, t * 0.9, s * w * 1.12, t * 0.56]), 0.07, Vector3(0, 0, r * 0.985 + 0.05), color.darkened(0.16), 0.025)
		k.ball(r * 0.04, Vector3(s * w * 0.84, t * 0.42, r * 0.985 + 0.1), GOLD)
	k.cyl(0.045, 0.035, h * 0.2, Vector3(0, h * 1.08, 0), CREAM)
	k.ball(0.08, Vector3(0, h * 1.19, 0), GOLD)
	k.push(Vector3(0, h * 1.17, 0), Vector3(0, -turn, 0))
	k.plate(_p([0.03, 0, 0.62, -0.17, 0.03, -0.34]), 0.03, Vector3.ZERO, GOLD if color != GOLD else RED, 0.01)
	k.pop()
	k.pop()


## The turning part of a Ferris wheel, facing +z.
static func wheel(k: PropKit, r: float, cars: int, rim: Color, spoke: Color) -> void:
	k.rough = 0.4
	for z: float in [-0.32, 0.32]:
		k.torus(r, 0.065, Vector3(0, 0, z), rim, 0.12, Vector3(PI * 0.5, 0, 0))
		k.torus(r * 0.55, 0.035, Vector3(0, 0, z), GOLD, 0.0, Vector3(PI * 0.5, 0, 0))
		for i in cars:
			var way := Vector3(cos(TAU * i / cars), sin(TAU * i / cars), 0)
			k.tube(PackedVector3Array([way * 0.2 + Vector3(0, 0, z), way * r + Vector3(0, 0, z)]), 0.034, spoke, 0.0, -1.0, true)
	for i in cars:
		k.cyl(0.045, 0.045, 0.7, Vector3(cos(TAU * i / cars), sin(TAU * i / cars), 0) * r, GOLD, 0.0, Vector3(PI * 0.5, 0, 0))
	k.cyl(0.3, 0.3, 0.9, Vector3.ZERO, rim, 0.0, Vector3(PI * 0.5, 0, 0), 0.06)
	k.plate(PropKit.star(5, 0.58, 0.28), 0.1, Vector3(0, 0, 0.5), GOLD, 0.03, 0.3)


## The wheel's legs and boarding deck; the hub sits `hub` metres up.
static func wheel_stand(k: PropKit, hub: float, spread: float, paint: Color) -> void:
	k.rough = 0.5
	k.box(Vector3(spread * 2.3, 0.24, 2.2), Vector3(0, 0.12, 0), Color("#7B4BB8"), 0.09)
	k.box(Vector3(spread * 2.34, 0.07, 2.24), Vector3(0, 0.17, 0), GOLD, 0.03)
	for z: float in [-0.66, 0.66]:
		for s: float in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(0, hub, z), Vector3(s * spread, 0.2, z * 1.3)]), 0.085, paint, 0.0, 0.12, true)
			k.lathe(_p([0, 0, 0.24, 0, 0.2, 0.12, 0, 0.14]), Vector3(s * spread, 0.22, z * 1.3), GOLD)
		k.tube(PackedVector3Array([Vector3(-spread * 0.52, hub * 0.5, z * 1.15), Vector3(spread * 0.52, hub * 0.5, z * 1.15)]), 0.055, paint, 0.0, -1.0, true)
		k.ball(0.17, Vector3(0, hub, z * 1.05), GOLD)


## A round Ferris-wheel car, hanging from the origin.
static func gondola(k: PropKit, color: Color) -> void:
	k.rough = 0.4
	k.gores(_p([0.4, -0.22, 0.41, -0.18, 0.28, -0.08, 0, 0.02]), 10, Vector3.ZERO, [color, CREAM])
	k.ball(0.06, Vector3(0, 0.04, 0), GOLD)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		k.cyl(0.018, 0.018, 0.4, Vector3(cos(a) * 0.32, -0.4, sin(a) * 0.32), GOLD)
	k.lathe(_p([0, -0.9, 0.24, -0.9, 0.35, -0.8, 0.39, -0.56, 0.35, -0.55, 0.32, -0.66, 0, -0.66]), Vector3.ZERO, color)
	k.torus(0.37, 0.028, Vector3(0, -0.56, 0), GOLD)


## The carousel's fixed base and fence, `r` metres round.
static func carousel_base(k: PropKit, r: float) -> void:
	k.rough = 0.5
	k.lathe(_p([0, 0, r + 0.04, 0, r + 0.06, 0.05, r + 0.02, 0.14, r - 0.1, 0.17, 0, 0.17]), Vector3.ZERO, Color("#7B4BB8"))
	k.torus(r + 0.03, 0.035, Vector3(0, 0.1, 0), GOLD)
	for i in 14:
		var a := TAU * i / 14.0
		var at := Vector3(cos(a) * (r - 0.03), 0, sin(a) * (r - 0.03))
		k.lathe(_p([0, 0.14, 0.05, 0.14, 0.03, 0.22, 0.024, 0.62, 0, 0.62]), at, GOLD)
		k.ball(0.045, at + Vector3(0, 0.66, 0), GOLD.lightened(0.2))
	k.torus(r - 0.03, 0.026, Vector3(0, 0.58, 0), CREAM)
	k.torus(r - 0.03, 0.018, Vector3(0, 0.38, 0), CREAM)


## Everything on it that turns, except the horses.
static func carousel_top(k: PropKit, r: float, horses: int, ride: float) -> void:
	k.rough = 0.5
	var deck: Array[Color] = [Color("#FFE3EC"), Color("#FFC2D6")]
	k.gores(_p([r - 0.18, 0.2, r - 0.2, 0.27, 0, 0.28]), 16, Vector3.ZERO, deck)
	# The mirrored middle.
	k.lathe(_p([0, 0.27, 0.44, 0.27, 0.42, 0.42, 0.36, 0.46, 0.36, 0.5]), Vector3.ZERO, GOLD)
	k.gores(_p([0.34, 0.48, 0.34, 2.1, 0.46, 2.4]), 10, Vector3.ZERO, [Color("#9BDDF2"), Color("#FF9CC2")], Vector3.ZERO, 0.12)
	k.torus(0.36, 0.035, Vector3(0, 1.3, 0), GOLD)
	k.torus(0.4, 0.04, Vector3(0, 2.2, 0), GOLD)
	for i in horses:
		var a := TAU * i / horses
		k.cane(0.028, 2.3, Vector3(cos(a) * ride, 1.42, sin(a) * ride), [GOLD, CREAM], 7.0, Vector3.ZERO, 4)
	# The canopy with its scalloped, gilded edge.
	var stripes: Array[Color] = [RED, CREAM]
	k.rough = 0.8
	k.gores(_p([r + 0.06, 2.5, r * 0.74, 2.74, r * 0.4, 2.95, r * 0.14, 3.24, 0, 3.32]), 16, Vector3.ZERO, stripes)
	for j in 32:
		var b := TAU * (j + 0.5) / 32.0
		k.plate(PropKit.circle(r * 0.112, 14), 0.05, Vector3(cos(b) * (r + 0.03), 2.46, -sin(b) * (r + 0.03)), stripes[(j / 2 + 1) % 2], 0.018, 0.0, Vector3(0, b + PI * 0.5, 0))
	k.rough = 0.4
	k.torus(r + 0.06, 0.05, Vector3(0, 2.52, 0), GOLD)
	k.lathe(_p([0, 3.26, 0.16, 3.26, 0.08, 3.36, 0.12, 3.46, 0, 3.58]), Vector3.ZERO, GOLD, 0.1)
	k.plate(PropKit.star(5, 0.2, 0.095), 0.07, Vector3(0, 3.72, 0), GOLD, 0.02, 0.4)


## A galloping carousel horse facing +z; the origin is the middle of its body.
static func horse(k: PropKit, coat: Color, mane: Color, saddle: Color) -> void:
	k.rough = 0.45
	k.ball(0.15, Vector3.ZERO, coat, Vector3(0.92, 1.0, 1.7))
	k.ball(0.14, Vector3(0, 0.03, -0.17), coat)
	k.tube(PackedVector3Array([Vector3(0, 0.03, 0.14), Vector3(0, 0.2, 0.26), Vector3(0, 0.37, 0.3)]), 0.105, coat, 0.0, 0.07)
	k.ball(0.078, Vector3(0, 0.395, 0.345), coat, Vector3(0.88, 0.95, 1.25), 0.0, Vector3(0.6, 0, 0))
	k.ball(0.056, Vector3(0, 0.335, 0.45), coat.lightened(0.35), Vector3(0.9, 0.88, 1.2), 0.0, Vector3(0.6, 0, 0))
	for s: float in [-1.0, 1.0]:
		k.lathe(_p([0, 0, 0.024, 0, 0.018, 0.05, 0, 0.09]), Vector3(s * 0.038, 0.45, 0.31), coat, 0.0, Vector3(-0.2, 0, -s * 0.25))
		k.ball(0.015, Vector3(s * 0.062, 0.405, 0.385), Color("#2B1B3D"))
		k.tube(PackedVector3Array([Vector3(s * 0.075, -0.05, 0.17), Vector3(s * 0.08, -0.15, 0.29), Vector3(s * 0.08, -0.29, 0.23)]), 0.042, coat, 0.0, 0.028)
		k.tube(PackedVector3Array([Vector3(s * 0.08, -0.05, -0.2), Vector3(s * 0.085, -0.2, -0.21), Vector3(s * 0.085, -0.31, -0.34)]), 0.046, coat, 0.0, 0.028)
		k.cyl(0.04, 0.03, 0.055, Vector3(s * 0.08, -0.31, 0.215), GOLD)
		k.cyl(0.04, 0.03, 0.055, Vector3(s * 0.085, -0.335, -0.36), GOLD)
	for i in 6:
		k.ball(0.052, Vector3(0, 0.46, 0.27).lerp(Vector3(0, 0.12, 0.06), i / 5.0), mane, Vector3(0.7, 1.05, 1.1))
	k.ball(0.04, Vector3(0, 0.46, 0.35), mane, Vector3(0.8, 0.8, 1.3))
	k.tube(PackedVector3Array([Vector3(0, 0.08, -0.29), Vector3(0, 0.12, -0.41), Vector3(0, -0.02, -0.48), Vector3(0, -0.17, -0.45)]), 0.05, mane, 0.0, 0.015)
	k.ball(0.157, Vector3(0, 0.015, -0.01), saddle, Vector3(0.99, 1.0, 0.72))
	k.ball(0.085, Vector3(0, 0.155, -0.01), saddle.darkened(0.25), Vector3(1, 0.5, 1.35))
	k.torus(0.128, 0.014, Vector3(0, 0.06, 0.17), GOLD, 0.0, Vector3(1.05, 0, 0))


## A curly street lamp with two round globes.
static func lamp(k: PropKit, at: Vector3, h: float, pole: Color, glow: Color, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.rough = 0.45
	k.lathe(_p([0, 0, 0.24, 0, 0.25, 0.08, 0.14, 0.16, 0.1, 0.34, 0.055, 0.42, 0.045, h, 0, h]), Vector3.ZERO, pole)
	k.torus(0.075, 0.022, Vector3(0, 0.44, 0), GOLD)
	k.torus(0.07, 0.022, Vector3(0, h - 0.42, 0), GOLD)
	for s: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(0, h - 0.4, 0), Vector3(s * 0.26, h - 0.3, 0), Vector3(s * 0.4, h - 0.12, 0), Vector3(s * 0.4, h + 0.02, 0)]), 0.03, pole)
		k.cyl(0.09, 0.07, 0.06, Vector3(s * 0.4, h + 0.03, 0), GOLD)
		k.ball(0.17, Vector3(s * 0.4, h + 0.2, 0), glow, Vector3.ONE, 0.85)
	k.ball(0.07, Vector3(0, h + 0.03, 0), GOLD)
	k.pop()


## A bunch of balloons tied to a weight.
static func balloons(k: PropKit, at: Vector3, colors: Array[Color], count: int = 7, s: float = 1.0) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * s)
	k.rough = 0.25
	k.lathe(_p([0, 0, 0.16, 0, 0.17, 0.08, 0.1, 0.2, 0, 0.22]), Vector3.ZERO, GOLD)
	for i in count:
		var a := TAU * i * 0.382
		var out := 0.2 + 0.32 * sqrt(float(i) / count)
		var top := Vector3(cos(a) * out, 1.9 - 0.32 * float(i) / count + 0.16 * (i % 2), sin(a) * out)
		k.tube(PackedVector3Array([Vector3(0, 0.2, 0), Vector3(top.x * 0.35, 1.0, top.z * 0.35), top - Vector3(0, 0.26, 0)]), 0.008, CREAM)
		k.ball(0.22, top, colors[i % colors.size()], Vector3(1, 1.16, 1), 0.08)
		k.lathe(_p([0, -0.05, 0.035, -0.05, 0, 0]), top - Vector3(0, 0.24, 0), colors[i % colors.size()].darkened(0.15))
	k.pop()


## A red popcorn wagon with a glass case, facing +z.
static func popcorn_cart(k: PropKit, at: Vector3, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.rough = 0.45
	k.box(Vector3(1.3, 0.56, 0.8), Vector3(0, 0.74, 0), RED, 0.07)
	k.box(Vector3(1.38, 0.08, 0.88), Vector3(0, 1.04, 0), GOLD, 0.03)
	k.box(Vector3(1.0, 0.3, 0.05), Vector3(0, 0.74, 0.4), CREAM, 0.02)
	k.plate(PropKit.star(5, 0.13, 0.06), 0.05, Vector3(0, 0.74, 0.44), RED, 0.015)
	for i in 16:   # popcorn heaped behind the glass
		k.ball(0.12, Vector3(((i * 5) % 7 - 3) * 0.14, 1.16 + 0.07 * (i % 3), ((i * 3) % 5 - 2) * 0.12), Color("#FFF1BE") if i % 3 else Color("#FFE08A"), Vector3(1.1, 0.9, 1), 0.12)
	for x: float in [-0.58, 0.58]:
		for z: float in [-0.34, 0.34]:
			k.cyl(0.028, 0.028, 0.9, Vector3(x, 1.5, z), GOLD)
	k.box(Vector3(1.14, 0.8, 0.66), Vector3(0, 1.48, 0), Color(0.82, 0.95, 1.0, 0.2), 0.03)
	k.awning(1.5, 0.62, 0.2, 0.13, Vector3(0, 2.16, 0), [RED, CREAM], 8, Vector3(0, PI, 0))
	k.awning(1.5, 0.62, 0.2, 0.13, Vector3(0, 2.16, 0), [RED, CREAM], 8)
	k.tube(PackedVector3Array([Vector3(-0.76, 2.17, 0), Vector3(0.76, 2.17, 0)]), 0.04, GOLD, 0.0, -1.0, true)
	for s: float in [-1.0, 1.0]:   # spoked wheels
		for z: float in [-0.46, 0.46]:
			k.torus(0.32, 0.04, Vector3(s * 0.42, 0.34, z), Color("#5B3A8C"), 0.0, Vector3(PI * 0.5, 0, 0))
			for i in 4:
				k.box(Vector3(0.6, 0.035, 0.03), Vector3(s * 0.42, 0.34, z), GOLD, 0.01, 0.0, Vector3(0, 0, PI * i / 4.0))
			k.ball(0.06, Vector3(s * 0.42, 0.34, z), GOLD, Vector3(1, 1, 0.8))
	k.pop()


# --- Starlight Drive-In -----------------------------------------------------------------------

## A 1950s convertible, 1.3 wide and 2.5 long, its nose towards -z.
static func car(k: PropKit, at: Vector3, color: Color, turn: float = 0.0, s: float = 1.0) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.rough = 0.25
	var side := Vector3(0, PI * 0.5, 0)   # outlines are drawn nose first: x forward, y up
	k.plate(_p([-1.13, 0.24, -1.02, 0.22, -0.95, 0.4, -0.75, 0.5, -0.55, 0.4, -0.48, 0.22, 0.48, 0.22, 0.55, 0.4, 0.75, 0.5, 0.95, 0.4, 1.02, 0.22, 1.14, 0.25,
		1.22, 0.4, 1.2, 0.56, 1.08, 0.66, 0.7, 0.72, 0.36, 0.74, -0.5, 0.72, -1.0, 0.73, -1.2, 0.68, -1.24, 0.5, -1.2, 0.34]), 1.18, Vector3.ZERO, color, 0.09, 0.0, side)
	k.ball(0.5, Vector3(0, 0.69, -0.74), color, Vector3(0.86, 0.2, 0.92))        # the bonnet's bulge
	k.box(Vector3(0.06, 0.05, 0.62), Vector3(0, 0.79, -0.78), CHROME, 0.02)
	for x: float in [-1.0, 1.0]:
		# Tail fins with rocket lights.
		k.plate(_p([-0.42, 0.66, -0.8, 0.8, -1.3, 0.96, -1.22, 0.66]), 0.09, Vector3(x * 0.54, 0, 0), color, 0.03, 0.0, side)
		k.lathe(_p([0, 0, 0.075, 0, 0.065, 0.1, 0, 0.2]), Vector3(x * 0.54, 0.72, 1.2), Color("#FF3D4A"), 0.75, Vector3(PI * 0.5, 0, 0))
		k.torus(0.075, 0.018, Vector3(x * 0.54, 0.72, 1.215), CHROME, 0.0, Vector3(PI * 0.5, 0, 0))
		# Headlights.
		k.ball(0.115, Vector3(x * 0.42, 0.56, -1.17), Color("#FFF6D0"), Vector3(1, 1, 0.55), 0.8)
		k.torus(0.115, 0.022, Vector3(x * 0.42, 0.56, -1.19), CHROME, 0.0, Vector3(PI * 0.5, 0, 0))
		# A cream flash down the side.
		k.plate(_p([0.95, 0.6, 0.3, 0.62, -1.05, 0.58, -1.05, 0.46, 0.2, 0.52]), 0.03, Vector3(x * 0.592, 0, 0), CREAM, 0.012, 0.0, side)
		for z: float in [-0.75, 0.75]:   # white-wall tyres
			k.cyl(0.225, 0.225, 0.17, Vector3(x * 0.53, 0.225, z), Color("#2A2740"), 0.0, Vector3(0, 0, PI * 0.5), 0.045)
			k.cyl(0.155, 0.155, 0.18, Vector3(x * 0.53, 0.225, z), CREAM, 0.0, Vector3(0, 0, PI * 0.5), 0.01)
			k.ball(0.1, Vector3(x * 0.62, 0.225, z), CHROME, Vector3(0.3, 1, 1))
	# Bumpers.
	for z: float in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(-0.58, 0.3, z * 1.08), Vector3(-0.5, 0.3, z * 1.27), Vector3(0, 0.3, z * 1.31), Vector3(0.5, 0.3, z * 1.27), Vector3(0.58, 0.3, z * 1.08)]), 0.05, CHROME)
	k.box(Vector3(0.36, 0.13, 0.03), Vector3(0, 0.46, 1.245), CREAM, 0.012)
	k.box(Vector3(0.62, 0.14, 0.05), Vector3(0, 0.47, -1.21), Color("#6F7C99"), 0.02)
	# Two padded benches in an open cabin.
	k.rough = 0.7
	k.box(Vector3(0.96, 0.08, 1.16), Vector3(0, 0.71, 0.13), CREAM.darkened(0.32), 0.03)
	for z: float in [0.08, 0.56]:
		k.box(Vector3(0.92, 0.14, 0.34), Vector3(0, 0.78, z - 0.14), CREAM, 0.055)
		k.box(Vector3(0.94, 0.36, 0.14), Vector3(0, 0.9, z + 0.06), CREAM, 0.06, 0.0, Vector3(0.14, 0, 0))
		k.box(Vector3(0.96, 0.07, 0.16), Vector3(0, 1.06, z + 0.085), color.lightened(0.25), 0.03, 0.0, Vector3(0.14, 0, 0))
	k.box(Vector3(0.96, 0.13, 0.13), Vector3(0, 0.8, -0.38), color.darkened(0.12), 0.05)
	k.torus(0.125, 0.018, Vector3(-0.23, 0.93, -0.24), Color("#2A2740"), 0.0, Vector3(1.05, 0, 0))
	# The windscreen.
	k.rough = 0.25
	k.tube(PackedVector3Array([Vector3(-0.53, 0.74, -0.43), Vector3(-0.49, 1.05, -0.26), Vector3(0.49, 1.05, -0.26), Vector3(0.53, 0.74, -0.43)]), 0.028, CHROME, 0.0, -1.0, true)
	k.box(Vector3(0.98, 0.34, 0.015), Vector3(0, 0.9, -0.345), Color(0.75, 0.95, 1.0, 0.32), 0.005, 0.1, Vector3(0.5, 0, 0))
	k.pop()


## A speaker on a post, standing by a parking bay.
static func speaker_post(k: PropKit, at: Vector3, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.rough = 0.4
	k.lathe(_p([0, 0, 0.17, 0, 0.17, 0.06, 0.06, 0.12, 0.04, 0.2, 0.04, 1.0, 0, 1.0]), Vector3.ZERO, Color("#8A94B8"))
	k.box(Vector3(0.3, 0.36, 0.18), Vector3(0, 1.12, 0), Color("#3DBFB2"), 0.07)
	k.plate(PropKit.circle(0.1, 18), 0.04, Vector3(0, 1.15, 0.09), CREAM, 0.012)
	k.plate(PropKit.circle(0.065, 14), 0.03, Vector3(0, 1.15, 0.11), Color("#2A2740"), 0.01)
	for x: float in [-0.07, 0.07]:
		k.ball(0.02, Vector3(x, 0.99, 0.095), GOLD)
	k.ball(0.055, Vector3(0, 1.34, 0), Color("#FF6F9F"), Vector3.ONE, 0.9)
	k.pop()


## A giant striped tub of popcorn.
static func popcorn(k: PropKit, at: Vector3, s: float) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * s)
	k.rough = 0.7
	k.gores(_p([0, 0, 0.36, 0, 0.38, 0.03, 0.53, 1.0, 0.5, 1.0, 0.48, 0.9]), 12, Vector3.ZERO, [RED, CREAM])
	k.torus(0.52, 0.025, Vector3(0, 1.0, 0), CREAM)
	k.plate(PropKit.star(5, 0.2, 0.095), 0.06, Vector3(0, 0.55, 0.45), GOLD, 0.02, 0.15, Vector3(-0.15, 0, 0))
	for i in 26:
		var a := TAU * i * 0.382
		var out := 0.44 * sqrt(float(i) / 26.0)
		var at_i := Vector3(cos(a) * out, 1.02 + 0.3 * (1.0 - out * out * 5.0), sin(a) * out)
		var tone := Color("#FFF1BE") if i % 3 else Color("#FFDF85")
		k.ball(0.105, at_i, tone, Vector3.ONE, 0.12)
		k.ball(0.07, at_i + Vector3(cos(a * 3.0) * 0.08, 0.05, sin(a * 3.0) * 0.08), tone.lightened(0.3), Vector3.ONE, 0.12)
	k.pop()


## A giant paper cup of soda with a bendy straw.
static func soda_cup(k: PropKit, at: Vector3, s: float, color: Color) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * s)
	k.rough = 0.5
	k.lathe(_p([0, 0, 0.32, 0, 0.35, 0.04, 0.46, 1.12, 0, 1.12]), Vector3.ZERO, color)
	k.lathe(_p([0.392, 0.42, 0.405, 0.44, 0.437, 0.74, 0.425, 0.76]), Vector3.ZERO, CREAM)
	k.plate(PropKit.star(5, 0.13, 0.06), 0.05, Vector3(0, 0.59, 0.43), color, 0.015, 0.0, Vector3(-0.1, 0, 0))
	k.lathe(_p([0, 1.1, 0.5, 1.1, 0.52, 1.14, 0.5, 1.19, 0.4, 1.22, 0.3, 1.32, 0, 1.35]), Vector3.ZERO, Color.WHITE)
	SceneProps.striped_tube(k, PackedVector3Array([Vector3(0.08, 1.3, 0), Vector3(0.13, 1.72, 0), Vector3(0.2, 1.82, 0), Vector3(0.45, 1.92, 0)]), 0.05, [CREAM, RED], 9)
	k.pop()


# --- Night Market -----------------------------------------------------------------------------

## A round paper lantern, `r` metres round, hanging with its middle at `at`.
static func lantern(k: PropKit, at: Vector3, r: float, color: Color, emit: float = 0.5) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * r)
	k.rough = 0.8
	k.lathe(_p([0.4, -1.0, 0.76, -0.76, 0.98, -0.34, 0.98, 0.34, 0.76, 0.76, 0.4, 1.0]), Vector3.ZERO, color, emit, Vector3.ZERO, 14)
	for y: float in [-0.5, 0.0, 0.5]:   # paper ribs
		var w := 0.93 if y != 0.0 else 1.0
		k.lathe(_p([w - 0.02, y - 0.05, w + 0.035, y, w - 0.02, y + 0.05]), Vector3.ZERO, color.darkened(0.18), emit * 0.6, Vector3.ZERO, 14)
	for y: float in [-1.0, 1.0]:
		k.lathe(_p([0, y - 0.1, 0.44, y - 0.1, 0.44, y + 0.12, 0, y + 0.12]), Vector3.ZERO, Color("#5A3040"), 0.0, Vector3.ZERO, 10)
	k.lathe(_p([0, -1.85, 0.17, -1.85, 0.05, -1.1, 0, -1.1]), Vector3.ZERO, GOLD, 0.2, Vector3.ZERO, 8)
	k.pop()


## Lanterns on a sagging cord from `a` to `b`.
static func lantern_string(k: PropKit, a: Vector3, b: Vector3, sag: float, colors: Array[Color], step: float = 1.7, r: float = 0.16) -> void:
	SceneProps._cord(k, a, b, sag, Color("#4A3350"), 0.012)
	var n := maxi(1, roundi(a.distance_to(b) / step))
	for i in n:
		var here := SceneProps._hang(a, b, sag, (i + 0.5) / n)
		k.cyl(0.008, 0.008, 0.1, here - Vector3(0, 0.05, 0), Color("#4A3350"))
		lantern(k, here - Vector3(0, 0.1 + r, 0), r * (1.0 if i % 2 else 0.86), colors[i % colors.size()])


## A little roof of round tiles, falling towards +z from its ridge at `at`.
static func tile_roof(k: PropKit, at: Vector3, width: float, depth: float, drop: float, color: Color) -> void:
	var length := Vector2(depth, drop).length()
	var had := k.detail
	k.detail = 0.6
	k.rough = 0.6
	k.push(at, Vector3(atan2(drop, depth), 0, 0))
	k.box(Vector3(width, 0.07, length), Vector3(0, 0, length * 0.5), color.darkened(0.25), 0.02)
	var n := roundi(width / 0.21)
	for i in n:
		var x := -width * 0.5 + (i + 0.5) * width / n
		k.cyl(0.062, 0.062, length + 0.05, Vector3(x, 0.05, length * 0.5 + 0.02), color.lightened(0.05 * (i % 2)), 0.0, Vector3(PI * 0.5, 0, 0), 0.012, 8)
	k.pop()
	k.cyl(0.085, 0.085, width + 0.12, at + Vector3(0, 0.07, 0), color.darkened(0.1), 0.0, Vector3(0, 0, PI * 0.5), 0.02, 10)
	for s: float in [-1.0, 1.0]:   # curled ends
		k.tube(PackedVector3Array([at + Vector3(s * width * 0.5, 0.06, 0), at + Vector3(s * (width * 0.5 + 0.14), 0.12, 0), at + Vector3(s * (width * 0.5 + 0.2), 0.3, 0)]), 0.07, color.darkened(0.1), 0.0, 0.03)
	k.detail = had


## A market shop built into a wall: lit window, goods on the counter, a
## split curtain and a tiled roof. Faces +z; `at` is the middle of its foot.
static func shop(k: PropKit, at: Vector3, w: float, accent: Color, roof: Color, goods: int) -> void:
	var wall := Color("#6A4E72")
	k.push(at)
	k.rough = 0.85
	k.box(Vector3(w - 0.02, 2.06, 0.9), Vector3(0, 1.03, -0.42), wall, 0.04)
	k.box(Vector3(w - 0.4, 0.92, 0.05), Vector3(0, 1.18, 0.05), Color("#FFC27A"), 0.015, 0.45)
	for i in 3:   # window bars
		k.box(Vector3(0.045, 0.92, 0.04), Vector3((i - 1) * (w - 0.4) * 0.25, 1.18, 0.08), WOOD.darkened(0.25), 0.01)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.15, 2.0, 0.16), Vector3(s * (w * 0.5 - 0.1), 1.0, 0.08), WOOD, 0.035)
	k.box(Vector3(w - 0.12, 0.13, 0.14), Vector3(0, 1.72, 0.09), WOOD, 0.03)
	# The counter, panelled in the shop's colour.
	k.box(Vector3(w - 0.3, 0.68, 0.24), Vector3(0, 0.35, 0.1), accent.darkened(0.28), 0.04)
	var panels := 4
	for i in panels:
		k.box(Vector3((w - 0.5) / panels - 0.08, 0.42, 0.04), Vector3((i - (panels - 1) * 0.5) * (w - 0.5) / panels, 0.34, 0.225), accent.darkened(0.08), 0.015)
	k.box(Vector3(w - 0.2, 0.08, 0.36), Vector3(0, 0.73, 0.15), WOOD.lightened(0.16), 0.03)
	for i in 5:
		_goods(k, Vector3((i - 2) * (w - 0.8) * 0.22, 0.77, 0.17), goods, i)
	# The split curtain.
	k.cyl(0.022, 0.022, w - 0.34, Vector3(0, 1.62, 0.2), WOOD.darkened(0.3), 0.0, Vector3(0, 0, PI * 0.5))
	for i in 4:
		var cw := (w - 0.44) / 4.0
		var x := (i - 1.5) * cw
		k.plate(_p([-cw * 0.46, 0, cw * 0.46, 0, cw * 0.44, -0.3, cw * 0.3, -0.36, -cw * 0.3, -0.36, -cw * 0.44, -0.3]), 0.035, Vector3(x, 1.63, 0.215), accent, 0.012)
		k.plate(PropKit.circle(0.075, 14), 0.02, Vector3(x, 1.45, 0.238), CREAM, 0.006)
	tile_roof(k, Vector3(0, 2.3, 0.0), w - 0.04, 0.66, 0.36, roof)
	k.pop()


## One thing for sale, standing at `at`: 0 noodle bowls, 1 tea jars, 2 steamed
## buns, 3 sweet dumplings, 4 pinwheels.
static func _goods(k: PropKit, at: Vector3, kind: int, i: int) -> void:
	match kind:
		0:
			k.lathe(_p([0, 0, 0.06, 0, 0.13, 0.11, 0.115, 0.115, 0, 0.09]), at, Color("#E5484D") if i % 2 else Color("#2E86AB"))
			k.ball(0.095, at + Vector3(0, 0.1, 0), Color("#FFD98A"), Vector3(1, 0.4, 1))
			k.ball(0.03, at + Vector3(0.03, 0.135, 0.03), Color("#FF8FA3"))
		1:
			var tones: Array[Color] = [Color("#7BC96F"), Color("#F2A65A"), Color("#E36397")]
			k.lathe(_p([0, 0, 0.08, 0, 0.095, 0.03, 0.09, 0.2, 0.06, 0.23, 0, 0.23]), at, tones[i % 3])
			k.lathe(_p([0, 0.22, 0.07, 0.22, 0.065, 0.26, 0, 0.29]), at, CREAM)
		2:
			k.lathe(_p([0, 0, 0.14, 0, 0.14, 0.1, 0, 0.1]), at, Color("#D9A566"))
			for j in 3:
				var a := TAU * j / 3.0 + i
				k.ball(0.062, at + Vector3(cos(a) * 0.065, 0.12, sin(a) * 0.065), CREAM, Vector3(1, 0.85, 1))
		3:
			var sweets: Array[Color] = [Color("#FF9CBD"), CREAM, Color("#A6D98A")]
			for j in 3:
				k.ball(0.055, at + Vector3(0, 0.06 + j * 0.095, 0), sweets[j])
			k.cyl(0.01, 0.01, 0.4, at + Vector3(0, 0.2, 0), WOOD)
		_:
			k.cyl(0.012, 0.012, 0.3, at + Vector3(0, 0.15, 0), CREAM)
			k.plate(PropKit.star(4, 0.13, 0.05), 0.03, at + Vector3(0, 0.32, 0.02), [Color("#FF7EB6"), Color("#5CC8E8"), GOLD][i % 3], 0.01, 0.1, Vector3(0, 0, i * 0.5))


## A round pagoda with glowing windows.
static func pagoda(k: PropKit, at: Vector3, s: float, tiers: int = 4) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * s)
	k.rough = 0.7
	k.lathe(_p([0, 0, 1.7, 0, 1.72, 0.1, 1.5, 0.26, 0, 0.26]), Vector3.ZERO, Color("#7A6A8A"))
	var y := 0.24
	for i in tiers:
		var r := 1.2 - 0.22 * i
		k.lathe(_p([0, 0, r, 0, r, 0.82, 0, 0.82]), Vector3(0, y, 0), Color("#C8323F"))
		k.torus(r, 0.04, Vector3(0, y + 0.1, 0), GOLD)
		var windows := 10 - i
		for j in windows:
			var a := TAU * j / windows + 0.31
			k.box(Vector3(0.3 - 0.02 * i, 0.4, 0.05), Vector3(cos(a) * r, y + 0.44, sin(a) * r), Color("#FFCB80"), 0.015, 0.6, Vector3(0, PI * 0.5 - a, 0))
		# A swept roof with a gilded lip.
		var e := r + 0.62 - 0.06 * i
		k.lathe(_p([r * 0.9, 0.74, e - 0.04, 0.78, e + 0.05, 0.92, e - 0.12, 0.93, r + 0.2, 1.04, r * 0.86, 1.3, 0, 1.32]), Vector3(0, y, 0), Color("#3E5C86"))
		k.torus(e + 0.03, 0.035, Vector3(0, y + 0.9, 0), GOLD)
		y += 1.2 - 0.05 * i
	k.lathe(_p([0, 0, 0.16, 0, 0.06, 0.16, 0.12, 0.28, 0.04, 0.4, 0.09, 0.52, 0, 0.95]), Vector3(0, y - 0.02, 0), GOLD, 0.15)
	k.pop()


## A town house for the skyline, its lit windows facing +z.
static func town_house(k: PropKit, at: Vector3, size: Vector3, wall: Color, roof: Color, gable: bool, rng: RandomNumberGenerator) -> void:
	k.push(at)
	k.rough = 0.9
	k.box(size, Vector3(0, size.y * 0.5, 0), wall, 0.07)
	var front := size.z * 0.5
	var rows := maxi(1, int((size.y - 0.7) / 0.95))
	var lights: Array[Color] = [Color("#FFD08A"), Color("#FFB26B"), Color("#FFA3C7")]
	for r in rows:
		for c in 3:
			var lit := rng.randf() < 0.62
			var spot := Vector3((c - 1) * size.x * 0.29, size.y - 0.75 - r * 0.95, front)
			k.box(Vector3(size.x * 0.2 + 0.08, 0.62, 0.05), spot, wall.darkened(0.3), 0.015)
			k.box(Vector3(size.x * 0.2, 0.54, 0.06), spot + Vector3(0, 0, 0.012), lights[rng.randi() % 3] if lit else wall.darkened(0.12), 0.015, 0.5 if lit else 0.0)
	if gable:
		var half := size.x * 0.5 + 0.26
		k.plate(_p([-half, 0, half, 0, half - 0.05, 0.14, 0.12, 0.92, -0.12, 0.92, -half + 0.05, 0.14]), size.z + 0.4, Vector3(0, size.y - 0.02, 0), roof, 0.05)
		k.plate(PropKit.circle(0.17, 16), 0.05, Vector3(0, size.y + 0.4, front + 0.21), Color("#FFD08A"), 0.015, 0.5)
	else:
		k.box(Vector3(size.x + 0.4, 0.2, size.z + 0.4), Vector3(0, size.y + 0.06, 0), roof, 0.06)
		tile_roof(k, Vector3(0, size.y + 0.42, front - 0.3), size.x + 0.3, 0.7, 0.3, roof)
	k.pop()
