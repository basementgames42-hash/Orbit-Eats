class_name TwistCard
extends RefCounted
## Builds a twist card: its looping picture, a tag ("NEW TWIST" /
## "RETURNING"), the twist's name and its rule in a line or two.


## The big version for the pop-up on a new planet: the picture on top, then
## the name and the rule in large, easy to read words.
static func make_big(twist_id: String, tag: String) -> PanelContainer:
	var d := TwistManager.def(twist_id)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	var anim := TwistAnim.new()
	anim.twist_id = twist_id
	anim.custom_minimum_size = Vector2(660, 550)
	anim.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(anim)
	for line: Array in [[tag, &"SectionLabel", 34], [str(d.get("name", twist_id)), &"HeaderLabel", 64], [str(d.get("rule", "")), &"", 40]]:
		var l := Label.new()
		l.text = line[0]
		l.theme_type_variation = line[1]
		l.add_theme_font_size_override("font_size", line[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	return card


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
