class_name TwistCard
extends RefCounted
## Builds a twist card: its looping picture, a tag ("NEW TWIST" /
## "RETURNING"), the twist's name and its rule in a line or two.


static func make(twist_id: String, tag: String = "") -> PanelContainer:
	var d := TwistManager.def(twist_id)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	card.add_child(row)
	var anim := TwistAnim.new()
	anim.twist_id = twist_id
	anim.custom_minimum_size = Vector2(300, 250)
	anim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(anim)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if not tag.is_empty():
		var t := Label.new()
		t.text = tag
		t.theme_type_variation = &"SectionLabel"
		t.add_theme_font_size_override("font_size", 28)
		col.add_child(t)
	var n := Label.new()
	n.text = str(d.get("name", twist_id))
	n.theme_type_variation = &"TitleLabel"
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(n)
	var r := Label.new()
	r.text = str(d.get("rule", ""))
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_size_override("font_size", 32)
	col.add_child(r)
	row.add_child(col)
	return card
