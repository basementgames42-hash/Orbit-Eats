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
	EventBus.launch_requested.connect(_beam_out)


## Magma Market has no rocket: once the beacon is lit, the Launch button
## beams the captain up its light to the next planet. The beam widens and
## flares, the captain rises into it and fades, then the travel screen.
func _beam_out() -> void:
	var dest := Rocket.next_planet()
	if not lit or dest.is_empty() or not GameState.planet_complete:
		return
	if get_parent().get_node_or_null("RocketPad") != null:
		return  # a real rocket handles it
	Analytics.log_event("planet_launch", {"from": BalanceDB.current_planet_id, "to": dest})
	EventBus.cinematic_changed.emit(true)
	EventBus.sfx_requested.emit("unlock")
	var cap := get_tree().get_first_node_in_group("captain") as Node3D
	var tw := create_tween().set_parallel()
	tw.tween_property(_beam, "scale", Vector3(4.0, 1.0, 4.0), 0.8).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_lamp, "light_energy", 9.0, 0.8)
	if cap:
		cap.set_physics_process(false)
		tw.tween_property(cap, "global_position", global_position + Vector3(0, 0.2, 1.2), 0.6)
		tw.chain().tween_property(cap, "global_position:y", 9.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(cap, "scale", Vector3(0.3, 1.6, 0.3), 1.4)
	EventBus.camera_shake.emit(0.25)
	await get_tree().create_timer(2.0).timeout
	EventBus.fade_out_requested.emit()
	await get_tree().create_timer(0.5).timeout
	Travel.begin(get_tree(), dest)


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
