extends Node
## Captain Gear: collectible items in three slots (Tool, Outfit, Gadget),
## each with a rarity and one effect (income, tips, cooking speed, move
## speed, carry, offline earnings, robot speed, VIP chance). Items come from
## Gear Crates bought with Star Gems (or from the daily Mystery Crate).
## Duplicates level an item up. Gear is never reset, not even by a Franchise
## reset. Config: global.json "gear". State: GameState.gear (item id ->
## {"level", "copies"}) and GameState.gear_equipped (slot -> item id).

signal changed
signal crate_opened(result: Dictionary)


func _cfg() -> Dictionary:
	return BalanceDB.get_global("gear", {})


func items() -> Array:
	return _cfg().get("items", [])


func item(id: String) -> Dictionary:
	for it: Dictionary in items():
		if it["id"] == id:
			return it
	return {}


func slots() -> Array:
	return _cfg().get("slots", [])


func crates() -> Array:
	return _cfg().get("crates", [])


func crate(id: String) -> Dictionary:
	for c: Dictionary in crates():
		if c["id"] == id:
			return c
	return {}


func rarity(id: String) -> Dictionary:
	for r: Dictionary in _cfg().get("rarities", []):
		if r["id"] == id:
			return r
	return {}


func rarity_color(rarity_id: String) -> Color:
	return Color(str(rarity(rarity_id).get("color", "#FFFFFF")))


func owns(id: String) -> bool:
	return GameState.gear.has(id)


func level(id: String) -> int:
	return int(GameState.gear.get(id, {}).get("level", 0))


func copies(id: String) -> int:
	return int(GameState.gear.get(id, {}).get("copies", 0))


func max_level() -> int:
	return int(_cfg().get("max_level", 10))


## Spare copies needed to go from `lvl` to `lvl + 1` (-1 at max level).
func copies_needed(id: String) -> int:
	var lvl := level(id)
	var table: Array = _cfg().get("copies_to_level", [])
	if lvl <= 0 or lvl >= max_level() or lvl - 1 >= table.size():
		return -1
	return int(table[lvl - 1])


func can_level_up(id: String) -> bool:
	var need := copies_needed(id)
	return need > 0 and copies(id) >= need


func level_up(id: String) -> bool:
	if not can_level_up(id):
		return false
	var st: Dictionary = GameState.gear[id]
	st["copies"] = copies(id) - copies_needed(id)
	st["level"] = level(id) + 1
	_changed()
	return true


## An item's effect value at a level (carry grows in whole items).
func value_at(id: String, lvl: int) -> float:
	var it := item(id)
	var base := float(it.get("value", 0.0))
	if lvl <= 0:
		return 0.0
	if it.get("effect") == "carry":
		return floorf(base + (lvl - 1) / 4.0)
	return base * (1.0 + float(_cfg().get("level_growth", 0.25)) * (lvl - 1))


func effect_text(id: String, lvl: int) -> String:
	var it := item(id)
	var v := value_at(id, maxi(lvl, 1))
	var pct := roundi(v * 100.0)
	match str(it.get("effect", "")):
		"income":
			return "+%d%% income" % pct
		"tips":
			return "+%d%% tips" % pct
		"cook_speed":
			return "+%d%% cooking speed" % pct
		"move_speed":
			return "+%d%% move speed" % pct
		"carry":
			return "+%d carry" % roundi(v)
		"offline":
			return "+%d%% offline earnings" % pct
		"robot_speed":
			return "+%d%% robot speed" % pct
		"vip_chance":
			return "+%d%% more VIPs" % pct
	return ""


func equipped(slot: String) -> String:
	return str(GameState.gear_equipped.get(slot, ""))


func is_equipped(id: String) -> bool:
	return equipped(str(item(id).get("slot", ""))) == id


func equip(id: String) -> bool:
	if not owns(id):
		return false
	GameState.gear_equipped[str(item(id)["slot"])] = id
	_changed()
	return true


func unequip(slot: String) -> void:
	if GameState.gear_equipped.erase(slot):
		_changed()


## Total bonus from equipped gear with this effect (0.0 when none).
func bonus(effect: String) -> float:
	var total := 0.0
	for slot in GameState.gear_equipped:
		var id := str(GameState.gear_equipped[slot])
		if item(id).get("effect") == effect:
			total += value_at(id, level(id))
	return total


# --- Crates --------------------------------------------------------------------

## Buys and opens a crate with gems. Returns the result ({} if unaffordable).
func buy_crate(crate_id: String) -> Dictionary:
	var c := crate(crate_id)
	if c.is_empty() or not GameState.try_spend_gems(int(c.get("gems", 0))):
		return {}
	Analytics.log_event("gear_crate", {"crate": crate_id})
	return open_crate(crate_id)


## Opens a crate (already paid for): picks a rarity by the crate's odds,
## then an item of that rarity. Returns {"item", "new", "level", "copies"}.
func open_crate(crate_id: String) -> Dictionary:
	var odds: Dictionary = crate(crate_id).get("odds", {"common": 1})
	var total := 0.0
	for r in odds:
		total += float(odds[r])
	var pick := randf() * total
	var chosen_rarity := str(odds.keys().back())
	for r in odds:
		pick -= float(odds[r])
		if pick <= 0.0:
			chosen_rarity = str(r)
			break
	var pool: Array = items().filter(func(it: Dictionary) -> bool: return it["rarity"] == chosen_rarity)
	if pool.is_empty():
		pool = items()
	var it: Dictionary = pool.pick_random()
	return grant(it["id"])


## Adds one copy of an item: a new item starts at Lv 1 (and is equipped if
## its slot is empty); a duplicate becomes a spare copy for levelling up.
func grant(id: String) -> Dictionary:
	var is_new := not owns(id)
	if is_new:
		GameState.gear[id] = {"level": 1, "copies": 0}
		if equipped(str(item(id)["slot"])).is_empty():
			GameState.gear_equipped[str(item(id)["slot"])] = id
	else:
		GameState.gear[id]["copies"] = copies(id) + 1
	var result := {"item": id, "new": is_new, "level": level(id), "copies": copies(id)}
	_changed()
	crate_opened.emit(result)
	return result


## True if any owned item can level up (Upgrades badge).
func any_level_up() -> bool:
	for id in GameState.gear:
		if can_level_up(str(id)):
			return true
	return false


func _changed() -> void:
	changed.emit()
	EventBus.boost_changed.emit()  # robots and the captain re-read their stats
	SaveManager.queue_save()
