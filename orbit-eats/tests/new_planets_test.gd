extends Node
## Headless test: planets 5-14. Planets 5-8 (Coral Cove, Dune Diner, Volt
## Vista, Fungi Grove) are hand-built with their own layouts and twists
## (tides, sandstorms, power outages, foraging): see _handmade_twist().
## Planets 9-14 are hand-built too (conveyors, jelly pads, frogs, prism
## beams, meteors, wormholes). For each:
## the scene loads and bakes its navmesh, its lane twist (ZoneFloor +
## ZoneTwist) is active and does its effect, stations/foods/aliens use their
## toy models, customers come in and order, every unlock can be bought, the
## planet completes, and the rocket points at the next planet. Also checks
## Magma Market now leads on to Coral Cove.
## Run: godot --headless --path . res://tests/new_planets_test.tscn
## (add "-- --planets=coral,dune" to check only those)

const HANDMADE := {"coral": "tides", "dune": "sandstorm", "volt": "power_outage", "fungi": "foraging",
	"gear": "conveyors", "candy": "jelly_pads", "bayou": "frogs", "prism": "prism", "nebula": "meteors", "horizon": "wormholes"}
const IDS := ["coral", "dune", "volt", "fungi", "gear", "candy", "bayou", "prism", "nebula", "horizon"]

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok: ", msg)
	else:
		failures += 1
		print("FAIL: ", msg)


func _ready() -> void:
	SaveManager.enabled = false
	await _run()
	print("NEW PLANETS TEST ", "PASSED" if failures == 0 else "FAILED (%d)" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _run() -> void:
	var ids := BalanceDB.planet_ids()
	check(ids.size() == 14, "14 planets in the travel order")
	check(str(BalanceDB.planet_config("lava").get("next_planet", "")) == "coral", "Magma Market leads on to Coral Cove")
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--planets="):
			only = a.trim_prefix("--planets=").split(",")
	for i in IDS.size():
		if only.is_empty() or IDS[i] in only:
			await _planet(IDS[i], IDS[i + 1] if i + 1 < IDS.size() else "")


func _planet(id: String, next: String) -> void:
	GameState.reset()
	GameState.title_seen = true
	GameState.tutorial_done = true
	GameState.switch_planet(id)
	GameState.intros_seen[id] = true
	var cfg := BalanceDB.planet_config(id)
	var twist := str(cfg["twists"]["new"])
	var handmade := HANDMADE.has(id)
	if handmade:
		check(twist == HANDMADE[id] and TwistManager.modules.has(twist) and not (TwistManager.modules[twist] is ZoneTwist),
			"%s: its own %s twist is active" % [id, twist])
	else:
		check(TwistManager.modules.get(twist) is ZoneTwist, "%s: the %s twist is active" % [id, twist])
	var scene: Node3D = (load("res://scenes/planets/%s.tscn" % id) as PackedScene).instantiate()
	add_child(scene)
	await get_tree().process_frame
	var hud: HUD = scene.find_child("HUD", true, false)
	for m in hud._menus:
		m.close()
	get_tree().paused = false
	var nav := scene.get_node("Navigation") as NavBaker
	for k in 120:
		if nav.is_baked:
			break
		await get_tree().process_frame
	check(nav.is_baked, "%s: navmesh bakes" % id)
	var zone := scene.find_child("Zones", true, false) as ZoneFloor
	if handmade:
		check(zone == null and scene.get_node_or_null("Theme") is PlanetTheme, "%s: its own theme, no lane floor" % id)
	else:
		check(zone != null and zone.lanes.size() == 4, "%s: four twist lanes" % id)
	# Stations use their toy models.
	var toy_ok := true
	for s in get_tree().get_nodes_in_group("stations"):
		var sid := str(s.get("station_id"))
		if ToyBuilder.look("station", sid).is_empty():
			toy_ok = false
	check(toy_ok and get_tree().get_nodes_in_group("stations").size() == 5, "%s: five stations with toy models" % id)
	# Every dish and alien has its own model, not the plain stand-in.
	var stand_ins: Array[String] = []
	for p: Dictionary in cfg["products"]:
		var food := ModelFactory.food(str(p["id"]))
		if _faces(food) < 200:
			stand_ins.append(str(p["id"]))
		food.free()
	for c: Dictionary in cfg["customers"]:
		var alien := ModelFactory.species(str(c["id"]))
		if _faces(alien) < 600:
			stand_ins.append(str(c["id"]))
		alien.free()
	check(stand_ins.is_empty(), "%s: every dish and alien has its own model %s" % [id, stand_ins])
	# Customers come in and order.
	Engine.time_scale = 4.0
	var spawner := scene.get_node("CustomerSpawner")
	var got := false
	for k in 400:
		await get_tree().process_frame
		for c in spawner.get_children():
			if c is Customer and not (c as Customer).order.is_empty():
				got = true
		if got:
			break
	Engine.time_scale = 1.0
	check(got, "%s: customers arrive and order" % id)
	var cap := scene.get_node("Captain") as Captain
	if handmade:
		await _handmade_twist(id, scene, cap)
		await _finish(id, next, scene, hud, null)
		return
	# The lane effect on the captain while a lane is active.
	var lane_cell: Vector2i = zone.lanes[0]["cells"][3]
	cap.global_position = zone.cell_center(lane_cell)
	var waited := 0
	while not zone.is_hot(cap.global_position) and waited < 1200:
		zone._t += 0.05
		waited += 1
	check(zone.is_hot(cap.global_position), "%s: a lane becomes active" % id)
	var mod: ZoneTwist = TwistManager.modules[twist]
	var v := mod.modify_velocity(cap, Vector3(cap.move_speed, 0, 0), Vector3(cap.move_speed, 0, 0), 0.016)
	var plain := Vector3(cap.move_speed, 0, 0)
	match str(cfg[twist]["effect"]):
		"slow":
			check(v.length() < plain.length() * 0.6, "%s: active lanes slow the captain" % id)
		"push":
			check(mod.push_velocity(cap).length() > 0.5, "%s: active lanes push the captain" % id)
		"boost":
			check(v.length() > plain.length() * 1.3, "%s: active lanes speed the captain up" % id)
		"stun", "stick", "bounce":
			check(v == Vector3.ZERO, "%s: active lanes stop the captain" % id)
	await _finish(id, next, scene, hud, zone)


func _finish(id: String, next: String, scene: Node3D, hud: HUD, zone: ZoneFloor) -> void:
	# Buy everything (debug path) → the planet completes.
	for k in 40:
		if GameState.planet_complete:
			break
		EventBus.debug_unlock_next_requested.emit()
		await get_tree().process_frame
	check(GameState.planet_complete, "%s: every unlock can be bought and the planet completes" % id)
	if zone:
		var covered := 0
		for li in zone.lanes.size():
			if zone.is_piped(li):
				covered += 1
		check(covered == 4, "%s: all four lanes covered by the end" % id)
	else:
		_check_upgrades_done(id, scene)
	check(Rocket.next_planet() == next, "%s: the rocket heads to %s" % [id, next if next != "" else "(nothing yet)"])
	check(hud.get_node("%LaunchButton").visible == (next != ""), "%s: launch button %s" % [id, "shows" if next != "" else "stays hidden"])
	scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


# --- Planets 5-8: their own twists ---------------------------------------------

func _handmade_twist(id: String, scene: Node3D, cap: Captain) -> void:
	var plain := Vector3(cap.move_speed, 0, 0)
	match id:
		"coral":
			var tide := scene.get_node("Tide") as TideWater
			tide.force_phase(TideWater.Phase.HIGH)
			cap.global_position = Vector3(-3.4, 0, -2.4)
			check(tide.is_flooded(cap.global_position), "coral: high tide floods the sand")
			var v: Vector3 = TwistManager.modules["tides"].modify_velocity(cap, plain, plain, 0.016)
			check(v.length() < plain.length() * 0.6, "coral: the captain wades slowly at high tide")
			check(not tide.is_flooded(Vector3(0, 0, -4.6)), "coral: the boardwalks stay dry")
			tide.force_phase(TideWater.Phase.LOW)
			check(not tide.is_flooded(cap.global_position), "coral: low tide drains it")
			check(tide.pearls_left() > 0, "coral: low tide leaves pearls")
			var before := GameState.credits
			tide.collect(tide.pearl_nodes()[0])
			check(GameState.credits == before + tide.pearl_value(), "coral: a pearl is worth credits")
		"dune":
			var storm := scene.get_node("Sandstorm") as Sandstorm
			storm.force_phase(Sandstorm.Phase.STORM)
			check(storm.is_storming() and storm.push_velocity().length() > 1.0, "dune: a storm blows")
			var v: Vector3 = TwistManager.modules["sandstorm"].push_velocity(cap)
			check(v.length() > 1.0 and v.length() < cap.move_speed, "dune: the wind shoves the captain, but not faster than they walk")
			var st := _first_station()
			cap.global_position = Vector3(0, 0, 6)
			for k in 20:
				storm._update_stations(0.5)
			check(storm.is_buried(st.station_id) and st.twist_rate == 0.0, "dune: an exposed station gets buried and stops")
			storm.force_phase(Sandstorm.Phase.CALM)
			cap.global_position = (st.get_node("PickupZone") as Node3D).global_position
			for k in 20:
				storm._update_stations(0.1)
			check(not storm.is_buried(st.station_id) and st.twist_rate == 1.0, "dune: standing at it digs it out")
		"volt":
			var grid := scene.get_node("PowerGrid") as PowerGrid
			check(grid.breaker_count() == 1, "volt: one breaker to start")
			cap.global_position = Vector3(0, 0, 6)
			grid.force_phase(PowerGrid.Phase.OUT)
			await get_tree().process_frame
			var st := _first_station()
			check(grid.is_out() and st.twist_rate == 0.0, "volt: a blackout stops the stations")
			cap.global_position = grid.breaker_positions()[0] + Vector3(0, 0, 0.6)
			for k in 120:
				if not grid.is_out():
					break
				await get_tree().process_frame
			check(not grid.is_out(), "volt: standing at the breaker switches the power back on")
			await get_tree().process_frame
			check(st.twist_rate == 1.0, "volt: the stations cook again")
		"fungi":
			var grove := scene.get_node("ForageGrove") as ForageGrove
			var tr := grove.sprout()
			check(tr != null, "fungi: a truffle sprouts")
			tr.set_meta("age", 1.0)
			cap.global_position = tr.global_position
			await get_tree().process_frame
			check(grove.is_carrying(), "fungi: walking over it picks it up")
			var st := _first_station()
			cap.global_position = (st.get_node("PickupZone") as Node3D).global_position
			await get_tree().process_frame
			await get_tree().process_frame
			check(grove.is_boosted(st.station_id) and st.twist_rate > 2.0, "fungi: feeding it to a station boosts it")
		"gear":
			var loop := scene.get_node("ConveyorLoop") as ConveyorLoop
			var spot := Vector3(0, 0, -1.8 + 2.7)  # bottom run of the belt
			check(loop.on_belt(spot) and loop.belt_velocity(spot).length() > 1.0, "gear: the belt moves you along")
			cap.global_position = spot
			check(TwistManager.modules["conveyors"].push_velocity(cap).length() > 1.0, "gear: riding the belt carries the captain")
			var before := loop.belt_velocity(spot)
			loop.reverse()
			check(loop.belt_velocity(spot).is_equal_approx(-before), "gear: a jam runs the belt backwards")
			check(not loop.on_belt(Vector3(0, 0, 6)), "gear: the dining room is off the belt")
		"candy":
			var river := scene.get_node("JellyRiver") as JellyRiver
			check(river.built_pairs() == 1, "candy: one pair of jelly pads to start")
			check(river.in_river(Vector3(0, 0, -1.7)) and not river.in_river(Vector3(0, 0, 3)), "candy: the river runs across the middle")
			var pads := river.pad_positions()
			cap.global_position = pads[0]
			river.launch(0)
			check(cap.jumping, "candy: a jelly pad flings you over the river")
			for k in 90:
				if not cap.jumping:
					break
				await get_tree().process_frame
			check(cap.global_position.distance_to(pads[1]) < 0.8, "candy: you land on the far pad")
		"bayou":
			var pond := scene.get_node("FrogPond") as FrogPond
			var st := _first_station()
			for k in 3:
				st.give_back_item()
			cap.global_position = Vector3(8, 0, 6)
			var frog := pond.spawn_frog()
			check(frog != null and pond.frog_count() == 1, "bayou: a frog hops out for food")
			var fr: Dictionary = pond._frogs[0]
			st = fr["station"]
			for k in 900:
				if not str(fr["food"]).is_empty() or not is_instance_valid(frog):
					break
				await get_tree().process_frame
			check(not str(fr["food"]).is_empty(), "bayou: the frog steals food from a station")
			var stolen := st.pile_count()
			if is_instance_valid(frog):
				cap.global_position = frog.global_position
			await get_tree().process_frame
			await get_tree().process_frame
			check(pond.frog_count() == 0 and st.pile_count() >= stolen, "bayou: bumping the frog gets the food back")
		"prism":
			var beams := scene.get_node("PrismBeams") as PrismBeams
			check(beams.beam_count() == 1, "prism: one beam to start")
			var a: float = beams.beam_angles()[0]
			check(beams.in_beam(Vector3(cos(a) * 5.0, 0, -2.2 + sin(a) * 5.0)), "prism: the beam sweeps the floor")
			var item := ModelFactory.food(str(BalanceDB.get_planet_value("products", [])[0]["id"]))
			var fi := FoodItem.new()
			fi.product_id = str(BalanceDB.get_planet_value("products", [])[0]["id"])
			add_child(fi)
			check(beams.sparkle_items([fi]) == 1 and fi.serve_state().get("sparkle", false), "prism: food caught in a beam sparkles")
			var m: float = TwistManager.modules["prism"].serve_multiplier(fi.product_id, fi.serve_state())
			check(is_equal_approx(m, 1.5), "prism: sparkly food sells for 50% more")
			item.free()
			fi.queue_free()
		"nebula":
			var sh := scene.get_node("MeteorStorm") as MeteorStorm
			cap.global_position = Vector3(6, 0, 4)
			var before := GameState.credits
			sh.drop_meteor(Vector3(6, 0, 4))
			check(sh.incoming_count() == 1, "nebula: a meteor warns before it lands")
			for k in 200:
				if sh.incoming_count() == 0:
					break
				await get_tree().process_frame
			check(sh.stunned_left > 0.0, "nebula: a meteor hit stuns the captain")
			var v: Vector3 = TwistManager.modules["meteors"].modify_velocity(cap, plain, plain, 0.016)
			check(v == Vector3.ZERO, "nebula: a stunned captain can't move")
			await get_tree().process_frame
			check(GameState.credits > before, "nebula: the meteor leaves stardust worth credits")
		"horizon":
			var wh := scene.get_node("Wormholes") as Wormholes
			check(wh.open_count() == 2 and wh.partner_of(0) == 1, "horizon: two linked wormholes to start")
			cap.global_position = wh.portal_position(0)
			wh.teleport(0)
			check(cap.global_position.distance_to(wh.portal_position(1)) < 1.5, "horizon: stepping in pops you out of its partner")


func _first_station() -> Station:
	for s in get_tree().get_nodes_in_group("stations"):
		if s is Station and (s as Station)._active:
			return s
	return null


func _check_upgrades_done(id: String, scene: Node3D) -> void:
	match id:
		"coral":
			var tide := scene.get_node("Tide") as TideWater
			check(tide.built_walks() == (BalanceDB.get_planet_value("tides", {})["boardwalks"] as Array).size(), "coral: every boardwalk built by the end")
		"dune":
			var storm := scene.get_node("Sandstorm") as Sandstorm
			check(storm.awned_count() == 5 and storm.has_windbreak(), "dune: every station has an awning and the windbreak is up")
		"volt":
			var grid := scene.get_node("PowerGrid") as PowerGrid
			check(grid.breaker_count() == 2 and grid.outage_rate() > 0.0 and grid.restore_time() < 10.0, "volt: every grid upgrade is in")
		"fungi":
			var grove := scene.get_node("ForageGrove") as ForageGrove
			check(grove.built_beds() == 11 and grove.max_truffles() == 5, "fungi: every spore bed is planted")
		"gear":
			var loop := scene.get_node("ConveyorLoop") as ConveyorLoop
			check(loop.has_lever() and loop.hatch_open() and not loop.jams(), "gear: every belt upgrade is in")
		"candy":
			check((scene.get_node("JellyRiver") as JellyRiver).built_pairs() == 5, "candy: every jelly pad is built")
		"bayou":
			check((scene.get_node("FrogPond") as FrogPond).net_count() == 5, "bayou: every station has a frog net")
		"prism":
			var beams := scene.get_node("PrismBeams") as PrismBeams
			check(beams.beam_count() == 3 and beams.beam_width() > 0.25, "prism: three wide beams by the end")
		"nebula":
			var sh := scene.get_node("MeteorStorm") as MeteorStorm
			check(sh.dome_count() == 3 and sh.warn_time() > 2.0, "nebula: every shield and the radar are up")
		"horizon":
			var wh := scene.get_node("Wormholes") as Wormholes
			check(wh.open_count() == 8 and wh.stable(), "horizon: every wormhole open and stabilised")


func _faces(root: Node) -> int:
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			n += maxi(mi.mesh.surface_get_array_index_len(s), mi.mesh.surface_get_array_len(s)) / 3
	return n
