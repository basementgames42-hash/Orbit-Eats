extends PlanetTheme
## Gearworks: a diner inside a busy factory. Brick walls with copper pipes,
## pressure gauges and warning lights, a roll-up shutter gate in a hazard-
## striped frame, a riveted girder sign with bulbs, a robot arm and stacked
## crates in the corners, and smokestacks and factory halls outside. The
## conveyor loop and the Big Engine come from ConveyorLoop.

const BRICK := Color("#9C5B43")
const BRICK_DARK := Color("#7A4332")
const COPPER := Color("#D08C60")
const STEEL := Color("#5C677D")
const AMBER := Color("#FFB703")

var _arm: Node3D
var _warn_lights: Array[MeshInstance3D] = []
var _gauges: Array[Node3D] = []


func _floor_mode() -> int:
	return 6


func _floor_colors() -> Array[Color]:
	return [Color("#8D99AE"), Color("#7D8597"), Color("#33415C"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	box(root, Vector3(length, 1.7, 0.3), Vector3(0, 0.85, -0.1), mat(BRICK))
	# Brick courses.
	for y in [0.35, 0.75, 1.15, 1.55]:
		box(root, Vector3(length, 0.03, 0.02), Vector3(0, y, 0.06), mat(BRICK_DARK), 0.0, false)
	box(root, Vector3(length, 0.12, 0.4), Vector3(0, 1.75, -0.05), mat(STEEL))
	# Pipes along the top with valves.
	cyl(root, 0.07, 0.07, length, Vector3(0, 1.45, 0.2), mat(COPPER, 0.0, 0.3), 10).rotation.z = PI * 0.5
	var n := maxi(1, int(length / 3.0))
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		cyl(root, 0.07, 0.07, 1.3, Vector3(x, 0.75, 0.2), mat(COPPER, 0.0, 0.3), 10)
		cyl(root, 0.11, 0.11, 0.06, Vector3(x, 1.0, 0.25), mat(Color("#E63946")), 10).rotation.x = PI * 0.5
		if i % 2 == 0:
			var gauge := Node3D.new()
			gauge.position = Vector3(x + 0.6, 1.2, 0.08)
			root.add_child(gauge)
			cyl(gauge, 0.16, 0.16, 0.05, Vector3.ZERO, mat(Color("#F8F9FA")), 16, false).rotation.x = PI * 0.5
			var needle := box(gauge, Vector3(0.02, 0.12, 0.02), Vector3(0, 0.05, 0.03), mat(Color("#E63946")), 0.0, false)
			needle.name = "Needle"
			_gauges.append(gauge)
		else:
			var lamp := ball(root, 0.09, Vector3(x + 0.6, 1.62, 0.12), mat(AMBER, 2.0), Vector3.ONE, false)
			_warn_lights.append(lamp)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "ShutterGate"
	airlock.add_child(root)
	for x in [-1.55, 1.55]:
		box(root, Vector3(0.3, 2.9, 0.4), Vector3(x, 1.45, 0), mat(STEEL))
		for k in 5:
			box(root, Vector3(0.32, 0.25, 0.42), Vector3(x, 0.3 + k * 0.58, 0), mat(AMBER if k % 2 == 0 else Color("#2B2D42")), 0.0, false)
	box(root, Vector3(3.4, 0.5, 0.5), Vector3(0, 3.0, 0), mat(STEEL))
	# Rolled-up shutter.
	cyl(root, 0.3, 0.3, 3.0, Vector3(0, 2.6, -0.1), mat(Color("#ADB5BD")), 14).rotation.z = PI * 0.5
	ball(root, 0.12, Vector3(0, 3.35, 0.25), mat(AMBER, 2.5))
	root.scale = Vector3(1, 0.55, 1)  # low, so it doesn't block the view
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "GirderSign"
	root.position = Vector3(0, 0.5, 0.35)  # above the stalls, so it stays readable
	north.add_child(root)
	box(root, Vector3(5.2, 0.95, 0.2), Vector3(0, 2.35, 0), mat(Color("#2B2D42")))
	for y in [1.82, 2.88]:
		box(root, Vector3(5.6, 0.14, 0.26), Vector3(0, y, 0), mat(AMBER))
	label(root, "ORBIT EATS", Vector3(0, 2.35, 0.11), Color("#FFE8A3"), Color("#7A4A00"), 110, 0.0055)
	for i in 12:
		ball(root, 0.05, Vector3(-2.55 + i * 0.46, 2.97, 0.12), mat(Color("#FFF3B0"), 2.0), Vector3.ONE, false)
	for side in [-1.0, 1.0]:
		var g := Node3D.new()
		g.position = Vector3(side * 3.1, 2.35, 0.05)
		root.add_child(g)
		cyl(g, 0.45, 0.45, 0.1, Vector3.ZERO, mat(COPPER, 0.0, 0.3), 16).rotation.x = PI * 0.5
		for k in 8:
			var a := TAU * k / 8.0
			box(g, Vector3(0.16, 0.16, 0.1), Vector3(cos(a) * 0.48, sin(a) * 0.48, 0), mat(COPPER, 0.0, 0.3), 0.0).rotation.z = a
		_gauges.append(g)


func _architecture() -> void:
	_robot_arm(Vector3(-9.0, 0, 6.8))
	for p in [Vector3(9.1, 0, -7.3), Vector3(-9.3, 0, -7.4)]:
		_crates(p)
	for p in [Vector3(-9.3, 0, 3.2), Vector3(9.3, 0, -3.6)]:
		_barrels(p)
	_outside()


func _robot_arm(pos: Vector3) -> void:
	obstacle_round(0.55, 1.0, pos)
	var root := Node3D.new()
	root.name = "RobotArm"
	root.position = pos
	add_child(root)
	cyl(root, 0.5, 0.55, 0.3, Vector3(0, 0.15, 0), mat(Color("#2B2D42")), 16)
	_arm = Node3D.new()
	_arm.position.y = 0.3
	root.add_child(_arm)
	cyl(_arm, 0.22, 0.28, 0.4, Vector3(0, 0.2, 0), mat(AMBER), 12)
	var upper := Node3D.new()
	upper.position.y = 0.4
	upper.rotation.z = 0.5
	_arm.add_child(upper)
	box(upper, Vector3(0.22, 1.2, 0.22), Vector3(0, 0.6, 0), mat(AMBER))
	ball(upper, 0.16, Vector3(0, 1.2, 0), mat(Color("#2B2D42")))
	var fore := Node3D.new()
	fore.position.y = 1.2
	fore.rotation.z = -1.4
	upper.add_child(fore)
	box(fore, Vector3(0.16, 0.9, 0.16), Vector3(0, 0.45, 0), mat(AMBER))
	for x in [-0.08, 0.08]:
		box(fore, Vector3(0.04, 0.22, 0.12), Vector3(x, 0.98, 0), mat(Color("#ADB5BD")))
	no_shadows(root)


func _crates(pos: Vector3) -> void:
	obstacle_box(Vector3(1.4, 1.2, 1.2), pos)
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	for k in 3:
		var o: Vector3 = [Vector3(-0.35, 0.3, 0), Vector3(0.35, 0.3, 0), Vector3(0, 0.9, 0)][k]
		box(root, Vector3(0.6, 0.6, 0.6), o, mat(Color("#C19A6B")), 0.2 * k)
		box(root, Vector3(0.62, 0.08, 0.62), o + Vector3(0, 0.18, 0), mat(Color("#8B6B4A")), 0.2 * k, false)


func _barrels(pos: Vector3) -> void:
	obstacle_round(0.6, 1.0, pos)
	for k in 2:
		var o := pos + Vector3(-0.25 + k * 0.5, 0, (k - 0.5) * 0.3)
		cyl(self, 0.27, 0.27, 0.85, o + Vector3(0, 0.43, 0), mat(Color("#2A9D8F") if k == 0 else Color("#E63946")), 14)
		ring(self, 0.25, 0.29, o + Vector3(0, 0.7, 0), mat(Color("#ADB5BD")))


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 7:
		var x := -15.0 + i * 5.0
		var h := rng.randf_range(3.5, 6.0)
		var hall := Node3D.new()
		hall.position = Vector3(x, 0, -14.0 - rng.randf() * 1.5)
		add_child(hall)
		box(hall, Vector3(4.2, h, 3.4), Vector3(0, h * 0.5, 0), mat(BRICK_DARK))
		# Saw-tooth roof.
		for k in 3:
			box(hall, Vector3(1.4, 0.7, 3.4), Vector3(-1.4 + k * 1.4, h + 0.25, 0), mat(STEEL), 0.0).rotation.z = 0.5
		for k in 3:
			box(hall, Vector3(0.7, 0.5, 0.05), Vector3(-1.3 + k * 1.3, h * 0.6, 1.72), mat(Color("#FFE8A3"), 1.4), 0.0, false)
		if i % 2 == 0:
			cyl(hall, 0.35, 0.5, h + 3.5, Vector3(1.4, (h + 3.5) * 0.5, -0.6), mat(BRICK), 12)
			cyl(hall, 0.55, 0.55, 0.3, Vector3(1.4, h + 3.5, -0.6), mat(Color("#E63946")), 12)


func _fx() -> void:
	particles(14, 1.2, Vector3(8, 0.5, 6), Vector3(0, 2.4, 0), Color(1.0, 0.75, 0.3, 1.0), 0.04, Vector3(0, -1.5, 0), 60.0, 4.0)


func _animate(_delta: float) -> void:
	if _arm:
		_arm.rotation.y = sin(_t * 0.8) * 1.2
	for i in _gauges.size():
		var n := _gauges[i].get_node_or_null("Needle") as Node3D
		if n:
			n.rotation.z = sin(_t * 1.7 + i) * 0.8
		else:
			_gauges[i].rotation.z += 0.01 * (1 if i % 2 == 0 else -1)
	var loop := get_tree().get_first_node_in_group("conveyor_loop") as ConveyorLoop
	var alarm := loop != null and loop.phase == ConveyorLoop.Phase.WARN
	for i in _warn_lights.size():
		_warn_lights[i].visible = not alarm or int(_t * 6.0) % 2 == 0
