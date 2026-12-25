class_name HQBeacon
extends Node3D
## Magma Market's final unlock: the Galactic HQ beacon. It stands dark until
## "hq_beacon" is bought, then lights up with a beam into the sky (finishing
## the planet).

@export var unlock_id: String = "hq_beacon"

## Where the beam leaves the dish, and where the captain stands to be beamed up.
const BEAM_FROM := 3.1
const LIFT_SPOT := Vector3(0, 0.05, 1.9)
const LIGHT := Color("#4FF0DC")
const COUNT_IN := 0.7

## A soft column of light: bright in the middle, bands of light rising in it.
const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.31, 0.94, 0.86);
uniform float power = 1.0;
uniform float bands = 7.0;
uniform float clock = 0.0;
varying float v_up;
void vertex() { v_up = UV.y; }
void fragment() {
	float up = 1.0 - v_up;
	float middle = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 1.7);
	float ring = smoothstep(0.72, 0.98, fract(up * bands - clock)) * 0.8;
	float ends = smoothstep(0.0, 0.03, up) * (1.0 - smoothstep(0.35, 1.0, up));
	ALBEDO = mix(tint, vec3(1.0), middle * 0.2) * (middle * 0.3 + ring * 0.2) * ends * power;
}
"""

var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _lamp: OmniLight3D
var _lamps: MeshInstance3D
var _motes: CPUParticles3D
var _lift: MeshInstance3D
var _lift_mat: ShaderMaterial
var lit: bool = false
var _time: float = 0.0
var _leaving: bool = false


func _ready() -> void:
	PropKit.place(PropKit.cached("hq_tower", SceneProps.hq_tower), self, "Tower")
	_lamps = PropKit.place(PropKit.cached("hq_lights_off", SceneProps.hq_lights.bind(false), false), self, "Lamps", false)
	_beam_mat = RocketBuilder.shader_material(BEAM_SHADER)
	_beam = _column(0.5, 0.95, 26.0, _beam_mat)
	_beam.name = "Beam"
	_beam.position.y = BEAM_FROM
	_lift_mat = RocketBuilder.shader_material(BEAM_SHADER)
	_lift_mat.set_shader_parameter("bands", 5.0)
	_lift = _column(0.95, 0.95, 13.0, _lift_mat)
	_lift.name = "Lift"
	_lift.position = LIFT_SPOT
	_lift.visible = false
	_motes = CPUParticles3D.new()
	_motes.name = "Motes"
	_motes.amount = 26
	_motes.lifetime = 2.4
	_motes.mesh = PropKit.dot(0.2, true)
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.6
	_motes.direction = Vector3.UP
	_motes.spread = 8.0
	_motes.gravity = Vector3.ZERO
	_motes.initial_velocity_min = 1.6
	_motes.initial_velocity_max = 3.4
	_motes.scale_amount_min = 0.5
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(LIGHT, 0.0), LIGHT, Color(LIGHT, 0.0)])
	_motes.color_ramp = fade
	_motes.position.y = BEAM_FROM + 0.2
	add_child(_motes)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Palette.ROBOT_TEAL
	_lamp.light_energy = 3.0
	_lamp.omni_range = 8.0
	_lamp.position.y = BEAM_FROM + 0.2
	add_child(_lamp)
	_set_lit(GameState.is_unlocked(unlock_id), false)
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == unlock_id:
			_set_lit(true, true))
	EventBus.launch_requested.connect(_beam_out)


## A column standing on its node, `r0` wide at the foot and `r1` at the top.
func _column(r0: float, r1: float, height: float, mat: ShaderMaterial) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 28
	for i in sides + 1:
		var way := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		for top in 2:
			st.set_normal(way)
			st.set_uv(Vector2(float(i) / sides, 1.0 - top))
			st.add_vertex(way * (r1 if top == 1 else r0) + Vector3.UP * height * top)
	for i in sides:
		for v: int in [0, 1, 2, 2, 1, 3]:
			st.add_index(i * 2 + v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Magma Market has no rocket: once the beacon is lit, the Launch button
## beams the captain up to the next planet. A column of light closes round
## them, they float up it, shrink to a spark and are gone.
func _beam_out() -> void:
	var dest := Rocket.next_planet()
	if _leaving or not lit or dest.is_empty() or not GameState.planet_complete:
		return
	if get_parent().get_node_or_null("RocketPad") != null:
		return  # a real rocket handles it
	_leaving = true
	Analytics.log_event("planet_launch", {"from": BalanceDB.current_planet_id, "to": dest})
	EventBus.cinematic_changed.emit(true)
	var cam := get_viewport().get_camera_3d()
	var rig := cam.get_parent() as CameraRig if cam else null
	var eye := Node3D.new()   # what the camera follows
	eye.position = LIFT_SPOT + Vector3(0, 1.0, 0)
	add_child(eye)
	if rig:
		rig.cinematic(eye, 12.0)
	# The captain hops onto the spot.
	var cap := get_tree().get_first_node_in_group("captain") as Node3D
	var spot := to_global(LIFT_SPOT)
	if cap:
		cap.set_physics_process(false)
		if cap.global_position.distance_to(spot) > 6.0:
			Juice.dust_puff(get_parent(), cap.global_position, 0.5, 6)
			cap.global_position = spot + Vector3(0, 0, 2.6)
		var from := cap.global_position
		cap.rotation.y = 0.0
		cap.create_tween().tween_method(func(f: float) -> void:
			cap.global_position = from.lerp(spot, f) + Vector3.UP * absf(sin(f * TAU)) * 0.5, 0.0, 1.0, COUNT_IN)
	await get_tree().create_timer(COUNT_IN).timeout
	# Light closes in round them.
	EventBus.sfx_requested.emit("unlock")
	EventBus.cinematic_caption.emit("BEAM UP!")
	EventBus.camera_shake.emit(0.15)
	Juice.ring_wave(get_parent(), spot + Vector3(0, 0.08, 0), 3.0, LIGHT)
	_lift.visible = true
	_lift.scale = Vector3(2.2, 0.05, 2.2)
	var glow := create_tween().set_parallel()
	glow.tween_property(_lift, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	glow.tween_method(func(v: float) -> void: _lift_mat.set_shader_parameter("power", v), 0.0, 0.8, 0.35)
	glow.tween_property(_lamp, "light_energy", 4.0, 0.5)
	glow.tween_property(_lamp, "position", LIFT_SPOT + Vector3(0, 2.0, 0.6), 0.5)
	await get_tree().create_timer(0.45).timeout
	# Up they go.
	if cap:
		var up := cap.create_tween()
		up.tween_method(func(f: float) -> void:
			cap.global_position = spot + Vector3.UP * (7.0 * f * f)
			cap.rotation.y = f * f * 9.0
			cap.scale = Vector3.ONE * lerpf(1.0, 0.06, smoothstep(0.55, 1.0, f)), 0.0, 1.0, 1.7)
		up.tween_callback(func() -> void:
			cap.visible = false
			EventBus.sfx_requested.emit("pickup")
			Juice.star_burst(get_parent(), cap.global_position, [LIGHT, Color.WHITE, Palette.COIN_GOLD], 22, 1.2))
	eye.create_tween().tween_property(eye, "position:y", 4.2, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await get_tree().create_timer(1.85).timeout
	var out := create_tween()
	out.tween_property(_lift, "scale", Vector3(0.05, 1.0, 0.05), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.2).timeout
	EventBus.fade_out_requested.emit()
	await get_tree().create_timer(0.5).timeout
	Travel.begin(get_tree(), dest)


func _set_lit(on: bool, animate: bool) -> void:
	lit = on
	_beam.visible = on
	_lamp.visible = on
	_lamps.mesh = PropKit.cached("hq_lights_on" if on else "hq_lights_off", SceneProps.hq_lights.bind(on), false)
	_motes.emitting = on
	if on and animate:
		_beam.scale = Vector3(0.2, 0.01, 0.2)
		var tw := create_tween()
		tw.tween_property(_beam, "scale", Vector3.ONE, 1.1).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(func(v: float) -> void: _beam_mat.set_shader_parameter("power", v), 4.0, 1.0, 1.4)
		EventBus.camera_shake.emit(0.25)
		EventBus.sfx_requested.emit("unlock")
		Juice.dust_puff(get_parent(), global_position, 2.0, 18)
		Juice.ring_wave(get_parent(), global_position + Vector3(0, 0.12, 0), 4.0, LIGHT)
		Juice.star_burst(get_parent(), global_position + Vector3(0, BEAM_FROM + 0.4, 0), [LIGHT, Color.WHITE, Palette.COIN_GOLD], 30, 1.5)


func _process(delta: float) -> void:
	if not lit:
		return
	_time = fmod(_time + delta * 0.9, 100.0)
	_beam_mat.set_shader_parameter("clock", _time)
	_lift_mat.set_shader_parameter("clock", _time * 2.0)
