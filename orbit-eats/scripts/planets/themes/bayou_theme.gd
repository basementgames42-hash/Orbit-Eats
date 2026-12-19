extends PlanetTheme
## Gloop Bayou: a swamp shack diner at dusk. Weathered plank floor, a
## low rail of driftwood posts and rope with hanging jar lanterns, a rickety
## porch gate with a tin roof, a hand-painted plank sign, cypress trees with
## hanging moss all round, murky water outside, fireflies and mist. The pond
## and its frogs come from FrogPond.

const WOOD := Color("#8D6E57")
const WOOD_DARK := Color("#5C4033")
const MOSS := Color("#A3B18A")
const SWAMP := Color("#3A5A40")

var _jars: Array[OmniLight3D] = []
var _moss: Array[Node3D] = []


func _floor_mode() -> int:
	return 8


func _floor_colors() -> Array[Color]:
	return [Color("#8D6E57"), Color("#A08467"), Color("#3B2A20"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	var n := maxi(2, int(length / 1.3))
	for i in n + 1:
		var x := -length * 0.5 + length * float(i) / n
		var h := rng.randf_range(1.1, 1.45)
		cyl(root, 0.1, 0.13, h, Vector3(x, h * 0.5, 0), mat(WOOD_DARK), 7)
	for y in [0.45, 0.95]:
		var rope := cyl(root, 0.03, 0.03, length, Vector3(0, y, 0.05), mat(Color("#C9B79C")), 6, false)
		rope.rotation.z = PI * 0.5
	# Planks leaning on the rail here and there, and jar lanterns.
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		if rng.randf() < 0.4:
			var pl := box(root, Vector3(0.25, 1.1, 0.05), Vector3(x, 0.5, -0.1), mat(WOOD), 0.0, false)
			pl.rotation.z = rng.randf_range(-0.2, 0.2)
		if i % 2 == 0:
			var jar := ball(root, 0.1, Vector3(x, 1.05, 0.15), mat(Color("#FFE066"), 2.2), Vector3(1, 1.3, 1), false)
			jar.name = "Jar"
			if _jars.size() < 6:
				var l := OmniLight3D.new()
				l.light_color = Color("#FFD166")
				l.light_energy = 0.6
				l.omni_range = 3.5
				l.position = jar.position
				root.add_child(l)
				_jars.append(l)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "PorchGate"
	airlock.add_child(root)
	# Low porch posts and a hanging sign (no roof, so it doesn't block the view).
	for x in [-1.6, 1.6]:
		cyl(root, 0.12, 0.15, 1.6, Vector3(x, 0.8, 0), mat(WOOD_DARK), 8)
		ball(root, 0.12, Vector3(x, 1.65, 0), mat(Color("#FFD166"), 2.0))
	box(root, Vector3(3.4, 0.1, 0.12), Vector3(0, 1.55, 0), mat(WOOD_DARK))
	var plank := box(root, Vector3(1.8, 0.36, 0.06), Vector3(0, 1.25, 0.1), mat(WOOD))
	plank.rotation.z = -0.04
	label(root, "COME ON IN", Vector3(0, 1.25, 0.14), Color("#F1FAEE"), Color("#3B2A20"), 50, 0.0055).rotation.z = -0.04
	_hang_moss(root, Vector3(-1.3, 1.55, 0.1), 3)
	_hang_moss(root, Vector3(1.2, 1.55, 0.1), 2)
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "PlankSign"
	root.position = Vector3(0, 0, 0.3)
	north.add_child(root)
	for x in [-2.1, 2.1]:
		cyl(root, 0.09, 0.11, 2.8, Vector3(x, 1.4, 0), mat(WOOD_DARK), 7)
	for k in 3:
		var b := box(root, Vector3(4.6, 0.36, 0.08), Vector3(0, 2.05 + k * 0.37, 0.05), mat(WOOD if k % 2 else Color("#A08467")))
		b.rotation.z = (k - 1) * 0.02
	label(root, "GLOOP BAYOU", Vector3(0, 2.42, 0.11), Color("#C7F464"), Color("#1B4332"), 100, 0.0055)
	_hang_moss(root, Vector3(-2.0, 2.95, 0.1), 4)


## Strands of Spanish moss hanging from a point.
func _hang_moss(parent: Node3D, pos: Vector3, strands: int) -> void:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	for k in strands:
		var s := box(holder, Vector3(0.08, 0.55 + 0.15 * (k % 3), 0.02), Vector3(k * 0.12 - strands * 0.06, -0.3 - 0.07 * (k % 3), 0), mat(MOSS), 0.0, false)
		s.name = "Strand"
	_moss.append(holder)


func _architecture() -> void:
	for p in [Vector3(-9.2, 0, -7.3), Vector3(9.2, 0, -7.2), Vector3(9.3, 0, 2.6), Vector3(-9.3, 0, 7.0)]:
		_cypress_stump(p)
	_outside()


## A cypress knee stump with a lantern (corners, colliders).
func _cypress_stump(pos: Vector3) -> void:
	obstacle_round(0.5, 1.0, pos)
	cyl(self, 0.32, 0.5, 0.9, pos + Vector3(0, 0.45, 0), mat(Color("#7F5539")), 9)
	cyl(self, 0.3, 0.3, 0.03, pos + Vector3(0, 0.91, 0), mat(Color("#C9A97A")), 9, false)
	ball(self, 0.12, pos + Vector3(0, 1.05, 0), mat(Color("#FFE066"), 2.2), Vector3(1, 1.3, 1), false)


func _outside() -> void:
	# Murky water all round the shack.
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(70, 50)
	water.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("#2D4A32")
	wm.roughness = 0.08
	water.material_override = wm
	water.position = Vector3(0, -0.25, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# Stilts under the shack edge.
	for x in range(-10, 11, 2):
		for z in [-8.3, 8.3]:
			cyl(self, 0.12, 0.12, 1.2, Vector3(x, -0.6, z), mat(WOOD_DARK), 6, false)
	# Cypress trees with moss.
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var spots := [Vector3(-14, 0, -10), Vector3(-7, 0, -13), Vector3(2, 0, -14), Vector3(10, 0, -12), Vector3(15, 0, -5),
		Vector3(-15, 0, 0), Vector3(15, 0, 4), Vector3(-13, 0, 9), Vector3(12, 0, 11)]
	for p in spots:
		var tree := Node3D.new()
		tree.position = p + Vector3(0, -0.25, 0)
		add_child(tree)
		var h := rng.randf_range(4.5, 7.0)
		cyl(tree, 0.3, 0.8, h, Vector3(0, h * 0.5, 0), mat(Color("#6F4E37")), 9)
		for k in 3:
			ball(tree, rng.randf_range(1.4, 2.0), Vector3(rng.randf_range(-0.8, 0.8), h + k * 0.5 - 0.4, rng.randf_range(-0.8, 0.8)), mat(SWAMP.lightened(k * 0.06)), Vector3(1.3, 0.55, 1.3))
		for k in 4:
			var a := TAU * k / 4.0 + rng.randf()
			_hang_moss(tree, Vector3(cos(a) * 1.3, h - 0.4, sin(a) * 1.3), 3)


func _fx() -> void:
	# Fireflies and low mist.
	particles(30, 5.0, Vector3(10, 1.2, 8), Vector3(0, 1.4, 0), Color(0.85, 1.0, 0.4, 1.0), 0.05, Vector3(0.15, 0.1, 0.1), 180.0, 4.0)
	particles(14, 9.0, Vector3(10, 0.1, 8), Vector3(0, 0.25, 0), Color(0.85, 0.95, 0.85, 0.18), 0.6, Vector3(0.12, 0.0, 0.05), 20.0, 0.0)


func _animate(_delta: float) -> void:
	for i in _jars.size():
		_jars[i].light_energy = 0.55 + sin(_t * 4.0 + i * 1.3) * 0.08
	for i in _moss.size():
		_moss[i].rotation.z = sin(_t * 0.9 + i * 0.6) * 0.06
