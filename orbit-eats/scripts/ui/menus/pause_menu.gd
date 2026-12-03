class_name PauseMenu
extends MenuPanel
## Quick menu (Escape / Android back): Resume, Settings, and a reminder that
## the diner keeps earning while the player is away.

signal settings_requested


func _build() -> void:
	content.add_child(make_label(_away_text(), &"", true))
	var reasons := _come_back_text()
	if not reasons.is_empty():
		content.add_child(make_label(reasons, &"MutedLabel", true))
	var resume := Button.new()
	resume.text = "Resume"
	resume.custom_minimum_size = Vector2(0, 120)
	resume.pressed.connect(close)
	content.add_child(resume)
	var settings := Button.new()
	settings.text = "Settings"
	settings.custom_minimum_size = Vector2(0, 120)
	settings.pressed.connect(func() -> void: settings_requested.emit())
	content.add_child(settings)


## "Your diner keeps earning while you're away: about ₡40/min, for up to 2h."
func _away_text() -> String:
	var cfg: Dictionary = BalanceDB.planet_config(GameState.current_planet).get("offline", {})
	var per_min := roundi(GameState.avg_income_per_min * float(cfg.get("income_ratio", 0.3)))
	var cap := HUD.format_duration(Economy.offline_cap_hours() * 3600.0)
	if per_min <= 0:
		return "Your diner keeps earning while you're away (up to %s)." % cap
	var text := "Your diner keeps earning while you're away: about %s/min, for up to %s." % [money(per_min), cap]
	if Economy.boost_seconds_left() > 0:
		text += " Your ×2 boost keeps running too."
	return text


## Things waiting tomorrow (new quests, the next login day).
func _come_back_text() -> String:
	var parts: Array[String] = []
	parts.append("New daily quests in %s" % HUD.format_duration(Daily.seconds_to_reset()))
	if not Daily.login_available():
		parts.append("Day %d login reward tomorrow" % (Daily.login_index() + 1))
	return "  ·  ".join(parts)
