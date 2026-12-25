class_name StallSign
extends Node3D
## The sign over a stall: a round picture of the food, ringed by the cooking
## progress, above a name board on two posts. The planet's `stall_style`
## picks the posts, board and trimmings (bamboo and thatch at Coral Cove,
## pipes and a cog at Gearworks...).
##
## The camera always looks from the south, so the sign does too: a stall
## that faces the camera has it at the back, a stall along a side wall at its
## far end, and a stall with its back to the camera on its counter's back.

enum Mount { BACK, SIDE, LOW }

const INK := Color("#2B2D42")
const CREAM := Color("#FFF8EC")
const STEEL := Color("#CBD5DF")
const GOLD := Color("#FFC93C")
const BULB := Color("#FFF3B0")

const LEAN := 0.42            # the board leans back, towards the camera above
const RING_R := 0.36          # the food picture's radius
# The name has to be readable on a phone, so it gets the biggest letters
# that fit the widest board, on two lines unless it's really short.
const LETTERS := 0.4          # letter size (the line height, not the capitals)
const MAX_W := 2.4
const MIN_W := 1.7
const PAD := 0.3              # board either side of the longest line, together
const LINE := 7               # longer names go on two lines

## Board colours of each style; "" means the planet's sign colour.
const LOOKS := {
	"diner": {"board": "#FFF8EC", "frame": "", "ink": "#2B2D42"},
	"ice": {"board": "#F2FBFF", "frame": "#7CC8EA", "ink": "#23506E"},
	"cloud": {"board": "#FFF9FF", "frame": "#B79CED", "ink": "#4B3B78"},
	"rock": {"board": "#3A3038", "frame": "#6B5A5E", "ink": "#FFD9A8"},
	"thatch": {"board": "#FFF1D0", "frame": "#B98A52", "ink": "#5B3A1E"},
	"cloth": {"board": "#FFF1D6", "frame": "#B5532D", "ink": "#5A2E18"},
	"neon": {"board": "#1E1F3B", "frame": "#3B3C66", "ink": "#FFF7C2"},
	"shroom": {"board": "#FFF0DC", "frame": "#8A5A3B", "ink": "#4E2F1D"},
	"factory": {"board": "#EEF2F6", "frame": "#7C8AA0", "ink": "#2B2D42"},
	"candy": {"board": "#FFF7FA", "frame": "#E8A86B", "ink": "#A8325E"},
	"cabin": {"board": "#D9A86C", "frame": "#7A4E2D", "ink": "#3B2412"},
	"crystal": {"board": "#FBFAFF", "frame": "#B9B4E8", "ink": "#443C78"},
	"dome": {"board": "#22245C", "frame": "#E9B949", "ink": "#FFF3B0"},
	"void": {"board": "#F6F1FA", "frame": "#26203A", "ink": "#26203A"},
	"carnival": {"board": "#FFF8EC", "frame": "#D62839", "ink": "#A4161A"},
	"drivein": {"board": "#FFF8EC", "frame": "#1B998B", "ink": "#1D3557"},
	"lantern": {"board": "#FFF1D6", "frame": "#9B2226", "ink": "#5F0F14"},
}

var mount: Mount = Mount.BACK
## Where the cooking ring goes, and the left end of the level tag (station space).
var ring_transform := Transform3D.IDENTITY
var tag_transform := Transform3D.IDENTITY
## The board's width, and how high its lower edge is.
var width := MIN_W
var foot := 1.42
## Which way is "away from the camera" for this stall (station space, ±x or +z).
var far_dir := Vector3.BACK


## `model_top` is how high the stall's machine reaches.
func setup(st: Node3D, title: String, product_id: String, accent: Color, model_top: float) -> void:
	name = "Sign"
	var style := str(BalanceDB.get_planet_value("stall_style", "diner"))
	if not LOOKS.has(style):
		style = "diner"
	var planet_color := Color(str(BalanceDB.get_planet_value("sign_color", "#FF5D8F")))
	var look: Dictionary = LOOKS[style]
	var facing := -st.global_basis.z.normalized().z  # 1: faces the camera, -1: turned away
	var yaw := st.global_rotation.y
	if facing > 0.6:
		mount = Mount.BACK
		position = Vector3(0, 0, 0.62)
	elif facing > -0.6:
		mount = Mount.SIDE
		far_dir = Vector3(1.0 if st.global_basis.x.z < 0.0 else -1.0, 0, 0)
		position = far_dir * 0.9 + Vector3(0, 0, 0.08)
		rotation.y = PI - yaw
	else:
		mount = Mount.LOW
		position = Vector3(0, 0, 0.56)
		rotation.y = PI - yaw
	var lines := _wrap(title)
	var longest := 0.1
	for t in lines:
		longest = maxf(longest, Fonts.heavy_width(t))
	var letters := minf(LETTERS, (MAX_W - PAD) / longest)
	width = snappedf(clampf(longest * letters + PAD, MIN_W, MAX_W), 0.05)
	var bh := snappedf(letters * (0.98 if lines.size() == 1 else 1.86) + 0.06, 0.02)
	var low := mount == Mount.LOW
	# "sign_lift" leaves room for something under the board (Dune's awnings).
	foot = 0.15 if low else clampf(model_top - 0.07, 1.42, 2.05) + float(BalanceDB.get_planet_value("sign_lift", 0.0))
	var frame_color := planet_color if str(look["frame"]).is_empty() else Color(str(look["frame"]))
	if not low:
		var posts := PropKit.cached("posts:%s:%.2f:%.2f:%s" % [style, foot, width, frame_color.to_html()], func(k: PropKit) -> void: _posts(k, style, foot, width * 0.42, frame_color, planet_color))
		PropKit.place(posts, self, "Posts", false)
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = foot
	head.rotation.x = 0.0 if low else LEAN
	head.scale = Vector3.ONE * (0.78 if low else 1.0)
	add_child(head)
	var board_key := "sign:%s:%.2f:%.2f:%s:%s:%s" % [style, width, bh, accent.to_html(), planet_color.to_html(), low]
	PropKit.place(PropKit.cached(board_key, func(k: PropKit) -> void: _head(k, style, width, bh, accent, planet_color, Color(str(look["board"])), frame_color, low), false), head, "Board", false)
	# The food, big enough to read from across the room.
	var disc := Vector3(0, bh + RING_R * 0.96, 0)
	var icon := ModelFactory.food(product_id)
	if icon:
		var size := bounds(icon)
		var s := 0.46 / maxf(0.05, maxf(size.size.x, size.size.y))
		var turn := Node3D.new()
		turn.position = disc + Vector3(0, 0.035, -0.12)
		turn.rotation = Vector3(-0.35, 0.45, 0)
		turn.scale = Vector3.ONE * s
		icon.position = -size.get_center()
		turn.add_child(icon)
		head.add_child(turn)
		for mi: MeshInstance3D in icon.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := Label3D.new()
	l.name = "Title"
	l.text = "\n".join(lines)
	l.font = Fonts.heavy
	l.font_size = 64
	l.pixel_size = letters / 64.0
	l.line_spacing = -30.0
	l.outline_size = 0
	l.modulate = Color(str(look["ink"]))
	l.position = Vector3(0, bh * 0.5, -0.062)
	l.rotation.y = PI
	l.double_sided = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(l)
	# Hand the station its spots, in its own space.
	var to_station := transform * head.transform
	ring_transform = to_station * Transform3D(Basis(Vector3.UP, PI), disc + Vector3(0, 0, -0.062))
	tag_transform = to_station * Transform3D(Basis(Vector3.UP, PI), Vector3(-RING_R - 0.08, bh + 0.24, -0.1))


## Splits a long name into two lines of about the same length.
static func _wrap(title: String) -> PackedStringArray:
	var t := title.to_upper()
	if t.length() <= LINE or not t.contains(" "):
		return PackedStringArray([t])
	var words := t.split(" ")
	var best := PackedStringArray([t])
	var best_len := 999
	for i in range(1, words.size()):
		var a := " ".join(words.slice(0, i))
		var b := " ".join(words.slice(i))
		if maxi(a.length(), b.length()) < best_len:
			best_len = maxi(a.length(), b.length())
			best = PackedStringArray([a, b])
	return best


## The box round every mesh under `root`, in `root`'s own space.
static func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != root:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var b := xf * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


# --- The level tag -----------------------------------------------------------------------

const TAG_LETTERS := 0.29

## The dark tag behind "Lv N". Its left end is at x = 0 and it faces +z.
static func tag_mesh(text: String) -> ArrayMesh:
	var w := snappedf(tag_width(text), 0.02)
	return PropKit.cached("level_tag:%.2f" % w, func(k: PropKit) -> void:
		k.plate(PropKit.rounded(Vector2(w + 0.05, 0.4), 0.19), 0.04, Vector3(w * 0.5, 0, -0.045), CREAM, 0.012)
		k.plate(PropKit.rounded(Vector2(w, 0.35), 0.17), 0.04, Vector3(w * 0.5, 0, -0.028), INK, 0.01), false)


static func tag_width(text: String) -> float:
	return Fonts.heavy_width(text) * TAG_LETTERS + 0.24


# --- Posts (station height: they stand on the floor) --------------------------------------

static func _posts(k: PropKit, style: String, h: float, post_x: float, frame: Color, planet: Color) -> void:
	for x: float in [-post_x, post_x]:
		match style:
			"thatch":  # bamboo
				var bamboo := Color("#C9B458")
				k.cyl(0.05, 0.045, h, Vector3(x, h * 0.5, 0), bamboo)
				for i in 4:
					k.torus(0.046, 0.014, Vector3(x, h * (0.16 + i * 0.24), 0), bamboo.darkened(0.25))
			"candy":
				k.cane(0.055, h, Vector3(x, h * 0.5, 0), [Color("#FF5C8A"), Color.WHITE] as Array[Color], h * 1.3)
			"cabin", "shroom":
				k.cyl(0.075, 0.06, h, Vector3(x, h * 0.5, 0), frame, 0.0, Vector3(0, 0, 0.02 * signf(x)))
				k.torus(0.066, 0.018, Vector3(x, h * 0.82, 0), Color("#D8C08C"))
			"factory":
				k.cyl(0.05, 0.05, h, Vector3(x, h * 0.5, 0), Color("#C9763B"), 0.0, Vector3.ZERO, 0.01)
				for y: float in [0.06, h * 0.55]:
					k.cyl(0.085, 0.085, 0.06, Vector3(x, y, 0), Color("#A65E2E"))
			"crystal":
				k.cyl(0.035, 0.035, h, Vector3(x, h * 0.5, 0), CREAM)
				k.crystal(0.1, 0.42, Vector3(x, 0.0, 0.02), Color("#BFD9FF"), 0.15, Vector3(0, x, 0.2 * signf(x)))
			"dome", "drivein":
				var c := GOLD if style == "dome" else STEEL
				k.cyl(0.032, 0.032, h, Vector3(x, h * 0.5, 0), c)
				k.ball(0.07, Vector3(x, 0.07, 0), c, Vector3(1.2, 0.8, 1.2))
			"void":
				k.tube(PackedVector3Array([Vector3(x * 1.12, 0, 0.0), Vector3(x * 1.12, h * 0.5, 0.0), Vector3(x * 0.96, h, 0.0)]), 0.05, Color("#F1EAF7"))
				k.ball(0.03, Vector3(x * 1.13, h * 0.5, -0.045), planet, Vector3(1, 2.4, 1), 1.6)
			"rock":
				k.cyl(0.09, 0.06, h, Vector3(x, h * 0.5, 0), Color("#4A3D44"), 0.0, Vector3.ZERO, 0.02, 6)
			"ice":
				k.cyl(0.05, 0.045, h, Vector3(x, h * 0.5, 0), Color("#D8F1FC"))
				k.ball(0.12, Vector3(x, 0.03, 0), Color.WHITE, Vector3(1, 0.6, 1))
			"lantern":
				k.cyl(0.045, 0.045, h, Vector3(x, h * 0.5, 0), Color("#B3262E"))
				k.cyl(0.075, 0.06, 0.12, Vector3(x, 0.06, 0), INK)
			"carnival":
				k.cane(0.05, h, Vector3(x, h * 0.5, 0), [frame, Color.WHITE] as Array[Color], h * 1.0)
			_:
				k.cyl(0.045, 0.04, h, Vector3(x, h * 0.5, 0), STEEL if style == "diner" else frame)
				k.cyl(0.085, 0.07, 0.05, Vector3(x, 0.025, 0), INK)


# --- The board and the food picture (y = 0 is the board's lower edge) ----------------------

static func _head(k: PropKit, style: String, w: float, bh: float, accent: Color, planet: Color, board: Color, frame: Color, low: bool) -> void:
	var c := Vector3(0, bh + RING_R * 0.96, 0)
	_behind(k, style, w, bh, c, accent, planet, frame, low)
	k.plate(PropKit.rounded(Vector2(w, bh + 0.1), 0.1), 0.08, Vector3(0, bh * 0.5, 0), frame, 0.03)
	k.plate(PropKit.rounded(Vector2(w - 0.1, bh), 0.07), 0.05, Vector3(0, bh * 0.5, -0.032), board, 0.012)
	# The food picture: a rim in the stall's own colour round a pale disc.
	if style == "factory":
		k.plate(PropKit.gear(10, RING_R + 0.12, RING_R + 0.03), 0.07, c, accent, 0.02)
	elif style == "dome":
		k.plate(PropKit.star(12, RING_R + 0.13, RING_R + 0.03), 0.05, c + Vector3(0, 0, 0.01), GOLD, 0.015)
		k.plate(PropKit.circle(RING_R + 0.02, 28), 0.07, c, accent, 0.02)
	else:
		k.plate(PropKit.circle(RING_R + 0.045, 28), 0.08, c, accent, 0.03)
	k.plate(PropKit.circle(RING_R - 0.01, 28), 0.05, c + Vector3(0, 0, -0.025), CREAM.lerp(accent, 0.22), 0.01)
	_front(k, style, w, bh, c, accent, planet, frame)


## Trimmings behind the board and the picture.
static func _behind(k: PropKit, style: String, w: float, bh: float, c: Vector3, _accent: Color, planet: Color, frame: Color, low: bool) -> void:
	var hw := w * 0.5
	match style:
		"thatch":  # a straw fringe under the board, and two palm leaves
			for i in 25:
				var straw := Color("#EBCB78").lerp(Color("#C9973F"), float((i * 5) % 4) / 3.0)
				k.cyl(0.012, 0.05, 0.2 + 0.05 * float((i * 7) % 3), Vector3((hw - 0.07) * (i / 12.0 - 1.0), -0.13, 0.0), straw, 0.0, Vector3(0, 0, 0.09 * sin(i * 2.1)), 0.004, 5)
			for s: float in [-1.0, 1.0]:
				k.leaf(0.62, 0.26, 0.9, Vector3(0.3 * s, bh + 0.16, 0.04), Vector3(-0.7, 1.45 * s, 0), Color("#3FA34D"), Color("#8CD867"), 0.2, 5)
		"cloud":
			for b: Array in [[-0.9, 0.2], [-0.62, 0.26], [0.62, 0.26], [0.9, 0.19]]:
				k.ball(b[1], Vector3(float(b[0]) * hw, bh + 0.03, 0.06), Color("#FFFFFF"), Vector3(1.1, 0.8, 0.6))
		"rock":
			for i in 5:
				k.rock(0.17 + 0.03 * (i % 2), Vector3(hw * 0.88 * (i * 0.5 - 1.0), bh + 0.02, 0.07), Color("#51424A").darkened(0.12 * (i % 2)), Vector3(1.1, 0.9, 0.7), i)
		"cabin":
			for s: float in [-1.0, 1.0]:
				k.leaf(0.44, 0.24, 0.7, Vector3(0.3 * s, bh + 0.14, 0.04), Vector3(-0.8, 1.2 * s, 0), Color("#5A9E2F"), Color("#B5E550"), 0.2)
				k.ball(0.1, Vector3(hw * 0.76 * s, bh + 0.05, 0.03), Color("#6FA23A"), Vector3(1.6, 0.7, 0.8))
		"crystal":
			for g: Array in [[-0.88, 0.1, 0.34, 0.3], [-0.64, 0.085, 0.25, 0.1], [0.66, 0.1, 0.36, -0.15], [0.88, 0.08, 0.24, -0.35]]:
				k.crystal(g[1], g[2], Vector3(float(g[0]) * hw, bh - 0.02, 0.03), planet.lerp(Color("#FFC8DD"), float(g[2]) * 0.9), 0.25, Vector3(0, 0, g[3]))
		"shroom":
			for s: float in [1.0]:  # the level tag hangs on the other side
				var x := hw * 0.86 * s
				k.cyl(0.07, 0.06, 0.16, Vector3(x, bh + 0.08, 0.02), CREAM)
				k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.17, 0), Vector2(0.21, 0.04), Vector2(0.17, 0.13), Vector2(0.08, 0.19), Vector2(0, 0.2)]), Vector3(x, bh + 0.13, 0.02), planet)
				for d: Array in [[0.0, 0.19, -0.04, 0.04], [-0.1, 0.12, -0.12, 0.034], [0.1, 0.11, -0.12, 0.03]]:
					k.ball(d[3], Vector3(x + float(d[0]), bh + 0.13 + float(d[1]), 0.02 + float(d[2])), CREAM)
		"lantern":  # a little roof with turned-up eaves
			if not low:
				k.tube(PackedVector3Array([Vector3(-hw * 1.2, bh + 0.2, 0.05), Vector3(-hw * 0.84, bh + 0.09, 0.05), Vector3(0, bh + 0.09, 0.05), Vector3(hw * 0.84, bh + 0.09, 0.05), Vector3(hw * 1.2, bh + 0.2, 0.05)]), 0.055, frame, 0.0, 0.04)
				for i in 5:
					k.cyl(0.028, 0.028, 0.16, Vector3(hw * 0.74 * (i * 0.5 - 1.0), bh + 0.08, 0.02), frame.darkened(0.25), 0.0, Vector3(PI * 0.5, 0, 0))
		"drivein":  # an arrow sweeping round the picture
			k.tube(PackedVector3Array([Vector3(hw + 0.15, bh * 0.5, 0.04), Vector3(hw + 0.18, bh + 0.35, 0.04), Vector3(hw * 0.5 + 0.3, bh + 0.72, 0.04), Vector3(0.5, bh + 0.5, 0.04)]), 0.05, planet)
			k.plate(PackedVector2Array([Vector2(-0.13, 0.05), Vector2(0.13, 0.05), Vector2(0, -0.14)]), 0.07, Vector3(0.47, bh + 0.43, 0.04), planet, 0.02, 0.0, Vector3(0, 0, -0.3))
		"void":  # a sleek halo
			k.torus(RING_R + 0.13, 0.026, c + Vector3(0, 0, 0.02), planet, 1.5, Vector3(PI * 0.5, 0, 0))


## Trimmings in front of the board.
static func _front(k: PropKit, style: String, w: float, bh: float, c: Vector3, accent: Color, planet: Color, frame: Color) -> void:
	var top := bh + 0.05
	var hw := w * 0.5
	match style:
		"diner", "carnival", "drivein":  # a row of warm bulbs
			for i in 5:
				for s: float in [-1.0, 1.0]:
					k.ball(0.034, Vector3(s * lerpf(0.46, hw - 0.06, i / 4.0), top - 0.005, -0.03), BULB, Vector3.ONE, 1.3)
			if style == "carnival":
				_valance(k, w, [frame, Color.WHITE] as Array[Color])
		"cloth":
			_valance(k, w, [frame, Color("#FFD9A0"), Color("#1D7874"), Color("#FFD9A0")] as Array[Color])
			for s: float in [-1.0, 1.0]:
				k.ball(0.06, Vector3(s * (hw - 0.03), top + 0.03, 0), GOLD)
		"ice":
			for i in 7:
				var x := hw * 0.88 * (i / 3.0 - 1.0)
				if absf(x) > 0.3:
					k.ball(0.13, Vector3(x, top, 0.0), Color.WHITE, Vector3(1.2, 0.55, 0.7))
			for i in 9:
				k.cyl(0.004, 0.03, 0.1 + 0.05 * float((i * 5) % 3), Vector3(hw * 0.88 * (i / 4.0 - 1.0), -0.09 - 0.02 * float((i * 5) % 3), -0.01), Color("#D9F4FF"))
		"rock":
			for g: Array in [[-0.76, 0.0], [-0.6, 0.03], [0.66, 0.0], [0.82, 0.04]]:
				k.box(Vector3(0.05, 0.05, 0.03), Vector3(float(g[0]) * hw, top + 0.02 + float(g[1]), -0.08), Color("#FF7A3D"), 0.012, 1.8, Vector3(0, 0, 0.6))
		"neon":
			k.tube(PackedVector3Array([Vector3(-0.42, top, -0.05), Vector3(-hw, top, -0.05), Vector3(-hw, -0.05, -0.05), Vector3(hw, -0.05, -0.05), Vector3(hw, top, -0.05), Vector3(0.42, top, -0.05)]), 0.022, planet, 1.1, -1.0, true)
			k.plate(StallBuilder.bolt(0.17), 0.05, Vector3(hw * 0.76, top + 0.17, 0), accent, 0.012, 0.8)
		"factory":
			for s: float in [-1.0, 1.0]:
				for y: float in [0.04, bh - 0.04]:
					k.ball(0.026, Vector3(s * (w * 0.5 - 0.09), y, -0.06), frame.darkened(0.3))
			for i in 14:
				k.box(Vector3(0.07, 0.06, 0.03), Vector3((hw - 0.07) * (i / 6.5 - 1.0), -0.045, -0.035), GOLD if i % 2 == 0 else INK, 0.006, 0.0, Vector3(0, 0, -0.35))
		"candy":  # icing along the top and sprinkles on the rim
			for i in 11:
				var x := hw * 0.9 * (i / 5.0 - 1.0)
				if absf(x) > 0.3:
					k.ball(0.095, Vector3(x, top - 0.02 - 0.02 * float(i % 2), -0.02), Color.WHITE, Vector3(1.1, 0.9 + 0.35 * float(i % 2), 0.7))
			var mix := [Color("#7FDBDA"), GOLD, Color.WHITE, Color("#CDB4FF")]
			for i in 14:
				var a := TAU * i / 14.0
				k.box(Vector3(0.055, 0.022, 0.022), c + Vector3(cos(a), sin(a), 0) * (RING_R + 0.02) + Vector3(0, 0, -0.045), mix[i % 4], 0.01, 0.0, Vector3(0, 0, a * 3.0))
		"dome":
			for s: float in [-1.0, 1.0]:
				k.plate(PropKit.star(5, 0.12, 0.052), 0.05, Vector3(s * hw * 0.87, top + 0.09, 0), Color("#FFF3B0"), 0.015, 0.6)
		"cabin":
			for s: float in [-1.0, 1.0]:
				k.ball(0.022, Vector3(s * (hw - 0.09), bh * 0.5, -0.062), INK)
		"lantern":
			for s: float in [-1.0, 1.0]:
				k.push(Vector3(s * (hw + 0.08), bh * 0.5 - 0.04, -0.03))
				k.ball(0.115, Vector3.ZERO, Color("#FF6B35"), Vector3(1, 1.15, 1), 0.75)
				for y: float in [-0.13, 0.13]:
					k.cyl(0.05, 0.05, 0.035, Vector3(0, y, 0), INK)
				k.pop()
		"void":
			k.box(Vector3(w - 0.3, 0.022, 0.03), Vector3(0, -0.03, -0.035), planet, 0.01, 1.7)


## A scalloped cloth strip hanging along the board's lower edge.
static func _valance(k: PropKit, w: float, colors: Array[Color]) -> void:
	var n := 10
	var step := w / n
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * step
		k.box(Vector3(step, 0.07, 0.03), Vector3(x, -0.075, -0.03), colors[i % colors.size()], 0.004)
		k.ball(step * 0.5, Vector3(x, -0.108, -0.03), colors[i % colors.size()], Vector3(1, 0.8, 0.2))
