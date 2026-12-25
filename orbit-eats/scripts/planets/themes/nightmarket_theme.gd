extends PlanetTheme
## Nebula Night Market (weekend event diner): a lantern-lit street market.
## Customers walk the whole cobbled street from the gate to the counter at
## the far (north) end; the food stalls face each other across the street
## and tables sit on mats in side alcoves. Little shops with tiled roofs and
## split curtains line the walls, lanterns sway on cords over the street,
## and a town with a pagoda glows behind it all.

const LANTERN := Color("#FF9A4D")
const LANTERN_PINK := Color("#FF6F9F")
const LANTERN_GOLD := Color("#FFCF5C")
const WOOD_DARK := Color("#5A3040")
const VERMILION := Color("#D93A3F")
const ROOF := Color("#3E6E8E")

## Shops along each wall, left to right as you look at it: [name, what is on
## its counter (FairProps.shop)]. No name = its sign would be hidden.
const SHOPS := {
	"North": [["RAMEN", 0], ["", 2], ["", 1], ["", 3], ["", 0], ["TEA", 1]],
	"West": [["UDON", 0], ["KITES", 4], ["BAO", 2], ["DANGO", 3], ["GYOZA", 2]],
	"East": [["MOCHI", 3], ["CURRY", 0], ["TOYS", 4], ["MATCHA", 1], ["BUNS", 2]],
}
const ACCENTS: Array[Color] = [Color("#E5484D"), Color("#2FA8A0"), Color("#8E5BD0"), Color("#F08A3C"), Color("#3F7FD6")]

var _strings: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _sky_lanterns: Array[Node3D] = []


func _floor_mode() -> int:
	return 5


func _floor_colors() -> Array[Color]:
	return [Color("#66587F"), Color("#7C6B93"), Color("#2C2238"), Color("#FF9E5E")]


# --- Shops and fences ------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var row: Array = SHOPS.get(str(body.name), [])
	if row.is_empty():
		_bamboo_fence(root, length)
		return
	var w := length / row.size()
	var north := body.name == "North"
	# The camera looks north, so side shops hang their signs across the wall.
	var facing := 0.0 if north else (PI * 0.5 if root.rotation.y < 0.0 else -PI * 0.5)
	var k := PropKit.new()
	for i in row.size():
		var x := -length * 0.5 + (i + 0.5) * w
		var accent := ACCENTS[(i * 2 + str(body.name).length()) % ACCENTS.size()]
		FairProps.shop(k, Vector3(x, 0, 0.0), w, accent, ROOF if i % 2 else Color("#7A4A72"), int(row[i][1]))
		var text := str(row[i][0])
		if text.is_empty():
			continue
		var at := Vector3(x, 2.72, 0.12) if north else Vector3(x, 2.68, 0.72)
		k.push(at, Vector3(0, facing, 0))
		k.rough = 0.5
		k.plate(PropKit.rounded(Vector2(1.34, 0.5), 0.12), 0.1, Vector3.ZERO, FairProps.GOLD, 0.03)
		k.plate(PropKit.rounded(Vector2(1.22, 0.38), 0.08), 0.05, Vector3(0, 0, 0.045), accent.darkened(0.45), 0.012)
		if north:
			for s: float in [-1.0, 1.0]:
				k.cyl(0.03, 0.03, 0.4, Vector3(s * 0.45, -0.36, -0.02), WOOD_DARK)
		else:   # on an arm from the wall
			k.tube(PackedVector3Array([Vector3(signf(facing) * 0.75, 0.3, 0), Vector3(signf(facing) * -0.5, 0.3, 0)]), 0.03, WOOD_DARK, 0.0, -1.0, true)
		k.pop()
		var l := label(root, text, at + Vector3(sin(facing), 0, cos(facing)) * 0.085, Color("#FFF3D0"), accent.darkened(0.6), 64, 0.0046)
		l.rotation.y = facing
	k.commit(root, "Shops", false, true)


## A low bamboo fence with lantern posts (the south side: nothing tall there).
func _bamboo_fence(root: Node3D, length: float) -> void:
	prop("Bamboo", func(k: PropKit) -> void:
		k.rough = 0.6
		var n := roundi(length / 0.2)
		for i in n:
			var x := -length * 0.5 + (i + 0.5) * length / n
			var h := 0.74 + 0.06 * ((i * 3) % 4)
			var tone := Color("#C9B25E") if i % 3 else Color("#B39A4C")
			k.cyl(0.075, 0.07, h, Vector3(x, h * 0.5, 0), tone, 0.0, Vector3.ZERO, 0.015, 8)
			k.cyl(0.084, 0.084, 0.035, Vector3(x, h * 0.62, 0), tone.darkened(0.18), 0.0, Vector3.ZERO, 0.01, 8)
		for y: float in [0.24, 0.6]:
			for z: float in [-0.09, 0.09]:
				k.tube(PackedVector3Array([Vector3(-length * 0.5, y, z), Vector3(length * 0.5, y, z)]), 0.04, Color("#8C6B3C"), 0.0, -1.0, true)
		for i in 4:
			var x := -length * 0.5 + 0.1 + (length - 0.2) * i / 3.0
			k.box(Vector3(0.2, 0.98, 0.24), Vector3(x, 0.49, 0), WOOD_DARK, 0.04)
			k.box(Vector3(0.26, 0.28, 0.26), Vector3(x, 1.12, 0), LANTERN_GOLD if i % 2 else LANTERN, 0.05, 0.55)
			k.box(Vector3(0.36, 0.08, 0.36), Vector3(x, 1.3, 0), WOOD_DARK, 0.03), Vector3.ZERO, root, false, true)


# --- Gate and sign ------------------------------------------------------------------

## A red gate, kept low so the queue behind it shows.
func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "MarketGate"
	airlock.add_child(root)
	prop("Gate", func(k: PropKit) -> void:
		k.rough = 0.45
		for s: float in [-1.0, 1.0]:
			k.lathe(_pts([0, 0, 0.3, 0, 0.3, 0.16, 0.2, 0.24, 0.16, 0.26, 0.14, 2.0, 0, 2.0]), Vector3(s * 1.66, 0, 0), VERMILION)
			k.lathe(_pts([0, 0, 0.31, 0, 0.31, 0.15, 0.21, 0.23, 0, 0.23]), Vector3(s * 1.66, 0, 0), WOOD_DARK)
			FairProps.lantern(k, Vector3(s * 1.24, 1.42, 0.12), 0.2, LANTERN if s < 0.0 else LANTERN_PINK, 0.55)
		k.box(Vector3(3.9, 0.17, 0.22), Vector3(0, 1.74, 0), VERMILION, 0.05)
		# The curved top beam.
		k.tube(PackedVector3Array([Vector3(-2.35, 2.2, 0), Vector3(-1.3, 2.05, 0), Vector3(0, 2.02, 0), Vector3(1.3, 2.05, 0), Vector3(2.35, 2.2, 0)]), 0.13, WOOD_DARK)
		k.tube(PackedVector3Array([Vector3(-2.25, 2.07, 0), Vector3(-1.3, 1.94, 0), Vector3(0, 1.91, 0), Vector3(1.3, 1.94, 0), Vector3(2.25, 2.07, 0)]), 0.08, VERMILION)
		k.plate(PropKit.rounded(Vector2(1.3, 0.46), 0.1), 0.1, Vector3(0, 1.86, 0.17), FairProps.GOLD, 0.03)
		k.plate(PropKit.rounded(Vector2(1.18, 0.34), 0.07), 0.05, Vector3(0, 1.86, 0.215), Color("#33203F"), 0.012), Vector3.ZERO, root, false, true)
	label(root, "OPEN", Vector3(0, 1.86, 0.255), Color("#FFE7AE"), VERMILION.darkened(0.5), 60, 0.005)
	return true


## The market's name over the back row of shops.
func _build_sign() -> void:
	var root := Node3D.new()
	root.name = "MarketSign"
	root.position = Vector3(0, 3.02, -7.95)
	add_child(root)
	prop("Board", func(k: PropKit) -> void:
		k.rough = 0.5
		for s: float in [-1.0, 1.0]:
			k.cyl(0.08, 0.08, 1.2, Vector3(s * 2.5, -0.6, -0.12), WOOD_DARK)
			FairProps.lantern(k, Vector3(s * 3.45, -0.16, 0.08), 0.26, LANTERN if s < 0.0 else LANTERN_PINK, 0.55)
			k.tube(PackedVector3Array([Vector3(s * 2.8, 0.42, 0), Vector3(s * 3.45, 0.42, 0.04), Vector3(s * 3.45, 0.14, 0.08)]), 0.03, WOOD_DARK)
		k.plate(PropKit.rounded(Vector2(6.0, 1.02), 0.16), 0.16, Vector3.ZERO, VERMILION, 0.05)
		k.plate(PropKit.rounded(Vector2(5.8, 0.82), 0.1), 0.06, Vector3(0, 0, 0.075), Color("#33203F"), 0.02)
		k.push(Vector3(0, 0, 0.112), Vector3(PI * 0.5, 0, 0))
		k.tube(PropKit.loop(Vector2(5.66, 0.68), 0.08), 0.022, LANTERN_GOLD, 1.0)
		k.pop()
		FairProps.tile_roof(k, Vector3(0, 0.82, -0.12), 6.3, 0.5, 0.26, ROOF), Vector3.ZERO, root, false, false)
	label(root, "NIGHT MARKET", Vector3(0, -0.01, 0.13), Color("#FFE7AE"), VERMILION.darkened(0.35), 104, 0.0054)


# --- Scenery ------------------------------------------------------------------------

func _architecture() -> void:
	_lantern_strings()
	_alcoves()
	_prize_stall()
	_outside()
	_floating_lanterns()


## Lanterns on cords across the street; each cord sways as one.
func _lantern_strings() -> void:
	var tones: Array[Color] = [LANTERN, LANTERN_PINK, LANTERN_GOLD]
	var zs := [-3.1, 1.0, 5.4]
	for j in zs.size():
		var pivot := prop("Lanterns%d" % j, func(k: PropKit) -> void:
			var order: Array[Color] = [tones[j % 3], tones[(j + 1) % 3], tones[(j + 2) % 3]]
			FairProps.lantern_string(k, Vector3(-9.9, 0, 0), Vector3(9.9, 0, 0), 0.5, order, 2.2, 0.17), Vector3(0, 3.7, float(zs[j])), null, false, false)
		_strings.append(pivot)
	for z: float in [-3.0, 3.8]:
		var l := OmniLight3D.new()
		l.light_color = Color("#FFB070")
		l.light_energy = 1.1
		l.omni_range = 7.0
		l.position = Vector3(0, 3.0, z)
		add_child(l)
		_lights.append(l)


## A straw mat under each table and a lantern post at its outer corner.
func _alcoves() -> void:
	prop("Alcoves", func(k: PropKit) -> void:
		for t in get_parent().get_node("Dining").get_children():
			if not (t is Node3D):
				continue
			var c := (t as Node3D).position
			k.rough = 0.95
			k.box(Vector3(3.1, 0.035, 2.7), c + Vector3(0, 0.02, 0), Color("#3F8068"), 0.012)
			for i in 2:
				k.box(Vector3(1.44, 0.035, 2.5), c + Vector3((i - 0.5) * 1.5, 0.028, 0), Color("#D9C68E") if i == 0 else Color("#CFBA7E"), 0.012)
			_lantern_post(k, c + Vector3(1.72 * signf(c.x), 0, -1.45), -signf(c.x), LANTERN), Vector3.ZERO, null, false, false)


## A post with a lantern hanging from its arm, which points towards `side` in x.
func _lantern_post(k: PropKit, at: Vector3, side: float, color: Color) -> void:
	k.rough = 0.6
	k.lathe(_pts([0, 0, 0.17, 0, 0.17, 0.07, 0.06, 0.13, 0.045, 1.72, 0, 1.72]), at, WOOD_DARK)
	k.tube(PackedVector3Array([at + Vector3(0, 1.66, 0), at + Vector3(0.2 * side, 1.82, 0), at + Vector3(0.36 * side, 1.72, 0)]), 0.03, WOOD_DARK)
	FairProps.lantern(k, at + Vector3(0.36 * side, 1.48, 0), 0.18, color, 0.55)


func _prize_stall() -> void:
	PrizeBooth.build(self, Vector3(4.6, 0, -6.9), Vector3(2.2, 2.2, 1.3), Vector3(0, 1.05, 0.34), Vector3(0, 3.24, 0.02),
			[Vector3(-1.0, 1.02, 0.68), Vector3(1.0, 1.02, 0.68)], Color("#33203F"), LANTERN_GOLD, func(k: PropKit) -> void:
		k.rough = 0.55
		k.box(Vector3(2.2, 0.96, 1.26), Vector3(0, 0.48, 0), VERMILION, 0.05)
		for i in 5:
			k.box(Vector3(0.34, 0.56, 0.05), Vector3((i - 2) * 0.42, 0.5, 0.63), VERMILION.lightened(0.16), 0.02)
			k.plate(PropKit.circle(0.1, 16), 0.03, Vector3((i - 2) * 0.42, 0.5, 0.665), FairProps.GOLD, 0.01)
		k.box(Vector3(2.4, 0.1, 1.46), Vector3(0, 1.0, 0), FairProps.WOOD.lightened(0.16), 0.035)
		k.box(Vector3(2.0, 1.1, 0.08), Vector3(0, 1.6, -0.54), Color("#6A4E72"), 0.02)
		for x: float in [-1.02, 1.02]:
			k.cyl(0.06, 0.06, 1.5, Vector3(x, 1.7, 0.5), WOOD_DARK)
			k.cyl(0.06, 0.06, 1.7, Vector3(x, 1.8, -0.5), WOOD_DARK)
			FairProps.lantern(k, Vector3(x * 1.16, 1.86, 0.62), 0.17, LANTERN if x < 0.0 else LANTERN_PINK, 0.55)
		k.push(Vector3(0, 2.86, -0.02))
		FairProps.tile_roof(k, Vector3.ZERO, 2.7, 0.76, 0.38, ROOF)
		k.pop())


## A town on the skyline, with a pagoda and trees between the houses.
func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	prop("Town", func(k: PropKit) -> void:
		var walls: Array[Color] = [Color("#54406B"), Color("#63476E"), Color("#4A4478")]
		var roofs: Array[Color] = [Color("#33557C"), Color("#7A3E57"), Color("#3C6A6E")]
		for i in 8:
			var x := -14.0 + i * 4.0
			if absf(x + 6.0) < 0.5:   # room for the pagoda
				continue
			var size := Vector3(3.2, rng.randf_range(3.1, 4.7), 2.6)
			FairProps.town_house(k, Vector3(x, 0, -12.6 - rng.randf() * 1.2), size, walls[i % 3], roofs[(i + 1) % 3], i % 2 == 0, rng)
		FairProps.pagoda(k, Vector3(-6.2, 0, -12.6), 0.92)
		for at: Vector3 in [Vector3(-12.2, 0, -7.4), Vector3(12.4, 0, -7.6), Vector3(-12.6, 0, 6.2), Vector3(12.6, 0, 6.6), Vector3(-9.0, 0, 11.4), Vector3(9.6, 0, 11.6)]:
			Flora.tree(k, at, 2.6, Color("#F29BC1") if rng.randf() < 0.6 else Color("#D97FB2"), rng.randf() * 3.0)
		for at: Vector3 in [Vector3(-2.7, 0, 9.4), Vector3(-7.2, 0, 9.6), Vector3(8.6, 0, 9.5)]:
			_lantern_post(k, at, -signf(at.x), LANTERN_PINK if at.x < 0.0 else LANTERN), Vector3.ZERO, null, false, true)


## Paper lanterns drifting up into the night behind the town.
func _floating_lanterns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 9:
		var tone := [LANTERN, LANTERN_GOLD, LANTERN_PINK][i % 3] as Color
		var mesh := PropKit.cached("sky_lantern" + tone.to_html(), func(k: PropKit) -> void:
			k.lathe(_pts([0, -0.34, 0.2, -0.34, 0.24, -0.2, 0.3, 0.12, 0.26, 0.3, 0.12, 0.38, 0, 0.39]), Vector3.ZERO, tone, 0.6, Vector3.ZERO, 14)
			k.torus(0.2, 0.02, Vector3(0, -0.34, 0), WOOD_DARK), false)
		var mi := PropKit.place(mesh, self, "SkyLantern%d" % i, false)
		mi.position = Vector3(-14.0 + i * 3.5 + rng.randf_range(-1.0, 1.0), rng.randf_range(1.0, 8.0), rng.randf_range(-19.0, -15.0))
		_sky_lanterns.append(mi)


func _fx() -> void:
	particles(20, 7.0, Vector3(10, 1.0, 8), Vector3(0, 2.0, 0), Color(1.0, 0.72, 0.42, 0.85), 0.07, Vector3(0.05, 0.2, 0.0), 40.0, 1.0)


func _animate(delta: float) -> void:
	for i in _strings.size():
		_strings[i].rotation.x = sin(_t * 0.9 + i * 1.7) * 0.05
	for i in _lights.size():
		_lights[i].light_energy = 1.1 + sin(_t * 3.0 + i * 2.0) * 0.08
	for i in _sky_lanterns.size():
		var s := _sky_lanterns[i]
		s.position.y += delta * (0.16 + 0.03 * (i % 3))
		s.position.x += sin(_t * 0.4 + i) * delta * 0.12
		if s.position.y > 9.0:
			s.position.y = 0.0
		s.scale = Vector3.ONE * smoothstep(0.0, 1.5, s.position.y) * (1.0 - smoothstep(8.0, 9.0, s.position.y)) + Vector3.ONE * 0.001
