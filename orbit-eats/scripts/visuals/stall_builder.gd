class_name StallBuilder
extends RefCounted
## The cooking stalls of planets 5+: a chunky counter with a pale worktop,
## a serving mat for the finished food and a proper toy machine behind it.
## Each planet has its own `stall_style` (planet config), which picks the
## counter's panelling here and the sign and roof (StallCanopy).
##
## A stall is one merged mesh. Its moving part, if it has one (a turning
## spit, a mixer whisk), is a second mesh named "Spin" that StallDress turns
## while the stall is cooking. Everything faces -z, like the Blender stalls.
##
## spec: {"base", "accent", "top": grill|pot|fryer|tank|tap|press|oven|dome|
##        crystal|coil|spit|taffy|orbit|mixer|belt}

const CREAM := Color("#FFF8EC")
const STEEL := Color("#CBD5DF")
const IRON := Color("#4A4F63")
const COAL := Color("#2A2C3A")
const EMBER := Color("#FF8A3D")
const GOLD := Color("#FFC93C")
const GLASS := Color(0.84, 0.95, 1.0, 0.24)
const WOOD := Color("#B07B4F")

## The worktop's height. Machines stand behind z = 0.1: the finished food
## piles up in front of that.
const TOP := 0.95


static func build(id: String, spec: Dictionary) -> Node3D:
	var style := str(BalanceDB.get_planet_value("stall_style", "diner"))
	var combo := not (BalanceDB.get_station(id).get("inputs", []) as Array).is_empty()
	var key := "stall:%s:%s:%d" % [style, id, spec.hash()]
	var root := Node3D.new()
	root.name = id
	PropKit.place(PropKit.cached(key, func(k: PropKit) -> void: _draw(k, spec, style, combo)), root, "Stall")
	var spin := _spin_part(str(spec.get("top", "")), spec, combo)
	if spin:
		root.add_child(spin)
	return root


static func _draw(k: PropKit, spec: Dictionary, style: String, combo: bool) -> void:
	var base := Color(str(spec.get("base", "#B8C4CC")))
	var accent := Color(str(spec.get("accent", "#E84855")))
	counter(k, style, base, accent)
	k.push(Vector3(0, TOP, 0))
	if combo:
		# Two coasters show where the ingredients go.
		for x: float in [0.28, 0.62]:
			k.cyl(0.155, 0.155, 0.03, Vector3(x, 0.012, 0.25), accent)
			k.cyl(0.115, 0.115, 0.03, Vector3(x, 0.018, 0.25), CREAM)
	match str(spec.get("top", "pot")):
		"grill": _grill(k, accent)
		"pot": _pot(k, accent)
		"fryer": _fryer(k, accent)
		"tank": _tank(k, base, accent)
		"tap": _tap(k, accent)
		"press": _press(k, accent)
		"oven": _oven(k, base, accent)
		"cloud_oven": _cloud_oven(k, base, accent)
		"dome": _dome(k, accent)
		"crystal": _crystals(k, accent, combo)
		"coil": _coil(k, accent, combo)
		"spit": _spit(k, accent)
		"taffy": _taffy(k, accent)
		"orbit": _orbit(k, accent)
		"mixer": _mixer(k, accent, combo)
		"belt": _belt(k, accent)
	k.pop()


# --- The counter ----------------------------------------------------------------------

static func counter(k: PropKit, style: String, base: Color, accent: Color) -> void:
	k.box(Vector3(1.36, 0.14, 0.88), Vector3(0, 0.07, 0), base.darkened(0.55), 0.03)
	k.box(Vector3(1.46, 0.72, 0.96), Vector3(0, 0.49, 0), base, 0.07)
	# The same panelling on every side: many stalls stand sideways.
	for side: Array in [[0.0, 1.32, 0.48], [PI, 1.32, 0.48], [PI * 0.5, 0.84, 0.73], [-PI * 0.5, 0.84, 0.73]]:
		k.push(Vector3.ZERO, Vector3(0, side[0], 0))
		k.push(Vector3(0, 0.47, -float(side[2])))
		_panel(k, style, float(side[1]), base, accent)
		k.pop()
		k.pop()
	k.box(Vector3(1.55, 0.05, 1.05), Vector3(0, 0.855, 0), accent, 0.02)
	k.box(Vector3(1.6, 0.085, 1.1), Vector3(0, 0.907, 0), CREAM.lerp(accent, 0.07), 0.04)
	# The mat the finished food stands on.
	k.box(Vector3(1.06, 0.03, 0.62), Vector3(0, 0.955, -0.2), accent.lerp(COAL, 0.25), 0.014)


## Panelling on one side of the counter, `w` wide, centred, facing -z.
static func _panel(k: PropKit, style: String, w: float, base: Color, accent: Color) -> void:
	match style:
		"thatch":  # weathered driftwood planks and a starfish
			var n := maxi(3, roundi(w / 0.24))
			for i in n:
				var tone := CREAM.lerp(base, 0.25 + 0.35 * float((i * 7) % 3) / 2.0)
				k.box(Vector3(w / n - 0.025, 0.56 - 0.03 * (i % 2), 0.05), Vector3(-w * 0.5 + (i + 0.5) * w / n, 0, -0.01), tone, 0.02)
			k.plate(PropKit.star(5, 0.15, 0.075), 0.06, Vector3(0, 0.02, -0.06), accent, 0.025)
		"cloth":  # clay with a band of little diamond tiles
			k.box(Vector3(w, 0.22, 0.04), Vector3(0, 0.05, 0), base.darkened(0.22), 0.015)
			var n := maxi(3, roundi(w / 0.22))
			for i in n:
				var c: Color = [accent, CREAM, Color("#1D7874")][i % 3]
				k.box(Vector3(0.105, 0.105, 0.04), Vector3(-w * 0.5 + (i + 0.5) * w / n, 0.05, -0.015), c, 0.012, 0.0, Vector3(0, 0, PI * 0.25))
		"neon":  # dark panel, two light tubes and a bolt
			k.box(Vector3(w, 0.52, 0.03), Vector3(0, 0, 0), COAL.lerp(base, 0.3), 0.012)
			for y: float in [0.2, -0.2]:
				k.box(Vector3(w - 0.12, 0.035, 0.035), Vector3(0, y, -0.02), accent, 0.015, 1.3)
			k.plate(bolt(0.17), 0.04, Vector3(0, 0, -0.025), Color("#FFF35C"), 0.01, 0.8)
		"shroom":  # split logs
			var n := maxi(3, roundi(w / 0.2))
			for i in n:
				var x := -w * 0.5 + (i + 0.5) * w / n
				k.cyl(w / n * 0.5, w / n * 0.5, 0.56 + 0.05 * (i % 2), Vector3(x, 0, 0.0), Color("#7A5138").lerp(Color("#9C6B45"), float((i * 5) % 3) / 2.0))
				k.cyl(w / n * 0.36, w / n * 0.36, 0.58 + 0.05 * (i % 2), Vector3(x, 0, 0.0), Color("#E8C79A"))
		"factory":  # riveted steel over a hazard stripe
			k.box(Vector3(w, 0.4, 0.035), Vector3(0, 0.06, 0), base.lightened(0.14), 0.014)
			for y: float in [-0.08, 0.2]:
				for i in 4:
					k.ball(0.022, Vector3(-w * 0.44 + i * w * 0.88 / 3.0, y, -0.02), base.darkened(0.3), Vector3(1, 1, 0.6))
			k.box(Vector3(w, 0.13, 0.04), Vector3(0, -0.23, 0), GOLD, 0.012)
			var n := maxi(4, roundi(w / 0.17))
			for i in n:
				k.box(Vector3(0.05, 0.13, 0.042), Vector3(-w * 0.5 + (i + 0.5) * w / n, -0.23, -0.002), COAL, 0.006, 0.0, Vector3(0, 0, -0.5))
		"candy":  # icing dripping over a striped front
			var n := maxi(4, roundi(w / 0.17))
			for i in n:
				var x := -w * 0.5 + (i + 0.5) * w / n
				if i % 2 == 0:
					k.box(Vector3(w / n, 0.56, 0.035), Vector3(x, 0, 0), accent.lerp(CREAM, 0.35), 0.015)
				var drip := 0.09 + 0.05 * float((i * 5) % 3)
				k.ball(w / n * 0.52, Vector3(x, 0.29 - drip, -0.01), Color.WHITE, Vector3(1, 1.5, 0.45))
			k.box(Vector3(w + 0.04, 0.12, 0.07), Vector3(0, 0.29, 0), Color.WHITE, 0.03)
		"cabin":  # rough boards with moss along the bottom
			for i in 3:
				var tone := Color("#8A5A3B").lerp(Color("#A97047"), float(i % 2))
				k.box(Vector3(w - 0.03 * (i % 2), 0.17, 0.05), Vector3(0, -0.19 + i * 0.19, -0.005), tone, 0.02)
			for i in maxi(2, roundi(w / 0.35)):
				k.ball(0.09, Vector3(-w * 0.42 + i * 0.36, -0.3, -0.01), Color("#6FA23A"), Vector3(1.4, 0.7, 0.6))
		"crystal":  # a row of set gems
			k.box(Vector3(w, 0.5, 0.03), Vector3(0, 0, 0), base.darkened(0.12), 0.012)
			var n := maxi(2, roundi(w / 0.32))
			for i in n:
				var gem := PackedVector2Array([Vector2(0, 0.17), Vector2(0.1, 0.05), Vector2(0.1, -0.05), Vector2(0, -0.17), Vector2(-0.1, -0.05), Vector2(-0.1, 0.05)])
				k.plate(gem, 0.09, Vector3(-w * 0.5 + (i + 0.5) * w / n, 0, -0.02), accent if i % 2 == 0 else accent.lerp(Color("#CDB4FF"), 0.6), 0.04, 0.12)
		"dome":  # midnight blue with gold trim and stars
			k.box(Vector3(w, 0.5, 0.03), Vector3(0, 0, 0), base.lerp(Color("#2B2D72"), 0.45), 0.012)
			for y: float in [0.23, -0.23]:
				k.box(Vector3(w, 0.03, 0.045), Vector3(0, y, -0.005), GOLD, 0.012)
			var n := maxi(2, roundi(w / 0.34))
			for i in n:
				k.plate(PropKit.star(5, 0.09 if i % 2 == 0 else 0.06, 0.04 if i % 2 == 0 else 0.026), 0.04, Vector3(-w * 0.5 + (i + 0.5) * w / n, 0.03 - 0.07 * (i % 2), -0.02), Color("#FFF3B0"), 0.012, 0.7)
		"void":  # white shell, one slit of light
			k.box(Vector3(w, 0.5, 0.05), Vector3(0, 0, 0), Color("#EDE7F2"), 0.022)
			k.box(Vector3(w - 0.2, 0.06, 0.05), Vector3(0, 0.02, -0.012), accent, 0.02, 1.2)
		_:  # rounded ribs, like a diner front
			var n := maxi(3, roundi(w / 0.2))
			for i in n:
				k.cyl(w / n * 0.48, w / n * 0.48, 0.52, Vector3(-w * 0.5 + (i + 0.5) * w / n, 0, 0.02), accent if i % 2 == 0 else CREAM)


## A lightning bolt outline, `s` from the middle to the tip.
static func bolt(s: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(0.15, 1.0) * s, Vector2(-0.55, -0.1) * s, Vector2(-0.08, -0.1) * s,
		Vector2(-0.2, -1.0) * s, Vector2(0.55, 0.2) * s, Vector2(0.08, 0.2) * s])


# --- Machines (y = 0 is the worktop) ----------------------------------------------------

static func _knobs(k: PropKit, n: int, from: float, to: float, y: float, z: float, c: Color) -> void:
	for i in n:
		var x := lerpf(from, to, float(i) / maxf(1.0, n - 1))
		k.cyl(0.032, 0.026, 0.04, Vector3(x, y, z), c, 0.0, Vector3(-PI * 0.5, 0, 0))


## Bars over glowing coals, food sizzling on them, and a rounded hood.
static func _grill(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.28, 0.2, 0.4), Vector3(0, 0.1, 0.31), IRON, 0.05)
	_knobs(k, 4, -0.42, 0.42, 0.09, 0.1, GOLD)
	k.box(Vector3(1.12, 0.03, 0.3), Vector3(0, 0.2, 0.31), EMBER, 0.01, 1.4)
	for i in 9:
		k.box(Vector3(0.035, 0.035, 0.34), Vector3(-0.52 + i * 0.13, 0.225, 0.31), COAL, 0.014)
	for i in 3:
		k.cyl(0.1, 0.1, 0.05, Vector3(-0.36 + i * 0.36, 0.265, 0.28 + 0.05 * (i % 2)), Color("#8A4B2A"))
		k.cyl(0.085, 0.085, 0.02, Vector3(-0.36 + i * 0.36, 0.298, 0.28 + 0.05 * (i % 2)), accent.lerp(Color("#8A4B2A"), 0.35))
	for x: float in [-0.6, 0.6]:
		k.cyl(0.035, 0.035, 0.5, Vector3(x, 0.42, 0.47), STEEL)
	k.box(Vector3(1.36, 0.12, 0.26), Vector3(0, 0.66, 0.44), accent, 0.055)
	k.box(Vector3(1.24, 0.05, 0.16), Vector3(0, 0.74, 0.46), accent.darkened(0.25), 0.022)


## Two bubbling pots on a stove.
static func _pot(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.28, 0.1, 0.42), Vector3(0, 0.05, 0.31), COAL, 0.035)
	_knobs(k, 4, -0.42, 0.42, 0.05, 0.09, GOLD)
	for p: Array in [[-0.3, 1.0, IRON.lerp(accent, 0.3)], [0.4, 0.74, STEEL]]:
		var s: float = p[1]
		k.push(Vector3(p[0], 0.1, 0.31), Vector3.ZERO, Vector3.ONE * s)
		k.torus(0.17, 0.025, Vector3(0, 0.015, 0), EMBER, 1.6)
		k.lathe(PackedVector2Array([Vector2(0, 0.03), Vector2(0.17, 0.03), Vector2(0.235, 0.1), Vector2(0.25, 0.2), Vector2(0.235, 0.31),
			Vector2(0.215, 0.35), Vector2(0.24, 0.375), Vector2(0.235, 0.4), Vector2(0.205, 0.4), Vector2(0.19, 0.35), Vector2(0, 0.35)]), Vector3.ZERO, p[2])
		k.cyl(0.19, 0.19, 0.02, Vector3(0, 0.36, 0), accent.lightened(0.1), 0.25)
		for b: Array in [[0.07, 0.04, 0.055], [-0.08, -0.02, 0.045], [0.0, -0.1, 0.035], [-0.03, 0.09, 0.04]]:
			k.ball(b[2], Vector3(b[0], 0.375, b[1]), accent.lightened(0.35), Vector3(1, 0.7, 1), 0.25)
		for x: float in [-1.0, 1.0]:
			k.torus(0.06, 0.018, Vector3(x * 0.27, 0.27, 0), COAL, 0.0, Vector3(PI * 0.5, 0, 0))
		k.pop()
	k.tube(PackedVector3Array([Vector3(-0.26, 0.46, 0.3), Vector3(-0.12, 0.66, 0.38), Vector3(-0.02, 0.74, 0.44)]), 0.018, WOOD)


## Twin baskets over hot oil, with a dial panel behind.
static func _fryer(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.26, 0.24, 0.42), Vector3(0, 0.12, 0.31), STEEL, 0.05)
	k.box(Vector3(1.26, 0.34, 0.1), Vector3(0, 0.38, 0.48), accent, 0.045)
	for i in 3:
		k.cyl(0.055, 0.055, 0.03, Vector3(-0.36 + i * 0.36, 0.42, 0.42), CREAM, 0.0, Vector3(-PI * 0.5, 0, 0))
		k.box(Vector3(0.012, 0.045, 0.02), Vector3(-0.36 + i * 0.36, 0.43, 0.4), COAL, 0.003, 0.0, Vector3(0, 0, 0.5 - i * 0.5))
	for x: float in [-0.31, 0.31]:
		k.box(Vector3(0.5, 0.04, 0.3), Vector3(x, 0.235, 0.28), COAL, 0.015)
		k.box(Vector3(0.44, 0.03, 0.24), Vector3(x, 0.245, 0.28), Color("#FFB627"), 0.01, 0.7)
		# The basket: a wire frame heaped with food.
		k.box(Vector3(0.36, 0.1, 0.18), Vector3(x, 0.28, 0.28), IRON, 0.02)
		for i in 7:
			k.box(Vector3(0.04, 0.14, 0.04), Vector3(x - 0.14 + i * 0.047, 0.35 + 0.015 * (i % 3), 0.27 + 0.03 * (i % 2)), GOLD.lerp(accent, 0.25 * (i % 2)), 0.012, 0.0, Vector3(0.2 * (i % 3 - 1), 0, 0.25 * (i % 2) - 0.12))
		k.tube(PackedVector3Array([Vector3(x, 0.32, 0.2), Vector3(x, 0.4, 0.08), Vector3(x, 0.42, 0.0)]), 0.02, COAL)


## Two glass drink jars with taps, and a stack of cups.
static func _tank(k: PropKit, base: Color, accent: Color) -> void:
	k.box(Vector3(1.24, 0.07, 0.4), Vector3(0, 0.035, 0.32), base.darkened(0.35), 0.03)
	var jar := PackedVector2Array([Vector2(0, 0), Vector2(0.19, 0), Vector2(0.21, 0.03), Vector2(0.21, 0.38), Vector2(0.16, 0.46), Vector2(0.16, 0.49)])
	for x: float in [-0.36, 0.36]:
		var drink := accent if x < 0.0 else accent.lerp(Color("#FF8FAB") if accent.r < 0.75 else Color("#7FDBDA"), 0.45)
		k.push(Vector3(x, 0.07, 0.33))
		k.cyl(0.19, 0.19, 0.34, Vector3(0, 0.18, 0), drink, 0.22)
		k.lathe(jar, Vector3.ZERO, GLASS)
		k.cyl(0.18, 0.17, 0.05, Vector3(0, 0.51, 0), STEEL)
		k.ball(0.045, Vector3(0, 0.565, 0), accent.darkened(0.1))
		k.cyl(0.028, 0.028, 0.08, Vector3(0, 0.07, -0.23), STEEL, 0.0, Vector3(PI * 0.5, 0, 0))
		k.box(Vector3(0.03, 0.07, 0.03), Vector3(0, 0.11, -0.25), COAL, 0.01)
		for b: Vector3 in [Vector3(-0.07, 0.28, -0.14), Vector3(0.06, 0.2, -0.16), Vector3(0.1, 0.31, -0.1)]:
			k.ball(0.022, b, CREAM, Vector3.ONE, 0.3)
		k.pop()
	for i in 3:
		k.cyl(0.055, 0.07, 0.1, Vector3(0, 0.12 + i * 0.055, 0.34), CREAM if i % 2 == 0 else accent)


## A polished drinks tower with three pull handles.
static func _tap(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.2, 0.05, 0.4), Vector3(0, 0.025, 0.3), IRON, 0.02)
	for i in 6:
		k.box(Vector3(0.1, 0.012, 0.16), Vector3(-0.4 + i * 0.16, 0.054, 0.2), STEEL, 0.004)
	for x: float in [-0.36, 0.36]:
		k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.11, 0), Vector2(0.11, 0.03), Vector2(0.06, 0.09), Vector2(0.055, 0.34)]), Vector3(x, 0.05, 0.36), STEEL)
	k.cyl(0.125, 0.125, 1.08, Vector3(0, 0.48, 0.36), accent, 0.0, Vector3(0, 0, PI * 0.5), 0.05)
	for x: float in [-0.56, 0.56]:
		k.ball(0.115, Vector3(x, 0.48, 0.36), GOLD, Vector3(0.6, 1, 1))
	var caps := [Color("#FF6B6B"), GOLD, Color("#4CC9F0")]
	for i in 3:
		var x := -0.32 + i * 0.32
		k.torus(0.075, 0.018, Vector3(x, 0.48, 0.235), CREAM, 0.0, Vector3(PI * 0.5, 0, 0))
		k.tube(PackedVector3Array([Vector3(x, 0.46, 0.26), Vector3(x, 0.45, 0.16), Vector3(x, 0.36, 0.13)]), 0.026, STEEL)
		k.cyl(0.02, 0.032, 0.15, Vector3(x, 0.64, 0.24), caps[i], 0.0, Vector3(-0.2, 0, 0))
		k.ball(0.042, Vector3(x, 0.73, 0.222), caps[i])


## A screw press squeezing into a big bowl.
static func _press(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.2, 0.07, 0.4), Vector3(0, 0.035, 0.32), IRON, 0.03)
	for x: float in [-0.46, 0.46]:
		k.cyl(0.05, 0.05, 0.62, Vector3(x, 0.36, 0.35), STEEL)
		k.ball(0.07, Vector3(x, 0.7, 0.35), GOLD)
	k.box(Vector3(1.1, 0.14, 0.2), Vector3(0, 0.6, 0.35), accent, 0.055)
	k.cyl(0.045, 0.045, 0.34, Vector3(0, 0.58, 0.35), STEEL)
	for i in 4:
		k.torus(0.045, 0.012, Vector3(0, 0.42 + i * 0.035, 0.35), IRON)
	k.cyl(0.19, 0.17, 0.06, Vector3(0, 0.36, 0.34), STEEL)
	k.torus(0.13, 0.02, Vector3(0, 0.77, 0.35), COAL)
	k.ball(0.035, Vector3(0.13, 0.8, 0.35), Color("#FF6B6B"))
	k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.12, 0), Vector2(0.2, 0.08), Vector2(0.235, 0.2), Vector2(0.21, 0.2), Vector2(0.17, 0.13), Vector2(0, 0.13)]), Vector3(0, 0.07, 0.31), CREAM)
	k.cyl(0.19, 0.19, 0.02, Vector3(0, 0.235, 0.31), accent, 0.3)
	for p: Array in [[-0.36, 0.0, 0.085], [0.34, 0.03, 0.09], [0.24, -0.06, 0.07]]:
		k.ball(p[2], Vector3(p[0], 0.07 + float(p[2]), 0.28 + float(p[1])), accent.lerp(Color("#FFD166"), 0.35))


## A round-shouldered oven with a glowing window and a chimney.
static func _oven(k: PropKit, base: Color, accent: Color) -> void:
	var shell := base.lerp(CREAM, 0.22) if base.get_luminance() < 0.75 else base.darkened(0.12)
	for x: float in [-0.48, 0.48]:
		k.cyl(0.05, 0.04, 0.06, Vector3(x, 0.03, 0.31), COAL)
	k.box(Vector3(1.22, 0.54, 0.4), Vector3(0, 0.32, 0.31), shell, 0.12)
	# A window front and back, as some ovens show the camera their back.
	for z: float in [0.105, 0.515]:
		var s := -1.0 if z < 0.3 else 1.0
		k.plate(PropKit.rounded(Vector2(0.74, 0.38), 0.12), 0.05, Vector3(-0.14, 0.3, z), IRON, 0.02)
		k.plate(PropKit.rounded(Vector2(0.6, 0.26), 0.08), 0.03, Vector3(-0.14, 0.29, z + s * 0.018), EMBER.lerp(accent, 0.35), 0.01, 1.5)
		k.tube(PackedVector3Array([Vector3(-0.42, 0.5, z + s * 0.045), Vector3(0.14, 0.5, z + s * 0.045)]), 0.02, STEEL, 0.0, -1.0, true)
		for i in 3:
			k.cyl(0.04, 0.034, 0.045, Vector3(0.44, 0.16 + i * 0.14, z + s * 0.01), [GOLD, CREAM, accent][i], 0.0, Vector3(PI * 0.5 * s, 0, 0))
	k.cyl(0.075, 0.075, 0.2, Vector3(0.36, 0.66, 0.36), IRON)
	k.cyl(0.11, 0.09, 0.05, Vector3(0.36, 0.77, 0.36), accent)


## Nimbus' Cloud Oven: the same friendly oven with a puff from its chimney.
static func _cloud_oven(k: PropKit, base: Color, accent: Color) -> void:
	_oven(k, base, accent)
	for c: Array in [[Vector3(0.36, 0.87, 0.36), 0.13], [Vector3(0.24, 0.92, 0.36), 0.1], [Vector3(0.48, 0.92, 0.34), 0.09], [Vector3(0.37, 0.99, 0.37), 0.09]]:
		k.ball(c[1], c[0], Color("#FBF8FF"), Vector3(1, 0.85, 1), 0.2)


## Treats under a glass cloche.
static func _dome(k: PropKit, accent: Color) -> void:
	k.push(Vector3(0, 0, 0.32), Vector3.ZERO, Vector3(1.55, 1, 0.68))
	k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.19, 0.04), Vector2(0.09, 0.07), Vector2(0.09, 0.11), Vector2(0.34, 0.14), Vector2(0.36, 0.17), Vector2(0, 0.17)]), Vector3.ZERO, CREAM)
	k.pop()
	var treats := [accent, Color("#7FDBDA"), GOLD, Color("#CDB4FF"), Color("#FF8FAB")]
	for i in 5:
		var row := 0 if i < 3 else 1
		var x := (-0.26 + i * 0.26) if row == 0 else (-0.13 + (i - 3) * 0.26)
		k.ball(0.105, Vector3(x, 0.26 + row * 0.13, 0.32), treats[i], Vector3(1, 0.85, 1), 0.08)
		k.ball(0.035, Vector3(x, 0.355 + row * 0.13, 0.3), CREAM)
	k.push(Vector3(0, 0.17, 0.32), Vector3.ZERO, Vector3(1.5, 1.15, 0.64))
	var glass := PackedVector2Array()
	for i in 9:
		glass.append(Vector2(cos(PI * 0.5 * i / 8.0), sin(PI * 0.5 * i / 8.0)) * 0.345)
	k.lathe(glass, Vector3.ZERO, GLASS)
	k.pop()
	k.torus(0.03, 0.02, Vector3(0, 0.57, 0.32), GOLD)
	k.ball(0.05, Vector3(0, 0.62, 0.32), GOLD)


## Crystals that cook with their own glow.
static func _crystals(k: PropKit, accent: Color, combo: bool) -> void:
	var cx := -0.34 if combo else 0.0
	var wide := 0.6 if combo else 1.24
	var glow := accent.lerp(Color.WHITE, 0.15)
	k.box(Vector3(wide, 0.09, 0.4), Vector3(cx, 0.045, 0.32), Color("#6D6A8A"), 0.035)
	k.box(Vector3(wide - 0.12, 0.03, 0.28), Vector3(cx, 0.09, 0.3), glow, 0.012, 0.5)
	var spots := [[0.0, 0.17, 0.62, 0.0], [-0.17, 0.12, 0.42, 0.25], [0.17, 0.11, 0.36, -0.28]]
	if not combo:
		spots.append_array([[-0.42, 0.13, 0.5, 0.12], [0.42, 0.14, 0.46, -0.1], [-0.56, 0.08, 0.26, 0.35], [0.57, 0.08, 0.28, -0.35]])
	var tints := [glow, accent.lerp(Color("#CDB4FF"), 0.5), accent.lerp(Color("#FFC8DD"), 0.55)]
	for i in spots.size():
		var s: Array = spots[i]
		k.crystal(s[1], s[2], Vector3(cx + float(s[0]), 0.08, 0.36), tints[i % 3], 0.28, Vector3(0, i * 0.5, s[3]))


## A coil heater with a spark ball; the big one has a bolt between two.
static func _coil(k: PropKit, accent: Color, combo: bool) -> void:
	var at: Array[float] = [-0.4, 0.4]
	if combo:
		at = [-0.34]
	k.box(Vector3(0.6 if combo else 1.26, 0.08, 0.42), Vector3(-0.34 if combo else 0.0, 0.04, 0.31), IRON, 0.035)
	for x in at:
		k.push(Vector3(x, 0.08, 0.32))
		k.cyl(0.19, 0.17, 0.09, Vector3(0, 0.045, 0), COAL)
		k.cyl(0.06, 0.05, 0.42, Vector3(0, 0.28, 0), Color("#C9763B"))
		for i in 5:
			k.torus(0.15 - i * 0.014, 0.024, Vector3(0, 0.13 + i * 0.068, 0), Color("#E08E45").lerp(accent, 0.45), 0.35)
		k.ball(0.095, Vector3(0, 0.54, 0), Color("#FFF7C2"), Vector3.ONE, 1.6)
		k.pop()
	if not combo:
		k.box(Vector3(0.42, 0.03, 0.28), Vector3(0, 0.09, 0.3), EMBER, 0.012, 0.9)
		k.plate(PackedVector2Array([Vector2(-0.28, 0.05), Vector2(-0.1, 0.1), Vector2(-0.06, -0.02), Vector2(0.1, 0.05), Vector2(0.28, -0.03),
			Vector2(0.09, -0.02), Vector2(0.06, 0.0), Vector2(-0.08, -0.1), Vector2(-0.12, 0.03)]), 0.03, Vector3(0, 0.62, 0.32), Color("#FFF7C2"), 0.008, 1.6)


## The frame of a turning kebab spit (the meat itself is the Spin part).
static func _spit(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.2, 0.08, 0.42), Vector3(0, 0.04, 0.31), IRON, 0.035)
	k.cyl(0.21, 0.23, 0.05, Vector3(0, 0.1, 0.32), STEEL)
	for x: float in [-0.42, 0.42]:
		k.box(Vector3(0.14, 0.58, 0.3), Vector3(x, 0.37, 0.34), accent, 0.05)
		for i in 4:
			k.box(Vector3(0.05, 0.035, 0.22), Vector3(x - signf(x) * 0.07, 0.18 + i * 0.13, 0.33), EMBER, 0.012, 1.6)
	k.box(Vector3(0.98, 0.07, 0.3), Vector3(0, 0.68, 0.34), accent.darkened(0.2), 0.03)


## Taffy hooks (the pulled taffy is the Spin part).
static func _taffy(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.24, 0.1, 0.42), Vector3(0, 0.05, 0.31), CREAM, 0.04)
	k.box(Vector3(0.62, 0.58, 0.14), Vector3(0, 0.38, 0.46), accent, 0.07)
	k.cyl(0.2, 0.2, 0.04, Vector3(0, 0.4, 0.375), CREAM, 0.0, Vector3(PI * 0.5, 0, 0))
	for x: float in [-0.46, 0.46]:
		k.cane(0.05, 0.5, Vector3(x, 0.34, 0.33), [Color("#FF5C8A"), Color.WHITE] as Array[Color], 1.4)
		k.ball(0.075, Vector3(x, 0.62, 0.33), [GOLD, Color("#7FDBDA")][int(x > 0.0)])
	for i in 4:
		k.box(Vector3(0.12, 0.06, 0.07), Vector3(-0.36 + i * 0.24, 0.13, 0.17), [Color("#FF8FAB"), Color("#FFF3B0"), Color("#A0E7E5"), Color("#CDB4FF")][i], 0.02)


## A hot plate held in a tiny black hole's pull (its ring is the Spin part).
static func _orbit(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.24, 0.08, 0.42), Vector3(0, 0.04, 0.31), Color("#EDE7F2"), 0.035)
	k.box(Vector3(1.0, 0.02, 0.26), Vector3(0, 0.085, 0.27), accent, 0.008, 1.0)
	for x: float in [-0.5, 0.5]:
		k.tube(PackedVector3Array([Vector3(x, 0.06, 0.42), Vector3(x * 1.08, 0.32, 0.42), Vector3(x * 0.7, 0.52, 0.42)]), 0.04, Color("#EDE7F2"), 0.0, 0.025)
		k.ball(0.045, Vector3(x * 0.68, 0.53, 0.42), accent, Vector3.ONE, 1.4)
	k.rough = 0.15
	k.ball(0.15, Vector3(0, 0.42, 0.33), Color("#120E1C"))
	k.rough = 0.75
	k.torus(0.165, 0.014, Vector3(0, 0.42, 0.33), Color("#FFE0C2"), 1.8, Vector3(PI * 0.5, 0, 0))


## A stand mixer (and, at a full stall, a blender beside it).
static func _mixer(k: PropKit, accent: Color, combo: bool) -> void:
	var body := accent if accent.get_luminance() > 0.12 else accent.lerp(Color("#5C677D"), 0.45)
	var x := -0.36 if combo else -0.34
	k.push(Vector3(x, 0, 0.3), Vector3(0, 0.45, 0))
	k.box(Vector3(0.32, 0.06, 0.46), Vector3(0, 0.03, 0), body, 0.028)
	k.box(Vector3(0.16, 0.42, 0.15), Vector3(0, 0.24, 0.14), body, 0.06)
	k.tube(PackedVector3Array([Vector3(0, 0.5, 0.17), Vector3(0, 0.51, -0.15)]), 0.105, body, 0.0, 0.085, true)
	k.torus(0.1, 0.016, Vector3(0, 0.505, -0.03), STEEL, 0.0, Vector3(PI * 0.5, 0, 0))
	k.ball(0.03, Vector3(0.11, 0.5, 0.1), GOLD)
	k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.08, 0), Vector2(0.14, 0.07), Vector2(0.165, 0.18), Vector2(0.145, 0.18), Vector2(0.12, 0.1), Vector2(0, 0.1)]), Vector3(0, 0.06, -0.1), STEEL)
	k.cyl(0.14, 0.14, 0.02, Vector3(0, 0.215, -0.1), CREAM)
	k.pop()
	if combo:
		# A brass bell to call the finished meal.
		k.cyl(0.08, 0.08, 0.025, Vector3(-0.02, 0.012, 0.36), COAL)
		k.lathe(PackedVector2Array([Vector2(0.075, 0.02), Vector2(0.07, 0.06), Vector2(0.045, 0.085), Vector2(0, 0.095)]), Vector3(-0.02, 0, 0.36), GOLD)
		k.ball(0.014, Vector3(-0.02, 0.105, 0.36), GOLD)
		return
	k.push(Vector3(0.36, 0, 0.32))
	k.cyl(0.15, 0.12, 0.16, Vector3(0, 0.08, 0), body)
	_knobs(k, 2, -0.045, 0.045, 0.08, -0.14, GOLD)
	k.cyl(0.1, 0.13, 0.22, Vector3(0, 0.29, 0), Color("#E7C9A0"), 0.12)
	k.lathe(PackedVector2Array([Vector2(0.11, 0.16), Vector2(0.155, 0.48)]), Vector3.ZERO, GLASS)
	k.cyl(0.165, 0.15, 0.05, Vector3(0, 0.5, 0), body)
	k.ball(0.035, Vector3(0, 0.54, 0), CREAM)
	k.pop()


## A conveyor bringing plates out of a little machine.
static func _belt(k: PropKit, accent: Color) -> void:
	k.box(Vector3(1.24, 0.09, 0.36), Vector3(0, 0.06, 0.32), STEEL, 0.03)
	for x: float in [-0.62, 0.62]:
		k.cyl(0.07, 0.07, 0.34, Vector3(x, 0.09, 0.32), COAL, 0.0, Vector3(PI * 0.5, 0, 0))
	k.box(Vector3(1.24, 0.05, 0.32), Vector3(0, 0.135, 0.32), COAL, 0.02)
	for i in 8:
		k.box(Vector3(0.025, 0.012, 0.3), Vector3(-0.55 + i * 0.15, 0.163, 0.32), accent, 0.004)
	for i in 3:
		var x := -0.48 + i * 0.28
		k.cyl(0.1, 0.115, 0.02, Vector3(x, 0.178, 0.31), CREAM)
		k.cyl(0.06, 0.06, 0.07, Vector3(x, 0.22, 0.31), accent.lerp(GOLD, 0.2 + 0.25 * i))
		k.cyl(0.035, 0.035, 0.075, Vector3(x, 0.222, 0.31), CREAM)
	k.box(Vector3(0.34, 0.5, 0.42), Vector3(0.46, 0.36, 0.33), accent, 0.08)
	k.box(Vector3(0.04, 0.2, 0.3), Vector3(0.29, 0.26, 0.33), COAL, 0.015)
	k.plate(PropKit.circle(0.075), 0.03, Vector3(0.46, 0.42, 0.11), CREAM, 0.01)
	k.box(Vector3(0.012, 0.06, 0.02), Vector3(0.46, 0.44, 0.09), COAL, 0.003, 0.0, Vector3(0, 0, 0.6))
	k.cyl(0.04, 0.05, 0.09, Vector3(0.46, 0.65, 0.36), IRON)


# --- Moving parts ---------------------------------------------------------------------------

## The part StallDress turns while the stall cooks ("axis" meta: y or z).
static func _spin_part(top: String, spec: Dictionary, combo: bool) -> MeshInstance3D:
	var accent := Color(str(spec.get("accent", "#E84855")))
	var at := Vector3.ZERO
	var axis := "y"
	var draw: Callable
	match top:
		"spit":
			at = Vector3(0, TOP + 0.12, 0.32)
			draw = func(k: PropKit) -> void:
				var side := PackedVector2Array([Vector2(0, 0)])
				for i in 7:
					side.append(Vector2(0.1 + i * 0.014, 0.02 + i * 0.07))
					side.append(Vector2(0.125 + i * 0.014, 0.05 + i * 0.07))
				side.append(Vector2(0, 0.5))
				k.lathe(side, Vector3.ZERO, Color("#A8552E"))
				for i in 6:
					var a := TAU * i / 6.0
					k.box(Vector3(0.05, 0.3, 0.02), Vector3(cos(a) * 0.17, 0.27, sin(a) * 0.17), Color("#C9733E").lerp(accent, 0.3 * (i % 2)), 0.01, 0.0, Vector3(0.16, PI * 0.5 - a, 0))
		"taffy":
			at = Vector3(0, TOP + 0.4, 0.29)
			axis = "z"
			draw = func(k: PropKit) -> void:
				k.cyl(0.05, 0.05, 0.1, Vector3(0, 0, 0.03), GOLD, 0.0, Vector3(PI * 0.5, 0, 0))
				k.cane(0.055, 0.56, Vector3.ZERO, [Color("#FF8FAB"), Color("#FFF3B0"), Color.WHITE] as Array[Color], 2.5)
				for y: float in [-0.29, 0.29]:
					k.ball(0.07, Vector3(0, y, 0), Color("#FF8FAB"))
		"orbit":
			at = Vector3(0, TOP + 0.42, 0.33)
			draw = func(k: PropKit) -> void:
				k.push(Vector3.ZERO, Vector3(0.42, 0, 0.2))
				k.torus(0.27, 0.022, Vector3.ZERO, accent, 1.3, Vector3.ZERO, Vector3(1, 0.4, 1))
				for i in 3:
					var a := TAU * i / 3.0
					k.cyl(0.05, 0.05, 0.03, Vector3(cos(a) * 0.27, 0, sin(a) * 0.27), Color("#8A4B2A"))
				k.pop()
		"mixer":
			at = Vector3(-0.36 if combo else -0.34, 0, 0.3) + Basis(Vector3.UP, 0.45) * Vector3(0, TOP + 0.33, -0.1)
			draw = func(k: PropKit) -> void:
				k.cyl(0.014, 0.014, 0.16, Vector3(0, 0.05, 0), STEEL)
				for i in 2:
					k.torus(0.05, 0.009, Vector3(0, -0.05, 0), STEEL, 0.0, Vector3(PI * 0.5, i * PI * 0.5, 0), Vector3(1, 1, 1.4))
		_:
			return null
	var mi := PropKit.place(PropKit.cached("spin:%s:%s:%s" % [top, combo, accent.to_html()], draw, false), null, "Spin", false)
	mi.position = at
	mi.set_meta(&"axis", axis)
	return mi
