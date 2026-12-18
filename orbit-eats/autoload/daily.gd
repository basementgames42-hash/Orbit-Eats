extends Node
## Daily retention hooks (global.json "daily"):
##  - 3 daily quests ("Serve 12 Zippers", "Buy 3 upgrades"...), picked from
##    templates that fit the current planet, with Credit rewards scaled to
##    the current income; finishing all three earns a Mystery Crate roll.
##  - A 7-day login track: one reward per day in an escalating cycle.
##    Missing a day doesn't reset it, the next login just continues.
##  - The daily Mystery Crate: one free roll a day, one extra roll for a
##    rewarded ad, plus any bonus rolls.
## Days start at local midnight. State lives in GameState.daily.

signal changed

## Debug menu: skip ahead to later days (not saved).
var debug_day_offset: int = 0


func _ready() -> void:
	EventBus.customer_served.connect(_on_customer_served)
	EventBus.twist_success.connect(func(id: String) -> void:
		if id == "hot_food":
			_count("toasty", 1))
	for sig: Signal in [EventBus.captain_upgraded, EventBus.robot_upgraded, EventBus.station_upgraded]:
		sig.connect(func(_a: Variant, _b: Variant) -> void: _count("upgrade", 1))
	EventBus.rush_changed.connect(func(active: bool) -> void:
		if not active:
			_count("rush", 1))


func _cfg() -> Dictionary:
	return BalanceDB.get_global("daily", {})


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _utc_offset() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60


## Local calendar day number.
func day_index() -> int:
	return floori(float(_now() + _utc_offset()) / 86400.0) + debug_day_offset


func seconds_to_reset() -> int:
	var local := _now() + _utc_offset()
	return 86400 - posmod(local, 86400)


## Today's state, rolled over to a fresh day when needed.
func state() -> Dictionary:
	var d := GameState.daily
	var today := day_index()
	if int(d.get("day", -1)) != today:
		d["day"] = today
		d["quests"] = _make_quests(today)
		d["bonus_claimed"] = false
		d["crate_free_used"] = false
		d["crate_ad_used"] = false
		# Bonus rolls are for today only: unused ones don't carry over.
		d["crate_bonus"] = 0
		d["crate_bonus_earned"] = 0
		d["login_index"] = int(d.get("login_index", 0))
		d["login_last_day"] = int(d.get("login_last_day", -1))
		GameState.daily = d
	if int(d.get("crate_bonus", 0)) > MAX_BONUS_ROLLS:  # older saves stacked them up
		d["crate_bonus"] = MAX_BONUS_ROLLS
	return d


# --- Rewards -------------------------------------------------------------------

## Credit reward floor for the current planet (grows ×4 per planet).
func _min_reward() -> float:
	var idx := maxi(0, BalanceDB.planet_ids().find(GameState.current_planet))
	return float(_cfg().get("min_reward_base", 100)) * pow(float(_cfg().get("min_reward_growth", 4.0)), idx)


## Credits worth `minutes` of the current income (at least the floor × minutes / 5).
func credits_for(minutes: float) -> int:
	return roundi(maxf(GameState.avg_income_per_min * minutes, _min_reward() * minutes / 5.0))


func reward_text(r: Dictionary) -> String:
	var t := ""
	match str(r.get("type", "")):
		"credits":
			t = MenuPanel.money(credits_for(float(r.get("minutes", 5))))
		"boost":
			t = "×2 earnings boost"
		"staff_boost":
			t = "Robot speed boost"
		"gems":
			return "%d Star Gems" % int(r.get("amount", 0))
		"gear_crate":
			t = "a Gear Crate"
		"star_token":
			t = "★ %d Star Token" % int(r.get("amount", 1))
			if int(r.get("crate", 0)) > 0:
				t += " + Mystery Crate roll"
	# Any reward can carry bonus gems on top.
	if int(r.get("gems", 0)) > 0:
		t += " + %d Star Gems" % int(r["gems"])
	return t


## A few words for the small login-track cells ("₡200", "×2 boost",
## "★1 + crate + 20 gems").
func reward_short(r: Dictionary) -> String:
	var t := ""
	match str(r.get("type", "")):
		"credits":
			t = MenuPanel.money(credits_for(float(r.get("minutes", 5))))
		"boost":
			t = "×2 boost"
		"staff_boost":
			t = "Robot boost"
		"gems":
			return "%d gems" % int(r.get("amount", 0))
		"gear_crate":
			t = "Gear crate"
		"star_token":
			t = "★%d" % int(r.get("amount", 1))
			if int(r.get("crate", 0)) > 0:
				t += " + crate"
	if int(r.get("gems", 0)) > 0:
		t += " + %d gems" % int(r["gems"])
	return t


## Applies a reward and returns what was given, for a toast.
func grant(r: Dictionary) -> String:
	var text := reward_text(r)
	match str(r.get("type", "")):
		"credits":
			GameState.add_credits(credits_for(float(r.get("minutes", 5))))
		"boost":
			Economy.start_boost()
		"staff_boost":
			Economy.start_staff_boost()
		"gems":
			GameState.add_gems(int(r.get("amount", 0)))
		"gear_crate":
			var got := Gear.open_crate("gear_crate")
			text = "a Gear Crate: %s%s" % [Gear.item(got["item"]).get("name", ""), " (new!)" if got["new"] else ""]
		"star_token":
			GameState.add_star_tokens(int(r.get("amount", 1)))
			add_bonus_rolls(int(r.get("crate", 0)))
	if str(r.get("type", "")) != "gems":
		GameState.add_gems(int(r.get("gems", 0)))
	return text


# --- Quests --------------------------------------------------------------------

func _species_available() -> Array:
	var out: Array = []
	for sp: Dictionary in BalanceDB.get_all_species():
		var gate: Variant = sp.get("unlock_after")
		if gate == null or GameState.is_unlocked(str(gate)):
			out.append(sp)
	return out


func _make_quests(seed_day: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [seed_day, GameState.current_planet])
	var pool: Array = []
	var species := _species_available()
	var has_vip := species.any(func(sp: Dictionary) -> bool: return sp.has("ad_tip_multiplier"))
	for q: Dictionary in _cfg().get("quests", []):
		match str(q.get("needs", "")):
			"vip":
				if not has_vip:
					continue
			"hot_food":
				if not TwistManager.is_active("hot_food"):
					continue
			"rush":
				if (BalanceDB.get_planet_value("rush", {}) as Dictionary).is_empty():
					continue
		pool.append(q)
	var out: Array = []
	var count := int(_cfg().get("quests_per_day", 3))
	while out.size() < count and not pool.is_empty():
		var q: Dictionary = pool.pop_at(rng.randi() % pool.size())
		var tier := rng.randi() % 3
		var quest := {"type": q["type"], "progress": 0, "claimed": false, "planet": GameState.current_planet,
			"reward": {"type": "credits", "minutes": float(q.get("reward_minutes", 5))}}
		match str(q["type"]):
			"earn":
				var mins := float((q.get("income_minutes", [10]) as Array)[mini(tier, (q.get("income_minutes", [10]) as Array).size() - 1)])
				quest["target"] = maxi(roundi(GameState.avg_income_per_min * mins), roundi(float(q.get("min_target", 500)) * _min_reward() / 100.0))
				quest["text"] = str(q["text"]) % MenuPanel.money(int(quest["target"]))
			"serve_species":
				var sp: Dictionary = species[rng.randi() % species.size()] if not species.is_empty() else {"id": "", "name": "customers"}
				quest["target"] = int(q["targets"][tier])
				quest["species"] = sp["id"]
				quest["text"] = str(q["text"]) % [quest["target"], _plural(str(sp.get("name", sp["id"])))]
			_:
				quest["target"] = int(q["targets"][tier])
				quest["text"] = str(q["text"]) % quest["target"]
		out.append(quest)
	return out


static func _plural(name: String) -> String:
	if name.ends_with("s") or name == "VIP":
		return name + ("" if name.ends_with("s") else "s")
	return name + "s"


func quests() -> Array:
	return state().get("quests", [])


func quest_done(q: Dictionary) -> bool:
	return int(q.get("progress", 0)) >= int(q.get("target", 1))


func claim_quest(i: int) -> String:
	var qs := quests()
	if i < 0 or i >= qs.size():
		return ""
	var q: Dictionary = qs[i]
	if q.get("claimed", false) or not quest_done(q):
		return ""
	q["claimed"] = true
	var text := grant(q["reward"])
	Analytics.log_event("daily_quest_claimed", {"type": q["type"]})
	changed.emit()
	return text


func all_quests_claimed() -> bool:
	var qs := quests()
	return not qs.is_empty() and qs.all(func(q: Dictionary) -> bool: return q.get("claimed", false))


## Finishing all three quests opens a Mystery Crate right away (with its
## reveal animation) and gives a few Star Gems.
func claim_bonus() -> bool:
	if not all_quests_claimed() or state().get("bonus_claimed", false):
		return false
	state()["bonus_claimed"] = true
	GameState.add_gems(int(BalanceDB.get_global("gems", {}).get("quest_bonus", 0)))
	_roll()  # emits crate_opened (the HUD plays CrateReveal) and changed
	return true


func _on_customer_served(species_id: String, amount: int) -> void:
	_count("serve", 1)
	_count("earn", amount)
	_count("serve_species", 1, species_id)
	if BalanceDB.get_species(species_id).has("ad_tip_multiplier"):
		_count("vip", 1)


func _count(quest_type: String, amount: int, species_id: String = "") -> void:
	if amount <= 0:
		return
	var any := false
	for q: Dictionary in quests():
		if q["type"] != quest_type or quest_done(q):
			continue
		if quest_type == "serve_species" and q.get("species", "") != species_id:
			continue
		q["progress"] = mini(int(q["progress"]) + amount, int(q["target"]))
		any = true
		if quest_done(q) and GameState.tutorial_done:  # no distractions mid-tutorial
			EventBus.toast_requested.emit("Quest complete: %s! Claim it in Quests." % q["text"])
	if any:
		changed.emit()


# --- Login track ---------------------------------------------------------------

func login_track() -> Array:
	return _cfg().get("login_track", [])


## Which day of the 7-day track is next (0-based).
func login_index() -> int:
	return int(state().get("login_index", 0)) % maxi(login_track().size(), 1)


func login_available() -> bool:
	return int(state().get("login_last_day", -1)) != day_index() and not login_track().is_empty()


func claim_login() -> String:
	if not login_available():
		return ""
	var i := login_index()
	var text := grant(login_track()[i])
	state()["login_index"] = (i + 1) % login_track().size()
	state()["login_last_day"] = day_index()
	Analytics.log_event("daily_login", {"day": i + 1})
	changed.emit()
	return text


# --- Mystery Crate -------------------------------------------------------------

func free_roll_available() -> bool:
	return not state().get("crate_free_used", false)


func bonus_rolls() -> int:
	return int(state().get("crate_bonus", 0))


## At most this many bonus rolls can be earned in a day (chests, quests,
## Star Token rolls); they expire at the daily reset.
const MAX_BONUS_ROLLS := 3


## Adds bonus rolls up to today's cap. Returns how many were added.
func add_bonus_rolls(n: int) -> int:
	var d := state()
	var earned := int(d.get("crate_bonus_earned", 0))
	var add := clampi(n, 0, MAX_BONUS_ROLLS - earned)
	d["crate_bonus_earned"] = earned + add
	d["crate_bonus"] = bonus_rolls() + add
	if add > 0:
		changed.emit()
	return add


func ad_roll_available() -> bool:
	return not state().get("crate_ad_used", false)


func can_roll() -> bool:
	return free_roll_available() or bonus_rolls() > 0


## Opens the crate with a free or bonus roll. Returns the reward text.
func roll_crate() -> String:
	if free_roll_available():
		state()["crate_free_used"] = true
	elif bonus_rolls() > 0:
		state()["crate_bonus"] = bonus_rolls() - 1
	else:
		return ""
	return _roll()


## The extra daily roll for watching a rewarded ad ("" if no ad / skipped).
func roll_crate_with_ad() -> String:
	if not ad_roll_available() or not AdsManager.is_rewarded_ready():
		return ""
	if not await AdsManager.show_rewarded("mystery_crate"):
		return ""
	state()["crate_ad_used"] = true
	return _roll()


func _roll() -> String:
	var table: Array = _cfg().get("crate", [])
	var total := 0.0
	for r: Dictionary in table:
		total += float(r.get("weight", 1.0))
	var pick := randf() * total
	var chosen: Dictionary = table.back() if not table.is_empty() else {}
	for r: Dictionary in table:
		pick -= float(r.get("weight", 1.0))
		if pick <= 0.0:
			chosen = r
			break
	var text := grant(chosen)
	Analytics.log_event("mystery_crate", {"reward": chosen.get("type", "")})
	EventBus.crate_opened.emit(text, chosen)
	changed.emit()
	return text


## Something to collect: a finished quest, today's login reward, a crate roll.
func has_claimable() -> bool:
	if login_available() or can_roll():
		return true
	if all_quests_claimed() and not state().get("bonus_claimed", false):
		return true
	return quests().any(func(q: Dictionary) -> bool: return quest_done(q) and not q.get("claimed", false))
