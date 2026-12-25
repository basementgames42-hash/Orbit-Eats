class_name CodexMenu
extends MenuPanel
## The help menu (the HUD "?" button), with four tabs in this order:
##  How to play  – this planet's twists, then the basics, one picture each.
##  Field Manual – every twist the player has met, with its looping picture;
##                 the rest are question marks.
##  Aliens       – one section per planet; the open one shows a card per alien
##                 (portrait, habits, a joke). Unserved ones are silhouettes.
##  Wardrobe     – the captain and a robot turning in the current look, and
##                 every outfit, hat, extra, tray and robot skin to wear.
## Viewing a tab clears its part of the "new card" badge.

enum Tab { ALIENS, FIELD_MANUAL, WARDROBE, BASICS }

## Tabs as they appear, left to right: picture and name.
const TAB_ORDER: Array[Tab] = [Tab.BASICS, Tab.FIELD_MANUAL, Tab.ALIENS, Tab.WARDROBE]
const TAB_NAMES := {Tab.BASICS: "How to play", Tab.FIELD_MANUAL: "Field Manual", Tab.ALIENS: "Aliens", Tab.WARDROBE: "Wardrobe"}
const TAB_ART := {Tab.BASICS: "chef", Tab.FIELD_MANUAL: "book", Tab.ALIENS: "alien", Tab.WARDROBE: "wardrobe"}

const BASICS := [
	["cook", "Cook and serve", "Stand at a station to pick up food, then carry it to the counter. Finished orders get paid."],
	["cash", "Collect your Credits", "Walk over the coins to pick them up."],
	["thief", "Watch for thieves", "Coins left lying around too long get stolen. Grab them quickly, or let the Cash Vacuum do it."],
	["streak", "Keep them happy", "Each happy customer in a row adds +1% pay, up to +25%. Serve too slowly and they complain, pay less or leave."],
	["upgrade", "Level things up", "Open Upgrades to level up your stations, robots and captain. They work faster and earn more."],
	["robots", "Hire a crew", "Robots cook, serve and take orders for you. They keep earning while you're away, too."],
	["rocket", "Fuel the rocket", "Get everything on the planet to MAX. Then you can buy rocket fuel and fly to the next one."],
	["gems_from", "Spend Star Gems", "You get them from daily quests, planet chests and crates. The Shop has boosts, Gear and looks."],
]

## Someone wants a look that's sold in the Shop's Style Packs.
signal shop_requested

var tab: Tab = Tab.BASICS
var _open_planet: String = ""


func _ready() -> void:
	super()
	var redo := func(_a: Variant = null, _b: Variant = null) -> void:
		if is_open() and tab == Tab.WARDROBE:
			refresh()
	EventBus.cosmetics_changed.connect(redo)


func open() -> void:
	# Something new to read comes first; otherwise the help page.
	if not GameState.field_manual_new.is_empty():
		tab = Tab.FIELD_MANUAL
	elif not GameState.codex_new.is_empty():
		tab = Tab.ALIENS
	else:
		tab = Tab.BASICS
	_open_planet = BalanceDB.current_planet_id
	super()


func show_tab(t: Tab) -> void:
	if t != tab:
		_scroll_box().scroll_vertical = 0
	tab = t
	refresh()


func _build() -> void:
	_build_tabs()
	match tab:
		Tab.BASICS: _build_basics()
		Tab.FIELD_MANUAL: _build_field_manual()
		Tab.ALIENS: _build_aliens()
		Tab.WARDROBE: _build_wardrobe()


func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for t: Tab in TAB_ORDER:
		var b := make_picture_button(TAB_ART[t], TAB_NAMES[t])
		b.name = "Tab%d" % t
		b.toggle_mode = true
		b.button_pressed = tab == t
		style_picture_button(b)
		var has_new := (t == Tab.ALIENS and not GameState.codex_new.is_empty()) \
			or (t == Tab.FIELD_MANUAL and not GameState.field_manual_new.is_empty())
		if has_new and tab != t:
			b.add_child(_dot())
		b.pressed.connect(show_tab.bind(t))
		row.add_child(b)
	content.add_child(row)


## The red "something new" dot on a tab.
func _dot() -> Control:
	var d := Panel.new()
	d.name = "New"
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#E63946")
	sb.border_color = Color.WHITE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(17)
	d.add_theme_stylebox_override("panel", sb)
	d.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	d.offset_left = -26.0
	d.offset_right = 8.0
	d.offset_top = -8.0
	d.offset_bottom = 26.0
	return d


# --- How to play ----------------------------------------------------------------

func _build_basics() -> void:
	_build_here()
	add_section("The basics")
	for b: Array in BASICS:
		var card := make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		card.add_child(row)
		row.add_child(UiArt.make(b[0], Vector2(228, 190)))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_child(make_label(b[1], &"TitleLabel", true))
		var text := make_label(b[2], &"", true)
		text.add_theme_font_size_override("font_size", 33)
		col.add_child(text)
		row.add_child(col)
		content.add_child(card)


## This planet's twists.
func _build_here() -> void:
	var here := TwistManager.active_twists()
	add_section("On %s" % BalanceDB.get_planet_value("display_name", "this planet"))
	if here.is_empty():
		content.add_child(make_label("No twists on this planet. Enjoy the calm!", &"MutedLabel", true))
	for id in here:
		content.add_child(TwistCard.make(id, "NEW TWIST" if TwistManager.is_new_twist(id) else "RETURNING"))


# --- Field Manual ----------------------------------------------------------------

func _build_field_manual() -> void:
	var here := TwistManager.active_twists()
	var ids := TwistManager.all_twist_ids()
	var seen: Array = ids.filter(func(id: String) -> bool: return GameState.field_manual.has(id))
	content.add_child(_progress("%d / %d twists discovered" % [seen.size(), ids.size()], seen.size(), ids.size()))
	# The planet you're on first, then the others you've met.
	var order: Array = here.duplicate()
	for id: String in seen:
		if not order.has(id):
			order.append(id)
	for id: String in order:
		var tag := "NEW!" if GameState.field_manual_new.has(id) else ("ON THIS PLANET" if here.has(id) else "")
		content.add_child(TwistCard.make(id, tag))
	var unmet: Array = ids.filter(func(id: String) -> bool: return not order.has(id))
	if not unmet.is_empty():
		add_section("Still to find")
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		for id: String in unmet:
			grid.add_child(_unmet_twist(id))
		content.add_child(grid)
	GameState.mark_field_manual_viewed.call_deferred()


func _unmet_twist(id: String) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#E6DAC4")
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	card.add_child(col)
	var q := make_label("???", &"TitleLabel")
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 48)
	q.add_theme_color_override("font_color", Color("#A8977A"))
	col.add_child(q)
	var planets: Array = BalanceDB.get_global("planets", [])
	for i in planets.size():
		if str(BalanceDB.planet_config(str(planets[i]["id"])).get("twists", {}).get("new", "")) == id:
			var where := make_label("Planet %d" % (i + 1), &"MutedLabel")
			where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			where.add_theme_font_size_override("font_size", 27)
			col.add_child(where)
	return card


## A line of text over a progress bar.
func _progress(text: String, value: int, total: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.add_child(make_label(text, &"TitleLabel", true))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 24)
	bar.max_value = maxf(1.0, total)
	bar.value = value
	bar.show_percentage = false
	col.add_child(bar)
	return col


# --- Aliens ------------------------------------------------------------------------

## One heading per visited planet (this one first); tapping it opens its cards.
func _build_aliens() -> void:
	var order: Array = [BalanceDB.current_planet_id]
	for id in GameState.planets_reached:
		if not order.has(id):
			order.append(id)
	if not order.has(_open_planet):
		_open_planet = order[0]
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
		var has_new := false
		for sp: Dictionary in species:
			seen += int(GameState.codex_seen.has(sp["id"]))
			has_new = has_new or GameState.codex_new.has(sp["id"])
		var is_open_one := planet_id == _open_planet
		content.add_child(_planet_heading(planet_id, str(cfg.get("display_name", planet_id)), seen, species.size(), is_open_one, has_new))
		if not is_open_one:
			continue
		var rewards: Array = cfg.get("codex_rewards", [])
		if not rewards.is_empty():
			var names: Array[String] = []
			var all_unlocked := true
			for r: Dictionary in rewards:
				names.append(str(r.get("name", r["id"])))
				all_unlocked = all_unlocked and GameState.cosmetics.has(r["id"])
			content.add_child(make_label(("Unlocked: " if all_unlocked else "Serve them all to unlock: ") + ", ".join(names), &"MutedLabel", true))
		for sp: Dictionary in species:
			content.add_child(_alien_card(sp, GameState.codex_seen.has(sp["id"]), GameState.codex_new.has(sp["id"])))
	# The player has now seen these cards.
	GameState.mark_codex_viewed.call_deferred()


func _planet_heading(planet_id: String, planet_name: String, seen: int, total: int, is_open_one: bool, has_new: bool) -> Control:
	var b := Button.new()
	b.name = "Planet_" + planet_id
	b.custom_minimum_size = Vector2(0, 96)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#2B2D42") if is_open_one else Color.WHITE
		sb.border_color = Color(0.168627, 0.176471, 0.258824, 0.16)
		sb.set_border_width_all(0 if is_open_one else 3)
		if state == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.set_border_width_all(0)
		sb.set_corner_radius_all(26)
		b.add_theme_stylebox_override(state, sb)
	var ink := Color.WHITE if is_open_one else Color("#2B2D42")
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 28.0
	row.offset_right = -28.0
	row.add_theme_constant_override("separation", 16)
	b.add_child(row)
	var name_l := make_label(planet_name, &"TitleLabel")
	name_l.add_theme_font_size_override("font_size", 38)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.add_theme_color_override("font_color", ink)
	row.add_child(name_l)
	if has_new:
		var fresh := make_label("NEW!", &"SectionLabel")
		fresh.add_theme_color_override("font_color", Color("#FF7A85") if is_open_one else Color("#E63946"))
		row.add_child(fresh)
	var count := make_label("%d / %d" % [seen, total], &"TitleLabel")
	count.add_theme_font_size_override("font_size", 36)
	count.add_theme_color_override("font_color", Color("#FFC93C") if is_open_one else (Color("#1E948A") if seen == total else Color("#5C6178")))
	row.add_child(count)
	var arrow := make_label("▾" if is_open_one else "▸", &"TitleLabel")
	arrow.add_theme_color_override("font_color", ink)
	row.add_child(arrow)
	b.pressed.connect(func() -> void:
		_open_planet = planet_id
		refresh())
	return b


func _alien_card(sp: Dictionary, known: bool, is_new: bool) -> Control:
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	card.add_child(row)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#DDF1FB") if known else Color("#E4E6EE")
	sb.set_corner_radius_all(26)
	frame.add_theme_stylebox_override("panel", sb)
	frame.add_child(Portrait.alien(str(sp["id"]), known, Vector2(220, 220)))
	row.add_child(frame)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	var name_row := HBoxContainer.new()
	name_row.add_child(make_label(str(sp.get("name", sp["id"])) if known else "???", &"TitleLabel"))
	if is_new:
		name_row.add_child(make_label("  NEW!", &"SectionLabel"))
	col.add_child(name_row)
	if known:
		col.add_child(make_label(str(sp.get("trait", "")), &"MutedLabel", true))
		var lore := make_label(str(sp.get("lore", "")), &"", true)
		lore.add_theme_font_size_override("font_size", 32)
		col.add_child(lore)
	else:
		col.add_child(make_label("Serve one to add its card.", &"MutedLabel", true))
	row.add_child(col)
	return card


# --- Wardrobe ------------------------------------------------------------------

func _build_wardrobe() -> void:
	content.add_child(_wardrobe_preview())
	var owned := 0
	for c: Dictionary in Cosmetics.defs():
		owned += int(Cosmetics.owned(c["id"]))
	content.add_child(_progress("%d / %d looks collected" % [owned, Cosmetics.defs().size()], owned, Cosmetics.defs().size()))
	for slot: Dictionary in Cosmetics.slots():
		var slot_id: String = slot["id"]
		add_section({"outfit": "Outfits", "hat": "Hats", "extra": "Extras", "tray": "Trays", "robot_skin": "Robots"}.get(slot_id, str(slot.get("name", slot_id))))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		grid.add_child(LookTile.make(slot_id, ""))
		var looks := Cosmetics.in_slot(slot_id)
		# Yours first, then the ones still to get.
		for mine: bool in [true, false]:
			for c: Dictionary in looks:
				if Cosmetics.owned(c["id"]) == mine:
					grid.add_child(LookTile.make(slot_id, str(c["id"]), func() -> void: shop_requested.emit()))
		for i in posmod(-grid.get_child_count(), 3):   # keep the last row's cards the same width
			var filler := Control.new()
			filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(filler)
		content.add_child(grid)


## The captain and a robot turning in the equipped look.
func _wardrobe_preview() -> Control:
	var frame := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#CDEBF7")
	sb.set_corner_radius_all(30)
	frame.add_theme_stylebox_override("panel", sb)
	var holder := SubViewportContainer.new()
	holder.name = "WardrobePreview"
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(0, 420)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(holder)
	var vp := Portrait.stage(Vector2i(860, 420))
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	holder.add_child(vp)
	Portrait.aim(vp, AABB(Vector3(-0.6, -0.04, -0.4), Vector3(1.3, 1.78, 0.8)), Vector3(0, 0.2, -1.0))
	var captain := Portrait.dressed_captain()
	captain.name = "PreviewCaptain"
	captain.position = Vector3(-0.6, 0, 0)
	vp.add_child(captain)
	var robot := Portrait.dressed_robot()
	robot.name = "PreviewRobot"
	robot.position = Vector3(0.8, 0, 0.2)
	robot.scale = Vector3.ONE * 0.9
	vp.add_child(robot)
	for n: Node3D in [captain, robot]:
		Portrait.thicken_outlines(n)
		var tw := n.create_tween().set_loops()
		tw.tween_property(n, "rotation:y", TAU, 7.0).from(0.0)
	return frame
