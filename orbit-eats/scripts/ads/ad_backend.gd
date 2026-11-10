class_name AdBackend
extends Node
## Interface between AdsManager and an ad network. The mock backend
## implements it for testing; an AdMob backend (through a Godot AdMob
## plugin) implements the same calls for real builds.

## Fired whenever a rewarded ad finishes loading or is used up.
signal rewarded_availability_changed(available: bool)
## Fired once a shown rewarded ad closes. `rewarded` is true only if the
## player watched it to the end.
signal rewarded_finished(rewarded: bool)
## Fired once a shown interstitial closes.
signal interstitial_finished


func load_rewarded() -> void:
	pass


func is_rewarded_loaded() -> bool:
	return false


func show_rewarded(_placement: String) -> void:
	rewarded_finished.emit(false)


func load_interstitial() -> void:
	pass


func is_interstitial_loaded() -> bool:
	return false


func show_interstitial(_placement: String) -> void:
	interstitial_finished.emit()
