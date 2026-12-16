class_name ShopMenu
extends MenuPanel
## The Shop, laid out the way the game uses it:
##   1. Your Star Gems, at the top.
##   2. Spend Gems: ×2 boost time and Gear Crates, the things gems are for.
##   3. Get Gems: the three gem packs as tiles (real money).
##   4. Starter Bundle (one time), then the cosmetic Style Packs.
##   5. Remove Forced Ads and Restore Purchases at the bottom.
## Real-money buying runs through IAPManager (a mock store in this build:
## nothing is charged). Products come from global.json "iap".

signal gear_reveal_requested(result: Dictionary)

const GOLD := Color("#FFC93C")


func _ready() -> void:
	super()
	IAPManager.purchased.connect(func(_id: String) -> void: _refresh_if_open())
	EventBus.gems_changed.connect(func(_g: int, _d: int) -> void: _refresh_if_open())
	EventBus.boost_changed.connect(_refresh_if_open)


func _refresh_if_open() -> void:
	if is_open():
		refresh()


func open() -> void:
	GameState.hints_seen["shop_opened"] = true  # clears the first-visit badge
	super()


func _build() -> void:
	_build_wallet()
	_build_spend()
	_build_gem_packs()
	_build_bundles()
	_build_footer()


# --- 1. Wallet ---------------------------------------------------------------

func _build_wallet() -> void:
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	row.add_child(_gem_icon(Vector2(52, 64)))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	var amount := make_label("%s Star Gems" % HUD.format_number(GameState.gems), &"TitleLabel")
	amount.name = "GemCount"
	col.add_child(amount)
	col.add_child(make_label("Earn them from quests, chests and daily crates, or get more below.", &"MutedLabel", true))
	row.add_child(col)
	content.add_child(card)


# --- 2. Spend Gems -----------------------------------------------------------

func _build_spend() -> void:
	add_section("Spend Gems")
	var full := Economy.boost_room() <= 0
	var opts := Economy.boost_gem_options()
	for i in opts.size():
		var opt: Dictionary = opts[i]
		var gems := int(opt["gems"])
		var detail := "Earn %s Credits for %s." % [Economy.ad_boost_text(), HUD.format_duration(int(opt["seconds"]))]
		if full:
			detail = "Your boost is full right now."
		_row("%s Boost +%s" % [Economy.ad_boost_text(), HUD.format_duration(int(opt["seconds"]))], detail,
			"%d Gems" % gems, "Spend_boost_%d" % i, not full and GameState.gems >= gems, _buy_boost.bind(i))
	for c: Dictionary in Gear.crates():
		var gems := int(c.get("gems", 0))
		var crate_id: String = c["id"]
		_row(str(c.get("name", crate_id)), _crate_text(c), "%d Gems" % gems, "Spend_" + crate_id,
			GameState.gems >= gems, _buy_crate.bind(crate_id))


func _crate_text(c: Dictionary) -> String:
	var odds: Dictionary = c.get("odds", {})
	if odds.has("common"):
		return "A random piece of chef Gear. Small chance of Epic or Legendary."
	return "Rare or better Gear, with a %s%% Legendary chance." % ("%.1f" % float(odds.get("legendary", 0))).trim_suffix(".0")


func _buy_boost(index: int) -> void:
	var opt: Dictionary = Economy.boost_gem_options()[index]
	if Economy.buy_boost_with_gems(index):
		EventBus.sfx_requested.emit("unlock")
		EventBus.toast_requested.emit("Boost +%s!" % HUD.format_duration(int(opt["seconds"])))
	_refresh_if_open()


func _buy_crate(crate_id: String) -> void:
	var got := Gear.buy_crate(crate_id)
	if got.is_empty():
		return
	EventBus.sfx_requested.emit("unlock")
	gear_reveal_requested.emit(got)
	_refresh_if_open()


# --- 3. Gem packs (tiles) ----------------------------------------------------

func _build_gem_packs() -> void:
	add_section("Get Gems")
	var packs: Array = IAPManager.products().filter(func(p: Dictionary) -> bool:
		return IAPManager.is_consumable(p["id"]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in packs.size():
		row.add_child(_gem_tile(packs[i], i == packs.size() - 1))
	content.add_child(row)


func _gem_tile(p: Dictionary, best: bool) -> Control:
	var id: String = p["id"]
	var card := make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	var tag := make_label("BEST VALUE" if best else " ", &"MutedLabel")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_color_override("font_color", GOLD)
	col.add_child(tag)
	var icons := HBoxContainer.new()
	icons.alignment = BoxContainer.ALIGNMENT_CENTER
	icons.add_theme_constant_override("separation", -10)
	for k in (3 if best else 2) if p.get("grants", {}).get("gems", 0) > 200 else 1:
		icons.add_child(_gem_icon(Vector2(40, 50)))
	col.add_child(icons)
	var gems := int(p.get("grants", {}).get("gems", 0))
	var amount := make_label(HUD.format_number(gems), &"TitleLabel")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(amount)
	var name_l := make_label(str(p.get("name", id)), &"MutedLabel")
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_l)
	var btn := Button.new()
	btn.name = "Buy_" + id
	btn.text = IAPManager.price(id)
	btn.custom_minimum_size = Vector2(0, 96)
	btn.pressed.connect(_buy_product.bind(id, btn))
	col.add_child(btn)
	return card


# --- 4. Bundles --------------------------------------------------------------

func _build_bundles() -> void:
	var starter := IAPManager.product("starter_bundle")
	if not starter.is_empty() and not IAPManager.owns("starter_bundle"):
		add_section("One-time offer")
		_product_card(starter)
	add_section("Style Packs")
	content.add_child(make_label("Cosmetic only: looks for your captain and robots. Wear them from Help ? → Wardrobe.", &"MutedLabel", true))
	for p: Dictionary in IAPManager.products():
		var id: String = p["id"]
		if id in ["remove_ads", "starter_bundle"] or IAPManager.is_consumable(id):
			continue
		_product_card(p)


func _product_card(p: Dictionary) -> void:
	var id: String = p["id"]
	var owned := IAPManager.owns(id) and not IAPManager.is_consumable(id)
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label(str(p.get("name", id)), &"TitleLabel", true))
	col.add_child(make_label(str(p.get("description", "")), &"MutedLabel", true))
	var cosmetics: Array = p.get("grants", {}).get("cosmetics", [])
	if not cosmetics.is_empty():
		var names: Array[String] = []
		for c in cosmetics:
			var cd := Cosmetics.def(str(c))
			names.append(str(cd.get("name", c)) + (" robot skin" if cd.get("slot") == "robot_skin" else ""))
		col.add_child(make_label("Includes: " + ", ".join(names), &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = "Buy_" + id
	btn.custom_minimum_size = Vector2(220, 110)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.text = "Owned" if owned else IAPManager.price(id)
	btn.disabled = owned
	btn.pressed.connect(_buy_product.bind(id, btn))
	row.add_child(btn)
	content.add_child(card)


func _buy_product(id: String, btn: Button) -> void:
	var p := IAPManager.product(id)
	btn.disabled = true
	if await IAPManager.buy(id):
		EventBus.sfx_requested.emit("unlock")
		var msg := "%s unlocked! Wear it from Help ? → Wardrobe." % p.get("name", id)
		if id == "remove_ads":
			msg = "Thank you! %s is active." % p.get("name", id)
		elif id == "starter_bundle":
			msg = "Starter Bundle: +%d Star Gems and ×2 boost!" % int(p.get("grants", {}).get("gems", 0))
		elif IAPManager.is_consumable(id):
			msg = "+%d Star Gems!" % int(p.get("grants", {}).get("gems", 0))
		EventBus.toast_requested.emit(msg)
	if is_open():
		refresh()
	elif is_instance_valid(btn):
		btn.disabled = false


# --- 5. Footer ---------------------------------------------------------------

func _build_footer() -> void:
	var ads := IAPManager.product("remove_ads")
	if not ads.is_empty():
		add_section("No forced ads")
		_product_card(ads)
	add_section("Purchases")
	var restore := Button.new()
	restore.name = "RestorePurchases"
	restore.text = "Restore Purchases"
	restore.custom_minimum_size = Vector2(0, 96)
	restore.pressed.connect(func() -> void:
		var n := await IAPManager.restore()
		EventBus.toast_requested.emit("Restored %d purchase%s" % [n, "" if n == 1 else "s"] if n > 0 else "Nothing new to restore")
		_refresh_if_open())
	content.add_child(restore)
	if IAPManager.is_mock():
		content.add_child(make_label("Test build: purchases use a mock store and never charge real money.", &"MutedLabel", true))


## One option card: title and detail on the left, a buy button on the right.
func _row(title_text: String, detail: String, button_text: String, button_name: String,
		enabled: bool, action: Callable) -> void:
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label(title_text, &"TitleLabel", true))
	if not detail.is_empty():
		col.add_child(make_label(detail, &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = button_name
	btn.text = button_text
	btn.disabled = not enabled
	btn.custom_minimum_size = Vector2(220, 104)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(action)
	row.add_child(btn)
	content.add_child(card)


## The same teal diamond the HUD uses beside the gem count.
func _gem_icon(sz: Vector2) -> Control:
	var icon := Control.new()
	icon.custom_minimum_size = sz
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		var s := icon.size
		icon.draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5, 0), Vector2(s.x, s.y * 0.4),
			Vector2(s.x * 0.5, s.y), Vector2(0, s.y * 0.4)]), HUD.GEM_COLOR)
		icon.draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5, 0), Vector2(s.x * 0.78, s.y * 0.4),
			Vector2(s.x * 0.22, s.y * 0.4)]), Color(1, 1, 1, 0.55)))
	return icon
