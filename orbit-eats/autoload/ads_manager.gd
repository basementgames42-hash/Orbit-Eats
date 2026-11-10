extends Node
## Rewarded and interstitial ads, cooldowns and the Remove Ads flag, on top
## of a swappable AdBackend (MockAdBackend now; AdMob for store builds).
##
## Rules from the design doc:
##  - Rewarded ads are always player-initiated. If none is loaded, callers
##    hide their button instead of showing an error (watch
##    `rewarded_ready_changed`).
##  - Interstitials only at planet transitions, at most one every
##    interstitial_cooldown_seconds, never within the first
##    interstitial_min_install_seconds of a new install, and never once
##    Remove Ads has been bought (rewarded ads stay available).

signal rewarded_ready_changed(ready: bool)

var backend: AdBackend
var _showing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := _cfg()
	# An AdMob backend slots in here once the plugin is installed:
	#   if not cfg.get("use_mock", true) and Engine.has_singleton(<plugin>): backend = AdMobBackend.new()
	var mock := MockAdBackend.new()
	mock.ad_seconds = float(cfg.get("mock_ad_seconds", 3.0))
	mock.load_seconds = float(cfg.get("mock_load_seconds", 1.0))
	backend = mock
	add_child(backend)
	backend.rewarded_availability_changed.connect(func(ok: bool) -> void: rewarded_ready_changed.emit(ok))
	backend.load_rewarded()
	backend.load_interstitial()


func _cfg() -> Dictionary:
	return BalanceDB.get_global("ads", {})


func is_rewarded_ready() -> bool:
	return not _showing and backend.is_rewarded_loaded()


func is_showing() -> bool:
	return _showing


## Shows a rewarded ad and returns true if the player earned the reward.
## Use with await: `if await AdsManager.show_rewarded("boost"): ...`
func show_rewarded(placement: String) -> bool:
	if not is_rewarded_ready():
		return false
	_showing = true
	var was_paused := get_tree().paused
	get_tree().paused = true
	backend.show_rewarded(placement)
	var rewarded: bool = await backend.rewarded_finished
	get_tree().paused = was_paused
	_showing = false
	Analytics.log_event("ad_watched", {"type": "rewarded", "placement": placement, "completed": rewarded})
	backend.load_rewarded()
	return rewarded


## Whether ads may be personalised (from the privacy consent screen).
func personalized_ads() -> bool:
	return bool(GameState.consent.get("personalized_ads", false))


## iOS App Tracking Transparency prompt, shown right after the consent screen.
## Only iOS has it; it's wired up together with the real AdMob backend (the
## plugin exposes the system prompt). Elsewhere this does nothing.
func request_tracking_authorization() -> void:
	if OS.get_name() != "iOS":
		return
	push_warning("AdsManager: App Tracking Transparency prompt needs the iOS ads plugin")


func can_show_interstitial() -> bool:
	if GameState.remove_ads or _showing or not backend.is_interstitial_loaded():
		return false
	var cfg := _cfg()
	var now := int(Time.get_unix_time_from_system())
	if now - GameState.install_time < int(cfg.get("interstitial_min_install_seconds", 300)):
		return false
	if now - GameState.last_interstitial_at < int(cfg.get("interstitial_cooldown_seconds", 180)):
		return false
	return true


## Shows an interstitial if the rules allow it. Returns true if one was shown.
func show_interstitial(placement: String) -> bool:
	if not can_show_interstitial():
		return false
	_showing = true
	var was_paused := get_tree().paused
	get_tree().paused = true
	backend.show_interstitial(placement)
	await backend.interstitial_finished
	get_tree().paused = was_paused
	_showing = false
	GameState.last_interstitial_at = int(Time.get_unix_time_from_system())
	Analytics.log_event("ad_watched", {"type": "interstitial", "placement": placement, "completed": true})
	backend.load_interstitial()
	return true
