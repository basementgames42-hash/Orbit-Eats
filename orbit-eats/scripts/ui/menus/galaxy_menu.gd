class_name GalaxyMenu
extends MenuPanel
## Galaxy Map: every planet in travel order. Visited planets can be flown to
## (no cutscene), the current one is marked, and future ones stay locked
## until reached by rocket.


func _build() -> void:
	for id in BalanceDB.planet_ids():
		var info := BalanceDB.planet_info(id)
		var card := make_card()
		var row := HBoxContainer.new()
		card.add_child(row)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var visited := GameState.has_visited(id)
		col.add_child(make_label(str(info.get("name", id)) if visited else "???", &"TitleLabel"))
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
