class_name TwistCard
extends RefCounted
## Builds a twist card: looping illustration, a tag ("NEW TWIST" /
## "RETURNING"), the twist name and its one-line rule.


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
	anim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(anim)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if not tag.is_empty():
		var t := Label.new()
		t.text = tag
		t.theme_type_variation = &"SectionLabel"
		col.add_child(t)
	var n := Label.new()
	n.text = str(d.get("name", twist_id))
	n.theme_type_variation = &"TitleLabel"
	col.add_child(n)
	var r := Label.new()
	r.text = str(d.get("rule", ""))
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(r)
	row.add_child(col)
	return card
