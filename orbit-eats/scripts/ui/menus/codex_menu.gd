class_name CodexMenu
extends MenuPanel
## The help menu (the HUD "?" button), with three tabs in this order:
##  Field Manual  – the current planet's twists first ("how this planet
##                  works"), then every other twist the player has met, with
##                  its card and animation; unmet twists stay hidden.
##  Aliens        – one card per species on this planet. Served species show a
##                  turning 3D portrait, their trait and lore; the rest are
##                  black silhouettes.
##  Wardrobe      – outfits, hats, extras, trays and robot skins earned from
##                  Codex rewards and Weekly Events, with a 3D preview.
## Viewing a tab clears its part of the "new card" badge.

enum Tab { ALIENS, FIELD_MANUAL, WARDROBE }

## Tabs as they appear, left to right.
const TAB_ORDER: Array[Tab] = [Tab.FIELD_MANUAL, Tab.ALIENS, Tab.WARDROBE]
const TAB_NAMES := {Tab.FIELD_MANUAL: "Field Manual", Tab.ALIENS: "Aliens", Tab.WARDROBE: "Wardrobe"}

var tab: Tab = Tab.FIELD_MANUAL

const PORTRAIT_SIZE := Vector2i(220, 220)

static var _silhouette_mat: StandardMaterial3D


func open() -> void:
	# The Field Manual comes first, unless only an alien card is new.
	tab = Tab.ALIENS if not GameState.codex_new.is_empty() and GameState.field_manual_new.is_empty() else Tab.FIELD_MANUAL
	super()


func show_tab(t: Tab) -> void:
	tab = t
	refresh()


func _build() -> void:
	_build_tabs()
	if tab == Tab.FIELD_MANUAL:
		_build_field_manual()
	elif tab == Tab.WARDROBE:
		_build_wardrobe()
	else:
		_build_aliens()


func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	for t: Tab in TAB_ORDER:
		var b := Button.new()
		b.name = "Tab%d" % t
		b.text = TAB_NAMES[t]
		b.toggle_mode = true
		b.theme_type_variation = &"ToggleButton"
		b.button_pressed = tab == t
		b.custom_minimum_size = Vector2(0, 90)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var has_new := false
		if t == Tab.ALIENS:
			has_new = not GameState.codex_new.is_empty()
		elif t == Tab.FIELD_MANUAL:
			has_new = not GameState.field_manual_new.is_empty()
		if has_new and tab != t:
			b.text += " •"
		b.pressed.connect(show_tab.bind(t))
		row.add_child(b)
	content.add_child(row)


func _build_field_manual() -> void:
	# This planet's twists first: what the old "?" Twist Guide showed.
	var here := TwistManager.active_twists()
	add_section("On %s" % BalanceDB.get_planet_value("display_name", "this planet"))
	if here.is_empty():
		content.add_child(make_label("No twists on this planet. Enjoy the calm!", &"MutedLabel", true))
	for id in here:
		content.add_child(TwistCard.make(id, "NEW TWIST" if TwistManager.is_new_twist(id) else "RETURNING"))
	var ids := TwistManager.all_twist_ids()
	var seen := 0
	for id in ids:
		if GameState.field_manual.has(id):
			seen += 1
	add_section("Field Manual")
	content.add_child(make_label("%d / %d twists discovered" % [seen, ids.size()], &"TitleLabel", true))
	for id in ids:
		if here.has(id):
			continue
		if GameState.field_manual.has(id):
			var card := TwistCard.make(id, "NEW!" if GameState.field_manual_new.has(id) else "")
			content.add_child(card)
		else:
			var locked := make_card()
			var col := VBoxContainer.new()
			col.add_child(make_label("???", &"TitleLabel"))
			col.add_child(make_label("A twist from another planet. Keep exploring!", &"MutedLabel", true))
			locked.add_child(col)
			content.add_child(locked)
	GameState.mark_field_manual_viewed.call_deferred()


## One section per visited planet (current planet first), each with its
## progress bar, species cards and the cosmetic reward for completing it.
func _build_aliens() -> void:
	var order: Array = [BalanceDB.current_planet_id]
	for id in GameState.planets_reached:
		if not order.has(id):
			order.append(id)
	var shown: Dictionary = {}
	for planet_id: String in order:
		var cfg := BalanceDB.planet_config(planet_id)
		var species: Array = []
		for sp: Dictionary in cfg.get("customers", []):
			if not shown.has(sp["id"]):
				species.append(sp)
				shown[sp["id"]] = true
		if species.is_empty():
			continue
		var seen := 0
		for sp: Dictionary in species:
			if GameState.codex_seen.has(sp["id"]):
				seen += 1
		var head := VBoxContainer.new()
		head.add_child(make_label("%s: %d / %d species served" % [
			cfg.get("display_name", planet_id), seen, species.size()], &"TitleLabel", true))
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(0, 24)
		bar.max_value = maxf(1.0, species.size())
		bar.value = seen
		bar.show_percentage = false
		head.add_child(bar)
		var rewards: Array = cfg.get("codex_rewards", [])
		if not rewards.is_empty():
			var names: Array[String] = []
			var all_unlocked := true
			for r: Dictionary in rewards:
				names.append(str(r.get("name", r["id"])))
				if not GameState.cosmetics.has(r["id"]):
					all_unlocked = false
			head.add_child(make_label(("Unlocked: " if all_unlocked else "Complete for: ") + ", ".join(names), &"MutedLabel", true))
		content.add_child(head)
		for sp: Dictionary in species:
			content.add_child(_make_card(sp, GameState.codex_seen.has(sp["id"]), GameState.codex_new.has(sp["id"])))
	# The player has now seen these cards.
	GameState.mark_codex_viewed.call_deferred()


func _make_card(sp: Dictionary, discovered: bool, is_new: bool) -> Control:
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	card.add_child(row)
	row.add_child(_make_portrait(sp["id"], discovered))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	var name_row := HBoxContainer.new()
	name_row.add_child(make_label(sp.get("name", sp["id"]) if discovered else "???", &"TitleLabel"))
	if is_new:
		var tag := make_label("  NEW!", &"SectionLabel")
		name_row.add_child(tag)
	col.add_child(name_row)
	if discovered:
		col.add_child(make_label(sp.get("trait", ""), &"MutedLabel", true))
		col.add_child(make_label(sp.get("lore", ""), &"", true))
	else:
		col.add_child(make_label("Serve one to add its card.", &"MutedLabel", true))
	row.add_child(col)
	return card


func _make_portrait(species_id: String, discovered: bool) -> Control:
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(PORTRAIT_SIZE)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = PORTRAIT_SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(vp)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 1.0)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 150, 0)
	vp.add_child(light)

	var model := ModelFactory.species(species_id)
	vp.add_child(model)
	if discovered:
		var tw := model.create_tween().set_loops()
		tw.tween_property(model, "rotation:y", TAU, 6.0).from(0.0)
	else:
		_silhouette(model)

	# Models face -Z, so the camera sits on the -Z side looking back at them.
	var cam := Camera3D.new()
	cam.fov = 40.0
	var eye := Vector3(0, 0.95, -2.3)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, 0.62, 0) - eye), eye)
	vp.add_child(cam)
	return holder


func _silhouette(node: Node) -> void:
	if _silhouette_mat == null:
		_silhouette_mat = StandardMaterial3D.new()
		_silhouette_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_silhouette_mat.albedo_color = Palette.DARK
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _silhouette_mat


# --- Wardrobe ------------------------------------------------------------------

func _build_wardrobe() -> void:
	content.add_child(_wardrobe_preview())
	var owned := 0
	for c: Dictionary in Cosmetics.defs():
		if Cosmetics.owned(c["id"]):
			owned += 1
	content.add_child(make_label("%d / %d collected. Earn more from Codex rewards and Weekly Events." % [owned, Cosmetics.defs().size()], &"MutedLabel", true))
	for slot: Dictionary in Cosmetics.slots():
		var slot_id: String = slot["id"]
		add_section(str(slot.get("name", slot_id)))
		_wardrobe_row(slot_id, "", "Default", "The standard look.")
		for c: Dictionary in Cosmetics.in_slot(slot_id):
			_wardrobe_row(slot_id, c["id"], str(c.get("name", c["id"])), str(c.get("source", "")))


func _wardrobe_row(slot: String, id: String, title_text: String, detail: String) -> void:
	var have := id.is_empty() or Cosmetics.owned(id)
	var wearing := Cosmetics.equipped(slot) == id
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label(title_text if have else "%s  (locked)" % title_text, &"TitleLabel", true))
	col.add_child(make_label(detail, &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = "Wear_%s_%s" % [slot, id if not id.is_empty() else "default"]
	btn.custom_minimum_size = Vector2(220, 100)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.text = "Wearing" if wearing else ("Wear" if have else "Locked")
	btn.disabled = wearing or not have
	btn.pressed.connect(func() -> void:
		if Cosmetics.equip(slot, id):
			EventBus.sfx_requested.emit("pickup")
			refresh())
	row.add_child(btn)
	content.add_child(card)


## A turning 3D preview of the captain (and a robot) in the equipped look.
func _wardrobe_preview() -> Control:
	var holder := SubViewportContainer.new()
	holder.name = "WardrobePreview"
	holder.stretch = true
	holder.custom_minimum_size = Vector2(0, 420)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(860, 420)
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 1.0)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 150, 0)
	vp.add_child(light)

	var captain := Node3D.new()
	captain.name = "PreviewCaptain"
	var art := ModelFactory.glb("captain")
	if art:
		captain.add_child(art)
		Cosmetics.apply_captain(captain, art.find_child("captain_head", true, false))
	captain.position = Vector3(-0.55, 0, 0)
	vp.add_child(captain)
	var robot := ModelFactory.robot("waiter_bot")
	robot.name = "PreviewRobot"
	Cosmetics.apply_robot(robot)
	robot.position = Vector3(0.75, 0, 0.2)
	robot.scale = Vector3.ONE * 0.9
	vp.add_child(robot)
	for n: Node3D in [captain, robot]:
		var tw := n.create_tween().set_loops()
		tw.tween_property(n, "rotation:y", TAU, 7.0).from(0.0)

	var cam := Camera3D.new()
	cam.fov = 38.0
	var eye := Vector3(0.1, 1.3, -3.4)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0.1, 0.75, 0) - eye), eye)
	vp.add_child(cam)
	return holder
