class_name MoonBackdrop
extends Node3D
## Moon Base scenery: deep space around the little moon-rock island the diner
## sits on. A star dome that follows the camera (twinkling stars, a soft
## nebula, the odd shooting star), Earth rising from behind the rim with
## drifting clouds and a glowing atmosphere, and a small ringed planet.
## The camera looks down at 45°, so all of this sits below the horizon line,
## past the island's edge.

const STARS_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;
uniform vec4 top : source_color = vec4(0.06, 0.07, 0.15, 1.0);
uniform vec4 low : source_color = vec4(0.17, 0.12, 0.30, 1.0);
uniform vec4 nebula_a : source_color = vec4(0.45, 0.25, 0.65, 1.0);
uniform vec4 nebula_b : source_color = vec4(0.18, 0.55, 0.75, 1.0);
uniform float twinkle = 1.0;
varying vec3 dir;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), u.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), u.x), u.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), u.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), u.x), u.y), u.z);
}
float stars(vec3 d, float scale, float density) {
	vec3 p = d * scale;
	vec3 cell = floor(p);
	float h = hash(cell);
	if (h > density) { return 0.0; }
	vec3 centre = cell + 0.5 + (vec3(hash(cell + 1.3), hash(cell + 2.7), hash(cell + 4.1)) - 0.5) * 0.6;
	float dist = length(p - centre);
	float tw = 0.65 + 0.35 * sin(TIME * (1.5 + h * 6.0) * twinkle + h * 40.0);
	return smoothstep(0.22, 0.0, dist) * tw;
}
void vertex() { dir = normalize(VERTEX); }
void fragment() {
	vec3 d = normalize(dir);
	// Darker straight ahead, a violet glow lower down.
	vec3 col = mix(top.rgb, low.rgb, smoothstep(0.2, -0.6, d.y));
	// Nebula wisps.
	float n = noise(d * 3.0 + vec3(0.0, 0.0, TIME * 0.003)) * 0.6 + noise(d * 7.0) * 0.4;
	float band = smoothstep(0.45, 0.85, n) * smoothstep(0.7, 0.0, abs(d.x + d.y * 0.5 - 0.1));
	col += mix(nebula_a.rgb, nebula_b.rgb, noise(d * 2.0 + 3.0)) * band * 0.35;
	// Three layers of stars: many small, fewer bright.
	col += vec3(stars(d, 60.0, 0.10)) * 0.8;
	col += vec3(0.9, 0.95, 1.0) * stars(d, 28.0, 0.06) * 1.2;
	col += vec3(1.0, 0.9, 0.75) * stars(d, 12.0, 0.04) * 1.6;
	ALBEDO = col;
}
"""

const EARTH_SHADER := """
shader_type spatial;
uniform vec4 ocean : source_color = vec4(0.18, 0.42, 0.66, 1.0);
uniform vec4 land : source_color = vec4(0.36, 0.62, 0.36, 1.0);
uniform vec4 cloud : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.55, 0.80, 1.0, 1.0);
varying vec3 local_pos;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), u.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), u.x), u.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), u.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), u.x), u.y), u.z);
}
void vertex() { local_pos = normalize(VERTEX); }
void fragment() {
	float n = noise(local_pos * 2.2) * 0.6 + noise(local_pos * 5.0) * 0.4;
	vec3 col = mix(ocean.rgb, land.rgb, step(0.55, n));
	vec3 cp = local_pos * 3.0 + vec3(TIME * 0.02, 0.0, 0.0);
	float c = smoothstep(0.55, 0.75, noise(cp) * 0.7 + noise(cp * 2.5) * 0.3);
	col = mix(col, cloud.rgb, c * 0.85);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	EMISSION = col * 0.18 + rim.rgb * fres * 0.9;
}
"""

const PLANET_SHADER := """
shader_type spatial;
uniform vec4 band_a : source_color = vec4(0.91, 0.66, 0.45, 1.0);
uniform vec4 band_b : source_color = vec4(0.98, 0.86, 0.66, 1.0);
varying vec3 local_pos;
void vertex() { local_pos = normalize(VERTEX); }
void fragment() {
	float s = sin(local_pos.y * 22.0 + sin(local_pos.x * 4.0) * 0.6);
	vec3 col = mix(band_a.rgb, band_b.rgb, smoothstep(-0.4, 0.4, s));
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = col * 0.15;
}
"""

const DOME_RADIUS := 85.0

@export var camera_path: NodePath

var _camera: Camera3D
var _dome: MeshInstance3D
var _earth: Node3D
var _ringed: Node3D
var _shooting: MeshInstance3D
var _shoot_mat: StandardMaterial3D
var _next_shoot: float = 4.0
var _shoot_t: float = -1.0
var _shoot_from: Vector3
var _shoot_dir: Vector3
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 2026
	_camera = get_node_or_null(camera_path) as Camera3D
	_build_dome()
	_build_earth()
	_build_ringed_planet()
	_build_shooting_star()


func _shader_mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
	return m


func _build_dome() -> void:
	_dome = MeshInstance3D.new()
	_dome.name = "StarDome"
	var s := SphereMesh.new()
	s.radius = DOME_RADIUS
	s.height = DOME_RADIUS * 2.0
	s.radial_segments = 48
	s.rings = 24
	_dome.mesh = s
	var mat := _shader_mat(STARS_SHADER)
	mat.set_shader_parameter("twinkle", 0.3 if bool(GameState.get_setting("reduce_motion", false)) else 1.0)
	_dome.material_override = mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.extra_cull_margin = 16384.0
	add_child(_dome)


## Earth hangs just past the north-east rim, partly behind the island.
func _build_earth() -> void:
	_earth = Node3D.new()
	_earth.name = "Earth"
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 8.0
	s.height = 16.0
	s.radial_segments = 40
	s.rings = 20
	mi.mesh = s
	mi.material_override = _shader_mat(EARTH_SHADER)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_earth.add_child(mi)
	# An "earthrise": it sits low, half behind the island's north rim.
	_earth.position = Vector3(5, -15, -52)
	_earth.rotation_degrees = Vector3(0, 0, 18)
	add_child(_earth)


## A small ringed planet off to the north-west.
func _build_ringed_planet() -> void:
	_ringed = Node3D.new()
	_ringed.name = "RingedPlanet"
	var body := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 3.0
	s.height = 6.0
	s.radial_segments = 28
	s.rings = 14
	body.mesh = s
	body.material_override = _shader_mat(PLANET_SHADER)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ringed.add_child(body)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 4.0
	t.outer_radius = 5.6
	t.rings = 40
	t.ring_segments = 4
	ring.mesh = t
	ring.scale = Vector3(1, 0.06, 1)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.95, 0.82, 0.62, 0.65)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ringed.add_child(ring)
	_ringed.position = Vector3(-14, -11, -50)
	_ringed.rotation_degrees = Vector3(18, 0, -22)
	add_child(_ringed)


func _build_shooting_star() -> void:
	_shooting = MeshInstance3D.new()
	_shooting.name = "ShootingStar"
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.12, 5.0)
	_shooting.mesh = box
	_shoot_mat = StandardMaterial3D.new()
	_shoot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shoot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shoot_mat.albedo_color = Color(1, 1, 1, 0)
	_shooting.material_override = _shoot_mat
	_shooting.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shooting.visible = false
	add_child(_shooting)


func _process(delta: float) -> void:
	# The star dome is "infinitely far": it moves with the camera.
	if _camera:
		_dome.global_position = _camera.global_position
	_earth.rotate_y(delta * 0.04)
	_ringed.rotate_y(delta * 0.02)
	_update_shooting_star(delta)


## Every so often a streak crosses the space beyond the rim.
func _update_shooting_star(delta: float) -> void:
	if _shoot_t < 0.0:
		_next_shoot -= delta
		if _next_shoot > 0.0 or bool(GameState.get_setting("reduce_motion", false)):
			return
		_next_shoot = _rng.randf_range(6.0, 14.0)
		_shoot_t = 0.0
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		_shoot_from = Vector3(-side * _rng.randf_range(10, 30), _rng.randf_range(-16, -8), _rng.randf_range(-60, -45))
		_shoot_dir = Vector3(side, -0.35, 0.1).normalized()
		_shooting.visible = true
		_shooting.look_at_from_position(_shoot_from, _shoot_from + _shoot_dir, Vector3.UP)
	_shoot_t += delta
	var dur := 0.9
	var k := _shoot_t / dur
	_shooting.global_position = _shoot_from + _shoot_dir * k * 30.0
	_shoot_mat.albedo_color.a = sin(clampf(k, 0.0, 1.0) * PI) * 0.9
	if k >= 1.0:
		_shoot_t = -1.0
		_shooting.visible = false
