extends Node
## Headless test for the Wardrobe: owning and equipping cosmetics per slot,
## palette recolours (outfits, Golden Tray, robot skins) that leave carried
## food alone, hat/extra accessories on the captain, saving, and the Codex
## Wardrobe tab with its preview.
## Run: godot --headless --path . res://tests/wardrobe_test.tscn [-- --shots=<dir>]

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
		print("WARDROBE TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("WARDROBE TEST FAILED")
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


func _swatch(mat: StandardMaterial3D, name: String) -> Color:
	var names: Array = BalanceDB.get_global("palette_names", [])
	var i := names.find(name)
	var img := mat.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	return img.get_pixel((i % 8) * 32 + 16, (i / 8) * 32 + 16)


func _art_materials(root: Node) -> Array:
	var out: Array = []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var t := ModelFactory.palette_texture_of((mi as MeshInstance3D).material_override)
		if t and not mi.get_meta(Cosmetics.ACCESSORY_META, false):
			out.append(t)
	return out


func _run() -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.intros_seen["moon"] = true

	# --- Owning and equipping ---
	check(Cosmetics.defs().size() == 25 and Cosmetics.slots().size() == 5, "25 cosmetics across 5 slots")
	check(not Cosmetics.equip("outfit", "parka_captain") and Cosmetics.equipped("outfit") == "", "locked cosmetics can't be worn")
	for id in ["parka_captain", "golden_tray", "volcano_crown", "cloud_halo", "snowflake_scarf", "molten_robot_skin"]:
		GameState.cosmetics[id] = true
	check(not Cosmetics.equip("hat", "parka_captain"), "a cosmetic only fits its own slot")
	check(Cosmetics.equip("outfit", "parka_captain") and Cosmetics.equip("tray", "golden_tray"), "owned cosmetics can be worn")
	var swaps := Cosmetics.captain_swaps()
	check(swaps.get("red") == "#8ECAE6" and swaps.get("chrome") == "#FFC93C", "outfit and tray recolours combine")

	# --- Palette recolours ---
	var mat := ModelFactory.palette_variant(swaps)
	check(_swatch(mat, "red").is_equal_approx(Color("#8ECAE6")) and _swatch(mat, "chrome").is_equal_approx(Color("#FFC93C")), "the recoloured palette swaps the right swatches")
	check(_swatch(mat, "skin").is_equal_approx(_swatch(ModelFactory.palette_material(), "skin")), "other swatches are untouched")
	check(ModelFactory.palette_variant(swaps) == mat and ModelFactory.palette_variant({}) == ModelFactory.palette_material(), "recoloured palettes are cached")

	# --- In the game ---
	GameState.unlock_entry({"id": "waiter_bot", "cost": 0})
	var scene: Node3D = MOON.instantiate()
	add_child(scene)
	var hud: HUD = scene.get_node("HUD")
	var captain: Captain = scene.get_node("Captain")
	await _frames(8)
	var cap_art := captain.model.find_child("captain", false, false)
	check(cap_art != null and _art_materials(cap_art).all(func(t: Texture2D) -> bool: return t == mat.albedo_texture), "the captain wears the Parka outfit and Golden Tray")
	check(Cosmetics.equip("hat", "volcano_crown") and Cosmetics.equip("extra", "snowflake_scarf"), "equip a hat and an extra")
	await _frames(2)
	check(captain.model.find_child("Accessory_crown", true, false) != null and captain.model.find_child("Accessory_scarf", true, false) != null, "the crown and scarf appear on the captain")
	Cosmetics.equip("hat", "cloud_halo")
	await _frames(2)
	check(captain.model.find_child("Accessory_crown", true, false) == null and captain.model.find_child("Accessory_halo", true, false) != null, "swapping hats replaces the old one")
	await _shot("wardrobe_ingame")
	var waiter: Robot = (scene.get_node("ChargingBay") as ChargingBay).robots.get("waiter_bot")
	check(waiter != null and _art_materials(waiter.model).size() > 0, "a Waiter-bot is hired")
	var item := FoodItem.spawn("space_burger", scene)
	captain.carry.push(item)
	Cosmetics.equip("robot_skin", "molten_robot_skin")
	await _frames(2)
	var robot_mat := ModelFactory.palette_variant(Cosmetics.robot_swaps())
	var robot_art := waiter.model.get_child(waiter.model.get_child_count() - 1)
	var robot_ok := true
	for mi in waiter.model.find_children("*", "MeshInstance3D", true, false):
		var t := ModelFactory.palette_texture_of((mi as MeshInstance3D).material_override)
		if t and robot_art.is_ancestor_of(mi):
			robot_ok = robot_ok and t == robot_mat.albedo_texture
	check(robot_ok and _swatch(robot_mat, "teal").is_equal_approx(Color("#FF6B35")), "robots switch to the Molten skin")
	check(_art_materials(item).all(func(t: Texture2D) -> bool: return t == ModelFactory.palette_material().albedo_texture), "food on the tray keeps its own colours")
	Cosmetics.equip("hat", "")
	await _frames(2)
	check(captain.model.find_child("Accessory_halo", true, false) == null and Cosmetics.equipped("hat") == "", "back to no hat")
	Cosmetics.equip("hat", "volcano_crown")

	# --- Saving ---
	var d := GameState.to_dict()
	GameState.from_dict(d)
	check(Cosmetics.equipped("outfit") == "parka_captain" and Cosmetics.equipped("robot_skin") == "molten_robot_skin" and Cosmetics.equipped("hat") == "volcano_crown", "the equipped look is saved")
	GameState.cosmetics.erase("volcano_crown")
	check(Cosmetics.equipped("hat") == "", "a cosmetic you don't own can't stay equipped")
	GameState.cosmetics["volcano_crown"] = true

	# --- Codex Wardrobe tab ---
	GameState.title_seen = true
	GameState.tutorial_done = true
	hud.open_menu(hud.codex_menu)
	Cosmetics.equip("hat", "")
	hud.codex_menu.show_tab(CodexMenu.Tab.WARDROBE)
	await _frames(4)
	var cm := hud.codex_menu
	check(cm.find_child("WardrobePreview", true, false) != null, "the Wardrobe tab has a 3D preview")
	var wearing := cm.find_child("Wear_outfit_parka_captain", true, false) as Button
	var locked := cm.find_child("Wear_outfit_fire_chef", true, false) as Button
	check(wearing != null and wearing.disabled and wearing.text == "Wearing", "the worn outfit is marked Wearing")
	check(locked != null and locked.disabled and locked.text == "Locked", "unearned outfits are locked (with how to get them)")
	var text := ""
	for l in cm.find_children("*", "Label", true, false):
		text += (l as Label).text + "\n"
	check(text.contains("Complete the Magma Market Codex") and text.contains("Weekend event: Comet Carnival"), "rows say where each cosmetic comes from")
	await _shot("wardrobe_tab")
	var halo := cm.find_child("Wear_hat_cloud_halo", true, false) as Button
	check(halo != null and not halo.disabled, "an owned hat can be worn from the tab")
	if halo:
		halo.pressed.emit()
	await _frames(2)
	check(Cosmetics.equipped("hat") == "cloud_halo" and captain.model.find_child("Accessory_halo", true, false) != null, "wearing from the tab updates the captain")
	cm.close()
