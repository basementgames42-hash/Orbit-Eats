extends PlanetTheme
## Gloop Bayou: a swamp shack diner at dusk. Weathered plank floor, a
## low rail of driftwood posts and rope with hanging jar lanterns, a rickety
## porch gate with a tin roof, a hand-painted plank sign, cypress trees with
## hanging moss all round, murky water outside, fireflies and mist. The pond
## and its frogs come from FrogPond.

const WOOD := Color("#A98263")
const WOOD_DARK := Color("#6E4F3B")
const ROPE := Color("#DCCBA4")
const SWAMP := Color("#4E8455")
const GLOW := Color("#FFE27A")

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 shallow : source_color = vec4(0.40, 0.66, 0.56, 1.0);
uniform vec4 deep : source_color = vec4(0.16, 0.42, 0.42, 1.0);
varying vec2 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float t = mod(TIME, 628.3185);
	// Water on three sides; a wobbly bank in front, where the customers land.
	float bank = 6.6 + sin(wp.x * 0.7) * 0.45 + sin(wp.x * 1.9 + 1.0) * 0.18 - wp.y;
	vec2 d = wp - vec2(0.0, 3.0);
	float a = atan(d.y, d.x);
	float rim = 18.0 + sin(a * 7.0) * 0.5 + sin(a * 16.0 + 1.0) * 0.25 - length(d);
	float inside = min(bank, rim);
	float swell = sin(wp.x * 0.55 + sin(wp.y * 0.4 + t * 0.2) * 1.4) * sin(wp.y * 0.6 - t * 0.15);
	vec3 col = mix(shallow.rgb, deep.rgb, clamp(smoothstep(0.0, 3.2, inside) * 0.85 + swell * 0.14, 0.0, 1.0));
	// Long lazy ripples that catch the light, and a pale line along the shore.
	float w = sin(wp.y * 3.2 + sin(wp.x * 0.9 + t * 0.4) * 1.5 + t * 0.6);
	col += vec3(0.12, 0.17, 0.14) * smoothstep(0.92, 1.0, w) * (0.5 + 0.5 * sin(wp.x * 0.8 + t * 0.3));
	float lap = inside - 0.22 - 0.08 * sin(t * 0.9 + wp.x * 0.6 + wp.y * 0.4);
	col = mix(col, vec3(0.78, 0.9, 0.78), smoothstep(0.1, 0.0, abs(lap)) * 0.5);
	ALBEDO = col;
	ROUGHNESS = 0.4;
	SPECULAR = 0.15;
	ALPHA = smoothstep(0.0, 0.12, inside);
}
"""

var _glows: Array[Node3D] = []
var _sway: Array[Node3D] = []


func _floor_mode() -> int:
	return 8


func _floor_colors() -> Array[Color]:
	return [Color("#8D6E57"), Color("#A08467"), Color("#3B2A20"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	var n := maxi(2, roundi(length / 1.5))
	var jars: Array[Vector3] = []
	prop("Rail", func(k: PropKit) -> void:
		k.rough = 0.95
		k.box(Vector3(length + 0.2, 0.12, 0.42), Vector3(0, 0.06, 0), WOOD_DARK, 0.03)
		var tops: Array[Vector3] = []
		for i in n + 1:   # crooked driftwood posts
			var x := -length * 0.5 + length * float(i) / n
			var h := rng.randf_range(1.12, 1.42)
			var lean := rng.randf_range(-0.07, 0.07)
			k.tube(PackedVector3Array([Vector3(x, 0, 0), Vector3(x + lean, h * 0.5, 0), Vector3(x - lean * 0.6, h, 0)]), 0.125, WOOD_DARK.lightened(0.05 * (i % 2)), 0.0, 0.1)
			k.ball(0.102, Vector3(x - lean * 0.6, h, 0), WOOD.lightened(0.12), Vector3(1, 0.45, 1))
			for y: float in [0.46, 0.92]:
				for d in 2:
					k.torus(0.125, 0.024, Vector3(x + lean * 0.8, y + d * 0.05, 0), ROPE)
			tops.append(Vector3(x + lean * 0.8, 0, 0))
		for i in n:
			var a := tops[i]
			var b := tops[i + 1]
			for y: float in [0.48, 0.94]:
				k.tube(PackedVector3Array([a + Vector3(0, y, 0), a.lerp(b, 0.25) + Vector3(0, y - 0.09, 0), a.lerp(b, 0.5) + Vector3(0, y - 0.125, 0), a.lerp(b, 0.75) + Vector3(0, y - 0.09, 0), b + Vector3(0, y, 0)]), 0.03, ROPE)
			var mid := a.lerp(b, 0.5)
			if i % 2 == 0:
				_jar(k, mid + Vector3(0, 0.78, seen * 0.06))
				jars.append(mid + Vector3(0, 0.62, seen * 0.1))
			elif rng.randf() < 0.7:   # reeds growing up through the boards
				Flora.reeds(k, mid + Vector3(rng.randf_range(-0.2, 0.2), 0, -seen * 0.3), rng.randf_range(0.9, 1.3), 4, rng.randf() * TAU), Vector3.ZERO, root, true, true)
	for at in jars:
		_add_glow(root, at)


## A jam-jar lantern full of fireflies, hanging from `pos`.
func _jar(k: PropKit, pos: Vector3) -> void:
	k.tube(PackedVector3Array([pos + Vector3(-0.08, -0.07, 0), pos, pos + Vector3(0.08, -0.07, 0)]), 0.012, WOOD_DARK)
	k.lathe(_pts([0, -0.3, 0.09, -0.3, 0.115, -0.26, 0.115, -0.12, 0.08, -0.07, 0, -0.07]), pos, GLOW, 0.75)
	k.cyl(0.088, 0.088, 0.045, pos - Vector3(0, 0.055, 0), Color("#C08A3E"))


func _add_glow(parent: Node3D, pos: Vector3, size: float = 1.1) -> void:
	var h := PropKit.halo(size, Color(1.0, 0.86, 0.42, 0.42))
	h.position = pos
	parent.add_child(h)
	_glows.append(h)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "PorchGate"
	airlock.add_child(root)
	# Low porch posts and a hanging sign (no roof, so it doesn't block the view).
	prop("Porch", func(k: PropKit) -> void:
		k.rough = 0.95
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 1.62, 0, 0), Vector3(s * 1.68, 0.8, 0), Vector3(s * 1.6, 1.78, 0)]), 0.17, WOOD_DARK, 0.0, 0.14)
			k.tube(PackedVector3Array([Vector3(s * 1.62, 1.05, 0), Vector3(s * 1.4, 1.42, 0), Vector3(s * 1.05, 1.68, 0)]), 0.06, WOOD_DARK.lightened(0.06))
			for d in 3:
				k.torus(0.17, 0.026, Vector3(s * 1.62, 1.6 + d * 0.055, 0), ROPE)
			_jar(k, Vector3(s * 1.95, 1.52, 0.12))
			k.tube(PackedVector3Array([Vector3(s * 1.62, 1.6, 0), Vector3(s * 1.96, 1.58, 0.12)]), 0.04, WOOD_DARK)
			k.tube(PackedVector3Array([Vector3(s * 0.8, 1.72, 0.03), Vector3(s * 0.82, 1.5, 0.08)]), 0.022, ROPE)
		k.tube(PackedVector3Array([Vector3(-1.95, 1.72, 0), Vector3(-0.6, 1.79, 0), Vector3(0.7, 1.76, 0), Vector3(1.95, 1.7, 0)]), 0.12, WOOD_DARK)
		k.box(Vector3(2.1, 0.42, 0.09), Vector3(0, 1.33, 0.08), WOOD, 0.035, 0.0, Vector3(0, 0, -0.03))
		k.box(Vector3(2.1, 0.02, 0.095), Vector3(0, 1.33, 0.08), WOOD.darkened(0.15), 0.005, 0.0, Vector3(0, 0, -0.03)), Vector3.ZERO, root, false, true)
	label(root, "COME ON IN", Vector3(0, 1.33, 0.135), Color("#FFF9E3"), Color("#4A3020"), 52, 0.0055).rotation.z = -0.03
	_moss(root, Vector3(-1.25, 1.74, 0.08), 0.6)
	_moss(root, Vector3(1.3, 1.7, 0.08), 0.5)
	for s in [-1.0, 1.0]:
		_add_glow(root, Vector3(s * 1.95, 1.34, 0.15))
	return true


## A swinging bunch of moss.
func _moss(parent: Node3D, pos: Vector3, h: float) -> void:
	_sway.append(prop("Moss", func(k: PropKit) -> void: Flora.moss(k, Vector3.ZERO, h, 5), pos, parent, false))


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "PlankSign"
	root.position = Vector3(0, 1.45, 0.0)  # above the menu boards, so it stays readable
	north.add_child(root)
	prop("Planks", func(k: PropKit) -> void:
		k.rough = 0.95
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 2.0, -1.4, -0.1), Vector3(s * 2.1, 0.5, -0.1), Vector3(s * 2.02, 2.2, -0.1), Vector3(s * 2.08, 3.12, -0.1)]), 0.15, WOOD_DARK, 0.0, 0.11)
		for i in 3:
			k.box(Vector3(5.0 - 0.22 * (i % 2), 0.36, 0.12), Vector3(0.06 * (i - 1), 2.05 + i * 0.37, 0.03), WOOD.lightened(0.07 * (i % 2)), 0.04, 0.0, Vector3(0, 0, (i - 1) * 0.012))
			for s in [-1.0, 1.0]:
				k.ball(0.04, Vector3(s * 2.05, 2.05 + i * 0.37, 0.1), Color("#D9D2C2"), Vector3(1, 1, 0.5))
		for i in 4:
			k.rock(0.17, Vector3(-2.1 + i * 1.35, 2.98, 0.02), SWAMP.lightened(0.12 * (i % 2)), Vector3(1.6, 0.55, 1), i, i), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.42, 0.1), Color("#1E5434"), Color("#FFF7D6"), 110, 0.0055)
	_moss(root, Vector3(-2.2, 1.95, 0.06), 0.75)
	_moss(root, Vector3(2.25, 1.95, 0.06), 0.6)
	var frog := PropKit.place(TwistProps.frog(), root, "SignFrog", false)
	frog.position = Vector3(1.45, 2.97, 0.02)
	frog.rotation.y = 0.25
	frog.scale = Vector3.ONE * 0.8


func _architecture() -> void:
	var stumps: Array[Vector3] = [Vector3(-9.2, 0, -7.3), Vector3(9.2, 0, -7.2), Vector3(9.3, 0, 2.6), Vector3(-9.3, 0, 7.0)]
	for at in stumps:
		obstacle_round(0.5, 1.0, at)
		_add_glow(self, at + Vector3(0, 1.1, 0))
	prop("Stumps", func(k: PropKit) -> void:
		k.rough = 0.95
		for at in stumps:
			_stump(k, at))
	_outside()


## A cypress knee with a jar lantern on it.
func _stump(k: PropKit, at: Vector3) -> void:
	k.push(at)
	k.lathe(_pts([0, 0, 0.5, 0, 0.42, 0.18, 0.36, 0.5, 0.35, 0.84, 0.32, 0.9, 0, 0.9]), Vector3.ZERO, WOOD_DARK.lightened(0.08))
	for i in 9:
		var a := TAU * i / 9.0
		var out := Vector3(cos(a), 0, sin(a))
		k.tube(PackedVector3Array([out * 0.56, out * 0.42 + Vector3(0, 0.22, 0), out * 0.355 + Vector3(0, 0.84, 0)]), 0.05, WOOD_DARK.lightened(0.02 * (i % 3)))
	k.lathe(_pts([0.29, 0.89, 0.285, 0.925, 0, 0.93]), Vector3.ZERO, Color("#DDBE8E"))
	for r: float in [0.1, 0.19]:
		k.lathe(_pts([r + 0.025, 0.925, r + 0.022, 0.938, r + 0.003, 0.938, r, 0.925]), Vector3.ZERO, Color("#B48F5E"))
	_jar(k, Vector3(0, 1.25, 0))
	k.rock(0.17, Vector3(0.28, 0.85, 0.12), SWAMP.lightened(0.14), Vector3(1.4, 0.5, 1), 1)
	Flora.mushroom(k, Vector3(-0.42, 0.0, 0.32), 0.13, Color("#E07A5F"), 0.2)
	k.pop()


func _outside() -> void:
	var water := MeshInstance3D.new()
	water.name = "SwampWater"
	var pm := PlaneMesh.new()
	pm.size = Vector2(54, 48)
	water.mesh = pm
	var wm := ShaderMaterial.new()
	wm.shader = Shader.new()
	wm.shader.code = WATER_SHADER
	water.material_override = wm
	wm.render_priority = -10  # under the mist and the lantern glows
	water.position = Vector3(0, -0.02, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	prop("Stilts", func(k: PropKit) -> void:   # the shack stands in the water
		k.rough = 0.95
		k.box(Vector3(20.6, 0.2, 0.2), Vector3(0, -0.12, 8.42), WOOD_DARK, 0.04)
		for i in 11:
			var x := -10.0 + i * 2.0
			k.cyl(0.14, 0.12, 0.9, Vector3(x, -0.4, 8.44), WOOD_DARK.darkened(0.1))
			k.rock(0.16, Vector3(x + 0.25, 0.0, 8.62), SWAMP.lightened(0.1), Vector3(1.3, 0.6, 0.9), i, i), Vector3.ZERO, null, false, false)
	# Mossy cypresses all round, clear of the gate.
	var spots: Array[Vector3] = [Vector3(-13.6, 0, -9.6), Vector3(-7.6, 0, -12.6), Vector3(6.8, 0, -12.8), Vector3(12.6, 0, -10.0),
		Vector3(-14.2, 0, -1.6), Vector3(14.4, 0, -1.4), Vector3(-14.0, 0, 8.4), Vector3(14.2, 0, 8.0)]
	for i in spots.size():
		_sway.append(prop("Cypress", func(k: PropKit) -> void:
			k.rough = 0.95
			k.detail = 0.8
			Flora.cypress(k, Vector3.ZERO, 4.4 + 0.5 * (i % 3), SWAMP.darkened(0.05 * (i % 2)), i * 1.3), spots[i] + Vector3(0, -0.05, 0), null, true, true))
	prop("Swamp", func(k: PropKit) -> void:
		k.rough = 0.95
		k.detail = 0.8
		var rng := RandomNumberGenerator.new()
		rng.seed = 17
		for i in 26:
			var a := TAU * i / 26.0 + rng.randf() * 0.15
			var at := Vector3(cos(a) * rng.randf_range(12.0, 14.5), -0.01, sin(a) * rng.randf_range(10.0, 13.0))
			if at.z > 5.0:
				continue
			if i % 3 == 0:
				Flora.reeds(k, at, rng.randf_range(1.0, 1.6), 5, a)
			else:
				Flora.lily(k, at + Vector3(0, 0.02, 0), rng.randf_range(0.4, 0.62), a, Color("#FFB3D0") if i % 2 == 0 else Color(0, 0, 0, 0))
		_gator(k, Vector3(4.7, 0.0, -10.9), 0.7)
		_gator(k, Vector3(12.4, 0.0, 1.6), -0.6)
		for i in 9:   # rocks and tufts along the bank in front
			var x := -12.0 + i * 3.0 + rng.randf_range(-0.6, 0.6)
			if absf(x) > 3.6:
				k.rock(rng.randf_range(0.25, 0.42), Vector3(x, 0.02, 10.2 + (i % 2) * 1.3), Color("#8C9A7E"), Vector3(1.3, 0.7, 1), i, i)
				Flora.fern(k, Vector3(x + 0.6, -0.04, 10.4 + (i % 2) * 1.3), 0.7, SWAMP.lightened(0.12), 7, i), Vector3.ZERO, null, false, false)
	var boat := prop("Rowboat", func(k: PropKit) -> void: SceneProps.rowboat(k, Color("#5E9E7A")), Vector3(-4.8, 0.02, -11.0))
	boat.rotation = Vector3(0, 1.1, 0)


## The top of an alligator dozing in the water: snout, eyes and back.
func _gator(k: PropKit, at: Vector3, turn: float) -> void:
	var skin := Color("#6E9B55")
	k.push(at, Vector3(0, turn, 0))
	k.ball(0.3, Vector3(0, 0.02, 0.0), skin, Vector3(1.05, 0.5, 1.2))
	k.ball(0.24, Vector3(0, 0.0, 0.5), skin, Vector3(0.95, 0.45, 1.6))
	for s in [-1.0, 1.0]:
		k.ball(0.105, Vector3(s * 0.15, 0.17, 0.08), skin.lightened(0.08))
		k.ball(0.07, Vector3(s * 0.16, 0.19, 0.145), Color("#FFF3B8"))
		k.ball(0.032, Vector3(s * 0.163, 0.195, 0.205), Color("#1D1B2E"), Vector3(0.7, 1.4, 0.6))
		k.ball(0.045, Vector3(s * 0.09, 0.1, 0.82), skin.lightened(0.05))
	for i in 5:
		k.ball(0.3 - i * 0.03, Vector3(sin(i * 0.8) * 0.12, -0.05, -0.55 - i * 0.42), skin, Vector3(1, 0.5, 1))
		k.crystal(0.075, 0.17, Vector3(sin(i * 0.8) * 0.12, 0.07, -0.55 - i * 0.42), skin.darkened(0.2), 0.0, Vector3.ZERO, 4)
	k.pop()


func _fx() -> void:
	# Fireflies and low mist.
	particles(30, 5.0, Vector3(10, 1.2, 8), Vector3(0, 1.4, 0), Color(0.85, 1.0, 0.4, 1.0), 0.1, Vector3(0.15, 0.1, 0.1), 180.0, 1.6)
	particles(12, 9.0, Vector3(10, 0.1, 8), Vector3(0, 0.3, 0), Color(0.85, 0.95, 0.85, 0.15), 2.6, Vector3(0.12, 0.0, 0.05), 20.0, 0.0, true)


func _animate(_delta: float) -> void:
	for i in _glows.size():
		_glows[i].scale = Vector3.ONE * (1.0 + sin(_t * 3.4 + i * 1.3) * 0.06)
	for i in _sway.size():
		_sway[i].rotation.z = sin(_t * 0.9 + i * 0.6) * (0.012 if i >= 4 else 0.06)
