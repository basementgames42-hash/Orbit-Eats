class_name GearMenu
extends MenuPanel
## Captain Gear: the three equipped slots, Gear Crates (bought with Star
## Gems) and the collection, where owned items are equipped and levelled up
## with duplicate copies. Opening a crate plays a reveal card.

var _reveal: Control


func _ready() -> void:
	super()
	Gear.changed.connect(func() -> void:
		if is_open():
			refresh())
	EventBus.gems_changed.connect(func(_g: int, _d: int) -> void:
		if is_open():
			refresh())


func _build() -> void:
	content.add_child(make_label("You have %d Star Gems. Gear is kept forever, even through a Franchise reset." % GameState.gems, &"MutedLabel", true))

	add_section("Equipped")
	for s: Dictionary in Gear.slots():
		var id := Gear.equipped(s["id"])
		var card := make_card()
		var col := VBoxContainer.new()
		card.add_child(col)
		if id.is_empty():
			col.add_child(make_label("%s: empty" % s["name"], &"TitleLabel", true))
			col.add_child(make_label("Open crates to find one.", &"MutedLabel", true))
		else:
			var it := Gear.item(id)
			var name_l := make_label("%s: %s  Lv %d" % [s["name"], it["name"], Gear.level(id)], &"TitleLabel", true)
			name_l.add_theme_color_override("font_color", Gear.rarity_color(it["rarity"]).darkened(0.5))
			col.add_child(name_l)
			col.add_child(make_label(Gear.effect_text(id, Gear.level(id)), &"MutedLabel", true))
		content.add_child(card)

	add_section("Crates")
	for c: Dictionary in Gear.crates():
		var card := make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		card.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(make_label(str(c["name"]), &"TitleLabel", true))
		col.add_child(make_label(_odds_text(c), &"MutedLabel", true))
		row.add_child(col)
		var btn := Button.new()
		btn.name = "Buy_" + str(c["id"])
		btn.text = "%d Gems" % int(c["gems"])
		btn.disabled = GameState.gems < int(c["gems"])
		btn.custom_minimum_size = Vector2(240, 110)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var crate_id: String = c["id"]
		btn.pressed.connect(func() -> void:
			var got := Gear.buy_crate(crate_id)
			if not got.is_empty():
				show_reveal(got))
		row.add_child(btn)
		content.add_child(card)

	add_section("Collection  (%d / %d)" % [GameState.gear.size(), Gear.items().size()])
	for it: Dictionary in Gear.items():
		_item_card(it)


func _odds_text(c: Dictionary) -> String:
	var odds: Dictionary = c.get("odds", {})
	var total := 0.0
	for r in odds:
		total += float(odds[r])
	var parts: Array[String] = []
	for r in odds:
		var pct := 100.0 * float(odds[r]) / maxf(total, 0.001)
		parts.append("%s %s%%" % [Gear.rarity(str(r)).get("name", r), ("%.1f" % pct).rstrip("0").rstrip(".")])
	return ", ".join(parts)


func _item_card(it: Dictionary) -> void:
	var id: String = it["id"]
	var owned := Gear.owns(id)
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var swatch := ColorRect.new()
	swatch.color = Gear.rarity_color(it["rarity"]) if owned else Color(0.6, 0.6, 0.65, 0.5)
	swatch.custom_minimum_size = Vector2(16, 0)
	row.add_child(swatch)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var slot_name := ""
	for s: Dictionary in Gear.slots():
		if s["id"] == it["slot"]:
			slot_name = s["name"]
	var rarity_name := str(Gear.rarity(it["rarity"]).get("name", ""))
	if not owned:
		col.add_child(make_label("???", &"TitleLabel", true))
		col.add_child(make_label("%s %s · find it in crates" % [rarity_name, slot_name.to_lower()], &"MutedLabel", true))
		content.add_child(card)
		return
	var lvl := Gear.level(id)
	col.add_child(make_label("%s   Lv %d/%d" % [it["name"], lvl, Gear.max_level()], &"TitleLabel", true))
	var detail := "%s %s · %s" % [rarity_name, slot_name.to_lower(), Gear.effect_text(id, lvl)]
	var need := Gear.copies_needed(id)
	if need > 0:
		detail += "\nCopies: %d / %d to Lv %d (%s)" % [Gear.copies(id), need, lvl + 1, Gear.effect_text(id, lvl + 1)]
	else:
		detail += "\nMax level"
	col.add_child(make_label(detail, &"MutedLabel", true))
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(buttons)
	var equip := Button.new()
	equip.name = "Equip_" + id
	equip.custom_minimum_size = Vector2(210, 80)
	if Gear.is_equipped(id):
		equip.text = "Equipped"
		equip.disabled = true
	else:
		equip.text = "Equip"
		equip.pressed.connect(func() -> void:
			Gear.equip(id)
			EventBus.toast_requested.emit("%s equipped!" % it["name"]))
	buttons.add_child(equip)
	if Gear.can_level_up(id):
		var up := Button.new()
		up.name = "LevelUp_" + id
		up.text = "Level up"
		up.custom_minimum_size = Vector2(210, 80)
		up.pressed.connect(func() -> void:
			if Gear.level_up(id):
				EventBus.sfx_requested.emit("unlock")
				EventBus.toast_requested.emit("%s is now Lv %d!" % [it["name"], Gear.level(id)]))
		buttons.add_child(up)
	content.add_child(card)


# --- Crate reveal -----------------------------------------------------------------

## A card that pops up over the menu with the item found.
func show_reveal(result: Dictionary) -> void:
	if _reveal:
		_reveal.queue_free()
	var it := Gear.item(result["item"])
	var color := Gear.rarity_color(it["rarity"])
	_reveal = Control.new()
	_reveal.name = "Reveal"
	_reveal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_reveal)
	var dim_bg := ColorRect.new()
	dim_bg.color = Color(0.05, 0.05, 0.1, 0.75)
	dim_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal.add_child(dim_bg)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFF4E0")
	sb.border_color = color
	sb.set_border_width_all(14)
	sb.set_corner_radius_all(36)
	sb.content_margin_left = 48
	sb.content_margin_right = 48
	sb.content_margin_top = 48
	sb.content_margin_bottom = 48
	card.add_theme_stylebox_override("panel", sb)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(760, 0)
	_reveal.add_child(card)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	card.add_child(col)
	var rarity_l := _centered(str(Gear.rarity(it["rarity"]).get("name", "")).to_upper(), 40, color.darkened(0.2))
	col.add_child(rarity_l)
	col.add_child(_centered(str(it["name"]), 64, Color("#2B2D42")))
	col.add_child(_centered(Gear.effect_text(result["item"], int(result["level"])), 40, Color("#5C5F7A")))
	var status := "NEW!" if result["new"] else "+1 copy"
	if not result["new"]:
		var need := Gear.copies_needed(result["item"])
		if need > 0:
			status += "  (%d / %d to level up)" % [int(result["copies"]), need]
	col.add_child(_centered(status, 44, Color("#E84855")))
	var ok := Button.new()
	ok.name = "RevealOk"
	ok.text = "Nice!"
	ok.custom_minimum_size = Vector2(0, 110)
	ok.pressed.connect(func() -> void:
		_reveal.queue_free()
		_reveal = null)
	col.add_child(ok)
	# Pop in with a little spin; rarer items get a bigger fanfare.
	await get_tree().process_frame
	card.position = (size - card.size) * 0.5
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2.ONE * 0.2
	card.rotation = -0.4
	var tw := card.create_tween().set_parallel()
	tw.tween_property(card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "rotation", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	EventBus.sfx_requested.emit("unlock" if it["rarity"] in ["epic", "legendary"] else "popup")
	if it["rarity"] in ["epic", "legendary"]:
		EventBus.camera_shake.emit(0.2)


func _centered(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func close() -> void:
	if _reveal:
		_reveal.queue_free()
		_reveal = null
	super()
