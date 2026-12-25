class_name RecapMenu
extends MenuPanel
## Twist recap card, shown three ways:
##  INTRO     – a pop-up when a planet is entered for the first time. It stays
##              until the red X (top left) is tapped, so there's time to read
##  REFRESHER – after 7+ days away ("Quick refresher, Captain!")
##  GUIDE     – from the HUD "?" button, any time
## Each shows the planet's new and returning twist cards.

enum Mode { INTRO, REFRESHER, GUIDE }

var mode: Mode = Mode.GUIDE


func _ready() -> void:
	super()
	# The X sits at the top left, with the title centred.
	var header := close_button.get_parent()
	header.move_child(close_button, 0)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var balance := Control.new()
	balance.custom_minimum_size = close_button.custom_minimum_size
	header.add_child(balance)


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
	# A stray tap beside the pop-up mustn't close it unread.
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE if mode == Mode.INTRO else Control.MOUSE_FILTER_STOP


func _build() -> void:
	var twists := TwistManager.active_twists()
	if mode == Mode.INTRO:
		_build_intro(twists)
		return
	if twists.is_empty():
		content.add_child(make_label("No twists on this planet. Enjoy the calm!", &"MutedLabel", true))
	for id in twists:
		content.add_child(TwistCard.make(id, "NEW TWIST" if TwistManager.is_new_twist(id) else "RETURNING"))
	var ok := Button.new()
	ok.text = "Got it!"
	ok.custom_minimum_size = Vector2(0, 120)
	ok.pressed.connect(close)
	content.add_child(ok)


## The new twist, big; a twist you already know gets a small card below.
func _build_intro(twists: Array) -> void:
	if twists.is_empty():
		content.add_child(make_label(str(BalanceDB.get_planet_value("intro_line", "")), &"", true))
	for id: String in twists:
		content.add_child(TwistCard.make_big(id, "NEW TWIST") if TwistManager.is_new_twist(id) else TwistCard.make(id, "RETURNING"))


func close() -> void:
	if mode == Mode.INTRO and visible:
		TwistManager.mark_intro_seen()
	super()
