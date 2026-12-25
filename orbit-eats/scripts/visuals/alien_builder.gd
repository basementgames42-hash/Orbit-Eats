class_name AlienBuilder
extends RefCounted
## The aliens of planets 5-14, each drawn by hand with PropKit: one merged
## mesh with the same cartoon light and dark outline as the Blender aliens.
## They stand on y = 0, face -Z and are about 1 m tall (VIPs a bit more). The
## camera mostly sees them from behind and above, in the queue, so every one
## has something to show on its back and on top.

const IDS: Array[String] = [
	"glubb", "shellby", "drifty", "kraken_king",
	"sandling", "cactoid", "scuttler", "sultan_sphinx",
	"sparkle", "ohmlet", "zapper",
	"puffcap", "mossle", "sporeling", "myco_monarch",
	"bolty", "sprocket", "piston_pete", "overseer",
	"gumdrop", "lollo", "marshmallow", "candy_queen",
	"croakle", "gloopy", "mudskip", "bog_boss",
	"shardling", "glimmer", "quartzo", "prism_empress",
	"twinkle", "nebulon", "voidle", "star_sovereign",
	"blinkit", "tempo", "graviton", "void_emperor",
]
const VIPS: Array[String] = ["kraken_king", "sultan_sphinx", "myco_monarch", "overseer", "candy_queen", "bog_boss",
	"prism_empress", "star_sovereign", "void_emperor"]

const INK := Color("#241F33")
const WHITE := Color("#FFFFFF")
const GOLD := Color("#FFC93C")
const BLUSH := Color("#FF8FA0")
const TONGUE := Color("#FF6F86")


static func build(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	root.add_child(ModelFactory.toon(mesh(id)))
	root.scale = Vector3.ONE * (1.12 if VIPS.has(id) else 1.0)
	return root


static func mesh(id: String) -> ArrayMesh:
	return PropKit.cached("alien_" + id, func(k: PropKit) -> void:
		k.detail = 0.66
		(AlienBuilder as GDScript).call("_" + id, k), false)


# --- Shared parts --------------------------------------------------------------------

## A side profile from a flat list: radius, height, radius, height...
static func _p(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


## A big shiny eye looking forward. `look` turns the pupil (-1..1); `lid`
## adds a heavy eyelid (regal, sleepy or grumpy).
static func _eye(k: PropKit, at: Vector3, r: float, look: Vector2 = Vector2.ZERO, lid: Color = Color(0, 0, 0, 0), iris: Color = INK) -> void:
	k.ball(r, at, WHITE)
	var p := at + Vector3(look.x * r * 0.35, look.y * r * 0.35, -r * 0.58)
	k.ball(r * 0.66, p, iris, Vector3(1, 1, 0.8))
	if iris != INK:
		k.ball(r * 0.36, p + Vector3(0, 0, -r * 0.3), INK, Vector3(1, 1, 0.8))
	k.ball(r * 0.2, p + Vector3(-r * 0.22, r * 0.26, -r * 0.42), WHITE, Vector3.ONE, 0.6)
	if lid.a > 0.0:
		k.ball(r * 1.1, at + Vector3(0, r * 0.34, r * 0.1), lid, Vector3(1, 0.82, 1.04))


static func _eyes(k: PropKit, gap: float, y: float, z: float, r: float, lid: Color = Color(0, 0, 0, 0), iris: Color = INK) -> void:
	for s in [-1.0, 1.0]:
		_eye(k, Vector3(s * gap, y, z), r, Vector2(-s * 0.18, 0), lid, iris)


## A curved smile; its ends bend back round the face by `bend`.
static func _smile(k: PropKit, at: Vector3, w: float, sag: float = 0.035, bend: float = 0.02, color: Color = INK) -> void:
	k.tube(PackedVector3Array([at + Vector3(-w, sag, bend), at + Vector3(-w * 0.5, sag * 0.22, bend * 0.25), at + Vector3(w * 0.5, sag * 0.22, bend * 0.25), at + Vector3(w, sag, bend)]), 0.013, color, 0.0, -1.0, false, 6)


## An open, laughing mouth.
static func _mouth(k: PropKit, at: Vector3, w: float, h: float) -> void:
	k.ball(1.0, at, Color("#5A1730"), Vector3(w, h, 0.035))
	k.ball(1.0, at + Vector3(0, -h * 0.4, -0.014), TONGUE, Vector3(w * 0.62, h * 0.5, 0.028))


static func _cheeks(k: PropKit, gap: float, y: float, z: float, color: Color = BLUSH) -> void:
	for s in [-1.0, 1.0]:
		k.ball(1.0, Vector3(s * gap, y, z), color, Vector3(0.048, 0.034, 0.022))


static func _feet(k: PropKit, gap: float, z: float, size: Vector3, color: Color) -> void:
	for s in [-1.0, 1.0]:
		k.ball(1.0, Vector3(s * gap, size.y * 0.85, z), color, size)


## Both arms: shoulder to elbow to hand, given for the right side.
static func _arms(k: PropKit, a: Vector3, b: Vector3, c: Vector3, r: float, color: Color, hand: Color, hand_r: float = 0.0) -> void:
	for s in [-1.0, 1.0]:
		var f := Vector3(s, 1, 1)
		k.tube(PackedVector3Array([a * f, b * f, c * f]), r, color, 0.0, -1.0, false, 8)
		k.ball(hand_r if hand_r > 0.0 else r * 1.7, c * f, hand)


static func _legs(k: PropKit, gap: float, top: float, r: float, color: Color, shoe: Color) -> void:
	for s in [-1.0, 1.0]:
		k.cyl(r, r, top, Vector3(s * gap, top * 0.5, 0), color)
		k.ball(1.0, Vector3(s * gap, 0.045, -0.035), shoe, Vector3(0.075, 0.05, 0.105))


## A round patch lying on an egg shape (centre `c`, half-size `radii`).
static func _spot(k: PropKit, c: Vector3, radii: Vector3, dir: Vector3, r: float, color: Color, thick: float = 0.28, emit: float = 0.0) -> void:
	var d := dir.normalized()
	var n := (d / radii).normalized()
	k.ball(r, c + d * radii, color, Vector3(1, 1, thick), emit, Basis.looking_at(n, Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).get_euler())


## Pointed ears (or petals), flattened front to back.
static func _ear(k: PropKit, at: Vector3, lean: float, length: float, width: float, color: Color, inner: Color, thick: float = 0.36) -> void:
	k.push(at, Vector3(0, 0, -lean), Vector3(1, 1, thick))
	k.lathe(_p([0, 0, width * 0.36, 0.0, width * 0.5, length * 0.3, width * 0.4, length * 0.62, width * 0.17, length * 0.9, 0, length]), Vector3.ZERO, color, 0.0, Vector3.ZERO, 14)
	k.lathe(_p([0, 0, width * 0.24, 0.02, width * 0.34, length * 0.3, width * 0.26, length * 0.56, 0, length * 0.8]), Vector3(0, 0.02, -width * 0.36), inner, 0.0, Vector3.ZERO, 12)
	k.pop()


static func _crown(k: PropKit, at: Vector3, r: float, gem: Color, points: int = 5, tilt: Vector3 = Vector3.ZERO) -> void:
	k.push(at, tilt)
	k.lathe(_p([r * 0.8, 0, r, 0, r * 1.05, 0.045, r * 0.98, 0.1, r * 0.8, 0.1]), Vector3.ZERO, GOLD, 0.12)
	k.ball(1.0, Vector3(0, 0.06, 0), gem.darkened(0.25), Vector3(r * 0.84, 0.07, r * 0.84))
	for i in points:
		var a := TAU * i / points - PI * 0.5
		var out := Vector3(cos(a), 0, sin(a)) * r * 0.93
		k.cyl(minf(0.05, r * 0.32), 0.008, 0.13, out + Vector3(0, 0.155, 0), GOLD, 0.12)
		k.ball(0.028, out + Vector3(0, 0.23, 0), gem, Vector3.ONE, 0.35)
	k.ball(0.036, Vector3(0, 0.052, -r * 1.03), gem, Vector3(1, 1.25, 0.6), 0.4)
	k.pop()


## A lightning bolt outline, `h` tall, centred.
static func _bolt(h: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in [Vector2(0.1, 0.5), Vector2(-0.26, -0.06), Vector2(-0.03, -0.06), Vector2(-0.12, -0.5), Vector2(0.27, 0.1), Vector2(0.04, 0.1), Vector2(0.24, 0.5)]:
		out.append(p * h)
	return out


## A crab claw at `at`; `s` is the side.
static func _claw(k: PropKit, at: Vector3, s: float, color: Color) -> void:
	k.push(at, Vector3(0.25, -s * 0.35, 0))
	k.ball(0.125, Vector3.ZERO, color, Vector3(0.95, 0.85, 1.05))
	k.cyl(0.075, 0.014, 0.2, Vector3(s * 0.055, 0.045, -0.15), color, 0.0, Vector3(-PI * 0.5 + 0.12, s * 0.16, 0))
	k.cyl(0.055, 0.012, 0.16, Vector3(-s * 0.055, -0.005, -0.14), color.darkened(0.12), 0.0, Vector3(-PI * 0.5 - 0.1, -s * 0.2, 0))
	k.pop()


static func _crab_legs(k: PropKit, w: float, y: float, z: float, color: Color) -> void:
	for s in [-1.0, 1.0]:
		for i in 3:
			var zz := z + i * 0.13
			k.tube(PackedVector3Array([Vector3(s * w, y, zz), Vector3(s * (w + 0.15), y + 0.06, zz + 0.02), Vector3(s * (w + 0.2), 0.0, zz + 0.05)]), 0.034, color, 0.0, 0.016, false, 6)


static func _bow(k: PropKit, at: Vector3, w: float, color: Color, turn: float = 0.0) -> void:
	k.push(at, Vector3(0, turn, 0))
	for s in [-1.0, 1.0]:
		k.plate(PackedVector2Array([Vector2(0, w * 0.12), Vector2(s * w * 0.8, w * 0.52), Vector2(s * w, w * 0.34), Vector2(s * w, -w * 0.34), Vector2(s * w * 0.8, -w * 0.52), Vector2(0, -w * 0.12)]), w * 0.4, Vector3.ZERO, color, w * 0.12)
	k.ball(w * 0.27, Vector3(0, 0, -0.01), color.darkened(0.18))
	k.pop()


static func _curls(k: PropKit, list: Array, color: Color, other: Color) -> void:
	for i in list.size():
		var c: Array = list[i]
		k.ball(c[3], Vector3(c[0], c[1], c[2]), color if i % 2 == 0 else other)


# --- Coral Cove -------------------------------------------------------------------------

static func _glubb(k: PropKit) -> void:
	var o := Color("#FF8A1F")
	var c := Vector3(0, 0.5, 0)
	k.ball(1.0, c, o, Vector3(0.33, 0.37, 0.36))
	k.ball(1.0, Vector3(0, 0.42, -0.13), Color("#FFE3B8"), Vector3(0.24, 0.24, 0.25))
	for z: float in [-0.07, 0.19]:
		var f := sqrt(1.0 - pow(z / 0.36, 2.0))
		k.torus(0.33 * f, 0.036, Vector3(0, 0.5, z), WHITE, 0.0, Vector3(PI * 0.5, 0, 0), Vector3(1.0, 1.25, 1.12))
	_eyes(k, 0.16, 0.66, -0.24, 0.112)
	k.torus(0.075, 0.034, Vector3(0, 0.46, -0.365), Color("#FF6B3D"), 0.0, Vector3(PI * 0.5, 0, 0), Vector3(1.25, 1, 0.85))
	k.ball(1.0, Vector3(0, 0.46, -0.365), Color("#5A1730"), Vector3(0.075, 0.05, 0.02))
	k.plate(_p([-0.2, 0.0, -0.13, 0.15, 0.0, 0.2, 0.13, 0.15, 0.22, 0.0]), 0.06, Vector3(0, 0.83, 0.03), Color("#F2670E"), 0.025, 0.0, Vector3(0, PI * 0.5, 0))
	for s in [-1.0, 1.0]:
		k.leaf(0.4, 0.27, 0.25, Vector3(0, 0.46, 0.3), Vector3(-0.3, s * 0.5, 0), Color("#F2670E"), WHITE)
		k.leaf(0.26, 0.2, 0.7, Vector3(s * 0.29, 0.47, -0.02), Vector3(0.1, s * 1.75, 0), Color("#F2670E"), WHITE)
	_feet(k, 0.13, -0.07, Vector3(0.1, 0.045, 0.15), Color("#F2670E"))


static func _shellby(k: PropKit) -> void:
	var red := Color("#F0475A")
	k.ball(1.0, Vector3(0, 0.3, -0.08), red, Vector3(0.28, 0.23, 0.26))
	k.ball(1.0, Vector3(0, 0.26, -0.18), Color("#FFB3A0"), Vector3(0.2, 0.15, 0.18))
	k.push(Vector3(0, 0.36, 0.14), Vector3(0.5, 0, 0))
	k.ball(1.0, Vector3(0, 0.0, 0), Color("#FFE2A8"), Vector3(0.31, 0.2, 0.31))
	for i in 6:
		var f := i / 5.0
		k.torus(lerpf(0.21, 0.02, f), lerpf(0.115, 0.045, f), Vector3(sin(i * 1.4) * 0.02, 0.05 + i * 0.098, cos(i * 1.4) * 0.02), Color("#FFE2A8") if i % 2 == 0 else Color("#F39A4A"))
	k.pop()
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.09, 0.44, -0.2), Vector3(s * 0.13, 0.66, -0.27)]), 0.032, red)
		_eye(k, Vector3(s * 0.13, 0.7, -0.28), 0.095, Vector2(-s * 0.2, 0))
		k.tube(PackedVector3Array([Vector3(s * 0.22, 0.28, -0.18), Vector3(s * 0.36, 0.26, -0.24), Vector3(s * 0.4, 0.33, -0.32)]), 0.045, red)
		_claw(k, Vector3(s * 0.4, 0.38, -0.34), s, red)
	_crab_legs(k, 0.22, 0.2, -0.1, red.darkened(0.18))
	_smile(k, Vector3(0, 0.255, -0.355), 0.075)
	_cheeks(k, 0.15, 0.31, -0.31, Color("#FF9AA5"))


static func _drifty(k: PropKit) -> void:
	var v := Color("#B07CFA")
	var c := Vector3(0, 0.68, 0)
	k.lathe(_p([0, 0.56, 0.3, 0.55, 0.375, 0.6, 0.385, 0.7, 0.34, 0.86, 0.22, 0.98, 0, 1.03]), Vector3.ZERO, v, 0.1)
	for i in 11:
		var a := TAU * i / 11.0
		k.ball(0.078, Vector3(cos(a) * 0.32, 0.565, sin(a) * 0.32), Color("#E2CBFF"), Vector3(1, 0.8, 1), 0.1)
	for d: Vector3 in [Vector3(0, 1, 0.1), Vector3(0.7, 0.7, 0.5), Vector3(-0.7, 0.7, 0.5), Vector3(0, 0.5, 1), Vector3(0.85, 0.2, 0.6), Vector3(-0.85, 0.2, 0.6), Vector3(0.6, 0.75, -0.5), Vector3(-0.6, 0.75, -0.5)]:
		_spot(k, c, Vector3(0.385, 0.345, 0.385), d, 0.07 if d.y > 0.4 else 0.05, Color("#E2CBFF"), 0.25, 0.15)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var thick := 0.045 if i % 2 == 0 else 0.026
		k.tube(PackedVector3Array([out * 0.2 + Vector3(0, 0.56, 0), out * 0.24 + side * 0.05 + Vector3(0, 0.4, 0), out * 0.2 - side * 0.05 + Vector3(0, 0.22, 0), out * 0.26 + side * 0.03 + Vector3(0, 0.03, 0)]),
			thick, Color("#FF9BD8") if i % 2 == 0 else Color("#E2CBFF"), 0.1, 0.012, false, 7)
	_eyes(k, 0.135, 0.73, -0.32, 0.098)
	_smile(k, Vector3(0, 0.635, -0.385), 0.06)
	_cheeks(k, 0.235, 0.66, -0.315)


static func _kraken_king(k: PropKit) -> void:
	var b := Color("#5F66E0")
	var c := Vector3(0, 0.74, 0.02)
	var r := Vector3(0.36, 0.4, 0.35)
	k.ball(1.0, c, b, r)
	k.ball(1.0, Vector3(0, 0.42, 0), b, Vector3(0.3, 0.2, 0.29))
	for d: Vector3 in [Vector3(0.3, 0.5, 0.9), Vector3(-0.5, 0.3, 0.8), Vector3(0.75, 0.1, 0.6), Vector3(-0.1, 0.0, 1), Vector3(-0.85, 0.5, 0.2)]:
		_spot(k, c, r, d, 0.075, Color("#8F9BFF"))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		k.tube(PackedVector3Array([out * 0.16 + Vector3(0, 0.36, 0), out * 0.34 + Vector3(0, 0.2, 0), out * 0.45 + Vector3(0, 0.07, 0), out * 0.55 + side * 0.06 + Vector3(0, 0.1, 0), out * 0.53 + side * 0.13 + Vector3(0, 0.19, 0)]),
			0.082, b, 0.0, 0.028, false, 9)
		for j in 2:
			k.ball(0.028, out * (0.36 + j * 0.1) + Vector3(0, 0.235 - j * 0.115, 0) + out * 0.03, Color("#BFD4FF"), Vector3(1, 0.6, 1))
	for i in 12:
		var a := TAU * i / 12.0
		k.ball(0.036, Vector3(cos(a) * 0.315, 0.5, sin(a) * 0.305), Color("#FFF8EC"), Vector3.ONE, 0.15)
	_eye(k, Vector3(0, 0.78, -0.27), 0.165, Vector2(0, -0.1), b.lightened(0.12), Color("#FFB627"))
	_smile(k, Vector3(0, 0.585, -0.325), 0.1, 0.03, 0.03)
	_crown(k, Vector3(0, 1.08, 0.03), 0.2, Color("#FFF8EC"), 6, Vector3(0.08, 0, 0.06))


# --- Dune Diner -------------------------------------------------------------------------

static func _sandling(k: PropKit) -> void:
	var s1 := Color("#FFC95A")
	var pale := Color("#FFF2CF")
	k.ball(1.0, Vector3(0, 0.3, 0.02), s1, Vector3(0.32, 0.3, 0.31))
	k.ball(1.0, Vector3(0, 0.56, -0.04), s1, Vector3(0.3, 0.25, 0.27))
	k.ball(1.0, Vector3(0, 0.28, -0.14), pale, Vector3(0.22, 0.22, 0.2))
	k.ball(1.0, Vector3(0, 0.49, -0.21), pale, Vector3(0.14, 0.1, 0.12))
	for s in [-1.0, 1.0]:
		_ear(k, Vector3(s * 0.15, 0.7, 0.02), s * 0.42, 0.46, 0.27, s1, Color("#FFA98A"))
	for b: Array in [[0.03, 0.2, 0.34, 0.09], [0.08, 0.3, 0.44, 0.115], [0.11, 0.44, 0.47, 0.1]]:
		k.ball(b[3], Vector3(b[0], b[1], b[2]), s1)
	k.ball(0.075, Vector3(0.12, 0.55, 0.45), pale)
	_eyes(k, 0.125, 0.6, -0.25, 0.095)
	k.ball(1.0, Vector3(0, 0.525, -0.33), INK, Vector3(0.035, 0.026, 0.026))
	_smile(k, Vector3(0, 0.46, -0.33), 0.05, 0.025)
	_feet(k, 0.14, -0.17, Vector3(0.095, 0.06, 0.13), pale)
	for i in 9:   # crumbling a little at the edges
		var a := i * 2.4
		k.ball(0.04 + 0.018 * (i % 3), Vector3(cos(a) * (0.33 + 0.04 * (i % 2)), 0.018, 0.04 + sin(a) * 0.32), s1.darkened(0.06), Vector3(1.2, 0.55, 1.2))


static func _cactoid(k: PropKit) -> void:
	var g := Color("#55B265")
	var dark := Color("#3F9150")
	k.lathe(_p([0, 0, 0.17, 0, 0.19, 0.02, 0.225, 0.19, 0.255, 0.2, 0.262, 0.27, 0.21, 0.28, 0, 0.26]), Vector3.ZERO, Color("#E07F4F"))
	k.lathe(_p([0, 0.25, 0.18, 0.26, 0.212, 0.4, 0.215, 0.78, 0.19, 0.95, 0.11, 1.04, 0, 1.07]), Vector3.ZERO, g)
	for i in 9:
		var a := TAU * (i + 0.5) / 9.0 + PI * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([out * 0.2 + Vector3(0, 0.3, 0), out * 0.212 + Vector3(0, 0.55, 0), out * 0.212 + Vector3(0, 0.78, 0), out * 0.15 + Vector3(0, 0.99, 0)]), 0.026, dark, 0.0, 0.012, false, 6)
		for y: float in [0.42, 0.62, 0.84]:
			if absf(out.x) > 0.45 or out.z > 0.0:
				k.cyl(0.013, 0.002, 0.07, out * 0.265 + Vector3(0, y + 0.03 * (i % 2), 0), Color("#FFF8E2"), 0.0, Vector3(0, -a, -PI * 0.5), 0.002, 5)
	k.tube(PackedVector3Array([Vector3(0.18, 0.5, 0), Vector3(0.36, 0.5, 0), Vector3(0.39, 0.6, 0), Vector3(0.39, 0.75, 0)]), 0.078, g, 0.0, 0.07)
	k.ball(0.07, Vector3(0.39, 0.76, 0), g)
	k.tube(PackedVector3Array([Vector3(-0.18, 0.62, 0), Vector3(-0.33, 0.62, 0), Vector3(-0.36, 0.7, 0), Vector3(-0.36, 0.86, 0)]), 0.07, g, 0.0, 0.062)
	k.ball(0.062, Vector3(-0.36, 0.87, 0), g)
	for f: Array in [[0.02, 1.07, 0.02, 0.17], [-0.36, 0.93, 0.0, 0.1]]:
		for i in 6:
			k.leaf(f[3], f[3] * 0.72, 0.7, Vector3(f[0], f[1], f[2]), Vector3(-0.55, TAU * i / 6.0, 0), Color("#FF5C9E"), Color("#FFB3D4"))
		k.ball(f[3] * 0.3, Vector3(f[0], f[1] + 0.035, f[2]), Color("#FFD94A"))
	_eyes(k, 0.092, 0.74, -0.18, 0.083)
	_mouth(k, Vector3(0, 0.6, -0.213), 0.05, 0.038)
	_cheeks(k, 0.15, 0.645, -0.165)


static func _scuttler(k: PropKit) -> void:
	var tan1 := Color("#C98C52")
	var dark := Color("#8F5E36")
	k.ball(1.0, Vector3(0, 0.3, -0.06), Color("#F3D7A2"), Vector3(0.33, 0.19, 0.3))
	for i in 3:
		k.ball(1.0, Vector3(0, 0.37 + 0.015 * i, -0.02 + i * 0.14), tan1 if i % 2 == 0 else dark, Vector3(0.38 - i * 0.05, 0.21 - i * 0.02, 0.24 - i * 0.02))
	k.tube(PackedVector3Array([Vector3(0, 0.38, 0.42), Vector3(0, 0.52, 0.56), Vector3(0, 0.74, 0.56), Vector3(0, 0.9, 0.42)]), 0.085, tan1, 0.0, 0.06)
	for p: Array in [[0.47, 0.52], [0.62, 0.58], [0.77, 0.535]]:
		k.torus(0.07, 0.022, Vector3(0, p[0], p[1]), dark, 0.0, Vector3(0.4, 0, 0))
	k.cyl(0.062, 0.006, 0.17, Vector3(0, 0.93, 0.31), Color("#E8475A"), 0.0, Vector3(-1.9, 0, 0))
	for e: Array in [[-0.16, 0.62], [0.0, 0.72], [0.16, 0.62]]:
		k.tube(PackedVector3Array([Vector3(e[0] * 0.8, 0.46, -0.16), Vector3(e[0], e[1] - 0.04, -0.24)]), 0.028, tan1)
		_eye(k, Vector3(e[0], e[1], -0.25), 0.083, Vector2(-e[0] * 1.5, 0))
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.28, 0.28, -0.16), Vector3(s * 0.43, 0.26, -0.22), Vector3(s * 0.46, 0.32, -0.3)]), 0.045, tan1)
		_claw(k, Vector3(s * 0.45, 0.36, -0.34), s, tan1)
	_crab_legs(k, 0.27, 0.22, -0.06, dark)
	_smile(k, Vector3(0, 0.25, -0.355), 0.08)


static func _sultan_sphinx(k: PropKit) -> void:
	var gold := Color("#F7C548")
	var blue := Color("#2F78C4")
	var face := Color("#FFE2A6")
	k.lathe(_p([0, 0, 0.32, 0, 0.36, 0.08, 0.33, 0.34, 0.23, 0.6, 0, 0.62]), Vector3.ZERO, gold)
	k.ball(1.0, Vector3(0, 0.33, -0.17), face, Vector3(0.21, 0.24, 0.18))
	for s in [-1.0, 1.0]:
		k.ball(1.0, Vector3(s * 0.28, 0.15, 0.03), gold, Vector3(0.14, 0.16, 0.22))
		k.ball(1.0, Vector3(s * 0.13, 0.07, -0.3), face, Vector3(0.09, 0.07, 0.15))
		# The headdress hangs in striped lappets.
		for i in 5:
			k.box(Vector3(0.13 - i * 0.006, 0.075, 0.11), Vector3(s * (0.255 - i * 0.012), 0.77 - i * 0.07, -0.09 - i * 0.012), blue if i % 2 == 0 else gold, 0.02)
		_ear(k, Vector3(s * 0.17, 1.0, 0.0), s * 0.3, 0.2, 0.16, gold, Color("#FFB08A"), 0.45)
	k.ball(1.0, Vector3(0, 0.82, -0.06), face, Vector3(0.23, 0.21, 0.21))
	k.ball(1.0, Vector3(0, 0.88, 0.05), blue, Vector3(0.29, 0.24, 0.25))
	for i in 4:   # gold stripes over the headdress
		var y := 0.74 + i * 0.09
		var f := sqrt(maxf(0.05, 1.0 - pow((y - 0.88) / 0.24, 2.0)))
		k.torus(0.28 * f, 0.022, Vector3(0, y, 0.05), gold, 0.05, Vector3.ZERO, Vector3(1.02, 1, 0.9))
	for i in 5:
		k.box(Vector3(0.2 - i * 0.012, 0.075, 0.07), Vector3(0, 0.72 - i * 0.07, 0.26 - i * 0.004), blue if i % 2 == 0 else gold, 0.02)
	k.torus(0.235, 0.03, Vector3(0, 0.935, -0.05), gold, 0.1, Vector3(0.12, 0, 0))
	k.crystal(0.042, 0.1, Vector3(0, 0.93, -0.3), Color("#E63946"), 0.4)
	_eyes(k, 0.098, 0.835, -0.215, 0.078, gold)
	k.ball(1.0, Vector3(0, 0.765, -0.275), Color("#D9775C"), Vector3(0.03, 0.02, 0.02))
	_smile(k, Vector3(0, 0.705, -0.255), 0.05, 0.022)
	k.cyl(0.05, 0.034, 0.14, Vector3(0, 0.6, -0.27), blue)
	k.torus(0.043, 0.012, Vector3(0, 0.6, -0.27), gold)
	k.tube(PackedVector3Array([Vector3(0.12, 0.1, 0.3), Vector3(0.36, 0.08, 0.36), Vector3(0.45, 0.22, 0.24), Vector3(0.44, 0.36, 0.22)]), 0.045, gold, 0.0, 0.035)
	k.ball(0.07, Vector3(0.44, 0.39, 0.22), Color("#C9822B"))
	_crown(k, Vector3(0, 1.09, 0.05), 0.15, Color("#E63946"))


# --- Volt Vista --------------------------------------------------------------------------

static func _sparkle(k: PropKit) -> void:
	var y := Color("#FFE234")
	var cy := Color("#3FC9F5")
	for i in 9:
		var a := TAU * i / 9.0 + PI * 0.5
		k.push(Vector3(cos(a) * 0.36, 0.64 + sin(a) * 0.36, 0.03), Vector3(0, 0, a - PI * 0.5))
		k.plate(_bolt(0.27 if i % 2 == 0 else 0.21), 0.06, Vector3.ZERO, cy if i % 2 else Color("#FFB51F"), 0.014, 0.35)
		k.pop()
	k.ball(0.3, Vector3(0, 0.64, 0), y, Vector3.ONE, 0.18)
	for d: Vector3 in [Vector3(0.5, 0.4, 0.8), Vector3(-0.5, -0.2, 0.8), Vector3(0, 0.9, 0.4)]:
		_spot(k, Vector3(0, 0.64, 0), Vector3.ONE * 0.3, d, 0.05, Color("#FFF7B8"), 0.25, 0.4)
	_eye(k, Vector3(0, 0.68, -0.21), 0.14, Vector2.ZERO, Color(0, 0, 0, 0), Color("#2C9CD6"))
	_smile(k, Vector3(0, 0.5, -0.262), 0.07, 0.03, 0.025)
	_cheeks(k, 0.18, 0.55, -0.22, Color("#FF9E3D"))
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.1, 0.38, 0), Vector3(s * 0.17, 0.27, 0), Vector3(s * 0.08, 0.18, 0), Vector3(s * 0.13, 0.05, 0)]), 0.03, cy, 0.2, -1.0, true, 7)
		k.ball(1.0, Vector3(s * 0.13, 0.045, -0.03), INK.lightened(0.15), Vector3(0.075, 0.05, 0.1))


static func _ohmlet(k: PropKit) -> void:
	var p := Color("#A45BE8")
	var steel := Color("#C5CEDB")
	k.lathe(_p([0, 0.12, 0.2, 0.13, 0.275, 0.2, 0.28, 0.3, 0.225, 0.37, 0.225, 0.6, 0.28, 0.67, 0.285, 0.82, 0.21, 0.92, 0, 0.95]), Vector3.ZERO, p)
	for i in 3:
		k.cyl(0.236, 0.236, 0.052, Vector3(0, 0.405 + i * 0.08, 0), [Color("#FFD23F"), Color("#FF5D8F"), Color("#3FC9F5")][i], 0.08)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.07, 0.92, 0), Vector3(s * 0.09, 1.04, 0), Vector3(s * 0.2, 1.08, 0), Vector3(s * 0.21, 1.17, 0)]), 0.021, steel)
		k.ball(0.055, Vector3(s * 0.21, 1.2, 0), Color("#FFE234"), Vector3.ONE, 0.7)
		k.tube(PackedVector3Array([Vector3(s * 0.11, 0.16, 0), Vector3(s * 0.13, 0.04, 0.0), Vector3(s * 0.14, 0.025, -0.12)]), 0.024, steel)
		k.tube(PackedVector3Array([Vector3(s * 0.25, 0.28, -0.02), Vector3(s * 0.38, 0.32, -0.05), Vector3(s * 0.38, 0.44, -0.1)]), 0.022, steel)
		k.ball(0.055, Vector3(s * 0.38, 0.47, -0.11), p)
	_eyes(k, 0.112, 0.8, -0.23, 0.1)
	_smile(k, Vector3(0, 0.69, -0.285), 0.07, 0.03, 0.025)
	_cheeks(k, 0.19, 0.72, -0.215)


static func _zapper(k: PropKit) -> void:
	var d := Color("#4C2C94")
	var y := Color("#FFDF38")
	var steel := Color("#C5CEDB")
	_legs(k, 0.11, 0.18, 0.045, INK.lightened(0.18), y)
	k.box(Vector3(0.46, 0.62, 0.32), Vector3(0, 0.46, 0), d, 0.05)
	k.box(Vector3(0.475, 0.24, 0.335), Vector3(0, 0.66, 0), y, 0.05)
	k.box(Vector3(0.44, 0.05, 0.3), Vector3(0, 0.795, 0), steel, 0.02)
	k.cyl(0.062, 0.062, 0.09, Vector3(-0.11, 0.855, 0), steel)
	k.torus(0.05, 0.02, Vector3(-0.11, 0.9, 0), steel.darkened(0.15))
	k.cyl(0.092, 0.092, 0.08, Vector3(0.11, 0.85, 0), steel, 0.0, Vector3.ZERO, 0.014, 6)
	k.cyl(0.05, 0.05, 0.02, Vector3(0.11, 0.888, 0), INK)
	k.plate(_bolt(0.38), 0.05, Vector3(0, 0.36, 0.17), y, 0.014, 0.3, Vector3(0, PI, 0))
	for i in 3:
		_eye(k, Vector3((i - 1) * 0.142, 0.675, -0.15), 0.076, Vector2((1 - i) * 0.25, 0))
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.13, 0.028, 0.03), Vector3(s * 0.125, 0.765, -0.185), INK, 0.01, 0.0, Vector3(0, 0, s * 0.3))
	k.tube(PackedVector3Array([Vector3(-0.12, 0.44, -0.168), Vector3(-0.07, 0.49, -0.17), Vector3(-0.02, 0.44, -0.17), Vector3(0.03, 0.49, -0.17), Vector3(0.08, 0.44, -0.17), Vector3(0.12, 0.48, -0.168)]), 0.014, WHITE, 0.1, -1.0, true, 6)
	_arms(k, Vector3(0.22, 0.5, 0), Vector3(0.35, 0.42, -0.04), Vector3(0.33, 0.3, -0.14), 0.034, INK.lightened(0.18), y, 0.062)


# --- Fungi Grove --------------------------------------------------------------------------

static func _puffcap(k: PropKit) -> void:
	var cream := Color("#FFF0E0")
	var pink := Color("#F0528F")
	k.lathe(_p([0, 0.03, 0.2, 0.03, 0.245, 0.1, 0.215, 0.34, 0.18, 0.56, 0, 0.58]), Vector3.ZERO, cream)
	k.lathe(_p([0.1, 0.52, 0.36, 0.515, 0.445, 0.555, 0.44, 0.65, 0.34, 0.83, 0.18, 0.95, 0, 0.99]), Vector3.ZERO, pink)
	k.lathe(_p([0, 0.525, 0.35, 0.51, 0.36, 0.53]), Vector3.ZERO, Color("#FFC2D6"))
	var c := Vector3(0, 0.58, 0)
	var r := Vector3(0.44, 0.4, 0.44)
	_spot(k, c, r, Vector3(0.05, 1, 0.12), 0.105, WHITE)
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		_spot(k, c, r, Vector3(cos(a), 0.62 + 0.1 * (i % 2), sin(a)), 0.074 if i % 2 == 0 else 0.055, WHITE)
	for i in 8:
		var a := TAU * i / 8.0
		_spot(k, c, r, Vector3(cos(a), 0.14, sin(a)), 0.042, WHITE)
	k.torus(0.195, 0.032, Vector3(0, 0.47, 0), WHITE)
	_eyes(k, 0.095, 0.31, -0.205, 0.083)
	_smile(k, Vector3(0, 0.205, -0.24), 0.05)
	_cheeks(k, 0.155, 0.235, -0.195)
	_feet(k, 0.12, -0.08, Vector3(0.09, 0.05, 0.12), pink.darkened(0.12))


static func _mossle(k: PropKit) -> void:
	var g := Color("#4FB57F")
	var light := Color("#A6DE7E")
	var c := Vector3(0, 0.36, 0)
	var r := Vector3(0.35, 0.34, 0.33)
	k.ball(1.0, c, g, r)
	for i in 24:   # soft tufts all over the top and back
		var y := 1.0 - i / 24.0 * 1.25
		var a := i * 2.39996
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		var d := Vector3(cos(a) * q, y, sin(a) * q)
		if d.z < -0.35 and d.y < 0.72:
			continue
		_spot(k, c, r, d, 0.1 + 0.02 * (i % 3), [g, light, Color("#3C9A69"), g.lightened(0.12)][i % 4], 0.72)
	k.ball(1.0, Vector3(0, 0.28, -0.2), Color("#E6F3C2"), Vector3(0.21, 0.15, 0.17))
	for s in [-1.0, 1.0]:
		k.leaf(0.36, 0.24, 0.8, Vector3(s * 0.2, 0.6, 0.02), Vector3(-0.8, s * 1.35, 0), light, Color("#7CC95E"), 0.2)
	k.tube(PackedVector3Array([Vector3(0, 0.68, 0.02), Vector3(0.03, 0.82, 0.02), Vector3(0.01, 0.92, 0.02)]), 0.02, Color("#5E8F3E"))
	for i in 7:
		k.leaf(0.12, 0.085, 0.5, Vector3(0.01, 0.93, 0.02), Vector3(-0.5, TAU * i / 7.0, 0), WHITE, Color("#FFF0F5"))
	k.ball(0.042, Vector3(0.01, 0.95, 0.02), Color("#FFC93C"))
	_eyes(k, 0.12, 0.47, -0.29, 0.09)
	k.ball(1.0, Vector3(0, 0.36, -0.365), Color("#6B4B3A"), Vector3(0.036, 0.026, 0.024))
	_smile(k, Vector3(0, 0.265, -0.365), 0.055)
	_feet(k, 0.15, -0.14, Vector3(0.1, 0.055, 0.13), Color("#7A5744"))


static func _sporeling(k: PropKit) -> void:
	var o := Color("#FF9F57")
	var cream := Color("#FFF1D6")
	var c := Vector3(0, 0.62, 0)
	k.lathe(_p([0.05, 0.36, 0.22, 0.315, 0.27, 0.33, 0.2, 0.43, 0, 0.48]), Vector3.ZERO, cream)
	k.ball(0.27, c, o)
	for i in 22:   # a dandelion clock of spores
		var y := 1.0 - i / 22.0 * 1.12
		var a := i * 2.39996
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		var d := Vector3(cos(a) * q, y, sin(a) * q)
		if d.z < -0.45 and d.y < 0.62:
			continue
		var from := c + d * 0.26
		var tip := c + d * 0.42
		k.tube(PackedVector3Array([from, tip]), 0.01, cream, 0.0, -1.0, true, 5)
		k.ball(0.04, tip, cream if i % 3 else Color("#FFD166"), Vector3.ONE, 0.25)
	_eye(k, Vector3(0, 0.66, -0.19), 0.135, Vector2(0, 0.1), Color(0, 0, 0, 0), Color("#8A4FD0"))
	_smile(k, Vector3(0, 0.485, -0.235), 0.055, 0.025)
	_cheeks(k, 0.165, 0.54, -0.2, Color("#FF6F5C"))
	for s in [-1.0, 0.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.08, 0.35, 0.02), Vector3(s * 0.12 + 0.03, 0.22, 0.03), Vector3(s * 0.1 - 0.03, 0.11, 0.0), Vector3(s * 0.15, 0.01, 0.02)]), 0.034, cream.darkened(0.08), 0.0, 0.012, false, 7)


static func _myco_monarch(k: PropKit) -> void:
	var robe := Color("#B8427A")
	var cream := Color("#FBE6D0")
	var brown := Color("#8A6350")
	k.lathe(_p([0, 0, 0.34, 0, 0.37, 0.07, 0.29, 0.4, 0.23, 0.6, 0, 0.62]), Vector3.ZERO, robe)
	k.torus(0.345, 0.055, Vector3(0, 0.06, 0), WHITE)
	for i in 10:
		var a := TAU * i / 10.0
		k.ball(0.02, Vector3(cos(a) * 0.395, 0.075, sin(a) * 0.395), INK, Vector3(0.8, 1.3, 0.8))
	k.box(Vector3(0.1, 0.42, 0.03), Vector3(0, 0.28, -0.31), WHITE, 0.012, 0.0, Vector3(0.24, 0, 0))
	k.ball(1.0, Vector3(0, 0.62, -0.05), cream, Vector3(0.22, 0.19, 0.2))
	k.push(Vector3(0, 0.05, 0.1), Vector3(0.3, 0, 0))
	k.lathe(_p([0.1, 0.73, 0.42, 0.71, 0.52, 0.755, 0.505, 0.85, 0.36, 0.99, 0, 1.07]), Vector3.ZERO, brown)
	k.lathe(_p([0, 0.735, 0.41, 0.705, 0.43, 0.725]), Vector3.ZERO, Color("#E9C9AE"))
	_crown(k, Vector3(0, 1.03, 0), 0.17, Color("#FF6FAF"))
	var c := Vector3(0, 0.77, 0)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		_spot(k, c, Vector3(0.51, 0.27, 0.51), Vector3(cos(a), 0.5 + 0.35 * (i % 2), sin(a)), 0.075 if i % 2 == 0 else 0.055, Color("#F2D9BF"))
	k.pop()
	for b: Array in [[0.0, 0.5, -0.24, 0.15], [-0.08, 0.41, -0.265, 0.09], [0.08, 0.41, -0.265, 0.09], [0.0, 0.34, -0.29, 0.085], [0.0, 0.25, -0.31, 0.05]]:
		k.ball(b[3], Vector3(b[0], b[1], b[2]), Color("#E3EFCF"), Vector3(1, 1, 0.62))
	_eyes(k, 0.088, 0.655, -0.215, 0.066, cream.darkened(0.1))
	for s in [-1.0, 1.0]:
		k.ball(1.0, Vector3(s * 0.095, 0.715, -0.25), Color("#E3EFCF"), Vector3(0.065, 0.024, 0.03), 0.0, Vector3(0, 0, -s * 0.25))
	k.ball(1.0, Vector3(0, 0.6, -0.255), Color("#E9A58C"), Vector3(0.036, 0.032, 0.036))
	k.tube(PackedVector3Array([Vector3(0.39, 0.0, -0.24), Vector3(0.41, 0.45, -0.27), Vector3(0.43, 0.8, -0.33)]), 0.026, Color("#7A5744"))
	k.ball(0.075, Vector3(0.435, 0.86, -0.34), Color("#8FF0DC"), Vector3.ONE, 0.7)
	k.ball(0.055, Vector3(0.405, 0.46, -0.27), cream)
	k.tube(PackedVector3Array([Vector3(0.22, 0.47, -0.04), Vector3(0.33, 0.42, -0.16), Vector3(0.39, 0.46, -0.25)]), 0.05, robe)


# --- Gearworks ------------------------------------------------------------------------------

static func _bolty(k: PropKit) -> void:
	var steel := Color("#B9C6D2")
	var dark := Color("#76869A")
	var y := Color("#FFB51F")
	k.cyl(0.185, 0.2, 0.46, Vector3(0, 0.34, 0), dark)
	for i in 5:
		k.torus(0.185, 0.036, Vector3(0, 0.15 + i * 0.095, 0), steel, 0.0, Vector3(0.09, 0, 0.05))
	for s in [-1.0, 1.0]:
		k.cyl(0.108, 0.108, 0.1, Vector3(s * 0.13, 0.05, -0.05), y, 0.0, Vector3.ZERO, 0.02, 6)
	k.cyl(0.37, 0.37, 0.28, Vector3(0, 0.75, 0), steel, 0.0, Vector3.ZERO, 0.055, 6)
	k.cyl(0.25, 0.22, 0.05, Vector3(0, 0.905, 0), steel.lightened(0.25), 0.0, Vector3.ZERO, 0.02)
	k.box(Vector3(0.34, 0.03, 0.075), Vector3(0, 0.922, 0), dark.darkened(0.25), 0.01, 0.0, Vector3(0, 0.5, 0))
	k.box(Vector3(0.34, 0.03, 0.075), Vector3(0, 0.922, 0), dark.darkened(0.25), 0.01, 0.0, Vector3(0, 0.5 + PI * 0.5, 0))
	var pts := PackedVector3Array()
	for i in 15:
		pts.append(Vector3(cos(i * 1.25) * 0.04 + 0.17, 0.9 + i * 0.013, sin(i * 1.25) * 0.04 + 0.13))
	k.tube(pts, 0.013, INK.lightened(0.2), 0.0, -1.0, false, 5)
	k.ball(0.062, Vector3(0.17, 1.12, 0.13), Color("#FF5A4A"), Vector3.ONE, 0.5)
	_eyes(k, 0.125, 0.785, -0.295, 0.1)
	_mouth(k, Vector3(0, 0.668, -0.325), 0.075, 0.034)
	_arms(k, Vector3(0.19, 0.42, 0), Vector3(0.33, 0.42, -0.04), Vector3(0.36, 0.54, -0.1), 0.032, dark, y, 0.065)


static func _sprocket(k: PropKit) -> void:
	var y := Color("#FFB51F")
	var dark := Color("#4E5B73")
	_legs(k, 0.12, 0.2, 0.038, dark, dark.darkened(0.2))
	k.plate(PropKit.gear(11, 0.42, 0.33), 0.2, Vector3(0, 0.54, 0), y, 0.035)
	k.cyl(0.275, 0.275, 0.24, Vector3(0, 0.54, 0), Color("#FFD35C"), 0.0, Vector3(PI * 0.5, 0, 0), 0.02)
	for i in 5:
		var a := TAU * i / 5.0
		k.cyl(0.05, 0.05, 0.02, Vector3(cos(a) * 0.185, 0.54 + sin(a) * 0.185, 0.118), dark, 0.0, Vector3(PI * 0.5, 0, 0), 0.005)
	k.cyl(0.095, 0.095, 0.08, Vector3(0, 0.54, 0.13), dark, 0.0, Vector3(PI * 0.5, 0, 0), 0.02, 6)
	_eye(k, Vector3(0, 0.6, -0.08), 0.15, Vector2.ZERO, Color(0, 0, 0, 0), Color("#3E7CC2"))
	_smile(k, Vector3(0, 0.375, -0.128), 0.09, 0.04, 0.0)
	_cheeks(k, 0.185, 0.45, -0.12, Color("#FF8A4A"))
	_arms(k, Vector3(0.33, 0.48, 0), Vector3(0.46, 0.42, -0.03), Vector3(0.47, 0.56, -0.08), 0.03, dark, WHITE, 0.062)
	k.push(Vector3(0.12, 0.98, 0.0), Vector3(PI * 0.5 - 0.1, 0.0, 0.25))
	k.plate(PropKit.gear(8, 0.15, 0.11), 0.075, Vector3.ZERO, Color("#E8602C"), 0.018)
	k.pop()
	k.cyl(0.05, 0.05, 0.05, Vector3(0.115, 1.03, 0.0), dark)


static func _piston_pete(k: PropKit) -> void:
	var blue := Color("#4F86C6")
	var skin := Color("#A9B8C8")
	var y := Color("#FFC233")
	_legs(k, 0.11, 0.14, 0.06, blue.darkened(0.2), INK.lightened(0.12))
	k.cyl(0.235, 0.225, 0.4, Vector3(0, 0.32, 0), blue, 0.0, Vector3.ZERO, 0.04)
	k.torus(0.232, 0.022, Vector3(0, 0.2, 0), y)
	k.cyl(0.12, 0.12, 0.2, Vector3(0, 0.58, 0), Color("#E4EAF1"))
	k.torus(0.12, 0.022, Vector3(0, 0.55, 0), INK.lightened(0.25))
	k.cyl(0.225, 0.235, 0.28, Vector3(0, 0.79, 0), skin, 0.0, Vector3.ZERO, 0.055)
	k.lathe(_p([0.2, 0.0, 0.31, -0.005, 0.32, 0.025, 0.25, 0.045, 0.24, 0.12, 0.165, 0.21, 0, 0.245]), Vector3(0, 0.9, 0), y)
	k.tube(PackedVector3Array([Vector3(0, 1.0, -0.23), Vector3(0, 1.14, -0.1), Vector3(0, 1.16, 0.06), Vector3(0, 1.0, 0.235)]), 0.032, y.lightened(0.25))
	k.cyl(0.055, 0.055, 0.05, Vector3(0, 1.0, -0.245), Color("#FFFBE0"), 0.6, Vector3(PI * 0.5, 0, 0), 0.012)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.1, 0.24, 0.2), Vector3(s * 0.11, 0.42, 0.28), Vector3(s * 0.11, 0.72, 0.29)]), 0.045, INK.lightened(0.3))
		k.torus(0.043, 0.016, Vector3(s * 0.11, 0.73, 0.29), Color("#E4EAF1"))
		k.ball(1.0, Vector3(s * 0.062, 0.712, -0.245), Color("#6B4B3A"), Vector3(0.075, 0.033, 0.032), 0.0, Vector3(0, 0, -s * 0.3))
	_eyes(k, 0.092, 0.82, -0.2, 0.077)
	_arms(k, Vector3(0.22, 0.44, 0), Vector3(0.35, 0.38, -0.02), Vector3(0.35, 0.24, -0.07), 0.045, blue, Color("#FFF4E0"), 0.06)
	k.box(Vector3(0.11, 0.14, 0.2), Vector3(0.36, 0.11, -0.07), Color("#E63946"), 0.03)
	k.box(Vector3(0.115, 0.02, 0.205), Vector3(0.36, 0.13, -0.07), WHITE, 0.006)
	k.torus(0.05, 0.012, Vector3(0.36, 0.19, -0.07), Color("#E4EAF1"), 0.0, Vector3(0, 0, PI * 0.5))


static func _overseer(k: PropKit) -> void:
	var robe := Color("#3A3F63")
	k.lathe(_p([0, 0, 0.36, 0, 0.39, 0.05, 0.3, 0.42, 0.2, 0.72, 0, 0.73]), Vector3.ZERO, robe)
	k.torus(0.365, 0.04, Vector3(0, 0.05, 0), GOLD, 0.08)
	for i in 6:
		var a := TAU * (i + 0.5) / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([out * 0.385 + Vector3(0, 0.08, 0), out * 0.305 + Vector3(0, 0.42, 0), out * 0.215 + Vector3(0, 0.7, 0)]), 0.016, GOLD, 0.08, -1.0, false, 6)
	k.push(Vector3(0, 0.7, 0), Vector3(PI * 0.5, 0, 0))
	k.plate(PropKit.gear(12, 0.37, 0.29), 0.075, Vector3.ZERO, GOLD, 0.022, 0.05)
	k.pop()
	k.cyl(0.25, 0.23, 0.05, Vector3(0, 0.755, 0), robe.darkened(0.25))
	k.cyl(0.215, 0.215, 0.27, Vector3(0, 0.92, 0), Color("#6E7694"), 0.0, Vector3.ZERO, 0.06)
	k.cyl(0.228, 0.228, 0.14, Vector3(0, 0.925, 0), INK, 0.0, Vector3.ZERO, 0.02)
	for i in 3:
		_eye(k, Vector3((i - 1) * 0.128, 0.925, -0.19 + absf(i - 1.0) * 0.03), 0.069, Vector2((1 - i) * 0.2, 0), Color(0, 0, 0, 0), Color("#F2542D"))
	k.box(Vector3(0.13, 0.02, 0.02), Vector3(0, 0.825, -0.212), INK, 0.006)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.24, 0.6, 0), Vector3(s * 0.38, 0.46, -0.06), Vector3(s * 0.33, 0.36, -0.2)]), 0.055, robe, 0.0, 0.07)
		k.ball(0.058, Vector3(s * 0.33, 0.35, -0.23), WHITE)
	k.box(Vector3(0.22, 0.28, 0.025), Vector3(-0.3, 0.42, -0.29), Color("#8A5A3B"), 0.01, 0.0, Vector3(-0.35, 0.25, 0))
	k.box(Vector3(0.18, 0.22, 0.012), Vector3(-0.305, 0.418, -0.307), Color("#FFF9EC"), 0.004, 0.0, Vector3(-0.35, 0.25, 0))
	_crown(k, Vector3(0, 1.04, 0), 0.17, Color("#F2542D"), 6)


# --- Sugar Moon -----------------------------------------------------------------------------

static func _gumdrop(k: PropKit) -> void:
	var pink := Color("#FF7BA5")
	k.lathe(_p([0, 0.03, 0.31, 0.03, 0.365, 0.08, 0.36, 0.22, 0.3, 0.48, 0.21, 0.68, 0.11, 0.78, 0, 0.8]), Vector3.ZERO, pink)
	k.rough = 0.4
	for i in 46:   # sugar crystals
		var f := (i + 0.5) / 46.0
		var y := lerpf(0.1, 0.76, f)
		var a := i * 2.39996
		var r := lerpf(0.368, 0.14, pow(f, 1.6))
		if sin(a) < -0.55 and y < 0.62:
			continue
		k.box(Vector3.ONE * 0.034, Vector3(cos(a) * r, y, sin(a) * r), Color("#FFE4EE"), 0.009, 0.12, Vector3(i, i * 0.7, i * 1.3))
	for s in [-1.0, 1.0]:
		k.leaf(0.2, 0.13, 0.7, Vector3(0, 0.79, 0), Vector3(-0.5, s * 1.4, 0), Color("#5FC46B"), Color("#A5E39A"))
	k.ball(0.055, Vector3(0, 0.815, 0), Color("#E63950"))
	_eyes(k, 0.12, 0.46, -0.27, 0.097)
	_mouth(k, Vector3(0, 0.305, -0.34), 0.062, 0.048)
	_cheeks(k, 0.215, 0.35, -0.275, Color("#FF4F80"))
	_feet(k, 0.15, -0.14, Vector3(0.1, 0.055, 0.13), Color("#E8588A"))


static func _swirl(k: PropKit, z: float, r: float, color: Color, y: float, x: float = 0.0, turns: float = 2.4) -> void:
	var pts := PackedVector3Array()
	var n := int(turns * 11)
	for i in n + 1:
		var f := float(i) / n
		var a := f * turns * TAU
		pts.append(Vector3(x + cos(a) * r * f, y + sin(a) * r * f, z))
	k.tube(pts, r * 0.085, color, 0.05, -1.0, false, 6)


static func _lollo(k: PropKit) -> void:
	var aqua := Color("#5FD6DB")
	k.cyl(0.045, 0.045, 0.36, Vector3(0, 0.22, 0), WHITE)
	_feet(k, 0.08, -0.03, Vector3(0.075, 0.05, 0.11), Color("#FF6FA3"))
	k.cyl(0.355, 0.355, 0.19, Vector3(0, 0.72, 0), aqua, 0.0, Vector3(PI * 0.5, 0, 0), 0.075, 28)
	_swirl(k, 0.092, 0.3, WHITE, 0.72)
	k.torus(0.285, 0.026, Vector3(0, 0.72, -0.092), WHITE, 0.05, Vector3(PI * 0.5, 0, 0))
	_eyes(k, 0.118, 0.8, -0.075, 0.1)
	_mouth(k, Vector3(0, 0.645, -0.095), 0.085, 0.055)
	k.ball(1.0, Vector3(0.015, 0.575, -0.12), TONGUE, Vector3(0.05, 0.085, 0.026))
	_cheeks(k, 0.205, 0.685, -0.095)
	_bow(k, Vector3(0, 0.33, -0.05), 0.15, Color("#FF6FA3"))
	_bow(k, Vector3(0, 0.33, 0.05), 0.15, Color("#FF6FA3"), PI)
	_arms(k, Vector3(0.03, 0.24, 0), Vector3(0.17, 0.2, -0.02), Vector3(0.24, 0.29, -0.06), 0.022, WHITE, aqua, 0.05)


static func _marshmallow(k: PropKit) -> void:
	var white := Color("#FFFAF5")
	var pink := Color("#FFB9D3")
	k.lathe(_p([0, 0.05, 0.2, 0.05, 0.285, 0.1, 0.325, 0.24, 0.325, 0.4, 0.285, 0.55, 0.19, 0.62, 0, 0.64]), Vector3.ZERO, white)
	# Toasted on top, with caramel running down the sides.
	k.lathe(_p([0.31, 0.475, 0.293, 0.555, 0.195, 0.632, 0, 0.655]), Vector3.ZERO, Color("#EDB878"))
	for i in 9:
		var a := TAU * (i + 0.5) / 9.0
		k.ball(1.0, Vector3(cos(a) * 0.296, 0.475, sin(a) * 0.296), Color("#EDB878"), Vector3(0.075, 0.05 + 0.025 * (i % 3), 0.075) * Vector3(1, 1, 1))
	for d: Vector3 in [Vector3(0.1, 1, 0.35), Vector3(-0.45, 0.8, 0.4), Vector3(0.5, 0.7, 0.35)]:
		_spot(k, Vector3(0, 0.3, 0), Vector3(0.31, 0.35, 0.31), d, 0.06, Color("#CF8D4B"), 0.15)
	for s in [-1.0, 1.0]:
		_ear(k, Vector3(s * 0.12, 0.6, 0.02), s * 0.18, 0.42, 0.17, white, pink, 0.55)
	k.ball(0.105, Vector3(0, 0.2, 0.33), white)
	_eyes(k, 0.115, 0.375, -0.275, 0.085)
	k.ball(1.0, Vector3(0, 0.31, -0.33), Color("#FF7FA8"), Vector3(0.028, 0.02, 0.02))
	_smile(k, Vector3(0, 0.262, -0.325), 0.036, 0.018, 0.004)
	_cheeks(k, 0.21, 0.3, -0.255, Color("#FF9DBB"))
	_bow(k, Vector3(0, 0.17, -0.31), 0.1, Color("#FF6FA3"))
	_feet(k, 0.14, -0.15, Vector3(0.1, 0.055, 0.13), pink)
	_arms(k, Vector3(0.3, 0.3, -0.03), Vector3(0.39, 0.26, -0.08), Vector3(0.35, 0.22, -0.18), 0.04, white, white, 0.055)


static func _candy_queen(k: PropKit) -> void:
	var pink := Color("#FF8FBE")
	var cream := Color("#FFF2DF")
	var skin := Color("#FFE0CC")
	k.lathe(_p([0, 0, 0.27, 0, 0.36, 0.29, 0, 0.3]), Vector3.ZERO, pink)
	for i in 16:
		var a := TAU * i / 16.0
		var out := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([out * 0.275 + Vector3(0, 0.012, 0), out * 0.362 + Vector3(0, 0.29, 0)]), 0.036, WHITE if i % 2 == 0 else pink.darkened(0.08), 0.0, 0.046, true, 7)
	k.torus(0.27, 0.095, Vector3(0, 0.33, 0), cream)
	k.torus(0.19, 0.085, Vector3(0, 0.43, 0), cream)
	k.lathe(_p([0, 0.42, 0.15, 0.44, 0.13, 0.56, 0.1, 0.64, 0, 0.65]), Vector3.ZERO, pink)
	for i in 14:
		var a := i * 2.4
		k.tube(PackedVector3Array([Vector3(cos(a) * 0.34, 0.375 + 0.02 * (i % 2), sin(a) * 0.34), Vector3(cos(a + 0.12) * 0.34, 0.385, sin(a + 0.12) * 0.34)]), 0.012, [Color("#4CC9F0"), Color("#FFD23F"), Color("#E63950"), Color("#7ED37B")][i % 4], 0.1, -1.0, true, 5)
	k.ball(1.0, Vector3(0, 0.8, -0.02), skin, Vector3(0.19, 0.185, 0.18))
	_curls(k, [[-0.19, 0.84, 0.04, 0.115], [0.19, 0.84, 0.04, 0.115], [0, 0.93, 0.07, 0.17], [-0.12, 0.94, -0.03, 0.1], [0.12, 0.94, -0.03, 0.1], [-0.15, 0.71, 0.1, 0.12], [0.15, 0.71, 0.1, 0.12], [0, 0.78, 0.16, 0.16], [-0.08, 0.6, 0.15, 0.1], [0.09, 0.58, 0.15, 0.1], [0.0, 0.5, 0.18, 0.075]],
		Color("#F9A6DC"), Color("#D7B0FF"))
	k.torus(0.13, 0.026, Vector3(0, 1.045, 0.03), GOLD, 0.1)
	for i in 7:
		var a := TAU * i / 7.0 - PI * 0.5
		k.crystal(0.036, 0.2 if i % 2 == 0 else 0.14, Vector3(cos(a) * 0.125, 1.04, 0.03 + sin(a) * 0.125), [Color("#7FE3F2"), Color("#FF7FB5"), Color("#FFE27A")][i % 3], 0.3, Vector3(sin(a) * 0.25, 0, -cos(a) * 0.25))
	_eyes(k, 0.078, 0.81, -0.165, 0.062, Color("#FFB9D9"), Color("#B0408F"))
	k.ball(1.0, Vector3(0, 0.72, -0.19), Color("#E63950"), Vector3(0.034, 0.02, 0.016))
	_cheeks(k, 0.125, 0.75, -0.155)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.12, 0.58, 0), Vector3(s * 0.24, 0.54, -0.05), Vector3(s * 0.31, 0.62, -0.12)]), 0.034, skin)
		k.ball(0.07, Vector3(s * 0.135, 0.6, 0), WHITE)
	k.cyl(0.018, 0.018, 0.52, Vector3(0.32, 0.62, -0.13), WHITE)
	k.cyl(0.115, 0.115, 0.055, Vector3(0.32, 0.95, -0.13), Color("#E63950"), 0.0, Vector3(PI * 0.5, 0, 0), 0.02)
	_swirl(k, -0.13 - 0.03, 0.1, WHITE, 0.95, 0.32, 1.6)
	_swirl(k, -0.13 + 0.03, 0.1, WHITE, 0.95, 0.32, 1.6)


# --- Gloop Bayou ----------------------------------------------------------------------------

static func _croakle(k: PropKit) -> void:
	var g := Color("#74B24C")
	var pale := Color("#EFF3C6")
	var c := Vector3(0, 0.33, 0.03)
	var r := Vector3(0.35, 0.29, 0.33)
	k.ball(1.0, c, g, r)
	k.ball(1.0, Vector3(0, 0.5, -0.05), g, Vector3(0.34, 0.21, 0.28))
	k.ball(1.0, Vector3(0, 0.27, -0.14), pale, Vector3(0.25, 0.21, 0.21))
	k.ball(1.0, Vector3(0, 0.4, -0.18), pale, Vector3(0.24, 0.1, 0.165))
	for s in [-1.0, 1.0]:   # two pale stripes down the back, dark flecks between
		k.tube(PackedVector3Array([Vector3(s * 0.17, 0.7, 0.09), Vector3(s * 0.2, 0.585, 0.21), Vector3(s * 0.19, 0.4, 0.315), Vector3(s * 0.12, 0.2, 0.33)]), 0.03, Color("#B7DB72"), 0.0, 0.012, false, 7)
	for d: Array in [[Vector3(0.12, 0.75, 0.7), 0.05], [Vector3(-0.15, 0.4, 0.9), 0.062], [Vector3(0.18, 0.05, 1), 0.045], [Vector3(-0.85, 0.35, 0.45), 0.055], [Vector3(0.9, 0.3, 0.35), 0.05]]:
		_spot(k, c, r, d[0], d[1], Color("#5B9A3C"), 0.14)
	for s in [-1.0, 1.0]:
		k.ball(0.135, Vector3(s * 0.18, 0.69, -0.05), g)
		_eye(k, Vector3(s * 0.18, 0.715, -0.105), 0.115, Vector2(-s * 0.15, 0))
		k.ball(1.0, Vector3(s * 0.33, 0.18, 0.1), g.darkened(0.05), Vector3(0.13, 0.17, 0.2))
		for i in 3:
			k.ball(1.0, Vector3(s * (0.36 + (i - 1) * 0.075), 0.025, -0.13), Color("#5C9A3E"), Vector3(0.036, 0.024, 0.1), 0.0, Vector3(0, -s * (i - 1) * 0.35, 0))
		k.tube(PackedVector3Array([Vector3(s * 0.22, 0.32, -0.18), Vector3(s * 0.25, 0.2, -0.27), Vector3(s * 0.2, 0.1, -0.28)]), 0.04, g)
		k.ball(1.0, Vector3(s * 0.2, 0.06, -0.3), Color("#5C9A3E"), Vector3(0.055, 0.03, 0.07))
	_smile(k, Vector3(0, 0.455, -0.335), 0.2, 0.065, 0.11)
	_bow(k, Vector3(0, 0.345, -0.345), 0.11, Color("#E63946"))


static func _gloopy(k: PropKit) -> void:
	var l := Color("#A9DB3F")
	var light := Color("#DDF58A")
	k.lathe(_p([0, 0, 0.42, 0, 0.455, 0.028, 0.385, 0.07, 0.335, 0.14, 0.345, 0.34, 0.29, 0.54, 0.17, 0.68, 0, 0.72]), Vector3.ZERO, l, 0.06)
	for b: Array in [[0.4, 0.16, 0.12], [-0.42, 0.1, 0.1], [0.2, 0.42, 0.13], [-0.18, 0.44, 0.11], [0.46, -0.12, 0.07], [-0.5, -0.1, 0.06]]:
		k.ball(1.0, Vector3(b[0], 0.012, b[1]), l, Vector3(b[2], 0.04, b[2]), 0.06)
	for d: Array in [[0.31, 0.42, 0.13], [-0.33, 0.36, 0.05], [0.1, 0.45, 0.31], [-0.17, 0.35, 0.3]]:
		k.tube(PackedVector3Array([Vector3(d[0] * 0.92, d[1] + 0.08, d[2] * 0.92), Vector3(d[0] * 1.05, d[1] - 0.05, d[2] * 1.05), Vector3(d[0] * 1.08, d[1] - 0.16, d[2] * 1.08)]), 0.035, light, 0.08, 0.05, false, 8)
		k.ball(0.052, Vector3(d[0] * 1.08, d[1] - 0.17, d[2] * 1.08), light, Vector3.ONE, 0.08)
	k.tube(PackedVector3Array([Vector3(0, 0.66, 0), Vector3(0.01, 0.8, 0.02), Vector3(0.09, 0.9, 0.02), Vector3(0.17, 0.86, 0.02)]), 0.1, l, 0.06, 0.04)
	k.ball(0.055, Vector3(0.18, 0.85, 0.02), light, Vector3.ONE, 0.08)
	for d: Vector3 in [Vector3(0.6, 0.5, 0.6), Vector3(-0.4, 0.75, 0.6), Vector3(0.1, 0.4, 1), Vector3(-0.8, 0.3, 0.35)]:
		_spot(k, Vector3(0, 0.34, 0), Vector3(0.345, 0.37, 0.345), d, 0.045, light, 0.5, 0.25)
	_eye(k, Vector3(0, 0.47, -0.235), 0.155, Vector2(0, 0.05), Color(0, 0, 0, 0), Color("#4E8A33"))
	_mouth(k, Vector3(0, 0.245, -0.332), 0.1, 0.055)
	k.box(Vector3(0.036, 0.03, 0.02), Vector3(-0.03, 0.285, -0.355), WHITE, 0.008)


static func _mudskip(k: PropKit) -> void:
	var b := Color("#C4742F")
	var pale := Color("#FBE8C8")
	var blue := Color("#39B7E8")
	k.ball(1.0, Vector3(0, 0.34, 0.08), b, Vector3(0.24, 0.24, 0.36))
	k.ball(1.0, Vector3(0, 0.45, -0.14), b, Vector3(0.28, 0.23, 0.24))
	k.ball(1.0, Vector3(0, 0.29, -0.07), pale, Vector3(0.2, 0.19, 0.27))
	k.ball(1.0, Vector3(0, 0.37, -0.25), pale, Vector3(0.21, 0.11, 0.13))
	for s in [-1.0, 1.0]:
		k.ball(0.12, Vector3(s * 0.135, 0.63, -0.14), b)
		_eye(k, Vector3(s * 0.135, 0.665, -0.185), 0.105, Vector2(-s * 0.15, 0))
		k.leaf(0.36, 0.26, 0.7, Vector3(s * 0.22, 0.3, -0.05), Vector3(0.45, s * 1.35, 0), b.darkened(0.1), blue)
		k.leaf(0.36, 0.25, 0.3, Vector3(0, 0.36, 0.38), Vector3(-0.75, s * 0.5, 0), b.darkened(0.1), blue)
	# A tall sail down the back, spotted blue.
	for i in 5:
		var f := i / 4.0
		k.push(Vector3(0, 0.55 - f * 0.03, 0.0 + f * 0.3), Vector3(-0.15 + f * 0.75, 0, 0))
		k.plate(_p([-0.055, 0, -0.045, 0.24 - f * 0.05, 0, 0.36 - f * 0.1, 0.045, 0.24 - f * 0.05, 0.055, 0]), 0.045, Vector3.ZERO, blue if i % 2 == 0 else Color("#FF9A3D"), 0.016, 0.0, Vector3(0, PI * 0.5, 0))
		k.pop()
	for d: Array in [[0.2, 0.42, 0.12], [-0.21, 0.4, 0.05], [0.17, 0.4, 0.28], [-0.17, 0.42, 0.26]]:
		k.ball(0.036, Vector3(d[0], d[1], d[2]), blue, Vector3.ONE, 0.15)
	_smile(k, Vector3(0, 0.4, -0.375), 0.13, 0.045, 0.05)
	_feet(k, 0.13, -0.1, Vector3(0.09, 0.045, 0.14), b.darkened(0.15))


static func _bog_boss(k: PropKit) -> void:
	var g := Color("#458A56")
	var lime := Color("#D3EE74")
	k.lathe(_p([0, 0, 0.38, 0, 0.42, 0.09, 0.4, 0.34, 0.31, 0.58, 0.24, 0.72, 0.1, 0.82, 0, 0.83]), Vector3.ZERO, g)
	k.ball(1.0, Vector3(0, 0.31, -0.19), lime, Vector3(0.29, 0.27, 0.25))
	for i in 4:   # ridges down the back
		var f := i / 3.0
		k.push(Vector3(0, 0.74 - f * 0.5, 0.2 + sin(f * 2.0) * 0.2), Vector3(0.5 + f * 0.7, 0, 0))
		k.cyl(0.085 + 0.02 * sin(f * PI), 0.008, 0.2, Vector3(0, 0.06, 0), lime.darkened(0.12))
		k.pop()
	k.tube(PackedVector3Array([Vector3(0, 0.12, 0.34), Vector3(0.14, 0.08, 0.52), Vector3(0.34, 0.07, 0.56), Vector3(0.48, 0.13, 0.5)]), 0.12, g, 0.0, 0.03)
	k.ball(1.0, Vector3(0, 0.56, -0.27), g.lightened(0.08), Vector3(0.21, 0.105, 0.18))
	for s in [-1.0, 1.0]:
		k.ball(0.024, Vector3(s * 0.065, 0.635, -0.39), INK)
		k.cyl(0.03, 0.004, 0.085, Vector3(s * 0.11, 0.56, -0.41), WHITE, 0.0, Vector3.ZERO, 0.004, 7)
		k.tube(PackedVector3Array([Vector3(s * 0.36, 0.44, -0.06), Vector3(s * 0.46, 0.32, -0.14), Vector3(s * 0.36, 0.27, -0.29)]), 0.062, g)
		k.ball(0.072, Vector3(s * 0.35, 0.27, -0.31), g)
	_smile(k, Vector3(0, 0.505, -0.44), 0.15, 0.035, 0.09)
	for i in 3:
		_eye(k, Vector3((i - 1) * 0.155, 0.745 + (0.055 if i == 1 else 0.0), -0.17), 0.082, Vector2((1 - i) * 0.2, 0), g.lightened(0.14), Color("#E89B1C"))
	k.tube(PackedVector3Array([Vector3(-0.24, 0.42, -0.3), Vector3(-0.1, 0.34, -0.42), Vector3(0.1, 0.34, -0.42), Vector3(0.24, 0.42, -0.3)]), 0.018, GOLD, 0.1)
	k.cyl(0.055, 0.055, 0.02, Vector3(0, 0.3, -0.445), GOLD, 0.15, Vector3(PI * 0.5, 0, 0), 0.006)
	_crown(k, Vector3(0, 0.865, 0.0), 0.17, Color("#7BE05A"), 5, Vector3(0.05, 0, -0.1))


# --- Prism Peak -------------------------------------------------------------------------------

static func _shardling(k: PropKit) -> void:
	var b := Color("#86C5FF")
	var pale := Color("#D8EEFF")
	k.crystal(0.3, 1.0, Vector3(0, 0.03, 0), b, 0.06)
	for c: Array in [[0.24, 0.06, 0.06, 0.13, 0.52, 0.0, -0.42], [-0.24, 0.06, 0.06, 0.13, 0.46, 0.0, 0.46], [0.0, 0.08, 0.2, 0.15, 0.62, 0.4, 0.0],
			[0.15, 0.06, 0.19, 0.1, 0.4, 0.5, -0.35], [-0.16, 0.06, 0.18, 0.1, 0.44, 0.45, 0.35]]:
		k.crystal(c[3], c[4], Vector3(c[0], c[1], c[2]), [pale, Color("#B79CFF"), Color("#7FE8E0")][int(absf(c[4]) * 50.0) % 3], 0.1, Vector3(c[5], 0, c[6]))
	_eyes(k, 0.112, 0.52, -0.245, 0.092)
	_smile(k, Vector3(0, 0.375, -0.282), 0.06, 0.03, 0.01)
	_cheeks(k, 0.185, 0.42, -0.245)
	_feet(k, 0.13, -0.1, Vector3(0.095, 0.06, 0.13), Color("#5FA3E8"))


static func _glimmer(k: PropKit) -> void:
	var pink := Color("#FF9CCB")
	_legs(k, 0.09, 0.2, 0.034, Color("#E46FAB"), Color("#E46FAB"))
	k.push(Vector3(0, 0.62, 0), Vector3(PI, 0, 0))
	k.crystal(0.4, 0.5, Vector3(0, -0.02, 0), pink, 0.08, Vector3.ZERO, 8)
	k.pop()
	k.cyl(0.4, 0.27, 0.17, Vector3(0, 0.69, 0), Color("#FFC4E1"), 0.1, Vector3.ZERO, 0.014, 8)
	k.cyl(0.25, 0.25, 0.02, Vector3(0, 0.78, 0), Color("#FFE6F2"), 0.2, Vector3.ZERO, 0.004, 8)
	_eye(k, Vector3(0, 0.56, -0.325), 0.145, Vector2.ZERO, Color(0, 0, 0, 0), Color("#C2408F"))
	_smile(k, Vector3(0, 0.365, -0.35), 0.055, 0.028, 0.01)
	_cheeks(k, 0.2, 0.455, -0.335, Color("#FF5D9A"))
	_arms(k, Vector3(0.24, 0.42, 0), Vector3(0.38, 0.4, -0.04), Vector3(0.42, 0.52, -0.08), 0.026, Color("#E46FAB"), Color("#E46FAB"), 0.05)
	for s: Array in [[-0.3, 0.98, 0.02, 0.11], [0.32, 0.92, 0.1, 0.085], [0.05, 1.03, 0.14, 0.07], [0.42, 0.72, 0.16, 0.06], [-0.43, 0.74, 0.12, 0.07]]:
		k.plate(PropKit.star(4, s[3], s[3] * 0.32), 0.03, Vector3(s[0], s[1], s[2]), Color("#FFF6C9"), 0.008, 0.7, Vector3(-0.3, 0, 0))


static func _quartzo(k: PropKit) -> void:
	var stone := Color("#A794C6")
	var lilac := Color("#E3CCFF")
	k.rock(0.37, Vector3(0, 0.33, 0.02), stone, Vector3(1, 0.86, 0.9), 0)
	k.rock(0.26, Vector3(0, 0.69, -0.04), stone.lightened(0.14), Vector3(1.12, 0.82, 1), 1)
	for s in [-1.0, 1.0]:
		k.rock(0.15, Vector3(s * 0.41, 0.42, -0.02), stone.lightened(0.08), Vector3(1, 1.05, 1), 2)
		k.rock(0.13, Vector3(s * 0.45, 0.2, -0.1), stone, Vector3(1, 1, 1.1), 3)
		k.rock(0.15, Vector3(s * 0.17, 0.08, -0.06), stone.darkened(0.12), Vector3(1, 0.65, 1.25), 4)
		k.crystal(0.075, 0.32, Vector3(s * 0.17, 0.8, 0.0), lilac, 0.18, Vector3(0, 0, -s * 0.5))
	for c: Array in [[0.0, 0.5, 0.26, 0.1, 0.42, 0.7, 0.0], [0.17, 0.46, 0.22, 0.08, 0.32, 0.65, -0.4], [-0.17, 0.44, 0.24, 0.085, 0.34, 0.7, 0.4], [0.06, 0.28, 0.31, 0.07, 0.26, 1.0, -0.1], [-0.42, 0.5, 0.0, 0.06, 0.2, 0.0, 0.4], [0.42, 0.5, 0.0, 0.06, 0.22, 0.0, -0.4]]:
		k.crystal(c[3], c[4], Vector3(c[0], c[1], c[2]), lilac if c[4] > 0.3 else Color("#FF9CD6"), 0.18, Vector3(c[5], 0, c[6]))
	_eyes(k, 0.11, 0.71, -0.245, 0.078, stone.lightened(0.2), Color("#6B4AB0"))
	k.box(Vector3(0.13, 0.024, 0.03), Vector3(0, 0.585, -0.27), INK, 0.008)
	for d: Array in [[0.12, 0.34, -0.31], [-0.14, 0.26, -0.29]]:
		k.crystal(0.04, 0.11, Vector3(d[0], d[1], d[2]), Color("#FF9CD6"), 0.2, Vector3(-1.2, 0, 0))


static func _prism_empress(k: PropKit) -> void:
	var gown := Color("#B9DCFF")
	var skin := Color("#F6ECFF")
	var bow7: Array[Color] = [Color("#FF5D73"), Color("#FF9F43"), Color("#FFE156"), Color("#6EDB7B"), Color("#4CC9F0"), Color("#5B7CFA"), Color("#B66DFF")]
	k.lathe(_p([0, 0, 0.31, 0, 0.34, 0.04, 0.19, 0.46, 0.13, 0.6, 0.1, 0.65, 0, 0.66]), Vector3.ZERO, gown, 0.05, Vector3.ZERO, 14)
	for i in 14:   # a rainbow hem, one crystal per colour, twice round
		var a := TAU * (i + 0.5) / 14.0
		k.crystal(0.066, 0.3, Vector3(cos(a) * 0.32, 0.0, sin(a) * 0.32), bow7[i % 7], 0.15, Vector3(-sin(a) * 0.42, 0, cos(a) * 0.42))
	k.lathe(_p([0.1, 0.44, 0.33, 0.14, 0.35, 0.155, 0.27, 0.34, 0.12, 0.5]), Vector3(0, 0.12, 0.03), Color("#FFC4E1"), 0.03, Vector3(0.1, 0, 0), 14)
	k.ball(1.0, Vector3(0, 0.8, -0.02), skin, Vector3(0.185, 0.185, 0.175))
	k.ball(1.0, Vector3(0, 0.84, 0.06), Color("#C9B8FF"), Vector3(0.21, 0.19, 0.18))
	for i in 5:
		k.ball(0.14 - i * 0.02, Vector3(sin(i * 1.2) * 0.02, 0.74 - i * 0.11, 0.19 + i * 0.022), Color("#C9B8FF") if i % 2 == 0 else Color("#E4DAFF"))
	for i in 7:   # the tiara: seven rays
		var a := PI * (0.12 + 0.76 * i / 6.0)
		k.crystal(0.042, 0.25 if i == 3 else 0.19, Vector3(cos(a) * 0.17, 0.91 + sin(a) * 0.06, 0.03), bow7[i], 0.3, Vector3(0, 0, a - PI * 0.5))
	k.torus(0.18, 0.02, Vector3(0, 0.915, 0.01), GOLD, 0.12, Vector3(0.1, 0, 0))
	_eyes(k, 0.076, 0.8, -0.16, 0.062, Color("#D9C8FF"), Color("#5B7CFA"))
	_smile(k, Vector3(0, 0.705, -0.185), 0.036, 0.018)
	_cheeks(k, 0.125, 0.745, -0.15)
	_arms(k, Vector3(0.12, 0.6, 0), Vector3(0.24, 0.5, -0.04), Vector3(0.2, 0.42, -0.17), 0.034, skin, skin, 0.045)


# --- Nebula Night -------------------------------------------------------------------------------

static func _twinkle(k: PropKit) -> void:
	var y := Color("#FFD633")
	k.push(Vector3(0, 0.55, 0))
	k.plate(PackedVector2Array(_soft_star(0.45, 0.27)), 0.28, Vector3.ZERO, y, 0.1, 0.14)
	k.pop()
	for s in [-1.0, 1.0]:
		k.ball(1.0, Vector3(s * 0.25, 0.14, -0.03), Color("#5B7CFA"), Vector3(0.085, 0.07, 0.12))
	# A nightcap: they're only babies.
	k.push(Vector3(0, 0.88, 0.01), Vector3(0.12, 0, -0.18))
	k.torus(0.12, 0.04, Vector3.ZERO, WHITE)
	k.lathe(_p([0, 0, 0.125, 0, 0.1, 0.12, 0.05, 0.22, 0, 0.25]), Vector3.ZERO, Color("#5B7CFA"))
	k.pop()
	k.tube(PackedVector3Array([Vector3(0.035, 1.07, 0.03), Vector3(0.11, 1.14, 0.06), Vector3(0.19, 1.07, 0.09)]), 0.05, Color("#5B7CFA"), 0.0, 0.03)
	k.ball(0.058, Vector3(0.2, 1.04, 0.09), WHITE)
	_eye(k, Vector3(0, 0.63, -0.1), 0.132, Vector2.ZERO, Color(0, 0, 0, 0), Color("#8A4FD0"))
	_smile(k, Vector3(0, 0.44, -0.148), 0.06, 0.03, 0.0)
	_cheeks(k, 0.165, 0.52, -0.142, Color("#FF9250"))
	for s: Array in [[-0.36, 0.95, 0.08, 0.075], [0.42, 0.9, 0.02, 0.06], [0.44, 0.24, 0.08, 0.055], [-0.45, 0.32, 0.05, 0.05]]:
		k.plate(PropKit.star(5, s[3], s[3] * 0.48), 0.035, Vector3(s[0], s[1], s[2]), Color("#FFF6C9"), 0.01, 0.6)


## A five-pointed star with rounded tips.
static func _soft_star(outer: float, inner: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in 5:
		var a := PI * 0.5 + TAU * i / 5.0
		for j in 5:
			var t := (j - 2) * 0.09
			out.append(Vector2.from_angle(a + t) * (outer - absf(t) * absf(t) * 2.6 * outer - absf(t) * 0.22 * outer))
		out.append(Vector2.from_angle(a + PI / 5.0) * inner)
	return out


static func _nebulon(k: PropKit) -> void:
	var p := Color("#7C48E8")
	var pink := Color("#FF86CC")
	var deep := Color("#4E2AB0")
	for b: Array in [[0, 0.5, 0, 0.3, 0], [-0.22, 0.42, 0.04, 0.2, 1], [0.22, 0.44, 0.04, 0.2, 0], [0, 0.71, 0.03, 0.22, 1], [0.14, 0.64, 0.12, 0.18, 0], [-0.14, 0.62, 0.13, 0.17, 1], [0.12, 0.31, 0.06, 0.2, 2], [-0.1, 0.3, 0.08, 0.2, 2], [0.0, 0.46, 0.2, 0.2, 1]]:
		k.ball(b[3], Vector3(b[0], b[1], b[2]), [p, pink, deep][b[4]], Vector3.ONE, 0.05)
	k.tube(PackedVector3Array([Vector3(0.02, 0.22, 0.05), Vector3(0.12, 0.12, 0.08), Vector3(0.0, 0.05, 0.12), Vector3(-0.12, 0.02, 0.08)]), 0.13, deep, 0.04, 0.02)
	k.torus(0.45, 0.034, Vector3(0, 0.45, 0.02), Color("#FFDF7A"), 0.3, Vector3(-0.34, 0, 0.22), Vector3(1, 0.45, 1))
	for i in 15:
		var a := i * 2.39996
		var y := 0.9 - i * 0.13
		var q := sqrt(maxf(0.05, 1.0 - y * y))
		var d := Vector3(cos(a) * q, y, absf(sin(a) * q) + 0.1).normalized()
		k.ball(0.017 + 0.007 * (i % 3), Vector3(0, 0.52, 0.06) + d * Vector3(0.36, 0.38, 0.33), WHITE, Vector3.ONE, 0.9)
	_eyes(k, 0.122, 0.56, -0.255, 0.102)
	_smile(k, Vector3(0, 0.42, -0.295), 0.06, 0.03, 0.02)
	_cheeks(k, 0.215, 0.475, -0.21)


static func _voidle(k: PropKit) -> void:
	var d := Color("#3A2C86")
	var cy := Color("#7FEBF7")
	k.lathe(_p([0, 0.1, 0.29, 0.06, 0.345, 0.16, 0.355, 0.42, 0.29, 0.66, 0.15, 0.78, 0, 0.8]), Vector3.ZERO, d)
	for i in 8:
		var a := TAU * i / 8.0
		k.ball(0.105, Vector3(cos(a) * 0.255, 0.085, sin(a) * 0.255), d, Vector3(1, 0.95, 1))
	# Its own little constellation, across the back.
	var c := Vector3(0, 0.42, 0)
	var r := Vector3(0.355, 0.38, 0.355)
	var at := PackedVector3Array()
	for v: Vector3 in [Vector3(-0.75, 0.15, 0.6), Vector3(-0.35, 0.55, 0.8), Vector3(0.05, 0.2, 1), Vector3(0.4, 0.6, 0.75), Vector3(0.75, 0.1, 0.65)]:
		at.append(c + v.normalized() * r * 1.01)
		_spot(k, c, r, v, 0.035, WHITE, 0.5, 1.0)
	for i in at.size() - 1:
		k.tube(PackedVector3Array([at[i], (at[i] + at[i + 1]) * 0.5 + ((at[i] + at[i + 1]) * 0.5 - c).normalized() * 0.03, at[i + 1]]), 0.009, cy, 0.7, -1.0, false, 5)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.1, 0.74, 0.02), Vector3(s * 0.15, 0.92, 0.02), Vector3(s * 0.26, 1.0, 0.0)]), 0.024, d.lightened(0.12))
		k.ball(0.058, Vector3(s * 0.27, 1.01, 0.0), cy, Vector3.ONE, 0.7)
	for i in 3:
		_eye(k, Vector3((i - 1) * 0.178, 0.5 + (0.07 if i == 1 else 0.0), -0.3 + absf(i - 1.0) * 0.045), 0.09, Vector2((1 - i) * 0.2, 0))
	_smile(k, Vector3(0, 0.335, -0.35), 0.1, 0.045, 0.03, cy)


static func _star_sovereign(k: PropKit) -> void:
	var pink := Color("#F070B4")
	var cream := Color("#FFF2CF")
	k.lathe(_p([0, 0, 0.35, 0, 0.38, 0.05, 0.29, 0.4, 0.19, 0.66, 0, 0.68]), Vector3.ZERO, pink)
	k.torus(0.355, 0.05, Vector3(0, 0.055, 0), cream)
	for i in 9:
		var a := TAU * (i + 0.5) / 9.0 + PI * 0.5
		var y := 0.24 if i % 2 == 0 else 0.44
		var rr := lerpf(0.36, 0.205, (y - 0.1) / 0.5) + 0.012
		k.push(Vector3(cos(a) * rr, y, sin(a) * rr), Vector3(0, PI * 0.5 - a, 0))
		k.plate(PropKit.star(5, 0.062, 0.03), 0.025, Vector3.ZERO, GOLD, 0.007, 0.35, Vector3(-0.25, 0, 0))
		k.pop()
	k.push(Vector3(0, 0.67, 0), Vector3(PI * 0.5, 0, 0))
	k.plate(PropKit.star(9, 0.36, 0.25), 0.05, Vector3.ZERO, cream, 0.016)
	k.pop()
	k.ball(1.0, Vector3(0, 0.84, -0.01), Color("#FFE0D0"), Vector3(0.195, 0.19, 0.185))
	_curls(k, [[-0.19, 0.82, 0.03, 0.1], [0.19, 0.82, 0.03, 0.1], [-0.17, 0.7, 0.06, 0.09], [0.17, 0.7, 0.06, 0.09], [0, 0.9, 0.1, 0.17], [-0.1, 0.76, 0.16, 0.11], [0.1, 0.76, 0.16, 0.11], [0, 0.66, 0.18, 0.1]], WHITE, Color("#FFF3FA"))
	_crown(k, Vector3(0, 0.985, 0.0), 0.165, Color("#7FE3F2"))
	k.plate(PackedVector2Array(_soft_star(0.17, 0.09)), 0.08, Vector3(0, 1.3, 0.0), GOLD, 0.03, 0.45)
	k.cyl(0.016, 0.016, 0.12, Vector3(0, 1.12, 0.0), GOLD)
	_eyes(k, 0.08, 0.85, -0.165, 0.066, Color("#FFC7DE"), Color("#8A4FD0"))
	_smile(k, Vector3(0, 0.745, -0.19), 0.04, 0.02)
	_cheeks(k, 0.135, 0.785, -0.155)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.19, 0.58, -0.02), Vector3(s * 0.32, 0.46, -0.08), Vector3(s * 0.31, 0.42, -0.2)]), 0.05, pink, 0.0, 0.066)
		k.ball(0.05, Vector3(s * 0.31, 0.42, -0.23), Color("#FFE0D0"))
	k.cyl(0.018, 0.018, 0.62, Vector3(0.31, 0.42, -0.24), GOLD)
	k.plate(PackedVector2Array(_soft_star(0.12, 0.065)), 0.06, Vector3(0.31, 0.8, -0.24), Color("#FFF6C9"), 0.02, 0.6)


# --- Event Horizon -------------------------------------------------------------------------------

static func _blinkit(k: PropKit) -> void:
	var peach := Color("#FFA588")
	var cy := Color("#5CE1F2")
	# Half out of its own little portal.
	k.cyl(0.3, 0.3, 0.02, Vector3(0, 0.035, 0), Color("#1C2A66"), 0.1)
	k.torus(0.305, 0.045, Vector3(0, 0.05, 0), cy, 0.7)
	k.torus(0.2, 0.02, Vector3(0, 0.055, 0), Color("#FFB26B"), 0.8)
	k.lathe(_p([0, 0.04, 0.16, 0.05, 0.12, 0.16, 0.1, 0.27, 0.17, 0.4, 0, 0.42]), Vector3.ZERO, peach)
	k.ball(0.3, Vector3(0, 0.62, 0), peach)
	_eye(k, Vector3(0, 0.63, -0.165), 0.205, Vector2(0, 0.1), Color(0, 0, 0, 0), Color("#2FA7C9"))
	for s in [-1.0, 0.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.115, 0.8 - absf(s) * 0.035, -0.255), Vector3(s * 0.155, 0.88 - absf(s) * 0.04, -0.315)]), 0.016, INK, 0.0, 0.007, true, 5)
	_smile(k, Vector3(0, 0.405, -0.225), 0.055, 0.025, 0.02)
	for a: Array in [[0.44, 0.0], [0.5, 0.35], [0.44, -0.35]]:   # where it was a moment ago
		var pts := PackedVector3Array()
		for j in 6:
			var t: float = PI * 0.5 + a[1] + (j - 2.5) * 0.11
			pts.append(Vector3(cos(t) * a[0], 0.62 + sin(t) * a[0], 0.06))
		k.tube(pts, 0.018, cy, 0.7, -1.0, false, 6)
	for d: Vector3 in [Vector3(0.4, 0.5, 0.8), Vector3(-0.5, 0.1, 0.8), Vector3(0.1, -0.2, 1)]:
		_spot(k, Vector3(0, 0.62, 0), Vector3.ONE * 0.3, d, 0.055, Color("#FFC9B4"))
	_arms(k, Vector3(0.24, 0.5, -0.05), Vector3(0.37, 0.48, -0.1), Vector3(0.4, 0.6, -0.14), 0.034, peach, peach, 0.055)


static func _tempo(k: PropKit) -> void:
	var p := Color("#6D5FC0")
	var sand := Color("#FFC98A")
	_legs(k, 0.12, 0.1, 0.05, p.darkened(0.2), INK.lightened(0.15))
	for y: float in [0.135, 0.665]:
		k.cyl(0.255, 0.255, 0.07, Vector3(0, y, 0), p, 0.0, Vector3.ZERO, 0.025)
		k.torus(0.25, 0.02, Vector3(0, y, 0), GOLD, 0.08)
	k.lathe(_p([0, 0.165, 0.19, 0.17, 0.185, 0.27, 0.05, 0.4, 0.185, 0.53, 0.19, 0.63, 0, 0.635]), Vector3.ZERO, Color("#F2ECFF"))
	k.lathe(_p([0, 0.166, 0.196, 0.17, 0.192, 0.25, 0.12, 0.3, 0.1, 0.32]), Vector3.ZERO, sand, 0.08)
	k.lathe(_p([0.052, 0.41, 0.125, 0.475, 0.135, 0.485]), Vector3.ZERO, sand, 0.08)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		k.cyl(0.02, 0.02, 0.48, Vector3(cos(a) * 0.225, 0.4, sin(a) * 0.225), GOLD, 0.08)
	k.ball(1.0, Vector3(0, 0.84, 0), p, Vector3(0.25, 0.19, 0.23))
	for s in [-1.0, 1.0]:   # alarm bells
		k.push(Vector3(s * 0.14, 1.0, 0.01), Vector3(0, 0, -s * 0.5))
		k.lathe(_p([0, -0.01, 0.1, -0.01, 0.105, 0.02, 0.075, 0.08, 0, 0.1]), Vector3.ZERO, GOLD, 0.1)
		k.ball(0.022, Vector3(0, 0.11, 0), GOLD)
		k.pop()
	k.cyl(0.014, 0.014, 0.1, Vector3(0, 1.05, 0.01), INK.lightened(0.3))
	k.ball(0.03, Vector3(0, 1.11, 0.01), INK.lightened(0.3))
	_eyes(k, 0.1, 0.86, -0.19, 0.09)
	_smile(k, Vector3(0, 0.76, -0.225), 0.055, 0.025, 0.01)
	_arms(k, Vector3(0.24, 0.62, 0), Vector3(0.37, 0.5, -0.03), Vector3(0.35, 0.36, -0.1), 0.03, p, WHITE, 0.058)
	# The wind-up key turns on its back.
	k.cyl(0.025, 0.025, 0.16, Vector3(0, 0.5, 0.28), GOLD, 0.08, Vector3(PI * 0.5, 0, 0))
	for s in [-1.0, 1.0]:
		k.torus(0.075, 0.028, Vector3(s * 0.085, 0.5, 0.36), GOLD, 0.08, Vector3(PI * 0.5, 0, 0))


static func _graviton(k: PropKit) -> void:
	var d := Color("#4A4468")
	var peach := Color("#FFB08F")
	k.ball(1.0, Vector3(0, 0.41, 0), d, Vector3(0.37, 0.35, 0.36))
	k.ball(1.0, Vector3(0, 0.35, -0.15), d.lightened(0.2), Vector3(0.26, 0.22, 0.235))
	k.torus(0.365, 0.03, Vector3(0, 0.36, 0), Color("#8A84AD"))
	for i in 10:
		var a := TAU * i / 10.0
		k.ball(0.022, Vector3(cos(a) * 0.392, 0.36, sin(a) * 0.392), WHITE)
	for s in [-1.0, 1.0]:
		k.cyl(0.15, 0.115, 0.11, Vector3(s * 0.17, 0.055, -0.04), Color("#8A84AD"), 0.0, Vector3.ZERO, 0.03)
	k.tube(PackedVector3Array([Vector3(-0.2, 0.98, 0), Vector3(-0.2, 0.86, 0), Vector3(-0.13, 0.76, 0), Vector3(0, 0.72, 0), Vector3(0.13, 0.76, 0), Vector3(0.2, 0.86, 0), Vector3(0.2, 0.98, 0)]), 0.066, Color("#E8394B"))
	for s in [-1.0, 1.0]:
		k.cyl(0.069, 0.069, 0.1, Vector3(s * 0.2, 1.02, 0), Color("#EEF1F6"))
		k.plate(_bolt(0.12), 0.02, Vector3(s * 0.2, 1.16, 0), Color("#FFE234"), 0.005, 0.6)
	k.torus(0.52, 0.013, Vector3(0, 0.44, 0), peach, 0.6, Vector3(-0.32, 0, -0.16))
	for b: Array in [[0.5, 0.38, 0.1, 0.06, "#C9C3E0"], [-0.42, 0.61, 0.29, 0.075, "#FFB08F"], [-0.1, 0.63, 0.5, 0.05, "#C9C3E0"], [0.3, 0.52, 0.42, 0.045, "#FFE08A"]]:
		k.rock(b[3], Vector3(b[0], b[1], b[2]), Color(b[4]), Vector3.ONE, int(b[3] * 100.0))
	_eyes(k, 0.135, 0.52, -0.285, 0.1, d.lightened(0.14), Color("#F2703F"))
	k.box(Vector3(0.14, 0.022, 0.03), Vector3(0, 0.375, -0.385), INK, 0.008)
	k.cyl(0.018, 0.003, 0.05, Vector3(0.045, 0.395, -0.39), WHITE, 0.0, Vector3.ZERO, 0.002, 6)


static func _void_emperor(k: PropKit) -> void:
	var robe := Color("#2A2350")
	var glow := Color("#FF9A52")
	k.lathe(_p([0, 0, 0.38, 0, 0.41, 0.05, 0.29, 0.44, 0.2, 0.7, 0, 0.72]), Vector3.ZERO, robe)
	k.torus(0.392, 0.034, Vector3(0, 0.05, 0), glow, 0.8)
	for i in 16:
		var a := i * 2.39996
		var y := 0.14 + (i % 8) * 0.062
		var rr := lerpf(0.385, 0.215, (y - 0.1) / 0.55)
		if sin(a) > -0.5:
			k.ball(0.013 + 0.006 * (i % 3), Vector3(cos(a) * rr, y, sin(a) * rr), WHITE, Vector3.ONE, 1.0)
	# A black hole for a collar.
	k.torus(0.4, 0.075, Vector3(0, 0.71, 0), glow, 0.65, Vector3(-0.16, 0, 0.1), Vector3(1, 0.24, 1))
	k.torus(0.3, 0.05, Vector3(0, 0.715, 0), Color("#FFE7A8"), 0.9, Vector3(-0.16, 0, 0.1), Vector3(1, 0.36, 1))
	k.ball(0.215, Vector3(0, 0.9, 0), Color("#1B1638"))
	for e: Array in [[-0.105, 0.885, -0.165], [0.105, 0.885, -0.165], [0.0, 0.995, -0.165]]:
		k.ball(0.06, Vector3(e[0], e[1], e[2]), Color("#FFD36B"), Vector3(1, 0.85, 0.7), 0.7)
		k.ball(0.03, Vector3(e[0], e[1], e[2] - 0.033), INK, Vector3(0.55, 1.3, 0.6))
	_smile(k, Vector3(0, 0.785, -0.185), 0.075, 0.035, 0.03, glow)
	k.lathe(_p([0.13, 0, 0.165, 0, 0.175, 0.045, 0.15, 0.085, 0.13, 0.085]), Vector3(0, 1.055, 0), GOLD, 0.12)
	for i in 7:
		var a := TAU * i / 7.0 - PI * 0.5
		var tall := 0.27 if i == 0 else 0.17
		k.cyl(0.042, 0.004, tall, Vector3(cos(a) * 0.15, 1.12 + tall * 0.5, sin(a) * 0.15), GOLD, 0.12, Vector3(sin(a) * 0.16, 0, -cos(a) * 0.16))
	k.ball(0.036, Vector3(0, 1.105, -0.172), glow, Vector3(1, 1.3, 0.6), 0.6)
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * 0.2, 0.6, -0.02), Vector3(s * 0.34, 0.48, -0.08), Vector3(s * 0.33, 0.44, -0.21)]), 0.052, robe.lightened(0.07), 0.0, 0.07)
		k.ball(0.05, Vector3(s * 0.33, 0.44, -0.24), Color("#1B1638"))
	k.cyl(0.018, 0.018, 0.66, Vector3(0.33, 0.44, -0.26), GOLD)
	k.ball(0.075, Vector3(0.33, 0.85, -0.26), Color("#0E0B1E"))
	k.torus(0.105, 0.022, Vector3(0.33, 0.85, -0.26), glow, 0.9, Vector3(0.35, 0, 0.25), Vector3(1, 0.5, 1))
