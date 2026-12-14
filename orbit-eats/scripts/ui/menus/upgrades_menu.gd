class_name UpgradesMenu
extends MenuPanel
## Captain upgrades (speed, carry capacity, pickup time) and upgrades for
## hired robots. Costs and values all come from the balance config.

const CAPTAIN_STATS := [
	{"stat": "move_speed", "name": "Move speed", "fmt": "%.1f m/s"},
	{"stat": "carry_capacity", "name": "Carry capacity", "fmt": "%d items", "int": true},
	{"stat": "pickup_time", "name": "Pickup speed", "fmt": "%.2f s / item"},
]

const EFFECT_TEXT := {"speed": "+%d%% speed", "carry": "+%d carry"}
## Station buy amounts: levels per press (-1 = as many as you can afford).
const BUY_MODES := [1, 10, -1]

var _buy_mode: int = 1

signal gear_requested


func _ready() -> void:
	super()
	EventBus.credits_changed.connect(func(_c: int, _d: int) -> void:
		if is_open():
			_update_buttons())


func _build() -> void:
	_build_stations()
	_build_franchise_card()
	_build_gear_card()
	add_section("Captain")
	var max_level := GameState.captain_max_level()
	for s: Dictionary in CAPTAIN_STATS:
		var stat: String = s["stat"]
		var level := GameState.captain_level(stat)
		var now := _fmt(s, GameState.captain_stat_at(stat, level))
		var detail := now
		if level < max_level:
			detail = "%s  →  %s" % [now, _fmt(s, GameState.captain_stat_at(stat, level + 1))]
		_add_row("%s   Lv %d/%d" % [s["name"], level, max_level], detail,
			GameState.captain_upgrade_cost(stat), GameState.buy_captain_upgrade.bind(stat))

	var hired: Array[Dictionary] = []
	for staff: Dictionary in BalanceDB.get_planet_value("staff", []):
		if GameState.is_unlocked(staff["id"]):
			hired.append(staff)
	add_section("Robots")
	if hired.is_empty():
		content.add_child(make_label("Hire robots at the charging bay to upgrade them here.", &"MutedLabel", true))
		return
	_add_staff_boost_row()
	var levels: Array = BalanceDB.get_global("robot_upgrade_levels", [])
	for staff in hired:
		var id: String = staff["id"]
		var level := GameState.robot_level(id)
		var detail := "Fully upgraded"
		if level < levels.size():
			var next: Dictionary = levels[level]
			var value := float(next["value"])
			var shown := roundi(value * 100.0) if next["effect"] == "speed" else roundi(value)
			detail = "Next: " + (EFFECT_TEXT.get(next["effect"], "%d") as String) % shown
		_add_row("%s   Lv %d/%d" % [staff.get("name", id), level, levels.size()], detail,
			GameState.robot_upgrade_cost(id), GameState.buy_robot_upgrade.bind(id))


## Captain Gear summary with a button to the Gear screen.
## Once the Galactic HQ beacon is lit: Star Tokens and a way into the
## Franchise menu (restart all planets, Star Token boosts).
func _build_franchise_card() -> void:
	if not GameState.franchise_unlocked:
		return
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label("Galactic Franchise", &"TitleLabel", true))
	var line := "★ %d Star Tokens" % GameState.star_tokens
	var pending := GameState.pending_star_tokens()
	if pending > 0:
		line += "   ·   franchise now for +★ %d" % pending
	col.add_child(make_label(line, &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = "OpenFranchise"
	btn.text = "Open"
	btn.custom_minimum_size = Vector2(220, 110)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func() -> void: EventBus.franchise_menu_requested.emit())
	row.add_child(btn)
	content.add_child(card)


func _build_gear_card() -> void:
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label("Captain Gear", &"TitleLabel", true))
	var worn: Array[String] = []
	for s: Dictionary in Gear.slots():
		var id := Gear.equipped(s["id"])
		if not id.is_empty():
			worn.append(Gear.effect_text(id, Gear.level(id)))
	var detail := ", ".join(worn) if not worn.is_empty() else "Open Gear Crates with Star Gems for permanent bonuses."
	if Gear.any_level_up():
		detail += "\nAn item can level up!"
	col.add_child(make_label(detail, &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = "OpenGear"
	btn.text = "Gear"
	btn.custom_minimum_size = Vector2(220, 110)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func() -> void: gear_requested.emit())
	row.add_child(btn)
	content.add_child(card)


## Station levels, with a ×1 / ×10 / Max buy amount. Every level makes the
## station's food worth more; milestones multiply it. Also shows the rocket
## fuel requirement and progress to the next upgrade Star.
func _build_stations() -> void:
	var active: Array[Dictionary] = []
	var gate: String = BalanceDB.get_planet_value("station_upgrades_after", "")
	if gate.is_empty() or GameState.is_unlocked(gate):
		for st: Dictionary in BalanceDB.get_planet_value("stations", []):
			if GameState.is_unlocked(st["id"]):
				active.append(st)
	if active.is_empty():
		return
	add_section("Stations")
	var info := make_card()
	var icol := VBoxContainer.new()
	info.add_child(icol)
	var fuel := GameState.fuel_level_progress()
	var need := GameState.fuel_level_required()
	if GameState.is_unlocked("fuel_1") or not BalanceDB.get_planet_value("unlock_order", []).any(GameState.is_fuel_entry):
		icol.add_child(make_label("Each level raises the value of that station's food.", &"MutedLabel", true))
	else:
		icol.add_child(make_label("Rocket fuel: every station to Lv %d  (%d / %d done)" % [need, fuel.x, fuel.y], &"TitleLabel", true))
	icol.add_child(make_label("★ Next Star Token in %d upgrade levels." % GameState.levels_to_next_star(), &"MutedLabel", true))
	content.add_child(info)
	var modes := HBoxContainer.new()
	modes.name = "BuyModes"
	modes.add_theme_constant_override("separation", 12)
	modes.alignment = BoxContainer.ALIGNMENT_END
	for mode: int in BUY_MODES:
		var b := Button.new()
		b.name = "Buy%s" % ("Max" if mode < 0 else str(mode))
		b.text = "Max" if mode < 0 else "×%d" % mode
		b.toggle_mode = true
		b.button_pressed = mode == _buy_mode
		b.custom_minimum_size = Vector2(140, 80)
		b.pressed.connect(func() -> void:
			_buy_mode = mode
			refresh())
		modes.add_child(b)
	content.add_child(modes)

	var max_level := GameState.station_max_level()
	for st in active:
		var id: String = st["id"]
		var level := GameState.station_level(id)
		var detail := "Value ×%s" % _short(GameState.station_price_multiplier(id))
		var next := GameState.next_station_milestone(id)
		if not next.is_empty():
			detail += "   ·   Lv %d: %s" % [int(next["level"]), next.get("label", "")]
		var count := GameState.station_affordable_levels(id) if _buy_mode < 0 else _buy_mode
		var quote := GameState.station_upgrade_quote(id, count)
		var n := int(quote["levels"])
		var cost := int(quote["cost"]) if n > 0 else -1
		_add_row("%s   Lv %d/%d" % [st.get("name", id), level, max_level], detail, cost,
			func() -> bool: return GameState.buy_station_levels(id, n) > 0,
			("+%d  " % n) if n > 1 else "")


static func _short(x: float) -> String:
	return ("%.2f" % x).rstrip("0").rstrip(".")


## Rewarded ad: all robots move faster for a while. Hidden when no ad is loaded.
func _add_staff_boost_row() -> void:
	var left := Economy.staff_boost_seconds_left()
	if left <= 0 and not AdsManager.is_rewarded_ready():
		return
	var cfg: Dictionary = BalanceDB.get_global("ads", {})
	var card := make_card()
	var row := HBoxContainer.new()
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label("Staff speed boost", &"TitleLabel", true))
	col.add_child(make_label("Robots move ×%s faster for %d minutes." % [
		str(cfg.get("staff_boost_multiplier", 1.5)), int(cfg.get("staff_boost_seconds", 120)) / 60], &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.name = "StaffBoost"
	btn.custom_minimum_size = Vector2(260, 110)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if left > 0:
		btn.text = "%d:%02d" % [left / 60, left % 60]
		btn.disabled = true
	else:
		btn.text = "Watch ad"
		btn.pressed.connect(func() -> void:
			if await AdsManager.show_rewarded("staff_boost"):
				Economy.start_staff_boost()
				EventBus.toast_requested.emit("Robots speed boost on!")
			if is_open():
				refresh())
	row.add_child(btn)
	content.add_child(card)


func _fmt(s: Dictionary, value: float) -> String:
	if s.get("int", false):
		return (s["fmt"] as String) % roundi(value)
	return (s["fmt"] as String) % value


func _add_row(title_text: String, detail: String, cost: int, buy: Callable, prefix: String = "") -> void:
	var card := make_card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(make_label(title_text, &"TitleLabel", true))
	col.add_child(make_label(detail, &"MutedLabel", true))
	row.add_child(col)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(260, 110)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.set_meta("cost", cost)
	btn.text = "MAX" if cost < 0 else prefix + money(cost)
	btn.pressed.connect(func() -> void:
		if buy.call():
			EventBus.toast_requested.emit("Upgraded!")
			refresh())
	row.add_child(btn)
	content.add_child(card)
	_update_button(btn)


func _update_buttons() -> void:
	for btn in find_children("*", "Button", true, false):
		if btn.has_meta("cost"):
			_update_button(btn)


func _update_button(btn: Button) -> void:
	var cost: int = btn.get_meta("cost")
	btn.disabled = cost < 0 or cost > GameState.credits
