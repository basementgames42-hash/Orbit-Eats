class_name SkyBackdrop
extends Node3D
## Nimbus Station scenery: a sea of round, sunlit clouds far below the
## platforms, filling the whole view whatever the screen's shape (the planets
## of SpaceBackdrop hang over it), hot-air balloons and friendly sky jellies
## drifting about, and lightning flashes during a Lightning Rush.

## A ball round the camera; each pixel looks up where its view ray meets the
## cloud sea `depth` metres below the camera.
const SKY_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 deep : source_color = vec4(0.47, 0.35, 0.70, 1.0);
uniform vec4 shade : source_color = vec4(0.68, 0.53, 0.82, 1.0);
uniform vec4 lit : source_color = vec4(1.0, 0.86, 0.86, 1.0);
uniform vec4 haze : source_color = vec4(1.0, 0.76, 0.62, 1.0);
uniform float depth = 46.0;
uniform float flash = 0.0;
varying vec3 dir;
vec3 hash3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}
// Round puffs packed together, seen from above, melting into each other:
// x = height, y = sunlight.
vec2 puffs(vec2 p) {
	vec2 cell = floor(p);
	vec3 sum = vec3(0.0, 0.0, 0.0001);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec3 h = hash3(c);
			vec2 off = p - (c + 0.5 + (h.xy - 0.5) * 0.7);
			float r = 0.55 + 0.45 * h.z;
			float up = max(1.0 - dot(off, off) / (r * r), 0.0);
			float tall = up * r;
			float w = up * up * exp(tall * 7.0);
			sum += vec3(tall, 0.55 + 0.45 * dot(off / r, vec2(-0.55, -0.84)), 1.0) * w;
		}
	}
	return sum.xy / sum.z;
}
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	float dist = depth / max(-d.y, 0.004);
	vec2 at = CAMERA_POSITION_WORLD.xz + d.xz * dist + vec2(0.55, 0.3) * mod(TIME, 3600.0);
	vec2 big = puffs(at * 0.045);
	vec2 small = puffs(at * 0.11 + 7.3);
	float high = big.x + small.x * 0.42;
	float sun = big.y * 0.62 + small.y * 0.38;
	vec3 col = mix(deep.rgb, shade.rgb, smoothstep(0.15, 0.75, high));
	col = mix(col, lit.rgb, smoothstep(0.42, 0.9, sun) * smoothstep(0.4, 1.0, high) * 0.9);
	// Far off, everything melts into the evening haze.
	float far = 1.0 - exp(-max(dist - 60.0, 0.0) / 95.0);
	col = mix(col, haze.rgb, far * 0.9);
	col = mix(col, vec3(1.0, 0.88, 0.78), smoothstep(-0.13, 0.02, d.y) * 0.7);
	ALBEDO = col + vec3(flash);
}
"""

const JELLY_COLORS := ["#FF9EC7", "#B79BFF", "#8FD8F2", "#FFC38A"]

@export var jelly_count: int = 8

var _sky: MeshInstance3D
var _sky_mat: ShaderMaterial
var _jellies: Array[Node3D] = []
var _jelly_phase: Array[float] = []
var _jelly_centre: Array[Vector3] = []
var _balloons: Array[Node3D] = []
var _balloon_home: Array[Vector3] = []
var _flash_light: DirectionalLight3D
var _calm: bool = false
var _time: float = 0.0
var _next_flash: float = 0.0
var _flash: float = 0.0


func _ready() -> void:
	_calm = bool(GameState.get_setting("reduce_motion", false))
	_build_sky()
	var count := jelly_count / 2 if bool(GameState.get_setting("battery_saver", false)) else jelly_count
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in count:
		var centre := Vector3(rng.randf_range(-20, 20), rng.randf_range(-4.5, -2.0), rng.randf_range(-22, 16))
		# Keep them off the platforms so they read as background.
		if absf(centre.x) < 16 and centre.z > -14 and centre.z < 16:
			centre.x = signf(centre.x if centre.x != 0.0 else 1.0) * rng.randf_range(16.5, 21)
			if centre.z > -12.0 and centre.z < 0.0:  # the side docks
				centre.z = rng.randf_range(3.0, 12.0)
		var j := PropKit.place(SceneProps.sky_jelly(Color(str(JELLY_COLORS[i % JELLY_COLORS.size()]))), self, "Jelly", false)
		j.position = centre
		j.rotation.y = rng.randf_range(-0.5, 0.5)
		_jellies.append(j)
		_jelly_phase.append(rng.randf() * TAU)
		_jelly_centre.append(centre)
	_build_balloons()

	_flash_light = DirectionalLight3D.new()
	_flash_light.light_color = Color(0.85, 0.85, 1.0)
	_flash_light.light_energy = 0.0
	_flash_light.rotation_degrees = Vector3(-70, 20, 0)
	add_child(_flash_light)


func _build_sky() -> void:
	_sky = MeshInstance3D.new()
	_sky.name = "CloudSea"
	var ball := SphereMesh.new()
	ball.radius = 80.0
	ball.height = 160.0
	ball.radial_segments = 32
	ball.rings = 16
	_sky.mesh = ball
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = Shader.new()
	_sky_mat.shader.code = SKY_SHADER
	_sky_mat.render_priority = -100  # behind anything see-through
	_sky.material_override = _sky_mat
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.extra_cull_margin = 16384.0
	add_child(_sky)


func _build_balloons() -> void:
	var looks: Array = [
		[Vector3(-0.4, -5.6, -21.0), 1.25, [Color("#FF6F91"), Color("#FFF3E0")]],
		[Vector3(-17.5, -4.6, -19.0), 1.5, [Color("#FFC44D"), Color("#FF8A5C")]],
		[Vector3(18.6, -5.2, -17.0), 1.3, [Color("#6EC6F0"), Color("#FFF3E0")]],
	]
	for l: Array in looks:
		var k := PropKit.new()
		var colors: Array[Color] = []
		colors.assign(l[2])
		SceneProps.balloon(k, Vector3.ZERO, float(l[1]), colors)
		var b := k.commit(self, "Balloon", false, false)
		b.position = l[0]
		_balloons.append(b)
		_balloon_home.append(l[0])


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		_sky.global_position = cam.global_position
	_update_lightning(delta)
	if _calm:
		return
	_time += delta
	for i in _jellies.size():
		var ph := _jelly_phase[i] + _time * 0.15
		_jellies[i].position = _jelly_centre[i] + Vector3(cos(ph) * 1.6, sin(_time * 1.3 + i) * 0.3, sin(ph) * 1.6)
		var pulse := 1.0 + sin(_time * 2.4 + i) * 0.08
		_jellies[i].scale = Vector3(pulse, 2.0 - pulse, pulse)
	for i in _balloons.size():
		_balloons[i].position = _balloon_home[i] + Vector3(sin(_time * 0.11 + i * 2.0) * 1.2, sin(_time * 0.5 + i) * 0.35, 0)
		_balloons[i].rotation = Vector3(0, _time * 0.08 + i, sin(_time * 0.6 + i) * 0.03)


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
	var f := _flash * (0.4 if _calm else 1.0)
	_flash_light.light_energy = f * 1.6
	_sky_mat.set_shader_parameter("flash", f * 0.35)
