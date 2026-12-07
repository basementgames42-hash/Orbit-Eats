class_name SettingsMenu
extends MenuPanel
## Settings: music and SFX volume, haptics, notifications, reduced motion and
## a 30 fps battery saver. Values live in GameState.settings and are saved.

signal credits_requested


func _build() -> void:
	add_section("Sound")
	_add_slider("Music", "music_volume")
	_add_slider("Sound effects", "sfx_volume")
	add_section("Options")
	_add_toggle("Vibration", "haptics")
	_add_toggle("Notifications (max 2 a day)", "notifications")
	_add_toggle("Reduce screen shake & flashing", "reduce_motion")
	_add_toggle("Battery saver (30 fps)", "battery_saver")
	add_section("Privacy")
	_add_consent_toggle("Personalised ads", "personalized_ads")
	_add_consent_toggle("Share anonymous gameplay stats", "analytics")
	var url := str(BalanceDB.get_global("boot", {}).get("privacy_policy_url", ""))
	if not url.is_empty():
		var policy := Button.new()
		policy.text = "Privacy policy"
		policy.custom_minimum_size = Vector2(0, 100)
		policy.pressed.connect(func() -> void: OS.shell_open(url))
		content.add_child(policy)
	add_section("Purchases")
	var restore := Button.new()
	restore.name = "RestorePurchases"
	restore.text = "Restore Purchases"
	restore.custom_minimum_size = Vector2(0, 100)
	restore.pressed.connect(func() -> void:
		var n := await IAPManager.restore()
		EventBus.toast_requested.emit("Restored %d purchase%s" % [n, "" if n == 1 else "s"] if n > 0 else "Nothing new to restore"))
	content.add_child(restore)
	add_section("About")
	content.add_child(make_label("%s %s by %s — a cosy space diner.\nMade with Godot %s." % [
		ProjectSettings.get_setting("application/config/name", "Orbit Eats"),
		ProjectSettings.get_setting("application/config/version", ""),
		BalanceDB.get_global("boot", {}).get("studio_name", ""),
		Engine.get_version_info().get("string", "4")], &"MutedLabel", true))
	var credits := Button.new()
	credits.name = "CreditsButton"
	credits.text = "Credits & licenses"
	credits.custom_minimum_size = Vector2(0, 100)
	credits.pressed.connect(func() -> void: credits_requested.emit())
	content.add_child(credits)


## Privacy choices from the first-launch consent screen, changeable here.
func _add_consent_toggle(text: String, key: String) -> void:
	var card := make_card()
	var row := HBoxContainer.new()
	card.add_child(row)
	row.add_child(make_label(text, &"TitleLabel", true))
	var btn := Button.new()
	btn.name = "consent_" + key
	btn.toggle_mode = true
	btn.theme_type_variation = &"ToggleButton"
	btn.custom_minimum_size = Vector2(180, 90)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.button_pressed = bool(GameState.consent.get(key, false))
	btn.text = "On" if btn.button_pressed else "Off"
	btn.toggled.connect(func(on: bool) -> void:
		btn.text = "On" if on else "Off"
		var ads := on if key == "personalized_ads" else bool(GameState.consent.get("personalized_ads", false))
		var stats := on if key == "analytics" else bool(GameState.consent.get("analytics", false))
		GameState.set_consent(ads, stats))
	row.add_child(btn)
	content.add_child(card)


func _add_slider(text: String, key: String) -> void:
	var card := make_card()
	var col := VBoxContainer.new()
	card.add_child(col)
	var label := make_label(text, &"TitleLabel")
	col.add_child(label)
	var slider := HSlider.new()
	slider.name = key
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(0, 64)
	slider.value = float(GameState.get_setting(key, 1.0))
	slider.value_changed.connect(func(v: float) -> void: GameState.set_setting(key, v))
	col.add_child(slider)
	content.add_child(card)


func _add_toggle(text: String, key: String) -> void:
	var card := make_card()
	var row := HBoxContainer.new()
	card.add_child(row)
	row.add_child(make_label(text, &"TitleLabel", true))
	var btn := Button.new()
	btn.name = key
	btn.toggle_mode = true
	btn.theme_type_variation = &"ToggleButton"
	btn.custom_minimum_size = Vector2(180, 90)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.button_pressed = bool(GameState.get_setting(key, false))
	btn.text = "On" if btn.button_pressed else "Off"
	btn.toggled.connect(func(on: bool) -> void:
		btn.text = "On" if on else "Off"
		if key == "notifications":
			Notifier.set_wanted(on)  # also asks the OS for permission
		else:
			GameState.set_setting(key, on))
	row.add_child(btn)
	content.add_child(card)
