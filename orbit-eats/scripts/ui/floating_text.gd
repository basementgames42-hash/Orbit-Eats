class_name FloatingText
extends RefCounted
## Spawns a short-lived billboard label that rises and fades ("+₡6").


static func spawn(parent: Node, world_pos: Vector3, text: String, color: Color = Palette.COIN_GOLD, size: int = 96) -> void:
	# Two texts at once ("Late!" and a complaint) sit above one another.
	for other: Node3D in parent.get_tree().get_nodes_in_group(&"floating_text"):
		var gap := other.global_position - world_pos
		if absf(gap.y) < 0.5 and Vector2(gap.x, gap.z).length() < 1.8:
			world_pos.y = other.global_position.y + 0.55
	var label := Label3D.new()
	label.add_to_group(&"floating_text")
	label.text = text
	label.font = Fonts.heavy
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	# Draw over see-through floors (lava, water) too.
	label.render_priority = 20
	label.outline_render_priority = 19
	label.font_size = size
	label.pixel_size = 0.005
	label.outline_size = 28
	label.modulate = color
	label.outline_modulate = Color(0.17, 0.18, 0.26) if color.get_luminance() > 0.4 else Color("#FFF8EA")
	parent.add_child(label)
	label.global_position = world_pos
	label.scale = Vector3.ONE * 0.5
	label.create_tween().tween_property(label, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tw := label.create_tween().set_parallel()
	tw.tween_property(label, "global_position", world_pos + Vector3.UP * 1.2, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	tw.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.5)
	tw.chain().tween_callback(label.queue_free)
