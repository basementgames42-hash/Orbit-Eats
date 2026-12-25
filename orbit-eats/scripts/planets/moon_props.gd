class_name MoonProps
extends Node3D
## Lunar scenery outside the Moon diner, built in code: two moon huts, a
## lander, a turning radio dish and the waving Orbit Eats flag behind the
## back wall, a parked moon rover, boulders, and landing lights that chase
## along the walk up to the door. No colliders: it's all scenery.

## The flag: diner red with a cream stripe and a gold planet, rippling.
const FLAG_SHADER := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform float wind = 1.0;
varying float shade;
void vertex() {
	float t = mod(TIME, 628.3185) * wind;
	float w = sin(UV.x * 7.0 - t * 4.0) * 0.09 * UV.x;
	VERTEX.z += w;
	VERTEX.y += sin(UV.x * 4.0 - t * 2.0) * 0.03 * UV.x;
	shade = cos(UV.x * 7.0 - t * 4.0) * UV.x;
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.6, 1.0);
	vec3 col = vec3(0.91, 0.28, 0.33);
	col = mix(col, vec3(1.0, 0.96, 0.88), smoothstep(0.13, 0.115, abs(p.y)));
	float d = length(p);
	col = mix(col, vec3(0.91, 0.28, 0.33), smoothstep(0.3, 0.285, d));
	col = mix(col, vec3(1.0, 0.82, 0.36), smoothstep(0.215, 0.2, d));
	vec2 q = vec2(p.x * 0.94 + p.y * 0.34, p.y * 0.94 - p.x * 0.34);
	float ring = abs(length(q * vec2(1.0, 3.6)) - 0.3);
	col = mix(col, vec3(1.0, 0.96, 0.88), smoothstep(0.055, 0.035, ring) * step(q.y, 0.06));
	ALBEDO = col * (0.92 + 0.14 * shade);
	EMISSION = col * 0.15;
	ROUGHNESS = 0.9;
}
"""

const ROCK := Color("#9AA1B8")

var _lights: Array[MeshInstance3D] = []
var _dish: Node3D
var _t: float = 0.0
var _calm: bool = false
var _step: int = -1


func _ready() -> void:
	_calm = bool(GameState.get_setting("reduce_motion", false))
	var k := PropKit.new()
	k.rough = 0.55
	SceneProps.moon_hut(k, Vector3(-9.6, -0.05, -10.6), 1.5, 0.35, Color("#EEF1F8"), Color("#E84855"), Color("#FFE29A"))
	SceneProps.moon_hut(k, Vector3(-6.6, -0.05, -12.2), 1.15, 0.1, Color("#EEF1F8"), Color("#4E8FD0"), Color("#FFE29A"))
	SceneProps.dish_mast(k, Vector3(6.6, -0.05, -9.4), 0.95, Color("#AEB7CB"), Color("#E84855"))
	SceneProps.lander(k, Vector3(10.6, -0.05, -10.8), 1.25, -0.35)
	_flag_pole(k, Vector3(-3.7, -0.05, -8.3))
	k.commit(self, "Base", true, true)
	var rocks := PropKit.new()
	rocks.rough = 0.95
	_boulders(rocks)
	rocks.commit(self, "Rocks", true, true)
	var bowl := PropKit.new()
	bowl.rough = 0.5
	SceneProps.dish_bowl(bowl, Vector3.ZERO, 0.0, 0.95, Color("#F2F4FA"), Color("#E84855"), Color("#FF6B8A"))
	_dish = bowl.commit(self, "DishBowl", false, false)
	_dish.position = Vector3(6.6, -0.05, -9.4)
	_flag(Vector3(-3.7, -0.05, -8.3))
	var buggy := PropKit.new()
	buggy.rough = 0.5
	SceneProps.rover(buggy)
	var rover := buggy.commit(self, "Rover", true, true)
	rover.position = Vector3(-10.4, -0.05, 3.2)
	rover.rotation.y = 0.5
	_landing_lights()


## The lights along the path, running towards the door.
func _landing_lights() -> void:
	var feet := PropKit.new()
	for i in 4:
		for x in [-1.75, 1.75]:
			var at := Vector3(x, -0.05, 7.5 + i * 1.15)
			feet.lathe(PackedVector2Array([Vector2.ZERO, Vector2(0.2, 0), Vector2(0.17, 0.08), Vector2(0.11, 0.12), Vector2(0, 0.12)]), at, Color("#4A5070"))
			var bulb := PropKit.place(PropKit.cached("landing_light", func(k: PropKit) -> void:
				k.ball(0.1, Vector3.ZERO, Color("#FFD15C"), Vector3(1, 0.9, 1), 0.35)), self, "Light", false)
			bulb.position = at + Vector3(0, 0.15, 0)
			_lights.append(bulb)
	feet.commit(self, "LightFeet", false, true)


func _flag_pole(k: PropKit, at: Vector3) -> void:
	k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(0.34, 0), Vector2(0.28, 0.1), Vector2(0.1, 0.16), Vector2(0, 0.16)]), at, Color("#AEB7CB"))
	k.tube(PackedVector3Array([at + Vector3(0, 0.1, 0), at + Vector3(0, 3.25, 0)]), 0.045, Color("#F2F4FA"), 0.0, -1.0, true)
	k.ball(0.1, at + Vector3(0, 3.3, 0), Color("#FFD15C"))
	for i in 3:
		k.rock(0.14, at + Vector3(cos(i * 2.1) * 0.36, 0.02, sin(i * 2.1) * 0.36), ROCK, Vector3(1.2, 0.8, 1), i, i)


func _flag(at: Vector3) -> void:
	var cloth := MeshInstance3D.new()
	cloth.name = "Flag"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 1.0)
	qm.center_offset = Vector3(0.8, 0, 0)
	qm.subdivide_width = 14
	qm.subdivide_depth = 2
	cloth.mesh = qm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = FLAG_SHADER
	m.set_shader_parameter("wind", 0.25 if _calm else 1.0)
	cloth.material_override = m
	cloth.position = at + Vector3(0.04, 2.65, 0)
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cloth)


func _boulders(k: PropKit) -> void:
	var spots: Array[Vector3] = [Vector3(9.9, 0, 5.0), Vector3(-9.5, 0, -6.6), Vector3(2.2, 0, -8.6), Vector3(10.9, 0, -4.6), Vector3(-11.8, 0, 7.2), Vector3(6.2, 0, 9.4), Vector3(-5.4, 0, 10.2), Vector3(12.4, 0, 0.6)]
	for i in spots.size():
		var at := spots[i] + Vector3(0, -0.02, 0)
		k.rock(0.42 + 0.12 * (i % 3), at, ROCK.darkened(0.05 * (i % 3)), Vector3(1.25, 0.8, 1), i, i * 1.3)
		k.rock(0.2, at + Vector3(0.6, -0.02, 0.22), ROCK.lightened(0.06), Vector3(1.1, 0.8, 1), i + 1, i)
		k.rock(0.13, at + Vector3(-0.5, -0.02, 0.35), ROCK.darkened(0.1), Vector3(1.1, 0.8, 1), i + 2, i)


func _process(delta: float) -> void:
	_t += delta
	if _dish and not _calm:
		_dish.rotation.y = sin(_t * 0.4) * 0.6
	# The landing lights chase toward the door.
	var step := -2 if _calm else int(_t * 3.0) % 4
	if step == _step:
		return
	_step = step
	for i in _lights.size():
		var lit := _calm or (3 - i / 2) == step
		_lights[i].scale = Vector3.ONE * (1.5 if lit else 0.9)
