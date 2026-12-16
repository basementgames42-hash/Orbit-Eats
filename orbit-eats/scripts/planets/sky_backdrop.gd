class_name SkyBackdrop
extends Node3D
## Nimbus Station scenery: a purple-and-orange cloud sea far below the
## platforms, a huge striped gas giant on the horizon, drifting jellyfish-like
## sky creatures, and lightning flashes during a Lightning Rush.

const SEA_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec4 deep : source_color = vec4(0.42, 0.30, 0.58, 1.0);
uniform vec4 light : source_color = vec4(1.0, 0.71, 0.39, 1.0);
uniform vec4 puff : source_color = vec4(0.80, 0.71, 0.86, 1.0);
uniform float flash = 0.0;
varying vec3 world_pos;
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz * 0.06 + vec2(TIME * 0.02, TIME * 0.01);
	float n = noise(p) * 0.6 + noise(p * 2.3 + 4.0) * 0.3 + noise(p * 5.1) * 0.1;
	float horizon = clamp((-world_pos.z - 10.0) / 70.0, 0.0, 1.0);
	vec3 base = mix(deep.rgb, light.rgb, horizon * 0.8 + n * 0.25);
	vec3 col = mix(base, puff.rgb, smoothstep(0.55, 0.8, n) * 0.6);
	ALBEDO = col + vec3(flash);
}
"""

const PLANET_SHADER := """
shader_type spatial;
uniform vec4 band_a : source_color = vec4(1.0, 0.71, 0.39, 1.0);
uniform vec4 band_b : source_color = vec4(0.80, 0.71, 0.86, 1.0);
uniform vec4 band_c : source_color = vec4(0.42, 0.30, 0.58, 1.0);
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	float y = normalize(local_pos).y;
	float s = sin(y * 18.0 + sin(atan(local_pos.x, local_pos.z) * 3.0 + TIME * 0.05) * 0.4);
	vec3 col = mix(band_a.rgb, band_b.rgb, smoothstep(-0.3, 0.3, s));
	col = mix(col, band_c.rgb, smoothstep(0.75, 0.95, abs(sin(y * 7.0))));
	ALBEDO = col;
	EMISSION = col * 0.25;
	ROUGHNESS = 1.0;
}
"""

@export var jelly_count: int = 8
@export var sea_height: float = -7.0

var _sea_mat: ShaderMaterial
var _planet: Node3D
var _jellies: Array[Node3D] = []
var _jelly_phase: Array[float] = []
var _jelly_centre: Array[Vector3] = []
var _flash_light: DirectionalLight3D
var _time: float = 0.0
var _next_flash: float = 0.0
var _flash: float = 0.0


func _ready() -> void:
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(220, 220)
	sea.mesh = plane
	_sea_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SEA_SHADER
	_sea_mat.shader = sh
	sea.material_override = _sea_mat
	sea.position = Vector3(0, sea_height, -30)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

	_planet = Node3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 34.0
	sphere.height = 68.0
	sphere.radial_segments = 48
	sphere.rings = 24
	var pm := MeshInstance3D.new()
	pm.mesh = sphere
	var pmat := ShaderMaterial.new()
	var psh := Shader.new()
	psh.code = PLANET_SHADER
	pmat.shader = psh
	pm.material_override = pmat
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_planet.add_child(pm)
	_planet.position = Vector3(18, -30, -95)
	_planet.rotation_degrees = Vector3(0, 0, 14)
	add_child(_planet)

	var count := jelly_count / 2 if bool(GameState.get_setting("battery_saver", false)) else jelly_count
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in count:
		var j := _jelly()
		var centre := Vector3(rng.randf_range(-20, 20), rng.randf_range(-4.5, -2.0), rng.randf_range(-22, 16))
		# Keep them off the platforms so they read as background.
		if absf(centre.x) < 15 and centre.z > -12 and centre.z < 12:
			centre.x = signf(centre.x if centre.x != 0.0 else 1.0) * rng.randf_range(16, 21)
		j.position = centre
		add_child(j)
		_jellies.append(j)
		_jelly_phase.append(rng.randf() * TAU)
		_jelly_centre.append(centre)

	_flash_light = DirectionalLight3D.new()
	_flash_light.light_color = Color(0.85, 0.85, 1.0)
	_flash_light.light_energy = 0.0
	_flash_light.rotation_degrees = Vector3(-70, 20, 0)
	add_child(_flash_light)


func _jelly() -> Node3D:
	var art := ModelFactory.glb("sky_jelly")
	if art:
		return art
	var root := Node3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.7
	dome.height = 0.9
	dome.is_hemisphere = true
	dome.radial_segments = 12
	dome.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = dome
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.7, 0.85, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.8)
	m.emission_energy_multiplier = 0.6
	mi.material_override = m
	root.add_child(mi)
	for k in 4:
		var t := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.01
		c.height = 1.0
		c.radial_segments = 5
		c.rings = 1
		t.mesh = c
		t.material_override = m
		var a := k * TAU / 4.0
		t.position = Vector3(cos(a) * 0.35, -0.5, sin(a) * 0.35)
		root.add_child(t)
	return root


func _process(delta: float) -> void:
	_time += delta
	_planet.rotation.y += delta * 0.01
	for i in _jellies.size():
		var ph := _jelly_phase[i] + _time * 0.15
		var c := _jelly_centre[i]
		_jellies[i].position = c + Vector3(cos(ph) * 2.5, sin(_time * 1.3 + i) * 0.3, sin(ph) * 2.5)
		var pulse := 1.0 + sin(_time * 2.4 + i) * 0.08
		_jellies[i].scale = Vector3(pulse, 2.0 - pulse, pulse)
	_update_lightning(delta)


## Lightning Rush: irregular double flashes across the sky.
func _update_lightning(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 4.0)
	if Economy.rush_active:
		_next_flash -= delta
		if _next_flash <= 0.0:
			_flash = 1.0
			_next_flash = randf_range(0.6, 2.2)
			if randf() < 0.5:
				get_tree().create_timer(0.12).timeout.connect(func() -> void: _flash = 0.8)
	var reduce := bool(GameState.get_setting("reduce_motion", false))
	var f := _flash * (0.4 if reduce else 1.0)
	_flash_light.light_energy = f * 1.6
	_sea_mat.set_shader_parameter("flash", f * 0.35)
