class_name TwistProps
extends RefCounted
## The things the planet twists are played with (spore beds, breakers, frogs,
## the Big Engine, crystals, meteors, wormholes), each one mesh from PropKit.

const STEEL := Color("#C3CDDB")
const DARK := Color("#333A55")
const AMBER := Color("#FFB81F")


static func _p(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


# --- Fungi Grove ----------------------------------------------------------------------

## A mossy mound ringed with little mushrooms.
static func spore_bed() -> ArrayMesh:
	return PropKit.cached("spore_bed", func(k: PropKit) -> void:
		k.rough = 0.9
		k.detail = 0.6
		var moss := Color("#67A552")
		k.lathe(_p([0, 0, 0.84, 0, 0.82, 0.05, 0.66, 0.11, 0.4, 0.145, 0, 0.15]), Vector3.ZERO, moss, 0.0, Vector3.ZERO, 28)
		k.lathe(_p([0, 0.13, 0.35, 0.135, 0.33, 0.175, 0.2, 0.19, 0, 0.19]), Vector3.ZERO, Color("#75503C"))
		for i in 12:
			var a := TAU * i / 12.0 + 0.2 * (i % 3)
			var r := 0.46 + 0.09 * ((i * 7) % 4)
			k.ball(0.1 + 0.03 * (i % 3), Vector3(cos(a) * r, 0.1, sin(a) * r), moss.lightened(0.07 * (i % 3)), Vector3(1, 0.55, 1))
		var caps: Array[Color] = [Color("#E8558A"), Color("#FF9DBB"), Color("#F5A742")]
		for i in 7:
			var a := TAU * i / 7.0 + 0.3
			Flora.mushroom(k, Vector3(cos(a) * 0.68, 0.05, sin(a) * 0.68), [0.13, 0.17, 0.11][i % 3], caps[i % 3], 0.3, a * 2.0))


## The golden truffle mushroom that sprouts there.
static func truffle() -> ArrayMesh:
	return PropKit.cached("truffle", func(k: PropKit) -> void:
		k.rough = 0.35
		Flora.mushroom(k, Vector3.ZERO, 0.3, Color("#FFC22E"), 0.0, 0.0, 1.05, Color("#FFF3C4"), 0.45), false)


# --- Volt Vista ------------------------------------------------------------------------------

## The breaker box; its lever and lamp are separate, as they move and blink.
static func breaker() -> ArrayMesh:
	return PropKit.cached("breaker", func(k: PropKit) -> void:
		k.rough = 0.5
		k.box(Vector3(1.24, 0.16, 0.62), Vector3(0, 0.08, -0.14), DARK, 0.05)
		k.box(Vector3(1.06, 1.5, 0.4), Vector3(0, 0.9, -0.2), Color("#6C5AC8"), 0.08)
		k.box(Vector3(1.14, 0.12, 0.48), Vector3(0, 1.67, -0.2), DARK, 0.05)
		k.plate(PropKit.rounded(Vector2(0.84, 1.02), 0.08), 0.05, Vector3(0, 0.74, 0.015), Color("#241F45"), 0.015)
		# Hazard stripes under the roof.
		k.box(Vector3(0.94, 0.17, 0.03), Vector3(0, 1.46, 0.005), Color("#FFD60A"), 0.01, 0.15)
		for i in 5:
			var x := -0.36 + 0.18 * i
			k.plate(_p([x - 0.09, -0.085, x - 0.01, -0.085, x + 0.07, 0.085, x - 0.01, 0.085]), 0.012, Vector3(0, 1.46, 0.024), Color("#22223B"), 0.002)
		# Slot, ON / OFF marks, bolt.
		k.box(Vector3(0.13, 0.66, 0.03), Vector3(0, 0.78, 0.045), Color("#0F0D22"), 0.01)
		k.ball(0.055, Vector3(0.27, 1.05, 0.045), Color("#4BE38A"), Vector3(1, 1, 0.5), 0.5)
		k.ball(0.055, Vector3(0.27, 0.5, 0.045), Color("#FF4D6D"), Vector3(1, 1, 0.5), 0.5)
		k.plate(_p([-0.02, 0.16, -0.1, -0.03, -0.01, -0.03, -0.05, -0.17, 0.1, 0.04, 0.01, 0.04, 0.06, 0.16]), 0.03, Vector3(-0.27, 0.78, 0.05), Color("#FFF35C"), 0.006, 0.5)
		for s in [-1.0, 1.0]:   # cables into the floor
			k.tube(PackedVector3Array([Vector3(s * 0.5, 1.3, -0.24), Vector3(s * 0.7, 1.2, -0.24), Vector3(s * 0.72, 0.7, -0.24), Vector3(s * 0.7, 0.05, -0.24)]), 0.05, DARK)
			for y in [0.45, 0.95]:
				k.torus(0.052, 0.016, Vector3(s * 0.72, y, -0.24), AMBER)
		k.cyl(0.15, 0.13, 0.08, Vector3(0, 1.76, -0.2), STEEL))


static func breaker_lever() -> ArrayMesh:
	return PropKit.cached("breaker_lever", func(k: PropKit) -> void:
		k.rough = 0.35
		k.cyl(0.075, 0.075, 0.22, Vector3.ZERO, STEEL, 0.0, Vector3(0, 0, PI * 0.5))
		k.cyl(0.04, 0.035, 0.44, Vector3(0, 0.22, 0), STEEL)
		k.ball(0.115, Vector3(0, 0.48, 0), Color("#FF3D55"), Vector3.ONE, 0.25), false)


static func lamp_dome(r: float) -> ArrayMesh:
	return PropKit.cached("lamp_dome%.2f" % r, func(k: PropKit) -> void:
		k.lathe(_p([0, 0, r, 0, r, r * 0.45, r * 0.8, r * 0.95, r * 0.4, r * 1.2, 0, r * 1.25]), Vector3.ZERO, Color.WHITE), false)


# --- Gloop Bayou -------------------------------------------------------------------------------

## Mossy stones, reeds, bulrushes and lily pads round a pond `r` metres wide.
static func pond_edge(r: float) -> ArrayMesh:
	return PropKit.cached("pond_edge%.2f" % r, func(k: PropKit) -> void:
		k.rough = 0.9
		var rng := RandomNumberGenerator.new()
		rng.seed = 2
		var n := int(TAU * r / 0.46)
		for i in n:
			var a := TAU * i / n
			var size := rng.randf_range(0.24, 0.34)
			var tone := Color("#8A8F86").lerp(Color("#6FA04A"), 0.15 + rng.randf() * 0.5)
			k.rock(size, Vector3(cos(a) * r, 0.06, sin(a) * r), tone, Vector3(1.1, 0.72, 0.95), i, a)
			if i % 3 == 0:
				k.ball(size * 0.6, Vector3(cos(a) * r, 0.06 + size * 0.5, sin(a) * r), Color("#79B84E"), Vector3(1.2, 0.4, 1.1))
		for i in 5:
			var a := 0.5 + TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
			if absf(angle_difference(a, PI * 0.5)) > 0.5:   # keep the front clear
				Flora.reeds(k, Vector3(cos(a) * (r - 0.28), 0.04, sin(a) * (r - 0.28)), rng.randf_range(0.95, 1.3), 4, a)
		for i in 6:
			var a := TAU * i / 6.0 + 0.4
			var d := (r - 0.75) * (0.55 if i % 2 == 0 else 0.95)
			Flora.lily(k, Vector3(cos(a) * d, 0.085, sin(a) * d), 0.27 - 0.04 * (i % 3), a * 1.7, Color("#FF9CC2") if i % 2 == 0 else Color(0, 0, 0, 0)), false)


static func frog() -> ArrayMesh:
	return PropKit.cached("frog", func(k: PropKit) -> void:
		k.detail = 0.8
		k.rough = 0.45
		var green := Color("#6FD62B")
		k.ball(0.3, Vector3(0, 0.22, 0), green, Vector3(1.05, 0.78, 1.0))
		k.ball(0.23, Vector3(0, 0.19, 0.1), Color("#E4F5A8"), Vector3(1, 0.78, 0.98))
		for s in [-1.0, 1.0]:
			k.ball(0.115, Vector3(s * 0.145, 0.42, 0.08), green)
			k.ball(0.09, Vector3(s * 0.15, 0.435, 0.135), Color.WHITE, Vector3(1, 1, 0.8))
			k.ball(0.05, Vector3(s * 0.145, 0.44, 0.2), Color("#1D1B2E"), Vector3(1, 1.15, 0.5))
			k.ball(0.017, Vector3(s * 0.13, 0.465, 0.225), Color.WHITE, Vector3.ONE, 0.6)
			k.ball(0.045, Vector3(s * 0.2, 0.27, 0.225), Color("#FF9DAE"), Vector3(1, 0.7, 0.4))
			k.ball(0.15, Vector3(s * 0.26, 0.13, -0.08), green.darkened(0.06), Vector3(0.75, 0.85, 1.15))
			k.ball(0.09, Vector3(s * 0.3, 0.035, 0.09), green.darkened(0.03), Vector3(0.95, 0.4, 1.5))
			k.ball(0.07, Vector3(s * 0.15, 0.03, 0.26), green.darkened(0.03), Vector3(1, 0.45, 1.3))
		k.tube(PackedVector3Array([Vector3(-0.13, 0.275, 0.285), Vector3(0, 0.235, 0.325), Vector3(0.13, 0.275, 0.285)]), 0.014, Color("#2E5A1C"))
		for i in 3:
			k.ball(0.05 - 0.008 * i, Vector3([-0.1, 0.09, 0.0][i], 0.4 - 0.03 * i, [-0.14, -0.1, -0.24][i]), Color("#4CA81E"), Vector3(1, 0.45, 1)), false)


## A hoop net on a pole, for keeping frogs off a stall.
static func frog_net() -> ArrayMesh:
	return PropKit.cached("frog_net", func(k: PropKit) -> void:
		k.rough = 0.85
		var wood := Color("#A06B42")
		k.lathe(_p([0, 0, 0.17, 0, 0.15, 0.06, 0.07, 0.1, 0, 0.1]), Vector3.ZERO, wood.darkened(0.15))
		k.tube(PackedVector3Array([Vector3(0, 0.05, 0), Vector3(0.01, 0.9, 0), Vector3(0, 1.72, 0)]), 0.04, wood, 0.0, 0.034)
		k.push(Vector3(0, 2.02, 0.02), Vector3(PI * 0.5 - 0.15, 0, 0))
		k.torus(0.31, 0.032, Vector3.ZERO, Color("#E8554E"))
		var cord := Color("#FFF7E3")
		for i in 6:   # the bag: hoops and ribs
			var a := TAU * i / 6.0
			var way := Vector3(cos(a), 0, sin(a))
			k.tube(PackedVector3Array([way * 0.3, way * 0.27 - Vector3.UP * 0.18, way * 0.15 - Vector3.UP * 0.33, Vector3(0, -0.38, 0)]), 0.011, cord)
		k.torus(0.268, 0.01, Vector3(0, -0.18, 0), cord)
		k.torus(0.17, 0.01, Vector3(0, -0.31, 0), cord)
		k.pop())


# --- Gearworks ------------------------------------------------------------------------------------

## Half of the Big Engine (a boiler house `w` by `d`), `side` -1 or 1.
static func engine_half(w: float, d: float, side: float) -> ArrayMesh:
	return PropKit.cached("engine%.2f|%.2f|%.0f" % [w, d, side], func(k: PropKit) -> void:
		k.rough = 0.55
		var body := Color("#6D7F9C")
		k.box(Vector3(w + 0.06, 0.24, d + 0.06), Vector3(0, 0.12, 0), DARK, 0.05)
		k.box(Vector3(w, 1.3, d), Vector3(0, 0.75, 0), body, 0.09)
		k.box(Vector3(w + 0.12, 0.13, d + 0.12), Vector3(0, 1.42, 0), AMBER, 0.05)
		k.box(Vector3(w - 0.3, 0.05, d - 0.3), Vector3(0, 1.49, 0), body.darkened(0.18), 0.02)
		for s in [-1.0, 1.0]:
			for i in 5:   # rivets
				k.ball(0.035, Vector3((-0.5 + i / 4.0) * (w - 0.24), 1.28, s * d * 0.5), STEEL)
		# Boiler dome, stack and a pressure gauge on the roof.
		k.lathe(_p([0, 0, 0.48, 0, 0.5, 0.06, 0.46, 0.3, 0.3, 0.46, 0, 0.52]), Vector3(-side * w * 0.16, 1.5, d * 0.16), Color("#E3895B"))
		k.torus(0.485, 0.035, Vector3(-side * w * 0.16, 1.58, d * 0.16), Color("#B9643C"))
		k.cyl(0.05, 0.05, 0.12, Vector3(-side * w * 0.16, 2.05, d * 0.16), STEEL)
		var at := Vector3(side * 0.3, 1.5, -d * 0.2)
		k.lathe(_p([0, 0, 0.33, 0, 0.33, 0.12, 0.25, 0.2, 0.23, 1.15, 0.29, 1.22, 0.31, 1.42, 0.24, 1.42, 0.22, 1.25, 0, 1.2]), at, Color("#4B556E"))
		k.torus(0.245, 0.035, at + Vector3(0, 0.55, 0), AMBER)
		k.torus(0.235, 0.035, at + Vector3(0, 0.95, 0), AMBER)
		k.tube(PackedVector3Array([Vector3(-side * w * 0.16, 1.85, d * 0.02), Vector3(side * 0.02, 1.98, -d * 0.08), at + Vector3(-side * 0.18, 0.42, 0.06)]), 0.06, Color("#E3895B"))
		# Grilles low on the front and back.
		for s in [-1.0, 1.0]:
			for i in 4:
				k.box(Vector3(0.38, 0.045, 0.05), Vector3(side * w * 0.26, 0.3 + 0.085 * i, s * d * 0.5), DARK, 0.015)
		# A red valve wheel and a gauge on the roof.
		var v := Vector3(side * w * 0.2, 1.5, d * 0.3)
		k.cyl(0.05, 0.05, 0.16, v + Vector3(0, 0.08, 0), STEEL)
		k.torus(0.19, 0.035, v + Vector3(0, 0.17, 0), Color("#FF4D5E"))
		for i in 3:
			k.cyl(0.02, 0.02, 0.36, v + Vector3(0, 0.17, 0), Color("#FF4D5E"), 0.0, Vector3(0, PI * i / 3.0, PI * 0.5))
		k.cyl(0.17, 0.17, 0.1, Vector3(-side * w * 0.3, 1.54, -d * 0.24), STEEL)
		k.cyl(0.13, 0.13, 0.03, Vector3(-side * w * 0.3, 1.6, -d * 0.24), Color("#FFF7E3"))
		k.box(Vector3(0.025, 0.02, 0.12), Vector3(-side * w * 0.3 + 0.03, 1.625, -d * 0.24 - 0.03), Color("#FF4D5E"), 0.005, 0.0, Vector3(0, -0.7, 0)))


## A toothed wheel `r` across, facing +z.
static func cog(r: float, color: Color, teeth: int = 9) -> ArrayMesh:
	return PropKit.cached("cog%.2f%s%d" % [r, color.to_html(), teeth], func(k: PropKit) -> void:
		k.rough = 0.45
		k.plate(PropKit.gear(teeth, r + 0.07, r - 0.06), 0.13, Vector3.ZERO, color, 0.022)
		k.plate(PropKit.circle(r * 0.66, 24), 0.03, Vector3(0, 0, 0.075), color.darkened(0.16), 0.01)
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			k.cyl(r * 0.13, r * 0.13, 0.04, Vector3(cos(a) * r * 0.42, sin(a) * r * 0.42, 0.085), DARK, 0.0, Vector3(PI * 0.5, 0, 0), 0.008)
		k.cyl(r * 0.2, r * 0.17, 0.1, Vector3(0, 0, 0.1), STEEL, 0.0, Vector3(PI * 0.5, 0, 0)), false)


## The roller shutter that closes the engine's tunnel (`w` wide, `d` deep).
static func shutter(w: float, d: float) -> ArrayMesh:
	return PropKit.cached("shutter%.2f|%.2f" % [w, d], func(k: PropKit) -> void:
		k.rough = 0.5
		k.box(Vector3(w, 1.22, d - 0.24), Vector3(0, 0.62, 0), Color("#8A97AE"), 0.03)
		for s in [-1.0, 1.0]:
			for i in 7:
				k.box(Vector3(w - 0.1, 0.13, 0.1), Vector3(0, 0.13 + 0.165 * i, s * (d * 0.5 - 0.12)), STEEL if i % 2 == 0 else Color("#A3AEC2"), 0.045)
			k.box(Vector3(w, 0.2, 0.2), Vector3(0, 1.28, s * (d * 0.5 - 0.1)), Color("#FFD60A"), 0.03)
			for i in 5:
				var x := -w * 0.4 + w * 0.2 * i
				k.plate(_p([x - 0.09, -0.1, x, -0.1, x + 0.09, 0.1, x, 0.1]), 0.012, Vector3(0, 1.28, s * (d * 0.5 + 0.005)), DARK, 0.002)
		k.box(Vector3(w, 0.12, d - 0.1), Vector3(0, 1.36, 0), Color("#6D7F9C"), 0.03))


static func reverse_stand() -> ArrayMesh:
	return PropKit.cached("reverse_stand", func(k: PropKit) -> void:
		k.rough = 0.5
		k.plate(PropKit.rounded(Vector2(1.16, 1.16), 0.2), 0.05, Vector3(0, 0.03, 0), DARK, 0.015, 0.0, Vector3(-PI * 0.5, 0, 0))
		k.plate(PropKit.rounded(Vector2(1.0, 1.0), 0.16), 0.03, Vector3(0, 0.055, 0), AMBER, 0.01, 0.1, Vector3(-PI * 0.5, 0, 0))
		k.plate(PropKit.rounded(Vector2(0.78, 0.78), 0.12), 0.02, Vector3(0, 0.072, 0), Color("#46506E"), 0.006, 0.0, Vector3(-PI * 0.5, 0, 0))
		for s in [-1.0, 1.0]:   # two arrows, one each way
			k.plate(_p([-0.2, -0.05, 0.02, -0.05, 0.02, -0.12, 0.2, 0.0, 0.02, 0.12, 0.02, 0.05, -0.2, 0.05]), 0.012, Vector3(0, 0.086, 0.14 * s + 0.08), Color.WHITE, 0.003, 0.2, Vector3(-PI * 0.5, 0.0 if s > 0.0 else PI, 0))
		k.box(Vector3(0.62, 0.7, 0.32), Vector3(0, 0.36, -0.5), Color("#6D7F9C"), 0.07)
		k.box(Vector3(0.68, 0.09, 0.38), Vector3(0, 0.74, -0.5), DARK, 0.03)
		k.box(Vector3(0.34, 0.03, 0.08), Vector3(0, 0.79, -0.5), Color("#141729"), 0.01))


static func reverse_arm() -> ArrayMesh:
	return PropKit.cached("reverse_arm", func(k: PropKit) -> void:
		k.cyl(0.045, 0.036, 0.6, Vector3(0, 0.3, 0), STEEL)
		k.ball(0.12, Vector3(0, 0.63, 0), Color("#FF3D55"), Vector3.ONE, 0.2), false)


# --- Prism Peak --------------------------------------------------------------------------------------

## The giant prism's stone foot with little crystals round it.
static func prism_foot(r: float) -> ArrayMesh:
	return PropKit.cached("prism_foot%.2f" % r, func(k: PropKit) -> void:
		k.rough = 0.7
		k.lathe(_p([0, 0, r * 1.02, 0, r * 1.02, 0.14, r * 0.94, 0.18, r * 0.94, 0.34, r * 0.82, 0.42, 0, 0.42]), Vector3.ZERO, Color("#7C7FB8"), 0.0, Vector3.ZERO, 8)
		k.lathe(_p([r * 0.86, 0.4, r * 0.88, 0.44, r * 0.8, 0.47, r * 0.6, 0.45]), Vector3.ZERO, Color("#FFE6A8"), 0.35, Vector3.ZERO, 8)
		var tints: Array[Color] = [Color("#FF9CC8"), Color("#8CCBFF"), Color("#C9A6F5"), Color("#9FF0C0")]
		for i in 7:
			var a := TAU * i / 7.0 + 0.25
			var way := Vector3(cos(a), 0, sin(a))
			k.crystal(0.15 + 0.03 * (i % 3), 0.62 + 0.17 * (i % 3), way * (r - 0.06) + Vector3.UP * 0.2, tints[i % 4], 0.3, Vector3(sin(a) * 0.42, 0, -cos(a) * 0.42))
			k.crystal(0.09, 0.36, way.rotated(Vector3.UP, 0.28) * (r + 0.02) + Vector3.UP * 0.08, tints[(i + 1) % 4].lightened(0.2), 0.3, Vector3(sin(a) * 0.7, 0, -cos(a) * 0.7)))


## The prism itself: a glowing heart inside a clear crystal.
static func prism_core(r: float) -> ArrayMesh:
	return PropKit.cached("prism_core%.2f" % r, func(k: PropKit) -> void:
		k.crystal(r * 0.42, 1.9, Vector3(0, -0.75, 0), Color("#F4F8FF"), 0.75)
		k.crystal(r * 0.74, 2.9, Vector3(0, -1.3, 0), Color(0.72, 0.86, 1.0, 0.42), 0.15), false)


# --- Nebula Night --------------------------------------------------------------------------------------

static func meteor() -> ArrayMesh:
	return PropKit.cached("meteor", func(k: PropKit) -> void:
		k.rock(0.42, Vector3.ZERO, Color("#8B4A3B"), Vector3.ONE, 1)
		for i in 10:
			var a := TAU * i / 5.0 + 0.6 * float(i / 5)
			var way := Vector3(cos(a), 0.25 if i < 5 else 1.1, sin(a)).normalized()
			k.ball(0.13 - 0.02 * (i % 3), way * 0.35, Color("#FFB02E"), Vector3(1, 1, 1), 0.9), false)


## Where a meteor will land: a red ring with ticks. `r` is how far the hit reaches.
static func target(r: float) -> ArrayMesh:
	return PropKit.cached("target%.2f" % r, func(k: PropKit) -> void:
		var red := Color("#FF3B4E")
		k.torus(r - 0.05, 0.05, Vector3.ZERO, red, 0.7, Vector3.ZERO, Vector3(1, 0.4, 1))
		for i in 4:
			k.box(Vector3(0.34, 0.03, 0.1), Vector3(r - 0.22, 0, 0).rotated(Vector3.UP, TAU * i / 4.0), red, 0.015, 0.7, Vector3(0, TAU * i / 4.0, 0)), false)


## A lump of stardust: a chubby star.
static func stardust() -> ArrayMesh:
	return PropKit.cached("stardust", func(k: PropKit) -> void:
		k.rough = 0.35
		k.plate(PropKit.star(5, 0.31, 0.165), 0.17, Vector3.ZERO, Color("#FF8FC7"), 0.055, 0.4)
		k.plate(PropKit.star(5, 0.17, 0.09), 0.2, Vector3.ZERO, Color("#FFE3F1"), 0.02, 0.6), false)


static func shield_post() -> ArrayMesh:
	return PropKit.cached("shield_post", func(k: PropKit) -> void:
		k.lathe(_p([0, 0, 0.2, 0, 0.19, 0.06, 0.1, 0.12, 0.075, 0.4, 0.11, 0.45, 0, 0.45]), Vector3.ZERO, Color("#55508F"))
		k.ball(0.1, Vector3(0, 0.54, 0), Color("#8FE3FF"), Vector3.ONE, 0.9)
		k.torus(0.1, 0.018, Vector3(0, 0.45, 0), Color("#FFD27A"), 0.2))


# --- Event Horizon -----------------------------------------------------------------------------------------

## The stand and frame of a wormhole gate; the ring of light sits in it.
static func portal_ring() -> ArrayMesh:
	return PropKit.cached("portal_ring", func(k: PropKit) -> void:
		k.torus(0.7, 0.055, Vector3.ZERO, Color.WHITE, 0.0, Vector3(PI * 0.5, 0, 0))
		for i in 3:
			k.ball(0.1, Vector3(cos(TAU * i / 3.0), sin(TAU * i / 3.0), 0) * 0.7, Color.WHITE), false)


static func portal_frame() -> ArrayMesh:
	return PropKit.cached("portal_frame", func(k: PropKit) -> void:
		k.rough = 0.4
		k.lathe(_p([0, 0, 0.92, 0, 0.92, 0.05, 0.82, 0.1, 0, 0.1]), Vector3.ZERO, Color("#3B3558"), 0.0, Vector3.ZERO, 8)
		k.lathe(_p([0, 0.09, 0.7, 0.09, 0.66, 0.14, 0, 0.14]), Vector3.ZERO, Color("#575080"), 0.0, Vector3.ZERO, 8)
		k.torus(0.84, 0.05, Vector3(0, 0.98, 0), Color("#6D659C"), 0.0, Vector3(PI * 0.5, 0, 0), Vector3(1, 2.0, 1))
		for i in 6:
			var a := TAU * i / 6.0 + PI / 6.0
			k.box(Vector3(0.2, 0.26, 0.26), Vector3(cos(a) * 0.86, 0.98 + sin(a) * 0.86, 0), Color("#8E86C4"), 0.05, 0.0, Vector3(0, 0, a))
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.2, 0.42, 0.34), Vector3(s * 0.52, 0.27, 0), Color("#575080"), 0.06, 0.0, Vector3(0, 0, s * 0.35)))
