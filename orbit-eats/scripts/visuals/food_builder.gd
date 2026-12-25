class_name FoodBuilder
extends RefCounted
## Every dish of planets 5-14 and the weekend diners, drawn with PropKit: one
## small merged mesh each, about 0.27 m wide and 0.2 m tall so they stack
## neatly on a tray. The front faces -Z.

const IDS: Array[String] = [
	"kelp_burger", "bubble_tea", "pearl_sushi", "coral_chips", "reef_platter",
	"cactus_taco", "mirage_lemonade", "sand_kebab", "dune_donut", "oasis_feast",
	"bolt_burger", "charge_cola", "plasma_pie", "static_fries", "storm_meal",
	"shroom_burger", "spore_soda", "truffle_bowl", "moss_rolls", "grove_feast",
	"bolt_nugget", "oil_shake", "cog_cake", "piston_pie", "factory_feast",
	"gummy_burger", "fizz_float", "taffy_twist", "sprinkle_cone", "sugar_feast",
	"swamp_burger", "gloop_juice", "gumbo_bowl", "frog_fritters", "bayou_boil",
	"prism_burger", "crystal_soda", "geode_pie", "gem_drops", "prism_platter",
	"nova_burger", "stardust_shake", "comet_kebab", "galaxy_donut", "cosmos_feast",
	"singularity_burger", "warp_cola", "quasar_pie", "dark_matter_fries", "horizon_feast",
	"comet_dog", "stardust_lemonade", "carnival_fries",
	"double_burger", "starlight_shake", "popcorn_fries",
	"comet_bao", "nebula_tea", "star_skewers",
]

const CREAM := Color("#FFF6E6")
const CHINA := Color("#F6F9FC")
const BUN := Color("#F0A65A")
const PATTY := Color("#7B4730")
const WOOD := Color("#D9A96B")
const GREEN := Color("#6CC24A")
const RED := Color("#E8404F")
const YELLOW := Color("#FFD23F")
const NONE := Color(0, 0, 0, 0)


static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	PropKit.place(mesh(id), root, "Dish", true)
	return root


static func mesh(id: String) -> ArrayMesh:
	return PropKit.cached("food_" + id, func(k: PropKit) -> void:
		k.detail = 0.72
		k.rough = 0.55
		(FoodBuilder as GDScript).call("_" + id, k), false)


# --- Shared parts ----------------------------------------------------------------------

static func _p(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


static func _bun(k: PropKit, color: Color, r: float = 0.128) -> void:
	k.lathe(_p([0, 0, r * 0.86, 0, r, 0.018, r, 0.038, r * 0.9, 0.048, 0, 0.048]), Vector3.ZERO, color)


static func _bun_top(k: PropKit, y: float, color: Color, h: float = 0.1, seeds: Color = CREAM, r: float = 0.134) -> void:
	k.lathe(_p([0, y, r * 0.94, y, r * 1.02, y + 0.018, r * 0.93, y + h * 0.55, r * 0.6, y + h * 0.9, 0, y + h]), Vector3.ZERO, color)
	if seeds.a <= 0.0:
		return
	for i in 8:
		var a := i * 2.39996
		var f := 0.16 + 0.085 * i
		var top := 1.0 - f / 6.0 if f < 0.6 else 0.9 - 0.35 * (f - 0.6) / 0.33
		k.ball(0.012, Vector3(cos(a) * r * f, y + h * top, sin(a) * r * f), seeds, Vector3(1, 0.6, 1.5), 0.0, Vector3(0, a, 0))


static func _patty(k: PropKit, y: float, color: Color, r: float = 0.13, h: float = 0.034) -> void:
	k.cyl(r, r, h, Vector3(0, y, 0), color, 0.0, Vector3.ZERO, 0.014)


## Crinkly lettuce (or slime, kelp, jelly...).
static func _leafy(k: PropKit, y: float, color: Color, r: float = 0.142, waves: int = 7) -> void:
	var pts := PackedVector2Array()
	for i in waves * 4:
		var a := TAU * i / (waves * 4)
		pts.append(Vector2.from_angle(a) * (r + sin(a * waves) * 0.012))
	k.plate(pts, 0.016, Vector3(0, y, 0), color, 0.005, 0.0, Vector3(PI * 0.5, 0, 0))


static func _cheese(k: PropKit, y: float, color: Color = YELLOW, turn: float = 0.5) -> void:
	k.box(Vector3(0.205, 0.012, 0.205), Vector3(0, y, 0), color, 0.004, 0.0, Vector3(0, turn, 0))


static func _cup(k: PropKit, color: Color, drink: Color, h: float = 0.19, r0: float = 0.07, r1: float = 0.096) -> void:
	k.lathe(_p([0, 0, r0, 0, r0 + 0.006, 0.012, r1, h - 0.012, r1 + 0.007, h - 0.004, r1 + 0.004, h + 0.004, r1 - 0.012, h + 0.002, r1 - 0.016, h - 0.014, 0, h - 0.014]), Vector3.ZERO, color, 0.0, Vector3.ZERO, 14)
	k.cyl(r1 - 0.013, r1 - 0.013, 0.012, Vector3(0, h - 0.009, 0), drink)


## A coloured band round a cup, from height y0 to y1.
static func _band(k: PropKit, y0: float, y1: float, color: Color, emit: float = 0.0, h: float = 0.19, r0: float = 0.07, r1: float = 0.096) -> void:
	var a := lerpf(r0 + 0.006, r1, y0 / h) + 0.004
	var b := lerpf(r0 + 0.006, r1, y1 / h) + 0.004
	k.lathe(_p([a - 0.006, y0, a, y0 + 0.002, b, y1 - 0.002, b - 0.006, y1]), Vector3.ZERO, color, emit, Vector3.ZERO, 14)


static func _straw(k: PropKit, color: Color, base: float = 0.17, lean: float = 0.05, length: float = 0.13, r: float = 0.011) -> void:
	k.tube(PackedVector3Array([Vector3(0.02, base, 0.01), Vector3(0.02 + lean, base + length, 0.01)]), r, color, 0.0, -1.0, true, 6)


## Whipped cream (or soft ice) in three shrinking rings with a peak.
static func _swirl(k: PropKit, y: float, r: float, color: Color, other: Color = NONE) -> void:
	for i in 3:
		var f := 1.0 - i * 0.3
		k.torus(r * 0.5 * f, r * 0.5 * f, Vector3(0, y + i * r * 0.46, 0), color if i % 2 == 0 or other.a <= 0.0 else other, 0.0, Vector3.ZERO, Vector3(1, 0.8, 1))
	k.cyl(r * 0.24, 0.004, r * 0.55, Vector3(0, y + r * 1.5, 0), color)


static func _cherry(k: PropKit, at: Vector3, r: float = 0.022) -> void:
	k.ball(r, at, RED)
	k.tube(PackedVector3Array([at + Vector3(0, r * 0.7, 0), at + Vector3(r * 0.5, r * 2.0, 0), at + Vector3(r * 1.4, r * 2.6, 0)]), 0.0045, Color("#5B8C3A"), 0.0, -1.0, false, 5)


## A round citrus slice standing on a rim.
static func _citrus(k: PropKit, at: Vector3, r: float, rind: Color, flesh: Color, turn: float = 0.4) -> void:
	k.push(at, Vector3(PI * 0.5, 0, turn))
	k.cyl(r, r, 0.014, Vector3.ZERO, rind, 0.0, Vector3.ZERO, 0.004)
	k.cyl(r * 0.8, r * 0.8, 0.018, Vector3.ZERO, flesh, 0.0, Vector3.ZERO, 0.003)
	k.pop()


## A fries carton with a scooped front.
static func _carton(k: PropKit, color: Color, inside: Color, w: float = 0.2, d: float = 0.11, h: float = 0.15) -> void:
	k.box(Vector3(w * 0.9, h * 0.66, d), Vector3(0, h * 0.33, 0), color, 0.01)
	for side: float in [-1.0, 1.0]:
		var top := h * (0.86 if side < 0.0 else 1.12)
		var dip := h * (0.26 if side < 0.0 else -0.12)
		var pts := PackedVector2Array([Vector2(-w * 0.43, 0), Vector2(w * 0.43, 0)])
		for i in 7:
			var f := i / 6.0
			pts.append(Vector2(lerpf(w * 0.52, -w * 0.52, f), top - sin(PI * f) * dip))
		k.plate(pts, 0.012, Vector3(0, 0, side * d * 0.5), color, 0.003)
	k.box(Vector3(w * 0.84, 0.01, d * 0.9), Vector3(0, h * 0.66, 0), inside, 0.002)


static func _fries(k: PropKit, color: Color, tip: Color = NONE, y: float = 0.12, w: float = 0.075) -> void:
	for i in 9:
		var x := lerpf(-w, w, (i % 5) / 4.0) + (0.008 if i > 4 else 0.0)
		var z := -0.022 if i < 5 else 0.024
		var lean := Vector3(sin(i * 2.1) * 0.16, i * 0.4, -x * 2.2)
		var tall := 0.115 + 0.018 * (i % 3)
		k.box(Vector3(0.024, tall, 0.024), Vector3(x, y + tall * 0.25, z), color, 0.005, 0.0, lean)
		if tip.a > 0.0:
			k.push(Vector3(x, y + tall * 0.25, z), lean)
			k.box(Vector3(0.026, 0.03, 0.026), Vector3(0, tall * 0.42, 0), tip, 0.005, 0.7)
			k.pop()


static func _wedge(r: float, half: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0, r * 0.56)])
	for i in 7:
		out.append(Vector2(0, r * 0.56) + Vector2.from_angle(-PI * 0.5 - half + 2.0 * half * i / 6.0) * r)
	return out


## A slice of pie, its point to the front, a fat crust at the back.
static func _pie(k: PropKit, crust: Color, filling: Color, top: Color, emit: float = 0.0) -> void:
	var flat := Vector3(-PI * 0.5, 0, 0)
	k.plate(_wedge(0.29, 0.44), 0.03, Vector3(0, 0.016, 0), crust, 0.008, 0.0, flat)
	k.plate(_wedge(0.272, 0.43), 0.055, Vector3(0, 0.055, 0.0), filling, 0.006, emit, flat)
	k.plate(_wedge(0.28, 0.43), 0.022, Vector3(0, 0.09, 0.0), top, 0.008, 0.0, flat)
	var rim := PackedVector3Array()
	for i in 6:
		var a := -PI * 0.5 - 0.41 + 0.82 * i / 5.0
		rim.append(Vector3(cos(a) * 0.282, 0.088, -(0.29 * 0.56 + sin(a) * 0.282)))
	k.tube(rim, 0.028, crust, 0.0, -1.0, false, 8)


static func _donut(k: PropKit, dough: Color, icing: Color, sprinkles: Array[Color], emit: float = 0.0) -> void:
	k.torus(0.084, 0.052, Vector3(0, 0.05, 0), dough)
	k.torus(0.084, 0.05, Vector3(0, 0.066, 0), icing, 0.0, Vector3.ZERO, Vector3(1, 0.88, 1))
	for i in 13:
		var a := i * 2.39996
		var off := sin(i * 1.9) * 0.028
		var rr := 0.084 + off
		k.box(Vector3(0.024, 0.009, 0.009), Vector3(cos(a) * rr, 0.068 + sqrt(0.0019 - off * off), sin(a) * rr), sprinkles[i % sprinkles.size()], 0.003, 0.15 + emit, Vector3(0, i * 1.3, 0))


static func _dish(k: PropKit, color: Color = CHINA, rim: Color = NONE, emit: float = 0.0) -> void:
	k.lathe(_p([0, 0, 0.09, 0, 0.155, 0.02, 0.163, 0.029, 0.153, 0.033, 0.1, 0.018, 0, 0.018]), Vector3.ZERO, color, 0.0, Vector3.ZERO, 20)
	if rim.a > 0.0:
		k.torus(0.158, 0.007, Vector3(0, 0.031, 0), rim, emit)


static func _bowl(k: PropKit, color: Color, soup: Color, band: Color = NONE) -> void:
	k.lathe(_p([0, 0, 0.062, 0, 0.066, 0.014, 0.11, 0.045, 0.138, 0.092, 0.142, 0.1, 0.13, 0.102, 0.12, 0.086, 0, 0.086]), Vector3.ZERO, color, 0.0, Vector3.ZERO, 18)
	if band.a > 0.0:
		k.torus(0.134, 0.008, Vector3(0, 0.084, 0), band)
	k.cyl(0.124, 0.124, 0.012, Vector3(0, 0.09, 0), soup)


static func _shrimp(k: PropKit, at: Vector3, turn: float, color: Color = Color("#FF8A73"), size: float = 1.0) -> void:
	k.push(at, Vector3(0, turn, 0), Vector3.ONE * size)
	var pts := PackedVector3Array()
	for i in 6:
		var a := -0.6 + i * 0.75
		pts.append(Vector3(cos(a) * 0.034, 0.0, sin(a) * 0.034))
	k.tube(pts, 0.021, color, 0.0, 0.01, false, 7)
	for s in [-1.0, 1.0]:
		k.leaf(0.036, 0.024, 0.2, pts[5], Vector3(0, 2.6 + s * 0.4, 0), color.darkened(0.15))
	k.pop()


static func _bolt(h: float) -> PackedVector2Array:
	return AlienBuilder._bolt(h)


static func _shroom(k: PropKit, at: Vector3, size: float, cap: Color, dots: Color, stem: Color = CREAM) -> void:
	k.push(at, Vector3.ZERO, Vector3.ONE * size)
	k.cyl(0.026, 0.02, 0.06, Vector3(0, 0.03, 0), stem)
	k.lathe(_p([0, 0.05, 0.055, 0.048, 0.062, 0.062, 0.045, 0.095, 0, 0.108]), Vector3.ZERO, cap)
	for i in 4:
		var a := i * 1.6
		k.ball(0.011, Vector3(cos(a) * 0.042, 0.092 - 0.004 * i, sin(a) * 0.042), dots, Vector3(1, 0.6, 1))
	k.pop()


static func _cube(k: PropKit, at: Vector3, size: float, color: Color, turn: float = 0.3) -> void:
	k.box(Vector3.ONE * size, at, color, size * 0.18, 0.0, Vector3(turn, turn * 1.7, 0))


# --- Coral Cove --------------------------------------------------------------------------

static func _kelp_burger(k: PropKit) -> void:
	_bun(k, BUN)
	_leafy(k, 0.058, Color("#2FAE8E"))
	_patty(k, 0.08, PATTY)
	for i in 5:
		var a := TAU * i / 5.0 + 0.35
		k.leaf(0.12, 0.052, 1.3, Vector3(sin(a) * 0.09, 0.104, cos(a) * 0.09), Vector3(0.05, a, 0), Color("#46C79A"), Color("#1F8A6E"))
	k.cyl(0.118, 0.118, 0.016, Vector3(0, 0.105, 0), Color("#FF8A73"))
	_bun_top(k, 0.112, BUN, 0.092)
	k.ball(0.022, Vector3(0, 0.215, 0), Color("#FFF7EF"), Vector3.ONE, 0.2)


static func _bubble_tea(k: PropKit) -> void:
	_cup(k, Color("#F3C48E"), Color("#FBE3C4"))
	_band(k, 0.13, 0.184, Color("#FBE3C4"))
	for i in 11:
		var a := TAU * i / 11.0
		k.ball(0.019, Vector3(cos(a) * 0.069, 0.026 + 0.03 * (i % 2), sin(a) * 0.069), Color("#3A2430"))
	k.lathe(_p([0.09, 0.19, 0.104, 0.194, 0.102, 0.206, 0.082, 0.236, 0.04, 0.252, 0, 0.254]), Vector3.ZERO, Color("#E3F5F7"))
	_straw(k, Color("#FF6F86"), 0.24, 0.03, 0.09, 0.017)


static func _pearl_sushi(k: PropKit) -> void:
	k.box(Vector3(0.29, 0.022, 0.17), Vector3(0, 0.022, 0), WOOD, 0.008)
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.03, 0.02, 0.15), Vector3(s * 0.09, 0.008, 0), WOOD.darkened(0.2), 0.004)
	for c: Array in [[-0.088, -0.022], [0.002, 0.032], [0.09, -0.024]]:
		k.cyl(0.05, 0.05, 0.075, Vector3(c[0], 0.07, c[1]), Color("#1E4D3C"), 0.0, Vector3.ZERO, 0.006)
		k.cyl(0.043, 0.043, 0.08, Vector3(c[0], 0.071, c[1]), Color("#FFFDF8"), 0.0, Vector3.ZERO, 0.005)
		k.cyl(0.021, 0.021, 0.085, Vector3(c[0], 0.072, c[1]), Color("#FF7A62"), 0.0, Vector3.ZERO, 0.004)
		k.ball(0.019, Vector3(c[0], 0.128, c[1]), Color("#FFF2F6"), Vector3.ONE, 0.25)


static func _coral_chips(k: PropKit) -> void:
	_carton(k, Color("#27B9AC"), Color("#1B8F86"))
	k.torus(0.03, 0.006, Vector3(0, 0.052, -0.063), CREAM, 0.0, Vector3(PI * 0.5, 0, 0))
	for i in 7:
		var x := lerpf(-0.07, 0.07, i / 6.0)
		var z := 0.02 * (1.0 if i % 2 == 0 else -1.0)
		var c := Color("#FF8F75") if i % 2 == 0 else Color("#FFB08A")
		var top := Vector3(x * 1.5, 0.205 + 0.018 * (i % 3), z * 1.4)
		k.tube(PackedVector3Array([Vector3(x, 0.09, z), Vector3(x * 1.15, 0.15, z), top]), 0.014, c, 0.0, 0.012, false, 6)
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(x * 1.15, 0.15 + 0.012 * s, z), Vector3(x * 1.2 + s * 0.024, 0.185 + 0.014 * s, z)]), 0.01, c, 0.0, -1.0, true, 5)


static func _reef_platter(k: PropKit) -> void:
	_dish(k, CHINA, Color("#2A9D8F"))
	for i in 4:
		k.leaf(0.13, 0.05, 0.5, Vector3(0.02, 0.024, 0.02), Vector3(-0.12, -0.6 + i * 0.75, 0), Color("#3DBE8B"), Color("#1F7A68"))
	k.ball(1.0, Vector3(-0.045, 0.068, -0.02), Color("#FF9A3D"), Vector3(0.082, 0.044, 0.05))
	k.ball(1.0, Vector3(-0.045, 0.058, -0.028), Color("#FFE0B0"), Vector3(0.066, 0.032, 0.046))
	k.plate(_p([0, 0.01, 0.05, 0.04, 0.042, 0, 0.05, -0.04, 0, -0.01]), 0.018, Vector3(0.03, 0.07, -0.02), Color("#F2761B"), 0.005)
	k.ball(0.011, Vector3(-0.098, 0.08, -0.05), Color("#2B2235"))
	_shrimp(k, Vector3(0.072, 0.055, 0.06), 0.4)
	_shrimp(k, Vector3(0.085, 0.055, -0.045), 2.4)
	_citrus(k, Vector3(-0.03, 0.07, 0.07), 0.042, YELLOW, Color("#FFF3A8"), 0.3)


# --- Dune Diner --------------------------------------------------------------------------

static func _cactus_taco(k: PropKit) -> void:
	var half := PackedVector2Array()
	for i in 11:
		var a := PI * i / 10.0
		half.append(Vector2(cos(a) * 0.14, sin(a) * 0.135))
	for i in 9:
		var a := 0.25 + (PI - 0.5) * i / 8.0
		var at := Vector3(cos(a) * 0.108, 0.034 + sin(a) * 0.108, 0.01 * (1 if i % 2 == 0 else -1))
		match i % 3:
			0: k.ball(0.034, at, Color("#67B85F"), Vector3(1, 0.9, 1.1))
			1: k.ball(0.03, at, RED)
			2: k.leaf(0.07, 0.06, 0.6, at - Vector3(0, 0.02, 0.03), Vector3(-1.1, a, 0), Color("#A6DB6C"), Color("#6CC24A"))
	k.box(Vector3(0.19, 0.08, 0.045), Vector3(0, 0.055, 0), Color("#8A5236"), 0.02)
	for s in [-1.0, 1.0]:
		k.push(Vector3(0, 0.006, s * 0.02), Vector3(s * 0.27, 0, 0))
		k.plate(half, 0.016, Vector3.ZERO, Color("#F6CB72"), 0.005)
		for i in 5:
			k.ball(0.01, Vector3(sin(i * 2.3) * 0.085, 0.03 + 0.018 * i, s * 0.008), Color("#DFA34A"), Vector3(1, 1, 0.3))
		k.pop()


static func _mirage_lemonade(k: PropKit) -> void:
	_cup(k, Color("#FFE680"), Color("#FFF0A8"))
	_band(k, 0.0, 0.07, Color("#FFD23F"))
	for i in 2:
		_cube(k, Vector3(-0.035 + i * 0.05, 0.19, 0.03 - i * 0.045), 0.04, Color("#EFFBFF"), 0.4 + i)
	_citrus(k, Vector3(-0.088, 0.205, -0.01), 0.046, Color("#FFC61A"), Color("#FFF3A8"), 0.2)
	_straw(k, CREAM, 0.17, 0.05, 0.13, 0.008)
	# A little paper parasol.
	k.push(Vector3(0.07, 0.275, 0.01), Vector3(0, 0, -0.35))
	k.cyl(0.07, 0.004, 0.036, Vector3(0, 0, 0), Color("#FF7EB6"), 0.0, Vector3.ZERO, 0.004, 8)
	k.ball(0.008, Vector3(0, 0.022, 0), CREAM)
	k.pop()


static func _sand_kebab(k: PropKit) -> void:
	k.ball(1.0, Vector3(0, 0.012, 0), Color("#F2D09A"), Vector3(0.155, 0.014, 0.1))
	k.leaf(0.1, 0.07, 0.3, Vector3(-0.06, 0.022, 0.05), Vector3(0, -1.2, 0), GREEN, Color("#A6DB6C"))
	for r in 2:
		var z := -0.042 + r * 0.08
		var y := 0.056 + r * 0.012
		k.tube(PackedVector3Array([Vector3(-0.17, y, z), Vector3(0.17, y, z)]), 0.007, WOOD, 0.0, -1.0, true, 5)
		for i in 5:
			var x := -0.1 + i * 0.05
			match (i + r) % 3:
				0: _cube(k, Vector3(x, y, z), 0.056, Color("#9A5B38"), 0.12 * i)
				1: k.ball(1.0, Vector3(x, y, z), RED, Vector3(0.022, 0.034, 0.034))
				2: k.ball(1.0, Vector3(x, y, z), Color("#FFE9C9") if r == 0 else GREEN, Vector3(0.018, 0.035, 0.035))


static func _dune_donut(k: PropKit) -> void:
	_donut(k, Color("#E7B25A"), Color("#FF7EB6"), [CREAM, YELLOW, Color("#8BE0E8")])


static func _oasis_feast(k: PropKit) -> void:
	_dish(k, Color("#FFE9BF"), Color("#E0A53A"))
	k.ball(1.0, Vector3(-0.045, 0.04, 0.015), Color("#F7D37A"), Vector3(0.078, 0.052, 0.07))
	for i in 7:
		k.ball(0.011, Vector3(-0.045 + cos(i * 2.4) * 0.045, 0.086 - 0.003 * i, 0.015 + sin(i * 2.4) * 0.04), [RED, GREEN, Color("#8A5236")][i % 3])
	for i in 3:
		_cube(k, Vector3(0.062 + 0.022 * (i % 2), 0.05 + 0.024 * i, -0.02 + 0.03 * (i - 1)), 0.05, Color("#9A5B38"), 0.4 + i)
	for i in 3:
		k.ball(1.0, Vector3(-0.02 + i * 0.045, 0.04, -0.088 + 0.01 * i), Color("#6B2F4A"), Vector3(0.026, 0.02, 0.02))
	for i in 4:
		k.leaf(0.1, 0.034, 0.9, Vector3(0.0, 0.09, 0.05), Vector3(-0.75, -0.9 + i * 0.6, 0), GREEN, Color("#3F9150"))


# --- Volt Vista ----------------------------------------------------------------------------

static func _bolt_burger(k: PropKit) -> void:
	var bun := Color("#B565F2")
	_bun(k, bun)
	_patty(k, 0.062, Color("#4A3A66"))
	_leafy(k, 0.086, Color("#FFE94D"), 0.14, 6)
	k.cyl(0.126, 0.126, 0.016, Vector3(0, 0.102, 0), Color("#4FD8F0"), 0.3)
	_bun_top(k, 0.108, bun, 0.09, Color("#F0D6FF"))
	k.plate(_bolt(0.13), 0.026, Vector3(0, 0.232, 0), YELLOW, 0.006, 0.45)


static func _charge_cola(k: PropKit) -> void:
	k.lathe(_p([0, 0, 0.066, 0, 0.082, 0.016, 0.082, 0.172, 0.066, 0.19, 0.066, 0.196, 0.058, 0.196, 0.054, 0.186, 0, 0.186]), Vector3.ZERO, Color("#3B3270"))
	for y: float in [0.03, 0.15]:
		k.torus(0.081, 0.008, Vector3(0, y, 0), Color("#FFE94D"), 0.35)
	k.plate(_bolt(0.105), 0.02, Vector3(0, 0.09, -0.082), Color("#FFE94D"), 0.005, 0.5)
	k.plate(_bolt(0.105), 0.02, Vector3(0, 0.09, 0.082), Color("#FFE94D"), 0.005, 0.5)
	k.cyl(0.06, 0.06, 0.01, Vector3(0, 0.19, 0), Color("#CBD5E4"))
	k.cyl(0.024, 0.024, 0.018, Vector3(-0.012, 0.2, 0), Color("#E9EFF7"))
	_straw(k, Color("#E0AAFF"), 0.18, 0.05, 0.13)


static func _plasma_pie(k: PropKit) -> void:
	_pie(k, Color("#E9B56A"), Color("#A24BF0"), Color("#C78BFF"), 0.3)
	k.tube(PackedVector3Array([Vector3(-0.07, 0.106, 0.07), Vector3(0.05, 0.106, 0.035), Vector3(-0.035, 0.106, 0.0), Vector3(0.03, 0.106, -0.035), Vector3(0, 0.106, -0.085)]), 0.011, Color("#FFF04D"), 0.6, -1.0, true, 6)
	k.ball(0.03, Vector3(0, 0.125, 0.075), CREAM)
	k.ball(0.018, Vector3(0, 0.152, 0.075), Color("#FFF04D"), Vector3.ONE, 0.6)


static func _static_fries(k: PropKit) -> void:
	_carton(k, Color("#7B3FC4"), Color("#55288F"))
	k.plate(_bolt(0.085), 0.014, Vector3(0, 0.055, -0.064), Color("#FFE94D"), 0.004, 0.4)
	for i in 8:
		var x := lerpf(-0.072, 0.072, (i % 4) / 3.0) + 0.012 * (i / 4)
		var z := -0.022 if i < 4 else 0.024
		var pts := PackedVector3Array()
		for j in 6:
			pts.append(Vector3(x * (1.0 + j * 0.06) + (0.011 if j % 2 == 0 else -0.011), 0.085 + j * (0.022 + 0.002 * (i % 3)), z))
		k.tube(pts, 0.012, Color("#FFE24A") if i % 2 == 0 else Color("#FFF08A"), 0.12, -1.0, true, 5)


static func _storm_meal(k: PropKit) -> void:
	_dish(k, Color("#EADBFF"), Color("#8B45D8"))
	for c: Array in [[-0.055, 0.05, 0.01, 0.048], [-0.015, 0.06, 0.03, 0.042], [-0.06, 0.055, 0.055, 0.036], [-0.09, 0.044, 0.03, 0.034]]:
		k.ball(c[3], Vector3(c[0], c[1], c[2]), Color("#FBF6FF"))
	k.plate(_bolt(0.14), 0.024, Vector3(-0.045, 0.1, -0.028), Color("#FFDF38"), 0.006, 0.3, Vector3(-0.5, 0, 0.2))
	k.ball(1.0, Vector3(0.062, 0.062, -0.01), Color("#A9552F"), Vector3(0.052, 0.044, 0.06))
	k.tube(PackedVector3Array([Vector3(0.075, 0.066, 0.03), Vector3(0.1, 0.082, 0.1)]), 0.013, CREAM, 0.0, -1.0, true, 6)
	k.ball(0.02, Vector3(0.104, 0.086, 0.108), CREAM)
	for i in 3:
		k.ball(0.017, Vector3(-0.01 + i * 0.034, 0.036, -0.098 + 0.008 * i), Color("#6CE0A0"))


# --- Fungi Grove -----------------------------------------------------------------------------

static func _shroom_burger(k: PropKit) -> void:
	_bun(k, Color("#F3D8B4"))
	_leafy(k, 0.058, Color("#A6DB6C"))
	_patty(k, 0.08, Color("#6E4634"))
	k.lathe(_p([0, 0.1, 0.12, 0.094, 0.15, 0.106, 0.146, 0.135, 0.105, 0.185, 0.05, 0.208, 0, 0.212]), Vector3.ZERO, Color("#E2503F"))
	for i in 7:
		var a := i * 2.39996
		var f := 0.0 if i == 0 else 0.62
		k.ball(0.022 if i % 2 == 0 else 0.016, Vector3(cos(a) * 0.15 * f, 0.212 - f * f * 0.09, sin(a) * 0.15 * f), CREAM, Vector3(1, 0.5, 1))


static func _spore_soda(k: PropKit) -> void:
	_cup(k, Color("#EE6BA6"), Color("#FFC2DC"))
	_band(k, 0.05, 0.1, Color("#FFD9E8"))
	for i in 7:
		var a := i * 2.39996
		k.ball(0.028 - 0.002 * i, Vector3(cos(a) * 0.05 * (0.4 + 0.1 * i), 0.194 + 0.008 * (i % 2), sin(a) * 0.05 * (0.4 + 0.1 * i)), Color("#C9F08E") if i % 2 == 0 else Color("#FFF0F6"))
	_straw(k, CREAM, 0.18, 0.035, 0.08, 0.012)
	_shroom(k, Vector3(0.05, 0.235, 0.01), 0.75, Color("#8ACB4E"), CREAM)


static func _truffle_bowl(k: PropKit) -> void:
	_bowl(k, Color("#A9713F"), Color("#E9C48F"), Color("#7C4F2B"))
	for c: Array in [[-0.05, 0.108, 0.02, 0.046, 0], [0.045, 0.11, 0.035, 0.05, 1], [0.0, 0.112, -0.05, 0.048, 2], [0.005, 0.15, 0.0, 0.042, 3]]:
		k.rock(c[3], Vector3(c[0], c[1], c[2]), Color("#5B4038") if c[4] % 2 == 0 else Color("#6F4F43"), Vector3(1, 0.9, 1), c[4])
	for i in 3:
		k.leaf(0.075, 0.034, 0.5, Vector3(0.03, 0.17, 0.0), Vector3(-0.6, 0.6 + i * 1.2, 0), Color("#7CC95E"), Color("#B9E58B"))


static func _moss_rolls(k: PropKit) -> void:
	k.leaf(0.32, 0.22, 0.1, Vector3(0, 0.006, -0.16), Vector3.ZERO, Color("#8ACB4E"), Color("#5FA83E"), 0.02)
	for c: Array in [[-0.075, 0.062, -0.02], [0.075, 0.062, -0.02], [0.0, 0.062, 0.062], [0.0, 0.135, 0.0]]:
		var at := Vector3(c[0], c[1], c[2])
		k.cyl(0.046, 0.046, 0.12, at, Color("#4DA86D"), 0.0, Vector3(PI * 0.5, 0, 0), 0.01)
		k.cyl(0.034, 0.034, 0.126, at, CREAM, 0.0, Vector3(PI * 0.5, 0, 0), 0.004)
		k.cyl(0.016, 0.016, 0.131, at, Color("#EE5C9A"), 0.0, Vector3(PI * 0.5, 0, 0), 0.003)


static func _grove_feast(k: PropKit) -> void:
	_dish(k, Color("#C68B57"), Color("#8A5A35"))
	k.leaf(0.24, 0.17, 0.25, Vector3(-0.02, 0.026, -0.12), Vector3(0, 0.25, 0), Color("#8ACB4E"), Color("#5FA83E"), 0.03)
	_shroom(k, Vector3(-0.05, 0.03, 0.02), 1.25, Color("#E2503F"), CREAM)
	_shroom(k, Vector3(0.035, 0.03, 0.062), 0.85, Color("#E8A34A"), CREAM)
	for i in 5:
		k.ball(0.021, Vector3(0.05 + 0.024 * (i % 3), 0.045 + 0.028 * (i / 3), -0.05 + 0.03 * (i % 2)), Color("#5B5FD6") if i % 2 == 0 else Color("#D4437E"))


# --- Gearworks -------------------------------------------------------------------------------

static func _bolt_nugget(k: PropKit) -> void:
	_carton(k, Color("#566A82"), Color("#3C4B60"))
	k.plate(PropKit.gear(8, 0.038, 0.028), 0.014, Vector3(0, 0.055, -0.064), YELLOW, 0.004)
	k.cyl(0.013, 0.013, 0.018, Vector3(0, 0.055, -0.066), Color("#566A82"), 0.0, Vector3(PI * 0.5, 0, 0), 0.003)
	for i in 7:
		var at := Vector3(lerpf(-0.062, 0.062, (i % 4) / 3.0) + 0.02 * (i / 4), 0.128 + 0.036 * (i / 4), 0.018 * (1 if i % 2 == 0 else -1))
		var turn := Vector3(0.7 * sin(i * 1.9), i * 0.7, 0.7 * cos(i * 2.3))
		k.cyl(0.036, 0.036, 0.034, at, Color("#E9A53A") if i % 2 == 0 else Color("#F5BE5A"), 0.0, turn, 0.008, 6)
		k.push(at, turn)
		k.cyl(0.014, 0.014, 0.038, Vector3.ZERO, Color("#8F5A20"), 0.0, Vector3.ZERO, 0.002)
		k.pop()


static func _oil_shake(k: PropKit) -> void:
	_cup(k, Color("#33364F"), Color("#1D1F2E"))
	_band(k, 0.045, 0.075, YELLOW)
	_band(k, 0.095, 0.125, YELLOW)
	_swirl(k, 0.198, 0.082, Color("#FFE3A0"), Color("#FFC93C"))
	k.plate(PropKit.gear(8, 0.048, 0.036), 0.018, Vector3(-0.045, 0.262, 0.0), Color("#C9D4DF"), 0.005, 0.0, Vector3(0, 0.3, 0.2))
	_straw(k, RED, 0.2, 0.06, 0.12)


static func _cog_cake(k: PropKit) -> void:
	var flat := Vector3(PI * 0.5, 0, 0)
	k.plate(PropKit.gear(9, 0.142, 0.112), 0.062, Vector3(0, 0.034, 0), Color("#8A5A3C"), 0.012, 0.0, flat)
	k.plate(PropKit.gear(9, 0.134, 0.106), 0.022, Vector3(0, 0.074, 0), Color("#FFC233"), 0.009, 0.0, flat)
	k.cyl(0.062, 0.062, 0.04, Vector3(0, 0.096, 0), CREAM, 0.0, Vector3.ZERO, 0.014)
	for i in 6:
		var a := TAU * i / 6.0
		k.ball(0.014, Vector3(cos(a) * 0.082, 0.09, sin(a) * 0.082), Color("#C9D4DF"))
	_cherry(k, Vector3(0, 0.134, 0), 0.026)


static func _piston_pie(k: PropKit) -> void:
	_pie(k, Color("#D9A05F"), Color("#D93A48"), Color("#EE5563"))
	for i in 3:
		k.box(Vector3(0.17 - i * 0.045, 0.014, 0.024), Vector3(0, 0.108, 0.06 - i * 0.055), Color("#E8B576"), 0.005, 0.0, Vector3(0, 0.35, 0))
		k.box(Vector3(0.17 - i * 0.045, 0.014, 0.024), Vector3(0, 0.106, 0.045 - i * 0.055), Color("#E8B576"), 0.005, 0.0, Vector3(0, -0.35, 0))
	k.cyl(0.016, 0.016, 0.07, Vector3(0.0, 0.14, 0.02), Color("#8C9AAC"))
	k.cyl(0.036, 0.036, 0.034, Vector3(0.0, 0.18, 0.02), Color("#C9D4DF"), 0.0, Vector3.ZERO, 0.008)


static func _factory_feast(k: PropKit) -> void:
	k.box(Vector3(0.32, 0.03, 0.22), Vector3(0, 0.018, 0), Color("#8C9AAC"), 0.012)
	k.box(Vector3(0.29, 0.01, 0.19), Vector3(0, 0.03, 0), Color("#6E7D92"), 0.004)
	for i in 2:   # a toasted sandwich
		k.box(Vector3(0.12, 0.022, 0.11), Vector3(-0.075, 0.05 + i * 0.044, 0.02), Color("#EDB878"), 0.009, 0.0, Vector3(0, 0.1, 0))
	k.box(Vector3(0.13, 0.01, 0.12), Vector3(-0.075, 0.068, 0.02), YELLOW, 0.003, 0.0, Vector3(0, 0.1, 0))
	k.box(Vector3(0.125, 0.012, 0.115), Vector3(-0.075, 0.078, 0.02), Color("#D9604F"), 0.004, 0.0, Vector3(0, 0.05, 0))
	for i in 3:
		k.cyl(0.03, 0.03, 0.03, Vector3(-0.1 + i * 0.045, 0.05, -0.066), Color("#F0B04A"), 0.0, Vector3(0, i, 0), 0.007, 6)
	k.push(Vector3(0.085, 0.034, 0.02), Vector3.ZERO, Vector3.ONE * 0.62)
	_cup(k, Color("#E8602C"), Color("#FFB347"))
	k.pop()
	k.plate(PropKit.gear(8, 0.04, 0.03), 0.02, Vector3(0.09, 0.045, -0.064), Color("#C98A4B"), 0.006, 0.0, Vector3(PI * 0.5, 0, 0))


# --- Sugar Moon --------------------------------------------------------------------------------

static func _gummy_burger(k: PropKit) -> void:
	k.rough = 0.28
	_bun(k, Color("#FF9CC2"))
	_patty(k, 0.064, Color("#54D3CE"), 0.132, 0.036)
	_leafy(k, 0.088, Color("#FFE27A"), 0.14, 6)
	_patty(k, 0.106, Color("#9ADF6B"), 0.124, 0.022)
	_bun_top(k, 0.114, Color("#FF9CC2"), 0.088, NONE)
	for i in 6:
		var a := i * 2.39996
		var f := 0.0 if i == 0 else 0.6
		k.ball(0.021, Vector3(cos(a) * 0.134 * f, 0.204 - 0.024 * f, sin(a) * 0.134 * f), [RED, Color("#5BC8F5"), YELLOW, Color("#9ADF6B")][i % 4])


static func _fizz_float(k: PropKit) -> void:
	_cup(k, Color("#7FE0DC"), Color("#D8FBF9"))
	_band(k, 0.04, 0.07, CREAM)
	_band(k, 0.1, 0.13, CREAM)
	k.ball(0.062, Vector3(-0.018, 0.216, 0.0), Color("#FF9CC2"))
	k.ball(0.044, Vector3(0.048, 0.205, -0.026), CREAM)
	_cherry(k, Vector3(-0.02, 0.284, 0.0), 0.021)
	k.box(Vector3(0.03, 0.13, 0.03), Vector3(0.052, 0.25, 0.03), Color("#EDB878"), 0.006, 0.0, Vector3(0.1, 0.4, -0.35))


static func _taffy_twist(k: PropKit) -> void:
	k.rough = 0.35
	var y := 0.072
	k.ball(1.0, Vector3(0, y, 0), Color("#FF86B4"), Vector3(0.105, 0.064, 0.064))
	for t in 2:   # stripes winding round it
		var pts := PackedVector3Array()
		for i in 13:
			var f := i / 12.0
			var x := lerpf(-0.09, 0.09, f)
			var r := 0.066 * sqrt(maxf(0.0, 1.0 - pow(x / 0.106, 2.0)))
			var a := f * TAU * 1.25 + t * PI
			pts.append(Vector3(x, y + cos(a) * r, sin(a) * r))
		k.tube(pts, 0.013, CREAM if t == 0 else Color("#FFE27A"), 0.0, -1.0, true, 5)
	for s in [-1.0, 1.0]:   # the twisted wrapper ends
		k.plate(_p([0, 0.012, s * 0.03, 0.03, s * 0.075, 0.062, s * 0.066, 0.03, s * 0.085, 0.01, s * 0.066, -0.014, s * 0.075, -0.05, s * 0.03, -0.03, 0, -0.012]), 0.03, Vector3(s * 0.095, y, 0), Color("#FFD3E4"), 0.008)
		k.ball(0.018, Vector3(s * 0.1, y, 0), Color("#FF5D9A"))


static func _sprinkle_cone(k: PropKit) -> void:
	k.cyl(0.014, 0.07, 0.15, Vector3(0, 0.075, 0), Color("#EDB45F"), 0.0, Vector3.ZERO, 0.006)
	for i in 3:
		k.torus(0.03 + i * 0.016, 0.005, Vector3(0, 0.045 + i * 0.038, 0), Color("#C98A3C"))
	k.torus(0.066, 0.012, Vector3(0, 0.148, 0), Color("#EDB45F"))
	_swirl(k, 0.165, 0.086, Color("#FFC1DA"), Color("#FFF0F6"))
	for i in 12:
		var a := i * 2.39996
		var yy := 0.165 + i * 0.0085
		var r := 0.082 - i * 0.0048
		k.box(Vector3(0.02, 0.009, 0.009), Vector3(cos(a) * r, yy, sin(a) * r), [Color("#5BC8F5"), YELLOW, RED, Color("#9ADF6B")][i % 4], 0.003, 0.15, Vector3(0, i, 0.5))


static func _sugar_feast(k: PropKit) -> void:
	_dish(k, Color("#FFE3EE"), Color("#FF86B4"))
	k.cyl(0.036, 0.05, 0.055, Vector3(-0.055, 0.045, 0.02), Color("#54D3CE"))   # cupcake
	k.push(Vector3(-0.055, 0.082, 0.02))
	_swirl(k, 0.0, 0.056, Color("#FF9CC2"), CREAM)
	k.pop()
	_cherry(k, Vector3(-0.055, 0.168, 0.02), 0.015)
	for i in 2:   # macarons
		var at := Vector3(0.062, 0.045 + i * 0.046, 0.03 - i * 0.012)
		k.cyl(0.044, 0.044, 0.034, at, Color("#C9A6FF") if i == 0 else Color("#FFE27A"), 0.0, Vector3(0.12 * i, 0, 0.1 * i), 0.014)
		k.cyl(0.046, 0.046, 0.01, at, CREAM, 0.0, Vector3(0.12 * i, 0, 0.1 * i), 0.003)
	k.tube(PackedVector3Array([Vector3(0.02, 0.035, -0.09), Vector3(0.085, 0.06, -0.075)]), 0.006, CREAM, 0.0, -1.0, true, 5)
	k.cyl(0.036, 0.036, 0.016, Vector3(0.0, 0.05, -0.095), RED, 0.0, Vector3(0.35, 0, 0), 0.006)
	k.cyl(0.02, 0.02, 0.02, Vector3(0.0, 0.051, -0.095), CREAM, 0.0, Vector3(0.35, 0, 0), 0.004)


# --- Gloop Bayou ----------------------------------------------------------------------------------

static func _swamp_burger(k: PropKit) -> void:
	var bun := Color("#C9853F")
	_bun(k, bun)
	_patty(k, 0.062, Color("#5E7F3A"))
	_leafy(k, 0.086, Color("#B4E04A"), 0.142, 6)
	for i in 6:   # slime runs down
		var a := TAU * i / 6.0 + 0.3
		var drop := 0.03 + 0.012 * (i % 3)
		var at := Vector3(cos(a) * 0.142, 0.08, sin(a) * 0.142)
		k.tube(PackedVector3Array([at, at - Vector3(0, drop, 0)]), 0.013, Color("#B4E04A"), 0.0, 0.016, true, 6)
	_bun_top(k, 0.098, bun, 0.092)
	for s in [-1.0, 1.0]:   # olive eyes on picks
		k.tube(PackedVector3Array([Vector3(s * 0.045, 0.17, -0.03), Vector3(s * 0.05, 0.215, -0.03)]), 0.005, WOOD, 0.0, -1.0, true, 5)
		k.ball(0.032, Vector3(s * 0.05, 0.228, -0.03), Color("#FFFDF0"))
		k.ball(0.017, Vector3(s * 0.05, 0.236, -0.053), Color("#2E3B1E"))


static func _gloop_juice(k: PropKit) -> void:
	k.lathe(_p([0, 0, 0.075, 0, 0.092, 0.018, 0.094, 0.13, 0.076, 0.158, 0.076, 0.182, 0.066, 0.184, 0.062, 0.174, 0, 0.174]), Vector3.ZERO, Color("#9BD43A"), 0.05)
	k.lathe(_p([0.076, 0.158, 0.084, 0.162, 0.084, 0.178, 0.076, 0.184]), Vector3.ZERO, Color("#E8F4DA"))
	for i in 5:
		var a := TAU * i / 5.0
		var drop := 0.03 + 0.014 * (i % 3)
		k.tube(PackedVector3Array([Vector3(cos(a) * 0.07, 0.184, sin(a) * 0.07), Vector3(cos(a) * 0.09, 0.17, sin(a) * 0.09), Vector3(cos(a) * 0.094, 0.17 - drop, sin(a) * 0.094)]), 0.014, Color("#C9F06A"), 0.1, 0.017, false, 6)
	k.ball(0.055, Vector3(0, 0.178, 0), Color("#C9F06A"), Vector3(1, 0.4, 1), 0.1)
	_straw(k, Color("#3F8A3F"), 0.18, 0.045, 0.12, 0.012)
	for i in 6:   # a lily on top
		k.leaf(0.045, 0.026, 0.4, Vector3(-0.03, 0.196, -0.015), Vector3(-0.6, TAU * i / 6.0, 0), Color("#FFB8D9"), Color("#FFF0F6"))
	k.ball(0.012, Vector3(-0.03, 0.208, -0.015), YELLOW)


static func _gumbo_bowl(k: PropKit) -> void:
	_bowl(k, Color("#4F7F4A"), Color("#C96A2B"), Color("#B4E04A"))
	k.ball(1.0, Vector3(-0.045, 0.1, 0.03), Color("#FFFDF4"), Vector3(0.05, 0.034, 0.046))
	_shrimp(k, Vector3(0.05, 0.112, 0.03), 0.6, Color("#FF9478"), 0.95)
	_shrimp(k, Vector3(0.0, 0.112, -0.055), 2.8, Color("#FF9478"), 0.95)
	for i in 4:
		k.cyl(0.018, 0.018, 0.016, Vector3(0.085 - 0.05 * i, 0.103, -0.03 + 0.055 * sin(i * 2.2)), Color("#8ACB4E"), 0.0, Vector3(0.3, 0, 0.2), 0.004, 6)
	for i in 5:
		k.ball(0.009, Vector3(cos(i * 2.2) * 0.075, 0.1, sin(i * 2.2) * 0.075), RED)


static func _frog_fritters(k: PropKit) -> void:
	_carton(k, Color("#5FA046"), Color("#3F7330"))
	for s in [-1.0, 1.0]:   # the box looks back at you
		k.ball(0.032, Vector3(s * 0.05, 0.118, -0.062), Color("#7CC05A"))
		k.ball(0.022, Vector3(s * 0.05, 0.122, -0.08), Color("#FFFFFF"))
		k.ball(0.011, Vector3(s * 0.05, 0.122, -0.098), Color("#24301C"))
	k.tube(PackedVector3Array([Vector3(-0.045, 0.062, -0.063), Vector3(0, 0.046, -0.064), Vector3(0.045, 0.062, -0.063)]), 0.0055, Color("#24301C"), 0.0, -1.0, false, 5)
	for i in 8:
		k.rock(0.038, Vector3(lerpf(-0.066, 0.066, (i % 4) / 3.0) + 0.018 * (i / 4), 0.142 + 0.034 * (i / 4), 0.01 + 0.02 * (1 if i % 2 == 0 else -1)), Color("#E8A548") if i % 2 == 0 else Color("#D18A35"), Vector3(1, 0.85, 1), i)


static func _bayou_boil(k: PropKit) -> void:
	_dish(k, Color("#E9DEC2"), Color("#6A994E"))
	var red := Color("#E2402F")
	k.ball(1.0, Vector3(-0.025, 0.056, -0.01), red, Vector3(0.036, 0.03, 0.06))   # crawfish
	for i in 4:
		k.ball(1.0, Vector3(-0.025, 0.052 - 0.002 * i, 0.045 + i * 0.022), red.lightened(0.08 * (i % 2)), Vector3(0.031 - 0.004 * i, 0.024 - 0.002 * i, 0.017))
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(-0.025 + s * 0.025, 0.056, -0.05), Vector3(-0.025 + s * 0.06, 0.06, -0.075), Vector3(-0.025 + s * 0.045, 0.062, -0.105)]), 0.011, red, 0.0, -1.0, false, 6)
		k.ball(1.0, Vector3(-0.025 + s * 0.04, 0.064, -0.118), red, Vector3(0.018, 0.014, 0.028))
		k.ball(0.009, Vector3(-0.025 + s * 0.016, 0.082, -0.055), Color("#24301C"))
	k.push(Vector3(0.082, 0.052, 0.035), Vector3(PI * 0.5, 0.4, 0))   # corn on the cob
	k.cyl(0.03, 0.03, 0.09, Vector3.ZERO, Color("#FFD447"), 0.0, Vector3.ZERO, 0.008)
	for i in 3:
		k.torus(0.03, 0.006, Vector3(0, -0.024 + i * 0.024, 0), Color("#FFE680"))
	k.pop()
	k.ball(1.0, Vector3(0.078, 0.052, -0.055), Color("#D9A05F"), Vector3(0.04, 0.032, 0.034))
	k.ball(1.0, Vector3(-0.098, 0.046, 0.03), Color("#8ACB4E"), Vector3(0.026, 0.022, 0.034))


# --- Prism Peak --------------------------------------------------------------------------------------

static func _prism_burger(k: PropKit) -> void:
	k.cyl(0.115, 0.13, 0.05, Vector3(0, 0.025, 0), Color("#CDB4F2"), 0.05, Vector3.ZERO, 0.008, 8)
	_leafy(k, 0.06, Color("#8BE0E8"), 0.14, 6)
	k.cyl(0.128, 0.128, 0.032, Vector3(0, 0.082, 0), Color("#7C6BC9"), 0.0, Vector3.ZERO, 0.008, 8)
	k.cyl(0.13, 0.13, 0.012, Vector3(0, 0.104, 0), Color("#FFC4E1"), 0.1, Vector3.ZERO, 0.003, 8)
	k.crystal(0.138, 0.13, Vector3(0, 0.1, 0), Color("#CDB4F2"), 0.08, Vector3.ZERO, 8)
	for i in 4:
		var a := TAU * i / 4.0 + 0.5
		k.crystal(0.018, 0.05, Vector3(cos(a) * 0.07, 0.175, sin(a) * 0.07), [Color("#8BE0E8"), Color("#FF9CCB"), Color("#FFF0A0"), Color("#9ADF6B")][i], 0.3, Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5))


static func _crystal_soda(k: PropKit) -> void:
	_cup(k, Color("#A9D8FF"), Color("#E4F4FF"))
	_band(k, 0.03, 0.055, Color("#FFC4E1"))
	k.tube(PackedVector3Array([Vector3(0.01, 0.16, 0), Vector3(0.04, 0.3, 0)]), 0.007, CREAM, 0.0, -1.0, true, 5)
	for i in 9:   # rock candy on a stick
		var a := i * 2.39996
		var f := i / 8.0
		k.crystal(0.018, 0.05, Vector3(0.018 + f * 0.018, 0.195 + f * 0.075, 0), [Color("#FF9CCB"), Color("#C9A6FF"), Color("#8BE0E8")][i % 3], 0.25, Vector3(sin(a) * 1.15, 0, -cos(a) * 1.15))
	for i in 4:
		k.ball(0.014, Vector3(-0.045 + 0.02 * (i % 2), 0.19 + 0.008 * i, -0.04 + 0.03 * i), CREAM)


static func _geode_pie(k: PropKit) -> void:
	_pie(k, Color("#7A6A8F"), Color("#C9A6FF"), Color("#EADBFF"), 0.12)
	for c: Array in [[0.0, 0.03, 0.03, 0.09, 0], [-0.045, 0.055, 0.024, 0.066, 1], [0.045, 0.055, 0.026, 0.074, 2], [0.012, -0.02, 0.02, 0.055, 1], [-0.012, -0.055, 0.015, 0.04, 0], [-0.02, 0.01, 0.018, 0.05, 2]]:
		k.crystal(c[2], c[3], Vector3(c[0], 0.095, c[1]), [Color("#8BE0E8"), Color("#B07CFA"), Color("#FF9CCB")][c[4]], 0.3, Vector3(c[1] * 5.0, 0, -c[0] * 6.0))


static func _gem_drops(k: PropKit) -> void:
	k.lathe(_p([0, 0, 0.06, 0, 0.066, 0.01, 0.13, 0.04, 0.148, 0.062, 0.138, 0.066, 0.115, 0.05, 0, 0.044]), Vector3.ZERO, CHINA)
	var tints: Array[Color] = [Color("#FF8FC0"), Color("#7FC8FF"), Color("#FFE27A"), Color("#9BE58B"), Color("#C9A6FF"), Color("#FFA98A")]
	for i in 7:
		var a := TAU * i / 6.0
		var at := Vector3(cos(a) * 0.066, 0.074, sin(a) * 0.066) if i < 6 else Vector3(0, 0.122, 0)
		k.push(at, Vector3(sin(i * 1.7) * 0.4, i, cos(i * 2.1) * 0.4))
		k.crystal(0.04, 0.05, Vector3.ZERO, tints[i % 6], 0.14, Vector3(PI, 0, 0))
		k.cyl(0.04, 0.026, 0.018, Vector3(0, 0.004, 0), tints[i % 6].lightened(0.35), 0.14, Vector3.ZERO, 0.003, 6)
		k.pop()


static func _prism_platter(k: PropKit) -> void:
	_dish(k, Color("#EFE6FF"), Color("#8BC6FF"))
	k.lathe(_p([0, 0.025, 0.056, 0.025, 0.06, 0.036, 0.048, 0.085, 0, 0.1]), Vector3(-0.05, 0, 0.025), Color("#FF9CCB"), 0.12)
	for i in 6:   # a jelly with ridges
		var a := TAU * i / 6.0
		k.ball(1.0, Vector3(-0.05 + cos(a) * 0.048, 0.055, 0.025 + sin(a) * 0.048), Color("#FF86BE"), Vector3(0.016, 0.034, 0.016), 0.12)
	for c: Array in [[0.055, 0.045, 0.03, 0.13, 0], [0.095, 0.02, 0.022, 0.085, 1], [0.03, 0.075, 0.02, 0.075, 2]]:
		k.crystal(c[2], c[3], Vector3(c[0], 0.022, c[1]), [Color("#8BC6FF"), Color("#C9A6FF"), Color("#8BE0E8")][c[4]], 0.2, Vector3(0.1, 0, -c[0] * 2.0))
	k.plate(PropKit.star(5, 0.05, 0.026), 0.02, Vector3(0.05, 0.05, -0.065), YELLOW, 0.006, 0.1, Vector3(-0.9, 0, 0.2))


# --- Nebula Night ------------------------------------------------------------------------------------

static func _nova_burger(k: PropKit) -> void:
	var bun := Color("#8446D6")
	_bun(k, bun)
	_patty(k, 0.062, Color("#FF86BE"))
	k.plate(PropKit.star(8, 0.165, 0.125), 0.016, Vector3(0, 0.087, 0), YELLOW, 0.005, 0.15, Vector3(PI * 0.5, 0, 0))
	_patty(k, 0.106, Color("#6FD8E8"), 0.124, 0.02)
	_bun_top(k, 0.114, bun, 0.088, Color("#FFF3B0"))
	k.plate(PropKit.star(5, 0.05, 0.026), 0.022, Vector3(0, 0.236, 0), Color("#FFE27A"), 0.006, 0.45)


static func _stardust_shake(k: PropKit) -> void:
	_cup(k, Color("#4B2A8A"), Color("#8F6BE0"))
	for i in 14:
		var a := i * 2.39996
		var y := 0.03 + (i % 5) * 0.03
		var r := lerpf(0.076, 0.096, y / 0.19)
		k.ball(0.007 + 0.003 * (i % 2), Vector3(cos(a) * r, y, sin(a) * r), CREAM, Vector3.ONE, 0.8)
	_swirl(k, 0.198, 0.082, Color("#8BE6F2"), Color("#D3F7FB"))
	k.plate(PropKit.star(5, 0.045, 0.023), 0.018, Vector3(-0.04, 0.27, -0.01), YELLOW, 0.005, 0.4, Vector3(0, 0, 0.2))
	_straw(k, Color("#FF86BE"), 0.2, 0.06, 0.12)


static func _comet_kebab(k: PropKit) -> void:
	k.tube(PackedVector3Array([Vector3(-0.17, 0.062, 0), Vector3(0.17, 0.062, 0)]), 0.008, WOOD, 0.0, -1.0, true, 5)
	k.plate(PropKit.star(5, 0.076, 0.042), 0.05, Vector3(-0.09, 0.066, 0), YELLOW, 0.014, 0.25, Vector3(0, 0, 0.3))
	k.ball(0.056, Vector3(-0.012, 0.062, 0), Color("#FF86BE"))
	k.ball(0.048, Vector3(0.058, 0.062, 0), Color("#6FD8E8"))
	k.ball(0.036, Vector3(0.116, 0.062, 0), Color("#A66BF0"))
	for i in 3:   # the comet's tail
		k.leaf(0.17, 0.05, 0.2, Vector3(-0.03, 0.07 + 0.026 * (i - 1), 0.03 * (i - 1)), Vector3(-0.05 * i, PI * 0.5 + 0.12 * (i - 1), 0), Color("#FFC4E1"), Color("#C9F3FF"))


static func _galaxy_donut(k: PropKit) -> void:
	_donut(k, Color("#4A2F7A"), Color("#7A3FD0"), [CREAM, Color("#FFE27A"), Color("#8BE6F2")], 0.5)
	for t in 2:
		var pts := PackedVector3Array()
		for i in 9:
			var f := i / 8.0
			var a := f * PI * 1.1 + t * PI
			var rr := lerpf(0.045, 0.122, f)
			var off := rr - 0.084
			pts.append(Vector3(cos(a) * rr, 0.07 + sqrt(maxf(0.0, 0.0022 - off * off)), sin(a) * rr))
		k.tube(pts, 0.011, Color("#FF86BE"), 0.12, 0.005, false, 6)


static func _cosmos_feast(k: PropKit) -> void:
	_dish(k, Color("#3A2A78"), Color("#FFD66B"), 0.1)
	k.ball(0.054, Vector3(-0.048, 0.076, 0.02), Color("#FF9A5C"))   # a ringed planet
	k.torus(0.076, 0.009, Vector3(-0.048, 0.076, 0.02), Color("#FFE27A"), 0.15, Vector3(-0.35, 0, 0.35), Vector3(1, 0.5, 1))
	k.ball(0.04, Vector3(0.062, 0.058, 0.045), Color("#8BE6F2"))
	for d: Array in [[0.045, 0.09, 0.03], [0.085, 0.07, 0.025]]:
		k.ball(0.011, Vector3(d[0], d[1], d[2]), Color("#5FBFD2"), Vector3(1, 0.5, 1))
	k.plate(PropKit.star(5, 0.05, 0.026), 0.022, Vector3(0.06, 0.055, -0.045), YELLOW, 0.006, 0.25, Vector3(-0.8, 0, 0.2))
	k.plate(PropKit.star(5, 0.032, 0.017), 0.018, Vector3(-0.005, 0.045, -0.095), Color("#FF86BE"), 0.005, 0.25, Vector3(-0.8, 0, -0.3))
	for i in 5:
		k.ball(0.009, Vector3(cos(i * 1.4 + 2.0) * 0.115, 0.034, sin(i * 1.4 + 2.0) * 0.115), CREAM, Vector3.ONE, 0.7)


# --- Event Horizon --------------------------------------------------------------------------------------

static func _singularity_burger(k: PropKit) -> void:
	k.rough = 0.3
	var bun := Color("#2C2745")
	_bun(k, bun)
	_patty(k, 0.062, Color("#7A3F5C"))
	k.torus(0.142, 0.02, Vector3(0, 0.092, 0), Color("#FF9A52"), 0.75, Vector3.ZERO, Vector3(1, 0.4, 1))
	k.cyl(0.13, 0.13, 0.016, Vector3(0, 0.094, 0), Color("#FFE7A8"), 0.7)
	_bun_top(k, 0.104, bun, 0.096, Color("#FFC78A"))


static func _warp_cola(k: PropKit) -> void:
	_cup(k, Color("#5B4BA0"), Color("#1C1638"))
	_band(k, 0.08, 0.11, Color("#FFB26B"), 0.6)
	var pts := PackedVector3Array()
	for i in 20:
		var f := i / 19.0
		pts.append(Vector3(cos(f * TAU * 2.0) * 0.07 * f, 0.19, sin(f * TAU * 2.0) * 0.07 * f))
	k.tube(pts, 0.007, Color("#8BE6F2"), 0.7, -1.0, true, 5)
	k.torus(0.118, 0.008, Vector3(0, 0.12, 0), Color("#8BE6F2"), 0.6, Vector3(0.3, 0, 0.25))
	_straw(k, Color("#FFB26B"), 0.17, 0.05, 0.14)


static func _quasar_pie(k: PropKit) -> void:
	_pie(k, Color("#4A3F7A"), Color("#FFB26B"), Color("#FFE3B0"), 0.3)
	k.torus(0.05, 0.012, Vector3(0, 0.112, 0.035), Color("#FF8A4A"), 0.7, Vector3.ZERO, Vector3(1, 0.5, 1))
	k.ball(0.026, Vector3(0, 0.118, 0.035), Color("#FFF6DA"), Vector3.ONE, 0.9)
	k.cyl(0.014, 0.002, 0.12, Vector3(0, 0.185, 0.035), Color("#BFEFFF"), 0.9)
	for i in 3:
		k.ball(0.011, Vector3(-0.03 + 0.03 * i, 0.104, -0.045 - 0.012 * (i % 2)), Color("#4A3F7A"))


static func _dark_matter_fries(k: PropKit) -> void:
	_carton(k, Color("#29233F"), Color("#171226"))
	k.torus(0.03, 0.008, Vector3(0, 0.055, -0.063), Color("#FF9A52"), 0.8, Vector3(PI * 0.5, 0, 0))
	k.ball(0.018, Vector3(0, 0.055, -0.063), Color("#0D0A18"), Vector3(1, 1, 0.5))
	_fries(k, Color("#3A3258"), Color("#FF9A52"))


static func _horizon_feast(k: PropKit) -> void:
	_dish(k, Color("#2C2745"), Color("#FF9A52"), 0.7)
	k.push(Vector3(-0.05, 0.028, 0.02), Vector3.ZERO, Vector3.ONE * 0.52)
	_singularity_burger(k)
	k.pop()
	k.ball(0.036, Vector3(0.062, 0.06, 0.045), Color("#FFB26B"), Vector3.ONE, 0.35)
	k.torus(0.052, 0.006, Vector3(0.062, 0.06, 0.045), Color("#8BE6F2"), 0.6, Vector3(0.4, 0, -0.3))
	var pts := PackedVector3Array()   # a crescent roll
	for i in 6:
		var a := -0.5 + i * 0.62
		pts.append(Vector3(0.05 + cos(a) * 0.045, 0.05, -0.05 + sin(a) * 0.035))
	k.tube(pts, 0.024, Color("#E9B56A"), 0.0, 0.016, false, 7)


# --- The weekend diners -----------------------------------------------------------------------------------

static func _comet_dog(k: PropKit) -> void:
	k.ball(1.0, Vector3(0, 0.05, 0.036), BUN, Vector3(0.145, 0.05, 0.046))
	k.ball(1.0, Vector3(0, 0.05, -0.036), BUN, Vector3(0.145, 0.05, 0.046))
	k.box(Vector3(0.24, 0.03, 0.07), Vector3(0, 0.025, 0), BUN.darkened(0.08), 0.012)
	k.tube(PackedVector3Array([Vector3(-0.15, 0.09, 0), Vector3(-0.05, 0.082, 0), Vector3(0.05, 0.082, 0), Vector3(0.15, 0.09, 0)]), 0.034, Color("#C9452F"), 0.0, -1.0, false, 9)
	var pts := PackedVector3Array()
	for i in 9:
		pts.append(Vector3(-0.12 + i * 0.03, 0.118, 0.016 if i % 2 == 0 else -0.016))
	k.tube(pts, 0.009, YELLOW, 0.1, -1.0, false, 6)
	k.plate(PropKit.star(5, 0.042, 0.022), 0.018, Vector3(0.0, 0.15, 0), Color("#FFE27A"), 0.005, 0.3)


static func _stardust_lemonade(k: PropKit) -> void:
	_cup(k, Color("#FFFDF4"), Color("#FFE680"))
	for i in 6:
		var a := TAU * i / 6.0
		k.tube(PackedVector3Array([Vector3(cos(a) * 0.077, 0.012, sin(a) * 0.077), Vector3(cos(a) * 0.096, 0.176, sin(a) * 0.096)]), 0.017, RED, 0.0, 0.021, true, 6)
	_citrus(k, Vector3(-0.088, 0.205, -0.01), 0.046, Color("#FFC61A"), Color("#FFF3A8"), 0.2)
	_straw(k, Color("#5BC8F5"), 0.17, 0.05, 0.13)
	k.plate(PropKit.star(5, 0.04, 0.02), 0.018, Vector3(0.075, 0.32, 0.01), YELLOW, 0.005, 0.3)


static func _carnival_fries(k: PropKit) -> void:
	_carton(k, CREAM, Color("#C93A46"))
	for i in 4:
		k.box(Vector3(0.024, 0.095, 0.006), Vector3(-0.069 + i * 0.046, 0.05, -0.062), RED, 0.002)
		k.box(Vector3(0.024, 0.13, 0.006), Vector3(-0.069 + i * 0.046, 0.068, 0.062), RED, 0.002)
	_fries(k, Color("#FFCF4D"))


static func _double_burger(k: PropKit) -> void:
	_bun(k, BUN, 0.122)
	_patty(k, 0.058, PATTY, 0.124, 0.026)
	_cheese(k, 0.075, YELLOW, 0.3)
	_patty(k, 0.094, PATTY, 0.124, 0.026)
	_cheese(k, 0.111, YELLOW, 0.9)
	_leafy(k, 0.122, GREEN, 0.134)
	k.cyl(0.105, 0.105, 0.012, Vector3(0, 0.134, 0), RED)
	_bun_top(k, 0.138, BUN, 0.082, CREAM, 0.127)


static func _starlight_shake(k: PropKit) -> void:
	k.lathe(_p([0, 0, 0.062, 0, 0.064, 0.01, 0.022, 0.024, 0.024, 0.036, 0.062, 0.06, 0.082, 0.17, 0.09, 0.178, 0.084, 0.184, 0, 0.18]), Vector3.ZERO, Color("#FF9CBF"))
	_swirl(k, 0.186, 0.078, CREAM)
	_cherry(k, Vector3(0, 0.312, 0), 0.022)
	_straw(k, RED, 0.18, 0.07, 0.13)
	for i in 4:
		k.box(Vector3(0.018, 0.008, 0.008), Vector3(cos(i * 1.7) * 0.055, 0.226, sin(i * 1.7) * 0.055), [Color("#5BC8F5"), YELLOW][i % 2], 0.002, 0.1, Vector3(0, i, 0))


static func _popcorn_fries(k: PropKit) -> void:
	k.lathe(_p([0, 0, 0.078, 0, 0.108, 0.15, 0.098, 0.152, 0, 0.14]), Vector3.ZERO, CREAM, 0.0, Vector3.ZERO, 14)
	for i in 7:
		var a := TAU * i / 7.0
		k.tube(PackedVector3Array([Vector3(cos(a) * 0.072, 0.012, sin(a) * 0.072), Vector3(cos(a) * 0.1, 0.146, sin(a) * 0.1)]), 0.016, RED, 0.0, 0.022, true, 6)
	for i in 15:
		var a := i * 2.39996
		var f := sqrt((i + 0.5) / 15.0)
		k.ball(0.028 + 0.004 * (i % 3), Vector3(cos(a) * 0.088 * f, 0.198 - 0.045 * f * f, sin(a) * 0.088 * f), Color("#FFF3C9") if i % 3 else Color("#FFDB7A"))


static func _comet_bao(k: PropKit) -> void:
	k.lathe(_p([0, 0, 0.14, 0, 0.145, 0.01, 0.145, 0.06, 0.135, 0.064, 0.128, 0.05, 0, 0.044]), Vector3.ZERO, Color("#DDB071"))
	for y: float in [0.016, 0.052]:
		k.torus(0.145, 0.007, Vector3(0, y, 0), Color("#B98445"))
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var at := Vector3(cos(a) * 0.066, 0.05, sin(a) * 0.066)
		k.lathe(_p([0, 0, 0.05, 0, 0.06, 0.02, 0.052, 0.05, 0.026, 0.076, 0.01, 0.09, 0, 0.09]), at, Color("#FFFAF0"))
		for j in 5:   # the pinched pleats
			var b := TAU * j / 5.0
			k.tube(PackedVector3Array([at + Vector3(cos(b) * 0.05, 0.053, sin(b) * 0.05), at + Vector3(cos(b + 0.4) * 0.028, 0.074, sin(b + 0.4) * 0.028), at + Vector3(0, 0.092, 0)]), 0.005, Color("#EAD9C0"), 0.0, -1.0, false, 5)
		k.ball(0.011, at + Vector3(0, 0.093, 0), [RED, Color("#8BE0E8"), YELLOW][i])


static func _nebula_tea(k: PropKit) -> void:
	_cup(k, Color("#8A63D9"), Color("#D9C6FF"))
	_band(k, 0.12, 0.184, Color("#F29BD0"))
	for i in 11:
		var a := TAU * i / 11.0
		k.ball(0.019, Vector3(cos(a) * 0.069, 0.026 + 0.03 * (i % 2), sin(a) * 0.069), Color("#2B1B4A"))
	k.lathe(_p([0.09, 0.19, 0.104, 0.194, 0.102, 0.206, 0.082, 0.236, 0.04, 0.252, 0, 0.254]), Vector3.ZERO, Color("#F1E9FF"))
	_straw(k, YELLOW, 0.24, 0.03, 0.09, 0.017)


static func _star_skewers(k: PropKit) -> void:
	k.box(Vector3(0.27, 0.016, 0.17), Vector3(0, 0.01, 0), Color("#7A5BB5"), 0.006)
	for r in 2:
		var z := -0.042 + r * 0.084
		k.tube(PackedVector3Array([Vector3(-0.17, 0.052, z), Vector3(0.17, 0.052, z)]), 0.007, WOOD, 0.0, -1.0, true, 5)
		for i in 4:
			var x := -0.096 + i * 0.062
			if (i + r) % 2 == 0:
				k.plate(PropKit.star(5, 0.047, 0.024), 0.036, Vector3(x, 0.056, z), YELLOW, 0.01, 0.15, Vector3(-PI * 0.5, 0.3 * i, 0))
			else:
				k.ball(0.031, Vector3(x, 0.052, z), [Color("#FF86BE"), Color("#6FD8E8")][r])
