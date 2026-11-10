class_name RecapMenu
extends MenuPanel
## Twist recap card, shown three ways:
##  INTRO     – when a planet is entered for the first time
##  REFRESHER – after 7+ days away ("Quick refresher, Captain!")
##  GUIDE     – from the HUD "?" button, any time
## Each shows the planet's new and returning twist cards.

enum Mode { INTRO, REFRESHER, GUIDE }

var mode: Mode = Mode.GUIDE


func show_mode(m: Mode) -> void:
	mode = m
	match mode:
		Mode.INTRO:
			title = str(BalanceDB.get_planet_value("display_name", "New planet"))
		Mode.REFRESHER:
			title = "Quick refresher, Captain!"
		Mode.GUIDE:
			title = "Twist Guide"
	title_label.text = title


func _build() -> void:
	if mode == Mode.INTRO:
		content.add_child(make_label(str(BalanceDB.get_planet_value("intro_line", "")), &"", true))
	var twists := TwistManager.active_twists()
	if twists.is_empty():
		content.add_child(make_label("No twists on this planet. Enjoy the calm!", &"MutedLabel", true))
	for id in twists:
		content.add_child(TwistCard.make(id, "NEW TWIST" if TwistManager.is_new_twist(id) else "RETURNING"))
	var ok := Button.new()
	ok.text = "Let's cook!" if mode == Mode.INTRO else "Got it!"
	ok.custom_minimum_size = Vector2(0, 120)
	ok.pressed.connect(close)
	content.add_child(ok)


func close() -> void:
	if mode == Mode.INTRO and visible:
		TwistManager.mark_intro_seen()
	super()
