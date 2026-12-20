extends PlanetTheme
## Event Horizon: the last diner before the black hole. A sleek black-glass
## station deck with light rings warping toward the east, low chrome walls
## with glowing panels, a hexagonal airlock gate, a holographic sign, and
## outside, a huge black hole with a swirling accretion disc. Wormholes come
## from Wormholes.

const CHROME := Color("#ADB5BD")
const GLOW := Color("#FFB4A2")
const DARK := Color("#14151F")

var _disc: MeshInstance3D
var _holo: Label3D


func _floor_mode() -> int:
	return 11


func _floor_colors() -> Array[Color]:
	return [Color("#1B1D2A"), Color("#22253A"), Color("#0B0C12"), GLOW]


func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	box(root, Vector3(length, 1.0, 0.3), Vector3(0, 0.5, -0.1), mat(Color("#2B2D42"), 0.0, 0.3))
	box(root, Vector3(length, 0.08, 0.36), Vector3(0, 1.02, -0.1), mat(CHROME, 0.0, 0.2))
	var n := maxi(1, int(length / 2.0))
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		box(root, Vector3(1.4, 0.4, 0.03), Vector3(x, 0.55, 0.06), mat(GLOW, 1.2), 0.0, false)
	box(root, Vector3(length, 0.03, 0.03), Vector3(0, 0.12, 0.07), mat(Color("#7B2CBF"), 2.0), 0.0, false)


func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "HexGate"
	airlock.add_child(root)
	for k in 6:
		var a := TAU * k / 6.0
		var seg := box(root, Vector3(1.8, 0.22, 0.4), Vector3(cos(a) * 1.55, 1.55 + sin(a) * 1.55, 0), mat(CHROME, 0.0, 0.2))
		seg.rotation.z = a + PI * 0.5
	var glow := ring(root, 1.3, 1.38, Vector3(0, 1.55, 0.1), mat(GLOW, 2.5))
	glow.rotation.x = PI * 0.5
	root.scale = Vector3(1, 0.6, 1)  # low, so it doesn't block the view
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "HoloSign"
	root.position = Vector3(0, 0.5, 0.3)  # above the stalls, so it stays readable
	north.add_child(root)
	box(root, Vector3(4.4, 0.12, 0.5), Vector3(0, 1.3, 0.1), mat(CHROME, 0.0, 0.2))
	box(root, Vector3(4.2, 0.03, 0.4), Vector3(0, 1.37, 0.1), mat(GLOW, 2.5), 0.0, false)
	_holo = label(root, "ORBIT EATS", Vector3(0, 2.2, 0.1), Color("#FFE5DC"), Color("#9D4EDD"), 100, 0.0055)


func _architecture() -> void:
	_outside()


func _outside() -> void:
	var root := Node3D.new()
	root.name = "BlackHole"
	root.position = Vector3(30, 6, -6)
	add_child(root)
	var hole := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 6.0
	sm.height = 12.0
	hole.mesh = sm
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color.BLACK
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hole.material_override = hm
	root.add_child(hole)
	_disc = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(34, 34)
	_disc.mesh = qm
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float a = atan(p.y, p.x);
	float swirl = sin(a * 4.0 + r * 18.0 - TIME * 2.0) * 0.5 + 0.5;
	float band = smoothstep(0.35, 0.45, r) * smoothstep(1.0, 0.6, r);
	vec3 c = mix(vec3(1.0, 0.85, 0.6), vec3(1.0, 0.35, 0.2), smoothstep(0.4, 0.9, r));
	ALBEDO = c * band * (0.45 + 0.55 * swirl) * 1.3;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_disc.material_override = m
	_disc.rotation = Vector3(-1.25, 0, 0.2)
	root.add_child(_disc)
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Debris drifting toward it.
	particles(30, 8.0, Vector3(4, 3, 10), Vector3(14, 3, -6), Color(1.0, 0.75, 0.6, 1.0), 0.06, Vector3(2.0, 0, 0), 10.0, 2.0)


func _fx() -> void:
	particles(20, 5.0, Vector3(10, 1.5, 8), Vector3(0, 2.0, 0), Color(1.0, 0.8, 0.75, 1.0), 0.03, Vector3(0.3, 0, 0), 30.0, 3.0)


func _animate(_delta: float) -> void:
	if _disc:
		_disc.rotation.y += 0.002
	if _holo:
		_holo.modulate.a = 0.85 + 0.15 * sin(_t * 9.0)
