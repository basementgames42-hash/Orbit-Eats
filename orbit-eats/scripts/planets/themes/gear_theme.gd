extends PlanetTheme
## Gearworks: a diner inside a busy factory. Brick walls with copper pipes,
## pressure gauges and warning lights, a roll-up shutter gate in a hazard-
## striped frame, a riveted girder sign with bulbs, a robot arm and stacked
## crates in the corners, and smokestacks and factory halls outside. The
## conveyor loop and the Big Engine come from ConveyorLoop.

const BRICK := Color("#B4674C")
const BRICK_DARK := Color("#8E4C3A")
const COPPER := Color("#DB9560")
const STEEL := Color("#66728C")
const DARK := Color("#2F3550")
const AMBER := Color("#FFB81F")

var _arm: Node3D
var _elbow: Node3D
var _warn_lights: Array[MeshInstance3D] = []
var _needles: Array[Node3D] = []
var _cogs: Array[Node3D] = []


func _floor_mode() -> int:
	return 6


func _floor_colors() -> Array[Color]:
	return [Color("#8D99AE"), Color("#7D8597"), Color("#33415C"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	var n := maxi(1, int(length / 3.0))
	prop("Wall", func(k: PropKit) -> void:
		k.rough = 0.85
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(body.name)
		k.box(Vector3(length + 0.1, 1.5, 0.34), Vector3(0, 0.75, 0), BRICK, 0.03)
		k.box(Vector3(length + 0.16, 0.2, 0.46), Vector3(0, 0.1, 0), DARK, 0.03)
		# A scatter of bricks standing proud of the plaster.
		for row in 5:
			var count := int(length / 0.62)
			for i in count:
				if rng.randf() < 0.36:
					var x := (i + 0.5 + 0.5 * (row % 2)) * 0.62 - length * 0.5
					if absf(x) < length * 0.5 - 0.3:
						k.box(Vector3(0.54, 0.18, 0.36), Vector3(x, 0.34 + row * 0.23, 0), BRICK.lerp(BRICK_DARK if rng.randf() < 0.5 else Color("#D08765"), 0.45), 0.02)
		k.rough = 0.4
		k.box(Vector3(length + 0.16, 0.13, 0.5), Vector3(0, 1.54, 0), STEEL, 0.04)
		k.tube(PackedVector3Array([Vector3(-length * 0.5, 1.3, seen * 0.27), Vector3(length * 0.5, 1.3, seen * 0.27)]), 0.065, COPPER, 0.0, -1.0, true)
		for i in n:
			var x := -length * 0.5 + (i + 0.5) * length / n
			k.tube(PackedVector3Array([Vector3(x, 0.2, seen * 0.27), Vector3(x, 1.3, seen * 0.27)]), 0.065, COPPER, 0.0, -1.0, true)
			for y: float in [0.45, 1.3]:
				k.ball(0.105, Vector3(x, y, seen * 0.27), COPPER.darkened(0.12))
			# A red valve wheel.
			k.push(Vector3(x, 0.85, seen * 0.38), Vector3(PI * 0.5, 0, 0))
			k.torus(0.13, 0.026, Vector3.ZERO, Color("#E63946"))
			for s in 3:
				k.cyl(0.018, 0.018, 0.25, Vector3.ZERO, Color("#E63946"), 0.0, Vector3(PI * 0.5, 0, PI * s / 3.0))
			k.ball(0.04, Vector3.ZERO, STEEL)
			k.pop()
			if i % 2 == 0:   # a pressure gauge
				k.push(Vector3(x + 0.75, 0.88, seen * 0.2), Vector3(0, 0.0 if seen > 0.0 else PI, 0))
				k.lathe(_pts([0, 0, 0.23, 0, 0.23, 0.06, 0.19, 0.08, 0, 0.08]), Vector3.ZERO, COPPER, 0.0, Vector3(PI * 0.5, 0, 0))
				k.lathe(_pts([0.185, 0.075, 0.18, 0.087, 0, 0.087]), Vector3.ZERO, Color("#FFF8E8"), 0.0, Vector3(PI * 0.5, 0, 0))
				for t in 5:
					var a := lerpf(-0.9, 0.9, t / 4.0) + PI * 0.5
					k.ball(0.018, Vector3(cos(a) * 0.145, sin(a) * 0.145, 0.088), [Color("#E63946"), AMBER, Color("#5BC46A"), Color("#5BC46A"), Color("#5BC46A")][t], Vector3(1, 1, 0.4))
				k.pop()
			else:   # a lamp bracket on the wall's cap
				k.lathe(_pts([0, 0, 0.12, 0, 0.12, 0.04, 0, 0.05]), Vector3(x + 0.75, 1.6, 0), DARK), Vector3.ZERO, root, true, true)
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n + 0.75
		if i % 2 == 0:
			var hand := prop("Needle", func(k: PropKit) -> void:
				k.box(Vector3(0.022, 0.13, 0.012), Vector3(0, 0.055, 0), Color("#E63946"), 0.004)
				k.ball(0.026, Vector3.ZERO, DARK, Vector3(1, 1, 0.5)), Vector3(x, 0.88, seen * 0.297), root, false)
			_needles.append(hand)
		else:
			_warn_lights.append(PropKit.place(PropKit.cached("gear_lamp", func(k: PropKit) -> void:
				k.lathe(_pts([0, 0, 0.095, 0, 0.095, 0.08, 0.06, 0.15, 0, 0.17]), Vector3.ZERO, AMBER, 0.8), false), root, "Lamp", false))
			_warn_lights.back().position = Vector3(x, 1.64, 0)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "ShutterGate"
	airlock.add_child(root)
	prop("Frame", func(k: PropKit) -> void:
		k.rough = 0.45
		var stripe := _pts([-0.2, -0.13, 0.02, -0.13, 0.2, 0.13, -0.02, 0.13])
		for s in [-1.0, 1.0]:
			k.box(Vector3(0.44, 1.62, 0.56), Vector3(s * 1.62, 0.81, 0), DARK, 0.06)
			for i in 5:
				k.plate(stripe, 0.03, Vector3(s * 1.62, 0.26 + i * 0.28, 0.285), AMBER, 0.006)
			k.box(Vector3(0.6, 0.16, 0.7), Vector3(s * 1.62, 0.08, 0), STEEL, 0.04)
		k.box(Vector3(3.95, 0.5, 0.66), Vector3(0, 1.86, 0), STEEL, 0.1)
		k.box(Vector3(2.5, 0.38, 0.05), Vector3(0, 1.86, 0.33), DARK, 0.03)
		# The shutter, rolled up behind the beam.
		k.push(Vector3(0, 1.72, -0.42), Vector3(0, 0, PI * 0.5))
		k.lathe(_pts([0, -1.38, 0.24, -1.38, 0.24, 1.38, 0, 1.38]), Vector3.ZERO, Color("#C3CBDA"))
		for i in 9:
			k.torus(0.24, 0.02, Vector3(0, -1.2 + i * 0.3, 0), Color("#98A3BA"))
		k.pop()
		SceneProps.cog(k, Vector3(-1.62, 1.86, 0.36), 0.27, COPPER, 9)
		SceneProps.cog(k, Vector3(1.62, 1.86, 0.36), 0.27, COPPER, 9, 0.35), Vector3.ZERO, root, false, true)
	label(root, "OPEN", Vector3(0, 1.86, 0.37), Color("#FFE8A3"), Color("#7A4A00"), 62)
	var lamp := PropKit.place(PropKit.cached("gear_lamp", Callable()), root, "Lamp", false)
	lamp.position = Vector3(0, 2.11, 0)
	lamp.scale = Vector3.ONE * 1.4
	_warn_lights.append(lamp)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "GirderSign"
	root.position = Vector3(0, 1.5, 0.0)  # above the stalls, so it stays readable
	north.add_child(root)
	prop("Panel", func(k: PropKit) -> void:
		k.rough = 0.45
		for s in [-1.0, 1.0]:   # lattice posts
			for x in [-0.14, 0.14]:
				k.box(Vector3(0.08, 3.4, 0.1), Vector3(s * 2.1 + x, 0.2, -0.16), STEEL, 0.02)
			for i in 5:
				k.box(Vector3(0.34, 0.06, 0.06), Vector3(s * 2.1, 0.0 + i * 0.36, -0.16), STEEL, 0.015, 0.0, Vector3(0, 0, 0.7 if i % 2 == 0 else -0.7))
		k.box(Vector3(5.3, 1.02, 0.2), Vector3(0, 2.35, 0), DARK, 0.06)
		for y: float in [1.82, 2.88]:
			k.box(Vector3(5.7, 0.17, 0.3), Vector3(0, y, 0), AMBER, 0.05)
			for i in 10:
				k.ball(0.035, Vector3(-2.52 + i * 0.56, y, 0.155), Color("#B8791A"), Vector3(1, 1, 0.5))
		for i in 11:
			k.ball(0.062, Vector3(-2.4 + i * 0.48, 3.02, 0.04), Color("#FFF1B8"), Vector3.ONE, 0.8), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.35, 0.12), Color("#FFE8A3"), Color("#7A4A00"), 114, 0.0055)
	for s in [-1.0, 1.0]:
		var wheel := prop("Cog", func(k: PropKit) -> void: SceneProps.cog(k, Vector3.ZERO, 0.52, COPPER, 10), Vector3(s * 3.0, 2.35, 0.08), root)
		_cogs.append(wheel)


func _architecture() -> void:
	_robot_arm(Vector3(-9.0, 0, 6.8))
	var stacks: Array[Vector3] = [Vector3(9.1, 0, -7.3), Vector3(-9.3, 0, -7.4)]
	var drums: Array[Vector3] = [Vector3(-9.3, 0, 3.2), Vector3(9.3, 0, -3.6)]
	for at in stacks:
		obstacle_box(Vector3(1.4, 1.2, 1.2), at)
	for at in drums:
		obstacle_round(0.6, 1.0, at)
	prop("Stores", func(k: PropKit) -> void:
		for at in stacks:
			SceneProps.crate(k, at + Vector3(-0.36, 0, 0.05), 0.66, 0.12)
			SceneProps.crate(k, at + Vector3(0.36, 0, -0.05), 0.66, -0.1)
			SceneProps.crate(k, at + Vector3(0.03, 0.66, 0), 0.6, 0.4)
		for i in 2:
			SceneProps.barrel(k, drums[i] + Vector3(-0.27, 0, -0.16), 0.88, Color("#2A9D8F"))
			SceneProps.barrel(k, drums[i] + Vector3(0.27, 0, 0.2), 0.8, Color("#E4572E")))
	_outside()


func _robot_arm(pos: Vector3) -> void:
	obstacle_round(0.55, 1.0, pos)
	prop("ArmBase", func(k: PropKit) -> void:
		k.lathe(_pts([0, 0, 0.56, 0, 0.56, 0.1, 0.46, 0.18, 0.42, 0.32, 0, 0.32]), Vector3.ZERO, DARK)
		for i in 8:
			var a := TAU * i / 8.0
			k.ball(0.035, Vector3(cos(a) * 0.5, 0.12, sin(a) * 0.5), STEEL), pos, null, false, true)
	_arm = Node3D.new()
	_arm.name = "RobotArm"
	_arm.position = pos + Vector3(0, 0.32, 0)
	add_child(_arm)
	prop("Shoulder", func(k: PropKit) -> void:
		k.lathe(_pts([0, 0, 0.32, 0, 0.32, 0.14, 0.2, 0.22, 0, 0.22]), Vector3.ZERO, AMBER)
		k.cyl(0.2, 0.2, 0.42, Vector3(0, 0.34, 0), DARK, 0.0, Vector3(PI * 0.5, 0, 0))
		k.push(Vector3(0, 0.34, 0), Vector3(0, 0, 0.5))
		k.plate(_pts([-0.17, 0, 0.17, 0, 0.12, 1.15, -0.12, 1.15]), 0.26, Vector3.ZERO, AMBER, 0.05)
		k.box(Vector3(0.12, 0.7, 0.28), Vector3(0, 0.55, 0), DARK, 0.03)
		k.pop(), Vector3.ZERO, _arm, false)
	_elbow = Node3D.new()
	_elbow.position = Vector3(0, 0.34, 0) + Vector3(0, 1.15, 0).rotated(Vector3.BACK, 0.5)
	_arm.add_child(_elbow)
	prop("Forearm", func(k: PropKit) -> void:
		k.cyl(0.17, 0.17, 0.36, Vector3.ZERO, DARK, 0.0, Vector3(PI * 0.5, 0, 0))
		k.plate(_pts([-0.12, 0, 0.12, 0, 0.09, 0.8, -0.09, 0.8]), 0.2, Vector3.ZERO, AMBER, 0.04)
		k.cyl(0.13, 0.11, 0.12, Vector3(0, 0.85, 0), STEEL)
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 0.07, 0.9, 0), Vector3(s * 0.17, 1.0, 0), Vector3(s * 0.08, 1.16, 0)]), 0.035, STEEL), Vector3.ZERO, _elbow, false)


## Factory halls with saw-tooth roofs, and chimneys puffing away.
func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var chimneys: Array[Vector3] = []
	prop("Factories", func(k: PropKit) -> void:
		k.rough = 0.9
		for i in 6:
			var at := Vector3(-15.5 + i * 6.2, -0.3, -14.2 - rng.randf() * 1.6)
			var h := rng.randf_range(1.8, 2.9)
			var wall := BRICK_DARK.lerp(BRICK, rng.randf() * 0.6)
			var side := _pts([-2.3, 0, 2.3, 0, 2.3, h])
			for t in 3:
				side.append(Vector2(2.3 - (t + 1) * 1.533, h + 0.85))
				if t < 2:
					side.append(Vector2(2.3 - (t + 1) * 1.533, h))
			k.push(at)
			k.plate(side, 3.2, Vector3.ZERO, wall, 0.05)
			k.box(Vector3(4.7, 0.26, 3.3), Vector3(0, 0.13, 0), DARK, 0.04)
			for t in 3:   # steel sheets on each slope
				k.box(Vector3(1.75, 0.09, 3.36), Vector3(1.533 - t * 1.533, h + 0.46, 0), STEEL.lightened(0.06 * t), 0.03, 0.0, Vector3(0, 0, -atan2(0.85, 1.533)))
			for t in 3:
				k.box(Vector3(0.98, 0.78, 0.08), Vector3((t - 1) * 1.42, h * 0.55, 1.6), DARK, 0.04)
				k.box(Vector3(0.82, 0.62, 0.1), Vector3((t - 1) * 1.42, h * 0.55, 1.61), Color("#FFDF8E"), 0.03, 0.55)
				k.box(Vector3(0.05, 0.64, 0.12), Vector3((t - 1) * 1.42, h * 0.55, 1.615), DARK, 0.01)
				k.box(Vector3(0.84, 0.05, 0.12), Vector3((t - 1) * 1.42, h * 0.55, 1.615), DARK, 0.01)
			if i % 2 == 0:
				var tall := h + 2.3
				k.lathe(_pts([0, 0, 0.55, 0, 0.4, tall, 0.5, tall + 0.05, 0.5, tall + 0.3, 0.33, tall + 0.3, 0.33, tall + 0.1, 0, tall + 0.1]), Vector3(3.0, 0, -0.3), BRICK)
				for y: float in [0.55, 0.78]:
					k.lathe(_pts([0.56 - 0.15 * y, 0, 0.565 - 0.15 * y, 0.02, 0.55 - 0.15 * y, 0.3, 0.52 - 0.15 * y, 0.32]), Vector3(3.0, tall * y, -0.3), Color("#FFF1DD"))
				chimneys.append(at + Vector3(3.0, tall + 0.35, -0.3))
			k.pop(), Vector3.ZERO, null, true, true)
	for at in chimneys:
		var smoke := CPUParticles3D.new()
		smoke.mesh = PropKit.puff(0.9)
		smoke.amount = 7
		smoke.lifetime = 4.2
		smoke.preprocess = 4.0
		smoke.position = at
		smoke.direction = Vector3(0.25, 1, 0)
		smoke.spread = 8.0
		smoke.gravity = Vector3(0.12, 0.05, 0)
		smoke.initial_velocity_min = 0.5
		smoke.initial_velocity_max = 0.7
		smoke.scale_amount_curve = Juice.puff_curve()
		smoke.color = Color("#D9DEE8")
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smoke)


func _fx() -> void:
	particles(14, 1.2, Vector3(8, 0.5, 6), Vector3(0, 2.4, 0), Color(1.0, 0.75, 0.3, 1.0), 0.07, Vector3(0, -1.5, 0), 60.0, 2.0)


func _animate(_delta: float) -> void:
	if _arm:
		_arm.rotation.y = sin(_t * 0.8) * 1.2
		_elbow.rotation.z = -1.0 + sin(_t * 1.3) * 0.3
	for i in _needles.size():
		_needles[i].rotation.z = sin(_t * 1.7 + i) * 0.7 + sin(_t * 5.3 + i * 2.0) * 0.06
	for i in _cogs.size():
		_cogs[i].rotation.z = _t * 0.5 * (1.0 if i % 2 == 0 else -1.0)
	var loop := get_tree().get_first_node_in_group("conveyor_loop") as ConveyorLoop
	var alarm := loop != null and loop.phase == ConveyorLoop.Phase.WARN
	for lamp in _warn_lights:
		lamp.visible = not alarm or fmod(_t, 0.5) < 0.3
