class_name TwistFx
extends RefCounted
## Shared bits for the planet 5-8 twists: the first time a twist touches
## the captain, a short shout ("Splash!"), its sound, the Field Manual card
## and a one-time hint.


static func first_contact(id: String, cfg: Dictionary, captain: Node3D) -> void:
	var shout := str(cfg.get("shout", ""))
	if not shout.is_empty() and captain.is_inside_tree():
		FloatingText.spawn(captain.get_parent(), captain.global_position + Vector3.UP * 2.0, shout,
			Color(str(cfg.get("shout_color", "#FFFFFF"))), 80)
	EventBus.sfx_requested.emit(str(cfg.get("sfx", "jump")))
	if not GameState.field_manual.has(id):
		TwistManager.mark_seen(id)
	var key := id + "_contact"
	if not GameState.hints_seen.has(key):
		GameState.hints_seen[key] = true
		TwistManager.show_hint(id, str(cfg.get("contact_hint", cfg.get("hint", ""))), true)
