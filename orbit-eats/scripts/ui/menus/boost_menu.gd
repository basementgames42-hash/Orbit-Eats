class_name BoostMenu
extends MenuPanel
## Earnings boost: shows the time left and lets the player stack more,
## either by watching a rewarded ad (+boost_seconds each, 5 minutes) or by
## spending Star Gems (global.json ads.boost_gem_options). Time stacks up to
## boost_max_seconds. Star Tokens buy permanent upgrades to the multiplier:
## ×2 → ×2.1 → ×2.2... (ads.boost_upgrade).


func _ready() -> void:
	super()
	EventBus.boost_changed.connect(_refresh_if_open)
	EventBus.gems_changed.connect(func(_g: int, _d: int) -> void: _refresh_if_open())
	EventBus.star_tokens_changed.connect(func(_t: int, _d: int) -> void: _refresh_if_open())
	AdsManager.rewarded_ready_changed.connect(func(_ok: bool) -> void: _refresh_if_open())


func _refresh_if_open() -> void:
	if is_open():
		refresh()


func _process(delta: float) -> void:
	super(delta)  # drag-scroll momentum
	# Keep the countdown ticking while open.
	if is_open() and Engine.get_process_frames() % 30 == 0:
		var l := content.find_child("TimeLeft", true, false) as Label
		if l:
			l.text = _time_text()


func _time_text() -> String:
	var left := Economy.boost_seconds_left()
	if left <= 0:
		return "Not active"
	return "Time left: " + HUD.format_clock(left)


static func _ad_minutes() -> int:
	return int(BalanceDB.get_global("ads", {}).get("boost_seconds", 300)) / 60


func _build() -> void:
	var head := make_card()
	var hcol := VBoxContainer.new()
	head.add_child(hcol)
	hcol.add_child(make_label("Earn %s Credits while it runs." % Economy.ad_boost_text(), &"TitleLabel", true))
	var left := make_label(_time_text(), &"", true)
	left.name = "TimeLeft"
	hcol.add_child(left)
	hcol.add_child(make_label("Time stacks, up to %s in total." % HUD.format_duration(Economy.boost_max_seconds()), &"MutedLabel", true))
	content.add_child(head)

	var full := Economy.boost_room() <= 0
	add_section("Watch an ad")
	if AdsManager.is_rewarded_ready():
		_add_option("+%d minutes of %s" % [_ad_minutes(), Economy.ad_boost_text()], "Free, with a short video.",
			"Watch ad", "WatchAd", not full, _watch_ad)
	else:
		content.add_child(make_label("No video available right now. Try again in a moment.", &"MutedLabel", true))

	add_section("Spend Star Gems")
	content.add_child(make_label("You have %d Star Gems." % GameState.gems, &"MutedLabel", true))
	var opts := Economy.boost_gem_options()
	for i in opts.size():
		var opt: Dictionary = opts[i]
		var gems := int(opt["gems"])
		_add_option("+%s" % HUD.format_duration(int(opt["seconds"])), "", "", "Gems%d" % i,
			not full and GameState.gems >= gems, _buy_gems.bind(i))
		price_in_gems(content.find_child("Gems%d" % i, true, false) as Button, gems)
	if full:
		content.add_child(make_label("Your boost is full. Come back when it has run down a little.", &"MutedLabel", true))

	_build_upgrade()


## Scrolls down to the permanent upgrade (from the Shop).
func show_upgrade() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_open():
		scroll_to(content.get_child(content.get_child_count() - 1) as Control)  # the upgrade comes last


## Permanent multiplier upgrades, bought with Star Tokens.
func _build_upgrade() -> void:
	add_section("Permanent upgrade")
	content.add_child(make_label("You have ★ %d Star Tokens. Earn them for upgrade levels (next in %d), from Day 7 rewards and the Mystery Crate, or get them in the Shop." % [
		GameState.star_tokens, GameState.levels_to_next_star()], &"MutedLabel", true))
	var level := GameState.ad_boost_level
	var cost := GameState.ad_boost_upgrade_cost()
	var now := Economy.ad_boost_text()
	if cost < 0:
		_add_option("Boost %s" % now, "Fully upgraded!", "MAX", "BoostUpgrade", false, func() -> void: pass)
		return
	var next := "×" + ("%.1f" % GameState.ad_boost_multiplier_at(level + 1)).trim_suffix(".0")
	_add_option("Boost %s  →  %s" % [now, next], "Lv %d/%d. Every ad boost pays more, forever." % [level, GameState.ad_boost_max_level()],
		"★ %d" % cost, "BoostUpgrade", GameState.star_tokens >= cost, _buy_upgrade)


func _add_option(title_text: String, detail: String, button_text: String, button_name: String,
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
	btn.custom_minimum_size = Vector2(260, 110)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(action)
	row.add_child(btn)
	content.add_child(card)


func _watch_ad() -> void:
	if await AdsManager.show_rewarded("boost"):
		Economy.start_boost()
		EventBus.toast_requested.emit("Boost +%d minutes!" % _ad_minutes())
	_refresh_if_open()


func _buy_gems(index: int) -> void:
	var opt: Dictionary = Economy.boost_gem_options()[index]
	if Economy.buy_boost_with_gems(index):
		EventBus.sfx_requested.emit("unlock")
		EventBus.toast_requested.emit("Boost +%s!" % HUD.format_duration(int(opt["seconds"])))
	_refresh_if_open()


func _buy_upgrade() -> void:
	if GameState.buy_ad_boost_upgrade():
		EventBus.sfx_requested.emit("unlock")
		EventBus.toast_requested.emit("Ad boost upgraded to %s!" % Economy.ad_boost_text())
	_refresh_if_open()
