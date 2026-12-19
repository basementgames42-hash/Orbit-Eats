extends PlanetTheme
## Nebula Night: an open-air observatory deck under a swirling pink nebula.
## Dark deck tiles with a glowing star chart, a low brass rail with little
## telescopes, a ring-gate with orbiting planets, a starry sign, the big
## domed telescope in the corner (it slowly turns), and a sky full of
## nebula clouds. Meteor showers, shields and stardust come from
## MeteorStorm.

const BRASS := Color("#C9A227")
const DECK := Color("#2B2D42")
const PINK := Color("#FF8FC0")

var _scope: Node3D
var _orbits: Array[Node3D] = []


func _floor_mode() -> int:
	return 10


func _floor_colors() -> Array[Color]:
	return [Color("#2B2D42"), Color("#33354F"), Color("#14151F"), PINK]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	box(root, Vector3(length, 0.5, 0.3), Vector3(0, 0.25, -0.1), mat(DECK))
	var n := maxi(2, int(length / 1.2))
	for i in n + 1:
		var x := -length * 0.5 + length * float(i) / n
		cyl(root, 0.04, 0.04, 1.0, Vector3(x, 0.75, 0), mat(BRASS, 0.0, 0.3), 8, false)
	cyl(root, 0.05, 0.05, length, Vector3(0, 1.25, 0), mat(BRASS, 0.0, 0.3), 8, false).rotation.z = PI * 0.5
	box(root, Vector3(length, 0.04, 0.05), Vector3(0, 0.52, 0.06), mat(PINK, 2.0), 0.0, false)
	# Little telescopes on the rail.
	var k := maxi(1, int(length / 6.0))
	for i in k:
		var x := -length * 0.5 + (i + 0.5) * length / k
		cyl(root, 0.03, 0.03, 0.4, Vector3(x, 1.45, 0.05), mat(BRASS), 6, false)
		var tube := cyl(root, 0.05, 0.08, 0.6, Vector3(x, 1.72, 0.12), mat(Color("#E0E1DD"), 0.0, 0.3), 10, false)
		tube.rotation.x = 1.0


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "RingGate"
	airlock.add_child(root)
	var tm := TorusMesh.new()
	tm.inner_radius = 1.7
	tm.outer_radius = 1.95
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = tm
	ring_mi.material_override = mat(BRASS, 0.3, 0.3)
	ring_mi.rotation.x = PI * 0.5
	ring_mi.position.y = 1.6
	ring_mi.scale = Vector3(1, 1, 1.0)
	root.add_child(ring_mi)
	var orbit := Node3D.new()
	orbit.position.y = 1.6
	root.add_child(orbit)
	for k in 3:
		var a := TAU * k / 3.0
		ball(orbit, 0.16 + k * 0.04, Vector3(cos(a) * 1.82, sin(a) * 1.82, 0.1), mat([PINK, Color("#9BF6FF"), Color("#FFD166")][k], 1.2), Vector3.ONE, false)
	_orbits.append(orbit)
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "StarSign"
	root.position = Vector3(-4.0, 0, 0.3)
	north.add_child(root)
	cyl(root, 0.06, 0.08, 2.0, Vector3(0, 1.0, 0), mat(BRASS), 8)
	box(root, Vector3(4.0, 0.9, 0.14), Vector3(0, 2.3, 0), mat(Color("#14151F")))
	label(root, "NEBULA NIGHT", Vector3(0, 2.3, 0.08), Color("#FFE5F1"), Color("#B5179E"), 96, 0.0055)
	for i in 10:
		ball(root, 0.04, Vector3(-1.85 + i * 0.41, 2.8, 0.06), mat(Color("#FFFFFF"), 3.0), Vector3.ONE, false)


func _architecture() -> void:
	_telescope(Vector3(5.6, 0, -5.2))
	_outside()


## The big domed telescope (a collider) that slowly turns.
func _telescope(pos: Vector3) -> void:
	obstacle_round(1.7, 2.5, pos)
	var root := Node3D.new()
	root.name = "Observatory"
	root.position = pos
	add_child(root)
	cyl(root, 1.7, 1.75, 1.3, Vector3(0, 0.65, 0), mat(Color("#E0E1DD"), 0.0, 0.5), 24)
	box(root, Vector3(3.6, 0.1, 0.1), Vector3(0, 1.3, 0), mat(BRASS), 0.0, false)
	_scope = Node3D.new()
	_scope.position.y = 1.3
	root.add_child(_scope)
	var dome := ball(_scope, 1.7, Vector3.ZERO, mat(Color("#C0C4CC"), 0.0, 0.3), Vector3(1, 0.85, 1))
	dome.name = "Dome"
	box(_scope, Vector3(0.7, 1.4, 3.5), Vector3(0, 0.9, 0.3), mat(Color("#1B1D2E")), 0.0, false)
	var tube := cyl(_scope, 0.32, 0.4, 2.4, Vector3(0, 1.5, 1.2), mat(Color("#F8F9FA"), 0.0, 0.3), 14)
	tube.rotation.x = 0.9
	ring(_scope, 0.3, 0.42, Vector3(0, 2.3, 2.1), mat(BRASS)).rotation.x = 0.9


func _outside() -> void:
	# Nebula clouds: big soft additive billboards in the sky.
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.4, 0.8, 1.0);
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y); }
void fragment() {
	vec2 p = UV * 4.0 + TIME * 0.02;
	float n = noise(p) * 0.5 + noise(p * 2.1) * 0.3 + noise(p * 4.3) * 0.2;
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = tint.rgb * smoothstep(1.0, 0.2, d) * n * 0.55;
}
"""
	var tints := [Color(1.0, 0.35, 0.75), Color(0.45, 0.35, 1.0), Color(0.3, 0.8, 1.0)]
	for i in 5:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(26, 16)
		q.mesh = qm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("tint", tints[i % 3])
		q.material_override = m
		q.position = Vector3(-18.0 + i * 9.0, 9.0 + (i % 2) * 3.0, -26.0)
		add_child(q)


func _fx() -> void:
	particles(26, 4.0, Vector3(10, 2.0, 8), Vector3(0, 3.0, 0), Color(1.0, 0.85, 1.0, 1.0), 0.03, Vector3(0, -0.05, 0), 180.0, 5.0)


func _animate(_delta: float) -> void:
	if _scope:
		_scope.rotation.y = sin(_t * 0.15) * 0.9
	for o in _orbits:
		o.rotation.z += 0.01
