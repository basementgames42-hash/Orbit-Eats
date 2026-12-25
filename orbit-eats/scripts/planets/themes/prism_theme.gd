extends PlanetTheme
## Prism Peak: a diner in a glittering crystal cavern. Rough rock walls
## studded with glowing crystal clusters, a geode arch at the gate, a
## crystal-lettered sign, stalagmites in the corners, and snowy crystal
## peaks outside under an aurora. The giant prism and its beams come from
## PrismBeams.

const ROCK := Color("#5B5F86")
const ROCK_LIGHT := Color("#7C7BA6")
const CRYSTALS: Array[Color] = [Color("#7CC4FF"), Color("#FF93C2"), Color("#B48CF2"), Color("#7FE8B4")]

const AURORA_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float t = mod(TIME, 628.3185);
	float wave = sin(UV.x * 9.0 + t * 0.4) * 0.1 + sin(UV.x * 21.0 - t * 0.7) * 0.035;
	float y = 1.0 - UV.y - wave - 0.16;
	float band = smoothstep(0.0, 0.1, y) * smoothstep(0.75, 0.05, y);
	float rays = 0.72 + 0.28 * sin(UV.x * 90.0 + sin(UV.x * 17.0 + t * 0.5) * 3.0);
	vec3 c = mix(vec3(0.25, 0.95, 0.7), vec3(0.65, 0.4, 1.0), clamp(y * 1.6, 0.0, 1.0));
	ALBEDO = c * band * rays * 0.6 * smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
}
"""

var _sparkles: Array[Node3D] = []


func _floor_mode() -> int:
	return 9


func _floor_colors() -> Array[Color]:
	return [Color("#A3ACEE"), Color("#B5A1F0"), Color("#3F3D56"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	prop("CaveWall", func(k: PropKit) -> void:
		k.rough = 0.95
		var n := maxi(2, roundi(length / 0.85))
		for i in n:
			var x := -length * 0.5 + (i + 0.5) * length / n
			var h := rng.randf_range(0.55, 0.78)
			k.rock(0.62, Vector3(x, h * 0.62, 0), ROCK.lerp(ROCK_LIGHT, rng.randf() * 0.6), Vector3(1.05, h * 1.7, 0.72), rng.randi() % 5, rng.randf() * TAU)
			k.rock(0.34, Vector3(x + rng.randf_range(-0.3, 0.3), 0.16, seen * 0.36), ROCK_LIGHT.lightened(rng.randf() * 0.08), Vector3(1.2, 0.85, 0.8), rng.randi() % 5, rng.randf() * TAU)
		k.rough = 0.3
		var gems := maxi(1, roundi(length / 2.1))
		for i in gems:
			var x := -length * 0.5 + (i + 0.3 + rng.randf() * 0.4) * length / gems
			_cluster(k, Vector3(x, rng.randf_range(0.75, 1.0), seen * 0.2), rng.randf_range(0.75, 1.1), CRYSTALS[(i + body.get_index()) % 4], seen * 0.35), Vector3.ZERO, root, true, true)


## A spray of crystals; `tilt` leans it towards the camera.
func _cluster(k: PropKit, at: Vector3, s: float, color: Color, tilt: float = 0.0) -> void:
	k.push(at, Vector3(tilt, 0, 0), Vector3.ONE * s)
	k.crystal(0.14, 0.85, Vector3.ZERO, color, 0.22)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		k.crystal(0.085 + 0.02 * (i % 2), 0.44 + 0.12 * (i % 3), Vector3(cos(a) * 0.1, 0, sin(a) * 0.1), color.lightened(0.1 * (i % 3)), 0.18, Vector3(sin(a) * 0.65, 0, -cos(a) * 0.65))
	k.pop()


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "GeodeArch"
	airlock.add_child(root)
	# Half a geode: stone outside, crystals within; low, so the queue shows.
	prop("Geode", func(k: PropKit) -> void:
		k.rough = 0.95
		for i in 13:
			var a := PI * i / 12.0
			var at := Vector3(cos(a) * 1.8, sin(a) * 1.95, 0)
			k.rock(0.36, at, ROCK.lerp(ROCK_LIGHT, 0.5 * (i % 2)), Vector3(1.0, 1.0, 0.95), i % 5, i * 1.7)
		k.rough = 0.3
		for i in 15:
			var a := PI * (i + 0.5) / 15.0
			var at := Vector3(cos(a) * 1.62, sin(a) * 1.77, 0.12 * (1 - 2 * (i % 2)))
			k.crystal(0.1, 0.4 + 0.12 * (i % 3), at, CRYSTALS[i % 4], 0.25, Vector3(0.2 * (1 - 2 * (i % 2)), 0, a + PI * 0.5))
		for s in [-1.0, 1.0]:
			_cluster(k, Vector3(s * 2.15, 0.05, 0.4), 1.0, CRYSTALS[0 if s < 0.0 else 1], 0.2), Vector3.ZERO, root, false, true)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "CrystalSign"
	root.position = Vector3(0, 1.55, 0.0)  # above the menu boards, so it stays readable
	north.add_child(root)
	prop("Slate", func(k: PropKit) -> void:
		for s in [-1.0, 1.0]:
			k.rough = 0.95
			k.tube(PackedVector3Array([Vector3(s * 2.05, -1.5, -0.12), Vector3(s * 2.15, 0.4, -0.12), Vector3(s * 2.05, 2.4, -0.12)]), 0.16, ROCK, 0.0, 0.12)
			for i in 3:
				k.rock(0.3, Vector3(s * (2.55 + 0.08 * i), 2.0 + i * 0.32, -0.02), ROCK_LIGHT.darkened(0.06 * i), Vector3(1, 0.9, 0.8), i, i)
		k.rough = 0.35
		k.plate(PropKit.rounded(Vector2(5.3, 1.14), 0.24), 0.16, Vector3(0, 2.32, 0), Color("#B9A6F2"), 0.05)
		k.plate(PropKit.rounded(Vector2(5.06, 0.9), 0.16), 0.05, Vector3(0, 2.32, 0.075), Color("#2E2C52"), 0.015)
		for s in [-1.0, 1.0]:
			_cluster(k, Vector3(s * 2.62, 2.5, 0.05), 1.15, CRYSTALS[0 if s < 0.0 else 1])
			_cluster(k, Vector3(s * 2.72, 1.9, 0.1), 0.7, CRYSTALS[2 if s < 0.0 else 3], 0.4)
		for i in 5:
			k.crystal(0.09, 0.3 + 0.12 * (i % 2), Vector3((i - 2) * 0.62, 2.82, 0), CRYSTALS[i % 4], 0.22), Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.32, 0.12), Color("#F2F6FF"), Color("#6B4FE0"), 114, 0.0055)


func _architecture() -> void:
	var spots: Array[Vector3] = [Vector3(-9.2, 0, -7.4), Vector3(9.2, 0, -7.3), Vector3(-9.3, 0, 3.6), Vector3(9.3, 0, 7.2)]
	for at in spots:
		obstacle_round(0.5, 1.6, at)
	prop("Stalagmites", func(k: PropKit) -> void:
		for i in spots.size():
			k.rough = 0.95
			var at := spots[i]
			for j in 4:
				var a := TAU * j / 4.0 + i
				k.rock(0.36, at + Vector3(cos(a) * 0.32, 0.12, sin(a) * 0.32), ROCK_LIGHT.darkened(0.07 * (j % 2)), Vector3(1.1, 0.75, 1), j, a)
			k.lathe(_pts([0, 0, 0.42, 0, 0.32, 0.4, 0.2, 0.95, 0.1, 1.45, 0, 1.6]), at, ROCK_LIGHT)
			k.lathe(_pts([0, 0, 0.26, 0, 0.17, 0.4, 0.07, 0.8, 0, 0.9]), at + Vector3(0.42, 0, 0.14), ROCK)
			k.rough = 0.3
			_cluster(k, at + Vector3(-0.3, 0.2, 0.34), 1.05, CRYSTALS[i], 0.2))
	for at in spots:
		_sparkle(at + Vector3(-0.3, 0.75, 0.5))
	_outside()


## A soft glint that swells and fades.
func _sparkle(at: Vector3) -> void:
	var h := PropKit.halo(0.9, Color(0.85, 0.9, 1.0, 0.4))
	h.position = at
	add_child(h)
	_sparkles.append(h)


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	prop("Peaks", func(k: PropKit) -> void:
		for i in 9:
			var at := Vector3(-19.0 + i * 4.8, -0.4, -15.0 - rng.randf() * 3.5)
			var h := rng.randf_range(3.2, 5.2)
			var r := rng.randf_range(2.6, 3.4)
			var turn := rng.randf() * TAU
			k.rough = 0.95
			k.lathe(_pts([0, 0, r, 0, r * 0.72, h * 0.27, r * 0.52, h * 0.5, r * 0.22, h * 0.8, 0, h]), at, Color("#6D6FA8").darkened(rng.randf() * 0.12), 0.0, Vector3(0, turn, 0), 8)
			# Snow that follows the same slope.
			k.lathe(_pts([r * 0.44, h * 0.55, r * 0.5, h * 0.565, r * 0.255, h * 0.8, 0.03, h * 1.03, 0, h * 1.035]), at, Color("#F6F8FF"), 0.0, Vector3(0, turn, 0), 8)
			k.rough = 0.3
			if i % 2 == 0:
				var foot := at + Vector3(2.3, 0, 2.2)
				k.crystal(0.55, 2.7, foot, CRYSTALS[(i / 2) % 4], 0.12, Vector3(0, 0, -0.18))
				k.crystal(0.36, 1.7, foot + Vector3(0.62, 0, 0.3), CRYSTALS[(i / 2) % 4].lightened(0.15), 0.12, Vector3(0.1, 0, -0.5))
				k.crystal(0.3, 1.3, foot + Vector3(-0.55, 0, 0.35), CRYSTALS[(i / 2 + 1) % 4], 0.12, Vector3(0.1, 0, 0.4)), Vector3.ZERO, null, true, false)
	prop("Boulders", func(k: PropKit) -> void:
		for i in 14:
			var a := TAU * i / 14.0 + 0.2
			var at := Vector3(cos(a) * 12.6, 0, sin(a) * 11.4)
			if absf(at.z) > 7.0:
				continue
			k.rough = 0.95
			k.rock(0.6 + 0.2 * (i % 3), at + Vector3(0, 0.12, 0), ROCK.lerp(ROCK_LIGHT, 0.5 * (i % 2)), Vector3(1.25, 0.75, 1), i, a)
			k.rough = 0.3
			_cluster(k, at + Vector3(0.7, 0, 0.5), 1.2 + 0.4 * (i % 2), CRYSTALS[i % 4]))
	# An aurora curtain above the peaks.
	var aurora := MeshInstance3D.new()
	aurora.name = "Aurora"
	var qm := QuadMesh.new()
	qm.size = Vector2(60, 9)
	aurora.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = AURORA_SHADER
	aurora.material_override = m
	aurora.position = Vector3(0, 3.0, -27)
	aurora.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aurora)


func _fx() -> void:
	particles(30, 5.0, Vector3(10, 1.5, 8), Vector3(0, 1.8, 0), Color(0.85, 0.9, 1.0, 1.0), 0.07, Vector3(0, 0.08, 0), 180.0, 1.5)


func _animate(_delta: float) -> void:
	for i in _sparkles.size():
		_sparkles[i].scale = Vector3.ONE * (0.7 + 0.3 * sin(_t * 1.6 + i * 1.9))
