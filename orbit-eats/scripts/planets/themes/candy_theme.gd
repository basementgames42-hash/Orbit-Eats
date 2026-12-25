extends PlanetTheme
## Sugar Moon: a candy-land diner. Wafer walls topped with frosting and
## lollipops, a gingerbread arch with gumdrops at the gate, a candy-bar
## sign, giant lollipops and gumdrop trees, a sprinkle-donut fountain, and
## candy mountains outside under a pink sky. The chocolate river and jelly
## pads come from JellyRiver.

const WAFER := Color("#EFC26E")
const WAFER_DARK := Color("#CF9A48")
const FROST := Color("#FFF4F8")
const PINK := Color("#FF86AE")
const MINT := Color("#7FDDEB")
const LEMON := Color("#FFD35C")
const LILAC := Color("#C08BF0")
const LIME := Color("#A6DE72")
const GINGER := Color("#C98146")
const CHOC := Color("#6E4030")
const SWEETS: Array[Color] = [PINK, MINT, LEMON, LILAC, LIME]

var _lollies: Array[Node3D] = []


func _floor_mode() -> int:
	return 7


func _floor_colors() -> Array[Color]:
	return [Color("#F6BDD2"), Color("#EFD9E3"), Color("#FFB3C6"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	prop("Wafer", func(k: PropKit) -> void:
		k.rough = 0.85
		k.box(Vector3(length + 0.1, 1.2, 0.3), Vector3(0, 0.6, 0), WAFER_DARK, 0.04)
		var n := maxi(1, roundi(length / 0.52))
		for i in n:   # puffy wafer squares
			for row in 2:
				k.box(Vector3(length / n - 0.07, 0.47, 0.38), Vector3((i - (n - 1) * 0.5) * length / n, 0.3 + row * 0.54, 0), WAFER.lightened(0.05 * ((i + row) % 2)), 0.05)
		# Thick icing over the top, with drips and sprinkles.
		k.rough = 0.3
		k.box(Vector3(length + 0.2, 0.24, 0.56), Vector3(0, 1.22, 0), FROST, 0.11)
		var drips := maxi(1, roundi(length / 0.4))
		for i in drips:
			var x := (i - (drips - 1) * 0.5) * length / drips
			var tall := 0.16 + 0.26 * rng.randf()
			k.ball(0.13, Vector3(x, 1.17 - tall * 0.4, seen * 0.2), FROST, Vector3(1.0, tall / 0.13 * 0.62, 0.72))
		k.rough = 0.6
		for i in int(length * 3.0):
			k.ball(0.03, Vector3(rng.randf_range(-0.5, 0.5) * length, 1.345, rng.randf_range(-0.17, 0.17)), SWEETS[rng.randi() % 5], Vector3(2.4, 0.8, 1), 0.0, Vector3(0, rng.randf() * TAU, 0))
		var gums := maxi(1, roundi(length / 2.0))
		for i in gums + 1:
			SceneProps.gumdrop(k, Vector3(-length * 0.5 + length * float(i) / gums, 1.32, 0), 0.19, SWEETS[i % 5]), Vector3.ZERO, root, true, true)
	var pops := maxi(1, int(length / 4.0)) if seen > 0.0 else 0  # on the south side they'd stand in front of the tables
	for i in pops:
		var pop := prop("Lollipop", func(k: PropKit) -> void: SceneProps.lollipop(k, Vector3.ZERO, 0.36, SWEETS[i % 3], 0.0), Vector3(-length * 0.5 + (i + 0.5) * length / pops, 2.35, 0), root, false)
		_lollies.append(pop)
	prop("Sticks", func(k: PropKit) -> void:
		for i in pops:
			k.cyl(0.036, 0.036, 0.85, Vector3(-length * 0.5 + (i + 0.5) * length / pops, 1.7, 0), Color("#FFFFFF")), Vector3.ZERO, root, false)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "CandyArch"
	airlock.add_child(root)
	prop("Arch", func(k: PropKit) -> void:
		k.rough = 0.35
		var arch := PackedVector3Array([Vector3(-1.62, 0.1, 0), Vector3(-1.66, 0.9, 0), Vector3(-1.35, 1.62, 0), Vector3(-0.7, 2.02, 0), Vector3(0, 2.14, 0), Vector3(0.7, 2.02, 0), Vector3(1.35, 1.62, 0), Vector3(1.66, 0.9, 0), Vector3(1.62, 0.1, 0)])
		SceneProps.striped_tube(k, arch, 0.19, [Color("#F2385A"), Color("#FFFFFF")], 26)
		for s in [-1.0, 1.0]:
			SceneProps.gumdrop(k, Vector3(s * 1.64, 0, 0.02), 0.44, PINK if s < 0.0 else MINT)
			SceneProps.gumdrop(k, Vector3(s * 2.12, 0, 0.3), 0.28, LEMON if s < 0.0 else LILAC)
			SceneProps.gumdrop(k, Vector3(s * 1.36, 0, 0.42), 0.2, LIME)
		# A gingerbread plaque with icing round it.
		k.rough = 0.85
		k.plate(PropKit.rounded(Vector2(2.2, 0.52), 0.2), 0.12, Vector3(0, 1.74, 0.2), GINGER, 0.04)
		k.rough = 0.3
		var icing := PackedVector3Array()
		for v in PropKit.rounded(Vector2(2.06, 0.38), 0.15, 5):
			icing.append(Vector3(v.x, v.y + 1.74, 0.265))
		icing.append(icing[0])
		k.tube(icing, 0.026, FROST, 0.0, -1.0, true), Vector3.ZERO, root, false, true)
	label(root, "WELCOME", Vector3(0, 1.74, 0.27), Color("#FFFFFF"), Color("#A8325A"), 58)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "CandyBarSign"
	root.position = Vector3(0, 1.95, 0.0)  # above the menu boards, so it stays readable
	north.add_child(root)
	prop("ChocolateBar", func(k: PropKit) -> void:
		k.rough = 0.35
		for s in [-1.0, 1.0]:
			k.cane(0.13, 3.0, Vector3(s * 1.9, 0.4, -0.14), [Color("#F2385A"), Color("#FFFFFF")], 4.0)
		k.box(Vector3(6.3, 1.12, 0.2), Vector3(0, 2.3, 0), CHOC, 0.05)
		for s in [-1.0, 1.0]:   # chocolate squares peeping out of the wrapper
			for i in 4:
				k.box(Vector3(0.34, 0.46, 0.1), Vector3(s * (2.96 - 0.38 * (i / 2)), 2.055 + 0.49 * (i % 2), 0.12), CHOC.lightened(0.1), 0.045)
		k.box(Vector3(4.7, 1.2, 0.3), Vector3(0, 2.3, 0), Color("#EC4E86"), 0.06)
		for s in [-1.0, 1.0]:   # torn silver foil
			for i in 6:
				k.plate(_pts([-0.12, -0.1, 0.12, -0.1, 0.0, 0.14]), 0.31, Vector3(s * 2.4, 1.8 + i * 0.2, 0), Color("#E9EEF6"), 0.01, 0.0, Vector3(0, 0, -s * PI * 0.5))
		k.box(Vector3(4.5, 0.09, 0.32), Vector3(0, 1.84, 0), LEMON, 0.02)
		k.box(Vector3(4.5, 0.09, 0.32), Vector3(0, 2.76, 0), LEMON, 0.02), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.3, 0.17), Color("#FFFFFF"), Color("#C9184A"), 112, 0.0055)


func _architecture() -> void:
	var trees: Array[Vector3] = [Vector3(-9.0, 0, 6.6), Vector3(9.2, 0, 2.0), Vector3(-9.2, 0, -7.3)]
	for at in trees:
		obstacle_round(0.45, 1.5, at)
	prop("GumdropTrees", func(k: PropKit) -> void:
		for at in trees:
			_gumdrop_tree(k, at))
	_big_lolly(Vector3(12.2, 0, -5.6), PINK)
	_big_lolly(Vector3(-9.2, 0, 2.4), MINT)
	_outside()


func _gumdrop_tree(k: PropKit, at: Vector3) -> void:
	k.rough = 0.4
	k.cane(0.11, 1.5, at + Vector3(0, 0.75, 0), [Color("#FFFFFF"), PINK], 2.5)
	SceneProps.gumdrop(k, at, 0.3, LIME)
	for i in 6:
		var a := TAU * i / 6.0
		SceneProps.gumdrop(k, at + Vector3(cos(a) * 0.36, 1.32 + (i % 2) * 0.14, sin(a) * 0.36), 0.27, SWEETS[i % 5])
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		SceneProps.gumdrop(k, at + Vector3(cos(a) * 0.19, 1.68, sin(a) * 0.19), 0.24, SWEETS[(i + 2) % 5])
	SceneProps.gumdrop(k, at + Vector3(0, 1.95, 0), 0.22, PINK)


func _big_lolly(at: Vector3, color: Color) -> void:
	obstacle_round(0.3, 2.0, at)
	prop("Stick", func(k: PropKit) -> void:
		k.cyl(0.075, 0.075, 2.3, Vector3(0, 1.15, 0), Color("#FFFFFF"))
		SceneProps.gumdrop(k, Vector3.ZERO, 0.34, LEMON)
		for s in [-1.0, 1.0]:   # a ribbon bow
			k.ball(0.16, Vector3(s * 0.17, 1.72, 0.07), Color("#F2385A"), Vector3(1.2, 0.75, 0.5), 0.0, Vector3(0, 0, s * 0.35))
		k.ball(0.075, Vector3(0, 1.72, 0.1), Color("#C9184A")), at)
	_lollies.append(prop("Lollipop", func(k: PropKit) -> void: SceneProps.lollipop(k, Vector3.ZERO, 0.74, color, 0.0), at + Vector3(0, 2.75, 0)))


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	# Soft-serve mountains with cherries on top.
	prop("Mountains", func(k: PropKit) -> void:
		var creams: Array[Color] = [Color("#FFB3CF"), Color("#BDF0EE"), Color("#FFE9B8"), Color("#DCC2FA"), Color("#FFFFFF")]
		for i in 8:
			SceneProps.soft_serve(k, Vector3(-17.5 + i * 5.0, -0.5, -14.5 - rng.randf() * 3.0), rng.randf_range(2.3, 3.0), rng.randf_range(3.8, 5.4), creams[i % 5]), Vector3.ZERO, null, false, false)
	prop("SweetGarden", func(k: PropKit) -> void:
		# Doughnuts leaning on the sugar, candy-floss trees, stray sweets.
		SceneProps.donut(k, Vector3(-13.0, 1.35, 0.6), 1.45, PINK, Vector3(-0.35, 0.3, 0))
		SceneProps.donut(k, Vector3(13.2, 1.15, -3.4), 1.25, CHOC, Vector3(-0.35, -0.3, 0))
		for i in 5:
			var at: Vector3 = [Vector3(-13.4, 0, -6.6), Vector3(13.6, 0, 2.8), Vector3(-12.8, 0, 7.4), Vector3(12.8, 0, -8.8), Vector3(12.9, 0, 9.6)][i]
			k.cane(0.12, 1.9, at + Vector3(0, 0.95, 0), [Color("#FFFFFF"), SWEETS[i % 5]], 3.0)
			var floss: Color = [Color("#FFB3D6"), Color("#C4E9FF"), Color("#E6CCFF")][i % 3]
			k.rough = 1.0
			for j in 6:
				var a := TAU * j / 6.0
				k.rock(0.62, at + Vector3(cos(a) * 0.5, 2.1 + 0.16 * (j % 2), sin(a) * 0.5), floss.lightened(0.12 * (j % 2)), Vector3(1, 0.9, 1), j, a)
			k.rock(0.72, at + Vector3(0, 2.65, 0), floss.lightened(0.2), Vector3(1, 0.85, 1), i)
			k.rough = 0.4
		for i in 12:
			var at := Vector3([-11.6, 11.7][i % 2] + rng.randf_range(-0.5, 0.5), 0, -8.0 + i * 1.7)
			if i % 3 == 0:
				SceneProps.lollipop(k, at + Vector3(0, 0.95, 0), 0.34, SWEETS[i % 5], 0.95)
			else:
				SceneProps.gumdrop(k, at, rng.randf_range(0.22, 0.4), SWEETS[i % 5]))


func _fx() -> void:
	particles(30, 6.0, Vector3(10, 1.0, 8), Vector3(0, 2.5, 0), Color(1.0, 0.85, 0.95, 1.0), 0.08, Vector3(0, -0.25, 0), 30.0, 1.0)


func _animate(_delta: float) -> void:
	for i in _lollies.size():
		_lollies[i].rotation.z = _t * 0.6 * (1.0 if i % 2 == 0 else -1.0)
