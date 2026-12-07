class_name BuyCard
extends VBoxContainer
## The pop-up buy card (replaces the old floor pads, so nothing is ever
## bought by walking). Bottom-right, above the bottom bar:
##  - Expanded: "Ready to buy!" with a row per thing the player can afford
##    now: the next unlock (and side unlocks), then station level-ups. Every
##    station's next level costs the same, so the player picks which one.
##  - Collapsed: a gold pill "Buy (n)" while anything is affordable.
## It pops open (with a sound) when something new becomes affordable, at
## most every POP_COOLDOWN seconds, and folds back after a few idle seconds.
## Tapping the goal bar opens it too, showing the next unlock even when it
## isn't affordable yet.

const POP_COOLDOWN := 20.0
const IDLE_COLLAPSE := 7.0
const MAX_STATION_ROWS := 4
const CREAM := Color("#FFF4E0")
const INK := Color("#2B2D42")
const MUTED := Color("#5C6178")
const GOLD := Color("#FFC93C")
const RED := Color("#E63946")

var director: UnlockDirector
var _panel: PanelContainer
var _rows: VBoxContainer
var _pill: Button
var _expanded: bool = false
var _forced: bool = false     # opened from the goal bar: show the next unlock even if unaffordable
var _idle_t: float = 0.0
var _pop_cooldown: float = 0.0
var _known: Dictionary = {}   # affordable keys last refresh
var _signature: String = "-"
var _dirty: bool = true


func _ready() -> void:
	name = "BuyCard"
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -620.0
	offset_right = -24.0
	offset_top = -230.0
	offset_bottom = -210.0
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 12)
	_build()
	for sig: Signal in [EventBus.credits_changed, EventBus.unlock_purchased, EventBus.station_upgraded,
			EventBus.franchise_changed]:
		sig.connect(func(_a: Variant = null, _b: Variant = null) -> void: _dirty = true)
	_find_director.call_deferred()
	visible = false


func _find_director() -> void:
	director = get_tree().get_first_node_in_group("unlock_director") as UnlockDirector
	if director:
		director.offers_changed.connect(func() -> void: _dirty = true)
	_dirty = true


func _build() -> void:
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(28)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 18
	sb.content_margin_bottom = 22
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 6)
	sb.border_width_bottom = 6
	sb.border_color = Color("#E5D3B3")
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "Ready to buy!"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.custom_minimum_size = Vector2(64, 64)
	close.add_theme_font_size_override("font_size", 40)
	_style(close, Color("#B8BCC8"))
	close.pressed.connect(func() -> void:
		EventBus.sfx_requested.emit("drop")
		collapse())
	head.add_child(close)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	col.add_child(_rows)

	_pill = Button.new()
	_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	_pill.custom_minimum_size = Vector2(0, 84)
	_pill.add_theme_font_size_override("font_size", 36)
	_pill.add_theme_color_override("font_color", INK)
	_pill.add_theme_color_override("font_hover_color", INK)
	_pill.add_theme_color_override("font_pressed_color", INK)
	_style(_pill, GOLD)
	_pill.pressed.connect(func() -> void:
		EventBus.sfx_requested.emit("popup")
		expand())
	add_child(_pill)


func _style(b: Button, color: Color) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = color.darkened(0.12) if state.begins_with("pressed") or state == "hover_pressed" else color
		if state == "disabled":
			s.bg_color = Color("#C9CCD6")
		if state == "focus":
			s.bg_color = Color(0, 0, 0, 0)
		s.set_corner_radius_all(22)
		s.content_margin_left = 22
		s.content_margin_right = 22
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		s.border_width_bottom = 0 if state == "focus" else 6
		s.border_color = color.darkened(0.3)
		b.add_theme_stylebox_override(state, s)


# --- What can be bought ----------------------------------------------------------

## Rows to show: {key, kind ("unlock"/"station"), id, title, sub, cost, affordable}.
func items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if director:
		var first := true
		for e: Dictionary in director.offers():
			if director.has_fuel_pad(e):
				continue  # bought by standing on its circle by the rocket
			var cost := director.price_of(e)
			var ok := GameState.credits >= cost
			if ok or (first and _forced):
				out.append({"key": "unlock:" + str(e["id"]), "kind": "unlock", "id": str(e["id"]),
					"title": str(e.get("name", e["id"])), "sub": _unlock_sub(e), "cost": cost, "affordable": ok})
			first = false
	if not GameState.tutorial_done:
		return out
	var gate: String = BalanceDB.get_planet_value("station_upgrades_after", "")
	if not gate.is_empty() and not GameState.is_unlocked(gate):
		return out
	if _saving_for_unlock():
		return out
	var stations: Array[Dictionary] = []
	for st: Dictionary in BalanceDB.get_planet_value("stations", []):
		var id := str(st["id"])
		if not GameState.is_unlocked(id) or GameState.station_level(id) >= GameState.station_max_level():
			continue
		var cost := int(GameState.station_upgrade_quote(id, 1)["cost"])
		if cost > GameState.credits:
			continue
		var lv := GameState.station_level(id)
		var m := GameState.station_milestone_at(lv + 1)
		var sub := "Level up: Lv %d → %d" % [lv, lv + 1]
		if not m.is_empty():
			sub = "Lv %d → %d: %s!" % [lv, lv + 1, str(m.get("label", "bonus"))]
		stations.append({"key": "station:" + id, "kind": "station", "id": id,
			"title": str(st.get("name", id)), "sub": sub, "cost": cost, "affordable": true, "level": lv})
	stations.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["level"]) < int(b["level"]))
	out.append_array(stations.slice(0, MAX_STATION_ROWS))
	return out


## Saving mode: with at least half the price of the next unlock in hand,
## station levels step aside so a tap-happy player saves up for the new
## thing instead of spending every credit on levels.
const SAVE_FROM := 0.5


func _saving_for_unlock() -> bool:
	if director == null:
		return false
	var next: Dictionary = director.current_entry()
	if next.is_empty() or GameState.is_unlocked(str(next["id"])):
		return false
	var price: int = director.price_of(next)
	return GameState.credits < price and GameState.credits >= int(price * SAVE_FROM)


func _unlock_sub(e: Dictionary) -> String:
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


# --- Showing and hiding ------------------------------------------------------

func expand(forced: bool = false) -> void:
	_forced = forced or _forced
	_expanded = true
	_idle_t = 0.0
	_dirty = true
	_refresh()
	if not _panel.visible:
		_panel.visible = true
		_panel.pivot_offset = Vector2(_panel.size.x, _panel.size.y)
		_panel.scale = Vector2(0.6, 0.6)
		_panel.modulate.a = 0.0
		var tw := _panel.create_tween().set_parallel()
		tw.tween_property(_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_panel, "modulate:a", 1.0, 0.15)


func collapse() -> void:
	_expanded = false
	_forced = false
	_panel.visible = false
	_dirty = true


func is_expanded() -> bool:
	return _expanded


func _process(delta: float) -> void:
	_pop_cooldown = maxf(0.0, _pop_cooldown - delta)
	if _expanded:
		_idle_t += delta
		if _idle_t >= IDLE_COLLAPSE:
			collapse()
	if _dirty:
		_refresh()


func _refresh() -> void:
	_dirty = false
	var list := items()
	var now := {}
	var sig := ""
	for it in list:
		if it["affordable"]:
			now[it["key"]] = true
		sig += "%s|%d|%s;" % [it["key"], it["cost"], it["affordable"]]
	# Something newly affordable: pop open.
	var fresh := false
	for k in now:
		if not _known.has(k):
			fresh = true
	_known = now
	if fresh and not _expanded and _pop_cooldown <= 0.0 and _may_pop():
		_pop_cooldown = POP_COOLDOWN
		EventBus.sfx_requested.emit("popup")
		expand()
		return
	var count := now.size()
	visible = count > 0 or (_expanded and not list.is_empty())
	if _expanded and list.is_empty():
		collapse()
	_pill.visible = not _expanded and count > 0
	_pill.text = "Buy (%d)" % count if count > 1 else "Buy"
	if sig == _signature:
		return
	_signature = sig
	for c in _rows.get_children():
		c.queue_free()
	for it in list:
		_rows.add_child(_make_row(it))


## No surprise pop-ups during the tutorial, except at its "buy" step.
func _may_pop() -> bool:
	return GameState.tutorial_done or GameState.tutorial_step == "buy"


func _make_row(it: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	var t := Label.new()
	t.text = str(it["title"])
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", INK)
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.clip_text = true
	col.add_child(t)
	var s := Label.new()
	s.text = str(it["sub"])
	s.add_theme_font_size_override("font_size", 26)
	s.add_theme_color_override("font_color", MUTED)
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.clip_text = true
	col.add_child(s)
	row.add_child(col)
	var b := Button.new()
	b.name = "Buy_" + str(it["id"])
	b.text = MenuPanel.money(int(it["cost"]))
	b.custom_minimum_size = Vector2(190, 80)
	b.add_theme_font_size_override("font_size", 32)
	_style(b, RED if it["kind"] == "unlock" else Color("#2EC4B6"))
	b.disabled = not it["affordable"]
	var kind := str(it["kind"])
	var id := str(it["id"])
	b.pressed.connect(func() -> void: _buy(kind, id))
	row.add_child(b)
	return row


func _buy(kind: String, id: String) -> void:
	_idle_t = 0.0
	var ok := false
	if kind == "unlock" and director:
		ok = director.buy(id)
	elif kind == "station":
		ok = GameState.buy_station_levels(id, 1) > 0
		if ok:
			EventBus.sfx_requested.emit("coin")
	if not ok:
		EventBus.sfx_requested.emit("sad")
	_dirty = true
