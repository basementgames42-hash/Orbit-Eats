class_name WeekendMenu
extends MenuPanel
## The weekend event diner's card (see WeekendEvent), shown three ways:
##  INFO   – from home: what the event is, time left, the prize, "Go!"
##  INSIDE – from the event's Home button: progress, "Back home"
##  WON    – after buying the Grand Prize

enum Mode { INFO, INSIDE, WON }

var mode: Mode = Mode.INFO


func show_mode(m: Mode) -> void:
	mode = m
	title = "Grand Prize won!" if mode == Mode.WON else WeekendEvent.map_name()
	title_label.text = title
	# Once the prize is won the only way on is home: no ×, and a stray tap
	# beside the card does nothing.
	var stay := not (mode == Mode.WON and WeekendEvent.inside())
	close_button.visible = stay
	dim.mouse_filter = Control.MOUSE_FILTER_STOP if stay else Control.MOUSE_FILTER_IGNORE


## The Back key on the "won" card goes home too.
func close() -> void:
	var won := is_open() and mode == Mode.WON and WeekendEvent.inside()
	super()
	if won:
		WeekendEvent.leave(get_tree())


func _build() -> void:
	if mode == Mode.WON:
		content.add_child(make_label("You won the %s! Wear it from the ? menu (Wardrobe)." % WeekendEvent.prize_text(), &"", true))
		content.add_child(make_label("A new weekend diner opens next Friday.", &"MutedLabel", true))
		_buttons()
		return
	var left := WeekendEvent.seconds_left()
	content.add_child(make_label("Weekend event  ·  ends in %s" % WeekendEvent.time_text(left), &"MutedLabel", true))
	if mode == Mode.INFO:
		content.add_child(make_label("A pop-up diner with its own Credits. Build it up and buy the Grand Prize before the weekend ends. Your home diner keeps all its money and progress.", &"", true))
	content.add_child(_prize_card())
	_buttons()


func _prize_card() -> PanelContainer:
	var card := make_card()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	var head := make_label("GRAND PRIZE", &"SectionLabel")
	col.add_child(head)
	var prize := make_label(WeekendEvent.prize_text(), &"TitleLabel", true)
	prize.add_theme_color_override("font_color", Palette.COIN_GOLD)
	col.add_child(prize)
	if WeekendEvent.is_complete():
		col.add_child(make_label("Won! Come back next weekend for a new diner.", &"MutedLabel", true))
	else:
		var pct := roundi(WeekendEvent.progress() * 100.0)
		col.add_child(make_label("Your progress: %d%%" % pct, &"MutedLabel"))
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = 100
		bar.value = pct
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 26)
		col.add_child(bar)
	return card


func _buttons() -> void:
	if WeekendEvent.inside():
		var home := Button.new()
		home.text = "Back home"
		home.custom_minimum_size = Vector2(0, 120)
		home.name = "BackHome"
		home.pressed.connect(func() -> void:
			close()
			if mode != Mode.WON:  # (closing the "won" card already goes home)
				WeekendEvent.leave(get_tree()))
		content.add_child(home)
		if mode == Mode.WON:
			return
		var stay := Button.new()
		stay.text = "Keep playing"
		stay.custom_minimum_size = Vector2(0, 100)
		stay.pressed.connect(close)
		content.add_child(stay)
		return
	var go := Button.new()
	go.text = "Go back in!" if WeekendEvent.has_visited() else "Let's go!"
	go.custom_minimum_size = Vector2(0, 120)
	go.disabled = not WeekendEvent.available()
	go.pressed.connect(func() -> void:
		close()
		WeekendEvent.enter(get_tree()))
	content.add_child(go)
