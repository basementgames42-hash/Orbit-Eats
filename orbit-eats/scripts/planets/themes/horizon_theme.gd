extends PlanetTheme
## Event Horizon: the last diner before the black hole. A dark glass deck
## with rings of light sinking towards the hole, low chrome walls with
## glowing panels, an airlock gate, a neon sign, gravity anchors and black
## crystals outside, and the black hole itself filling the sky behind the
## kitchen. Wormholes come from Wormholes.

const CHROME := Color("#C6CBDD")
const HULL := Color("#433D6B")
const GLOW := Color("#FFB08A")
const VIOLET := Color("#A06BF0")

const FACE_CAMERA := """
void vertex() {
	vec4 centre = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xy + VERTEX.xy, centre.z, 1.0);
}
"""

## The hole itself: a black ball that hides the stars.
const HOLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
""" + FACE_CAMERA + """
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.015, 0.01, 0.03);
	ALPHA = smoothstep(0.325, 0.305, r);
}
"""

## Hot gas falling in: a flat disc seen nearly edge on, whose far side is
## bent up and over the hole.
const DISC_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
""" + FACE_CAMERA + """
vec3 heat(float k) {
	vec3 c = mix(vec3(1.0, 0.92, 0.74), vec3(1.0, 0.56, 0.26), smoothstep(0.0, 0.4, k));
	return mix(c, vec3(0.66, 0.26, 0.9), smoothstep(0.35, 1.0, k));
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	p = vec2(p.x * 0.966 - p.y * 0.259, p.y * 0.966 + p.x * 0.259);
	float t = mod(TIME, 628.3185);
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 col = vec3(1.0, 0.9, 0.78) * exp(-pow((r - 0.325) / 0.014, 2.0)) * 0.9;
	// Light bent round the hole.
	float bent = smoothstep(0.32, 0.35, r) * exp(-(r - 0.34) * 9.0) * (0.55 + 0.35 * sin(a));
	col += heat((r - 0.33) * 2.6) * bent * (0.85 + 0.15 * sin(a * 5.0 - t * 0.8 + r * 40.0));
	// The near side of the disc, crossing in front.
	vec2 q = vec2(p.x, p.y * 6.2);
	float rq = length(q);
	float aq = atan(q.y, q.x);
	float band = smoothstep(0.34, 0.44, rq) * smoothstep(0.98, 0.42, rq);
	float behind = mix(1.0, smoothstep(0.315, 0.33, r), step(0.0, p.y));
	float streaks = 0.72 + 0.28 * sin(aq * 3.0 + rq * 34.0 - t * 1.4) * sin(aq * 2.0 - rq * 17.0 - t * 0.9);
	col += heat((rq - 0.36) * 1.5) * band * behind * streaks * 1.15;
	ALBEDO = col * (1.0 - 0.28 * p.x) * smoothstep(1.0, 0.8, r);
}
"""

var _rings: Node3D
var _floating: Array[Node3D] = []


func _floor_mode() -> int:
	return 11


func _floor_colors() -> Array[Color]:
	return [Color("#38345E"), Color("#403B69"), Color("#211D3B"), GLOW]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	prop("Hull", func(k: PropKit) -> void:
		k.rough = 0.45
		k.box(Vector3(length + 0.3, 0.86, 0.42), Vector3(0, 0.43, 0), HULL, 0.07)
		k.box(Vector3(length + 0.4, 0.13, 0.56), Vector3(0, 0.92, 0), CHROME, 0.055)
		k.box(Vector3(length + 0.34, 0.07, 0.48), Vector3(0, 0.09, 0), VIOLET, 0.03, 0.55)
		var n := maxi(2, roundi(length / 1.9))
		for i in n:
			var x := -length * 0.5 + (i + 0.5) * length / n
			k.plate(PropKit.rounded(Vector2(length / n - 0.55, 0.36), 0.16), 0.07, Vector3(x, 0.52, seen * 0.2), CHROME.darkened(0.22), 0.025, 0.0, Vector3(0, 0.0 if seen > 0.0 else PI, 0))
			k.plate(PropKit.rounded(Vector2(length / n - 0.69, 0.23), 0.11), 0.05, Vector3(x, 0.52, seen * 0.225), GLOW, 0.02, 0.6, Vector3(0, 0.0 if seen > 0.0 else PI, 0))
		for i in n + 1:   # ribs, every other one with a lamp
			var x := -length * 0.5 + length * float(i) / n
			k.box(Vector3(0.17, 0.98, 0.56), Vector3(x, 0.49, 0), CHROME.darkened(0.1), 0.05)
			if i % 2 == 0:
				k.lathe(_pts([0, 0, 0.1, 0, 0.08, 0.07, 0, 0.07]), Vector3(x, 0.97, 0), HULL)
				k.ball(0.085, Vector3(x, 1.1, 0), VIOLET.lightened(0.15), Vector3.ONE, 0.8), Vector3.ZERO, root, true, true)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "AirlockGate"
	airlock.add_child(root)
	prop("Airlock", func(k: PropKit) -> void:   # low, so it doesn't block the view
		k.rough = 0.4
		var frame := PackedVector3Array()
		var light := PackedVector3Array()
		for c: Vector2 in [Vector2(-1.95, 0), Vector2(-1.95, 1.15), Vector2(-1.25, 1.95), Vector2(1.25, 1.95), Vector2(1.95, 1.15), Vector2(1.95, 0)]:
			frame.append(Vector3(c.x, c.y, 0))
			light.append(Vector3(c.x * 0.895, maxf(c.y - 0.2, 0.0), 0.05))
		for i in frame.size() - 1:
			k.tube(PackedVector3Array([frame[i], frame[i + 1]]), 0.19, CHROME, 0.0, -1.0, true, 8)
			k.tube(PackedVector3Array([light[i], light[i + 1]]), 0.04, GLOW, 1.0, -1.0, true)
		for i in range(1, frame.size() - 1):
			k.ball(0.215, frame[i], CHROME.darkened(0.12))
		for s in [-1.0, 1.0]:
			k.lathe(_pts([0, 0, 0.4, 0, 0.4, 0.12, 0.28, 0.24, 0, 0.26]), Vector3(s * 1.95, 0, 0), HULL)
			k.box(Vector3(0.3, 0.42, 0.16), Vector3(s * 1.95, 0.72, 0.16), HULL, 0.04)
			k.box(Vector3(0.2, 0.09, 0.03), Vector3(s * 1.95, 0.8, 0.245), Color("#8CFFB4"), 0.01, 0.9)
			k.box(Vector3(0.2, 0.05, 0.03), Vector3(s * 1.95, 0.65, 0.245), GLOW, 0.01, 0.6)
		k.plate(PropKit.rounded(Vector2(0.9, 0.24), 0.11), 0.12, Vector3(0, 1.95, 0.16), HULL, 0.03)
		for i in 3:
			k.ball(0.055, Vector3(-0.24 + i * 0.24, 1.95, 0.23), Color("#8CFFB4"), Vector3.ONE, 0.9), Vector3.ZERO, root, false, true)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "NeonSign"
	root.position = Vector3(0, 2.0, 0.0)  # above the menu boards, so it stays readable
	north.add_child(root)
	prop("Board", func(k: PropKit) -> void:
		k.rough = 0.4
		for s in [-1.0, 1.0]:
			k.tube(PackedVector3Array([Vector3(s * 1.9, -2.0, -0.14), Vector3(s * 1.9, 2.4, -0.14)]), 0.085, CHROME, 0.0, -1.0, true)
			k.torus(0.13, 0.035, Vector3(s * 1.9, 1.62, -0.14), VIOLET, 0.7)
		k.plate(PropKit.rounded(Vector2(5.2, 1.16), 0.32), 0.16, Vector3(0, 2.32, 0), CHROME, 0.05)
		k.plate(PropKit.rounded(Vector2(4.98, 0.94), 0.24), 0.06, Vector3(0, 2.32, 0.075), Color("#251E48"), 0.02)
		k.push(Vector3(0, 2.32, 0.115), Vector3(PI * 0.5, 0, 0))
		k.tube(PropKit.loop(Vector2(4.86, 0.82), 0.2), 0.03, GLOW, 1.0)
		k.pop()
		# A little black hole on top.
		k.torus(0.44, 0.075, Vector3(0, 3.02, 0.02), GLOW, 0.75, Vector3(0.34, 0, 0.2), Vector3(1, 0.35, 1))
		k.ball(0.25, Vector3(0, 3.02, 0.02), Color("#151028"))
		k.torus(0.262, 0.026, Vector3(0, 3.02, 0.02), Color("#FFE2BD"), 1.0, Vector3(PI * 0.5, 0, 0)), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.32, 0.13), Color("#FFF1E6"), Color("#7B3FD6"), 112, 0.0055)


func _architecture() -> void:
	_outside()


func _outside() -> void:
	_black_hole(Vector3(-6.0, -9.0, -54))
	# Gravity anchors: masts whose rings float up and down.
	var masts: Array[Vector3] = [Vector3(-12.8, 0, -10.2), Vector3(-5.4, 0, -13.2), Vector3(6.4, 0, -13.0), Vector3(12.8, 0, -9.8), Vector3(-13.8, 0, 2.2), Vector3(13.8, 0, 1.6)]
	prop("Anchors", func(k: PropKit) -> void:
		k.rough = 0.4
		for i in masts.size():
			var tall := 2.9 + 0.5 * (i % 2)
			k.push(masts[i])
			k.lathe(_pts([0, 0, 0.75, 0, 0.7, 0.16, 0.36, 0.3, 0.2, 0.7, 0.15, tall, 0.24, tall + 0.08, 0.16, tall + 0.24, 0, tall + 0.26]), Vector3.ZERO, HULL.lightened(0.12))
			for j in 3:
				var a := TAU * j / 3.0 + i
				k.tube(PackedVector3Array([Vector3(cos(a) * 0.95, 0, sin(a) * 0.95), Vector3(cos(a) * 0.6, 0.3, sin(a) * 0.6), Vector3(cos(a) * 0.18, 0.75, sin(a) * 0.18)]), 0.08, CHROME)
			k.crystal(0.17, 0.5, Vector3(0, tall + 0.2, 0), VIOLET.lightened(0.1), 0.6)
			k.pop())
	_rings = prop("AnchorRings", func(k: PropKit) -> void:
		k.rough = 0.35
		for i in masts.size():
			for j in 2:
				k.torus(0.5 - 0.12 * j, 0.06, masts[i] + Vector3(0, 1.45 + 0.72 * j, 0), CHROME if j == 0 else GLOW, 0.0 if j == 0 else 0.6))
	prop("BlackCrystals", func(k: PropKit) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		for i in 18:
			var a := TAU * i / 18.0 + 0.2
			var at := Vector3(cos(a) * rng.randf_range(12.0, 14.8), -0.05, sin(a) * rng.randf_range(10.2, 12.8))
			if at.z > 7.0 and absf(at.x) < 6.5:
				continue
			k.rough = 0.9
			k.rock(rng.randf_range(0.32, 0.55), at, Color("#4A4172").lightened(0.05 * (i % 3)), Vector3(1.3, 0.75, 1), i, a)
			k.rough = 0.25
			var tint := VIOLET.darkened(0.25) if i % 3 else GLOW.darkened(0.1)
			for j in 4:
				k.crystal(0.12 + 0.05 * (j % 2), 0.45 + 0.24 * (j % 3), at + Vector3(0.4 * cos(j * 1.7), 0, 0.35 + 0.15 * sin(j * 1.7)), tint.darkened(0.1 * (j % 2)), 0.14, Vector3(0.3 * sin(j * 2.0), 0, 0.4 * cos(j * 2.0))))
	# Rocks drifting over the rim, on their way in.
	var spots: Array[Vector3] = [Vector3(-9.0, 2.2, -12.8), Vector3(1.6, 3.6, -16.8), Vector3(4.4, 3.0, -15.6), Vector3(9.4, 2.4, -13.4), Vector3(-13.6, 1.8, -3.4), Vector3(13.6, 2.0, -3.8)]
	for i in spots.size():
		_floating.append(prop("Drifter", func(k: PropKit) -> void:
			k.rough = 0.9
			k.rock(0.36 + 0.09 * (i % 3), Vector3.ZERO, Color("#5B5088"), Vector3(1.25, 0.85, 1), i, i)
			k.rock(0.17, Vector3(0.55, 0.1, 0.12), Color("#6A5E9A"), Vector3.ONE, i + 1, i)
			k.rock(0.12, Vector3(-0.5, -0.12, 0.2), Color("#6A5E9A"), Vector3.ONE, i + 2, i), spots[i], null, true, false))


## The black hole, hanging in the sky behind the kitchen.
func _black_hole(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "BlackHole"
	root.position = at
	add_child(root)
	for code: String in [HOLE_SHADER, DISC_SHADER]:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(36, 36)
		mi.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = code
		m.render_priority = -90 if code == HOLE_SHADER else -89  # in front of the stars, behind everything else
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 40.0
		root.add_child(mi)


func _fx() -> void:
	particles(22, 6.0, Vector3(10, 1.5, 8), Vector3(0, 1.8, 0), Color(1.0, 0.82, 0.76, 1.0), 0.07, Vector3(-0.1, 0.05, -0.35), 15.0, 1.2)


func _animate(delta: float) -> void:
	if _rings:
		_rings.position.y = 0.12 * sin(_t * 1.3)
	for i in _floating.size():
		_floating[i].position.y += cos(_t * 0.6 + i * 1.4) * 0.12 * delta
		_floating[i].rotation.y = _t * 0.15 + i
