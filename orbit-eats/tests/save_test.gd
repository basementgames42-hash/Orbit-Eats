extends Node
## Headless test for milestone 4: save/load round trip, backup recovery,
## checksum rejection, offline earnings and persisted cash piles.
## Uses user://test_save.json, never the player's real save.
## Run: godot --headless --path . res://tests/save_test.tscn

const MOON := preload("res://scenes/planets/moon.tscn")

var failures: Array[String] = []


func _ready() -> void:
	GameState.intros_seen["moon"] = true  # skip the planet intro card
	GameState.title_seen = true
	GameState.tutorial_done = true
	SaveManager.save_path = "user://test_save.json"
	SaveManager.enabled = true
	SaveManager.reset_save()
	await _run()
	SaveManager.reset_save()
	SaveManager.enabled = false
	if failures.is_empty():
		print("SAVE TEST PASSED")
		get_tree().quit(0)
	else:
		for f in failures:
			print("FAIL: ", f)
		print("SAVE TEST FAILED")
		get_tree().quit(1)


func check(cond: bool, what: String) -> void:
	print(("ok: " if cond else "FAIL: ") + what)
	if not cond:
		failures.append(what)


func _normalised() -> Dictionary:
	return JSON.parse_string(JSON.stringify(GameState.to_dict(), "", true, true))


func _set_saved_at(path: String, unix: int) -> void:
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	payload["saved_at"] = unix
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(payload, "\t", false, true))
	f.close()


func _run() -> void:
	var now := int(Time.get_unix_time_from_system())

	# --- Round trip ---
	GameState.add_credits(1234)
	GameState.unlock_entry({"id": "soda", "cost": 150})
	GameState.unlock_entry({"id": "tables_1", "cost": 1000, "grants": ["table_1", "table_2"]})
	GameState.pad_paid["waiter_bot"] = 300
	GameState.upgrade_station("grill")
	GameState.upgrade_robot("waiter_bot")
	GameState.discover_recipe("moon_meal")
	GameState.mark_served("blorp")
	GameState.avg_income_per_min = 100.0
	var before := _normalised()
	check(SaveManager.save_game(), "save_game() succeeds")
	check(FileAccess.file_exists("user://test_save.json"), "save file written")
	GameState.reset()
	check(GameState.credits == 0, "state reset before load")
	SaveManager.pending_offline = 0
	check(SaveManager.load_game(), "load_game() succeeds")
	check(_normalised() == before, "every saved field round-trips")
	check(GameState.is_unlocked("table_2") and GameState.station_level("grill") == 2 \
		and GameState.robot_level("waiter_bot") == 1 and GameState.pad_paid.get("waiter_bot") == 300,
		"unlocks, tiers, robot levels and partial pad payments restored")
	check(SaveManager.pending_offline == 0, "no offline payout right after saving")

	# --- Offline earnings (3 h away, capped at 2 h) ---
	_set_saved_at(SaveManager.save_path, now - 3 * 3600)
	SaveManager.pending_offline = 0
	SaveManager.load_game()
	var expected := floori(100.0 * 0.3 * 120.0)
	check(SaveManager.pending_offline == expected, "3h away pays 30%% of income for the 2h cap (%d == %d)" % [SaveManager.pending_offline, expected])
	var credits_before := GameState.credits
	SaveManager.collect_offline(1)
	check(GameState.credits == credits_before + expected and SaveManager.pending_offline == 0, "collect adds the credits once")

	# --- Under the 2 minute threshold ---
	_set_saved_at(SaveManager.save_path, now - 60)
	SaveManager.load_game()
	check(SaveManager.pending_offline == 0, "1 minute away shows no popup")

	# --- Clock moved backwards ---
	_set_saved_at(SaveManager.save_path, now + 3600)
	SaveManager.load_game()
	check(SaveManager.pending_offline == 0, "future timestamp pays nothing")

	# --- Backup recovery ---
	GameState.credits = 5000
	SaveManager.save_game()          # good save A
	GameState.credits = 7000
	SaveManager.save_game()          # good save B, A becomes the backup
	var f := FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	f.store_string("{ corrupted")
	f.close()
	GameState.reset()
	check(SaveManager.load_game() and GameState.credits == 5000, "corrupted main save falls back to the backup")

	# --- Checksum rejects a hand-edited save ---
	GameState.credits = 7000
	SaveManager.save_game()          # main = 7000, backup = 5000
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.save_path))
	payload["data"]["credits"] = 999999
	f = FileAccess.open(SaveManager.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(payload, "\t", false, true))
	f.close()
	GameState.reset()
	SaveManager.load_game()
	check(GameState.credits == 5000, "tampered save is rejected (backup used)")

	# --- Uncollected cash piles persist ---
	SaveManager.reset_save()
	var moon: Node3D = MOON.instantiate()
	add_child(moon)
	await get_tree().process_frame
	var pile: CashPile = moon.get_node("Counter/CashPile")
	pile.add(42)
	SaveManager.save_game()
	moon.queue_free()
	await get_tree().process_frame
	GameState.reset()
	SaveManager.load_game()
	moon = MOON.instantiate()
	add_child(moon)
	await get_tree().process_frame
	pile = moon.get_node("Counter/CashPile")
	check(pile.total == 42, "counter cash pile restored after reload (%d)" % pile.total)
	moon.queue_free()

	# --- Fresh install when nothing is on disk ---
	SaveManager.reset_save()
	check(not SaveManager.load_game() and GameState.credits == 0, "no save on disk starts a fresh game")
