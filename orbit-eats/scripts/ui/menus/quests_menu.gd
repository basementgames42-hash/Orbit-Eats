class_name QuestsMenu
extends MenuPanel
## Quests: the 3 daily quests with the reset timer, the 7-day login track
## and the daily Mystery Crate. Opened from the bottom bar, and once a day at
## launch as the "Daily reward" popup (login track only).

var popup_mode: bool = false


func _ready() -> void:
	super()
	Daily.changed.connect(func() -> void:
		if is_open():
			refresh())


## Show as the once-a-day "Daily reward" popup next time it opens.
func prepare_popup() -> void:
	popup_mode = true
	title_label.text = "Daily reward"


func close() -> void:
	super()
	popup_mode = false
	title_label.text = title


func _build() -> void:
	if popup_mode:
		content.add_child(make_label("Welcome back, Captain! Here's today's reward.", &"", true))
		_build_login()
		return
	add_section("Daily quests")
	content.add_child(make_label("New quests in %s" % HUD.format_duration(Daily.seconds_to_reset()), &"MutedLabel", true))
	var qs := Daily.quests()
	for i in qs.size():
		_quest_card(i, qs[i])
	var bonus := make_card()
	var brow := HBoxContainer.new()
	bonus.add_child(brow)
	var bcol := VBoxContainer.new()
	bcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bcol.add_child(make_label("All three done", &"TitleLabel", true))
	bcol.add_child(make_label("Bonus: a Mystery Crate roll + %d Star Gems" % int(BalanceDB.get_global("gems", {}).get("quest_bonus", 0)), &"MutedLabel", true))
	brow.add_child(bcol)
	var bbtn := Button.new()
	bbtn.name = "ClaimBonus"
	bbtn.custom_minimum_size = Vector2(200, 100)
	bbtn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bonus_taken := bool(Daily.state().get("bonus_claimed", false))
	bbtn.text = "Claimed" if bonus_taken else "Claim"
	bbtn.disabled = bonus_taken or not Daily.all_quests_claimed()
	bbtn.pressed.connect(func() -> void:
		if Daily.claim_bonus():
			EventBus.toast_requested.emit("Bonus Mystery Crate roll and Star Gems added!"))
	brow.add_child(bbtn)
	content.add_child(bonus)

	add_section("Login rewards")
	_build_login()

	add_section("Mystery Crate")
	_build_crate()


func _quest_card(i: int, q: Dictionary) -> void:
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label(str(q.get("text", "")), &"TitleLabel", true))
	var progress := ProgressBar.new()
	progress.max_value = float(q.get("target", 1))
	progress.value = float(q.get("progress", 0))
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(0, 22)
	col.add_child(progress)
	var reward := Daily.reward_text(q.get("reward", {}))
	var count := "%d / %d" % [int(q.get("progress", 0)), int(q.get("target", 1))]
	if str(q.get("type")) == "earn":
		count = "%s / %s" % [money(int(q.get("progress", 0))), money(int(q.get("target", 1)))]
	col.add_child(make_label("%s   ·   Reward: %s" % [count, reward], &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = "ClaimQuest%d" % i
	btn.custom_minimum_size = Vector2(200, 100)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var done := Daily.quest_done(q)
	var pct := floori(100.0 * float(q.get("progress", 0)) / maxf(float(q.get("target", 1)), 1.0))
	btn.text = "Claimed" if q.get("claimed", false) else ("Claim" if done else "%d%%" % mini(pct, 99))
	btn.disabled = q.get("claimed", false) or not done
	if done and not q.get("claimed", false):
		_pulse(btn)
	btn.pressed.connect(func() -> void:
		var got := Daily.claim_quest(i)
		if not got.is_empty():
			EventBus.sfx_requested.emit("coin")
			EventBus.toast_requested.emit("Quest reward: %s" % got))
	row.add_child(btn)
	content.add_child(card)


## The 7-day track: claimed days ticked, today's highlighted.
func _build_login() -> void:
	var track := Daily.login_track()
	var next := Daily.login_index()
	var available := Daily.login_available()
	var grid := GridContainer.new()
	grid.name = "LoginTrack"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	for i in track.size():
		var cell := make_card()
		cell.custom_minimum_size = Vector2(200, 170)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		cell.add_child(col)
		var label := "Day %d" % (i + 1)
		# Claimed this cycle: every day before `next` (or the whole track if
		# Day 7 was claimed today and the cycle just wrapped to Day 1).
		var done := i < next or (not available and next == 0)
		if done:
			label += "  ✓"
		col.add_child(make_label(label, &"TitleLabel", true))
		if i == next and available:
			col.add_child(make_label("Today!", &"SectionLabel", true))
		col.add_child(make_label(Daily.reward_short(track[i]), &"", true))
		if i == next and available:
			cell.modulate = Color(1.0, 0.95, 0.75)
			_pulse(cell)
		elif done:
			cell.modulate = Color(1, 1, 1, 0.6)
		grid.add_child(cell)
	content.add_child(grid)
	var btn := Button.new()
	btn.name = "ClaimLogin"
	btn.custom_minimum_size = Vector2(0, 110)
	btn.text = "Claim Day %d reward" % (next + 1) if available else "Come back tomorrow for Day %d" % (next + 1)
	btn.disabled = not available
	btn.pressed.connect(func() -> void:
		var got := Daily.claim_login()
		if got.is_empty():
			return
		EventBus.sfx_requested.emit("unlock")
		EventBus.toast_requested.emit("Daily reward: %s" % got)
		if popup_mode:
			close())
	content.add_child(btn)


## A gentle looping "claim me" pulse on a card or button.
func _pulse(c: Control) -> void:
	c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
	var tw := c.create_tween().set_loops()
	tw.tween_property(c, "scale", Vector2.ONE * 1.04, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)


func _build_crate() -> void:
	var card := make_card()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)
	col.add_child(make_label("Open it for Credits, a boost, Star Gems or (rarely) a Star Token.", &"", true))
	var bonus := Daily.bonus_rolls()
	if bonus > 0:
		col.add_child(make_label("Bonus rolls waiting: %d" % bonus, &"MutedLabel", true))
	var open := Button.new()
	open.name = "OpenCrate"
	open.custom_minimum_size = Vector2(0, 110)
	open.text = "Open (free today)" if Daily.free_roll_available() else ("Open (bonus roll)" if bonus > 0 else "Opened today")
	open.disabled = not Daily.can_roll()
	if Daily.can_roll():
		_pulse(open)
	open.pressed.connect(func() -> void:
		var got := Daily.roll_crate()
		if not got.is_empty():
			EventBus.sfx_requested.emit("unlock")
			EventBus.toast_requested.emit("Mystery Crate: %s!" % got))
	col.add_child(open)
	if Daily.ad_roll_available() and AdsManager.is_rewarded_ready():
		var ad := Button.new()
		ad.name = "CrateAd"
		ad.custom_minimum_size = Vector2(0, 110)
		ad.text = "Watch ad: one more roll"
		ad.pressed.connect(func() -> void:
			var got := await Daily.roll_crate_with_ad()
			if not got.is_empty():
				EventBus.sfx_requested.emit("unlock")
				EventBus.toast_requested.emit("Mystery Crate: %s!" % got)
			if is_open():
				refresh())
		col.add_child(ad)
	content.add_child(card)
