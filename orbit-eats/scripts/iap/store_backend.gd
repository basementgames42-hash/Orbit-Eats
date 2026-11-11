class_name StoreBackend
extends Node
## Interface for an app store (Google Play Billing, StoreKit). IAPManager
## talks only to this, so the real store plugins can replace the
## MockStoreBackend without touching the game.

## A purchase flow ended (success = the store charged and confirmed it).
@warning_ignore("unused_signal")
signal purchase_finished(product_id: String, success: bool)
## Restore ended with every non-consumable product this account owns.
@warning_ignore("unused_signal")
signal restore_finished(product_ids: Array)


## Localized price text from the store (e.g. "$2.99").
func price(_product_id: String) -> String:
	return ""


func purchase(_product_id: String) -> void:
	pass


func restore() -> void:
	pass


## False while the store can't take purchases (no connection, not set up).
func is_available() -> bool:
	return true
