class_name ShopMenu
extends MenuPanel
## The Shop. Star Gems and Star Tokens on hand stay in view at the top, shortcuts jump to each
## part, and everything shows what you get:
##   1. The Starter Bundle, until it's bought.
##   2. ×2 Boost time (a free video, or Star Gems).
##   3. Gear Crates (Star Gems), with their odds.
##   4. Looks for Star Gems, then the Style Packs (real money).
##   5. Star Gem and Star Token packs, Remove Forced Ads and Restore Purchases.
## Real-money buying runs through IAPManager (a mock store in this build:
## nothing is charged). Products come from global.json "iap".

signal gear_reveal_requested(result: Dictionary)
signal gear_requested
signal wardrobe_requested
signal boost_upgrade_requested

const TEAL := Color("#2EC4B6")
const GREEN := Color("#58B947")

var _gem_count: Label
var _token_count: Label
var _parts: Dictionary = {}   # shortcut -> its heading


func _ready() -> void:
	super()
	_build_wallet()
	IAPManager.purchased.connect(func(_id: String) -> void: _refresh_if_open())
	EventBus.gems_changed.connect(func(_g: int, _d: int) -> void: _refresh_if_open())
	EventBus.star_tokens_changed.connect(func(_t: int, _d: int) -> void: _refresh_if_open())
	EventBus.boost_changed.connect(_refresh_if_open)
	EventBus.cosmetics_changed.connect(_refresh_if_open)
	AdsManager.rewarded_ready_changed.connect(func(_ok: bool) -> void: _refresh_if_open())


var _stale: bool = false


## Several things can change at once (gems, looks, boost): rebuild once.
func _refresh_if_open() -> void:
	if is_open() and not _stale:
		_stale = true
		(func() -> void:
			_stale = false
			if is_open():
				refresh()).call_deferred()


func open() -> void:
	GameState.hints_seen["shop_opened"] = true  # clears the first-visit badge
	super()


func _process(delta: float) -> void:
	super(delta)  # drag-scroll momentum
	if is_open() and Engine.get_process_frames() % 30 == 0:
		var l := content.find_child("BoostLeft", true, false) as Label
		if l:
			l.text = _boost_note()


func _build() -> void:
	_gem_count.text = HUD.format_number(GameState.gems)
	_token_count.text = HUD.format_number(GameState.star_tokens)
	_parts.clear()
	_build_shortcuts()
	_build_starter()
	_build_boosts()
	_build_crates()
	_build_looks()
	_build_packs()
	_build_gem_packs()
	_build_token_packs()
	_build_footer()


# --- Top: the wallet and shortcuts ------------------------------------------------

func _build_wallet() -> void:
	var pill := PanelContainer.new()
	pill.name = "Wallet"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#2B2D42")
	sb.set_corner_radius_all(32)
	sb.content_margin_left = 20
	sb.content_margin_right = 26
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	pill.add_child(row)
	row.add_child(UiArt.make("gem", Vector2(48, 48)))
	_gem_count = make_label("0", &"TitleLabel")
	_gem_count.name = "GemCount"
	_gem_count.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(_gem_count)
	row.add_child(UiArt.make("star", Vector2(48, 48)))
	_token_count = make_label("0", &"TitleLabel")
	_token_count.name = "TokenCount"
	_token_count.add_theme_color_override("font_color", Color.WHITE)
	row.add_child(_token_count)
	var header := title_label.get_parent()
	header.add_child(pill)
	header.move_child(pill, close_button.get_index())
	(header as BoxContainer).add_theme_constant_override("separation", 22)


func _build_shortcuts() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for s: Array in [["boost", "Boost"], ["gear_crate", "Gear"], ["wardrobe", "Looks"], ["gems_small", "Gems"], ["stars_small", "Tokens"]]:
		var b := make_picture_button(s[0], s[1])
		b.name = "Go" + str(s[1])
		style_picture_button(b)
		b.pressed.connect(func() -> void: scroll_to(_parts.get(s[1])))
		row.add_child(b)
	content.add_child(row)


## Scrolls to the packs once the menu is up (from the Wardrobe).
func show_packs() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_open():
		scroll_to(_parts.get("Packs"))


# --- 1. Starter Bundle --------------------------------------------------------------

func _build_starter() -> void:
	var p := IAPManager.product("starter_bundle")
	if p.is_empty() or IAPManager.owns("starter_bundle"):
		return
	var card := make_card()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFF7DF")
	sb.border_color = Color("#FFC93C")
	sb.set_border_width_all(7)
	sb.border_width_bottom = 12
	sb.set_corner_radius_all(30)
	sb.set_content_margin_all(24)
	card.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	card.add_child(row)
	row.add_child(_look_picture(p, Vector2(300, 340)))
	var col := _column(row, 10)
	var tag := make_label("ONE-TIME OFFER", &"SectionLabel")
	tag.add_theme_font_size_override("font_size", 30)
	col.add_child(tag)
	col.add_child(make_label(str(p.get("name", "")), &"TitleLabel", true))
	var grants: Dictionary = p.get("grants", {})
	_what_you_get(col, "gem", "%d Star Gems" % int(grants.get("gems", 0)))
	_what_you_get(col, "boost", "%s of %s Credits" % [HUD.format_duration(int(grants.get("boost_seconds", 0))), Economy.ad_boost_text()])
	_what_you_get(col, "wardrobe", _look_names(p))
	col.add_child(_money_button(p, Color("#E63946")))
	content.add_child(card)


func _what_you_get(col: VBoxContainer, art: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UiArt.make(art, Vector2(46, 46)))
	var l := make_label(text, &"", true)
	l.add_theme_font_size_override("font_size", 32)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	col.add_child(row)


# --- 2. ×2 Boost ---------------------------------------------------------------------

func _boost_note() -> String:
	var left := Economy.boost_seconds_left()
	if left > 0:
		return "Running now: %s left. Time adds up to %s." % [HUD.format_clock(left), HUD.format_duration(Economy.boost_max_seconds())]
	return "Earn %s Credits while it runs. Time adds up to %s." % [Economy.ad_boost_text(), HUD.format_duration(Economy.boost_max_seconds())]


func _build_boosts() -> void:
	_parts["Boost"] = add_heading("boost", "%s Boost" % Economy.ad_boost_text())
	var note := make_label(_boost_note(), &"MutedLabel", true)
	note.name = "BoostLeft"
	content.add_child(note)
	var full := Economy.boost_room() <= 0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var secs := int(BalanceDB.get_global("ads", {}).get("boost_seconds", 300))
	var video := _tile("video", "+" + HUD.format_duration(secs), "Watch a video")
	var free := _tile_button(video, "Spend_boost_video")
	free.text = "Free"
	free.disabled = full or not AdsManager.is_rewarded_ready()
	UpgradesMenu.style_buy_button(free, GREEN)
	free.pressed.connect(_watch_video)
	row.add_child(video)
	var opts := Economy.boost_gem_options()
	for i in opts.size():
		var gems := int(opts[i]["gems"])
		var t := _tile("boost" if i == 0 else "boost_big", "+" + HUD.format_duration(int(opts[i]["seconds"])), "Star Gems")
		var b := _tile_button(t, "Spend_boost_%d" % i)
		price_in_gems(b, gems)
		b.disabled = full or GameState.gems < gems
		UpgradesMenu.style_buy_button(b, TEAL)
		b.pressed.connect(_buy_boost.bind(i))
		row.add_child(t)
	content.add_child(row)
	if full:
		content.add_child(make_label("Your boost is full. Come back when it has run down a little.", &"MutedLabel", true))


func _watch_video() -> void:
	if await AdsManager.show_rewarded("boost"):
		Economy.start_boost()
		EventBus.toast_requested.emit("Boost +%s!" % HUD.format_duration(int(BalanceDB.get_global("ads", {}).get("boost_seconds", 300))))
	_refresh_if_open()


func _buy_boost(index: int) -> void:
	var opt: Dictionary = Economy.boost_gem_options()[index]
	if Economy.buy_boost_with_gems(index):
		EventBus.sfx_requested.emit("unlock")
		EventBus.toast_requested.emit("Boost +%s!" % HUD.format_duration(int(opt["seconds"])))
	_refresh_if_open()


# --- 3. Gear Crates ------------------------------------------------------------------

func _build_crates() -> void:
	_parts["Gear"] = add_heading("gear_crate", "Gear Crates",
		"One random piece of Gear in each. Gear makes your captain better on every planet, and you keep it.")
	for c: Dictionary in Gear.crates():
		var id: String = c["id"]
		var gems := int(c.get("gems", 0))
		var card := make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		card.add_child(row)
		row.add_child(UiArt.make(id, Vector2(150, 150)))
		var col := _column(row, 8)
		col.add_child(make_label(str(c.get("name", id)), &"TitleLabel", true))
		col.add_child(odds_row(c))
		var b := Button.new()
		b.name = "Spend_" + id
		b.custom_minimum_size = Vector2(176, 100)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		price_in_gems(b, gems)
		b.disabled = GameState.gems < gems
		UpgradesMenu.style_buy_button(b, TEAL)
		b.pressed.connect(_buy_crate.bind(id))
		row.add_child(b)
		content.add_child(card)
	content.add_child(_link_button("GoGear", "My Gear  (%d of %d found)" % [GameState.gear.size(), Gear.items().size()], func() -> void: gear_requested.emit()))


## The chance of each rarity, as coloured tags.
static func odds_row(c: Dictionary) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	var odds: Dictionary = c.get("odds", {})
	var total := 0.0
	for r in odds:
		total += float(odds[r])
	for r in odds:
		var tag := Label.new()
		tag.text = "%s %s%%" % [Gear.rarity(str(r)).get("name", r), ("%.1f" % (100.0 * float(odds[r]) / maxf(total, 0.001))).trim_suffix(".0")]
		tag.add_theme_font_size_override("font_size", 26)
		var col := Gear.rarity_color(str(r))
		tag.add_theme_color_override("font_color", col.darkened(0.55))
		var sb := StyleBoxFlat.new()
		sb.bg_color = col.lerp(Color.WHITE, 0.62)
		sb.set_corner_radius_all(16)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 3
		sb.content_margin_bottom = 4
		tag.add_theme_stylebox_override("normal", sb)
		flow.add_child(tag)
	return flow


func _buy_crate(crate_id: String) -> void:
	var got := Gear.buy_crate(crate_id)
	if got.is_empty():
		return
	EventBus.sfx_requested.emit("unlock")
	gear_reveal_requested.emit(got)
	_refresh_if_open()


# --- 4. Looks and Style Packs ----------------------------------------------------------

func _build_looks() -> void:
	_parts["Looks"] = add_heading("wardrobe", "Looks", "Just for style. Buy one and it goes straight on.")
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	var row: HBoxContainer = null
	for c: Dictionary in Cosmetics.defs():
		if Cosmetics.gem_price(c["id"]) <= 0:
			continue
		if row == null or row.get_child_count() == 3:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			rows.add_child(row)
		row.add_child(LookTile.make(str(c["slot"]), str(c["id"])))
	content.add_child(rows)
	# The Wardrobe fills up the last row, or gets a row of its own.
	var free := 3 - row.get_child_count() if row else 0
	var card := _wardrobe_card(free > 0)
	if free > 0:
		card.size_flags_stretch_ratio = free * 1.02  # it also spans the gap between two cards
		row.add_child(card)
	else:
		content.add_child(card)


## The way to the Wardrobe: what it is, and a button.
func _wardrobe_card(tall: bool) -> PanelContainer:
	var card := make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: BoxContainer = VBoxContainer.new() if tall else HBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14 if tall else 24)
	card.add_child(box)
	var pic := UiArt.make("wardrobe", Vector2(150, 150) if tall else Vector2(110, 110))
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(pic)
	var words := make_label("Try on your looks and see how to get the rest.", &"MutedLabel", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if tall:
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(words)
	box.add_child(_link_button("GoWardrobe", "Open the Wardrobe", func() -> void: wardrobe_requested.emit()))
	return card


func _build_packs() -> void:
	_parts["Packs"] = add_heading("gift", "Style Packs", "Three matching pieces in one go.")
	for p: Dictionary in IAPManager.products():
		var id: String = p["id"]
		if id in ["remove_ads", "starter_bundle"] or IAPManager.is_consumable(id):
			continue
		var card := make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		card.add_child(row)
		row.add_child(_look_picture(p, Vector2(250, 270)))
		var col := _column(row, 10)
		col.add_child(make_label(str(p.get("name", id)), &"TitleLabel", true))
		col.add_child(make_label("Includes: " + _look_names(p), &"MutedLabel", true))
		var buttons := HBoxContainer.new()
		buttons.add_theme_constant_override("separation", 12)
		buttons.add_child(_money_button(p, Color("#E63946")))
		if IAPManager.owns(id):
			var wear := Button.new()
			wear.name = "WearPack_" + id
			wear.custom_minimum_size = Vector2(0, 100)
			wear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wear.text = "Wearing" if _wearing(p) else "Wear it"
			wear.disabled = _wearing(p)
			UpgradesMenu.style_buy_button(wear, TEAL)
			wear.pressed.connect(_wear_pack.bind(p))
			buttons.add_child(wear)
		col.add_child(buttons)
		content.add_child(card)


func _look(p: Dictionary) -> Dictionary:
	var look := {}
	for c in p.get("grants", {}).get("cosmetics", []):
		look[str(Cosmetics.def(str(c)).get("slot", ""))] = str(c)
	return look


func _look_names(p: Dictionary) -> String:
	var names: Array[String] = []
	for c in p.get("grants", {}).get("cosmetics", []):
		var d := Cosmetics.def(str(c))
		names.append(str(d.get("name", c)) + (" robot skin" if d.get("slot") == "robot_skin" else ""))
	return ", ".join(names)


## The captain in a pack's whole look, on a coloured card.
func _look_picture(p: Dictionary, sz: Vector2) -> Control:
	var frame := PanelContainer.new()
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = {"starter_bundle": Color("#BFEDE7"), "retro_pack": Color("#FFE0BF"), "galaxy_pack": Color("#DACDF2")}.get(p["id"], Color("#E7F3FA"))
	sb.set_corner_radius_all(26)
	frame.add_theme_stylebox_override("panel", sb)
	frame.add_child(Portrait.captain(_look(p), sz))
	return frame


func _wearing(p: Dictionary) -> bool:
	var look := _look(p)
	return look.keys().all(func(slot: String) -> bool: return Cosmetics.equipped(slot) == look[slot])


func _wear_pack(p: Dictionary) -> void:
	var look := _look(p)
	for slot: String in look:
		Cosmetics.equip(slot, look[slot])
	EventBus.sfx_requested.emit("pickup")


# --- 5. Star Gems and the rest -----------------------------------------------------------

func _build_gem_packs() -> void:
	_parts["Gems"] = add_heading("gem", "Star Gems", "You also earn them from daily quests, planet chests and crates.")
	_pack_row("gems")


func _build_token_packs() -> void:
	var maxed := GameState.ad_boost_upgrade_cost() < 0
	_parts["Tokens"] = add_heading("star", "Star Tokens", "Your boost is fully upgraded, so there's nothing left to spend these on." if maxed
		else "They make your %s Boost stronger for good. You also earn them by upgrading stations." % Economy.ad_boost_text())
	if maxed:
		return
	_pack_row("star_tokens")
	content.add_child(_link_button("GoBoostUpgrade", "Upgrade the Boost  (next: %d Tokens)" % GameState.ad_boost_upgrade_cost(), func() -> void: boost_upgrade_requested.emit()))


## The real-money packs of one currency ("gems" or "star_tokens").
func _pack_row(currency: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var base := 0.0   # amount per dollar in the smallest pack
	for p: Dictionary in IAPManager.products():
		var gems := int(p.get("grants", {}).get(currency, 0))
		if gems <= 0 or not IAPManager.is_consumable(p["id"]):
			continue
		var id: String = p["id"]
		var t := _tile(id, HUD.format_number(gems), str(p.get("name", id)), Vector2(170, 150))
		var per := gems / maxf(float(str(p.get("price", "$1")).trim_prefix("$")), 0.01)
		if base <= 0.0:
			base = per
		elif per > base * 1.04:
			_ribbon(t, "+%d%%" % (roundi((per / base - 1.0) * 20.0) * 5))
		var b := _money_button(p, Color("#E63946"))
		t.get_child(0).add_child(b)
		row.add_child(t)
	content.add_child(row)


func _build_footer() -> void:
	var ads := IAPManager.product("remove_ads")
	if not ads.is_empty():
		add_heading("no_ads", "No Forced Ads")
		var card := make_card()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 22)
		card.add_child(row)
		row.add_child(make_label(str(ads.get("description", "")), &"", true))
		var b := _money_button(ads, Color("#E63946"))
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		content.add_child(card)
	var restore := _link_button("RestorePurchases", "Restore Purchases", func() -> void:
		var n := await IAPManager.restore()
		EventBus.toast_requested.emit("Restored %d purchase%s" % [n, "" if n == 1 else "s"] if n > 0 else "Nothing new to restore")
		_refresh_if_open())
	content.add_child(restore)
	if IAPManager.is_mock():
		content.add_child(make_label("Test build: purchases use a mock store and never charge real money.", &"MutedLabel", true))


func _buy_product(id: String, btn: Button) -> void:
	var p := IAPManager.product(id)
	btn.disabled = true
	if await IAPManager.buy(id):
		EventBus.sfx_requested.emit("unlock")
		var gems := int(p.get("grants", {}).get("gems", 0))
		var msg := "%s is yours, and you're wearing it!" % p.get("name", id)
		if id == "remove_ads":
			msg = "Thank you! No more forced ads."
		elif id == "starter_bundle":
			msg = "Starter Bundle: +%d Star Gems, %s boost and a new look!" % [gems, Economy.ad_boost_text()]
		elif IAPManager.is_consumable(id):
			var tokens := int(p.get("grants", {}).get("star_tokens", 0))
			msg = "+%s Star Tokens!" % HUD.format_number(tokens) if tokens > 0 else "+%s Star Gems!" % HUD.format_number(gems)
		if not _look(p).is_empty():
			_wear_pack(p)
		EventBus.toast_requested.emit(msg)
	if is_open():
		_refresh_if_open()
	elif is_instance_valid(btn):
		btn.disabled = false


# --- Building blocks -----------------------------------------------------------------------

func _column(row: HBoxContainer, gap: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", gap)
	row.add_child(col)
	return col


## A small upright card: picture, what you get, a line under it.
func _tile(art: String, title_text: String, detail: String, pic: Vector2 = Vector2(132, 120)) -> PanelContainer:
	var card := make_card()
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	col.add_child(UiArt.make(art, pic))
	var t := make_label(title_text, &"TitleLabel", true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var d := make_label(detail, &"MutedLabel", true)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.add_theme_font_size_override("font_size", 27)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL  # keeps the buttons of a row level
	col.add_child(d)
	return card


func _tile_button(tile: PanelContainer, button_name: String) -> Button:
	var b := Button.new()
	b.name = button_name
	b.custom_minimum_size = Vector2(0, 92)
	tile.get_child(0).add_child(b)
	return b


## A corner tag on a tile, such as the bonus on a bigger gem pack.
func _ribbon(tile: PanelContainer, text: String) -> void:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(holder)
	var tag := Label.new()
	tag.text = text
	tag.add_theme_font_override("font", Fonts.heavy)
	tag.add_theme_font_size_override("font_size", 28)
	tag.add_theme_color_override("font_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = GREEN
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 2
	sb.content_margin_bottom = 4
	tag.add_theme_stylebox_override("normal", sb)
	tag.position = Vector2(-18, -14)
	holder.add_child(tag)


## A real-money button: the store's price, or Owned.
func _money_button(p: Dictionary, color: Color) -> Button:
	var id: String = p["id"]
	var owned := IAPManager.owns(id) and not IAPManager.is_consumable(id)
	var b := Button.new()
	b.name = "Buy_" + id
	b.custom_minimum_size = Vector2(200, 100)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = "Owned" if owned else IAPManager.price(id)
	b.disabled = owned
	UpgradesMenu.style_buy_button(b, color)
	b.pressed.connect(_buy_product.bind(id, b))
	return b


## A quiet white button that leads somewhere else.
func _link_button(button_name: String, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = button_name
	b.text = text
	b.custom_minimum_size = Vector2(0, 92)
	b.add_theme_font_size_override("font_size", 32)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#EDE3D0") if state == "pressed" else Color.WHITE
		sb.border_color = Color(0.168627, 0.176471, 0.258824, 0.16)
		sb.set_border_width_all(3)
		sb.border_width_bottom = 6
		if state == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.set_border_width_all(0)
		sb.set_corner_radius_all(26)
		b.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color("#2B2D42"))
	b.pressed.connect(action)
	return b
