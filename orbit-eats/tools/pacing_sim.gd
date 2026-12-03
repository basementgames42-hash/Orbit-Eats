extends SceneTree
## Pacing simulator: how long each planet takes for a "smart player",
## with and without buying station levels, compared with the design targets.
##
##   godot --headless --path . -s res://tools/pacing_sim.gd -- --no-save [--growth=1.08] [--ppl=0.06] [--payback=120]
##
## It's an economic model, not the real game: customers arrive at the
## planet's spawn rate (faster as the planet progresses), each orders from
## the products on offer and pays price × species pay × tips × seated bonus.
## Customers served per second are capped by arrivals, by how fast the
## stations cook, and by delivery capacity (the captain plus robots). The
## delivery constant is calibrated per planet so that playing WITHOUT station
## levels finishes at the design doc's target time; the "with levels" run
## then shows what station levels change.
##
## Strategy: buy the next unlock as soon as it's affordable; with levels on,
## also buy the station level that pays for itself fastest, if it pays back
## within --payback seconds.

const PLANETS := ["moon", "ice", "gas", "lava"]
## Design doc targets: total minutes on each planet (middle of each range).
const TARGET_MIN := {"moon": 42.5, "ice": 72.5, "gas": 87.5, "lava": 107.5}
const DT := 1.0
const MAX_SECONDS := 6.0 * 3600.0

var global_cfg: Dictionary
var levels_cfg: Dictionary
var payback := 120.0


func _initialize() -> void:
	global_cfg = _load("res://balance/global.json")
	levels_cfg = (global_cfg.get("station_levels", {}) as Dictionary).duplicate(true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--growth="):
			levels_cfg["cost_growth"] = float(a.trim_prefix("--growth="))
		elif a.begins_with("--ppl="):
			levels_cfg["price_per_level"] = float(a.trim_prefix("--ppl="))
		elif a.begins_with("--payback="):
			payback = float(a.trim_prefix("--payback="))
		elif a.begins_with("--basecost="):
			levels_cfg["base_cost_multiplier"] = float(a.trim_prefix("--basecost="))
	print("PACING  cost_growth=%s  price_per_level=%s  base_cost_multiplier=%s  payback=%ss" % [
		levels_cfg.get("cost_growth"), levels_cfg.get("price_per_level"), levels_cfg.get("base_cost_multiplier", 1.0), payback])
	for p in PLANETS:
		_report(p, _load("res://balance/planet_%s.json" % p))
	quit()


func _load(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _report(id: String, cfg: Dictionary) -> void:
	var target: float = TARGET_MIN[id] * 60.0
	var k := _calibrate(cfg, target)
	if OS.get_cmdline_user_args().has("--fit"):
		# Search the planet's station_level_cost_multiplier that makes the
		# with-levels run land on the target.
		var lo := 0.002
		var hi := 4.0
		for i in 30:
			var mid := sqrt(lo * hi)
			cfg["station_level_cost_multiplier"] = mid
			if _run(cfg, k, true)["time"] > target:
				hi = mid
			else:
				lo = mid
		cfg["station_level_cost_multiplier"] = sqrt(lo * hi)
		print("FIT %s station_level_cost_multiplier = %.4f" % [id, sqrt(lo * hi)])
	var base := _run(cfg, k, false)
	var lv := _run(cfg, k, true)
	print("\n== %s  target %.0f min  (delivery k=%.2f)" % [id, target / 60.0, k])
	print("   without levels: %5.1f min" % (base["time"] / 60.0))
	print("   with levels:    %5.1f min  (%+.0f%%)   levels: %s   spent on levels: %s" % [
		lv["time"] / 60.0, 100.0 * (lv["time"] / maxf(base["time"], 1.0) - 1.0), lv["levels"], int(lv["level_spend"])])
	var line := "   unlock times (no levels → levels, min): "
	for i in base["times"].size():
		var e: String = base["times"][i][0]
		line += "%s %.0f→%.0f, " % [e, base["times"][i][1] / 60.0, lv["times"][i][1] / 60.0 if i < lv["times"].size() else -1.0]
	print(line.trim_suffix(", "))


## Finds the delivery constant that makes the no-levels run hit `target`.
func _calibrate(cfg: Dictionary, target: float) -> float:
	var lo := 0.02
	var hi := 50.0
	for i in 40:
		var mid := sqrt(lo * hi)
		if _run(cfg, mid, false)["time"] > target:
			lo = mid
		else:
			hi = mid
	return sqrt(lo * hi)


func _run(cfg: Dictionary, k: float, use_levels: bool) -> Dictionary:
	var unlocked := {}
	var levels := {}
	var order: Array = cfg["unlock_order"]
	var idx := 0
	var credits := float(global_cfg.get("starting_credits", 0))
	var times: Array = []
	var level_spend := 0.0
	# Free entries.
	while idx < order.size() and int(order[idx].get("cost", 0)) == 0:
		_grant(order[idx], unlocked)
		idx += 1
	var t := 0.0
	var gate := str(cfg.get("station_upgrades_after", ""))
	while idx < order.size() and t < MAX_SECONDS:
		credits += _income(cfg, unlocked, levels, idx, order.size(), k) * DT
		t += DT
		# Next unlock first.
		var cost := float(order[idx]["cost"])
		if credits >= cost:
			credits -= cost
			_grant(order[idx], unlocked)
			times.append([order[idx]["id"], t])
			idx += 1
			continue
		if use_levels and (gate.is_empty() or unlocked.has(gate)):
			var best := _best_level(cfg, unlocked, levels, idx, order.size(), k)
			if not best.is_empty() and credits >= float(best["cost"]):
				credits -= float(best["cost"])
				level_spend += float(best["cost"])
				levels[best["id"]] = int(levels.get(best["id"], 1)) + 1
	return {"time": t, "times": times, "levels": levels, "level_spend": level_spend}


func _grant(entry: Dictionary, unlocked: Dictionary) -> void:
	unlocked[entry["id"]] = true
	for g in entry.get("grants", []):
		unlocked[str(g)] = true


## The station level with the fastest payback, if under `payback` seconds.
func _best_level(cfg: Dictionary, unlocked: Dictionary, levels: Dictionary, idx: int, n: int, k: float) -> Dictionary:
	var now := _income(cfg, unlocked, levels, idx, n, k)
	var best := {}
	var best_pb := payback
	for st: Dictionary in cfg["stations"]:
		var sid: String = st["id"]
		if not unlocked.has(sid):
			continue
		var lvl := int(levels.get(sid, 1))
		if lvl >= int(levels_cfg.get("max_level", 100)):
			continue
		var base := float(st.get("upgrade_base_cost", st.get("unlock_cost", 0))) \
			* float(levels_cfg.get("base_cost_multiplier", 1.0)) * float(cfg.get("station_level_cost_multiplier", 1.0))
		var cost := maxf(1.0, roundf(base * pow(float(levels_cfg.get("cost_growth", 1.08)), lvl - 1)))
		levels[sid] = lvl + 1
		var gain := _income(cfg, unlocked, levels, idx, n, k) - now
		levels[sid] = lvl
		if gain <= 0.0:
			continue
		var pb := cost / gain
		if pb < best_pb:
			best_pb = pb
			best = {"id": sid, "cost": cost}
	return best


# --- The economic model ---------------------------------------------------------

func _price_mult(sid: String, levels: Dictionary) -> float:
	var lvl := int(levels.get(sid, 1))
	var m := 1.0 + float(levels_cfg.get("price_per_level", 0.0)) * (lvl - 1)
	for ms: Dictionary in levels_cfg.get("milestones", []):
		if int(ms["level"]) <= lvl and ms["effect"] == "price":
			m *= float(ms["value"])
	return m


func _time_mult(sid: String, levels: Dictionary) -> float:
	var lvl := int(levels.get(sid, 1))
	var mod := 0.0
	for ms: Dictionary in levels_cfg.get("milestones", []):
		if int(ms["level"]) <= lvl and ms["effect"] == "time":
			mod += float(ms["value"])
	return maxf(0.1, 1.0 + mod)


func _income(cfg: Dictionary, unlocked: Dictionary, levels: Dictionary, idx: int, n: int, k: float) -> float:
	# Products on offer and their prices (with station level multipliers).
	var prices := {}   # product id -> price
	var hot := {}
	var combo := ""
	var cook_rate := 0.0  # items per second the stations can make
	var products := {}
	for p: Dictionary in cfg["products"]:
		products[p["id"]] = p
	for st: Dictionary in cfg["stations"]:
		var sid: String = st["id"]
		if not unlocked.has(sid):
			continue
		var pid: String = st["product"]
		var p: Dictionary = products.get(pid, {})
		prices[pid] = float(p.get("price", 0)) * _price_mult(sid, levels)
		if p.get("hot", false):
			hot[pid] = true
		if p.has("combo"):
			combo = pid
		var rate := 1.0 / (float(st["time"]) * _time_mult(sid, levels))
		if unlocked.has("cook_bot") and sid == str(_staff(cfg, "cook_bot").get("station", "")):
			rate *= 1.5
		cook_rate += rate
	if prices.is_empty():
		return 0.0
	var singles: Array = prices.keys().filter(func(pid: String) -> bool: return pid != combo)
	var avg_single := 0.0
	for pid in singles:
		avg_single += prices[pid]
	avg_single /= maxf(singles.size(), 1)
	var hot_singles: Array = singles.filter(func(pid: String) -> bool: return hot.has(pid))
	var avg_hot := avg_single
	if not hot_singles.is_empty():
		avg_hot = 0.0
		for pid in hot_singles:
			avg_hot += prices[pid]
		avg_hot /= hot_singles.size()
	# Species mix: value and items per customer.
	var tot_w := 0.0
	var value := 0.0
	var items := 0.0
	for sp: Dictionary in cfg["customers"]:
		var gate: Variant = sp.get("unlock_after")
		if gate != null and not unlocked.has(str(gate)):
			continue
		var orders := str(sp.get("orders", "any"))
		var unit := avg_single
		if orders == "combo":
			if combo.is_empty():
				continue
			unit = prices[combo]
		elif orders == "hot":
			unit = avg_hot
		var n_items := (float(sp["items"][0]) + float(sp["items"][1])) * 0.5
		var tip := (float(sp.get("tip", [0, 0])[0]) + float(sp.get("tip", [0, 0])[1])) * 0.5
		var w := float(sp.get("weight", 1.0))
		tot_w += w
		value += w * unit * n_items * float(sp.get("pay_multiplier", 1.0)) * (1.0 + tip)
		items += w * n_items
	if tot_w <= 0.0:
		return 0.0
	value /= tot_w
	items /= tot_w
	# Seated bonus, by how many of the 6 tables are open.
	var tables := 0
	for i in range(1, 7):
		if unlocked.has("table_%d" % i):
			tables += 1
	value *= 1.0 + float(cfg.get("seating", {}).get("bonus", 0.0)) * tables / 6.0
	# Arrivals speed up as the planet progresses.
	var progress := clampf(float(idx - 1) / maxf(n - 2, 1), 0.0, 1.0)
	var si: Dictionary = cfg.get("spawn_interval", {"start": 6.0, "end": 2.5})
	var arrivals := 1.0 / lerpf(float(si["start"]), float(si["end"]), progress)
	# Delivery: the captain plus robots.
	var helpers := 1.0
	for s: Dictionary in cfg.get("staff", []):
		if unlocked.has(s["id"]):
			helpers += 0.5
	# Rush events: for `duration` of every ~interval seconds, customers come
	# faster and tip more. Folded in as an average.
	var rush: Dictionary = cfg.get("rush", {})
	if not rush.is_empty():
		var iv: Array = rush.get("interval", [540, 540])
		var share := float(rush.get("duration", 45)) / ((float(iv[0]) + float(iv[1])) * 0.5)
		arrivals *= 1.0 + share * (1.0 / maxf(float(rush.get("spawn_multiplier", 1.0)), 0.05) - 1.0)
	# Hot food: assume 70% of hot items arrive warm (Toasty Bonus).
	var hf: Dictionary = cfg.get("hot_food", {}) if cfg.get("hot_food") is Dictionary else {}
	if not hf.is_empty() and not hot.is_empty():
		value *= 1.0 + 0.7 * float(hf.get("warm_bonus", 0.25)) * float(hot.size()) / maxf(prices.size(), 1)
	var served := minf(arrivals, minf(cook_rate, k * helpers) / maxf(items, 0.5))
	return served * value


func _staff(cfg: Dictionary, id: String) -> Dictionary:
	for s: Dictionary in cfg.get("staff", []):
		if s["id"] == id:
			return s
	return {}
