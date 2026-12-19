extends PlanetTheme
## Sugar Moon: a candy-land diner. Wafer walls topped with frosting and
## lollipops, a gingerbread arch with gumdrops at the gate, a candy-bar
## sign, giant lollipops and gumdrop trees, a sprinkle-donut fountain, and
## candy mountains outside under a pink sky. The chocolate river and jelly
## pads come from JellyRiver.

const WAFER := Color("#E9C46A")
const FROST := Color("#FFF1F5")
const PINK := Color("#FF8FAB")
const MINT := Color("#9BF6FF")

var _lollies: Array[Node3D] = []
var _donut: Node3D


func _floor_mode() -> int:
	return 7


func _floor_colors() -> Array[Color]:
	return [Color("#FFD6E5"), Color("#FFF0F6"), Color("#FFB3C6"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	box(root, Vector3(length, 1.3, 0.35), Vector3(0, 0.65, -0.1), mat(WAFER))
	# Wafer grid lines.
	var n := int(length / 0.4)
	for i in n:
		box(root, Vector3(0.03, 1.3, 0.02), Vector3(-length * 0.5 + i * 0.4, 0.65, 0.08), mat(Color("#C9A04A")), 0.0, false)
	box(root, Vector3(length, 0.03, 0.02), Vector3(0, 0.65, 0.08), mat(Color("#C9A04A")), 0.0, false)
	# Frosting blobs along the top.
	var b := int(length / 0.45)
	for i in b:
		ball(root, 0.24, Vector3(-length * 0.5 + (i + 0.5) * length / b, 1.35, -0.05), mat(FROST if i % 4 else PINK, 0.1, 0.3), Vector3(1, 0.7, 1), false)
	# Lollipops every few metres.
	var l := maxi(1, int(length / 4.0))
	for i in l:
		var x := -length * 0.5 + (i + 0.5) * length / l
		cyl(root, 0.04, 0.04, 1.3, Vector3(x, 2.0, 0.0), mat(Color("#FFFFFF")), 8, false)
		var pop := Node3D.new()
		pop.position = Vector3(x, 2.75, 0.0)
		root.add_child(pop)
		cyl(pop, 0.34, 0.34, 0.08, Vector3.ZERO, mat([PINK, MINT, Color("#FFD166")][i % 3], 0.3, 0.3), 20, false).rotation.x = PI * 0.5
		ring(pop, 0.12, 0.2, Vector3(0, 0, 0.05), mat(FROST)).rotation.x = PI * 0.5
		_lollies.append(pop)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "GingerArch"
	airlock.add_child(root)
	var ginger := mat(Color("#B5703A"))
	for x in [-1.6, 1.6]:
		box(root, Vector3(0.45, 2.7, 0.45), Vector3(x, 1.35, 0), ginger)
		for k in 4:
			box(root, Vector3(0.47, 0.06, 0.47), Vector3(x, 0.5 + k * 0.6, 0), mat(FROST), 0.0, false)
		ball(root, 0.3, Vector3(x, 2.9, 0), mat(PINK, 0.3, 0.3), Vector3(1, 0.8, 1))
	for k in 9:
		var a := PI * k / 8.0
		ball(root, 0.24, Vector3(cos(a) * 1.6, 2.7 + sin(a) * 0.7, 0), mat(Color("#B5703A")), Vector3.ONE)
		ball(root, 0.1, Vector3(cos(a) * 1.6, 2.7 + sin(a) * 0.7, 0.22), mat([PINK, MINT, Color("#FFD166"), Color("#B5E48C")][k % 4], 0.4), Vector3.ONE, false)
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "CandyBarSign"
	root.position = Vector3(0, 0, 0.35)
	north.add_child(root)
	box(root, Vector3(5.0, 1.0, 0.24), Vector3(0, 2.3, 0), mat(Color("#6B3E2E")))
	box(root, Vector3(3.6, 1.04, 0.26), Vector3(-0.2, 2.3, 0), mat(PINK))
	label(root, "SUGAR MOON", Vector3(-0.2, 2.3, 0.14), Color("#FFFFFF"), Color("#C9184A"), 104, 0.0055)
	for x in [1.75, 2.2]:
		for y in [2.08, 2.52]:
			box(root, Vector3(0.36, 0.36, 0.1), Vector3(x, y, 0.14), mat(Color("#7F4F24")), 0.0, false)
	ball(root, 0.22, Vector3(-2.9, 2.3, 0.1), mat(MINT, 0.5, 0.3))
	ball(root, 0.22, Vector3(2.9, 2.3, 0.1), mat(Color("#FFD166"), 0.5, 0.3))


func _architecture() -> void:
	for p in [Vector3(-9.0, 0, 6.6), Vector3(9.2, 0, 2.0), Vector3(-9.2, 0, -7.3)]:
		_gumdrop_tree(p)
	_big_lolly(Vector3(9.1, 0, -7.2), PINK)
	_big_lolly(Vector3(-9.2, 0, 2.4), MINT)
	_outside()


func _gumdrop_tree(pos: Vector3) -> void:
	obstacle_round(0.45, 1.5, pos)
	cyl(self, 0.12, 0.16, 1.4, pos + Vector3(0, 0.7, 0), mat(Color("#FFFFFF")), 10)
	for k in 5:
		var a := TAU * k / 5.0
		ball(self, 0.32, pos + Vector3(cos(a) * 0.35, 1.6 + (k % 2) * 0.25, sin(a) * 0.35), mat([PINK, MINT, Color("#FFD166"), Color("#B5E48C"), Color("#C77DFF")][k], 0.25, 0.3), Vector3(1, 0.85, 1))


func _big_lolly(pos: Vector3, c: Color) -> void:
	obstacle_round(0.3, 2.0, pos)
	cyl(self, 0.08, 0.08, 2.6, pos + Vector3(0, 1.3, 0), mat(Color("#FFFFFF")), 10)
	var pop := Node3D.new()
	pop.position = pos + Vector3(0, 2.9, 0)
	add_child(pop)
	cyl(pop, 0.75, 0.75, 0.16, Vector3.ZERO, mat(c, 0.3, 0.3), 24).rotation.x = PI * 0.5
	for r in [0.25, 0.5]:
		ring(pop, r, r + 0.1, Vector3(0, 0, 0.09), mat(FROST)).rotation.x = PI * 0.5
	_lollies.append(pop)


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 9:
		var p := Vector3(-16.0 + i * 4.0, 0, -13.0 - rng.randf() * 3.0)
		var h := rng.randf_range(3.0, 6.5)
		var c: Color = [PINK, MINT, Color("#FFD166"), Color("#C77DFF")][i % 4]
		cyl(self, 0.05, rng.randf_range(2.0, 3.2), h, p + Vector3(0, h * 0.5, 0), mat(c.lightened(0.15)), 16)
		ball(self, 0.5, p + Vector3(0, h, 0), mat(FROST), Vector3(1.6, 0.6, 1.6), false)
	# A huge sprinkle donut out by the gate.
	_donut = Node3D.new()
	_donut.position = Vector3(-6.0, 1.6, 12.5)
	add_child(_donut)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.7
	tm.outer_radius = 1.6
	var d := MeshInstance3D.new()
	d.mesh = tm
	d.material_override = mat(Color("#D4A373"))
	d.rotation.x = PI * 0.5
	_donut.add_child(d)
	var ic := MeshInstance3D.new()
	var tm2 := TorusMesh.new()
	tm2.inner_radius = 0.75
	tm2.outer_radius = 1.55
	ic.mesh = tm2
	ic.material_override = mat(PINK, 0.2, 0.3)
	ic.rotation.x = PI * 0.5
	ic.position.z = 0.12
	ic.scale = Vector3(1, 0.6, 1)
	_donut.add_child(ic)


func _fx() -> void:
	particles(30, 6.0, Vector3(10, 1.0, 8), Vector3(0, 2.5, 0), Color(1.0, 0.85, 0.95, 1.0), 0.05, Vector3(0, -0.25, 0), 30.0, 1.5)


func _animate(_delta: float) -> void:
	for i in _lollies.size():
		_lollies[i].rotation.z += 0.01 * (1 if i % 2 == 0 else -1)
	if _donut:
		_donut.rotation.y += 0.005
