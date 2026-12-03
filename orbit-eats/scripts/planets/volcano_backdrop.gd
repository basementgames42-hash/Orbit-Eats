class_name VolcanoBackdrop
extends Node3D
## Magma Market scenery: a smoking volcano behind the diner, glowing lava
## pools in the basalt outside, and ember particles drifting up around the
## camera. During an Eruption the volcano spews, the embers thicken and a
## red light flickers.

@export var follow_path: NodePath
@export var volcano_position: Vector3 = Vector3(4, 0, -34)

var _follow: Node3D
var _embers: CPUParticles3D
var _heavy: CPUParticles3D
var _spew: CPUParticles3D
var _smoke: CPUParticles3D
var _light: OmniLight3D
var _crater_glow: OmniLight3D
var _time: float = 0.0


func _ready() -> void:
	_follow = get_node_or_null(follow_path)
	var volcano := ModelFactory.glb("volcano")
	if volcano == null:
		volcano = Node3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 3.0
		cone.bottom_radius = 16.0
		cone.height = 12.0
		cone.radial_segments = 16
		cone.rings = 2
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = Palette.mat(Color("#2B2D42"))
		mi.position.y = 6.0
		volcano.add_child(mi)
		var lava := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 2.6
		lm.bottom_radius = 2.6
		lm.height = 0.2
		lava.mesh = lm
		lava.material_override = Palette.mat(Color("#FF6B35"), 3.0)
		lava.position.y = 12.0
		volcano.add_child(lava)
	else:
		volcano.scale = Vector3.ONE * 4.0
	add_child(volcano)
	volcano.position = volcano_position
	# The diner's island floats in space, so the volcano gets its own
	# floating basalt rock beneath it.
	var rock := MeshInstance3D.new()
	rock.name = "VolcanoRock"
	var rm := CylinderMesh.new()
	rm.top_radius = 15.0
	rm.bottom_radius = 4.0
	rm.height = 12.0
	rm.radial_segments = 32
	rm.rings = 2
	rock.mesh = rm
	rock.material_override = Palette.mat(Color("#2B2D42"))
	rock.position = volcano_position + Vector3(0, -6.05, 0)
	add_child(rock)
	var top := volcano_position + Vector3(0, 12.5, 0)
	_crater_glow = OmniLight3D.new()
	_crater_glow.light_color = Color("#FF6B35")
	_crater_glow.light_energy = 3.0
	_crater_glow.omni_range = 18.0
	_crater_glow.position = top
	add_child(_crater_glow)
	_smoke = _particles(60, top, Vector3(0, 1, 0), Color(0.25, 0.22, 0.25, 0.6), 1.6, 6.0, Vector3(1.5, 0.5, 1.5))
	_smoke.gravity = Vector3(0.6, 0.6, 0)
	_spew = _particles(120, top, Vector3(0, 1, 0), Color("#FF8C42"), 0.35, 2.0, Vector3(1, 0.2, 1))
	_spew.initial_velocity_min = 8.0
	_spew.initial_velocity_max = 14.0
	_spew.spread = 30.0
	_spew.gravity = Vector3(0, -9.0, 0)
	_spew.emitting = false
	_embers = _particles(90, Vector3(0, 0.3, 0), Vector3(0, 1, 0), Color("#FFD166"), 0.07, 4.0, Vector3(12, 0.3, 12))
	_heavy = _particles(260, Vector3(0, 0.3, 0), Vector3(0, 1, 0), Color("#FF6B35"), 0.09, 3.0, Vector3(12, 0.3, 12))
	_heavy.emitting = false
	if bool(GameState.get_setting("battery_saver", false)):
		_embers.amount = 45
	_light = OmniLight3D.new()
	_light.light_color = Color("#FF4B1F")
	_light.light_energy = 0.0
	_light.omni_range = 30.0
	_light.position = Vector3(0, 8, -6)
	add_child(_light)
	EventBus.rush_changed.connect(_on_rush)
	_on_rush(Economy.rush_active)


func _particles(amount: int, pos: Vector3, dir: Vector3, color: Color, size: float, life: float, box: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = dir
	p.spread = 20.0
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	q.material = m
	p.mesh = q
	p.position = pos
	add_child(p)
	return p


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
	if Economy.rush_active and not bool(GameState.get_setting("reduce_motion", false)):
		flicker = 0.6 + absf(sin(_time * 7.0)) * 0.8 + randf() * 0.3
	_light.light_energy = move_toward(_light.light_energy, flicker, delta * 6.0)
	_crater_glow.light_energy = 3.0 + sin(_time * 2.0) * 0.6 + (2.0 if Economy.rush_active else 0.0)
