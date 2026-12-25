class_name SpaceBackdrop
extends Node3D
## Deep-space scenery around a planet's diner: a star dome that follows the
## camera (twinkling stars, nebula wisps, the odd shooting star), the
## PREVIOUS planet rising big on the right (Earth for the Moon) and the NEXT
## planet on the left, a little smaller. The camera looks down at 45°, so
## all of this sits below the horizon line, past the island's rim.
## Used by every planet; Nimbus Station turns the star dome off (it has its
## own cloud sky) and only shows the two planets, hanging over the clouds.

const STARS_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled;
uniform vec4 top : source_color = vec4(0.06, 0.07, 0.15, 1.0);
uniform vec4 low : source_color = vec4(0.17, 0.12, 0.30, 1.0);
uniform vec4 nebula_a : source_color = vec4(0.45, 0.25, 0.65, 1.0);
uniform vec4 nebula_b : source_color = vec4(0.18, 0.55, 0.75, 1.0);
uniform float twinkle = 1.0;
varying vec3 dir;
// A sin-free hash: the sin() version lost precision on some GPUs and drew
// the nebula as blocky steps.
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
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
	float tw = 0.65 + 0.35 * sin(mod(TIME, 628.3185) * (1.5 + h * 6.0) * twinkle + h * 40.0);
	return smoothstep(0.22, 0.0, dist) * tw;
}
void vertex() { dir = normalize(VERTEX); }
void fragment() {
	vec3 d = normalize(dir);
	vec3 col = mix(top.rgb, low.rgb, smoothstep(0.2, -0.6, d.y));
	// Bent out of shape first, or the wisps show the noise's square grid.
	float drift = sin(mod(TIME, 628.3185) * 0.05) * 0.08;
	vec3 q = d + 0.17 * sin(d.yzx * 6.1 + vec3(0.4, 2.1, 4.4) + drift) + 0.07 * sin(d.zxy * 15.0 + vec3(1.0, 3.2, 5.1) - drift);
	float n = noise(q * 3.0) * 0.55 + noise(q * 7.3) * 0.3 + noise(q * 15.0) * 0.15;
	float band = smoothstep(0.42, 0.85, n) * smoothstep(0.75, 0.0, abs(q.x + q.y * 0.5 - 0.1));
	col += mix(nebula_a.rgb, nebula_b.rgb, noise(q * 2.0 + 3.0)) * band * 0.35;
	col += vec3(stars(d, 60.0, 0.10)) * 0.8;
	col += vec3(0.9, 0.95, 1.0) * stars(d, 28.0, 0.06) * 1.2;
	col += vec3(1.0, 0.9, 0.75) * stars(d, 12.0, 0.04) * 1.6;
	ALBEDO = col;
}
"""

## One shader for every planet look; `mode` picks the style:
## 0 Earth (oceans, land, clouds), 1 rocky Moon (craters), 2 icy (streaks),
## 3 gas giant (bands), 4 lava world (glowing cracks).
const PLANET_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;  // lit below, the same on every planet
uniform int mode = 0;
uniform vec4 col_a : source_color = vec4(0.18, 0.42, 0.66, 1.0);
uniform vec4 col_b : source_color = vec4(0.36, 0.62, 0.36, 1.0);
uniform vec4 col_c : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.55, 0.80, 1.0, 1.0);
varying vec3 local_pos;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), u.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), u.x), u.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), u.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), u.x), u.y), u.z);
}
void vertex() {
	local_pos = normalize(VERTEX);
	// Drawn as if straight ahead wherever it is on screen: the camera's
	// perspective would stretch a ball near the edges into an egg.
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 off = (MODELVIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(centre.xy + off.xy, centre.z, 1.0);
	vec4 near_far = PROJECTION_MATRIX * vec4(centre + off, 1.0);
	POSITION.z = near_far.z / near_far.w * POSITION.w;
}
void fragment() {
	vec3 p = local_pos;
	float n = noise(p * 2.2) * 0.6 + noise(p * 5.0) * 0.4;
	vec3 col = col_a.rgb;
	vec3 glow = vec3(0.0);
	if (mode == 0) {
		col = mix(col_a.rgb, col_b.rgb, step(0.55, n));
		vec3 cp = p * 3.0 + vec3(TIME * 0.02, 0.0, 0.0);
		float c = smoothstep(0.55, 0.75, noise(cp) * 0.7 + noise(cp * 2.5) * 0.3);
		col = mix(col, col_c.rgb, c * 0.85);
	} else if (mode == 1) {
		float craters = smoothstep(0.62, 0.7, noise(p * 6.0)) + smoothstep(0.66, 0.72, noise(p * 11.0 + 5.0)) * 0.7;
		col = mix(col_a.rgb, col_b.rgb, clamp(craters, 0.0, 1.0)) * (0.9 + n * 0.2);
	} else if (mode == 2) {
		float streak = sin(p.y * 14.0 + n * 6.0) * 0.5 + 0.5;
		col = mix(col_a.rgb, col_b.rgb, smoothstep(0.3, 0.9, streak) * 0.6 + n * 0.25);
		col = mix(col, col_c.rgb, smoothstep(0.88, 0.97, abs(p.y)));
	} else if (mode == 3) {
		float s = sin(p.y * 18.0 + sin(atan(p.x, p.z) * 3.0 + TIME * 0.05) * 0.4);
		col = mix(col_a.rgb, col_b.rgb, smoothstep(-0.3, 0.3, s));
		col = mix(col, col_c.rgb, smoothstep(0.75, 0.95, abs(sin(p.y * 7.0))));
	} else {
		float cracks = smoothstep(0.47, 0.5, n) * (1.0 - smoothstep(0.5, 0.53, n));
		col = col_a.rgb * (0.8 + n * 0.4);
		glow = col_b.rgb * cracks * (0.95 + 0.2 * sin(TIME * 2.0));
	}
	float sun = smoothstep(-0.25, 0.9, dot(NORMAL, normalize(vec3(-0.5, 0.6, 0.62))));
	float fres = pow(1.0 - clamp(NORMAL.z, 0.0, 1.0), 2.5);
	ALBEDO = col * mix(vec3(0.36, 0.34, 0.5), vec3(0.96), sun) + glow + rim.rgb * fres * (0.2 + 0.45 * sun);
}
"""

## Look of each planet when seen from space.
const PLANET_STYLES := {
	"earth": {"mode": 0, "a": "#2E6BA8", "b": "#5C9E5C", "c": "#FFFFFF", "rim": "#8CCBFF"},
	"moon": {"mode": 1, "a": "#A3ADBF", "b": "#6B7385", "c": "#FFFFFF", "rim": "#D7DEEA"},
	"ice": {"mode": 2, "a": "#F1FAFF", "b": "#8ECAE6", "c": "#FFFFFF", "rim": "#FFAFCC"},
	"gas": {"mode": 3, "a": "#FFB563", "b": "#CDB4DB", "c": "#6A4C93", "rim": "#FFD6A5"},
	"lava": {"mode": 4, "a": "#2B2D42", "b": "#FF6B35", "c": "#FFD166", "rim": "#FF6B35"},
}

## Star-dome colours for the planet you're on (top, low, nebula a, nebula b).
const SKY_STYLES := {
	"moon": ["#0F1226", "#2B1F4D", "#7340A6", "#2E8CBF"],
	"ice": ["#141A33", "#3A2552", "#FF8FC0", "#7FD6E6"],
	"gas": ["#1C1433", "#4A2F6B", "#FFB563", "#CDB4DB"],
	"lava": ["#1A0C10", "#3D1218", "#FF6B35", "#9E2A2B"],
}

const DOME_RADIUS := 85.0

@export var camera_path: NodePath
## Nimbus Station has its own cloud sky, so it hides the star dome.
@export var show_stars: bool = true
## The planet behind you (big, on the right) and the one ahead (left, smaller).
@export var previous_position: Vector3 = Vector3(5, -15, -52)
@export var previous_radius: float = 8.0
@export var next_position: Vector3 = Vector3(-14, -11, -50)
@export var next_radius: float = 6.0
@export var show_shooting_stars: bool = true

var previous_planet: String = ""
var next_planet: String = ""

var _camera: Camera3D
var _dome: MeshInstance3D
var _previous: Node3D
var _next: Node3D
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
	var here := BalanceDB.current_planet_id
	var ids := BalanceDB.planet_ids()
	var i := ids.find(here)
	previous_planet = ids[i - 1] if i > 0 else "earth"
	next_planet = ids[i + 1] if i >= 0 and i + 1 < ids.size() else ""
	if show_stars:
		_dome = star_dome(here)
		add_child(_dome)
	_previous = _build_planet("PreviousPlanet", previous_planet, previous_radius, previous_position, 18.0)
	if not next_planet.is_empty():
		_next = _build_planet("NextPlanet", next_planet, next_radius, next_position, -12.0)
	if show_shooting_stars:
		_build_shooting_star()


static func _shader_mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = code
	m.shader = sh
	return m


## How `planet` looks from space: {mode, a, b, c, rim}.
static func style_of(planet: String) -> Dictionary:
	return PLANET_STYLES.get(planet, BalanceDB.planet_config(planet).get("look", {}).get("planet", PLANET_STYLES["moon"]))


## The starry sky seen from `here` (also the travel screen's).
static func star_dome(here: String) -> MeshInstance3D:
	var dome := MeshInstance3D.new()
	dome.name = "StarDome"
	var s := SphereMesh.new()
	s.radius = DOME_RADIUS
	s.height = DOME_RADIUS * 2.0
	s.radial_segments = 48
	s.rings = 24
	dome.mesh = s
	var mat := _shader_mat(STARS_SHADER)
	var sky: Array = SKY_STYLES.get(here, BalanceDB.planet_config(here).get("look", {}).get("sky", SKY_STYLES["moon"]))
	mat.set_shader_parameter("top", Color(sky[0]))
	mat.set_shader_parameter("low", Color(sky[1]))
	mat.set_shader_parameter("nebula_a", Color(sky[2]))
	mat.set_shader_parameter("nebula_b", Color(sky[3]))
	mat.set_shader_parameter("twinkle", 0.3 if bool(GameState.get_setting("reduce_motion", false)) else 1.0)
	mat.render_priority = -100  # behind smoke, light beams and other see-through things
	dome.material_override = mat
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.extra_cull_margin = 16384.0
	return dome


## `planet` as a ball seen from space.
static func planet_ball(planet: String, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 72
	s.rings = 36
	mi.mesh = s
	var style := style_of(planet)
	var mat := _shader_mat(PLANET_SHADER)
	mat.set_shader_parameter("mode", int(style["mode"]))
	mat.set_shader_parameter("col_a", Color(style["a"]))
	mat.set_shader_parameter("col_b", Color(style["b"]))
	mat.set_shader_parameter("col_c", Color(style["c"]))
	mat.set_shader_parameter("rim", Color(style["rim"]))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_planet(node_name: String, planet: String, radius: float, pos: Vector3, tilt: float) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.set_meta("planet", planet)
	root.add_child(planet_ball(planet, radius))
	root.position = pos
	root.rotation_degrees = Vector3(0, 0, tilt)
	add_child(root)
	return root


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
	if _dome and _camera:
		_dome.global_position = _camera.global_position
	_previous.rotate_y(delta * 0.04)
	if _next:
		_next.rotate_y(delta * 0.03)
	if _shooting:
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
	var k := _shoot_t / 0.9
	_shooting.global_position = _shoot_from + _shoot_dir * k * 30.0
	_shoot_mat.albedo_color.a = sin(clampf(k, 0.0, 1.0) * PI) * 0.9
	if k >= 1.0:
		_shoot_t = -1.0
		_shooting.visible = false
