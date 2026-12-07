class_name ShopMenu
extends MenuPanel
## The Shop: Remove Forced Ads, the one-time Starter Bundle and cosmetic
## packs (global.json "iap"), plus Restore Purchases. Buying runs through
## IAPManager (a mock store in this build: nothing is charged).


func _ready() -> void:
	super()
	IAPManager.purchased.connect(func(_id: String) -> void:
		if is_open():
			refresh())


func open() -> void:
	GameState.hints_seen["shop_opened"] = true  # clears the first-visit badge
	super()


func _build() -> void:
	var ads := IAPManager.product("remove_ads")
	if not ads.is_empty():
		add_section("No forced ads")
		_product_card(ads)
	add_section("Star Gems")
	content.add_child(make_label("You have %d Star Gems. Spend them on ×2 boost time and Gear Crates." % GameState.gems, &"MutedLabel", true))
	for p: Dictionary in IAPManager.products():
		if IAPManager.is_consumable(p["id"]):
			_product_card(p)
	add_section("Bundles")
	for p: Dictionary in IAPManager.products():
		if p["id"] != "remove_ads" and not IAPManager.is_consumable(p["id"]):
			_product_card(p)
	add_section("Purchases")
	var restore := Button.new()
	restore.name = "RestorePurchases"
	restore.text = "Restore Purchases"
	restore.custom_minimum_size = Vector2(0, 110)
	restore.pressed.connect(func() -> void:
		var n := await IAPManager.restore()
		EventBus.toast_requested.emit("Restored %d purchase%s" % [n, "" if n == 1 else "s"] if n > 0 else "Nothing new to restore")
		if is_open():
			refresh())
	content.add_child(restore)
	if IAPManager.is_mock():
		content.add_child(make_label("Test build: purchases use a mock store and never charge real money.", &"MutedLabel", true))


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
	btn.pressed.connect(func() -> void:
		btn.disabled = true
		if await IAPManager.buy(id):
			EventBus.sfx_requested.emit("unlock")
			var msg := "%s unlocked! Wear it from the ? menu (Wardrobe)." % p.get("name", id)
			if id == "remove_ads":
				msg = "Thank you! %s is active." % p.get("name", id)
			elif IAPManager.is_consumable(id):
				msg = "+%d Star Gems!" % int(p.get("grants", {}).get("gems", 0))
			EventBus.toast_requested.emit(msg)
		if is_open():
			refresh())
	row.add_child(btn)
	content.add_child(card)
