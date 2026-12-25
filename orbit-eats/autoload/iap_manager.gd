extends Node
## In-app purchases on top of a swappable StoreBackend (MockStoreBackend
## now; Google Play Billing / StoreKit plugins for store builds).
##
## Products (global.json "iap"): Remove Forced Ads (interstitials only;
## rewarded ads stay), a one-time Starter Bundle and cosmetic packs. All are
## non-consumable, so Restore Purchases (required by Apple) can bring them
## back on a new install. Owned products live in GameState.purchases.
## Gem and Star Token packs are consumable: each purchase adds more and they're never
## restored (a real store backend must consume them after granting).

signal purchased(product_id: String)

var backend: StoreBackend
var _busy: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# A real store backend slots in here once the plugins are installed:
	#   if not _cfg().get("use_mock", true) and Engine.has_singleton(<plugin>): backend = PlayBillingBackend.new()
	var mock := MockStoreBackend.new()
	for p: Dictionary in products():
		mock.prices[p["id"]] = str(p.get("price", "$0.99"))
		mock.names[p["id"]] = str(p.get("name", p["id"]))
		if is_consumable(p["id"]):
			mock.consumables[p["id"]] = true
	mock.persist = SaveManager.enabled
	backend = mock
	add_child(backend)


func _cfg() -> Dictionary:
	return BalanceDB.get_global("iap", {})


func products() -> Array:
	return _cfg().get("products", [])


func product(id: String) -> Dictionary:
	for p: Dictionary in products():
		if p["id"] == id:
			return p
	return {}


func owns(id: String) -> bool:
	return GameState.purchases.has(id)


## Consumables (gem and token packs) can be bought again and again, and are never
## restored.
func is_consumable(id: String) -> bool:
	return str(product(id).get("type", "")) == "consumable"


func price(id: String) -> String:
	return backend.price(id)


func is_mock() -> bool:
	return backend is MockStoreBackend


func is_busy() -> bool:
	return _busy


## Runs the store's purchase flow. Returns true once the product is granted.
func buy(id: String) -> bool:
	if _busy or (owns(id) and not is_consumable(id)) or product(id).is_empty() or not backend.is_available():
		return false
	_busy = true
	Analytics.log_event("iap_started", {"product": id})
	backend.purchase(id)
	var result: Array = await backend.purchase_finished
	while result[0] != id:
		result = await backend.purchase_finished
	_busy = false
	if not result[1]:
		Analytics.log_event("iap_cancelled", {"product": id})
		return false
	_grant(id)
	Analytics.log_event("iap_purchased", {"product": id})
	return true


## Restore Purchases: re-grants every owned non-consumable. Returns how many
## products were newly restored on this device.
func restore() -> int:
	if _busy:
		return 0
	_busy = true
	backend.restore()
	var ids: Array = await backend.restore_finished
	_busy = false
	var restored := 0
	for id in ids:
		if not product(str(id)).is_empty() and not owns(str(id)) and not is_consumable(str(id)):
			_grant(str(id))
			restored += 1
	Analytics.log_event("iap_restored", {"count": restored})
	return restored


func _grant(id: String) -> void:
	var grants: Dictionary = product(id).get("grants", {})
	if not is_consumable(id):
		GameState.purchases[id] = true
	GameState.add_gems(int(grants.get("gems", 0)))
	GameState.add_star_tokens(int(grants.get("star_tokens", 0)))
	if int(grants.get("boost_seconds", 0)) > 0:
		Economy.add_boost_seconds(int(grants["boost_seconds"]))
	if grants.get("remove_ads", false):
		GameState.remove_ads = true
	for c in grants.get("cosmetics", []):
		GameState.cosmetics[str(c)] = true
	SaveManager.save_game()
	purchased.emit(id)
