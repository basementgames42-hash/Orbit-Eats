class_name Juice
extends RefCounted
## Small reusable game-feel effects.

## A soft puff that bursts outward and fades (landings, arrivals, unlocks).
## `color` tints it (sugar, sand, stardust...).
static func dust_puff(parent: Node, world_pos: Vector3, radius: float = 1.0, count: int = 10, color: Color = Color(0.96, 0.97, 1.0)) -> void:
	var p := CPUParticles3D.new()
	p.name = "Puff"
	p.emitting = false  # it would start at once, before it is in place
	p.mesh = PropKit.puff(0.4 * lerpf(0.75, 1.25, clampf(radius, 0.0, 1.8) / 1.8))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(count, 4)
	p.lifetime = 0.55
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.05
	p.emission_ring_radius = radius * 0.5
	p.emission_ring_inner_radius = radius * 0.35
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.1
	p.radial_accel_min = radius * 5.0
	p.radial_accel_max = radius * 9.0
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.gravity = Vector3(0, 0.4, 0)
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.15
	p.scale_amount_curve = puff_curve()
	p.color = color
	parent.add_child(p)
	p.global_position = world_pos + Vector3.UP * 0.12
	p.emitting = true
	p.get_tree().create_timer(0.9).timeout.connect(p.queue_free)


## How a puff grows, hangs, and shrinks to nothing.
static func puff_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.3))
	c.add_point(Vector2(0.22, 1.0))
	c.add_point(Vector2(0.55, 0.85))
	c.add_point(Vector2(1.0, 0.0))
	return c

const WAVE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0);
uniform float k = 0.0;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float w = mix(0.34, 0.08, k);
	ALBEDO = tint.rgb;
	ALPHA = smoothstep(k - w, k - w * 0.25, d) * (1.0 - smoothstep(k - 0.03, k, d)) * (1.0 - k * k) * tint.a;
}
"""
static var _wave_shader: Shader


## A ring of light that races outwards along the floor and fades.
static func ring_wave(parent: Node, world_pos: Vector3, radius: float = 2.0, color: Color = Color.WHITE, seconds: float = 0.6) -> void:
	if _wave_shader == null:
		_wave_shader = Shader.new()
		_wave_shader.code = WAVE_SHADER
	var mi := MeshInstance3D.new()
	mi.name = "Wave"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = _wave_shader
	mat.render_priority = 3
	mat.set_shader_parameter("tint", color)
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = world_pos
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("k", v), 0.1, 1.0, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(mi.queue_free)


## A small white star for particles to tint.
static func star_mesh() -> Mesh:
	return PropKit.cached("confetti", func(k: PropKit) -> void:
		k.plate(PropKit.star(5, 0.11, 0.055), 0.035, Vector3.ZERO, Color.WHITE, 0.01, 0.35), false)


## Little stars that pop up, tumble and fall (a job done, a prize won).
static func star_burst(parent: Node, world_pos: Vector3, colors: Array, count: int = 16, power: float = 1.0) -> void:
	var p := CPUParticles3D.new()
	p.name = "Stars"
	p.emitting = false  # it would start at once, before it is in place
	p.mesh = star_mesh()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = maxi(count, 4)
	p.lifetime = 0.9 + 0.25 * power
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.15 * power
	p.direction = Vector3.UP
	p.spread = 62.0
	p.initial_velocity_min = 2.0 * power
	p.initial_velocity_max = 4.4 * power
	p.gravity = Vector3(0, -7.0, 0)
	p.angular_velocity_min = -260.0
	p.angular_velocity_max = 260.0
	p.angle_max = 180.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var size := Curve.new()
	size.add_point(Vector2(0.0, 0.3))
	size.add_point(Vector2(0.15, 1.0))
	size.add_point(Vector2(0.7, 0.9))
	size.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = size
	var tints := Gradient.new()
	tints.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var offsets := PackedFloat32Array()
	var list := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / colors.size())
		list.append(colors[i])
	tints.offsets = offsets
	tints.colors = list
	p.color_initial_ramp = tints
	parent.add_child(p)
	p.global_position = world_pos
	p.emitting = true
	p.get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)


## Drop-in landing used when a station or table unlocks: fall, squash,
## bounce, then dust, a thud and a tiny camera shake.
static func drop_in(node: Node3D, dust_radius: float = 1.0) -> void:
	node.scale = Vector3(1.2, 0.5, 1.2)
	node.position.y = 1.5
	var tw := node.create_tween()
	tw.tween_property(node, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		dust_puff(node.get_parent(), node.global_position, dust_radius)
		EventBus.sfx_requested.emit("thud")
		EventBus.camera_shake.emit(0.15))
	tw.tween_property(node, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
