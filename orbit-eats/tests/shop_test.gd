extends Node
## Headless test for in-app purchases and the Shop: the mock store
## (buy, cancel, the confirm sheet), Remove Forced Ads (interstitials only),
## the Starter Bundle and cosmetic packs, saving, Restore Purchases on a fresh
## install, and the Shop / Settings UI.
## Run: godot --headless --path . res://tests/shop_test.tscn [-- --shots=<dir>]

const MOON := preload("res://scenes/planets/moon.tscn")

var failures: Array[String] = []
var shots_dir := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.trim_prefix("--shots=")
	await _run()
	if failures.is_empty():
		print("SHOP TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("SHOP TEST FAILED")
		get_tree().quit(1)


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	if shots_dir.is_empty():
		return
	await _frames(15)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_dir.path_join(name + ".png"))


func _skip_first_launch() -> void:
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true


func _run() -> void:
	GameState.reset()
	_skip_first_launch()
	var store := IAPManager.backend as MockStoreBackend
	check(store != null and not store.persist, "a mock store that doesn't touch the real store account in tests")
	check(IAPManager.products().size() == 10 and IAPManager.price("remove_ads") == "$2.99", "ten products (incl. 3 gem and 3 token packs) with store prices")

	# --- Remove Forced Ads ---
	store.auto_result = 0
	check(not await IAPManager.buy("remove_ads") and not IAPManager.owns("remove_ads") and not GameState.remove_ads, "cancelling a purchase grants nothing")
	store.auto_result = 1
	check(await IAPManager.buy("remove_ads") and IAPManager.owns("remove_ads") and GameState.remove_ads, "buying Remove Forced Ads")
	GameState.install_time = 0
	GameState.last_interstitial_at = 0
	check(not AdsManager.can_show_interstitial(), "no more interstitials")
	check(not await IAPManager.buy("remove_ads"), "a non-consumable can't be bought twice")

	# --- Bundles ---
	var gems_before := GameState.gems
	check(await IAPManager.buy("starter_bundle"), "buying the Starter Bundle")
	check(GameState.gems == gems_before + 300 and Economy.boost_seconds_left() > 0, "it gives 300 Star Gems and ×2 boost time")
	check(GameState.cosmetics.has("comet_captain") and GameState.cosmetics.has("star_antenna") and GameState.cosmetics.has("chrome_robot_skin"), "it unlocks its three cosmetics")
	check(Cosmetics.equip("outfit", "comet_captain") and Cosmetics.equip("hat", "star_antenna"), "they can be worn")
	var d := GameState.to_dict()
	GameState.from_dict(d)
	check(IAPManager.owns("starter_bundle") and IAPManager.owns("remove_ads") and GameState.remove_ads, "purchases are saved")

	# --- Restore on a fresh install ---
	GameState.reset()
	_skip_first_launch()
	check(not IAPManager.owns("remove_ads") and not GameState.cosmetics.has("comet_captain"), "a fresh install starts without them")
	var restored := await IAPManager.restore()
	check(restored == 2 and IAPManager.owns("remove_ads") and GameState.remove_ads and GameState.cosmetics.has("comet_captain"), "Restore Purchases brings both back")
	check(await IAPManager.restore() == 0, "restoring again finds nothing new")

	# --- The Shop ---
	var scene: Node3D = MOON.instantiate()
	add_child(scene)
	var hud: HUD = scene.get_node("HUD")
	await _frames(8)
	var shop_btn: Button = hud.get_node("%ShopButton")
	check(shop_btn.visible and shop_btn.get_node("Badge").visible, "a Shop button on the bottom bar (badged until first visit)")
	shop_btn.pressed.emit()
	await _frames(3)
	var shop := hud.shop_menu
	check(shop.is_open() and get_tree().paused, "it opens the Shop")
	hud._update_badges()
	check(not shop_btn.get_node("Badge").visible, "visiting clears the badge")
	var ads_btn := shop.find_child("Buy_remove_ads", true, false) as Button
	var retro := shop.find_child("Buy_retro_pack", true, false) as Button
	check(ads_btn != null and ads_btn.disabled and ads_btn.text == "Owned", "owned products show Owned")
	check(retro != null and retro.text == "$0.99" and not retro.disabled, "others show their price")
	var text := ""
	for l in shop.find_children("*", "Label", true, false):
		text += (l as Label).text + "\n"
	check(text.contains("Includes: Retro Diner, Bow Tie, Neon Tray") and text.contains("mock store"), "packs list their cosmetics; the test-build note shows")
	check(text.contains("Boost") and text.contains("Gear Crates") and text.contains("Looks") and text.contains("Style Packs") and text.contains("Star Gems"), "the Shop is grouped: Boost, Gear Crates, Looks, Style Packs, Star Gems")
	check(shop.find_child("Spend_gear_crate", true, false) != null and shop.find_child("Spend_boost_0", true, false) != null, "gems buy boost time and Gear Crates right in the Shop")
	check(shop.find_child("Buy_starter_bundle", true, false) == null, "an owned Starter Bundle leaves the Shop")
	check(shop.find_child("Buy_gems_large", true, false) != null, "gem packs are on sale")
	await _shot("shop")
	# The interactive mock sheet: cancel, then buy.
	store.auto_result = -1
	retro.pressed.emit()
	await _frames(2)
	check(store.is_showing(), "buying shows the store's confirm sheet")
	await _shot("shop_mock_sheet")
	(store.find_child("Cancel", true, false) as Button).pressed.emit()
	await _frames(3)
	check(not IAPManager.owns("retro_pack") and not store.is_showing(), "Cancel closes it without buying")
	retro = shop.find_child("Buy_retro_pack", true, false) as Button
	retro.pressed.emit()
	await _frames(2)
	(store.find_child("Buy", true, false) as Button).pressed.emit()
	await _frames(3)
	check(IAPManager.owns("retro_pack") and GameState.cosmetics.has("bow_tie"), "Buy completes the purchase")
	var retro_after := shop.find_child("Buy_retro_pack", true, false) as Button
	check(retro_after != null and retro_after.text == "Owned", "the Shop updates to Owned")
	check(shop.find_child("RestorePurchases", true, false) != null, "the Shop has Restore Purchases")
	shop.close()
	await _frames(2)
	hud.open_menu(hud.settings_menu)
	await _frames(3)
	check(hud.settings_menu.find_child("RestorePurchases", true, false) != null, "Settings has Restore Purchases too")
	var credits_btn := hud.settings_menu.find_child("CreditsButton", true, false) as Button
	check(credits_btn != null, "Settings has Credits & licenses")
	if credits_btn:
		credits_btn.pressed.emit()
	await _frames(3)
	var credits_text := ""
	for l in hud.credits_menu.find_children("*", "Label", true, false):
		credits_text += (l as Label).text + "
"
	check(hud.credits_menu.is_open() and credits_text.contains("Basement Games") and credits_text.contains("Godot Engine contributors") and credits_text.contains("DejaVu"),
		"the credits show the studio, Godot's license and the font")
	hud.credits_menu.close()
	# New accessories render.
	Cosmetics.equip("extra", "bow_tie")
	Cosmetics.equip("hat", "star_antenna")
	await _frames(2)
	var captain: Captain = scene.get_node("Captain")
	check(captain.model.find_child("Accessory_bow_tie", true, false) != null and captain.model.find_child("Accessory_antenna", true, false) != null, "the Bow Tie and Star Antenna appear on the captain")
