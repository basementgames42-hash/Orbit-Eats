class_name UpgradesMenu
extends MenuPanel
## The one place to spend Credits: new things for the diner (the next unlock
## and side unlocks), station levels, Captain Gear,
## captain upgrades and robot upgrades. Rows look like the old buy card: a
## title, a muted line and a coloured price button (red for new things, teal
## for level-ups). The HUD's Upgrades button counts what can be bought now.
## Costs and values all come from the balance config.

const CAPTAIN_STATS := [
	{"stat": "move_speed", "name": "Move speed", "fmt": "%.1f m/s"},
	{"stat": "carry_capacity", "name": "Carry capacity", "fmt": "%d items", "int": true},
	{"stat": "pickup_time", "name": "Pickup speed", "fmt": "%.2f s / item"},
]

const EFFECT_TEXT := {"speed": "+%d%% speed", "carry": "+%d carry"}
## Station buy amounts: levels per press (-1 = as many as you can afford).
const BUY_MODES := [1, 10, -1]
const INK := Color("#2B2D42")
const MUTED := Color("#5C6178")
const NEW_COLOR := Color("#E63946")
const LEVEL_COLOR := Color("#2EC4B6")

var _buy_mode: int = 1
var _group: VBoxContainer  # the card the next rows go into

signal gear_requested


func _ready() -> void:
	super()
	EventBus.credits_changed.connect(func(_c: int, _d: int) -> void:
		if is_open():
			_update_buttons())


func _build() -> void:
	_group = null
	_build_finale_card()
	_build_unlocks()
	_build_stations()
	_build_gear_card()
	add_section("Captain")
	_new_group()
	for s: Dictionary in CAPTAIN_STATS:
		var stat: String = s["stat"]
		var level := GameState.captain_level(stat)
		var max_level := maxi(GameState.captain_max_level(), level)
		var now := _fmt(s, GameState.captain_stat_at(stat, level))
		var detail := now
		if level < max_level:
			detail = "%s  →  %s" % [now, _fmt(s, GameState.captain_stat_at(stat, level + 1))]
		_add_row("%s   Lv %d/%d" % [s["name"], level, max_level], detail,
			GameState.captain_upgrade_cost(stat), GameState.buy_captain_upgrade.bind(stat), "", "Captain_" + stat)

	var hired: Array[Dictionary] = []
	for staff: Dictionary in BalanceDB.get_planet_value("staff", []):
		if GameState.is_unlocked(staff["id"]):
			hired.append(staff)
	add_section("Robots")
	if hired.is_empty():
		content.add_child(make_label("Hire robots under \"New for your diner\" to upgrade them here.", &"MutedLabel", true))
		return
	_add_staff_boost_row()
	_new_group()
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
			GameState.robot_upgrade_cost(id), GameState.buy_robot_upgrade.bind(id), "", "Robot_" + id)


## The unlock director of the planet being played (null outside a planet).
func _director() -> UnlockDirector:
	return get_tree().get_first_node_in_group("unlock_director") as UnlockDirector


## New things for the diner: the next unlock and any side unlocks, priced
## even when they can't be afforded yet so the player sees what's next.
## Buying one closes the menu so the camera can show it off. Rocket fuel
## bought on its floor circle isn't listed.
func _build_unlocks() -> void:
	var director := _director()
	if director == null:
		return
	var offers: Array[Dictionary] = []
	for e: Dictionary in director.offers():
		if not director.has_fuel_pad(e):
			offers.append(e)
	if offers.is_empty():
		return
	add_section("New for your diner")
	_new_group()
	for e in offers:
		var id := str(e["id"])
		_buy_row(str(e.get("name", id)), unlock_blurb(e), unlock_price(director, e), NEW_COLOR,
			func() -> bool: return director.buy(id), "Buy_" + id, "", true)


## What an unlock costs now (a fuel level partly paid on its pad costs the rest).
static func unlock_price(director: UnlockDirector, e: Dictionary) -> int:
	return maxi(director.price_of(e) - int(GameState.pad_paid.get(str(e["id"]), 0)), 0)


## One line on what an unlock adds.
static func unlock_blurb(e: Dictionary) -> String:
	var id := str(e["id"])
	if id == "cash_vacuum":
		return "Collects cash for you: no more swipes"
	if id.ends_with("_bot"):
		return "New robot helper"
	if id.begins_with("tables") or id.begins_with("pack"):
		return "More seats, more customers"
	if id.begins_with("fuel"):
		return "Fuel for the rocket"
	return "New for your diner"


## What can be bought right now, as keys ("unlock:<id>", "station:<id>",
## "captain:<stat>", "robot:<id>", "gear"), for the Upgrades button's count
## and its "something new" pulse. With half the next unlock's price saved,
## only unlocks count, so the button doesn't nag the player to spend the
## savings on levels.
static func affordable_keys(director: UnlockDirector) -> Dictionary:
	var keys := {}
	var credits := GameState.credits
	if director:
		for e: Dictionary in director.offers():
			if not director.has_fuel_pad(e) and unlock_price(director, e) <= credits:
				keys["unlock:" + str(e["id"])] = true
		var next: Dictionary = director.current_entry()
		if not next.is_empty() and not GameState.is_unlocked(str(next["id"])):
			var price := director.price_of(next)
			if credits < price and credits >= price / 2:
				return keys
	if Gear.any_level_up():
		keys["gear"] = true
	var gate: String = BalanceDB.get_planet_value("station_upgrades_after", "")
	if gate.is_empty() or GameState.is_unlocked(gate):
		for st: Dictionary in BalanceDB.get_planet_value("stations", []):
			var id := str(st["id"])
			if GameState.is_unlocked(id) and GameState.station_level(id) < GameState.station_max_level() \
					and int(GameState.station_upgrade_quote(id, 1)["cost"]) <= credits:
				keys["station:" + id] = true
	for s: Dictionary in CAPTAIN_STATS:
		var c := GameState.captain_upgrade_cost(s["stat"])
		if c >= 0 and c <= credits:
			keys["captain:" + str(s["stat"])] = true
	for staff: Dictionary in BalanceDB.get_planet_value("staff", []):
		if GameState.is_unlocked(staff["id"]):
			var c := GameState.robot_upgrade_cost(staff["id"])
			if c >= 0 and c <= credits:
				keys["robot:" + str(staff["id"])] = true
	return keys


## Captain Gear summary with a button to the Gear screen.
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


## What's still between the player and the next planet: everything on this one
## has to be at MAX before the rocket fuel (or beacon) goes on sale.
func _build_finale_card() -> void:
	var next := GameState.next_unlock_entry()
	var finale := {}
	for e: Dictionary in BalanceDB.get_planet_value("unlock_order", []):
		if GameState.is_finale_entry(e):
			finale = e
			break
	var gate: String = BalanceDB.get_planet_value("station_upgrades_after", "")
	if finale.is_empty() or next.is_empty() or (not gate.is_empty() and not GameState.is_unlocked(gate)):
		return
	var p := GameState.max_out_progress()
	var left: Array = p["left"]
	if left.is_empty():
		return
	var card := make_card()
	card.name = "FinaleCard"
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	var what := str(BalanceDB.get_planet_value("finale_name", "rocket fuel"))
	col.add_child(make_label("%s unlocks when everything is at MAX" % (what.left(1).to_upper() + what.substr(1)), &"TitleLabel", true))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 26)
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = p["fraction"]
	bar.show_percentage = false
	col.add_child(bar)
	var names: Array[String] = []
	for it: Dictionary in left.slice(0, 4):
		names.append(max_item_text(it))
	var more := left.size() - names.size()
	col.add_child(make_label("%d of %d done. Still to go: %s%s" % [p["done"], p["total"], ", ".join(names),
		" and %d more." % more if more > 0 else "."], &"MutedLabel", true))
	content.add_child(card)


## "Soda Machine Lv 12/25", "Move speed Lv 1/3", or just a name to buy.
static func max_item_text(it: Dictionary) -> String:
	match str(it["kind"]):
		"station":
			return "%s Lv %d/%d" % [it["name"], it["have"], it["need"]] if int(it["have"]) > 0 else str(it["name"])
		"robot":
			return "%s Lv %d/%d" % [it["name"], int(it["have"]) - 1, int(it["need"]) - 1] if int(it["have"]) > 0 else str(it["name"])
		"captain":
			for s: Dictionary in CAPTAIN_STATS:
				if s["stat"] == it["id"]:
					return "%s Lv %d/%d" % [s["name"], it["have"], it["need"]]
	return str(it["name"])


## Station levels, with a ×1 / ×10 / Max buy amount. Every level makes the
## station's food worth more; milestones multiply it. Also shows progress to
## the next upgrade Star.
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
	content.add_child(make_label("Each level makes that station's food worth more. ★ Next Star Token in %d upgrade levels." % GameState.levels_to_next_star(), &"MutedLabel", true))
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
	_new_group()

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
			("+%d  " % n) if n > 1 else "", "Station_" + id)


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


## A level-up row (teal button) in the current group.
func _add_row(title_text: String, detail: String, cost: int, buy: Callable, prefix: String = "", btn_name: String = "") -> void:
	_buy_row(title_text, detail, cost, LEVEL_COLOR, buy, btn_name, prefix)


## Starts a new card that the next rows are listed in, like the buy card.
func _new_group() -> void:
	var card := make_card()
	_group = VBoxContainer.new()
	_group.add_theme_constant_override("separation", 14)
	card.add_child(_group)
	content.add_child(card)


## A buy-card row: title, a muted line and a coloured price button ("MAX"
## when cost < 0). `closes`: close the menu after buying (new unlocks).
func _buy_row(title_text: String, detail: String, cost: int, color: Color, buy: Callable,
		btn_name: String = "", prefix: String = "", closes: bool = false) -> Button:
	if _group == null:
		_new_group()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 0)
	var t := make_label(title_text, &"", true)
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", INK)
	col.add_child(t)
	var s := make_label(detail, &"", true)
	s.add_theme_font_size_override("font_size", 26)
	s.add_theme_color_override("font_color", MUTED)
	col.add_child(s)
	row.add_child(col)
	var btn := Button.new()
	if not btn_name.is_empty():
		btn.name = btn_name
	btn.custom_minimum_size = Vector2(210, 84)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 32)
	style_buy_button(btn, color)
	btn.set_meta("cost", cost)
	btn.text = "MAX" if cost < 0 else prefix + money(cost)
	btn.pressed.connect(func() -> void:
		if not buy.call():
			EventBus.sfx_requested.emit("sad")
			return
		if closes:
			close()
		else:
			EventBus.sfx_requested.emit("coin")
			refresh())
	row.add_child(btn)
	_group.add_child(row)
	_update_button(btn)
	return btn


## The buy card's chunky rounded button in `color` (grey when disabled).
static func style_buy_button(b: Button, color: Color) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.darkened(0.12) if state == "pressed" or state == "hover_pressed" else color
		if state == "disabled":
			sb.bg_color = Color("#C9CCD6")
		if state == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
		sb.set_corner_radius_all(22)
		sb.content_margin_left = 22
		sb.content_margin_right = 22
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		sb.border_width_bottom = 0 if state == "focus" else 6
		sb.border_color = color.darkened(0.3)
		b.add_theme_stylebox_override(state, sb)


func _update_buttons() -> void:
	for btn in find_children("*", "Button", true, false):
		if btn.has_meta("cost"):
			_update_button(btn)


func _update_button(btn: Button) -> void:
	var cost: int = btn.get_meta("cost")
	btn.disabled = cost < 0 or cost > GameState.credits
