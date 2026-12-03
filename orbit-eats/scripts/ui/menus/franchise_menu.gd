class_name FranchiseMenu
extends MenuPanel
## Galactic Franchise (prestige): restart every planet for Star Tokens
## (based on lifetime Credits), and spend them on permanent boosts.
## Codex cards, outfits and the Field Manual are never reset.

const STAR := "★"

var _confirm_until: int = 0


func _ready() -> void:
	super()
	EventBus.franchise_changed.connect(func() -> void:
		if is_open():
			refresh())


func _build() -> void:
	var symbol := STAR
	# Tokens and lifetime Credits.
	var head := make_card()
	var hcol := VBoxContainer.new()
	head.add_child(hcol)
	var tokens := make_label("%s %d Star Tokens" % [symbol, GameState.star_tokens], &"TitleLabel")
	tokens.name = "Tokens"
	hcol.add_child(tokens)
	hcol.add_child(make_label("Lifetime earnings: %s   ·   Franchises: %d" % [money(GameState.lifetime_credits), GameState.franchise_count], &"MutedLabel", true))
	content.add_child(head)

	add_section("Franchise")
	var card := make_card()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)
	var pending := GameState.pending_star_tokens()
	if not GameState.franchise_unlocked:
		col.add_child(make_label("Light the Galactic HQ beacon on Magma Market to open your galactic franchise.", &"", true))
	else:
		col.add_child(make_label("Restart all four planets with your boosts to earn Star Tokens. You keep your Codex, outfits, Field Manual, recipes and Star Token boosts.", &"", true))
		var next_hint := ""
		if pending == 0:
			next_hint = "Earn more Credits to raise your Star Token reward (next token at %s lifetime)." % money(_next_token_at())
		else:
			next_hint = "Franchising now earns %s %d." % [symbol, pending]
		var hint := make_label(next_hint, &"MutedLabel", true)
		hint.name = "Pending"
		col.add_child(hint)
		var btn := Button.new()
		btn.name = "FranchiseButton"
		btn.custom_minimum_size = Vector2(0, 120)
		btn.disabled = pending == 0
		btn.text = "Franchise now  (+%s %d)" % [symbol, pending] if pending > 0 else "Nothing to earn yet"
		btn.pressed.connect(_on_franchise_pressed.bind(btn))
		col.add_child(btn)
	content.add_child(card)

	add_section("Star Token boosts")
	for b: Dictionary in GameState.franchise_boost_defs():
		_add_boost_row(b)


func _next_token_at() -> int:
	var base := float(BalanceDB.get_global("franchise", {}).get("token_base_credits", 50000))
	var next := GameState.tokens_earned_total + 1
	return ceili(base * next * next)


func _boost_detail(b: Dictionary, level: int) -> String:
	match str(b.get("effect", "")):
		"income":
			return "+%d%% income" % roundi(float(b["value"]) * 100.0 * level)
		"robot_speed":
			return "+%d%% robot speed" % roundi(float(b["value"]) * 100.0 * level)
		"offline_hours":
			return "+%d h offline earnings cap" % roundi(float(b["value"]) * level)
		"cook_speed":
			return "+%d%% cooking speed" % roundi(float(b["value"]) * 100.0 * level)
		"cost_discount":
			return "%d%% off unlocks, hires and station levels" % roundi(float(b["value"]) * 100.0 * level)
		"vip_chance":
			return "+%d%% more VIP customers" % roundi(float(b["value"]) * 100.0 * level)
		"start_credits":
			if level == 0:
				return "Planets start with no Credits"
			var first := 0
			for entry: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
				if int(entry.get("cost", 0)) > 0:
					first = int(entry["cost"])
					break
			return "Each planet starts with Credits (%s here)" % money(roundi(first * float(b["value"]) * level))
		"start_robots":
			if level == 0:
				return "No robots hired at the start"
			var names: Array[String] = []
			var robots: Array = b.get("robots", [])
			for i in mini(level, robots.size()):
				names.append(str(robots[i]).trim_suffix("_bot").capitalize() + "-bot")
			return "Every planet starts with: " + ", ".join(names)
	return ""


func _add_boost_row(b: Dictionary) -> void:
	var id: String = b["id"]
	var level := GameState.franchise_level(id)
	var max_level := GameState.franchise_max_level(id)
	var cost := GameState.franchise_boost_cost(id)
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label("%s   Lv %d/%d" % [b.get("name", id), level, max_level], &"TitleLabel", true))
	var detail := "Now: " + _boost_detail(b, level)
	if level < max_level:
		detail += "\nNext: " + _boost_detail(b, level + 1)
	col.add_child(make_label(detail, &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = "Buy_" + id
	btn.custom_minimum_size = Vector2(220, 110)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.text = "MAX" if cost < 0 else "%s %d" % [STAR, cost]
	btn.disabled = cost < 0 or cost > GameState.star_tokens
	btn.pressed.connect(func() -> void:
		if GameState.buy_franchise_boost(id):
			EventBus.toast_requested.emit("%s upgraded!" % b.get("name", id))
			EventBus.sfx_requested.emit("unlock")
			refresh())
	row.add_child(btn)
	content.add_child(card)


## Two taps: the first arms the button, the second (within 3 s) resets.
func _on_franchise_pressed(btn: Button) -> void:
	var now := Time.get_ticks_msec()
	if now > _confirm_until:
		_confirm_until = now + 3000
		btn.text = "Tap again to restart all planets"
		get_tree().create_timer(3.0, true).timeout.connect(func() -> void:
			if is_instance_valid(btn) and Time.get_ticks_msec() >= _confirm_until:
				btn.text = "Franchise now  (+%s %d)" % [STAR, GameState.pending_star_tokens()])
		return
	_confirm_until = 0
	franchise_now()


## Does the reset, saves, and flies to the first planet.
func franchise_now() -> int:
	var from := GameState.current_planet
	var gained := GameState.franchise_reset()
	if gained <= 0:
		return 0
	SaveManager.save_game()
	close()
	EventBus.toast_requested.emit("Franchise %d! +%s %d Star Tokens" % [GameState.franchise_count, STAR, gained])
	Travel.begin(get_tree(), GameState.current_planet, from)
	return gained
