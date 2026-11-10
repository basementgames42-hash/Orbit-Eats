class_name PauseMenu
extends MenuPanel
## Quick menu (Escape / Android back): Resume, Settings, and a reminder that
## the diner keeps earning while the player is away.

signal settings_requested


func _build() -> void:
	content.add_child(make_label("Your diner keeps earning while you're away.", &"MutedLabel", true))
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
