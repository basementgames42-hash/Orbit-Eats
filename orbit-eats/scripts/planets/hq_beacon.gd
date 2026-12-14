class_name HQBeacon
extends Node3D
## Magma Market's final unlock: the Galactic HQ beacon. It stands dark until
## "hq_beacon" is bought, then lights up with a beam into the sky. Lighting
## it unlocks Franchise Mode (GameState.franchise_unlocked, opened from the Upgrades menu).

@export var unlock_id: String = "hq_beacon"

var _beam: MeshInstance3D
var _lamp: OmniLight3D
var lit: bool = false
var _time: float = 0.0


func _ready() -> void:
	var art := ModelFactory.glb("hq_beacon")
	if art == null:
		art = Node3D.new()
		var base := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.5
		c.bottom_radius = 1.1
		c.height = 3.0
		c.radial_segments = 8
		base.mesh = c
		base.material_override = Palette.mat(Palette.CHROME)
		base.position.y = 1.5
		art.add_child(base)
	add_child(art)
	_beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.35
	bm.bottom_radius = 0.2
	bm.height = 30.0
	bm.radial_segments = 12
	bm.rings = 1
	_beam.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.18, 0.77, 0.71, 0.55)
	_beam.material_override = mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position.y = 3.2 + 15.0
	add_child(_beam)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Palette.ROBOT_TEAL
	_lamp.light_energy = 3.0
	_lamp.omni_range = 8.0
	_lamp.position.y = 3.3
	add_child(_lamp)
	_set_lit(GameState.is_unlocked(unlock_id), false)
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == unlock_id:
			_set_lit(true, true))


func _set_lit(on: bool, animate: bool) -> void:
	lit = on
	_beam.visible = on
	_lamp.visible = on
	if on and animate:
		_beam.scale = Vector3(1, 0.02, 1)
		create_tween().tween_property(_beam, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		EventBus.camera_shake.emit(0.3)
		EventBus.sfx_requested.emit("unlock")
		Juice.dust_puff(get_parent(), global_position, 2.0, 18)


func _process(delta: float) -> void:
	if not lit:
		return
	_time += delta
	_beam.rotation.y += delta * 0.8
	(_beam.material_override as StandardMaterial3D).albedo_color.a = 0.45 + sin(_time * 3.0) * 0.12
