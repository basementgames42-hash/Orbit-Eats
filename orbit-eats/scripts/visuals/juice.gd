class_name Juice
extends RefCounted
## Small reusable game-feel effects.

static var _dust_mat: StandardMaterial3D
static var _dust_mesh: SphereMesh


## A ring of dust puffs that burst outward and fade (stations landing, etc.).
static func dust_puff(parent: Node, world_pos: Vector3, radius: float = 1.0, count: int = 10) -> void:
	if _dust_mat == null:
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.albedo_color = Color(0.85, 0.87, 0.9, 0.8)
		_dust_mesh = SphereMesh.new()
		_dust_mesh.radius = 0.18
		_dust_mesh.height = 0.36
		_dust_mesh.radial_segments = 8
		_dust_mesh.rings = 4
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = world_pos
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = _dust_mesh
		mi.material_override = _dust_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		var angle := TAU * i / count + randf_range(-0.2, 0.2)
		var dir := Vector3(cos(angle), 0, sin(angle))
		mi.position = dir * radius * 0.4 + Vector3.UP * 0.15
		mi.scale = Vector3.ONE * randf_range(0.6, 1.0)
		var tw := mi.create_tween().set_parallel()
		tw.tween_property(mi, "position", dir * radius * randf_range(1.0, 1.5) + Vector3.UP * randf_range(0.2, 0.5), 0.5) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.55).set_ease(Tween.EASE_IN)
	root.get_tree().create_timer(0.6).timeout.connect(root.queue_free)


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
