extends EventTheme
## Nebula Night Market (weekend event diner): a lantern-lit street market.
## Customers walk the whole cobbled street from the gate to the counter at
## the far (north) end; the food stalls face each other across the street
## with striped cloth canopies; tables sit in little side alcoves. Shop
## fronts with glowing signs and noren curtains line the walls, paper
## lanterns hang on strings across the street, and a tall gate arch marks
## the entrance.

const LANTERN := Color("#FF8C42")
const LANTERN_PINK := Color("#FF5D8F")
const WOOD := Color("#6B3E2E")
const WOOD_DARK := Color("#3E2420")

var _lanterns: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []


func _floor_mode() -> int:
	return 5


func _floor_colors() -> Array[Color]:
	return [Color("#5A4E6E"), Color("#6E5F80"), Color("#241C30"), Color("#FF9E5E")]


# --- Shop fronts ------------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var shops := maxi(1, roundi(length / 3.2))
	var w := length / shops
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	var signs := ["RAMEN", "TEA", "MOCHI", "BAO", "GYOZA", "SODA", "SWEETS", "NOODLES"]
	var cols := [Color("#E63946"), Color("#2EC4B6"), Color("#7B2CBF"), Color("#F4A261"), Color("#3A86FF")]
	for i in shops:
		var x := -length * 0.5 + (i + 0.5) * w
		var c: Color = cols[rng.randi() % cols.size()]
		box(root, Vector3(w - 0.12, 2.4, 0.3), Vector3(x, 1.2, -0.1), mat(Color("#3B2F4A")))
		box(root, Vector3(w - 0.4, 1.3, 0.05), Vector3(x, 0.95, 0.07), mat(Color("#FFD9A0"), 1.2), 0.0, false)
		# Noren curtain: hanging cloth strips.
		for k in 4:
			box(root, Vector3((w - 0.5) / 4.0 - 0.04, 0.55, 0.03), Vector3(x - (w - 0.5) * 0.375 + k * (w - 0.5) / 4.0, 1.35, 0.11), mat(c), 0.0, false)
		box(root, Vector3(w - 0.12, 0.12, 0.6), Vector3(x, 2.45, 0.15), mat(WOOD_DARK), 0.0, false)
		var sign := box(root, Vector3(1.4, 0.45, 0.06), Vector3(x, 2.05, 0.2), mat(Color("#1B1424")), 0.0, false)
		sign.name = "ShopSign"
		label(root, signs[rng.randi() % signs.size()], Vector3(x, 2.05, 0.24), c.lightened(0.5), c.darkened(0.4), 64, 0.0055)
		if i % 2 == 0:
			_hanging_lantern(root, Vector3(x + w * 0.4, 2.3, 0.4), LANTERN if i % 4 == 0 else LANTERN_PINK)


func _paper_lantern(parent: Node3D, pos: Vector3, color: Color, s: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	ball(n, 0.2 * s, Vector3.ZERO, mat(color, 2.2), Vector3(1, 1.25, 1), false)
	cyl(n, 0.1 * s, 0.1 * s, 0.05, Vector3(0, 0.25 * s, 0), mat(WOOD_DARK), 8, false)
	cyl(n, 0.1 * s, 0.1 * s, 0.05, Vector3(0, -0.25 * s, 0), mat(WOOD_DARK), 8, false)
	box(n, Vector3(0.02, 0.18 * s, 0.02), Vector3(0, -0.35 * s, 0), mat(Color("#FFC93C")), 0.0, false)
	_lanterns.append(n)
	return n


func _hanging_lantern(parent: Node3D, pos: Vector3, color: Color) -> void:
	box(parent, Vector3(0.03, 0.3, 0.03), pos + Vector3(0, 0.15, 0), mat(WOOD_DARK), 0.0, false)
	_paper_lantern(parent, pos - Vector3(0, 0.2, 0), color)


# --- Gate and sign ------------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "MarketGate"
	airlock.add_child(root)
	var red := mat(Color("#C1121F"))
	for x in [-1.7, 1.7]:
		cyl(root, 0.18, 0.2, 3.6, Vector3(x, 1.8, 0), red, 12)
		cyl(root, 0.3, 0.3, 0.25, Vector3(x, 0.12, 0), mat(Color("#2B2238")), 12)
	box(root, Vector3(4.6, 0.25, 0.4), Vector3(0, 3.5, 0), red)
	var top := box(root, Vector3(5.4, 0.22, 0.6), Vector3(0, 3.95, 0), mat(WOOD_DARK))
	top.name = "Lintel"
	for x in [-2.6, 2.6]:
		box(root, Vector3(0.5, 0.18, 0.6), Vector3(x, 4.05, 0), mat(WOOD_DARK)).rotation.z = 0.25 * signf(x)
	box(root, Vector3(1.8, 0.6, 0.12), Vector3(0, 3.0, 0.15), mat(Color("#1B1424")))
	label(root, "NIGHT MARKET", Vector3(0, 3.0, 0.22), Color("#FFD166"), Color("#7A1E2C"), 60, 0.0055)
	for x in [-1.1, 1.1]:
		_paper_lantern(root, Vector3(x, 3.0, 0.1), LANTERN, 1.2)
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "MarketSign"
	root.position = Vector3(0, 0, 0.35)
	north.add_child(root)
	box(root, Vector3(5.2, 1.0, 0.16), Vector3(0, 3.0, 0), mat(Color("#1B1424")))
	label(root, "NEBULA NIGHT MARKET", Vector3(0, 3.0, 0.09), Color("#FFD166"), Color("#C1121F"), 84, 0.0055)
	for x in [-2.9, 2.9]:
		var banner := box(root, Vector3(0.6, 2.2, 0.05), Vector3(x, 2.3, 0.05), mat(Color("#C1121F")), 0.0, false)
		banner.name = "Banner"
		ball(root, 0.08, Vector3(x, 3.45, 0.06), mat(Color("#FFC93C"), 1.2), Vector3.ONE, false)


# --- Scenery ------------------------------------------------------------------------

func _architecture() -> void:
	_stall_canopies()
	_lantern_strings()
	_alcoves()
	_prize_stall()
	_outside()


## Striped cloth canopies over the food stalls.
func _stall_canopies() -> void:
	var cols := [[Color("#E63946"), Color("#F1FAEE")], [Color("#2EC4B6"), Color("#F1FAEE")], [Color("#7B2CBF"), Color("#FFD166")]]
	var i := 0
	for s in get_parent().get_node("Stations").get_children():
		var st := s as Node3D
		if st == null:
			continue
		var root := Node3D.new()
		root.name = "Canopy"
		st.add_child(root)
		var pair: Array = cols[i % cols.size()]
		for k in 6:
			var strip := box(root, Vector3(0.28, 0.05, 1.6), Vector3(-0.7 + k * 0.28, 2.75, -0.15), mat(pair[k % 2]), 0.0, false)
			strip.rotation.x = -0.25
		for x in [-0.85, 0.85]:
			cyl(root, 0.045, 0.045, 2.8, Vector3(x, 1.4, -0.85), mat(WOOD), 8, false)
			cyl(root, 0.045, 0.045, 2.6, Vector3(x, 1.3, 0.55), mat(WOOD), 8, false)
		_paper_lantern(root, Vector3(0.85, 2.3, -0.9), LANTERN)
		i += 1


## Lantern strings zig-zag across the street.
func _lantern_strings() -> void:
	var zs := [-3.0, 0.4, 3.8, 6.6]
	for j in zs.size():
		var z: float = zs[j]
		var n := 7
		for k in n:
			var f := (k + 0.5) / n
			var x := lerpf(-9.6, 9.6, f)
			var sag := sin(f * PI) * 0.55
			_paper_lantern(self, Vector3(x, 3.6 - sag, z + (0.6 if k % 2 else -0.6) * (1 if j % 2 else -1)), [LANTERN, LANTERN_PINK, Color("#FFD166")][(j + k) % 3], 0.9)
	for z in [-3.0, 3.8]:
		var l := OmniLight3D.new()
		l.light_color = Color("#FFB070")
		l.light_energy = 1.2
		l.omni_range = 7.0
		l.position = Vector3(0, 3.0, z)
		add_child(l)
		_lights.append(l)


## Tatami mats and little lantern posts in the table alcoves.
func _alcoves() -> void:
	for t in get_parent().get_node("Dining").get_children():
		if not (t is Node3D):
			continue
		var c := (t as Node3D).position
		box(self, Vector3(3.0, 0.03, 3.0), c + Vector3(0, 0.015, 0), mat(Color("#C9B37E")), 0.0, false)
		box(self, Vector3(3.1, 0.035, 0.08), c + Vector3(0, 0.02, 1.5), mat(Color("#2D6A4F")), 0.0, false)
		box(self, Vector3(3.1, 0.035, 0.08), c + Vector3(0, 0.02, -1.5), mat(Color("#2D6A4F")), 0.0, false)
		var post := Node3D.new()
		post.position = c + Vector3(1.5 * signf(c.x), 0, -1.5)
		add_child(post)
		cyl(post, 0.06, 0.08, 1.6, Vector3(0, 0.8, 0), mat(WOOD_DARK), 8)
		_paper_lantern(post, Vector3(0, 1.75, 0), LANTERN, 0.8)


func _prize_stall() -> void:
	prize_booth(Vector3(4.6, 0, -6.9), 0.0, Vector3(2.2, 2.2, 1.3), Vector3(0, 1.4, 0.1), func(b: Node3D) -> void:
		box(b, Vector3(2.2, 1.15, 1.3), Vector3(0, 0.58, 0), mat(Color("#C1121F")))
		box(b, Vector3(2.4, 0.1, 1.5), Vector3(0, 1.18, 0), mat(Color("#FFC93C"), 0.3))
		for x in [-1.0, 1.0]:
			cyl(b, 0.06, 0.06, 1.6, Vector3(x, 2.0, -0.5), mat(WOOD), 8)
		var roof := box(b, Vector3(2.8, 0.16, 1.7), Vector3(0, 2.85, 0), mat(WOOD_DARK))
		roof.name = "Roof"
		for x in [-1.35, 1.35]:
			box(b, Vector3(0.4, 0.14, 1.7), Vector3(x, 2.95, 0), mat(WOOD_DARK)).rotation.z = 0.35 * signf(x)
		label(b, "PRIZES", Vector3(0, 3.25, 0.6), Color("#FFD166"), Color("#7A1E2C"), 80, 0.006)
		marquee(b, Vector3(-1.0, 1.25, 0.67), Vector3(1.0, 1.25, 0.67), 8, Color("#FFC93C"))
		_paper_lantern(b, Vector3(-1.0, 2.5, 0.6), LANTERN)
		_paper_lantern(b, Vector3(1.0, 2.5, 0.6), LANTERN_PINK))


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Rooftops and a pagoda tower on the skyline, windows lit.
	for i in 9:
		var x := -16.0 + i * 4.0
		var h := rng.randf_range(4.0, 7.5)
		var bld := Node3D.new()
		bld.position = Vector3(x, 0, -13.0 - rng.randf() * 2.0)
		add_child(bld)
		box(bld, Vector3(3.4, h, 3.0), Vector3(0, h * 0.5, 0), mat(Color("#2B2238")))
		box(bld, Vector3(4.0, 0.25, 3.6), Vector3(0, h + 0.1, 0), mat(Color("#3E2420")))
		for r in int(h / 1.4):
			for cidx in 3:
				if rng.randf() < 0.55:
					box(bld, Vector3(0.45, 0.5, 0.05), Vector3(-1.0 + cidx, 1.0 + r * 1.3, 1.52), mat(Color("#FFD9A0"), 1.6), 0.0, false)
	var pagoda := Node3D.new()
	pagoda.position = Vector3(-11.0, 0, -9.5)
	add_child(pagoda)
	for k in 4:
		var w := 2.8 - k * 0.5
		box(pagoda, Vector3(w, 1.2, w), Vector3(0, 0.6 + k * 1.6, 0), mat(Color("#C1121F")))
		box(pagoda, Vector3(w + 1.0, 0.18, w + 1.0), Vector3(0, 1.3 + k * 1.6, 0), mat(WOOD_DARK))
	cyl(pagoda, 0.03, 0.08, 1.4, Vector3(0, 7.4, 0), mat(Color("#FFC93C"), 1.0), 8)


func _fx() -> void:
	particles(26, 7.0, Vector3(10, 1.0, 8), Vector3(0, 2.0, 0), Color(1.0, 0.7, 0.4, 0.9), 0.05, Vector3(0.05, 0.2, 0.0), 40.0, 3.0)


func _event_animate(_delta: float) -> void:
	for i in _lanterns.size():
		_lanterns[i].rotation.z = sin(_t * 1.3 + i * 0.7) * 0.08
	for i in _lights.size():
		_lights[i].light_energy = 1.15 + sin(_t * 4.0 + i * 2.0) * 0.1
