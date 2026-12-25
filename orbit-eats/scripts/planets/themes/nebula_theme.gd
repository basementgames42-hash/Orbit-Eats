extends PlanetTheme
## Nebula Night: an open-air observatory deck under a swirling pink nebula.
## Dark deck tiles with a glowing star chart, a low brass rail with little
## telescopes, a ring-gate with orbiting planets, a starry sign, the big
## domed telescope in the corner (it slowly turns), and a sky full of
## nebula clouds. Meteor showers, shields and stardust come from
## MeteorStorm.

const BRASS := Color("#E3B94F")
const DECK := Color("#4C4A82")
const PINK := Color("#FF8FC0")
const SHELL := Color("#E8E4F4")
const ORBS: Array[Color] = [PINK, Color("#8FE3FF"), Color("#FFD166")]

## A slowly turning spiral galaxy, always facing the camera.
const GALAXY_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void vertex() {
	vec4 centre = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xy + VERTEX.xy, centre.z, 1.0);
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p = vec2(p.x * 0.95 + p.y * 0.31, p.y * 0.95 - p.x * 0.31);
	p.y *= 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float turn = mod(TIME, 628.3185) * 0.05;
	float arms = pow(0.5 + 0.5 * cos(2.0 * a - log(r + 0.05) * 5.0 + turn), 2.0);
	arms += 0.35 * pow(0.5 + 0.5 * cos(4.0 * a - log(r + 0.05) * 9.0 + turn * 2.0), 3.0);
	float disc = exp(-r * 2.9) * smoothstep(1.0, 0.5, r);
	vec3 col = mix(vec3(0.42, 0.42, 1.0), vec3(1.0, 0.45, 0.78), smoothstep(0.75, 0.12, r));
	ALBEDO = col * disc * (0.22 + 1.15 * arms) + vec3(1.0, 0.88, 0.84) * exp(-r * r * 30.0) * 0.85;
}
"""

var _scope: Node3D
var _planets: Array[Node3D] = []
var _floating: Array[Node3D] = []


func _floor_mode() -> int:
	return 10


func _floor_colors() -> Array[Color]:
	return [Color("#2B2D42"), Color("#33354F"), Color("#14151F"), PINK]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	prop("Rail", func(k: PropKit) -> void:
		k.rough = 0.5
		k.box(Vector3(length + 0.3, 0.54, 0.42), Vector3(0, 0.27, 0), DECK, 0.06)
		k.box(Vector3(length + 0.36, 0.07, 0.5), Vector3(0, 0.55, 0), DECK.lightened(0.24), 0.03)
		var n := maxi(2, roundi(length / 1.6))
		for i in n:
			var x := -length * 0.5 + (i + 0.5) * length / n
			k.box(Vector3(length / n - 0.44, 0.13, 0.07), Vector3(x, 0.29, seen * 0.2), PINK, 0.03, 0.65)
		for i in n + 1:   # turned brass posts
			var x := -length * 0.5 + length * float(i) / n
			k.lathe(_pts([0, 0, 0.1, 0, 0.1, 0.04, 0.045, 0.11, 0.045, 0.44, 0.075, 0.48, 0.045, 0.52, 0, 0.52]), Vector3(x, 0.57, 0), BRASS)
			k.ball(0.095, Vector3(x, 1.14, 0), BRASS.lightened(0.1))
		k.tube(PackedVector3Array([Vector3(-length * 0.5, 1.06, 0), Vector3(length * 0.5, 1.06, 0)]), 0.05, BRASS, 0.0, -1.0, true)
		if seen > 0.0:   # little telescopes for the guests, pointing at the sky
			var count := maxi(1, roundi(length / 5.0))
			for i in count:
				_viewer(k, Vector3(-length * 0.5 + (i + 0.5) * length / count + 0.8 * length / n, 0.57, -0.02), 0.5 * (i % 3 - 1)), Vector3.ZERO, root, true, true)


## A small telescope on a brass stand. It looks out over the rail.
func _viewer(k: PropKit, at: Vector3, turn: float) -> void:
	k.push(at, Vector3(0, turn, 0))
	k.cyl(0.05, 0.04, 0.62, Vector3(0, 0.31, 0), BRASS)
	k.ball(0.075, Vector3(0, 0.64, 0), BRASS.lightened(0.1))
	k.push(Vector3(0, 0.74, 0.0), Vector3(-0.95, 0, 0))   # up and away
	k.lathe(_pts([0, -0.42, 0.055, -0.42, 0.07, -0.34, 0.045, -0.3, 0.085, -0.28, 0.095, 0.1, 0.115, 0.14, 0.125, 0.42, 0.1, 0.42, 0, 0.4]), Vector3.ZERO, SHELL)
	k.torus(0.095, 0.02, Vector3(0, 0.1, 0), BRASS)
	k.torus(0.12, 0.022, Vector3(0, 0.41, 0), BRASS)
	k.pop()
	k.pop()


const ARCH_W := 1.85
const ARCH_H := 1.95

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "OrreryGate"
	airlock.add_child(root)
	# A low brass arch (so the queue shows) with planets sliding along it.
	prop("Arch", func(k: PropKit) -> void:
		k.rough = 0.4
		var arch := PackedVector3Array()
		var strip := PackedVector3Array()
		for i in 15:
			var a := PI * i / 14.0
			arch.append(Vector3(cos(a) * ARCH_W, sin(a) * ARCH_H, 0))
			strip.append(Vector3(cos(a) * (ARCH_W - 0.13), sin(a) * (ARCH_H - 0.13), 0.02))
		k.tube(arch, 0.09, BRASS)
		k.tube(strip, 0.035, PINK, 0.9)
		for s in [-1.0, 1.0]:
			k.lathe(_pts([0, 0, 0.44, 0, 0.44, 0.14, 0.34, 0.2, 0.34, 0.5, 0.42, 0.56, 0.4, 0.66, 0, 0.7]), Vector3(s * ARCH_W, 0, 0), DECK)
			k.torus(0.4, 0.035, Vector3(s * ARCH_W, 0.6, 0), BRASS)
			k.plate(PropKit.star(5, 0.13, 0.06), 0.05, Vector3(s * ARCH_W, 0.35, 0.34), Color("#FFE9A8"), 0.015, 0.7), Vector3.ZERO, root, false, true)
	for i in 3:
		_planets.append(prop("Planet%d" % i, func(k: PropKit) -> void:
			k.rough = 0.5
			k.ball(0.2 + 0.02 * i, Vector3.ZERO, ORBS[i], Vector3.ONE, 0.12)
			if i == 1:
				k.torus(0.33, 0.035, Vector3.ZERO, SHELL, 0.1, Vector3(0.5, 0, 0.35), Vector3(1, 0.4, 1))
			else:
				for y: float in [-0.07, 0.06]:
					k.torus(sqrt(0.04 - y * y) + 0.004, 0.022, Vector3(0, y, 0), ORBS[i].darkened(0.18), 0.08, Vector3.ZERO, Vector3(1, 0.7, 1)), Vector3(0, ARCH_H, 0), root, false))
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "StarSign"
	root.position = Vector3(0, 1.95, 0.0)  # above the menu boards, so it stays readable
	north.add_child(root)
	prop("Board", func(k: PropKit) -> void:
		k.rough = 0.45
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 1.95, -1.9, -0.13), Vector3(s * 1.95, 2.5, -0.13)]), 0.075, BRASS, 0.0, -1.0, true)
		k.plate(PropKit.rounded(Vector2(5.1, 1.14), 0.52, 6), 0.16, Vector3(0, 2.32, 0), BRASS, 0.05)
		k.plate(PropKit.rounded(Vector2(4.84, 0.88), 0.4, 6), 0.06, Vector3(0, 2.32, 0.075), Color("#2C2560"), 0.02)
		for i in 11:   # bulbs along the frame
			for s in [-1.0, 1.0]:
				k.ball(0.042, Vector3(-2.0 + i * 0.4, 2.32 + s * 0.505, 0.09), Color("#FFF3CF"), Vector3.ONE, 0.9)
		k.plate(PropKit.star(5, 0.36, 0.17), 0.12, Vector3(-2.52, 2.8, 0.06), Color("#FFD76A"), 0.04, 0.25, Vector3(0, 0, 0.2))
		k.plate(PropKit.star(5, 0.17, 0.08), 0.08, Vector3(-2.02, 3.02, 0.02), Color("#FFE9A8"), 0.03, 0.3, Vector3(0, 0, -0.2))
		k.ball(0.27, Vector3(2.5, 2.8, 0.03), PINK, Vector3.ONE, 0.12)
		k.torus(0.42, 0.045, Vector3(2.5, 2.8, 0.03), Color("#FFE3F0"), 0.15, Vector3(0.45, 0, -0.35), Vector3(1, 0.4, 1)), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.32, 0.13), Color("#FFF2F8"), Color("#A23398"), 112, 0.0055)


func _architecture() -> void:
	_observatory(Vector3(5.6, 0, -5.2))
	_outside()


## The big domed telescope (a collider) that slowly turns.
func _observatory(pos: Vector3) -> void:
	obstacle_round(1.7, 2.5, pos)
	var root := Node3D.new()
	root.name = "Observatory"
	root.position = pos
	add_child(root)
	prop("Drum", func(k: PropKit) -> void:
		k.rough = 0.6
		k.lathe(_pts([0, 0, 1.8, 0, 1.8, 0.15, 1.66, 0.21, 1.6, 1.08, 1.74, 1.14, 1.74, 1.28, 0, 1.28]), Vector3.ZERO, SHELL.darkened(0.06))
		k.lathe(_pts([0, 0, 1.83, 0, 1.83, 0.1, 0, 0.1]), Vector3.ZERO, DECK)
		k.torus(1.75, 0.055, Vector3(0, 1.21, 0), BRASS)
		for i in 9:
			var a := TAU * i / 9.0 - 0.5
			k.push(Vector3(sin(a) * 1.63, 0.0, cos(a) * 1.63), Vector3(0, a, 0))
			if i == 0:   # the door
				k.plate(PropKit.rounded(Vector2(0.72, 1.0), 0.3), 0.1, Vector3(0, 0.5, 0), BRASS, 0.03)
				k.plate(PropKit.rounded(Vector2(0.56, 0.86), 0.24), 0.05, Vector3(0, 0.46, 0.05), Color("#7A5BC7"), 0.02)
				k.ball(0.04, Vector3(0.17, 0.45, 0.09), Color("#FFE9A8"))
			else:
				k.plate(PropKit.circle(0.2), 0.07, Vector3(0, 0.67, 0), BRASS, 0.025)
				k.plate(PropKit.circle(0.145), 0.03, Vector3(0, 0.67, 0.035), Color("#FFE3A0"), 0.01, 0.75)
			k.pop(), Vector3.ZERO, root)
	_scope = Node3D.new()
	_scope.name = "Turning"
	_scope.position.y = 1.28
	root.add_child(_scope)
	prop("Dome", func(k: PropKit) -> void:
		k.rough = 0.45
		var shell := PackedVector2Array()
		for i in 10:
			var el := PI * 0.5 * i / 9.0
			shell.append(Vector2(1.7 * cos(el), 1.5 * sin(el)))
		var skin: Array[Color] = [SHELL, SHELL.darkened(0.09), SHELL, SHELL.darkened(0.09), SHELL, SHELL.darkened(0.09), Color(0, 0, 0, 0), SHELL.darkened(0.09)]
		k.gores(shell, 8, Vector3.ZERO, skin, Vector3(0, PI / 8.0, 0), 0.0, 6)
		k.ball(1.62, Vector3.ZERO, Color("#2A2358"), Vector3(1, 0.88, 1))   # dark inside
		for s in [-1.0, 1.0]:   # brass edges of the opening
			var edge := PackedVector3Array()
			for i in 10:
				var el := PI * 0.5 * i / 9.0
				edge.append(Vector3(sin(s * PI / 8.0) * cos(el) * 1.71, 1.51 * sin(el), cos(PI / 8.0) * cos(el) * 1.71))
			k.tube(edge, 0.05, BRASS)
		k.ball(0.11, Vector3(0, 1.55, 0), BRASS)
		k.push(Vector3(0, 0.62, 0.55), Vector3(0.86, 0, 0))
		k.lathe(_pts([0, -0.5, 0.27, -0.5, 0.27, 0.42, 0.33, 0.47, 0.33, 1.05, 0.39, 1.1, 0.41, 1.44, 0.33, 1.44, 0.31, 1.32, 0, 1.32]), Vector3.ZERO, Color("#F6F3FF"))
		for y: float in [0.45, 1.08]:
			k.torus(0.34 if y < 1.0 else 0.385, 0.035, Vector3(0, y, 0), BRASS)
		k.torus(0.37, 0.05, Vector3(0, 1.43, 0), BRASS)
		k.ball(0.31, Vector3(0, 1.33, 0), Color("#7FD8FF"), Vector3(1, 0.3, 1), 0.35)
		k.ball(0.07, Vector3(-0.1, 1.42, -0.08), Color.WHITE, Vector3(1, 0.4, 1), 0.6)
		k.pop(), Vector3.ZERO, _scope)


func _outside() -> void:
	var galaxy := MeshInstance3D.new()
	galaxy.name = "Galaxy"
	var qm := QuadMesh.new()
	qm.size = Vector2(38, 38)
	galaxy.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = GALAXY_SHADER
	m.render_priority = -90  # just in front of the stars
	galaxy.material_override = m
	galaxy.position = Vector3(0.5, -10.0, -60)
	galaxy.extra_cull_margin = 40.0
	galaxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(galaxy)
	prop("Dishes", func(k: PropKit) -> void:
		_dish(k, Vector3(-12.6, 0, -11.0), 0.55, 1.15)
		_dish(k, Vector3(11.4, 0, -12.0), -0.45, 1.0)
		_dish(k, Vector3(-14.4, 0, 4.6), 0.9, 0.85))
	prop("Rocks", func(k: PropKit) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 31
		for i in 16:
			var a := TAU * i / 16.0 + 0.1
			var at := Vector3(cos(a) * rng.randf_range(12.2, 14.5), -0.05, sin(a) * rng.randf_range(10.4, 12.6))
			if at.z > 7.0 and absf(at.x) < 6.5:
				continue
			k.rough = 0.95
			k.rock(rng.randf_range(0.35, 0.6), at, Color("#5B4F96").lightened(0.06 * (i % 3)), Vector3(1.25, 0.8, 1), i, a)
			if i % 2 == 0:
				k.rough = 0.3
				for j in 3:
					k.crystal(0.13, 0.5 + 0.22 * j, at + Vector3(0.45 + 0.16 * j, 0, 0.3 - 0.12 * j), ORBS[(i / 2) % 3], 0.18, Vector3(0.1, 0, 0.35 - 0.35 * j)))
	_camp(Vector3(13.2, 0, 3.4))
	var spots: Array[Vector3] = [Vector3(-8.2, 1.9, -12.6), Vector3(-5.4, 2.7, -14.4), Vector3(8.0, 2.4, -14.6), Vector3(-13.2, 2.0, -3.6), Vector3(14.0, 2.2, -4.4)]
	for i in spots.size():
		_floating.append(prop("Drifter", func(k: PropKit) -> void:
			k.rough = 0.95
			k.rock(0.42 + 0.1 * (i % 3), Vector3.ZERO, Color("#6D5FAE"), Vector3(1.2, 0.85, 1), i, i)
			k.rough = 0.3
			for j in 3:
				k.crystal(0.1, 0.42, Vector3(0.12 * (j - 1), 0.26, 0.05), ORBS[i % 3], 0.25, Vector3(0.1, 0, -0.45 * (j - 1))), spots[i], null, true, false))


## A radio dish listening to the stars.
func _dish(k: PropKit, at: Vector3, turn: float, s: float) -> void:
	k.rough = 0.5
	SceneProps.dish_mast(k, at, s, DECK.lightened(0.18), BRASS)
	SceneProps.dish_bowl(k, at, turn, s, SHELL, PINK, PINK)


## A stargazer's camp: a striped tent, a rug and a telescope.
func _camp(at: Vector3) -> void:
	prop("Camp", func(k: PropKit) -> void:
		k.rough = 0.9
		var cloth: Array[Color] = [Color("#7A5BC7"), Color("#F5EFFF")]
		k.gores(_pts([1.25, 0, 0.75, 0.75, 0.32, 1.45, 0.06, 2.0, 0, 2.02]), 8, Vector3.ZERO, cloth)
		k.ball(0.1, Vector3(0, 2.06, 0), BRASS)
		k.plate(PackedVector2Array([Vector2(-0.38, 0), Vector2(0.38, 0), Vector2(0, 1.15)]), 0.05, Vector3(-0.85, 0.0, 0.72), Color("#2C2560"), 0.01, 0.0, Vector3(-0.5, -0.86, 0))
		k.cyl(0.75, 0.75, 0.05, Vector3(-1.75, 0.02, 1.1), PINK)
		k.cyl(0.55, 0.55, 0.06, Vector3(-1.75, 0.025, 1.1), Color("#FFE3F0"))
		for i in 3:
			var a := TAU * i / 3.0
			k.tube(PackedVector3Array([Vector3(-1.75 + cos(a) * 0.3, 0, 1.1 + sin(a) * 0.3), Vector3(-1.75, 0.75, 1.1)]), 0.03, BRASS, 0.0, -1.0, true)
		_viewer(k, Vector3(-1.75, 0.2, 1.1), 0.5), at)


func _fx() -> void:
	particles(26, 4.0, Vector3(10, 2.0, 8), Vector3(0, 3.0, 0), Color(1.0, 0.85, 1.0, 1.0), 0.07, Vector3(0, -0.05, 0), 180.0, 1.5)


func _animate(delta: float) -> void:
	if _scope:
		_scope.rotation.y = sin(_t * 0.15) * 0.7
	for i in _planets.size():   # they rise from one foot of the arch and set in the other
		var a := PI * fposmod(_t * 0.045 + i / 3.0, 1.0)
		_planets[i].position = Vector3(-cos(a) * ARCH_W, 0.25 + sin(a) * (ARCH_H - 0.25), 0.06)
	for i in _floating.size():
		_floating[i].position.y += cos(_t * 0.6 + i * 1.4) * 0.12 * delta
		_floating[i].rotation.y = _t * 0.12 + i
