class_name SceneProps
extends RefCounted
## Furniture and scenery shared by the planets, drawn into a PropKit: tables,
## crates, barrels, bunting, string lights, umbrellas, boats, gulls. Most take
## the kit first, so a whole corner of scenery can be one mesh.

const WOOD := Color("#BD8752")
const STEEL := Color("#C3CDDB")
const PARTY: Array[Color] = [Color("#F2545B"), Color("#FFD166"), Color("#2EC4B6"), Color("#FF8FB8")]

## Table looks: [top, edge, inlay, foot, shape, glow of the edge].
const TABLES := {
	"moon": ["#FFF6E6", "#F2545B", "#F2545B", "#C3CDDB", "round", 0.0],
	"ice": ["#F2FBFF", "#5CB8E6", "#8FD3F4", "#C3CDDB", "round", 0.0],
	"gas": ["#FFF4E2", "#F0A35E", "#F7C08A", "#C3CDDB", "round", 0.0],
	"lava": ["#FFE9D2", "#E2572B", "#F28C38", "#4B3F4A", "round", 0.0],
	"coral": ["#FFFDF6", "#2EC4B6", "#FF9E8A", "#B98753", "round", 0.0],
	"dune": ["#FFEFD0", "#1F8A9C", "#D9793B", "#B5723F", "round", 0.0],
	"volt": ["#EDE6FF", "#C77DFF", "#7E6BD9", "#343850", "round", 0.7],
	"fungi": ["#F0CFA0", "#7A5540", "#CC9B68", "#6C4C3A", "stump", 0.0],
	"gear": ["#F1F3F7", "#FFB81F", "#A9B4C6", "#4B556E", "cog", 0.0],
	"candy": ["#FFF7FB", "#FF7FB0", "#8FD9E8", "#FFFFFF", "scallop", 0.0],
	"bayou": ["#EBCB94", "#6B4A30", "#C79A5E", "#5D4229", "stump", 0.0],
	"prism": ["#FBF7FF", "#B79CF0", "#8CCBFF", "#8E8BC9", "hex", 0.0],
	"nebula": ["#F6F0FF", "#FFD27A", "#A98BEB", "#4A4585", "round", 0.0],
	"horizon": ["#F8F5FF", "#9C8CF0", "#5B5290", "#3B3558", "round", 0.5],
	"carnival": ["#FFFBF0", "#F2545B", "#FFD166", "#FFF3DE", "scallop", 0.0],
	"drivein": ["#FFFBF2", "#25B8C4", "#F2545B", "#C3CDDB", "round", 0.0],
	"nightmarket": ["#F7DDB4", "#B5333C", "#E8A548", "#6B2F33", "round", 0.0],
}


static func _p(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


# --- Tables -----------------------------------------------------------------------------

## A dining table: the top's face is at y 0.66, 0.7 m out from the middle.
static func table(planet: String) -> ArrayMesh:
	return PropKit.cached("table_" + planet, func(k: PropKit) -> void:
		var look: Array = TABLES.get(planet, TABLES["moon"])
		var top := Color(str(look[0]))
		var edge := Color(str(look[1]))
		var inlay := Color(str(look[2]))
		var foot := Color(str(look[3]))
		var glow := float(look[5])
		k.rough = 0.5
		k.lathe(_p([0, 0, 0.37, 0, 0.37, 0.04, 0.3, 0.075, 0.1, 0.12, 0.075, 0.2, 0.075, 0.5, 0.2, 0.58, 0, 0.58]), Vector3.ZERO, foot)
		match str(look[4]):
			"stump":  # a slice of tree with bark and rings
				k.lathe(_p([0, 0.54, 0.66, 0.54, 0.71, 0.57, 0.7, 0.635, 0.66, 0.655, 0, 0.655]), Vector3.ZERO, edge)
				k.lathe(_p([0, 0.64, 0.645, 0.64, 0.64, 0.66, 0, 0.66]), Vector3.ZERO, top)
				for r: float in [0.18, 0.34, 0.5]:
					k.lathe(_p([r + 0.03, 0.655, r + 0.026, 0.666, r + 0.004, 0.666, r, 0.655]), Vector3(0.02, 0, 0.01), inlay)
			"cog":
				k.plate(PropKit.gear(14, 0.735, 0.655), 0.07, Vector3(0, 0.6, 0), edge, 0.015, 0.0, Vector3(-PI * 0.5, 0, 0))
				k.lathe(_p([0, 0.63, 0.61, 0.63, 0.61, 0.65, 0.6, 0.66, 0, 0.66]), Vector3.ZERO, top)
				_inlay(k, 0.42, inlay)
			"scallop":  # a frosted top with a frilly edge
				for i in 18:
					var a := TAU * i / 18.0
					k.ball(0.09, Vector3(cos(a) * 0.64, 0.6, sin(a) * 0.64), edge if i % 2 == 0 else edge.lightened(0.45), Vector3(1, 0.7, 1))
				k.lathe(_p([0, 0.58, 0.64, 0.58, 0.67, 0.61, 0.66, 0.645, 0.62, 0.66, 0, 0.66]), Vector3.ZERO, top)
				_inlay(k, 0.46, inlay)
			"hex":
				k.lathe(_p([0, 0.55, 0.62, 0.55, 0.74, 0.6, 0.73, 0.63, 0, 0.63]), Vector3.ZERO, edge, glow, Vector3.ZERO, 8)
				k.lathe(_p([0, 0.62, 0.68, 0.62, 0.66, 0.655, 0.64, 0.66, 0, 0.66]), Vector3.ZERO, top, 0.0, Vector3.ZERO, 8)
				k.lathe(_p([0.53, 0.655, 0.525, 0.666, 0.465, 0.666, 0.46, 0.655]), Vector3.ZERO, inlay, 0.0, Vector3.ZERO, 8)
			_:
				k.lathe(_p([0, 0.57, 0.62, 0.57, 0.68, 0.6, 0.69, 0.63, 0.675, 0.652, 0.65, 0.66, 0, 0.66]), Vector3.ZERO, top)
				k.torus(0.69, 0.03, Vector3(0, 0.622, 0), edge, glow)
				_inlay(k, 0.5, inlay)
		_caddy(k, Vector3(0.0, 0.66, -0.36), edge))


static func _inlay(k: PropKit, r: float, color: Color) -> void:
	k.lathe(_p([r + 0.07, 0.655, r + 0.065, 0.667, r + 0.005, 0.667, r, 0.655]), Vector3.ZERO, color)
	k.plate(PropKit.star(5, 0.15, 0.075), 0.016, Vector3(0, 0.66, 0.02), color, 0.004, 0.0, Vector3(-PI * 0.5, 0, 0))


## Ketchup, mustard and napkins.
static func _caddy(k: PropKit, at: Vector3, edge: Color) -> void:
	k.box(Vector3(0.34, 0.025, 0.14), at + Vector3(0, 0.012, 0), edge.darkened(0.15), 0.01)
	for s in [-1.0, 1.0]:
		var c := Color("#E63946") if s < 0.0 else Color("#FFC93C")
		k.lathe(_p([0, 0, 0.042, 0, 0.042, 0.1, 0.02, 0.125, 0.008, 0.18, 0, 0.18]), at + Vector3(s * 0.11, 0.025, 0), c)
	k.box(Vector3(0.09, 0.1, 0.07), at + Vector3(0, 0.07, 0), STEEL, 0.015)
	k.box(Vector3(0.07, 0.05, 0.045), at + Vector3(0, 0.135, 0), Color.WHITE, 0.01)


# --- Boxes and barrels --------------------------------------------------------------------

static func crate(k: PropKit, at: Vector3, s: float = 0.7, turn: float = 0.0, wood: Color = WOOD) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.box(Vector3(0.9, 0.9, 0.9), Vector3(0, 0.5, 0), wood.darkened(0.16), 0.02)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			k.box(Vector3(0.15, 1.0, 0.15), Vector3(x * 0.425, 0.5, z * 0.425), wood, 0.03)
	for side in [-1.0, 1.0]:
		for y in [0.08, 0.92]:
			k.box(Vector3(0.72, 0.15, 0.1), Vector3(0, y, side * 0.44), wood.lightened(0.08), 0.025)
			k.box(Vector3(0.1, 0.15, 0.72), Vector3(side * 0.44, y, 0), wood.lightened(0.08), 0.025)
		k.box(Vector3(0.98, 0.12, 0.06), Vector3(0, 0.5, side * 0.45), wood, 0.02, 0.0, Vector3(0, 0, 0.78))
	for i in 4:
		k.box(Vector3(0.7, 0.05, 0.165), Vector3(0, 0.955, -0.267 + 0.178 * i), wood.lightened(0.03 if i % 2 == 0 else 0.1), 0.015)
	k.pop()


static func barrel(k: PropKit, at: Vector3, h: float, color: Color, band: Color = Color("#4B556E"), lid: Color = Color(0, 0, 0, 0)) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * h)
	k.lathe(_p([0, 0, 0.32, 0, 0.36, 0.04, 0.4, 0.28, 0.41, 0.5, 0.4, 0.72, 0.36, 0.96, 0.32, 1.0, 0.31, 0.95, 0, 0.95]), Vector3.ZERO, color)
	for y: float in [0.16, 0.84]:
		k.torus(0.385, 0.025, Vector3(0, y, 0), band)
	k.lathe(_p([0, 0.94, 0.3, 0.94, 0.3, 0.965, 0, 0.97]), Vector3.ZERO, lid if lid.a > 0.0 else color.lightened(0.18))
	k.pop()


## A clay pot with a painted band.
static func pot(k: PropKit, at: Vector3, s: float, clay: Color, band: Color) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * s)
	k.lathe(_p([0, 0, 0.2, 0, 0.24, 0.05, 0.37, 0.28, 0.38, 0.44, 0.3, 0.64, 0.18, 0.74, 0.17, 0.82, 0.24, 0.9, 0.25, 0.94, 0.19, 0.93, 0.13, 0.82, 0, 0.8]), Vector3.ZERO, clay)
	k.lathe(_p([0.375, 0.33, 0.392, 0.35, 0.392, 0.43, 0.375, 0.45]), Vector3.ZERO, band)
	for i in 8:
		var a := TAU * i / 8.0
		k.ball(0.028, Vector3(cos(a) * 0.35, 0.53, sin(a) * 0.35), band.lightened(0.25))
	k.pop()


## An outdoor stall with a striped awning and trays of goods, facing +z.
static func market_stall(k: PropKit, at: Vector3, colors: Array[Color], goods: Array[Color], turn: float = 0.0, wood: Color = WOOD) -> void:
	k.push(at, Vector3(0, turn, 0))
	for i in 6:
		k.box(Vector3(0.32, 0.84, 0.76), Vector3(-0.8 + i * 0.32, 0.42, 0), wood.darkened(0.05 if i % 2 == 0 else 0.13), 0.025)
	k.box(Vector3(2.12, 0.08, 0.98), Vector3(0, 0.88, 0.02), wood.lightened(0.14), 0.025)
	k.box(Vector3(2.0, 0.1, 0.8), Vector3(0, 0.05, 0), wood.darkened(0.3), 0.02)
	for x in [-0.97, 0.97]:
		k.cyl(0.045, 0.045, 2.18, Vector3(x, 1.09, 0.42), wood.darkened(0.22))
		k.cyl(0.045, 0.045, 2.5, Vector3(x, 1.25, -0.42), wood.darkened(0.22))
	k.awning(2.3, 1.15, 0.34, 0.18, Vector3(0, 2.52, -0.5), colors, 8, Vector3(0, PI, 0))
	for t in 3:   # sloping trays of fruit, breads, spices
		k.push(Vector3((t - 1) * 0.66, 0.99, 0.1), Vector3(0.3, 0, 0))
		k.box(Vector3(0.58, 0.1, 0.62), Vector3.ZERO, wood.darkened(0.12), 0.02)
		for i in 9:
			k.ball(0.1, Vector3((i % 3 - 1) * 0.17, 0.1, (i / 3 - 1) * 0.18), goods[t % goods.size()].lightened(0.1 * ((i * 2 + t) % 3)), Vector3(1, 0.9, 1))
		k.pop()
	k.pop()


## An onion dome with a gold tip, standing on `at`.
static func onion_dome(k: PropKit, at: Vector3, r: float, color: Color, gold: Color = Color("#FFC93C")) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * r)
	k.lathe(_p([0, 0, 0.86, 0, 0.9, 0.1, 1.05, 0.42, 1.0, 0.86, 0.72, 1.24, 0.34, 1.52, 0.12, 1.74, 0, 1.8]), Vector3.ZERO, color)
	k.torus(0.88, 0.08, Vector3(0, 0.06, 0), gold)
	k.ball(0.15, Vector3(0, 1.84, 0), gold)
	k.lathe(_p([0, 0, 0.07, 0, 0.02, 0.5, 0, 0.52]), Vector3(0, 1.94, 0), gold)
	k.pop()


## A stepped pyramid, `r` metres from the middle to a side.
static func step_pyramid(k: PropKit, at: Vector3, r: float, h: float, stone: Color, steps: int = 7, cap: Color = Color("#FFD166"), turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	var tall := h / steps
	for i in steps:
		var half := r * (1.0 - float(i) / steps)
		k.box(Vector3(half * 2.0, tall * 1.02, half * 2.0), Vector3(0, tall * (i + 0.5), 0), (cap if i == steps - 1 else stone.lightened(0.05 * (i % 2))), minf(0.14, half * 0.2))
	k.pop()


# --- Strings of flags and lights -------------------------------------------------------------

static func _hang(a: Vector3, b: Vector3, sag: float, f: float) -> Vector3:
	return a.lerp(b, f) - Vector3.UP * sag * 4.0 * f * (1.0 - f)


static func _cord(k: PropKit, a: Vector3, b: Vector3, sag: float, color: Color, r: float = 0.014) -> void:
	var pts := PackedVector3Array()
	for i in 9:
		pts.append(_hang(a, b, sag, i / 8.0))
	k.tube(pts, r, color, 0.0, -1.0, true)


## Bunting from \`a\` to \`b\`: a cord with little pennants.
static func bunting(k: PropKit, a: Vector3, b: Vector3, sag: float = 0.3, colors: Array[Color] = PARTY, step: float = 0.55, s: float = 0.3, cord: Color = Color("#FFF7E3")) -> void:
	_cord(k, a, b, sag, cord)
	var n := maxi(1, roundi(a.distance_to(b) / step))
	var way := b - a
	var turn := atan2(-way.z, way.x)
	var flag := _p([-s * 0.42, 0.0, s * 0.42, 0.0, 0.0, -s])
	for i in n:
		var f := (i + 0.5) / n
		var here := _hang(a, b, sag, f)
		var tilt := atan2(_hang(a, b, sag, f + 0.02).y - _hang(a, b, sag, f - 0.02).y, way.length() * 0.04)
		k.plate(flag, 0.02, here, colors[i % colors.size()], 0.006, 0.0, Vector3(0, turn, tilt))


## A string of glowing bulbs from \`a\` to \`b\`.
static func bulbs(k: PropKit, a: Vector3, b: Vector3, sag: float = 0.3, colors: Array[Color] = [Color("#FFE6A0")], step: float = 0.7, r: float = 0.075, emit: float = 1.0, cord: Color = Color("#3A3550")) -> void:
	_cord(k, a, b, sag, cord)
	var n := maxi(1, roundi(a.distance_to(b) / step))
	for i in n:
		var here := _hang(a, b, sag, (i + 0.5) / n)
		k.cyl(r * 0.45, r * 0.45, r * 0.7, here - Vector3.UP * r * 0.2, cord)
		k.ball(r, here - Vector3.UP * r * 1.2, colors[i % colors.size()], Vector3(1, 1.15, 1), emit)


# --- Factory and sweets ---------------------------------------------------------------------

## A flat cog facing +z, `r` across the teeth.
static func cog(k: PropKit, at: Vector3, r: float, color: Color, teeth: int = 10, turn: float = 0.0, thick: float = 0.12) -> void:
	k.push(at, Vector3(0, 0, turn))
	k.plate(PropKit.gear(teeth, r, r * 0.8), thick, Vector3.ZERO, color, minf(0.03, thick * 0.25))
	k.lathe(_p([0, 0, r * 0.5, 0, r * 0.47, thick * 0.3, 0, thick * 0.3]), Vector3(0, 0, thick * 0.5), color.lightened(0.14), 0.0, Vector3(PI * 0.5, 0, 0))
	k.ball(r * 0.17, Vector3(0, 0, thick * 0.8), color.darkened(0.25), Vector3(1, 1, 0.6))
	k.pop()


## A tube whose pieces take turns with `colors`: candy-cane arches, ribbons.
static func striped_tube(k: PropKit, points: PackedVector3Array, r: float, colors: Array[Color], pieces: int) -> void:
	var line := PackedVector3Array()
	var steps := pieces * 2
	for i in steps + 1:
		line.append(Flora._along(points, clampf(float(i) / steps, 0.0, 0.9999)))
	for i in pieces:
		k.tube(line.slice(i * 2, i * 2 + 3), r, colors[i % colors.size()], 0.0, -1.0, true)


## A swirly lollipop facing +z; `at` is the middle of the sweet.
static func lollipop(k: PropKit, at: Vector3, r: float, color: Color, stick: float, swirl: Color = Color("#FFFFFF")) -> void:
	k.push(at)
	if stick > 0.0:
		k.cyl(r * 0.1, r * 0.1, stick, Vector3(0, -stick * 0.5, 0), Color("#FFFFFF"))
	k.rough = 0.3
	k.ball(r, Vector3.ZERO, color, Vector3(1, 1, 0.26))
	for side in [1.0, -1.0]:
		var path := PackedVector3Array()
		for i in 27:
			var f := i / 26.0
			var out := r * (0.06 + 0.8 * f)
			var a := f * TAU * 2.2
			path.append(Vector3(cos(a) * out * side, sin(a) * out, side * r * (0.265 * sqrt(1.0 - pow(out / r, 2.0)) + 0.01)))
		k.tube(path, r * 0.065, swirl, 0.0, r * 0.035, true, 6)
	k.rough = 0.75
	k.pop()


## A gumdrop with a sugary top.
static func gumdrop(k: PropKit, at: Vector3, r: float, color: Color) -> void:
	k.lathe(_p([0, 0, r * 0.92, 0, r, r * 0.12, r * 0.94, r * 0.5, r * 0.72, r * 1.0, r * 0.36, r * 1.26, 0, r * 1.32]), at, color)


## A soft-serve swirl on a wide foot, `h` metres to the cherry.
static func soft_serve(k: PropKit, at: Vector3, r: float, h: float, cream: Color, cherry: Color = Color("#F2385A")) -> void:
	k.push(at)
	k.rough = 0.55
	var y := 0.0
	for i in 5:
		var f := i / 5.0
		var rr := r * (1.0 - f * 0.86)
		var tall := h * (0.3 - f * 0.12)
		k.lathe(_p([0, 0, rr * 0.8, 0, rr * 0.98, tall * 0.22, rr, tall * 0.5, rr * 0.9, tall * 0.82, rr * 0.7, tall * 1.02, 0, tall * 1.06]), Vector3(r * 0.03 * (1 - 2 * (i % 2)), y, 0), cream.lightened(0.05 * (i % 2)), 0.0, Vector3(0.05 * (1 - 2 * (i % 2)), i, 0.05), 36)
		y += tall * 0.86
	k.ball(r * 0.17, Vector3(0, y + r * 0.13, 0), cherry)
	k.tube(PackedVector3Array([Vector3(0, y + r * 0.27, 0), Vector3(r * 0.05, y + r * 0.42, 0), Vector3(r * 0.14, y + r * 0.5, 0)]), r * 0.02, Color("#5E9E4A"))
	k.rough = 0.75
	k.pop()


## An iced doughnut standing up, facing +z.
static func donut(k: PropKit, at: Vector3, r: float, icing: Color, turn: Vector3 = Vector3.ZERO) -> void:
	k.push(at, turn)
	k.torus(r * 0.66, r * 0.34, Vector3.ZERO, Color("#DCA466"), 0.0, Vector3(PI * 0.5, 0, 0))
	k.rough = 0.3
	k.torus(r * 0.66, r * 0.33, Vector3(0, 0, r * 0.075), icing, 0.0, Vector3(PI * 0.5, 0, 0), Vector3(1, 0.93, 1))
	k.rough = 0.75
	var sprinkle: Array[Color] = [Color("#FFFFFF"), Color("#FFD166"), Color("#6FD6E8"), Color("#8BD66B"), Color("#B57BEE")]
	for i in 26:
		var a := i * 2.399
		var out := r * (0.46 + 0.4 * fmod(i * 0.618, 1.0))
		var lift := r * 0.075 + sqrt(maxf(0.0, pow(r * 0.31, 2.0) - pow(out - r * 0.66, 2.0)))
		k.ball(r * 0.035, Vector3(cos(a) * out, sin(a) * out, lift + r * 0.005), sprinkle[i % 5], Vector3(2.3, 0.9, 0.9), 0.0, Vector3(0, 0, i * 1.1))
	k.pop()


# --- Seaside -----------------------------------------------------------------------------------

## A lifebuoy facing +z.
static func lifebuoy(k: PropKit, at: Vector3, r: float = 0.26, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.torus(r, r * 0.32, Vector3.ZERO, Color("#FFFDF6"), 0.0, Vector3(PI * 0.5, 0, 0))
	for i in 4:
		var pts := PackedVector3Array()
		for j in 4:
			var a := PI * 0.5 * i + PI * 0.25 + (j / 3.0 - 0.5) * 0.62
			pts.append(Vector3(cos(a), sin(a), 0) * r)
		k.tube(pts, r * 0.35, Color("#F2545B"))
	k.pop()


static func umbrella(k: PropKit, at: Vector3, colors: Array[Color], r: float = 1.35, h: float = 2.3, tilt: float = 0.14) -> void:
	k.push(at, Vector3(0, 0, tilt))
	k.cyl(0.045, 0.045, h + 0.1, Vector3(0, h * 0.5, 0), Color("#FFF7E3"))
	k.gores(_p([r, -0.42, r * 0.99, -0.36, r * 0.72, -0.13, r * 0.38, 0.02, 0, 0.1]), 10, Vector3(0, h, 0), colors)
	k.gores(_p([0, 0.02, r * 0.7, -0.19, r * 0.97, -0.4]), 10, Vector3(0, h - 0.03, 0), [colors[0].darkened(0.3), colors[1].darkened(0.3)])
	k.ball(0.075, Vector3(0, h + 0.14, 0), Color("#FFD166"))
	k.pop()


## A striped towel lying flat, about 0.8 by 1.7.
static func towel(k: PropKit, at: Vector3, color: Color, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	for i in 7:
		k.box(Vector3(0.84, 0.03, 0.245), Vector3(0, 0.02, (i - 3) * 0.24), color if i % 2 == 0 else Color("#FFFDF6"), 0.01)
	k.pop()


static func beach_ball(k: PropKit, at: Vector3, r: float, turn: Vector3 = Vector3(0.5, 0.3, 0.4)) -> void:
	var pts: Array = []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		pts.append_array([cos(a) * r, sin(a) * r])
	k.gores(_p(pts), 6, at + Vector3.UP * r, [Color("#F2545B"), Color("#FFFDF6"), Color("#2E9BD6"), Color("#FFFDF6"), Color("#FFD166"), Color("#FFFDF6")], turn, 0.0, 4)


## A surfboard standing on its tail, facing +z.
static func surfboard(k: PropKit, at: Vector3, color: Color, turn: float = 0.0, lean: float = -0.16) -> void:
	k.push(at, Vector3(lean, turn, 0))
	var pts := PackedVector2Array()
	for i in 25:
		var f := i / 24.0
		pts.append(Vector2(0.29 * pow(sin(PI * clampf(f * 0.94 + 0.03, 0.0, 1.0)), 0.6), f * 2.0))
	for i in range(23, 0, -1):
		pts.append(Vector2(-pts[i].x, pts[i].y))
	k.rough = 0.35
	k.plate(pts, 0.08, Vector3(0, 0.0, 0), color, 0.03)
	k.box(Vector3(0.035, 1.75, 0.012), Vector3(0, 1.0, 0.042), Color("#FFFDF6"), 0.004)
	for y: float in [0.5, 0.62, 1.42]:
		var w := 0.27 * pow(sin(PI * clampf(y * 0.47 + 0.03, 0.0, 1.0)), 0.6) * 1.96
		k.box(Vector3(w, 0.07, 0.014), Vector3(0, y, 0.041), color.darkened(0.25) if y > 1.0 else Color("#FFFDF6"), 0.004)
	k.rough = 0.75
	k.pop()


## A little rowing boat, 2.4 m long along z, floating at its waterline.
static func rowboat(k: PropKit, color: Color = Color("#F2545B")) -> void:
	var hull := PackedVector2Array()
	for i in 21:
		var a := TAU * i / 20.0
		hull.append(Vector2(sin(a) * (0.52 if cos(a) < 0.0 else 0.5), cos(a) * 1.2 * (1.0 if cos(a) > 0.0 else 0.92)))
	hull.remove_at(20)
	k.push(Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
	k.plate(hull, 0.34, Vector3(0, 0, -0.1), color, 0.1)
	var inner := PackedVector2Array()
	for p in hull:
		inner.append(p * 0.84)
	k.plate(inner, 0.02, Vector3(0, 0, -0.275), Color("#8A5A35"), 0.004)
	k.pop()
	var rim := PackedVector3Array()
	for p in hull:
		rim.append(Vector3(p.x, 0.28, p.y))
	rim.append(rim[0])
	k.tube(rim, 0.055, Color("#FFF7E3"))
	for z: float in [-0.45, 0.35]:
		k.box(Vector3(0.88, 0.05, 0.22), Vector3(0, 0.31, z), Color("#D9A066"), 0.015)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.2, 0.42, -0.15), Vector3(s * 0.95, 0.3, 0.2)]), 0.025, Color("#D9A066"), 0.0, -1.0, true)
		k.ball(0.13, Vector3(s * 1.08, 0.28, 0.26), Color("#D9A066"), Vector3(1.5, 0.2, 0.7), 0.0, Vector3(0, -s * 0.45, 0))


# --- Gulls ------------------------------------------------------------------------------------------

## A gull's body, facing +z. Its wings are separate so they can flap.
static func gull(perched: bool = false) -> ArrayMesh:
	return PropKit.cached("gull%s" % perched, func(k: PropKit) -> void:
		k.rough = 0.8
		var white := Color("#FFFFFF")
		var grey := Color("#AEBBCB")
		var orange := Color("#FFA62B")
		k.push(Vector3(0, 0.3 if perched else 0.0, 0), Vector3(-0.5 if perched else 0.0, 0, 0))
		k.ball(0.21, Vector3.ZERO, white, Vector3(0.88, 0.84, 1.5))
		k.ball(0.15, Vector3(0, 0.035, 0.2), white, Vector3(0.9, 0.9, 1.1))
		for i in 3:   # tail feathers
			k.leaf(0.3, 0.15, 0.0, Vector3(0, 0.03, -0.24), Vector3(-0.1, PI + (i - 1) * 0.36, 0), white, Color("#E3E9F1"), 0.05, 0, 1.6)
		k.pop()
		var head := Vector3(0, 0.53, 0.25) if perched else Vector3(0, 0.1, 0.38)
		k.ball(0.135, head, white, Vector3(0.95, 1.0, 1.02))
		k.cyl(0.048, 0.02, 0.15, head + Vector3(0, -0.02, 0.185), orange, 0.0, Vector3(PI * 0.5 + 0.12, 0, 0), 0.012)
		k.ball(0.028, head + Vector3(0, -0.045, 0.25), orange.darkened(0.1))
		for s in [-1.0, 1.0]:
			k.ball(0.03, head + Vector3(s * 0.085, 0.035, 0.085), Color("#1D1B2E"))
			k.ball(0.01, head + Vector3(s * 0.093, 0.047, 0.108), white, Vector3.ONE, 0.6)
			if perched:   # folded wings, legs and feet
				k.leaf(0.56, 0.3, 0.35, Vector3(s * 0.15, 0.42, 0.13), Vector3(0.5, PI + s * 0.08, s * -1.15), grey, Color("#3B4256"), 0.2, 0, 1.2)
				k.cyl(0.016, 0.016, 0.16, Vector3(s * 0.07, 0.08, 0.02), orange)
				k.ball(0.055, Vector3(s * 0.07, 0.015, 0.055), orange, Vector3(0.8, 0.3, 1.2))
			else:
				k.ball(0.035, Vector3(s * 0.06, -0.14, -0.18), orange, Vector3(0.8, 0.6, 1.6)), false)


## One wing, growing from its shoulder along +x (or -x), grey with a dark tip.
static func gull_wing(side: float) -> ArrayMesh:
	return PropKit.cached("gull_wing%.0f" % side, func(k: PropKit) -> void:
		k.rough = 0.8
		var grey := Color("#B7C3D2")
		k.push(Vector3.ZERO, Vector3(0, side * PI * 0.5, 0))
		k.leaf(0.98, 0.34, 0.7, Vector3(0, 0, 0), Vector3(-0.1, 0, 0), grey, Color("#2E3448"), 0.06, 0, 1.5)
		k.leaf(0.66, 0.3, 0.5, Vector3(side * 0.05, -0.012, 0.0), Vector3(-0.1, side * 0.16, 0), Color.WHITE, Color("#EDF1F6"), 0.05, 0, 1.6)
		k.pop(), false)


# --- Space bases -----------------------------------------------------------------------

## The foot and mast of a radio dish; the bowl is a mesh of its own, so it can turn.
static func dish_mast(k: PropKit, at: Vector3, s: float, metal: Color, trim: Color) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * s)
	k.lathe(_p([0, 0, 0.85, 0, 0.78, 0.18, 0.42, 0.26, 0.27, 1.35, 0.36, 1.5, 0.3, 1.66, 0, 1.7]), Vector3.ZERO, metal)
	k.torus(0.6, 0.05, Vector3(0, 0.22, 0), trim)
	k.pop()


## The bowl, tipped towards the camera; its middle sits 1.95 above the foot.
static func dish_bowl(k: PropKit, at: Vector3, turn: float, s: float, shell: Color, trim: Color, lamp: Color) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.push(Vector3(0, 1.95, 0.1), Vector3(0.62, 0, 0))
	k.lathe(_p([0, -0.3, 0.32, -0.28, 1.05, 0.08, 1.58, 0.6, 1.66, 0.66, 1.58, 0.7, 1.0, 0.22, 0.3, -0.1, 0, -0.13]), Vector3.ZERO, shell)
	k.torus(1.62, 0.055, Vector3(0, 0.68, 0), trim)
	k.torus(0.95, 0.02, Vector3(0, 0.21, 0), shell.darkened(0.2))
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		k.tube(PackedVector3Array([Vector3(cos(a) * 1.15, 0.33, sin(a) * 1.15), Vector3(0, 1.35, 0)]), 0.035, shell.darkened(0.3), 0.0, -1.0, true)
	k.ball(0.16, Vector3(0, 1.38, 0), lamp, Vector3.ONE, 0.6)
	k.pop()
	k.pop()


## A domed cabin with round windows and a porch, `r` metres across the floor.
static func moon_hut(k: PropKit, at: Vector3, r: float, turn: float, shell: Color, trim: Color, light: Color) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * r)
	k.lathe(_p([0, 0, 1.08, 0, 1.08, 0.12, 1.0, 0.16, 0.98, 0.5, 0.88, 0.78, 0.68, 1.02, 0.38, 1.19, 0, 1.25]), Vector3.ZERO, shell)
	k.torus(1.0, 0.035, Vector3(0, 0.17, 0), trim)
	k.torus(0.985, 0.025, Vector3(0, 0.5, 0), trim)
	for i in 5:
		var a := (i - 2) * 0.62
		if i == 2:
			continue
		k.push(Vector3(sin(a) * 0.95, 0.62, cos(a) * 0.95), Vector3(-0.42, a, 0))
		k.plate(PropKit.circle(0.15), 0.06, Vector3.ZERO, trim, 0.02)
		k.plate(PropKit.circle(0.11), 0.04, Vector3(0, 0, 0.03), light, 0.015, 0.7)
		k.pop()
	# The porch: a short tunnel with a door.
	k.push(Vector3(0, 0.36, 1.02), Vector3(PI * 0.5, 0, 0))
	k.cyl(0.36, 0.36, 0.5, Vector3.ZERO, shell.darkened(0.06), 0.0, Vector3.ZERO, 0.05)
	k.torus(0.36, 0.04, Vector3(0, 0.24, 0), trim)
	k.pop()
	k.plate(PropKit.rounded(Vector2(0.42, 0.54), 0.18), 0.04, Vector3(0, 0.33, 1.27), trim.darkened(0.15), 0.015)
	k.plate(PropKit.circle(0.09), 0.03, Vector3(0, 0.43, 1.29), light, 0.01, 0.7)
	k.lathe(_p([0, 1.22, 0.1, 1.22, 0.07, 1.34, 0, 1.36]), Vector3.ZERO, trim)
	k.tube(PackedVector3Array([Vector3(0, 1.3, 0), Vector3(0, 1.72, 0)]), 0.018, trim, 0.0, -1.0, true)
	k.ball(0.045, Vector3(0, 1.74, 0), Color("#FF6B6B"), Vector3.ONE, 0.8)
	k.pop()


## A moon buggy: fat tyres, two seats, a little dish and headlights. Faces +z.
static func rover(k: PropKit) -> void:
	var white := Color("#F2F4FA")
	var red := Color("#E84855")
	var dark := Color("#3B3F5C")
	k.box(Vector3(1.15, 0.22, 2.0), Vector3(0, 0.62, 0), white, 0.09)
	k.box(Vector3(1.18, 0.07, 2.03), Vector3(0, 0.6, 0), red, 0.03)
	k.box(Vector3(1.0, 0.3, 0.5), Vector3(0, 0.82, 0.78), white, 0.12)
	for s in [-1.0, 1.0]:
		k.lathe(_p([0, 0, 0.11, 0, 0.12, 0.05, 0, 0.07]), Vector3(s * 0.32, 0.84, 1.02), Color("#FFF0B8"), 0.8, Vector3(PI * 0.5, 0, 0))
		k.box(Vector3(0.4, 0.13, 0.42), Vector3(s * 0.27, 0.8, 0.02), red, 0.06)
		k.box(Vector3(0.4, 0.5, 0.13), Vector3(s * 0.27, 1.02, -0.22), red, 0.06, 0.0, Vector3(-0.2, 0, 0))
		for z: float in [-0.72, 0.72]:   # chunky tyres
			k.push(Vector3(s * 0.74, 0.36, z), Vector3(0, 0, PI * 0.5))
			k.lathe(_p([0, -0.15, 0.24, -0.15, 0.34, -0.12, 0.37, -0.05, 0.37, 0.05, 0.34, 0.12, 0.24, 0.15, 0, 0.15]), Vector3.ZERO, dark)
			k.lathe(_p([0, -0.17, 0.17, -0.17, 0.19, -0.15, 0.19, 0.15, 0.17, 0.17, 0, 0.17]), Vector3.ZERO, white.darkened(0.08))
			for i in 9:
				var a := TAU * i / 9.0
				k.box(Vector3(0.09, 0.27, 0.07), Vector3(cos(a) * 0.37, 0, sin(a) * 0.37), dark.lightened(0.1), 0.02, 0.0, Vector3(0, -a, 0))
			k.pop()
	k.torus(0.13, 0.025, Vector3(-0.27, 1.06, 0.44), dark, 0.0, Vector3(1.0, 0, 0))
	k.tube(PackedVector3Array([Vector3(-0.27, 0.92, 0.6), Vector3(-0.27, 1.05, 0.45)]), 0.025, dark, 0.0, -1.0, true)
	k.tube(PackedVector3Array([Vector3(0.42, 0.72, -0.8), Vector3(0.42, 1.5, -0.8)]), 0.03, white.darkened(0.2), 0.0, -1.0, true)
	k.lathe(_p([0, -0.05, 0.12, -0.03, 0.26, 0.09, 0.28, 0.12, 0.24, 0.1, 0.1, 0.02, 0, 0]), Vector3(0.42, 1.52, -0.8), white, 0.0, Vector3(0.7, 0, 0))
	k.ball(0.045, Vector3(0.42, 1.6, -0.7), Color("#5FE3D2"), Vector3.ONE, 0.9)
	crate(k, Vector3(-0.22, 0.73, -0.72), 0.36, 0.15, Color("#D9A35B"))


## A spindly-legged lander.
static func lander(k: PropKit, at: Vector3, s: float, turn: float) -> void:
	var foil := Color("#F0BE5A")
	var grey := Color("#D9DEEA")
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.lathe(_p([0, 0.55, 0.8, 0.55, 0.92, 0.65, 0.92, 1.05, 0.8, 1.14, 0, 1.14]), Vector3.ZERO, foil, 0.0, Vector3(0, PI / 8.0, 0), 8)
	k.lathe(_p([0, 0.2, 0.36, 0.2, 0.2, 0.55, 0, 0.55]), Vector3.ZERO, Color("#5A5F7D"))
	k.lathe(_p([0, 1.14, 0.62, 1.14, 0.7, 1.24, 0.7, 1.7, 0.5, 1.95, 0.22, 2.02, 0, 2.02]), Vector3.ZERO, grey, 0.0, Vector3(0, PI / 8.0, 0), 8)
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var out := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([out * 0.85 + Vector3(0, 0.95, 0), out * 1.42 + Vector3(0, 0.1, 0)]), 0.05, grey.darkened(0.2), 0.0, -1.0, true)
		k.tube(PackedVector3Array([out * 0.75 + Vector3(0, 0.6, 0), out * 1.3 + Vector3(0, 0.3, 0)]), 0.035, grey.darkened(0.2), 0.0, -1.0, true)
		k.lathe(_p([0, 0, 0.24, 0, 0.2, 0.07, 0, 0.09]), out * 1.42, foil.darkened(0.1))
	for x in [-1.0, 1.0]:
		k.plate(PackedVector2Array([Vector2(-0.13, -0.12), Vector2(0.13, -0.12), Vector2(0.1 * x, 0.14)]), 0.05, Vector3(x * 0.24, 1.55, 0.62), Color("#7FD8FF"), 0.015, 0.35)
	k.box(Vector3(0.34, 0.42, 0.06), Vector3(0, 1.32, 0.64), Color("#5A5F7D"), 0.03)
	k.tube(PackedVector3Array([Vector3(0.2, 1.95, 0), Vector3(0.36, 2.4, 0)]), 0.02, grey, 0.0, -1.0, true)
	k.ball(0.05, Vector3(0.36, 2.42, 0), Color("#FF6B6B"), Vector3.ONE, 0.8)
	k.pop()


# --- Snow ------------------------------------------------------------------------------

## A fir tree with snow on every tier.
static func snow_pine(k: PropKit, foot: Vector3, h: float, turn: float = 0.0, green: Color = Color("#4C9A86")) -> void:
	k.push(foot, Vector3(0, turn, 0))
	k.rough = 0.95
	k.cyl(0.13 * h / 3.0, 0.1 * h / 3.0, h * 0.25, Vector3(0, h * 0.12, 0), Color("#8A6248"))
	for i in 4:
		var f := i / 3.0
		var r := lerpf(0.34, 0.13, f) * h
		var y := h * (0.16 + 0.2 * i)
		var tall := h * 0.3
		k.lathe(_p([0, 0.02, r * 0.7, -0.02, r, -0.05, r * 0.97, 0.03, r * 0.5, tall * 0.5, 0.04, tall, 0, tall]), Vector3(0, y, 0), green.darkened(0.1 - 0.05 * i), 0.0, Vector3(0, i * 0.4, 0), 11)
		k.lathe(_p([r * 0.6, tall * 0.31, r * 0.8, tall * 0.27, r * 0.74, tall * 0.36, r * 0.46, tall * 0.62, 0.05, tall * 1.06, 0, tall * 1.07]), Vector3(0, y, 0), Color("#F7FBFF"), 0.0, Vector3(0, i * 0.4, 0), 11)
	k.pop()


## An igloo with a tunnel entrance and rows of snow bricks.
static func igloo(k: PropKit, at: Vector3, r: float, turn: float) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * r)
	k.rough = 0.95
	var snow := Color("#F1F8FE")
	k.lathe(_p([0, 0, 1.02, 0, 1.0, 0.2, 0.92, 0.46, 0.76, 0.7, 0.52, 0.89, 0.25, 0.98, 0, 1.0]), Vector3.ZERO, snow)
	var seam := Color("#BCD9EE")
	for y: float in [0.22, 0.44, 0.65, 0.83]:
		var ring := sqrt(maxf(1.02 - y * y * 1.02, 0.02))
		k.torus(ring + 0.005, 0.014, Vector3(0, y, 0), seam)
	for row in 4:
		var y0: float = [0.0, 0.22, 0.44, 0.65][row]
		var y1: float = [0.22, 0.44, 0.65, 0.83][row]
		var n: int = [12, 11, 9, 7][row]
		for i in n:
			var a := TAU * (i + 0.5 * (row % 2)) / n
			var r0 := sqrt(maxf(1.02 - y0 * y0 * 1.02, 0.02)) + 0.004
			var r1 := sqrt(maxf(1.02 - y1 * y1 * 1.02, 0.02)) + 0.004
			k.tube(PackedVector3Array([Vector3(cos(a) * r0, y0, sin(a) * r0), Vector3(cos(a) * r1, y1, sin(a) * r1)]), 0.012, seam, 0.0, -1.0, true)
	k.push(Vector3(0, 0.0, 0.98), Vector3(PI * 0.5, 0, 0))
	k.cyl(0.42, 0.42, 0.62, Vector3(0, 0, -0.08), snow.darkened(0.03), 0.0, Vector3.ZERO, 0.08)
	k.torus(0.41, 0.06, Vector3(0, 0.3, -0.08), Color("#DCEDF9"))
	k.cyl(0.3, 0.3, 0.02, Vector3(0, 0.315, -0.08), Color("#3E6A96"))
	k.pop()
	k.pop()


## A snowman with a scarf and a chef's hat.
static func snowman(k: PropKit, at: Vector3, s: float, turn: float) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.rough = 0.95
	var snow := Color("#F7FBFF")
	k.ball(0.5, Vector3(0, 0.42, 0), snow, Vector3(1, 0.9, 1))
	k.ball(0.37, Vector3(0, 1.05, 0), snow)
	k.ball(0.28, Vector3(0, 1.55, 0), snow)
	k.torus(0.24, 0.07, Vector3(0, 1.33, 0), Color("#E84855"), 0.0, Vector3.ZERO, Vector3(1, 0.8, 1))
	k.box(Vector3(0.13, 0.36, 0.06), Vector3(0.17, 1.15, 0.29), Color("#E84855"), 0.03, 0.0, Vector3(-0.15, 0, 0.2))
	for y: float in [0.92, 1.1]:
		k.ball(0.035, Vector3(-0.02, y, 0.355), Color("#2B2D42"))
	for x in [-1.0, 1.0]:
		k.ball(0.036, Vector3(x * 0.1, 1.61, 0.25), Color("#2B2D42"))
		k.tube(PackedVector3Array([Vector3(x * 0.33, 1.1, 0), Vector3(x * 0.62, 1.3, 0.05), Vector3(x * 0.78, 1.28, 0.12)]), 0.025, Color("#7A5236"))
	k.lathe(_p([0, 0, 0.05, 0, 0.03, 0.14, 0, 0.26]), Vector3(0, 1.53, 0.26), Color("#FF9A3D"), 0.0, Vector3(PI * 0.5, 0, 0))
	k.cyl(0.2, 0.2, 0.18, Vector3(0, 1.84, 0), Color.WHITE)
	k.torus(0.2, 0.03, Vector3(0, 1.78, 0), Color("#7FB8DC"))
	for i in 5:
		k.ball(0.13, Vector3(cos(TAU * i / 5.0) * 0.13, 1.99, sin(TAU * i / 5.0) * 0.13), Color.WHITE)
	k.ball(0.13, Vector3(0, 2.05, 0), Color.WHITE)
	k.pop()


## A small round penguin, facing +z, standing on its own feet.
static func penguin() -> ArrayMesh:
	return PropKit.cached("penguin", func(k: PropKit) -> void:
		k.rough = 0.6
		var coat := Color("#33406B")
		k.lathe(_p([0, 0.04, 0.2, 0.05, 0.29, 0.18, 0.28, 0.4, 0.21, 0.62, 0.17, 0.72, 0, 0.72]), Vector3.ZERO, coat)
		k.ball(0.205, Vector3(0, 0.76, 0.01), coat)
		k.ball(0.25, Vector3(0, 0.33, 0.085), Color.WHITE, Vector3(0.88, 1.15, 0.82))
		for s in [-1.0, 1.0]:
			k.ball(0.105, Vector3(s * 0.08, 0.77, 0.115), Color.WHITE, Vector3(1, 1.05, 0.8))
			k.ball(0.04, Vector3(s * 0.08, 0.79, 0.195), Color("#1D1B2E"), Vector3(1, 1.2, 0.5))
			k.ball(0.013, Vector3(s * 0.068, 0.807, 0.213), Color.WHITE, Vector3.ONE, 0.5)
			k.ball(0.035, Vector3(s * 0.145, 0.725, 0.165), Color("#FFB0BE"), Vector3(1, 0.7, 0.4))
			k.ball(0.2, Vector3(s * 0.28, 0.4, 0.0), coat.darkened(0.12), Vector3(0.26, 1.0, 0.55), 0.0, Vector3(0, 0, s * 0.35))
			k.ball(0.1, Vector3(s * 0.11, 0.035, 0.12), Color("#FFA63D"), Vector3(1, 0.4, 1.35))
		k.lathe(_p([0, 0, 0.055, 0, 0.03, 0.09, 0, 0.12]), Vector3(0, 0.735, 0.19), Color("#FFA63D"), 0.0, Vector3(PI * 0.5, 0, 0)))


## A wooden sled with curled runners and a parcel.
static func sled(k: PropKit, at: Vector3, turn: float) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.rough = 0.8
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.36, 0.05, -0.8), Vector3(s * 0.36, 0.05, 0.6), Vector3(s * 0.36, 0.16, 0.95), Vector3(s * 0.36, 0.42, 1.0), Vector3(s * 0.36, 0.5, 0.82)]), 0.04, Color("#E84855"))
		for z: float in [-0.5, 0.35]:
			k.cyl(0.035, 0.035, 0.24, Vector3(s * 0.36, 0.17, z), Color("#A9683B"))
	for i in 4:
		k.box(Vector3(0.21, 0.05, 1.5), Vector3((i - 1.5) * 0.24, 0.31, -0.05), Color("#D9A066").darkened(0.08 * (i % 2)), 0.02)
	crate(k, Vector3(0, 0.33, -0.3), 0.62, 0.1, Color("#D9A35B"))
	k.box(Vector3(0.14, 0.64, 0.66), Vector3(0, 0.65, -0.3), Color("#4FB3E6"), 0.02, 0.0, Vector3(0, 0.1, 0))
	k.pop()


## A square of boardwalk (2 x 2 m) laid over slippery ice.
static func boardwalk_tile() -> ArrayMesh:
	return PropKit.cached("boardwalk_tile", func(k: PropKit) -> void:
		k.rough = 0.9
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.16, 0.03, 2.0), Vector3(s * 0.72, 0.012, 0), Color("#8A5F3E"), 0.008)
		for i in 5:
			var tone: Color = [Color("#D9A369"), Color("#CB9258"), Color("#E0AE76"), Color("#C88F56"), Color("#D69E64")][i]
			k.box(Vector3(1.86, 0.045, 0.36), Vector3(0.02 * ((i * 3) % 5 - 2), 0.036, -0.8 + i * 0.4), tone, 0.016)
			for s in [-1.0, 1.0]:
				k.ball(0.028, Vector3(s * 0.72, 0.057, -0.8 + i * 0.4), Color("#7D5638"), Vector3(1, 0.4, 1)))


## Glittering ice shards standing in a drift.
static func ice_shards(k: PropKit, at: Vector3, s: float, turn: float) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.rough = 0.2
	for i in 5:
		var a := TAU * i / 5.0
		k.crystal(0.16 + 0.05 * (i % 2), 0.8 + 0.35 * ((i * 3) % 4) / 3.0, Vector3(cos(a) * 0.22, 0, sin(a) * 0.22), Color("#9FDCF7").lightened(0.1 * (i % 3)), 0.12, Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45))
	k.crystal(0.22, 1.45, Vector3.ZERO, Color("#7FCBF0"), 0.12)
	k.rough = 0.95
	for i in 6:
		var a := TAU * i / 6.0 + 0.4
		k.ball(0.26, Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.5), Color("#F7FBFF"), Vector3(1.3, 0.5, 1.1))
	k.pop()


# --- Sky -------------------------------------------------------------------------------

## A hot-air balloon; `at` is the bottom of its basket.
static func balloon(k: PropKit, at: Vector3, s: float, colors: Array[Color], turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.rough = 0.6
	k.gores(_p([0.2, 1.05, 0.34, 1.2, 0.7, 1.72, 0.98, 2.25, 1.06, 2.68, 0.98, 3.1, 0.74, 3.48, 0.38, 3.72, 0, 3.8]), 12, Vector3.ZERO, colors, Vector3.ZERO, 0.08)
	k.torus(0.2, 0.035, Vector3(0, 1.06, 0), Color("#FFD15C"))
	k.lathe(_p([0, 3.78, 0.12, 3.78, 0.1, 3.86, 0, 3.9]), Vector3.ZERO, Color("#FFD15C"))
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		k.tube(PackedVector3Array([Vector3(cos(a) * 0.3, 0.5, sin(a) * 0.3), Vector3(cos(a) * 0.2, 1.06, sin(a) * 0.2)]), 0.014, Color("#7A5236"), 0.0, -1.0, true)
	k.lathe(_p([0, 0, 0.26, 0, 0.3, 0.05, 0.36, 0.5, 0.31, 0.52, 0.28, 0.44, 0, 0.42]), Vector3.ZERO, Color("#C98A54"))
	k.torus(0.345, 0.045, Vector3(0, 0.5, 0), Color("#8A5A3A"))
	k.torus(0.305, 0.02, Vector3(0, 0.2, 0), Color("#A66F43"))
	k.ball(0.07, Vector3(0, 0.98, 0), Color("#FFB347"), Vector3(1, 1.6, 1), 0.9)
	k.pop()


## A friendly sky jellyfish: a frilled bell with a face and ribbon arms.
static func sky_jelly(tint: Color) -> ArrayMesh:
	return PropKit.cached("sky_jelly" + tint.to_html(), func(k: PropKit) -> void:
		k.rough = 0.35
		var pale := tint.lightened(0.45)
		k.lathe(_p([0, -0.04, 0.42, -0.02, 0.62, 0.04, 0.66, 0.16, 0.6, 0.42, 0.42, 0.66, 0.2, 0.78, 0, 0.81]), Vector3.ZERO, tint, 0.18)
		for i in 10:
			var a := TAU * i / 10.0
			k.ball(0.14, Vector3(cos(a) * 0.57, 0.03, sin(a) * 0.57), pale, Vector3(1, 0.75, 1), 0.15)
		for i in 5:
			var a := TAU * i / 5.0 + 0.6
			k.ball(0.085, Vector3(cos(a) * 0.4, 0.62, sin(a) * 0.4), pale, Vector3(1, 0.5, 1), 0.3, Vector3(sin(a) * 0.7, 0, -cos(a) * 0.7))
		for s in [-1.0, 1.0]:
			k.ball(0.07, Vector3(s * 0.19, 0.3, 0.605), Color("#2B1F4D"), Vector3(0.85, 1.15, 0.5))
			k.ball(0.022, Vector3(s * 0.19 - 0.02, 0.335, 0.64), Color.WHITE, Vector3.ONE, 0.6)
			k.ball(0.06, Vector3(s * 0.33, 0.21, 0.565), Color("#FF8FB0"), Vector3(1, 0.6, 0.4))
		k.tube(PackedVector3Array([Vector3(-0.06, 0.225, 0.635), Vector3(0, 0.195, 0.645), Vector3(0.06, 0.225, 0.635)]), 0.014, Color("#2B1F4D"))
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			var pts := PackedVector3Array()
			for j in 5:
				var f := j / 4.0
				pts.append(Vector3(cos(a) * (0.36 - 0.1 * f), -f * (0.75 + 0.25 * (i % 2)), sin(a) * (0.36 - 0.1 * f)) + Vector3(sin(f * 5.0 + i) * 0.09 * f, 0, cos(f * 4.0 + i) * 0.09 * f))
			k.tube(pts, 0.06, tint.lerp(pale, 0.5), 0.15, 0.018), false)


# --- Fire and rock ---------------------------------------------------------------------

## Scene props that are placed by name (PaletteModel's `asset`), or null.
static func built(asset: String) -> ArrayMesh:
	match asset:
		"cooling_vent":
			return PropKit.cached("cooling_vent", _cooling_vent)
	return null


## A frosty floor fan under a grille.
static func _cooling_vent(k: PropKit) -> void:
	var steel := Color("#8FA6C9")
	k.rough = 0.35
	k.lathe(_p([0, 0.0, 0.74, 0.0, 0.74, 0.05, 0.66, 0.1, 0.56, 0.1, 0.54, 0.05, 0, 0.05]), Vector3.ZERO, steel)
	k.lathe(_p([0, 0.05, 0.55, 0.05, 0.55, 0.055, 0, 0.06]), Vector3.ZERO, Color("#26344F"))
	for i in 5:
		var a := TAU * i / 5.0
		k.box(Vector3(0.4, 0.02, 0.2), Vector3(cos(a) * 0.27, 0.075, -sin(a) * 0.27), Color("#8FE0FF"), 0.01, 0.45, Vector3(0.25, a, 0))
	k.ball(0.09, Vector3(0, 0.08, 0), Color("#E6F6FF"), Vector3(1, 0.6, 1), 0.2)
	for i in 3:
		var off := (i - 1) * 0.3
		k.box(Vector3(sqrt(0.36 - off * off) * 2.0, 0.035, 0.055), Vector3(0, 0.115, off), Color("#DCE6F2"), 0.012)
	k.box(Vector3(0.055, 0.035, 1.2), Vector3(0, 0.112, 0), Color("#DCE6F2"), 0.012)
	k.rough = 0.95
	for i in 4:   # frost gathering on the rim
		var a := TAU * i / 4.0 + 0.6
		k.ball(0.15, Vector3(cos(a) * 0.68, 0.06, sin(a) * 0.68), Color("#D8F2FF"), Vector3(1.4, 0.6, 1.0), 0.4, Vector3(0, -a + PI * 0.5, 0))
		k.ball(0.09, Vector3(cos(a + 0.3) * 0.7, 0.06, sin(a + 0.3) * 0.7), Color("#D8F2FF"), Vector3(1.2, 0.6, 1.0), 0.4)


## A cold pipe `length` long (along z) on steel feet, with a valve wheel.
static func cooling_pipe(k: PropKit, length: float) -> void:
	var ice := Color("#9FD3EA")
	var steel := Color("#8E9BB4")
	k.rough = 0.35
	k.tube(PackedVector3Array([Vector3(0, 0.17, -length * 0.5 + 0.05), Vector3(0, 0.17, length * 0.5 - 0.05)]), 0.115, ice, 0.12, -1.0, true, 14)
	var n := maxi(2, roundi(length / 2.0))
	for i in n + 1:
		var z := (float(i) / n - 0.5) * (length - 0.3)
		k.push(Vector3(0, 0.17, z), Vector3(PI * 0.5, 0, 0))
		k.cyl(0.165, 0.165, 0.07, Vector3(0, 0.045, 0), steel, 0.0, Vector3.ZERO, 0.02)
		k.cyl(0.165, 0.165, 0.07, Vector3(0, -0.045, 0), steel, 0.0, Vector3.ZERO, 0.02)
		k.pop()
		k.box(Vector3(0.36, 0.09, 0.16), Vector3(0, 0.045, z), Color("#4C5570"), 0.03)
	for i in n:   # a stripe of light and a drip of frost between the flanges
		var z := ((i + 0.5) / n - 0.5) * (length - 0.3)
		k.torus(0.117, 0.014, Vector3(0, 0.17, z - 0.24), Color("#E8FAFF"), 0.5, Vector3(PI * 0.5, 0, 0))
		k.torus(0.117, 0.014, Vector3(0, 0.17, z + 0.24), Color("#E8FAFF"), 0.5, Vector3(PI * 0.5, 0, 0))
		k.ball(0.11, Vector3(0.03 * (i % 3 - 1), 0.27, z), Color("#D8F2FF"), Vector3(0.9, 0.42, 1.7), 0.4)
	# The valve, off-centre so it doesn't sit in the way of the frost.
	var at := (0.5 / n) * (length - 0.3)
	k.cyl(0.04, 0.04, 0.2, Vector3(0, 0.33, at), steel)
	k.torus(0.15, 0.028, Vector3(0, 0.43, at), Color("#E84855"))
	for i in 2:
		k.box(Vector3(0.28, 0.025, 0.035), Vector3(0, 0.43, at), Color("#E84855"), 0.01, 0.0, Vector3(0, PI * 0.5 * i + 0.4, 0))
	k.ball(0.04, Vector3(0, 0.44, at), Color("#FFD15C"))


## A volcano `r` wide and `h` tall with ridges and glowing streams.
static func volcano(k: PropKit, at: Vector3, r: float, h: float, turn: float = 0.0, streams: int = 4) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.rough = 0.95
	var rock := Color("#6F515F")
	var side := func(f: float) -> Vector2: return Vector2(r * (0.27 + 0.73 * pow(f, 1.55)), h * (1.0 - f))
	var outline := PackedVector2Array([Vector2(0, -0.1), Vector2(r * 1.01, -0.1)])
	for j in 9:
		outline.append(side.call(1.0 - j / 8.0))
	outline.append_array(PackedVector2Array([Vector2(r * 0.235, h * 1.015), Vector2(r * 0.19, h * 0.95), Vector2(0, h * 0.92)]))
	k.lathe(outline, Vector3.ZERO, rock, 0.0, Vector3.ZERO, 26)
	var on_slope := func(a: float, f: float, lift: float) -> Vector3:
		var s: Vector2 = side.call(f)
		return Vector3(cos(a) * (s.x + lift), s.y + lift * 0.5, sin(a) * (s.x + lift))
	for i in 11:
		var a := TAU * i / 11.0 + 0.15 * (i % 3)
		var pts := PackedVector3Array()
		for j in 6:
			pts.append(on_slope.call(a + sin(j * 1.4 + i) * 0.05, 0.02 + 0.96 * j / 5.0, -r * 0.012 * j / 5.0))
		k.tube(pts, r * 0.035, rock.darkened(0.08 + 0.07 * (i % 3)), 0.0, r * 0.1)
	k.torus(r * 0.255, r * 0.04, Vector3(0, h * 1.0, 0), rock.lightened(0.12), 0.0, Vector3.ZERO, Vector3(1, 0.8, 1))
	k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(r * 0.215, 0), Vector2(r * 0.1, h * 0.012), Vector2(0, h * 0.014)]), Vector3(0, h * 0.945, 0), Color("#FFB648"), 1.0)
	for i in streams:   # facing the diner
		var a := PI * 0.5 + (i - (streams - 1) * 0.5) * 0.62
		var reach: float = [0.92, 0.6, 0.98, 0.72][i % 4]
		var pts := PackedVector3Array()
		var inner := PackedVector3Array()
		for j in 7:
			var f := reach * j / 6.0
			var bend := a + sin(j * 1.25 + i * 2.0) * 0.07 * (1.0 - f * 0.5)
			pts.append(on_slope.call(bend, f, r * 0.012))
			inner.append(on_slope.call(bend, f, r * 0.034))
		k.tube(pts, r * 0.032, Color("#FF6A1F"), 0.85, r * 0.045)
		k.tube(inner, r * 0.014, Color("#FFC24D"), 1.0, r * 0.024)
		k.ball(r * 0.075, on_slope.call(a + sin(7.5 + i * 2.0) * 0.07 * (1.0 - reach * 0.5), reach, 0.0), Color("#FF6A1F"), Vector3(1.2, 0.5, 1.2), 0.85)
	k.pop()


## Six-sided basalt columns, standing close together.
static func basalt(k: PropKit, at: Vector3, s: float, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * s)
	k.rough = 0.95
	var tall := [1.5, 0.95, 1.2, 0.55, 0.8, 0.4, 0.65]
	for i in 7:
		var a := TAU * i / 6.0
		var foot := Vector3.ZERO if i == 0 else Vector3(cos(a), 0, sin(a)) * 0.57
		var tone := Color("#6A4E5C").darkened(0.06 * (i % 3))
		k.cyl(0.325, 0.325, tall[i], foot + Vector3(0, tall[i] * 0.5, 0), tone, 0.0, Vector3(0, PI / 6.0, 0), 0.05, 6)
		k.cyl(0.25, 0.25, 0.02, foot + Vector3(0, tall[i], 0), tone.lightened(0.14), 0.0, Vector3(0, PI / 6.0, 0), 0.008, 6)
	k.pop()


## A puddle of lava in a ring of rocks.
static func lava_pool(k: PropKit, at: Vector3, r: float, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.rough = 0.95
	k.lathe(_p([0, 0.03, r, 0.03, r * 0.98, 0.05, 0, 0.06]), Vector3.ZERO, Color("#FF6A1F"), 0.85)
	k.lathe(_p([0, 0.06, r * 0.66, 0.06, r * 0.6, 0.07, 0, 0.075]), Vector3(r * 0.08, 0, r * 0.05), Color("#FFAE3D"), 0.95)
	for i in 3:
		k.ball(r * 0.1, Vector3(cos(i * 2.3) * r * 0.4, 0.07, sin(i * 2.3) * r * 0.36), Color("#FFD978"), Vector3(1, 0.45, 1), 1.0)
	var n := roundi(r * 11.0)
	for i in n:
		var a := TAU * i / n
		k.rock(r * (0.2 + 0.07 * (i % 3)), Vector3(cos(a) * r * 1.04, 0.02, sin(a) * r * 1.04), Color("#5F4552").darkened(0.08 * (i % 2)), Vector3(1.1, 0.75, 1.1), i, a)
	k.pop()


## A stone bowl of fire on a stubby foot.
static func fire_bowl(k: PropKit, at: Vector3, s: float = 1.0) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * s)
	k.rough = 0.9
	var stone := Color("#7A5C69")
	k.lathe(_p([0, 0, 0.34, 0, 0.32, 0.1, 0.16, 0.18, 0.15, 0.36, 0.3, 0.46, 0.44, 0.66, 0.46, 0.74, 0.38, 0.74, 0.3, 0.64, 0, 0.6]), Vector3.ZERO, stone)
	k.torus(0.42, 0.045, Vector3(0, 0.74, 0), Color("#D9A35B"))
	k.lathe(_p([0, 0.6, 0.34, 0.64, 0.3, 0.7, 0, 0.72]), Vector3.ZERO, Color("#FF5A1F"), 0.8)
	for i in 6:   # flames licking up
		var a := TAU * i / 6.0
		var tall: float = [0.5, 0.38, 0.46, 0.34, 0.52, 0.4][i]
		k.lathe(_p([0, 0, 0.1, 0.05, 0.11, 0.14, 0.05, tall * 0.65, 0, tall]), Vector3(cos(a) * 0.17, 0.66, sin(a) * 0.17), Color("#FF8A2E"), 0.85, Vector3(sin(a) * 0.22, 0, -cos(a) * 0.22))
	k.lathe(_p([0, 0, 0.12, 0.06, 0.13, 0.18, 0.06, 0.46, 0, 0.68]), Vector3(0, 0.66, 0), Color("#FFD35C"), 1.0)
	k.pop()


## The Galactic HQ beacon's tower (its lights are a mesh of their own).
static func hq_tower(k: PropKit) -> void:
	var cream := Color("#F3EADB")
	var navy := Color("#39446E")
	var red := Color("#E84855")
	k.rough = 0.45
	k.lathe(_p([0, 0, 1.36, 0, 1.36, 0.14, 1.24, 0.22, 1.2, 0.34, 0.95, 0.42, 0, 0.42]), Vector3.ZERO, navy)
	k.torus(1.29, 0.045, Vector3(0, 0.2, 0), Color("#FFD15C"))
	k.lathe(_p([0, 0.42, 0.74, 0.42, 0.6, 0.62, 0.45, 1.15, 0.39, 1.8, 0.42, 2.15, 0.5, 2.3, 0, 2.3]), Vector3.ZERO, cream)
	k.torus(0.465, 0.055, Vector3(0, 1.08, 0), red, 0.0, Vector3.ZERO, Vector3(1, 1.3, 1))
	k.torus(0.4, 0.05, Vector3(0, 1.86, 0), red, 0.0, Vector3.ZERO, Vector3(1, 1.3, 1))
	for i in 4:   # buttresses
		k.push(Vector3.ZERO, Vector3(0, TAU * i / 4.0 + PI * 0.25, 0))
		k.plate(PackedVector2Array([Vector2(0.42, 0.4), Vector2(1.08, 0.4), Vector2(1.0, 0.62), Vector2(0.62, 1.0), Vector2(0.47, 1.62), Vector2(0.36, 1.62)]), 0.13, Vector3.ZERO, red, 0.04)
		k.pop()
	k.lathe(_p([0, 2.26, 0.34, 2.28, 0.72, 2.56, 0.88, 2.86, 0.9, 2.93, 0.83, 2.93, 0.62, 2.66, 0.3, 2.46, 0, 2.44]), Vector3.ZERO, navy.lightened(0.12))
	k.torus(0.865, 0.045, Vector3(0, 2.93, 0), Color("#FFD15C"))
	k.push(Vector3(0, 1.45, 0.41), Vector3(-0.08, 0, 0))
	k.plate(PropKit.circle(0.27), 0.07, Vector3.ZERO, navy, 0.02)
	k.plate(PropKit.star(5, 0.19, 0.085), 0.06, Vector3(0, 0, 0.05), Color("#FFD15C"), 0.02, 0.15)
	k.pop()


## Its lamps: dark glass until it's switched on.
static func hq_lights(k: PropKit, on: bool) -> void:
	var glass := Color("#4FF0DC") if on else Color("#4C6B78")
	var shine := 0.9 if on else 0.0
	k.rough = 0.25
	k.lathe(_p([0, 2.44, 0.16, 2.46, 0.2, 2.6, 0.12, 2.72, 0, 2.72]), Vector3.ZERO, Color("#DCE6F2"))
	k.ball(0.27, Vector3(0, 2.95, 0), glass, Vector3.ONE, shine)
	k.torus(0.425, 0.035, Vector3(0, 1.45, 0), glass, shine, Vector3.ZERO, Vector3(1, 1.4, 1))
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		k.ball(0.055, Vector3(cos(a) * 1.22, 0.31, sin(a) * 1.22), glass, Vector3(1, 0.8, 1), shine)


## A glowing space rock with a coin stuck in it.
static func credit_meteor() -> ArrayMesh:
	return PropKit.cached("credit_meteor", func(k: PropKit) -> void:
		k.rough = 0.9
		k.rock(0.4, Vector3(0, 0.24, 0), Color("#5B4552"), Vector3(1.15, 0.85, 1.05), 2, 0.4)
		for i in 5:
			var a := TAU * i / 5.0 + 0.5
			k.ball(0.075, Vector3(cos(a) * 0.36, 0.24 + 0.05 * (i % 2), sin(a) * 0.34), Color("#FF8A2E"), Vector3(1.2, 0.6, 1.2), 0.9)
		k.rough = 0.3
		k.push(Vector3(0, 0.72, 0), Vector3(-0.35, 0.25, 0.12))
		k.plate(PropKit.circle(0.27, 24), 0.09, Vector3.ZERO, Color("#FFC83D"), 0.03, 0.15)
		k.plate(PropKit.circle(0.2, 24), 0.1, Vector3.ZERO, Color("#FFDF7A"), 0.02, 0.15)
		k.plate(PropKit.star(5, 0.13, 0.06), 0.13, Vector3.ZERO, Color("#F2A51F"), 0.02, 0.1)
		k.pop())
