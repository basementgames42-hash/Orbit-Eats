class_name FloatingText
extends RefCounted
## Spawns a short-lived billboard label that rises and fades ("+₡6").


static func spawn(parent: Node, world_pos: Vector3, text: String, color: Color = Palette.COIN_GOLD, size: int = 96) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	# Draw over see-through floors (lava, water) too.
	label.render_priority = 20
	label.outline_render_priority = 19
	label.font_size = size
	label.pixel_size = 0.005
	label.outline_size = 28
	label.modulate = color
	label.outline_modulate = Color(0.17, 0.18, 0.26, 1)
	parent.add_child(label)
	label.global_position = world_pos
	label.scale = Vector3.ONE * 0.5
	label.create_tween().tween_property(label, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := label.create_tween().set_parallel()
	tw.tween_property(label, "global_position", world_pos + Vector3.UP * 1.2, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tw.chain().tween_callback(label.queue_free)
