extends Node
## Earnings maths: order prices, tips, boost multipliers, active income
## tracking and offline earnings.

## True during a rush event (Blizzard, Lightning Rush...); RushManager sets it.
var rush_active: bool = false

var _earned_this_second: float = 0.0
var _boost_was_active: bool = false
var _staff_boost_was_active: bool = false
var _second_timer: float = 0.0


func _ready() -> void:
	EventBus.customer_served.connect(func(_species: String, amount: int) -> void:
		_earned_this_second += amount
		_on_served())
	EventBus.customer_complained.connect(func(_s: String) -> void: break_streak())
	EventBus.customer_left_unhappy.connect(func(_s: String) -> void: break_streak())


# --- Service streak ------------------------------------------------------------

## Customers served in a row without a complaint or a walk-out.
var streak: int = 0


func _streak_cfg() -> Dictionary:
	return BalanceDB.get_global("streak", {})


## Extra pay from the current streak (+1% per serve, up to +25%).
func streak_bonus() -> float:
	var cfg := _streak_cfg()
	return minf(streak * float(cfg.get("bonus_per_serve", 0.01)), float(cfg.get("max_bonus", 0.25)))


func _on_served() -> void:
	if not GameState.tutorial_done:
		return
	GameState.add_chef_xp(1)
	streak += 1
	EventBus.streak_changed.emit(streak, false)
	if (_streak_cfg().get("milestones", []) as Array).has(float(streak)) or (_streak_cfg().get("milestones", []) as Array).has(streak):
		EventBus.toast_requested.emit("%d in a row! +%d%% pay while the streak lasts" % [streak, roundi(streak_bonus() * 100.0)])
		EventBus.sfx_requested.emit("unlock")


func break_streak() -> void:
	if streak <= 0:
		return
	var shown := streak >= int(_streak_cfg().get("min_show", 3))
	streak = 0
	EventBus.streak_changed.emit(0, shown)


## Base value of a list of product ids (including station price upgrades).
func order_value(product_ids: Array) -> float:
	var total := 0.0
	for pid: String in product_ids:
		total += float(BalanceDB.get_product(pid).get("price", 0)) * GameState.product_price_multiplier(pid)
	return total


## Value of the items a customer actually received, including twist effects
## such as the hot food Toasty Bonus. `served` holds one
## {"product": id, "warm": bool, ...} entry per item.
func served_value(served: Array) -> float:
	var total := 0.0
	for s: Dictionary in served:
		var pid: String = s["product"]
		total += order_value([pid]) * TwistManager.serve_multiplier(pid, s)
	return total


## Final payment for a served customer, including species tip and boosts.
## time_waited is how long the customer waited at the front before being served.
func customer_payment(species: Dictionary, served: Array, time_waited: float) -> int:
	var base := served_value(served) * float(species.get("pay_multiplier", 1.0))
	var tip_range: Array = species.get("tip", [0.0, 0.0])
	var tip := randf_range(float(tip_range[0]), float(tip_range[1]))
	if species.has("fast_serve_time") and time_waited > float(species["fast_serve_time"]):
		tip = 0.0
	if species.has("speed_tip"):
		# Puffers: the faster they're served, the bigger the tip.
		var quick := 1.0 - clampf(time_waited / maxf(float(species.get("patience", 30.0)), 1.0), 0.0, 1.0)
		tip = maxf(tip, float(species["speed_tip"]) * quick)
	if species.has("warm_tip"):
		# Tips only if every hot item arrived warm.
		var all_warm := not served.is_empty()
		for s: Dictionary in served:
			if s.get("hot", false) and not s.get("warm", false):
				all_warm = false
		tip = maxf(tip, float(species["warm_tip"])) if all_warm else tip
	if rush_active:
		tip *= float(BalanceDB.get_planet_value("rush", {}).get("tip_multiplier", 1.0))
	tip *= 1.0 + Gear.bonus("tips")
	var weekly := float(WeeklyEvents.modifier("pay_multiplier", 1.0))
	var bonus := (1.0 + GameState.chef_earnings_bonus()) * (1.0 + streak_bonus())
	return maxi(1, roundi(base * (1.0 + tip) * income_multiplier() * weekly * bonus))


## Payment for a customer who eats at a table (seated bonus on top).
func seated_payment(counter_payment: int) -> int:
	var bonus := float(BalanceDB.get_planet_value("seating", {}).get("bonus", 0.0))
	return roundi(counter_payment * (1.0 + bonus))


# --- Active income ---------------------------------------------------------

## Keeps an exponential moving average of income per minute while the game
## is actually running (not while paused). The average is saved, so offline
## earnings right after launch still use the last session's rate.
func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_check_boost_expiry()
	_second_timer += delta
	while _second_timer >= 1.0:
		_second_timer -= 1.0
		var window := maxf(1.0, float(BalanceDB.get_global("save", {}).get("income_window_minutes", 10.0)) * 60.0)
		var instant_per_min := _earned_this_second * 60.0
		GameState.avg_income_per_min += (instant_per_min - GameState.avg_income_per_min) / window
		_earned_this_second = 0.0


# --- Rewarded-ad boosts ------------------------------------------------------

func _now() -> int:
	return int(Time.get_unix_time_from_system())


func boost_seconds_left() -> int:
	return maxi(0, GameState.boost_until - _now())


func staff_boost_seconds_left() -> int:
	return maxi(0, GameState.staff_boost_until - _now())


## The rewarded-ad boost multiplier: ×2, plus 0.1 per permanent Star Token
## upgrade (GameState.ad_boost_level).
func ad_boost_multiplier() -> float:
	return GameState.ad_boost_multiplier_at(GameState.ad_boost_level)


## "×2" / "×2.3" for buttons and labels.
func ad_boost_text() -> String:
	return "×" + ("%.1f" % ad_boost_multiplier()).trim_suffix(".0")


## The ad boost while it runs, times the Galactic Income franchise boost.
func income_multiplier() -> float:
	var ad := ad_boost_multiplier() if boost_seconds_left() > 0 else 1.0
	return ad * (1.0 + GameState.franchise_value("income")) * (1.0 + Gear.bonus("income"))


## Robot speed multiplier: the staff boost while it runs, times the Turbo
## Robots franchise boost.
func staff_speed_multiplier() -> float:
	var ad := float(BalanceDB.get_global("ads", {}).get("staff_boost_multiplier", 1.5)) if staff_boost_seconds_left() > 0 else 1.0
	return ad * (1.0 + GameState.franchise_value("robot_speed")) * (1.0 + Gear.bonus("robot_speed"))


## A planet's offline earnings cap in hours (plus the Night Shift boost).
func offline_cap_hours(planet_id: String = "") -> float:
	var id := planet_id if not planet_id.is_empty() else GameState.current_planet
	var cfg: Dictionary = BalanceDB.planet_config(id).get("offline", {})
	return float(cfg.get("cap_hours", 2.0)) + GameState.franchise_value("offline_hours")


## Watching a boost ad (or a daily reward) adds boost_seconds on top of
## whatever is left, up to boost_max_seconds.
func start_boost() -> void:
	add_boost_seconds(int(BalanceDB.get_global("ads", {}).get("boost_seconds", 300)))


func boost_max_seconds() -> int:
	return int(BalanceDB.get_global("ads", {}).get("boost_max_seconds", 14400))


## Seconds that can still be added before the cap.
func boost_room() -> int:
	return maxi(0, boost_max_seconds() - boost_seconds_left())


func add_boost_seconds(seconds: int) -> void:
	var left := mini(boost_seconds_left() + maxi(seconds, 0), boost_max_seconds())
	GameState.boost_until = _now() + left
	_boost_was_active = left > 0
	EventBus.boost_changed.emit()


## Gem options for extending the boost: [{"gems", "seconds"}, ...].
func boost_gem_options() -> Array:
	return BalanceDB.get_global("ads", {}).get("boost_gem_options", [])


## Spends gems on one of boost_gem_options. Fails if it can't be afforded
## or the boost is already at its cap.
func buy_boost_with_gems(option_index: int) -> bool:
	var opts := boost_gem_options()
	if option_index < 0 or option_index >= opts.size() or boost_room() <= 0:
		return false
	var opt: Dictionary = opts[option_index]
	if not GameState.try_spend_gems(int(opt["gems"])):
		return false
	add_boost_seconds(int(opt["seconds"]))
	Analytics.log_event("boost_gems", {"gems": int(opt["gems"]), "seconds": int(opt["seconds"])})
	return true


func start_staff_boost() -> void:
	GameState.staff_boost_until = _now() + int(BalanceDB.get_global("ads", {}).get("staff_boost_seconds", 120))
	_staff_boost_was_active = true
	EventBus.boost_changed.emit()


func _check_boost_expiry() -> void:
	var boost := boost_seconds_left() > 0
	var staff := staff_boost_seconds_left() > 0
	if boost != _boost_was_active or staff != _staff_boost_was_active:
		_boost_was_active = boost
		_staff_boost_was_active = staff
		EventBus.boost_changed.emit()


## Credits earned while away: income_ratio × average active income per
## minute, for up to cap_hours. Planets the player has left keep earning at
## previous_planet_share (50%) of their own offline rate.
## A ×2 boost that was still running when the player left also doubles
## offline earnings for the minutes it covered (boost time keeps ticking
## while away, so it isn't wasted).
func offline_earnings(seconds_away: float) -> int:
	var total := 0.0
	var share := float(BalanceDB.get_global("previous_planet_share", 0.5))
	var boosted_min := offline_boosted_seconds(seconds_away) / 60.0
	var extra := ad_boost_multiplier() - 1.0
	for planet_id: String in GameState.planets:
		var cfg: Dictionary = BalanceDB.planet_config(planet_id).get("offline", {})
		var minutes := minf(maxf(seconds_away, 0.0) / 60.0, offline_cap_hours(planet_id) * 60.0)
		var rate := float(GameState.planets[planet_id]["avg_income"]) * float(cfg.get("income_ratio", 0.3))
		var paid_min := minutes + minf(boosted_min, minutes) * extra
		total += rate * paid_min * (1.0 if planet_id == GameState.current_planet else share)
	return floori(total * (1.0 + Gear.bonus("offline")))


## How much of the time away a ×2 boost was running (boost_until is a
## wall-clock time, so it ran down while the player was gone).
func offline_boosted_seconds(seconds_away: float) -> float:
	var left_at := float(GameState.boost_until) - (float(_now()) - maxf(seconds_away, 0.0))
	return clampf(left_at, 0.0, maxf(seconds_away, 0.0))
