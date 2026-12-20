extends PlanetTheme
## Prism Peak: a diner in a glittering crystal cavern. Rough rock walls
## studded with glowing crystal clusters, a geode arch at the gate, a
## crystal-lettered sign, stalagmites in the corners, and snowy crystal
## peaks outside under an aurora. The giant prism and its beams come from
## PrismBeams.

const ROCK := Color("#4A4E69")
const ROCK_LIGHT := Color("#6D6A8A")
const CRYSTALS := [Color("#A2D2FF"), Color("#FFAFCC"), Color("#CDB4DB"), Color("#B9FBC0")]

var _clusters: Array[Node3D] = []
var _aurora: MeshInstance3D


func _floor_mode() -> int:
	return 9


func _floor_colors() -> Array[Color]:
	return [Color("#B8C0FF"), Color("#C8B6FF"), Color("#3F3D56"), Color.WHITE]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	var n := maxi(2, int(length / 0.9))
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		var h := rng.randf_range(1.0, 1.7)
		ball(root, rng.randf_range(0.5, 0.65), Vector3(x, h * 0.5, -0.1), mat(ROCK if i % 2 else ROCK_LIGHT, 0.0, 0.9), Vector3(1.0, h, 0.7))
		if rng.randf() < 0.45:
			_cluster(root, Vector3(x + rng.randf_range(-0.2, 0.2), h * 0.75, 0.3), rng.randf_range(0.6, 1.0), CRYSTALS[rng.randi() % 4])


func _cluster(parent: Node3D, pos: Vector3, s: float, c: Color) -> void:
	var cl := Node3D.new()
	cl.position = pos
	parent.add_child(cl)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var shard := cyl(cl, 0.0, 0.09 * s, (0.5 + 0.2 * (k % 2)) * s, Vector3(cos(a) * 0.06, 0.2 * s, sin(a) * 0.06), mat(c, 1.6, 0.1), 5, false)
		shard.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	_clusters.append(cl)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "GeodeArch"
	airlock.add_child(root)
	for k in 11:
		var a := PI * k / 10.0
		var p := Vector3(cos(a) * 1.7, sin(a) * 2.8, 0)
		ball(root, 0.3, p, mat(ROCK, 0.0, 0.9), Vector3(1, 1, 0.8))
		var shard := cyl(root, 0.0, 0.12, 0.6, p * 0.88 + Vector3(0, 0, 0.2), mat(CRYSTALS[k % 4], 1.8, 0.1), 5, false)
		shard.rotation.z = a - PI * 0.5 + PI
	root.scale = Vector3(1, 0.5, 0.7)  # a low arch, so it doesn't block the view
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "CrystalSign"
	root.position = Vector3(0, 0, 0.35)
	north.add_child(root)
	box(root, Vector3(5.0, 0.95, 0.18), Vector3(0, 2.3, 0), mat(Color("#2B2D42"), 0.0, 0.3))
	label(root, "ORBIT EATS", Vector3(0, 2.3, 0.1), Color("#E0F2FF"), Color("#5E60CE"), 110, 0.0055)
	for x in [-2.7, 2.7]:
		_cluster(root, Vector3(x, 1.95, 0.05), 1.3, CRYSTALS[0 if x < 0 else 1])


func _architecture() -> void:
	for p in [Vector3(-9.2, 0, -7.4), Vector3(9.2, 0, -7.3), Vector3(-9.3, 0, 3.6), Vector3(9.3, 0, 7.2)]:
		_stalagmite(p)
	_outside()


func _stalagmite(pos: Vector3) -> void:
	obstacle_round(0.5, 1.6, pos)
	cyl(self, 0.05, 0.5, 1.8, pos + Vector3(0, 0.9, 0), mat(ROCK_LIGHT, 0.0, 0.9), 7)
	cyl(self, 0.03, 0.3, 1.0, pos + Vector3(0.45, 0.5, 0.2), mat(ROCK, 0.0, 0.9), 7)
	_cluster(self, pos + Vector3(-0.3, 0.2, 0.35), 1.0, CRYSTALS[int(absf(pos.x + pos.z)) % 4])


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 8:
		var p := Vector3(-16.0 + i * 4.5, 0, -13.5 - rng.randf() * 3.0)
		var h := rng.randf_range(4.0, 8.0)
		cyl(self, 0.0, rng.randf_range(2.0, 3.0), h, p + Vector3(0, h * 0.5, 0), mat(Color("#5A5A8A"), 0.0, 0.8), 6)
		cyl(self, 0.0, 0.8, 1.4, p + Vector3(0, h - 0.5, 0), mat(Color("#F1F5FF")), 6, false)
		if i % 2 == 0:
			var big := cyl(self, 0.0, 0.7, 3.2, p + Vector3(2.0, 1.6, 2.0), mat(CRYSTALS[i % 4], 1.4, 0.1), 5)
			big.rotation.z = 0.25
	# Aurora ribbon in the sky.
	_aurora = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(46, 7)
	_aurora.mesh = qm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	float wave = sin(UV.x * 9.0 + TIME * 0.6) * 0.12 + sin(UV.x * 23.0 - TIME) * 0.05;
	float band = smoothstep(0.0, 0.25, UV.y - 0.3 - wave) * smoothstep(0.75, 0.4, UV.y - wave);
	vec3 c = mix(vec3(0.3, 1.0, 0.7), vec3(0.7, 0.4, 1.0), UV.x);
	ALBEDO = c * band * 0.6;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_aurora.material_override = m
	_aurora.position = Vector3(0, 12, -24)
	add_child(_aurora)


func _fx() -> void:
	particles(30, 5.0, Vector3(10, 1.5, 8), Vector3(0, 1.8, 0), Color(0.85, 0.9, 1.0, 1.0), 0.035, Vector3(0, 0.08, 0), 180.0, 4.0)


func _animate(_delta: float) -> void:
	for i in _clusters.size():
		_clusters[i].scale = Vector3.ONE * (1.0 + 0.04 * sin(_t * 2.0 + i))
