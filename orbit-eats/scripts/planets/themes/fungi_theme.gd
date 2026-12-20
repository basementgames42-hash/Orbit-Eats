extends PlanetTheme
## Fungi Grove: a diner in a mossy forest hollow at dusk. Flowering hedges
## instead of walls, a branch-and-vine arch with lanterns at the entrance, a
## carved sign on a mushroom stalk, the Elder Stump (a huge cut stump with a
## fairy door) in the middle, stepping stones, flower rings under the
## tables, giant glowing mushrooms and trees all round, fireflies and
## drifting spores.

const HEDGE := Color("#3F7D4E")
const HEDGE_LIGHT := Color("#559A5F")
const BARK := Color("#6C584C")
const BARK_DARK := Color("#4A3B32")
const STUMP := Vector3(-2.6, 0, -2.0)

var _glow_caps: Array[MeshInstance3D] = []
var _lanterns: Array[OmniLight3D] = []
var _sway: Array[Node3D] = []


func _floor_mode() -> int:
	return 3


func _floor_colors() -> Array[Color]:
	return [Color("#4F8D4F"), Color("#68A35E"), Color("#4A3A2E"), Color.WHITE]


# --- Hedges -------------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	var n := maxi(2, int(length / 0.55))
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		var r := rng.randf_range(0.5, 0.68)
		ball(root, r, Vector3(x, r * 0.95, rng.randf_range(-0.08, 0.08)), mat(HEDGE if i % 3 else HEDGE_LIGHT), Vector3(1.1, 1.05, 0.9))
		if rng.randf() < 0.35:
			var fc: Color = [Color("#FF7EB6"), Color("#FFF4E0"), Color("#FFD166"), Color("#C77DFF")][rng.randi() % 4]
			ball(root, 0.09, Vector3(x + rng.randf_range(-0.3, 0.3), rng.randf_range(0.6, 1.2), 0.5), mat(fc, 0.3), Vector3.ONE, false)
	# Wooden posts with hanging lanterns now and then.
	var posts := maxi(1, roundi(length / 4.0))
	for i in posts + 1:
		var x := -length * 0.5 + length * float(i) / posts
		cyl(root, 0.1, 0.13, 1.9, Vector3(x, 0.95, 0.05), mat(BARK_DARK), 8)
		if i % 2 == 1:
			_hang_lantern(root, Vector3(x, 1.85, 0.3))


func _hang_lantern(parent: Node3D, pos: Vector3) -> void:
	box(parent, Vector3(0.05, 0.05, 0.35), pos + Vector3(0, 0.05, -0.15), mat(BARK_DARK), 0.0, false)
	var glow := ball(parent, 0.13, pos + Vector3(0, -0.15, 0), mat(Color("#FFE38A"), 2.4), Vector3(1, 1.2, 1), false)
	cyl(parent, 0.04, 0.12, 0.1, glow.position + Vector3(0, 0.17, 0), mat(Color("#E36397")), 8, false)
	if _lanterns.size() < 5:
		var l := OmniLight3D.new()
		l.light_color = Color("#FFD27A")
		l.light_energy = 0.7
		l.omni_range = 4.0
		l.position = glow.position
		parent.add_child(l)
		_lanterns.append(l)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "BranchArch"
	airlock.add_child(root)
	# Two gnarled trunks bending into an arch.
	for side in [-1.0, 1.0]:
		for k in 6:
			var t := float(k) / 5.0
			var a := t * PI * 0.5
			var x: float = side * (1.5 - (1.0 - cos(a)) * 1.5 * 0.55)
			var y := sin(a) * 2.6
			var seg := cyl(root, 0.16 - t * 0.04, 0.2 - t * 0.04, 0.62, Vector3(x, y + 0.2, 0), mat(BARK), 8)
			seg.rotation.z = side * a * 0.75
		ball(root, 0.35, Vector3(side * 1.55, 0.2, 0), mat(Color("#B5E48C")), Vector3(1.2, 0.5, 1.0), false)
	# Leaves and glowing flowers along the arch, lanterns hanging under it.
	for k in 11:
		var a := PI * float(k) / 10.0
		var p := Vector3(cos(a) * 1.3, 2.25 + sin(a) * 0.65, 0.05)
		ball(root, 0.22, p, mat(HEDGE_LIGHT if k % 2 else HEDGE), Vector3(1.2, 0.8, 0.8), false)
		if k % 3 == 1:
			ball(root, 0.08, p + Vector3(0, 0, 0.2), mat(Color("#FF7EB6"), 1.5), Vector3.ONE, false)
	for x in [-0.7, 0.7]:
		_hang_lantern(root, Vector3(x, 2.5, 0.0))
	for side in [-1.0, 1.0]:
		var sh := _shroom(root, Vector3(side * 2.0, 0, 0.5), 0.5, Color("#E36397"), true)
		sh.scale = Vector3.ONE * 0.8
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "CarvedSign"
	root.position = Vector3(0, 0.9, 0.3)  # above the stalls, so it stays readable
	north.add_child(root)
	_shroom(root, Vector3(-2.7, 0, 0), 0.9, Color("#E36397"), true)
	_shroom(root, Vector3(2.7, 0, 0), 0.75, Color("#F4A261"), true)
	var board := box(root, Vector3(4.4, 0.9, 0.16), Vector3(0, 2.05, 0), mat(Color("#8D6E57")))
	board.rotation.z = 0.02
	box(root, Vector3(4.6, 0.1, 0.2), Vector3(0, 2.55, 0), mat(BARK_DARK))
	label(root, "ORBIT EATS", Vector3(0, 2.05, 0.09), Color("#FFF4E0"), Color("#3F2A1E"), 100, 0.0052)
	for x in [-1.9, 1.9]:
		ball(root, 0.16, Vector3(x, 2.62, 0.05), mat(HEDGE_LIGHT), Vector3(1.4, 0.7, 1.0), false)


## A mushroom: stalk and spotted cap (optionally glowing).
func _shroom(parent: Node3D, pos: Vector3, s: float, cap: Color, glow: bool) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	cyl(n, s * 0.22, s * 0.3, s * 2.2, Vector3(0, s * 1.1, 0), mat(Color("#FFF4E0")), 12)
	var c := ball(n, s, Vector3(0, s * 2.15, 0), mat(cap, 0.9 if glow else 0.0, 0.6), Vector3(1.0, 0.62, 1.0))
	if glow:
		_glow_caps.append(c)
	for k in 6:
		var a := TAU * k / 6.0
		ball(n, s * 0.14, Vector3(cos(a) * s * 0.62, s * 2.4, sin(a) * s * 0.62), mat(Color("#FFFDF5"), 0.5), Vector3(1, 0.5, 1), false)
	ball(n, s * 0.16, Vector3(0, s * 2.62, 0), mat(Color("#FFFDF5"), 0.5), Vector3(1, 0.5, 1), false)
	return n


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_stump()
	_stepping_stones()
	_flower_rings()
	_outside()
	_kitchen_logs()


## The Elder Stump: a huge cut stump with rings, moss, mushrooms and a
## little round fairy door.
func _stump() -> void:
	obstacle_round(1.45, 1.6, STUMP)
	var root := Node3D.new()
	root.name = "ElderStump"
	root.position = STUMP
	add_child(root)
	cyl(root, 1.3, 1.45, 1.5, Vector3(0, 0.75, 0), mat(BARK), 18)
	cyl(root, 1.28, 1.28, 0.04, Vector3(0, 1.51, 0), mat(Color("#D9B48F")), 18, false)
	for r in [0.35, 0.7, 1.0]:
		ring(root, r - 0.03, r, Vector3(0, 1.53, 0), mat(Color("#B88A60"))).scale = Vector3(1, 0.2, 1)
	# Roots.
	for k in 6:
		var a := TAU * k / 6.0 + 0.2
		var root_seg := cyl(root, 0.14, 0.28, 1.1, Vector3(cos(a) * 1.55, 0.22, sin(a) * 1.55), mat(BARK_DARK), 8)
		root_seg.rotation = Vector3(sin(a) * 1.1, 0, -cos(a) * 1.1)
	# Moss drapes and mushrooms on the side.
	for k in 5:
		var a := TAU * k / 5.0
		ball(root, 0.32, Vector3(cos(a) * 1.3, 1.35, sin(a) * 1.3), mat(HEDGE_LIGHT), Vector3(1.2, 0.45, 0.6), false).rotation.y = -a
	_shroom(root, Vector3(0.5, 1.5, -0.3), 0.32, Color("#E36397"), true)
	_shroom(root, Vector3(-0.4, 1.5, 0.45), 0.22, Color("#F4A261"), true)
	_shroom(root, Vector3(1.25, 0.6, 0.6), 0.18, Color("#C77DFF"), true).rotation.z = -0.9
	# Fairy door facing the counter.
	var door := Node3D.new()
	door.position = Vector3(0.3, 0, 1.42)
	door.rotation.y = 0.2
	root.add_child(door)
	cyl(door, 0.32, 0.32, 0.06, Vector3(0, 0.45, 0), mat(Color("#C1440E")), 16, false).rotation.x = PI * 0.5
	ball(door, 0.04, Vector3(0.18, 0.42, 0.05), mat(Color("#FFD166"), 1.0), Vector3.ONE, false)
	var win := ball(door, 0.08, Vector3(0.0, 1.0, -0.02), mat(Color("#FFE38A"), 2.0), Vector3(1, 1, 0.3), false)
	win.name = "Window"


func _stepping_stones() -> void:
	var path := [Vector3(0, 0, 7.4), Vector3(0.4, 0, 6.5), Vector3(-0.3, 0, 5.7), Vector3(1.9, 0, 2.6), Vector3(1.4, 0, 1.6),
		Vector3(0.6, 0, 0.6), Vector3(-0.2, 0, -0.4), Vector3(-0.9, 0, -4.2), Vector3(-1.6, 0, -5.0), Vector3(-4.6, 0, -4.4),
		Vector3(-5.8, 0, -3.6), Vector3(-6.6, 0, -1.2), Vector3(-6.7, 0, 0.6), Vector3(2.6, 0, -1.0), Vector3(3.4, 0, -3.8)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for p in path:
		var r := rng.randf_range(0.3, 0.42)
		cyl(self, r, r + 0.04, 0.05, p + Vector3(0, 0.02, 0), mat(Color("#A8A29A").darkened(rng.randf() * 0.15)), 9, false).rotation.y = rng.randf() * TAU


## Rings of flowers and tiny mushrooms under the tables.
func _flower_rings() -> void:
	var cols := [Color("#FF7EB6"), Color("#FFF4E0"), Color("#FFD166"), Color("#C77DFF")]
	var i := 0
	for t in get_parent().get_node("Dining").get_children():
		if not (t is Node3D):
			continue
		var c := (t as Node3D).position
		var patch := cyl(self, 1.9, 1.9, 0.02, c + Vector3(0, 0.012, 0), mat(Color("#3F7A45")), 24, false)
		patch.name = "Clearing"
		for k in 14:
			var a := TAU * k / 14.0 + i
			ball(self, 0.08, c + Vector3(cos(a) * 1.85, 0.08, sin(a) * 1.85), mat(cols[(k + i) % 4], 0.25), Vector3.ONE, false)
		i += 1


## Hollow logs and mushroom clusters around the kitchen.
func _kitchen_logs() -> void:
	for p in [Vector3(-9.2, 0, -7.4), Vector3(-7.0, 0, -7.6), Vector3(-9.4, 0, 3.8), Vector3(-3.3, 0, -7.6)]:
		_shroom(self, p, 0.32, [Color("#E36397"), Color("#F4A261"), Color("#C77DFF")][int(absf(p.x)) % 3], true)
	var trunk := cyl(self, 0.38, 0.38, 2.2, Vector3(-9.2, 0.38, 5.2), mat(BARK), 12)
	trunk.rotation.x = PI * 0.5
	ring(self, 0.18, 0.36, Vector3(-9.2, 0.38, 6.3), mat(Color("#D9B48F"))).rotation.x = PI * 0.5


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# Giant mushrooms and round trees all round the hollow.
	var spots := [Vector3(-13.0, 0, -10.0), Vector3(-6.0, 0, -12.0), Vector3(3.0, 0, -12.5), Vector3(11.5, 0, -10.5),
		Vector3(-14.0, 0, -2.0), Vector3(14.0, 0, -3.0), Vector3(-13.5, 0, 6.0), Vector3(13.5, 0, 6.5), Vector3(-8.0, 0, 13.0), Vector3(8.5, 0, 12.5)]
	var caps := [Color("#E36397"), Color("#F4A261"), Color("#C77DFF"), Color("#FF5D8F")]
	for i in spots.size():
		if i % 3 == 1:
			var tree := Node3D.new()
			tree.position = spots[i]
			add_child(tree)
			cyl(tree, 0.4, 0.55, 3.0, Vector3(0, 1.5, 0), mat(BARK), 10)
			for k in 3:
				var leaves := ball(tree, rng.randf_range(1.6, 2.2), Vector3(rng.randf_range(-0.6, 0.6), 3.6 + k * 0.7, rng.randf_range(-0.6, 0.6)), mat(Color("#2D6A4F").lightened(k * 0.08)))
				_sway.append(leaves)
		else:
			_shroom(self, spots[i], rng.randf_range(1.6, 2.4), caps[i % 4], true)
	# Ferns.
	for i in 16:
		var a := TAU * i / 16.0
		var p := Vector3(cos(a) * 12.0, 0, sin(a) * 10.0)
		var fern := Node3D.new()
		fern.position = p
		add_child(fern)
		for k in 5:
			var leaf := box(fern, Vector3(0.18, 0.03, 1.0), Vector3(0, 0.3, 0.45), mat(Color("#52B788")), 0.0, false)
			leaf.rotation.x = -0.6
			var holder := Node3D.new()
			holder.rotation.y = TAU * k / 5.0
			fern.add_child(holder)
			leaf.reparent(holder)


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	particles(36, 5.0, Vector3(10, 1.4, 8), Vector3(0, 1.4, 0), Color(1.0, 0.95, 0.5, 1.0), 0.09, Vector3(0.15, 0.1, 0.0), 180.0, 4.0)
	particles(30, 7.0, Vector3(10, 1.0, 8), Vector3(0, 0.6, 0), Color(0.95, 0.75, 1.0, 0.6), 0.06, Vector3(0.1, 0.25, 0.05), 40.0, 1.0)


func _animate(_delta: float) -> void:
	for i in _glow_caps.size():
		var m := _glow_caps[i].material_override as StandardMaterial3D
		if m:
			pass  # shared palette materials: keep the glow steady
		_glow_caps[i].scale.y = 0.62 + sin(_t * 1.5 + i) * 0.015
	for i in _lanterns.size():
		_lanterns[i].light_energy = 0.65 + sin(_t * 5.0 + i * 1.7) * 0.08
	for i in _sway.size():
		_sway[i].position.x += sin(_t * 0.8 + i) * 0.0008
