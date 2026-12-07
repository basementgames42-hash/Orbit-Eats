extends Node
## Global signal hub. Systems talk through these signals instead of holding
## direct references to each other.

@warning_ignore_start("unused_signal")
signal credits_changed(credits: int, delta: int)
signal gems_changed(gems: int, delta: int)
## Cutscenes: hide/show the HUD, and big centred captions ("3", "LIFT-OFF!").
signal cinematic_changed(active: bool)
signal cinematic_caption(text: String)
## A one-time teaching hint (shown once ever per key, queued by the HUD).
signal onboarding_hint(key: String, text: String)
signal unlock_purchased(unlock_id: String)
signal station_upgraded(station_id: String, level: int)
signal robot_upgraded(staff_id: String, level: int)
signal captain_upgraded(stat: String, level: int)
signal codex_card_unlocked(species_id: String)
signal codex_viewed
signal setting_changed(key: String, value: Variant)
signal hint_requested(text: String, duration: float)
signal sfx_requested(sfx_name: String)
signal coin_landed
signal camera_shake(strength: float)
signal boost_changed
signal consent_changed
signal planet_changed(planet_id: String)
signal cosmetic_unlocked(cosmetic_id: String, display_name: String)
signal launch_requested
signal fade_out_requested
signal rush_changed(active: bool)
signal item_shattered(position: Vector3)
signal tutorial_instruction(text: String, show_hand: bool)
signal tutorial_guidance(active: bool)
signal tutorial_finished
signal analytics_event(event_name: String, params: Dictionary)
signal field_manual_updated(twist_id: String)
signal twist_success(twist_id: String)
signal recipe_discovered(product_id: String)
signal planet_completed(planet_id: String)
signal customer_served(species_id: String, amount: int)
signal customer_left_unhappy(species_id: String)
signal twist_triggered(twist_id: String)
signal item_picked_up(item: Node3D, carrier: Node)
signal cash_collected(amount: int, world_position: Vector3)
signal goal_changed(text: String, progress: float)
signal toast_requested(text: String)
signal joystick_input(vector: Vector2)
signal debug_spawn_customer_requested
signal debug_unlock_next_requested
signal debug_rush_requested
signal captain_jumped(from: Vector3, to: Vector3)
signal captain_landed(position: Vector3)
signal item_floated_away(position: Vector3)
signal item_caught(position: Vector3)
signal captain_bounced(position: Vector3)
signal meteor_collected(amount: int)
signal franchise_unlocked
signal franchise_changed
signal franchise_menu_requested
signal cosmetics_changed
signal star_tokens_changed(tokens: int, delta: int)
signal crate_opened(reward_text: String, reward: Dictionary)
signal customer_complained(species_id: String)
signal chef_rank_up(rank: int, reward_text: String)
signal chef_xp_changed(xp: int, needed: int)
signal streak_changed(streak: int, broke: bool)
signal cash_stolen(amount: int, world_pos: Vector3)
@warning_ignore_restore("unused_signal")
