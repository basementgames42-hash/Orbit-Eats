class_name VolcanoBackdrop
extends Node3D
## Magma Market scenery, built in code: a smoking volcano with lava running
## down it behind the diner, two little cones, basalt columns, lava pools and
## fire bowls outside, and embers drifting up around the camera. During
## an Eruption the volcano spews, the embers thicken and a red light flickers.

@export var follow_path: NodePath
## Where the big volcano stands, and its size.
@export var volcano_position: Vector3 = Vector3(-5.6, -0.05, -15.6)
@export var volcano_radius: float = 5.2
@export var volcano_height: float = 4.7

var _follow: Node3D
var _embers: CPUParticles3D
var _heavy: CPUParticles3D
var _spew: CPUParticles3D
var _light: OmniLight3D
var _glow: MeshInstance3D
var _calm: bool = false
var _time: float = 0.0


func _ready() -> void:
	_follow = get_node_or_null(follow_path)
	_calm = bool(GameState.get_setting("reduce_motion", false))
	var k := PropKit.new()
	SceneProps.volcano(k, volcano_position, volcano_radius, volcano_height)
	SceneProps.volcano(k, Vector3(7.4, -0.05, -13.6), 2.7, 2.2, 0.3, 2)
	SceneProps.volcano(k, Vector3(13.2, -0.05, -9.6), 2.0, 1.5, -0.4, 1)
	k.commit(self, "Volcanoes", true, true)
	var rocks := PropKit.new()
	for spot: Array in [[Vector3(-12.4, -0.06, -5.2), 1.15], [Vector3(12.8, -0.06, -3.4), 1.2], [Vector3(-13.0, -0.06, 5.4), 1.25], [Vector3(12.6, -0.06, 6.6), 1.1],
			[Vector3(3.6, -0.06, -10.8), 0.75], [Vector3(10.4, -0.06, -11.2), 0.9], [Vector3(-10.8, -0.06, 11.0), 1.0]]:
		SceneProps.basalt(rocks, spot[0], spot[1], (spot[0] as Vector3).x)
	for spot: Array in [[Vector3(12.6, -0.05, 1.6), 1.1], [Vector3(-12.9, -0.05, 0.4), 1.2], [Vector3(9.4, -0.05, 11.2), 1.1], [Vector3(-6.6, -0.05, 11.4), 1.25], [Vector3(-12.2, -0.05, -9.4), 1.0]]:
		SceneProps.lava_pool(rocks, spot[0], spot[1], (spot[0] as Vector3).z)
	for at: Vector3 in [Vector3(-2.6, -0.05, 9.6), Vector3(8.0, -0.05, 9.6), Vector3(-2.6, -0.05, 12.6)]:
		SceneProps.fire_bowl(rocks, at, 0.9)
	rocks.commit(self, "Rocks", true, true)
	var top := volcano_position + Vector3(0, volcano_height, 0)
	_glow = PropKit.halo(volcano_radius * 1.1, Color(1.0, 0.5, 0.18, 0.55))
	_glow.position = top + Vector3(0, 0.3, 0)
	add_child(_glow)
	_smoke(top, 1.25, 9)
	_spew = _sparks(70, top, Color("#FFA63D"), 0.5, 1.9, Vector3(0.8, 0.1, 0.8))
	_spew.initial_velocity_min = 5.0
	_spew.initial_velocity_max = 9.0
	_spew.spread = 28.0
	_spew.gravity = Vector3(0, -8.0, 0)
	_embers = _sparks(45 if bool(GameState.get_setting("battery_saver", false)) else 80, Vector3(0, 0.3, 0), Color("#FFC766"), 0.13, 4.0, Vector3(12, 0.3, 12))
	_embers.emitting = true
	_heavy = _sparks(200, Vector3(0, 0.3, 0), Color("#FF8A3D"), 0.17, 3.0, Vector3(12, 0.3, 12))
	_light = OmniLight3D.new()
	_light.light_color = Color("#FF4B1F")
	_light.light_energy = 0.0
	_light.omni_range = 30.0
	_light.position = Vector3(0, 8, -6)
	add_child(_light)
	EventBus.rush_changed.connect(_on_rush)
	_on_rush(Economy.rush_active)


## Round glowing sparks (off until asked for).
func _sparks(amount: int, pos: Vector3, color: Color, size: float, life: float, box: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = PropKit.dot_texture()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	add_child(p)
	return p


func _smoke(at: Vector3, size: float, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.35
	p.direction = Vector3(0.25, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0.12, 0.08, 0)
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.8
	p.mesh = PropKit.puff(size)
	p.scale_amount_min = 0.6
	p.scale_amount_curve = Juice.puff_curve()
	p.color = Color("#8A6B76")
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at
	add_child(p)
	p.emitting = true


func _on_rush(on: bool) -> void:
	_spew.emitting = on
	_heavy.emitting = on


func _process(delta: float) -> void:
	_time += delta
	if _follow:
		var f := _follow.global_position
		_embers.global_position = Vector3(f.x, 0.3, f.z)
		_heavy.global_position = Vector3(f.x, 0.3, f.z)
	var flicker := 0.0
	if Economy.rush_active and not _calm:
		flicker = 0.6 + absf(sin(_time * 7.0)) * 0.8 + randf() * 0.3
	_light.light_energy = move_toward(_light.light_energy, flicker, delta * 6.0)
	var swell := 1.0 + (0.0 if _calm else sin(_time * 2.0) * 0.07) + (0.35 if Economy.rush_active else 0.0)
	_glow.scale = _glow.scale.lerp(Vector3.ONE * swell, minf(delta * 4.0, 1.0))
