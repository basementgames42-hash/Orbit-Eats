extends PlanetTheme
## Fungi Grove: a diner in a mossy forest hollow at dusk. Flowering hedges
## instead of walls, a branch-and-vine arch with lanterns at the entrance, a
## carved sign on a mushroom stalk, the Elder Stump (a huge cut stump with a
## fairy door) in the middle, stepping stones, flower rings under the
## tables, giant glowing mushrooms and trees all round, fireflies and
## drifting spores.

const HEDGE := Color("#4B9657")
const HEDGE_LIGHT := Color("#74BC68")
const BARK := Color("#8B6A50")
const BARK_DARK := Color("#604636")
const RINGS := Color("#E4BF93")
const STUMP := Vector3(-2.6, 0, -2.0)
const PETALS: Array[Color] = [Color("#FF7EB6"), Color("#FFF4E0"), Color("#FFD166"), Color("#C99BFF")]
const CAPS: Array[Color] = [Color("#E8558E"), Color("#F4914A"), Color("#B06BE8"), Color("#FF5D6E")]

var _glows: Array[Node3D] = []
var _sway: Array[Node3D] = []


func _floor_mode() -> int:
	return 3


func _floor_colors() -> Array[Color]:
	return [Color("#4F8D4F"), Color("#68A35E"), Color("#6F6A42"), Color.WHITE]


# --- Hedges -------------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	var posts := maxi(1, roundi(length / 4.0))
	prop("Hedge", func(k: PropKit) -> void:
		k.rough = 0.95
		k.detail = 0.7
		var n := maxi(2, roundi(length / 0.78))
		for i in n:
			var x := -length * 0.5 + (i + 0.5) * length / n
			var r := rng.randf_range(0.6, 0.72)
			k.rock(r, Vector3(x, r * 0.72, rng.randf_range(-0.07, 0.07)), HEDGE.darkened(rng.randf() * 0.09), Vector3(1.0, 1.05, 0.8), i % 5, rng.randf() * TAU)
			k.rock(r * 0.58, Vector3(x + rng.randf_range(-0.28, 0.28), r * 1.2, rng.randf_range(-0.1, 0.1)), HEDGE_LIGHT.darkened(rng.randf() * 0.07), Vector3(1.15, 0.78, 0.95), i % 4, rng.randf() * TAU)
			k.rock(r * 0.45, Vector3(x + rng.randf_range(-0.3, 0.3), r * 0.62, seen * 0.42), HEDGE_LIGHT.darkened(0.06), Vector3(1.1, 0.85, 0.7), i % 3, rng.randf() * TAU)
			for j in 3:
				k.leaf(0.34, 0.19, 0.6, Vector3(x + rng.randf_range(-0.35, 0.35), r * 1.5, rng.randf_range(-0.12, 0.12)), Vector3(-0.7, rng.randf() * TAU, 0), HEDGE_LIGHT, HEDGE_LIGHT.lightened(0.3), 0.3)
			for j in 2:
				if rng.randf() < 0.55:
					Flora.flower(k, Vector3(x + rng.randf_range(-0.3, 0.3), rng.randf_range(0.5, 1.2), seen * rng.randf_range(0.52, 0.6)), 0.12, PETALS[rng.randi() % 4], Vector3(seen * 0.95, 0, rng.randf_range(-0.4, 0.4)))
		k.detail = 1.0
		for i in posts + 1:   # crooked lantern posts
			var x := -length * 0.5 + length * float(i) / posts
			k.tube(PackedVector3Array([Vector3(x, 0, 0.05), Vector3(x + 0.05, 0.9, 0.08), Vector3(x - 0.03, 1.8, 0.02), Vector3(x, 2.02, seen * 0.2), Vector3(x, 1.98, seen * 0.36)]), 0.085, BARK_DARK, 0.0, 0.05)
			if i % 2 == 1:
				_lantern(k, Vector3(x, 1.92, seen * 0.36)), Vector3.ZERO, root, true, true)
	for i in range(1, posts + 1, 2):
		_add_glow(root, Vector3(-length * 0.5 + length * float(i) / posts, 1.68, seen * 0.36))


## A little mushroom-capped lantern hanging from `pos`.
func _lantern(k: PropKit, pos: Vector3) -> void:
	k.cyl(0.012, 0.012, 0.12, pos - Vector3(0, 0.05, 0), BARK_DARK)
	k.lathe(_pts([0, -0.38, 0.08, -0.37, 0.125, -0.27, 0.115, -0.16, 0, -0.15]), pos, Color("#FFE08A"), 0.9)
	k.lathe(_pts([0, -0.18, 0.2, -0.19, 0.18, -0.12, 0.09, -0.05, 0, -0.03]), pos, CAPS[0])
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		k.ball(0.028, pos + Vector3(cos(a) * 0.13, -0.095, sin(a) * 0.13), Color("#FFF8EC"), Vector3(1, 0.6, 1))


func _add_glow(parent: Node3D, pos: Vector3, size: float = 1.3) -> void:
	var h := PropKit.halo(size, Color(1.0, 0.82, 0.42, 0.5))
	h.position = pos
	parent.add_child(h)
	_glows.append(h)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "BranchArch"
	airlock.add_child(root)
	prop("Arch", func(k: PropKit) -> void:
		k.rough = 0.95
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 1.62, 0, 0), Vector3(s * 1.78, 0.75, 0), Vector3(s * 1.58, 1.5, 0), Vector3(s * 0.95, 2.02, 0), Vector3(s * 0.08, 2.2, 0)]), 0.25, BARK, 0.0, 0.13)
			for i in 4:   # roots
				var a := TAU * i / 4.0 + 0.6
				k.tube(PackedVector3Array([Vector3(s * 1.64, 0.32, 0), Vector3(s * 1.64 + cos(a) * 0.3, 0.12, sin(a) * 0.3), Vector3(s * 1.64 + cos(a) * 0.52, 0.02, sin(a) * 0.52)]), 0.11, BARK_DARK, 0.0, 0.04)
			k.tube(PackedVector3Array([Vector3(s * 1.62, 1.42, 0), Vector3(s * 1.95, 1.7, 0.05), Vector3(s * 2.1, 2.0, 0)]), 0.09, BARK, 0.0, 0.035)
			Flora.mushroom(k, Vector3(s * 2.15, 0, 0.45), 0.4, CAPS[0] if s < 0.0 else CAPS[1], 0.12 * s, s)
			Flora.mushroom(k, Vector3(s * 1.75, 0, 0.6), 0.22, CAPS[2], -0.1 * s, s * 2.0)
			_lantern(k, Vector3(s * 1.22, 1.78, 0.1))
		for i in 13:   # leaves and blossom over the top
			var f := i / 12.0
			var a := PI * f
			var at := Vector3(cos(a) * 1.55, 1.56 + sin(a) * 0.7, 0)
			k.rock(0.26, at, HEDGE_LIGHT if i % 2 == 0 else HEDGE, Vector3(1.25, 0.8, 1.1), i % 5, i)
			if i % 2 == 1:
				Flora.flower(k, at + Vector3(0, 0.12, 0.26), 0.13, PETALS[i % 4], Vector3(1.0, 0, 0))
		for s in [-1.0, 1.0]:   # a plank on two vines
			k.tube(PackedVector3Array([Vector3(s * 0.75, 2.05, 0.05), Vector3(s * 0.78, 1.9, 0.08), Vector3(s * 0.78, 1.76, 0.08)]), 0.025, HEDGE.darkened(0.15))
		k.plate(PropKit.rounded(Vector2(2.0, 0.42), 0.12), 0.09, Vector3(0, 1.64, 0.08), Color("#A87B55"), 0.03), Vector3.ZERO, root, false, true)
	label(root, "WELCOME", Vector3(0, 1.64, 0.135), Color("#FFF4E0"), Color("#4A3022"), 60)
	for s in [-1.0, 1.0]:
		_add_glow(root, Vector3(s * 1.22, 1.52, 0.1))
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "CarvedSign"
	root.position = Vector3(0, 2.0, 0.0)  # above the stalls, so it stays readable
	north.add_child(root)
	prop("Plank", func(k: PropKit) -> void:
		k.rough = 0.95
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 2.2, -1.9, -0.12), Vector3(s * 2.3, 0.0, -0.1), Vector3(s * 2.12, 1.5, -0.12), Vector3(s * 2.2, 2.75, -0.12)]), 0.17, BARK_DARK, 0.0, 0.1)
		k.plate(PropKit.rounded(Vector2(5.0, 1.12), 0.3), 0.16, Vector3(0, 2.05, 0), BARK_DARK, 0.05)
		k.plate(PropKit.rounded(Vector2(4.72, 0.86), 0.22), 0.06, Vector3(0, 2.05, 0.08), Color("#A87B55"), 0.02)
		for y: float in [1.86, 2.2]:   # wood grain
			k.box(Vector3(4.3, 0.018, 0.01), Vector3(0, y, 0.112), Color("#93683F"), 0.003)
		for i in 7:   # moss and blossom along the top
			var x := -2.2 + i * 0.73
			k.rock(0.2, Vector3(x, 2.62, 0.02), HEDGE_LIGHT if i % 2 == 0 else HEDGE, Vector3(1.5, 0.6, 0.9), i % 5, i)
			if i % 2 == 0:
				Flora.flower(k, Vector3(x + 0.12, 2.7, 0.18), 0.1, PETALS[i % 4], Vector3(1.0, 0, 0))
		Flora.mushroom(k, Vector3(-2.32, 2.5, 0.0), 0.36, CAPS[0], -0.12)
		Flora.mushroom(k, Vector3(2.36, 2.5, 0.0), 0.3, CAPS[1], 0.12), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.05, 0.125), Color("#FFF6E4"), Color("#4A2E1C"), 108, 0.0054)


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_stump()
	_meadow()
	_kitchen_logs()
	_outside()


## The Elder Stump: a huge cut stump with rings, roots, moss, mushrooms and
## a little round fairy door.
func _stump() -> void:
	obstacle_round(1.45, 1.6, STUMP)
	prop("ElderStump", func(k: PropKit) -> void:
		k.rough = 0.95
		k.lathe(_pts([0, 0, 1.52, 0, 1.44, 0.14, 1.3, 0.5, 1.25, 1.1, 1.3, 1.42, 1.26, 1.5, 0, 1.5]), Vector3.ZERO, BARK, 0.0, Vector3.ZERO, 40)
		for i in 20:   # bark ridges
			var a := TAU * i / 20.0 + 0.08
			var out := Vector3(cos(a), 0, sin(a))
			k.tube(PackedVector3Array([out * 1.46 + Vector3(0, 0.03, 0), out * 1.31 + Vector3(0, 0.5, 0), out * 1.26 + Vector3(0, 1.08, 0), out * 1.29 + Vector3(0, 1.44, 0)]), 0.075, BARK.darkened(0.16 if i % 2 == 0 else 0.07))
		k.lathe(_pts([1.17, 1.49, 1.16, 1.54, 1.1, 1.55, 0, 1.55]), Vector3.ZERO, RINGS, 0.0, Vector3.ZERO, 40)
		for r: float in [0.22, 0.46, 0.7, 0.93]:
			k.lathe(_pts([r + 0.045, 1.545, r + 0.04, 1.562, r + 0.005, 1.562, r, 1.545]), Vector3(0.03, 0, 0.02), RINGS.darkened(0.2), 0.0, Vector3.ZERO, 40)
		for i in 7:
			var a := TAU * i / 7.0 + 0.15
			var out := Vector3(cos(a), 0, sin(a))
			if out.z > 0.85:
				continue  # the door's there
			k.tube(PackedVector3Array([out * 1.2 + Vector3(0, 0.62, 0), out * 1.5 + Vector3(0, 0.26, 0), out * 1.85 + Vector3(0, 0.03, 0)]), 0.2, BARK_DARK, 0.0, 0.05)
		for i in 6:
			var a := TAU * i / 6.0 + 0.4
			k.rock(0.3, Vector3(cos(a) * 1.2, 1.42, sin(a) * 1.2), HEDGE_LIGHT if i % 2 == 0 else HEDGE, Vector3(1.4, 0.5, 0.9), i, -a)
		Flora.mushroom(k, Vector3(0.55, 1.53, -0.45), 0.36, CAPS[0], 0.12, 0.3)
		Flora.mushroom(k, Vector3(0.12, 1.53, -0.7), 0.22, CAPS[1], -0.12, 1.2)
		Flora.mushroom(k, Vector3(-0.72, 1.53, 0.1), 0.26, CAPS[2], -0.15, 2.0)
		# The fairy door, facing the counter, with a window, a step and a lamp.
		k.push(Vector3(0.28, 0, 1.36), Vector3(-0.1, 0.2, 0))
		k.lathe(_pts([0, 0, 0.44, 0, 0.42, 0.07, 0, 0.09]), Vector3(0, 0.0, 0.2), Color("#B4ADA4"))
		k.lathe(_pts([0, 0, 0.42, 0, 0.42, 0.07, 0.36, 0.1, 0, 0.1]), Vector3(0, 0.5, -0.02), RINGS, 0.0, Vector3(PI * 0.5, 0, 0))
		k.lathe(_pts([0, 0, 0.34, 0, 0.33, 0.05, 0, 0.07]), Vector3(0, 0.5, 0.05), Color("#D8522B"), 0.0, Vector3(PI * 0.5, 0, 0))
		for x: float in [-0.13, 0.0, 0.13]:
			k.box(Vector3(0.016, 0.6 - absf(x) * 0.8, 0.02), Vector3(x, 0.5, 0.113), Color("#A93C1C"), 0.004)
		k.ball(0.042, Vector3(0.2, 0.48, 0.14), Color("#FFD166"))
		k.lathe(_pts([0, 0, 0.15, 0, 0.14, 0.04, 0, 0.05]), Vector3(0.0, 1.1, 0.02), BARK_DARK, 0.0, Vector3(PI * 0.5, 0, 0))
		k.lathe(_pts([0, 0, 0.11, 0, 0.1, 0.02, 0, 0.03]), Vector3(0.0, 1.1, 0.06), Color("#FFE38A"), 0.8, Vector3(PI * 0.5, 0, 0))
		k.pop(), STUMP, null, true, true)


## Stepping stones, and flowers round the tables.
func _meadow() -> void:
	var path := [Vector3(0, 0, 7.4), Vector3(0.45, 0, 6.6), Vector3(-0.3, 0, 5.8), Vector3(1.9, 0, 2.6), Vector3(1.45, 0, 1.7),
		Vector3(1.7, 0, 0.7), Vector3(1.0, 0, -1.7), Vector3(0.7, 0, -2.6), Vector3(-1.2, 0, -4.6), Vector3(-2.2, 0, -5.2), Vector3(-3.4, 0, -5.4),
		Vector3(-5.9, 0, -2.9), Vector3(-6.6, 0, -1.4), Vector3(-6.8, 0, -0.2), Vector3(-6.6, 0, 1.0), Vector3(2.4, 0, -0.9), Vector3(2.7, 0, -3.8)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	prop("Meadow", func(k: PropKit) -> void:
		k.rough = 0.95
		for p: Vector3 in path:
			k.rock(rng.randf_range(0.36, 0.48), p + Vector3(0, 0.01, 0), Color("#B9B3A8").darkened(rng.randf() * 0.12), Vector3(1.15, 0.14, 0.95), rng.randi() % 5, rng.randf() * TAU)
		var i := 0
		for t in get_parent().get_node("Dining").get_children():
			if not (t is Node3D):
				continue
			var c := (t as Node3D).position
			for j in 12:
				var a := TAU * (j + 0.5) / 12.0 + i * 0.2
				var at := c + Vector3(cos(a) * 1.9, 0, sin(a) * 1.5)
				if j % 3 == 2:
					Flora.tuft(k, at, 0.3, HEDGE_LIGHT, 5, a)
				else:
					k.cyl(0.018, 0.014, 0.16, at + Vector3(0, 0.08, 0), HEDGE)
					Flora.flower(k, at + Vector3(0, 0.17, 0), 0.105, PETALS[(j + i) % 4], Vector3(0.35, a, 0))
			i += 1, Vector3.ZERO, null, false, false)


## A hollow log and mushroom clusters around the kitchen.
func _kitchen_logs() -> void:
	prop("KitchenCorner", func(k: PropKit) -> void:
		k.rough = 0.95
		var spots: Array[Vector3] = [Vector3(-9.4, 0, -7.4), Vector3(-7.0, 0, -7.65), Vector3(-3.3, 0, -7.65), Vector3(0.9, 0, -7.7)]
		for i in spots.size():
			Flora.mushroom(k, spots[i], 0.36, CAPS[i % 4], 0.12, i)
			Flora.mushroom(k, spots[i] + Vector3(0.38, 0, 0.18), 0.21, CAPS[(i + 1) % 4], -0.1, i + 2.0)
		k.push(Vector3(-9.35, 0.4, 4.2), Vector3(PI * 0.5, 0, 0))
		k.lathe(_pts([0, 0, 0.36, 0, 0.42, 0.05, 0.4, 1.0, 0.42, 2.05, 0.36, 2.1, 0.3, 2.08, 0.28, 1.95, 0, 1.94]), Vector3.ZERO, BARK)
		k.lathe(_pts([0.38, 2.08, 0.37, 2.12, 0.29, 2.12, 0.28, 2.08]), Vector3.ZERO, RINGS)
		k.lathe(_pts([0.29, 1.98, 0, 1.98]), Vector3.ZERO, Color("#3B2A20"))
		k.pop()
		for i in 3:
			k.rock(0.24, Vector3(-9.3, 0.78, 4.5 + i * 0.62), HEDGE_LIGHT if i % 2 == 0 else HEDGE, Vector3(1.2, 0.45, 1.4), i, i)
		Flora.mushroom(k, Vector3(-9.3, 0.76, 5.9), 0.2, CAPS[1], 0.1))


func _outside() -> void:
	# Giant mushrooms and round trees all round the hollow, clear of the gate.
	var spots: Array[Vector3] = [Vector3(-12.6, 0, -11.0), Vector3(-6.6, 0, -12.6), Vector3(6.2, 0, -12.8), Vector3(11.8, 0, -11.0),
		Vector3(-14.0, 0, -3.0), Vector3(14.0, 0, -4.0), Vector3(-13.6, 0, 4.8), Vector3(13.8, 0, 4.0), Vector3(-13.0, 0, 12.0), Vector3(13.2, 0, 11.4)]
	for i in spots.size():
		var big := prop("Tree" if i % 3 == 1 else "GiantMushroom", func(k: PropKit) -> void:
			if i % 3 == 1:
				Flora.tree(k, Vector3.ZERO, 5.2 + (i % 2) * 0.6, [Color("#4E9F5C"), Color("#5FB06A")][i % 2], i * 1.3)
			else:
				Flora.mushroom(k, Vector3.ZERO, 1.7 + 0.28 * (i % 3), CAPS[i % 4], 0.25, i * 0.9, 1.5)
				Flora.mushroom(k, Vector3(1.7, 0, 0.9), 0.75, CAPS[(i + 1) % 4], -0.15, i * 2.1), spots[i], null, true, true)
		_sway.append(big)
	prop("Undergrowth", func(k: PropKit) -> void:
		k.detail = 0.7
		for i in 18:
			var a := TAU * i / 18.0
			var p := Vector3(cos(a) * 12.2, 0, sin(a) * 10.6)
			if p.z > 8.0 and absf(p.x) < 4.0:
				continue
			Flora.fern(k, p, 1.0 + 0.25 * (i % 3), Color("#57B56C").darkened(0.05 * (i % 2)), 8, a)
			k.rock(0.3 + 0.1 * (i % 3), p + Vector3(0.9, 0.05, 0.5), Color("#9C988F"), Vector3(1.2, 0.7, 1), i, a), Vector3.ZERO, null, true, false)


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	particles(36, 5.0, Vector3(10, 1.4, 8), Vector3(0, 1.4, 0), Color(1.0, 0.95, 0.5, 1.0), 0.12, Vector3(0.15, 0.1, 0.0), 180.0, 1.5)
	particles(30, 7.0, Vector3(10, 1.0, 8), Vector3(0, 0.6, 0), Color(0.95, 0.75, 1.0, 0.6), 0.08, Vector3(0.1, 0.25, 0.05), 40.0, 1.0)


func _animate(_delta: float) -> void:
	for i in _glows.size():
		_glows[i].scale = Vector3.ONE * (1.0 + sin(_t * 3.0 + i * 1.7) * 0.05)
	for i in _sway.size():
		_sway[i].rotation.z = sin(_t * 0.8 + i * 1.3) * 0.014
