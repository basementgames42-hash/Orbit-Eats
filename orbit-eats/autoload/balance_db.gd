extends Node
## Loads and serves the JSON configs in res://balance/.
## Note for exports: add "balance/*.json" to the export preset's
## non-resource include filter so these files ship with the game.

const BALANCE_DIR := "res://balance/"

var global_config: Dictionary = {}
var planet: Dictionary = {}
var current_planet_id: String = ""

var _products: Dictionary = {}
var _stations: Dictionary = {}
var _species: Dictionary = {}
var _planet_cache: Dictionary = {}  # planet_id -> config (any planet, not just the current one)


func _ready() -> void:
	global_config = _load_json(BALANCE_DIR + "global.json")
	load_planet(first_planet_id())


## Planet ids in travel order (from global.json "planets").
func planet_ids() -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in get_global("planets", []):
		out.append(str(p["id"]))
	return out


func first_planet_id() -> String:
	var ids := planet_ids()
	return ids[0] if not ids.is_empty() else "moon"


## Info from global.json "planets" (id, name, available).
func planet_info(planet_id: String) -> Dictionary:
	for p: Dictionary in get_global("planets", []):
		if p["id"] == planet_id:
			return p
	return {}


## Config for any planet (cached), e.g. for the Codex or offline earnings.
func planet_config(planet_id: String) -> Dictionary:
	if planet_id == current_planet_id:
		return planet
	if not _planet_cache.has(planet_id):
		var path := BALANCE_DIR + "planet_%s.json" % planet_id
		_planet_cache[planet_id] = _load_json(path) if FileAccess.file_exists(path) else {}
	return _planet_cache[planet_id]


func load_planet(planet_id: String) -> void:
	current_planet_id = planet_id
	planet = _load_json(BALANCE_DIR + "planet_%s.json" % planet_id)
	_products = _index_by_id(planet.get("products", []))
	_stations = _index_by_id(planet.get("stations", []))
	_species = _index_by_id(planet.get("customers", []))


func get_global(key: String, default: Variant = null) -> Variant:
	return global_config.get(key, default)


func get_planet_value(key: String, default: Variant = null) -> Variant:
	return planet.get(key, default)


func get_product(product_id: String) -> Dictionary:
	return _products.get(product_id, {})


func get_station(station_id: String) -> Dictionary:
	return _stations.get(station_id, {})


func get_species(species_id: String) -> Dictionary:
	return _species.get(species_id, {})


func get_all_species() -> Array:
	return planet.get("customers", [])


func _index_by_id(entries: Array) -> Dictionary:
	var out: Dictionary = {}
	for entry: Dictionary in entries:
		out[entry["id"]] = entry
	return out


func _load_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("BalanceDB: could not read %s" % path)
		return {}
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		return data
	push_error("BalanceDB: %s is not a JSON object" % path)
	return {}
