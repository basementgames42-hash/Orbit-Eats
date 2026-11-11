class_name GalaxyMenu
extends MenuPanel
## Galaxy Map: every planet in travel order. Visited planets can be flown to
## (no cutscene), the current one is marked, and future ones stay locked
## until reached by rocket.


func _build() -> void:
	if GameState.franchise_unlocked:
		var fc := make_card()
		var frow := HBoxContainer.new()
		fc.add_child(frow)
		var fcol := VBoxContainer.new()
		fcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fcol.add_child(make_label("Galactic Franchise", &"TitleLabel"))
		var pending := GameState.pending_star_tokens()
		var line := "★ %d Star Tokens" % GameState.star_tokens
		if pending > 0:
			line += "   ·   franchise now for +★ %d" % pending
		fcol.add_child(make_label(line, &"MutedLabel", true))
		frow.add_child(fcol)
		var open := Button.new()
		open.name = "OpenFranchise"
		open.text = "Open"
		open.custom_minimum_size = Vector2(200, 100)
		open.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		open.pressed.connect(func() -> void: EventBus.franchise_menu_requested.emit())
		frow.add_child(open)
		content.add_child(fc)
	for id in BalanceDB.planet_ids():
		var info := BalanceDB.planet_info(id)
		var card := make_card()
		var row := HBoxContainer.new()
		card.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var visited := GameState.has_visited(id)
		var known := visited or GameState.planets_reached.has(id)
		col.add_child(make_label(str(info.get("name", id)) if known else "???", &"TitleLabel"))
		var status := ""
		if id == GameState.current_planet:
			status = "You are here"
		elif visited:
			var done := bool(GameState.planets.get(id, {}).get("complete", false))
			status = "Rocket fueled" if done else "Still earning while you're away"
		elif not bool(info.get("available", false)):
			status = "Coming in a future update"
		else:
			status = "Fuel the rocket to fly here"
		col.add_child(make_label(status, &"MutedLabel", true))
		row.add_child(col)
		if visited and id != GameState.current_planet:
			var go := Button.new()
			go.name = "Travel_" + id
			go.text = "Fly"
			go.custom_minimum_size = Vector2(200, 100)
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			go.pressed.connect(func() -> void:
				close()
				Travel.begin(get_tree(), id))
			row.add_child(go)
		content.add_child(card)
