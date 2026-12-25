class_name HUD
extends CanvasLayer
## Gameplay HUD: credits counter, goal hint, toasts, floating joystick, the
## bottom bar (Upgrades, Codex) with "something new" badges, the settings
## gear, menus, the welcome-back popup and (debug builds only) the debug menu.
##
## The HUD runs while the game is paused (menus pause it); the joystick
## itself is pausable so the captain can't be steered behind a menu.

const TOAST_TIME := 2.2

@onready var joystick: FloatingJoystick = $Joystick
@onready var credits_label: Label = %CreditsLabel
@onready var coin_icon: Control = %CoinIcon
@onready var goal_label: Label = %GoalLabel
@onready var goal_bar: ProgressBar = %GoalBar
@onready var debug_button: Button = %DebugButton
@onready var debug_panel: Control = %DebugPanel
@onready var toast_panel: Control = %Toast
@onready var toast_label: Label = %ToastLabel
@onready var welcome_popup: Control = %WelcomePopup
@onready var upgrades_menu: UpgradesMenu = %UpgradesMenu
@onready var codex_menu: CodexMenu = %CodexMenu
@onready var settings_menu: SettingsMenu = %SettingsMenu
@onready var pause_menu: PauseMenu = %PauseMenu
@onready var recap_menu: RecapMenu = %RecapMenu
@onready var shop_menu: ShopMenu = %ShopMenu
@onready var credits_menu: CreditsMenu = %CreditsMenu
@onready var quests_menu: QuestsMenu = %QuestsMenu
@onready var boost_menu: BoostMenu = %BoostMenu
@onready var gear_menu: GearMenu = %GearMenu
@onready var hint_bubble: Control = %HintBubble
@onready var title_screen: Control = %TitleScreen
@onready var tutorial_panel: Control = %TutorialPanel
@onready var tutorial_hand: Control = %TutorialHand

var _menus: Array[MenuPanel] = []
var _shown_credits: float = 0.0
var _target_credits: int = 0
var _toasts: Array[String] = []
var _toast_busy: bool = false
var _hint_tween: Tween
var _coin_pool: Array[Panel] = []
var _vip_bonus: int = 0
var _vip_prize: Dictionary = {}  # the rolled ads.vip_prizes entry on offer
var _tutorial_text: String = ""
var _tutorial_hand: bool = false
var _vip_tween: Tween
var _buy_keys: Dictionary = {}   # what the Upgrades menu can buy right now
var _buy_dirty: bool = true
var _buy_pulse_cd: float = 0.0
var _upgrades_count: Label
const BUY_PULSE_COOLDOWN := 20.0
var crate_button: Button
var weekend_menu: WeekendMenu
var _weekend_button: Button
var _weekend_tag: Label
var _weekend_pulse: Tween
var _weekend_closing: bool = false
var _crate_tag: Label
var _crate_pulse: Tween
const MAX_FLYING_COINS := 12


func _ready() -> void:
	EventBus.credits_changed.connect(_on_credits_changed)
	EventBus.goal_changed.connect(_on_goal_changed)
	EventBus.toast_requested.connect(show_toast)
	EventBus.recipe_discovered.connect(func(pid: String) -> void:
		show_toast("New recipe discovered: %s!" % BalanceDB.get_product(pid).get("name", pid)))
	EventBus.codex_card_unlocked.connect(func(id: String) -> void:
		show_toast("New Codex card: %s!" % BalanceDB.get_species(id).get("name", id))
		_update_badges())
	EventBus.field_manual_updated.connect(func(id: String) -> void:
		show_toast("New Field Manual card: %s!" % TwistManager.def(id).get("name", id))
		_update_badges())
	EventBus.hint_requested.connect(show_hint)
	EventBus.cosmetic_unlocked.connect(func(_id: String, display_name: String) -> void:
		show_toast("Codex complete! Unlocked: %s. Wear it from the ? menu (Wardrobe)." % display_name))
	EventBus.cash_collected.connect(_fly_coins)
	EventBus.tutorial_instruction.connect(_show_tutorial)
	EventBus.tutorial_finished.connect(func() -> void:
		_tutorial_text = ""
		_tutorial_hand = false
		_update_tutorial_visibility()
		_update_badges())
	%StartButton.pressed.connect(_on_title_tapped)
	%LaunchButton.pressed.connect(func() -> void:
		%LaunchButton.visible = false
		joystick.reset()
		EventBus.launch_requested.emit()
		_update_travel_buttons())  # back again if it couldn't take off
	EventBus.cinematic_changed.connect(_set_cinematic)
	EventBus.cinematic_caption.connect(show_caption)
	_fade_in_on_arrival.call_deferred()
	EventBus.planet_completed.connect(func(_id: String) -> void: _update_travel_buttons())
	EventBus.rush_changed.connect(func(_on: bool) -> void: _update_rush_pill())
	EventBus.fade_out_requested.connect(func() -> void:
		%Fade.visible = true
		%Fade.modulate.a = 0.0
		create_tween().tween_property(%Fade, "modulate:a", 1.0, 0.4))
	EventBus.customer_served.connect(_maybe_offer_vip)
	AdsManager.rewarded_ready_changed.connect(func(_ok: bool) -> void: _update_ad_buttons())
	EventBus.boost_changed.connect(_update_ad_buttons)
	%BoostButton.pressed.connect(func() -> void: open_menu(boost_menu))
	EventBus.gems_changed.connect(func(_g: int, d: int) -> void:
		_update_gems()
		_update_ad_buttons()
		if d > 0:
			_onboard("gems", "Star Gems! Spend them on ×2 boost time or Gear Crates (Upgrades → Gear)."))
	EventBus.onboarding_hint.connect(_onboard)
	EventBus.crate_opened.connect(func(text: String, reward: Dictionary) -> void:
		CrateReveal.play(self, text, reward))
	%VipOffer.pressed.connect(_watch_vip)
	for sig: Signal in [EventBus.codex_viewed, EventBus.unlock_purchased,
			EventBus.captain_upgraded, EventBus.robot_upgraded]:
		sig.connect(func(_a: Variant = null, _b: Variant = null) -> void: _update_badges())
	toast_panel.visible = false
	_target_credits = GameState.credits
	_shown_credits = float(_target_credits)
	_update_credits_text()
	_setup_gems()
	_style_buttons()
	_style_ad_buttons()

	_setup_menus()
	_setup_debug()
	_setup_welcome()
	_setup_upgrades_count()
	_setup_crate_button()
	_setup_planet_bar()
	joystick.blockers = [%BottomBar, %Gear, %Help, %BoostButton, %VipOffer, %LaunchButton, debug_button, debug_panel, $Goal, crate_button, planet_bar] as Array[Control]
	_setup_weekly()
	_setup_weekend()
	_setup_side_stack()
	_update_travel_buttons()
	_update_ad_buttons()
	_update_badges()
	hint_bubble.visible = false
	tutorial_panel.visible = false
	tutorial_hand.visible = false
	_apply_safe_area()
	_startup.call_deferred()


## Keeps the HUD clear of notches, camera holes and the home indicator:
## everything pinned to the top moves down by the top inset, everything
## pinned to the bottom moves up by the bottom inset. Full-screen layers
## (menus, fades, popups) are left alone; menus add the insets themselves.
var safe_insets: Vector2 = Vector2.ZERO


func _apply_safe_area() -> void:
	safe_insets = SafeArea.insets(get_viewport())
	if safe_insets == Vector2.ZERO:
		return
	for c in get_children():
		if not (c is Control) or c is MenuPanel:
			continue
		var ctl := c as Control
		if ctl == %Fade or ctl == title_screen or ctl == welcome_popup or ctl == joystick:
			continue
		if is_zero_approx(ctl.anchor_top) and is_zero_approx(ctl.anchor_bottom):
			ctl.offset_top += safe_insets.x
			ctl.offset_bottom += safe_insets.x
		elif is_equal_approx(ctl.anchor_top, 1.0) and is_equal_approx(ctl.anchor_bottom, 1.0):
			ctl.offset_top -= safe_insets.y
			ctl.offset_bottom -= safe_insets.y


## Launch flow inside the planet: title (first launch only) → offline
## earnings popup (returning players) → planet intro / 7-day refresher.
func _startup() -> void:
	if not GameState.title_seen:
		_show_title()
	elif SaveManager.pending_offline > 0:
		_show_welcome(SaveManager.pending_offline, SaveManager.pending_offline_seconds)
	else:
		_show_recaps()


func _show_title() -> void:
	title_screen.visible = true
	joystick.reset()
	get_tree().paused = true
	var tap: Control = %TapToStart
	var tw := tap.create_tween().set_loops()
	tw.tween_property(tap, "modulate:a", 0.35, 0.6)
	tw.tween_property(tap, "modulate:a", 1.0, 0.6)


func _on_title_tapped() -> void:
	if not title_screen.visible:
		return
	title_screen.visible = false
	GameState.title_seen = true
	SaveManager.queue_save()
	EventBus.sfx_requested.emit("popup")
	get_tree().paused = false
	_show_recaps()


func _show_tutorial(text: String, show_hand: bool) -> void:
	%TutorialLabel.text = text
	_tutorial_text = text
	# The "buy" step: the hand taps the Upgrades button.
	var tap_upgrades := GameState.tutorial_step == "buy" and not text.is_empty()
	(tutorial_hand as TutorialHand).tap_target = %UpgradesButton if tap_upgrades else null
	_tutorial_hand = show_hand or tap_upgrades
	_update_tutorial_visibility()
	tutorial_panel.pivot_offset = tutorial_panel.size * 0.5
	tutorial_panel.scale = Vector2.ONE * 0.8
	create_tween().tween_property(tutorial_panel, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## After launch (or after collecting offline earnings): the planet intro the
## first time, otherwise a refresher if the player was away 7+ days.
func _show_recaps() -> void:
	if TwistManager.needs_intro():
		while Travel.arriving or (%Fade.visible and not _cinematic):
			await get_tree().process_frame  # let the new planet fade in first
		recap_menu.show_mode(RecapMenu.Mode.INTRO)
		open_menu(recap_menu)
	elif TwistManager.needs_refresher(SaveManager.last_away_seconds):
		SaveManager.last_away_seconds = 0.0
		recap_menu.show_mode(RecapMenu.Mode.REFRESHER)
		open_menu(recap_menu)
	else:
		if not _maybe_ask_notifications():
			_maybe_show_login()


var _login_shown: bool = false


## Launch flow, last step: the daily login reward popup, once per day. Only
## after the tutorial, and not when saving is off (tests, --no-save), so
## automated runs aren't interrupted.
func _maybe_show_login(force: bool = false) -> void:
	if _login_shown or any_menu_open() or not GameState.tutorial_done or not Daily.login_available():
		return
	if not SaveManager.enabled and not force:
		return
	_login_shown = true
	quests_menu.prepare_popup()
	open_menu(quests_menu)


## Coins burst from where the cash was collected and fly into the HUD coin
## icon; each one that lands plays the (pitch-rising) coin chime.
func _fly_coins(amount: int, world_pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or amount <= 0:
		return
	var start := cam.unproject_position(world_pos + Vector3.UP * 0.8)
	var bill := maxi(1, int(BalanceDB.get_global("cash", {}).get("bill_value", 5)))
	_fly_coins_from(start, clampi(ceili(float(amount) / bill), 3, MAX_FLYING_COINS))


## `count` coins burst from a screen point and fly into the coin icon.
func _fly_coins_from(start: Vector2, count: int) -> void:
	var target := coin_icon.get_global_rect().get_center()
	for i in count:
		var coin := _get_coin()
		var from := start + Vector2(randf_range(-60, 60), randf_range(-60, 60))
		var ctrl := from.lerp(target, 0.35) + Vector2(randf_range(-200, 200), -250)
		coin.position = from - coin.size * 0.5
		coin.scale = Vector2.ONE
		coin.visible = true
		var tw := coin.create_tween()
		tw.tween_interval(i * 0.045)
		tw.tween_method(func(t: float) -> void:
			var p := from.lerp(ctrl, t).lerp(ctrl.lerp(target, t), t)
			coin.position = p - coin.size * 0.5
			coin.scale = Vector2.ONE * lerpf(1.2, 0.7, t), 0.0, 1.0, 0.55).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			coin.visible = false
			_coin_pool.append(coin)
			EventBus.coin_landed.emit()
			_pulse_coin_icon())


func _get_coin() -> Panel:
	if not _coin_pool.is_empty():
		return _coin_pool.pop_back()
	var c := Panel.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(52, 52)
	c.custom_minimum_size = c.size
	c.pivot_offset = c.size * 0.5
	c.add_theme_stylebox_override("panel", coin_icon.get_theme_stylebox("panel"))
	_dress_coin(c)
	add_child(c)
	return c


func _pulse_coin_icon() -> void:
	coin_icon.pivot_offset = coin_icon.size * 0.5
	coin_icon.scale = Vector2.ONE * 1.3
	create_tween().tween_property(coin_icon, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## One-time teaching hints, queued so they never cover each other, the
## tutorial or a menu. Each key shows once ever (GameState.hints_seen).
const ONBOARD_SECONDS := 4.5
var _onboard_queue: Array[String] = []
var _onboard_busy: bool = false
## Onboarding hints stay off when saving is off (tests), unless a test
## turns this on, so they don't land in the middle of other hint checks.
var onboarding_in_tests: bool = false


func _onboard(key: String, text: String) -> void:
	var seen_key := "onboard_" + key
	if GameState.hints_seen.has(seen_key) or not GameState.tutorial_done:
		return
	if not SaveManager.enabled and not onboarding_in_tests:
		return
	GameState.hints_seen[seen_key] = true
	_onboard_queue.append(text)
	if not _onboard_busy:
		_next_onboard()


func _next_onboard() -> void:
	if _onboard_queue.is_empty():
		_onboard_busy = false
		return
	_onboard_busy = true
	# Wait until play is running, with no other hint or fly-past on screen.
	while get_tree().paused or hint_bubble.visible or _cinematic:
		await get_tree().create_timer(0.5, true).timeout
	show_hint(_onboard_queue.pop_front(), ONBOARD_SECONDS)
	await get_tree().create_timer(ONBOARD_SECONDS + 0.8, true).timeout
	_next_onboard()


func show_hint(text: String, duration: float) -> void:
	%HintLabel.text = text
	hint_bubble.visible = true
	hint_bubble.pivot_offset = hint_bubble.size * 0.5
	hint_bubble.scale = Vector2.ONE * 0.6
	hint_bubble.modulate.a = 1.0
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(hint_bubble, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hint_tween.tween_interval(duration)
	_hint_tween.tween_property(hint_bubble, "modulate:a", 0.0, 0.25)
	_hint_tween.tween_callback(func() -> void: hint_bubble.visible = false)


# --- Menus -----------------------------------------------------------------

func _setup_menus() -> void:
	_menus = [upgrades_menu, codex_menu, settings_menu, pause_menu, recap_menu, shop_menu, credits_menu, quests_menu, boost_menu, gear_menu] as Array[MenuPanel]
	upgrades_menu.gear_requested.connect(open_menu.bind(gear_menu))
	Gear.changed.connect(_update_badges)
	%QuestsButton.pressed.connect(open_menu.bind(quests_menu))
	Daily.changed.connect(_update_badges)
	recap_menu.closed.connect(_maybe_show_login)
	settings_menu.credits_requested.connect(open_menu.bind(credits_menu))
	%ShopButton.pressed.connect(open_menu.bind(shop_menu))
	shop_menu.gear_requested.connect(open_menu.bind(gear_menu))
	shop_menu.boost_upgrade_requested.connect(func() -> void:
		open_menu(boost_menu)
		boost_menu.show_upgrade())
	shop_menu.wardrobe_requested.connect(func() -> void:
		open_menu(codex_menu)
		codex_menu.show_tab(CodexMenu.Tab.WARDROBE))
	codex_menu.shop_requested.connect(func() -> void:
		open_menu(shop_menu)
		shop_menu.show_packs())
	shop_menu.gear_reveal_requested.connect(func(result: Dictionary) -> void:
		open_menu(gear_menu)
		gear_menu.show_reveal(result))
	for m in _menus:
		m.closed.connect(_on_menu_closed)
	%UpgradesButton.pressed.connect(open_menu.bind(upgrades_menu))
	%Gear.pressed.connect(open_menu.bind(settings_menu))
	# The "?" button is the help menu: the Codex, Field Manual first.
	%Help.pressed.connect(open_menu.bind(codex_menu))
	pause_menu.settings_requested.connect(open_menu.bind(settings_menu))


func open_menu(menu: MenuPanel) -> void:
	for m in _menus:
		if m != menu and m.is_open():
			m.visible = false  # swap without emitting closed (we stay paused)
	joystick.reset()
	get_tree().paused = true
	menu.open()


func any_menu_open() -> bool:
	if star_offer:
		return true
	for m in _menus:
		if m.is_open():
			return true
	return false


func _on_menu_closed() -> void:
	if not any_menu_open() and not welcome_popup.visible:
		get_tree().paused = false
	_update_badges()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_back_pressed()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back_pressed()


## Escape / Android back: close the open menu, or open the pause menu.
func _back_pressed() -> void:
	if star_offer:
		_close_star_offer()
		return
	if welcome_popup.visible:
		return
	for m in _menus:
		if m.is_open():
			m.close()
			return
	open_menu(pause_menu)


func _update_badges() -> void:
	_buy_dirty = true
	if not GameState.tutorial_done:
		# The tutorial wants eyes on the grill and counter, not on red dots.
		for b in [%Help, %ShopButton, %QuestsButton]:
			b.get_node("Badge").visible = false
		return
	_set_badge(%Help.get_node("Badge"), not GameState.codex_new.is_empty() or not GameState.field_manual_new.is_empty())
	_buy_dirty = true
	_set_badge(%ShopButton.get_node("Badge"), not GameState.hints_seen.has("shop_opened"))
	_set_badge(%QuestsButton.get_node("Badge"), Daily.has_claimable())


## Shows or hides a red dot; a dot that just appeared pops in.
func _set_badge(badge: Control, on: bool) -> void:
	if on and not badge.visible:
		badge.pivot_offset = badge.size * 0.5
		badge.scale = Vector2.ZERO
		badge.create_tween().tween_property(badge, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	badge.visible = on


# --- Welcome back ----------------------------------------------------------

func _setup_welcome() -> void:
	welcome_popup.visible = false
	%Collect.pressed.connect(_collect_offline.bind(1))
	%WatchAd.pressed.connect(func() -> void:
		if await AdsManager.show_rewarded("offline_x3"):
			_collect_offline(int(BalanceDB.get_global("ads", {}).get("offline_multiplier", 3))))
	# Resuming a backgrounded app can bring new offline earnings mid-session.
	SaveManager.offline_earnings_ready.connect(func(amount: int, secs: float) -> void:
		if not title_screen.visible:
			_show_welcome(amount, secs))


func _show_welcome(amount: int, seconds_away: float) -> void:
	# The amount counts up from zero.
	var amount_label: Label = %Amount
	amount_label.text = "You earned %s while away!" % MenuPanel.money(0)
	create_tween().tween_method(func(v: float) -> void:
		amount_label.text = "You earned %s while away!" % MenuPanel.money(roundi(v)),
		0.0, float(amount), 0.8).set_delay(0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var cap_h := Economy.offline_cap_hours()
	var away_text := "Away for %s" % format_duration(seconds_away)
	if seconds_away > cap_h * 3600.0:
		away_text += " (earnings cap: %s)" % format_duration(cap_h * 3600.0)
	var boosted := SaveManager.pending_offline_boosted
	if boosted >= 60.0:
		away_text += "\nYour %s boost covered %s of it!" % [Economy.ad_boost_text(), format_duration(boosted)]
	%Away.text = away_text
	%WatchAd.text = "Watch ad: ×%d" % int(BalanceDB.get_global("ads", {}).get("offline_multiplier", 3))
	_update_ad_buttons()
	for m in _menus:
		m.visible = false
	joystick.reset()
	welcome_popup.visible = true
	get_tree().paused = true
	var panel: Control = %Panel
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.7
	create_tween().tween_property(panel, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _collect_offline(multiplier: int) -> void:
	var from: Vector2 = (%Amount as Control).get_global_rect().get_center()
	welcome_popup.visible = false
	get_tree().paused = false
	var amount := SaveManager.collect_offline(multiplier)
	if amount > 0:
		show_toast("+" + MenuPanel.money(amount))
		_fly_coins_from(from, MAX_FLYING_COINS)
		EventBus.sfx_requested.emit("unlock")
	_show_recaps()


# --- Planets ------------------------------------------------------------------

## Launch button once the rocket is fueled (and the next planet exists).
## Planets are one-way: there's no flying back.
func _update_travel_buttons() -> void:
	var next := Rocket.next_planet()
	var launch: Button = %LaunchButton
	var was_visible := launch.visible
	launch.visible = GameState.planet_complete and not next.is_empty() and not _cinematic
	launch.text = "Launch to %s  ▶" % BalanceDB.planet_info(next).get("name", next)
	if launch.visible and not was_visible:
		_pulse_launch_button()
	_place_hint()


## Hints share the Launch button's spot, so they move up while it's showing.
func _place_hint() -> void:
	var up := HINT_LIFT if %LaunchButton.visible else 0.0
	hint_bubble.offset_top += _hint_lift - up
	hint_bubble.offset_bottom += _hint_lift - up
	_hint_lift = up


const HINT_LIFT := 160.0
var _hint_lift: float = 0.0


var _launch_pulse: Tween


## The Launch button pops in, then breathes gently until pressed.
func _pulse_launch_button() -> void:
	var launch: Button = %LaunchButton
	if _launch_pulse:
		_launch_pulse.kill()
	launch.pivot_offset = launch.size * 0.5
	launch.scale = Vector2.ONE * 0.6
	_launch_pulse = launch.create_tween()
	_launch_pulse.tween_property(launch, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_launch_pulse.tween_callback(func() -> void:
		_launch_pulse = launch.create_tween().set_loops()
		_launch_pulse.tween_property(launch, "scale", Vector2.ONE * 1.05, 0.6).set_trans(Tween.TRANS_SINE)
		_launch_pulse.tween_property(launch, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE))


# --- Cutscenes ---------------------------------------------------------------

var _cinematic: bool = false
var _caption: Label
var _caption_tween: Tween


## During a cutscene every HUD element fades away (and stops taking input);
## the fade-to-black overlay keeps working.
func _set_cinematic(on: bool) -> void:
	if on == _cinematic:
		return
	_cinematic = on
	joystick.reset()
	for c in get_children():
		if c is Control and c != %Fade and c != _caption:
			var ctl := c as Control
			if on:
				ctl.set_meta("mouse_filter", ctl.mouse_filter)
				ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			else:
				ctl.mouse_filter = ctl.get_meta("mouse_filter", ctl.mouse_filter)
			ctl.create_tween().tween_property(ctl, "modulate:a", 0.0 if on else 1.0, 0.3)
	if on and _launch_pulse:
		_launch_pulse.kill()
	_update_travel_buttons()


## A big centred caption ("3", "2", "1", "LIFT-OFF!") that pops in and fades.
func show_caption(text: String) -> void:
	if _caption == null:
		_caption = Label.new()
		_caption.name = "Caption"
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_caption.set_anchors_preset(Control.PRESET_FULL_RECT)
		_caption.offset_bottom = -1180  # up in the sky, clear of the rocket
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption.add_theme_color_override("font_color", Palette.CREAM)
		_caption.add_theme_color_override("font_outline_color", Palette.DINER_RED)
		_caption.add_theme_constant_override("outline_size", 34)
		add_child(_caption)
		move_child(_caption, %Fade.get_index())
	_caption.text = text
	_caption.add_theme_font_size_override("font_size", 120 if text.length() > 3 else 220)
	_caption.pivot_offset = _caption.size * Vector2(0.5, 0.5)
	_caption.scale = Vector2.ONE * 1.8
	_caption.modulate.a = 1.0
	if _caption_tween:
		_caption_tween.kill()
	# Pops in, holds (a countdown number stays until the next one), fades.
	var tw := _caption.create_tween()
	_caption_tween = tw
	tw.tween_property(_caption, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.65 if text.length() <= 3 else 0.9)
	tw.tween_property(_caption, "modulate:a", 0.0, 0.2)


## Coming in from the travel screen: fade up from black.
func _fade_in_on_arrival() -> void:
	if not Travel.arriving:
		return
	Travel.arriving = false
	%Fade.visible = true
	%Fade.modulate.a = 1.0
	var tw := (%Fade as Control).create_tween()  # keeps going if a menu pauses the game
	tw.tween_property(%Fade, "modulate:a", 0.0, 0.5).set_delay(0.1)
	tw.tween_callback(func() -> void: %Fade.visible = false)


func _update_rush_pill() -> void:
	var rush := get_tree().get_first_node_in_group("rush_manager") as RushManager
	var pill: Control = %RushPill
	pill.visible = rush != null and rush.active
	if pill.visible:
		var left := ceili(rush.time_left)
		%RushLabel.text = "%s %d:%02d" % [rush.display_name(), left / 60, left % 60]


# --- Rewarded ads ------------------------------------------------------------

## Ad buttons are hidden whenever no rewarded ad is loaded (doc rule). The
## boost button also shows while a boost runs or gems could buy one; it
## opens the Boost menu (watch an ad or spend gems to stack time).
func _update_ad_buttons() -> void:
	var ready := AdsManager.is_rewarded_ready()
	var left := Economy.boost_seconds_left()
	var boost: Button = %BoostButton
	var was_visible := boost.visible
	boost.visible = ready or left > 0 or _gems_can_boost()
	boost.disabled = false
	if boost.visible:
		_onboard("boost", "Tap Boost to multiply your earnings. Watch a video or spend Star Gems, and the time stacks!")
		if not was_visible and not _cinematic:
			_slide_in(boost)
	_boost_mult.text = Economy.ad_boost_text()
	boost.text = format_clock(left) if left > 0 else "BOOST"
	if not _boost_styles.is_empty() and (left > 0) != bool(boost.get_meta("active", false)):
		boost.set_meta("active", left > 0)
		_apply_boost_style(left > 0)
		# A little pop when it switches on or off.
		boost.pivot_offset = boost.size * 0.5
		boost.scale = Vector2.ONE * 1.12
		boost.create_tween().tween_property(boost, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_set_boost_pulse(boost.visible and left <= 0)
	%WatchAd.visible = ready
	if not ready and %VipOffer.visible and not AdsManager.is_showing():
		_slide_out(%VipOffer)


var _boost_pulse: Tween

const SIDE_TOP := 200.0     # just under the settings gear (top 72..172)
const SIDE_GAP := 36.0      # clear of the tag that sticks out above each button
const SIDE_HEIGHT := 132.0


## The right-edge buttons (Free crate, ×2 Boost, Weekend Diner, VIP tip)
## stack top to bottom under the settings gear, evenly spaced, whichever are
## showing. They hang from the top of the screen (below the notch) so they
## stay out of the way of the diner.
func _setup_side_stack() -> void:
	var at: int = %BoostButton.get_index()
	for c: Control in _side_buttons():
		at = mini(at, c.get_index())
	for c: Control in _side_buttons():
		c.visibility_changed.connect(_layout_side_buttons)
		move_child(c, at)   # a lower button is drawn over the one above it
		at = c.get_index() + 1
	_layout_side_buttons.call_deferred()


func _side_buttons() -> Array[Control]:
	var out: Array[Control] = []
	for c in [crate_button, %BoostButton, _weekend_button, %VipOffer]:
		if c != null:
			out.append(c)
	return out


func _layout_side_buttons() -> void:
	var top := SIDE_TOP + safe_insets.x
	for c: Control in _side_buttons():
		if not c.visible:
			continue
		c.anchor_top = 0.0
		c.anchor_bottom = 0.0
		var h := maxf(SIDE_HEIGHT if c != %VipOffer else 170.0, c.get_combined_minimum_size().y)
		c.offset_top = top
		c.offset_bottom = top + h
		top += h + SIDE_GAP


## While a boost is on offer but not running, the button gives a gentle
## "tap me" wiggle every few seconds.
func _set_boost_pulse(on: bool) -> void:
	var boost: Button = %BoostButton
	if on == (_boost_pulse != null):
		return
	if _boost_pulse:
		_boost_pulse.kill()
		_boost_pulse = null
		boost.scale = Vector2.ONE
		boost.rotation = 0.0
	if on:
		boost.pivot_offset = boost.size * 0.5
		_boost_pulse = boost.create_tween().set_loops()
		_boost_pulse.tween_interval(3.0)
		_boost_pulse.tween_property(boost, "scale", Vector2.ONE * 1.1, 0.15).set_trans(Tween.TRANS_SINE)
		_boost_pulse.parallel().tween_property(boost, "rotation", 0.08, 0.15)
		_boost_pulse.tween_property(boost, "rotation", -0.08, 0.15)
		_boost_pulse.tween_property(boost, "rotation", 0.0, 0.15)
		_boost_pulse.parallel().tween_property(boost, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_SINE)


func _gems_can_boost() -> bool:
	for opt: Dictionary in Economy.boost_gem_options():
		if GameState.gems >= int(opt["gems"]):
			return true
	return false


## 2:59 under an hour, 1:02:03 above.
static func format_clock(seconds: int) -> String:
	if seconds >= 3600:
		return "%d:%02d:%02d" % [seconds / 3600, (seconds / 60) % 60, seconds % 60]
	return "%d:%02d" % [seconds / 60, seconds % 60]


# --- Ad buttons --------------------------------------------------------------------

const AD_GOLD := Color(1, 0.788235, 0.235294, 1)
const AD_TEAL := Color(0.180392, 0.768627, 0.713726, 1)
const AD_LEFT := 32.0
var _boost_styles: Dictionary = {}  # "idle" / "active" -> StyleBoxFlat
var _boost_tag: Label
var _boost_mult: Label


## The ×2 Boost button (gold with a red "▶ AD" tag; teal with "ON" and a
## countdown while a boost runs): a coin and the multiplier over the word.
## The VIP tip offer (purple, with a shrinking timer bar) stacks below it.
func _style_ad_buttons() -> void:
	var boost: Button = %BoostButton
	boost.anchor_left = 1.0
	boost.anchor_right = 1.0
	boost.anchor_top = 0.5
	boost.anchor_bottom = 0.5
	boost.offset_left = -AD_LEFT - 184.0
	boost.offset_right = -AD_LEFT
	boost.offset_top = -280.0
	boost.offset_bottom = -100.0
	boost.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_boost_styles["idle"] = _ad_style(AD_GOLD)
	_boost_styles["active"] = _ad_style(AD_TEAL)
	for sb: StyleBoxFlat in _boost_styles.values():
		_make_room_for_picture(sb)
	var coin := CoinArt.new()
	coin.custom_minimum_size = Vector2(66, 66)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := _dress_side_button(boost, coin)
	_boost_mult = Label.new()
	_boost_mult.name = "Multiplier"
	_boost_mult.text = Economy.ad_boost_text()
	_boost_mult.add_theme_font_override("font", Fonts.heavy)
	_boost_mult.add_theme_font_size_override("font_size", 52)
	_boost_mult.add_theme_color_override("font_color", Color.WHITE)
	_boost_mult.add_theme_color_override("font_outline_color", Palette.DARK)
	_boost_mult.add_theme_constant_override("outline_size", 14)
	row.add_child(_boost_mult)
	_boost_tag = _ad_tag(boost, "▶ AD", Palette.DINER_RED)
	_apply_boost_style(false)
	var vip: Button = %VipOffer
	vip.anchor_left = 1.0
	vip.anchor_right = 1.0
	vip.anchor_top = 0.5
	vip.anchor_bottom = 0.5
	vip.offset_left = -AD_LEFT - 184.0
	vip.offset_right = -AD_LEFT
	vip.offset_top = -80.0
	vip.offset_bottom = 90.0
	vip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	vip.add_theme_font_size_override("font_size", 30)
	vip.autowrap_mode = TextServer.AUTOWRAP_OFF
	var vs := _ad_style(Color("#8E5BD6"))
	vs.content_margin_bottom = 26.0
	for state in ["normal", "hover", "pressed", "disabled"]:
		vip.add_theme_stylebox_override(state, vs)
	_ad_tag(vip, "▶ AD", Palette.DINER_RED)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		vip.add_theme_color_override(c, Color.WHITE)
	vip.add_theme_constant_override("outline_size", 6)
	vip.add_theme_color_override("font_outline_color", Color("#4B2A7A"))
	var bar := ProgressBar.new()
	bar.name = "Timer"
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 26
	bar.offset_right = -26
	bar.offset_top = -24
	bar.offset_bottom = -14
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.15)
	track.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#6A4C93")
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	vip.add_child(bar)


func _ad_style(base: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = base
	sb.border_width_bottom = 7
	sb.border_color = base.darkened(0.25)
	sb.set_corner_radius_all(34)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 18
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.18)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb


## A side button's own text goes under its picture.
func _make_room_for_picture(sb: StyleBoxFlat) -> void:
	sb.content_margin_top = 80.0
	sb.content_margin_bottom = 14.0
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0


## Puts a picture above a side button's text. Returns the row it sits in.
func _dress_side_button(b: Button, picture: Control) -> HBoxContainer:
	b.add_theme_font_override("font", Fonts.heavy)
	b.add_theme_font_size_override("font_size", 29)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.anchor_right = 1.0
	row.offset_top = 13.0
	row.offset_bottom = 85.0
	b.add_child(row)
	row.add_child(picture)
	return row


## A small coloured tag pinned to the top-left corner of an ad button.
func _ad_tag(parent: Control, text: String, color: Color) -> Label:
	var tag := Label.new()
	tag.name = "Tag"
	tag.text = text
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_font_size_override("font_size", 22)
	tag.add_theme_color_override("font_color", Color.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	tag.add_theme_stylebox_override("normal", sb)
	tag.position = Vector2(-8, -16)
	parent.add_child(tag)
	return tag


func _apply_boost_style(active: bool) -> void:
	var boost: Button = %BoostButton
	var sb: StyleBoxFlat = _boost_styles["active" if active else "idle"]
	for state in ["normal", "hover", "pressed", "disabled"]:
		boost.add_theme_stylebox_override(state, sb)
	var text_col := Color.WHITE if active else Palette.DARK
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		boost.add_theme_color_override(c, text_col)
	if _boost_tag:
		_boost_tag.text = "ON" if active else "▶ AD"
		(_boost_tag.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Palette.DARK if active else Palette.DINER_RED


## Slides a left-edge button in from off-screen, with a small overshoot.
## Slides a side card in from its own edge (left- or right-anchored).
func _slide_in(c: Control) -> void:
	var to := c.offset_left
	var w := c.offset_right - c.offset_left
	var off := _offscreen_left(c, w)
	c.offset_left = off
	c.offset_right = off + w
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "offset_left", to, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "offset_right", to + w, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _slide_out(c: Control) -> void:
	var from := c.offset_left
	var w := c.offset_right - c.offset_left
	var off := _offscreen_left(c, w)
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "offset_left", off, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "offset_right", off + w, 0.25).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		c.visible = false
		c.offset_left = from
		c.offset_right = from + w)


func _offscreen_left(c: Control, w: float) -> float:
	return 20.0 if c.anchor_left >= 1.0 else -w - 20.0


# --- Button styling ------------------------------------------------------------

const ICON_COLOR := Color(1, 0.956863, 0.878431, 1)


## The bottom bar spans the screen with even margins on a soft dark dock;
## its buttons share the width equally (4 or 5 of them) and their badges sit
## inside the top-right corner, gold with a white ring.
func _layout_bottom_bar() -> void:
	var bar: HBoxContainer = %BottomBar
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 36.0
	bar.offset_right = -36.0
	bar.offset_top = -196.0
	bar.offset_bottom = -64.0
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 14)
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = AD_GOLD
	badge_sb.set_border_width_all(4)
	badge_sb.border_color = Color.WHITE
	badge_sb.set_corner_radius_all(16)
	badge_sb.shadow_color = Color(0, 0, 0, 0.25)
	badge_sb.shadow_size = 3
	for b in bar.get_children():
		if not (b is Button):
			continue
		var btn := b as Button
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 132)
		btn.clip_text = true
		var badge := btn.get_node_or_null("Badge") as Control
		if badge:
			badge.anchor_left = 1.0
			badge.anchor_right = 1.0
			badge.anchor_top = 0.0
			badge.anchor_bottom = 0.0
			badge.offset_left = -38.0
			badge.offset_right = -8.0
			badge.offset_top = 8.0
			badge.offset_bottom = 38.0
			badge.add_theme_stylebox_override("panel", badge_sb)
	var help_badge := get_node_or_null("%Help/Badge") as Control
	if help_badge:
		help_badge.add_theme_stylebox_override("panel", badge_sb)
	# The dock: a rounded dark strip just behind the buttons.
	var dock := Panel.new()
	dock.name = "BottomDock"
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.08, 0.09, 0.18, 0.45)
	dsb.set_corner_radius_all(44)
	dock.add_theme_stylebox_override("panel", dsb)
	dock.anchor_left = 0.0
	dock.anchor_right = 1.0
	dock.anchor_top = 1.0
	dock.anchor_bottom = 1.0
	dock.offset_left = 22.0
	dock.offset_right = -22.0
	dock.offset_top = -210.0
	dock.offset_bottom = -50.0
	add_child(dock)
	move_child(dock, bar.get_index())


## Bottom-bar buttons get a drawn icon above a smaller label; the "?" and
## settings buttons become round.
func _style_buttons() -> void:
	_layout_bottom_bar()
	var icons := {"UpgradesButton": "upgrades", "QuestsButton": "quests",
		"ShopButton": "shop"}
	for button_name: String in icons:
		var b := get_node_or_null("%" + button_name) as Button
		if b == null:
			continue
		b.add_theme_font_size_override("font_size", 31)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			if sb:
				sb.content_margin_top += 50.0
				sb.content_margin_bottom = maxf(4.0, sb.content_margin_bottom - 8.0)
				# Narrow side padding so "Upgrades" fits five across.
				sb.content_margin_left = 6.0
				sb.content_margin_right = 6.0
				b.add_theme_stylebox_override(state, sb)
		var icon := Control.new()
		icon.name = "Icon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.anchor_left = 0.5
		icon.anchor_right = 0.5
		icon.offset_left = -28
		icon.offset_right = 28
		icon.offset_top = 14
		icon.offset_bottom = 70
		var kind: String = icons[button_name]
		icon.draw.connect(func() -> void: _draw_icon(icon, kind))
		b.add_child(icon)
		var badge := b.get_node_or_null("Badge")
		if badge:
			b.move_child(badge, -1)
	for round_name in ["Gear", "Help"]:
		var rb := get_node_or_null("%" + round_name) as Button
		if rb == null:
			continue
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var sb := rb.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			if sb:
				sb.set_corner_radius_all(60)
				rb.add_theme_stylebox_override(state, sb)


func _draw_icon(c: Control, kind: String) -> void:
	var s := c.size
	var m := s * 0.5
	var col := ICON_COLOR
	match kind:
		"upgrades":
			# An arrow pointing up.
			c.draw_colored_polygon(PackedVector2Array([Vector2(m.x, 4), Vector2(s.x - 6, m.y + 2), Vector2(6, m.y + 2)]), col)
			c.draw_rect(Rect2(m.x - 9, m.y, 18, s.y * 0.44), col)
		"codex":
			# An open book.
			c.draw_colored_polygon(PackedVector2Array([Vector2(4, 10), Vector2(m.x - 2, 16), Vector2(m.x - 2, s.y - 6), Vector2(4, s.y - 12)]), col)
			c.draw_colored_polygon(PackedVector2Array([Vector2(s.x - 4, 10), Vector2(m.x + 2, 16), Vector2(m.x + 2, s.y - 6), Vector2(s.x - 4, s.y - 12)]), col)
		"quests":
			# A five-pointed star.
			var pts := PackedVector2Array()
			for i in 10:
				var r := 26.0 if i % 2 == 0 else 11.0
				var a := -PI * 0.5 + i * PI / 5.0
				pts.append(m + Vector2(cos(a), sin(a)) * r)
			c.draw_colored_polygon(pts, col)
		"shop":
			# A shopping bag with a handle.
			c.draw_rect(Rect2(8, 18, s.x - 16, s.y - 22), col)
			c.draw_arc(Vector2(m.x, 18), 12, PI, TAU, 16, col, 5.0)


# --- Star Gems ---------------------------------------------------------------

const GEM_COLOR := Color(0.454902, 0.866667, 0.94902, 1)
var _gems_label: Label


## The gold coin beside the credits gets an embossed ₡ and a shine, so the
## number itself can drop the symbol (the coin says what it is).
func _dress_coin(c: Control) -> void:
	var shine := Panel.new()
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.35)
	sb.set_corner_radius_all(40)
	shine.add_theme_stylebox_override("panel", sb)
	shine.anchor_left = 0.2
	shine.anchor_top = 0.14
	shine.anchor_right = 0.48
	shine.anchor_bottom = 0.3
	c.add_child(shine)
	var sym := Label.new()
	sym.text = str(BalanceDB.get_global("currency_symbol", "₡"))
	sym.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sym.set_anchors_preset(Control.PRESET_FULL_RECT)
	sym.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sym.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sym.add_theme_font_size_override("font_size", roundi(c.custom_minimum_size.y * 0.62) if c.custom_minimum_size.y > 0 else 32)
	sym.add_theme_color_override("font_color", Color("#B7791F"))
	c.add_child(sym)


## A teal diamond and the gem count, beside the credits.
func _setup_gems() -> void:
	_dress_coin(coin_icon)
	var box: HBoxContainer = credits_label.get_parent()
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(6, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	var icon := Control.new()
	icon.name = "GemIcon"
	icon.custom_minimum_size = Vector2(40, 48)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		var s := icon.size
		icon.draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5, 0), Vector2(s.x, s.y * 0.4),
			Vector2(s.x * 0.5, s.y), Vector2(0, s.y * 0.4)]), GEM_COLOR)
		icon.draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.5, 0), Vector2(s.x * 0.78, s.y * 0.4),
			Vector2(s.x * 0.22, s.y * 0.4)]), Color(1, 1, 1, 0.55)))
	box.add_child(icon)
	_gems_label = Label.new()
	_gems_label.name = "GemsLabel"
	_gems_label.add_theme_font_size_override("font_size", 42)
	_gems_label.add_theme_color_override("font_color", GEM_COLOR)
	_gems_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(_gems_label)
	_update_gems()


func _update_gems() -> void:
	if _gems_label == null:
		return
	var changed := _gems_label.text != format_number(GameState.gems) and not _gems_label.text.is_empty()
	_gems_label.text = format_number(GameState.gems)
	if changed:
		_gems_label.pivot_offset = _gems_label.size * 0.5
		_gems_label.scale = Vector2.ONE * 1.35
		_gems_label.create_tween().tween_property(_gems_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Species with "ad_tip_multiplier" (the VIP) offer a rewarded ad for a
## prize rolled from ads.vip_prizes: a tip (a few minutes of income), a
## jackpot (lots of income), Star Gems or a Gear Crate. The purple card
## slides in on the right, under the Boost button, with a shrinking timer bar.
func _maybe_offer_vip(species_id: String, amount: int) -> void:
	var mult := float(BalanceDB.get_species(species_id).get("ad_tip_multiplier", 0.0))
	if mult <= 1.0 or not AdsManager.is_rewarded_ready():
		return
	# Worth a video: at least a few minutes of the diner's income, not just
	# the VIP's own (small) tip times three.
	_vip_prize = roll_vip_prize()
	var offer: Button = %VipOffer
	match str(_vip_prize.get("type", "cash")):
		"gems":
			_vip_bonus = 0
			offer.text = "%s\n+%d Gems" % [_vip_prize.get("title", "VIP gift"), int(_vip_prize.get("amount", 10))]
		"gear":
			_vip_bonus = 0
			offer.text = "%s\n%s" % [_vip_prize.get("title", "VIP gift"), Gear.crate(str(_vip_prize.get("crate", "gear_crate"))).get("name", "Gear Crate")]
		_:
			var minutes := float(_vip_prize.get("minutes", BalanceDB.get_global("ads", {}).get("vip_offer_minutes", 3.0)))
			_vip_bonus = maxi(roundi(amount * (mult - 1.0)), Daily.credits_for(minutes))
			offer.text = "%s\n+%s" % [_vip_prize.get("title", "VIP tip"), MenuPanel.money(_vip_bonus)]
	var secs := float(BalanceDB.get_global("ads", {}).get("vip_offer_seconds", 8.0))
	if not offer.visible:
		_slide_in(offer)
	offer.visible = true
	if _vip_tween:
		_vip_tween.kill()
	_vip_tween = create_tween()
	var bar := offer.get_node_or_null("Timer") as ProgressBar
	if bar:
		bar.value = 1.0
		_vip_tween.tween_property(bar, "value", 0.0, secs)
	else:
		_vip_tween.tween_interval(secs)
	_vip_tween.tween_callback(func() -> void: _slide_out(offer))


func _watch_vip() -> void:
	%VipOffer.visible = false
	if _vip_tween:
		_vip_tween.kill()
	var bonus := _vip_bonus
	var prize := _vip_prize
	_vip_bonus = 0
	_vip_prize = {}
	if prize.is_empty() or not await AdsManager.show_rewarded("vip_tip"):
		return
	match str(prize.get("type", "cash")):
		"gems":
			var gems := int(prize.get("amount", 10))
			GameState.add_gems(gems)
			show_toast("VIP gift! +%d Star Gems" % gems)
		"gear":
			var got := Gear.open_crate(str(prize.get("crate", "gear_crate")))
			if not got.is_empty():
				open_menu(gear_menu)
				gear_menu.show_reveal(got)
		_:
			if bonus > 0:
				GameState.add_credits(bonus)
				show_toast("%s! +%s" % [prize.get("title", "VIP tip"), MenuPanel.money(bonus)])


# --- Star Token video ----------------------------------------------------------
# Every few minutes of play (at random, ads.star_offer) a pop-up offers a Star
# Token for a video. It waits for a quiet moment and never shows once the
# Boost upgrade, the only thing tokens buy, is at its maximum.

var star_offer: Control
var _star_wait: float = -1.0


func _tick_star_offer(delta: float) -> void:
	if not SaveManager.enabled or get_tree().paused:
		return
	if _star_wait < 0.0:
		var cfg: Dictionary = BalanceDB.get_global("ads", {}).get("star_offer", {})
		_star_wait = randf_range(float(cfg.get("min_minutes", 4.0)), float(cfg.get("max_minutes", 8.0))) * 60.0
	_star_wait = maxf(0.0, _star_wait - delta)
	if _star_wait <= 0.0 and joystick._value == Vector2.ZERO and maybe_offer_star():
		_star_wait = -1.0


## Shows the pop-up if this is a good moment. Returns true if it's showing.
func maybe_offer_star() -> bool:
	if any_menu_open() or get_tree().paused or _cinematic or title_screen.visible or welcome_popup.visible \
			or notif_ask or hint_bubble.visible or %VipOffer.visible or not GameState.tutorial_done \
			or GameState.ad_boost_upgrade_cost() < 0 or not AdsManager.is_rewarded_ready():
		return false
	var tokens := int(BalanceDB.get_global("ads", {}).get("star_offer", {}).get("tokens", 1))
	star_offer = Control.new()
	star_offer.name = "StarOffer"
	star_offer.theme = load("res://assets/ui/theme.tres")
	star_offer.process_mode = Node.PROCESS_MODE_ALWAYS
	star_offer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	star_offer.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.12, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	star_offer.add_child(dim)
	var card := PanelContainer.new()
	var face := StyleBoxFlat.new()  # no margins: the picture fills the top edge
	face.bg_color = Color("#FFFBF2")
	face.set_corner_radius_all(StarOfferArt.RADIUS)
	face.shadow_color = Color(0.04, 0.03, 0.12, 0.45)
	face.shadow_size = 22
	card.add_theme_stylebox_override("panel", face)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(780, 0)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	star_offer.add_child(card)
	var stack := VBoxContainer.new()
	card.add_child(stack)
	var pic := StarOfferArt.new()
	pic.tokens = tokens
	pic.custom_minimum_size = Vector2(0, 310)
	stack.add_child(pic)
	var body := MarginContainer.new()
	for side: String in ["left", "right", "bottom"]:
		body.add_theme_constant_override("margin_" + side, 44)
	body.add_theme_constant_override("margin_top", 22)
	stack.add_child(body)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	body.add_child(col)
	var need := GameState.ad_boost_upgrade_cost()
	var short := need - GameState.star_tokens
	var title := Label.new()
	title.text = "Free Star Token!" if tokens == 1 else "%d Free Star Tokens!" % tokens
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override("font_size", 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var meter := StarOfferArt.Meter.new()
	meter.have = GameState.star_tokens
	meter.need = need
	meter.custom_minimum_size = Vector2(0, 82)
	col.add_child(meter)
	var note := Label.new()
	note.text = "You can upgrade your Boost now!" if short <= 0 else "%d more to upgrade your Boost" % short
	note.theme_type_variation = &"MutedLabel"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	var watch := Button.new()
	watch.name = "Watch"
	watch.text = "▶  Watch video"
	watch.custom_minimum_size = Vector2(0, 124)
	watch.add_theme_font_size_override("font_size", 44)
	UpgradesMenu.style_buy_button(watch, Color("#58B947"))
	watch.pressed.connect(_watch_star.bind(tokens))
	col.add_child(watch)
	var no := Button.new()
	no.name = "No"
	no.text = "No thanks"
	no.theme_type_variation = &"ToggleButton"
	no.custom_minimum_size = Vector2(0, 100)
	no.pressed.connect(_close_star_offer)
	col.add_child(no)
	joystick.reset()
	add_child(star_offer)
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	card.scale = Vector2(0.8, 0.8)
	star_offer.create_tween().tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().paused = true
	EventBus.sfx_requested.emit("popup")
	return true


func _close_star_offer() -> void:
	if star_offer:
		star_offer.queue_free()
		star_offer = null
		_on_menu_closed()


func _watch_star(tokens: int) -> void:
	_close_star_offer()
	if await AdsManager.show_rewarded("star_token"):
		GameState.add_star_tokens(tokens)
		show_toast("+%d Star Token%s!" % [tokens, "" if tokens == 1 else "s"])


## Picks a VIP prize by weight (ads.vip_prizes). Tests can set
## `vip_prize_override` to force one.
var vip_prize_override: Dictionary = {}

func roll_vip_prize() -> Dictionary:
	if not vip_prize_override.is_empty():
		return vip_prize_override
	var prizes: Array = BalanceDB.get_global("ads", {}).get("vip_prizes", [])
	if prizes.is_empty():
		return {"type": "cash", "title": "VIP tip"}
	var total := 0.0
	for p: Dictionary in prizes:
		total += float(p.get("weight", 1.0))
	var pick := randf() * total
	for p: Dictionary in prizes:
		pick -= float(p.get("weight", 1.0))
		if pick <= 0.0:
			return p
	return prizes.back()


# --- Debug -----------------------------------------------------------------

## Test tools show in debug builds, and on the web build when the page is
## opened with "?dev" in the address (e.g. .../Orbit-Eats/?dev=1).
static func dev_mode() -> bool:
	if OS.is_debug_build():
		return true
	if OS.has_feature("web") and ClassDB.class_exists("JavaScriptBridge"):
		var q: Variant = JavaScriptBridge.eval("window.location.search", true)
		return q != null and str(q).contains("dev")
	return false


## Test helper: a grid of every planet; tapping one flies there straight away
## (ignores unlock order; each planet keeps its own saved progress).
func _open_planet_picker() -> void:
	var old := get_node_or_null("PlanetPicker")
	if old:
		old.queue_free()
	var shade := ColorRect.new()
	shade.name = "PlanetPicker"
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	shade.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Go to planet (test)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	var ids := BalanceDB.planet_ids()
	for i in ids.size():
		var id: String = ids[i]
		var b := Button.new()
		b.name = "Go_" + id
		var nm := str(BalanceDB.planet_info(id).get("name", id.capitalize()))
		b.text = "%d. %s" % [i + 1, nm]
		b.custom_minimum_size = Vector2(360, 76)
		b.add_theme_font_size_override("font_size", 30)
		if id == GameState.current_planet:
			b.text += "  (here)"
			b.disabled = true
		b.pressed.connect(func() -> void:
			shade.queue_free()
			Travel.begin(get_tree(), id))
		grid.add_child(b)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(0, 76)
	close.add_theme_font_size_override("font_size", 30)
	close.pressed.connect(shade.queue_free)
	box.add_child(close)

func _setup_debug() -> void:
	debug_panel.visible = false
	debug_button.visible = dev_mode()
	debug_button.pressed.connect(func() -> void: debug_panel.visible = not debug_panel.visible)
	%AddSmall.pressed.connect(func() -> void: GameState.add_credits(1000))
	%AddBig.pressed.connect(func() -> void: GameState.add_credits(10000))
	%AddHuge.pressed.connect(func() -> void: GameState.add_credits(5_000_000_000))
	%SpawnCustomer.pressed.connect(func() -> void: EventBus.debug_spawn_customer_requested.emit())
	%TimeScale.pressed.connect(_toggle_time_scale)
	%UnlockNext.pressed.connect(func() -> void: EventBus.debug_unlock_next_requested.emit())
	%SkipHour.pressed.connect(func() -> void: SaveManager.debug_skip_time(3600))
	%AdFill.pressed.connect(func() -> void:
		var mock := AdsManager.backend as MockAdBackend
		if mock:
			mock.fill = not mock.fill
			%AdFill.text = "Ad fill: %s" % ("on" if mock.fill else "off"))
	%StartRush.pressed.connect(func() -> void: EventBus.debug_rush_requested.emit())
	var weekend_debug := Button.new()
	weekend_debug.text = "Weekend event: open"
	(%StartRush as Button).get_parent().add_child(weekend_debug)
	weekend_debug.pressed.connect(func() -> void:
		WeekendEvent.debug_open = not WeekendEvent.debug_open
		weekend_debug.text = "Weekend event: %s" % ("forced open" if WeekendEvent.debug_open else "open")
		_update_weekend_button())
	# Cycle which weekend map is on (this weekend's, then each map in turn).
	var weekend_map := Button.new()
	weekend_map.text = "Weekend map: this weekend's"
	(%StartRush as Button).get_parent().add_child(weekend_map)
	weekend_map.pressed.connect(func() -> void:
		if WeekendEvent.inside():
			return
		var ids: Array[String] = [""]
		for m: Dictionary in WeekendEvent.maps():
			ids.append(str(m["id"]))
		var i := (ids.find(WeekendEvent.debug_map) + 1) % ids.size()
		WeekendEvent.debug_map = ids[i]
		GameState.weekend = {}  # start the picked map fresh
		weekend_map.text = "Weekend map: %s" % (WeekendEvent.map_name() if i > 0 else "this weekend's")
		_update_weekend_button())
	# Start this planet over. Asks for a second tap, as it can't be undone.
	var restart := Button.new()
	restart.name = "RestartPlanet"
	restart.text = "Restart this planet"
	(%StartRush as Button).get_parent().add_child(restart)
	restart.pressed.connect(func() -> void:
		if WeekendEvent.inside():
			return
		if not restart.has_meta("sure"):
			restart.set_meta("sure", true)
			restart.text = "Tap again to restart"
			await get_tree().create_timer(3.0, true, false, true).timeout
			if is_instance_valid(restart):
				restart.remove_meta("sure")
				restart.text = "Restart this planet"
			return
		GameState.restart_planet()
		SaveManager.save_game()
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/planets/%s.tscn" % GameState.current_planet))
	var pick_planet := Button.new()
	pick_planet.name = "PickPlanet"
	pick_planet.text = "Go to planet…"
	(%StartRush as Button).get_parent().add_child(pick_planet)
	pick_planet.pressed.connect(func() -> void:
		debug_panel.visible = false
		_open_planet_picker())
	%NextPlanet.pressed.connect(func() -> void:
		var next := str(BalanceDB.get_planet_value("next_planet", ""))
		if bool(BalanceDB.planet_info(next).get("available", false)):
			Travel.begin(get_tree(), next)
		else:
			show_toast("No next planet yet"))
	%DebugCosmetics.pressed.connect(func() -> void:
		for c: Dictionary in Cosmetics.defs():
			GameState.cosmetics[str(c["id"])] = true
		%DebugPanel.visible = false
		open_menu(codex_menu)
		codex_menu.show_tab(CodexMenu.Tab.WARDROBE))
	%DebugNextDay.pressed.connect(func() -> void:
		Daily.debug_day_offset += 1
		show_toast("It's tomorrow: new quests and a login reward")
		_update_badges())
	%DebugWeekly.pressed.connect(func() -> void:
		WeeklyEvents.debug_week_offset += 1
		var ev := WeeklyEvents.current()
		show_toast("Weekly event: %s on %s" % [ev.get("name", ""), BalanceDB.planet_info(str(ev.get("planet", ""))).get("name", "")])
		_update_weekly_pill()
		_update_travel_buttons()
		_update_badges())
	%TestInterstitial.pressed.connect(func() -> void:
		if not await AdsManager.show_interstitial("debug"):
			show_toast("Interstitial blocked by the ad rules"))
	%ResetSave.pressed.connect(func() -> void:
		Engine.time_scale = 1.0
		get_tree().paused = false
		SaveManager.reset_save()
		get_tree().reload_current_scene())


func _toggle_time_scale() -> void:
	Engine.time_scale = 4.0 if is_equal_approx(Engine.time_scale, 1.0) else 1.0
	%TimeScale.text = "Time x%d" % roundi(Engine.time_scale)


# --- Toasts, credits, goal ---------------------------------------------------

func show_toast(text: String) -> void:
	if _cinematic:
		return  # nothing pops up over a cutscene
	_toasts.append(text)
	# Don't let a burst of unlocks build a long backlog.
	while _toasts.size() > 2:
		_toasts.pop_front()
	if not _toast_busy:
		_next_toast()


func _next_toast() -> void:
	if _toasts.is_empty():
		_toast_busy = false
		toast_panel.visible = false
		return
	_toast_busy = true
	toast_label.text = _toasts.pop_front()
	toast_panel.visible = true
	toast_panel.pivot_offset = toast_panel.size * 0.5
	toast_panel.scale = Vector2.ONE * 0.6
	toast_panel.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(toast_panel, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(TOAST_TIME)
	tw.tween_property(toast_panel, "modulate:a", 0.0, 0.25)
	tw.tween_callback(_next_toast)


func _on_credits_changed(credits: int, delta: int) -> void:
	_target_credits = credits
	if delta > 0:
		coin_icon.pivot_offset = coin_icon.size * 0.5
		coin_icon.scale = Vector2.ONE * 1.35
		create_tween().tween_property(coin_icon, "scale", Vector2.ONE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_shown_credits = float(credits)
		_update_credits_text()
	_update_badges()


func _on_goal_changed(text: String, progress: float) -> void:
	# Long goals use a smaller font so they stay on one line (measured, so
	# capitals and wide letters fit too).
	var font := 36 if text.length() <= 30 else (31 if text.length() <= 36 else 27)
	var avail := goal_label.size.x - 8.0
	var f := goal_label.get_theme_font("font")
	if avail > 50.0 and f:
		for fs in [36, 33, 30, 28, 26, 24, 22]:
			font = fs
			if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= avail:
				break
	goal_label.add_theme_font_size_override("font_size", font)
	if goal_label.text != text and not goal_label.text.is_empty():
		# New goal: a little pop so the player notices it changed.
		var goal: Control = goal_label.get_parent().get_parent()
		goal.pivot_offset = goal.size * 0.5
		goal.scale = Vector2.ONE * 1.08
		goal.create_tween().tween_property(goal, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	goal_label.text = text
	goal_bar.visible = progress >= 0.0
	goal_bar.value = clampf(progress, 0.0, 1.0)


## Tutorial prompts only show while the game is actually running, never
## through the title screen, intro card or menus.
func _update_tutorial_visibility() -> void:
	var running := not get_tree().paused
	tutorial_panel.visible = running and not _tutorial_text.is_empty()
	tutorial_hand.visible = running and _tutorial_hand


func _process(delta: float) -> void:
	_update_tutorial_visibility()
	_tick_star_offer(delta)
	_buy_pulse_cd = maxf(0.0, _buy_pulse_cd - delta)
	if _buy_dirty:
		_update_upgrades_count()
	if %RushPill.visible and Engine.get_process_frames() % 20 == 0:
		_update_rush_pill()
	if Economy.boost_seconds_left() > 0 and Engine.get_process_frames() % 15 == 0:
		_update_ad_buttons()
	if not is_equal_approx(_shown_credits, float(_target_credits)):
		_shown_credits = move_toward(_shown_credits, float(_target_credits),
			maxf(1.0, absf(_target_credits - _shown_credits) * 8.0 * delta))
		_update_credits_text()


func _update_credits_text() -> void:
	credits_label.text = HUD.format_number(roundi(_shown_credits))


static func format_duration(seconds: float) -> String:
	var total_min := floori(seconds / 60.0)
	var h := total_min / 60
	var m := total_min % 60
	if h >= 24:
		return "%dd %dh" % [h / 24, h % 24]
	if h > 0:
		return "%dh" % h if m == 0 else "%dh %dm" % [h, m]
	return "%dm" % m


const SHORT_FROM := 100000
const SHORT_UNITS := ["", "K", "M", "B", "T", "Qa", "Qi"]


## Numbers for display: "12,345" below 100,000, then short with three
## significant digits ("123K", "1.23M", "45.6B").
static func format_number(n: int) -> String:
	if absi(n) < SHORT_FROM:
		return format_full(n)
	var v := absf(float(n))
	var unit := 0
	while v >= 1000.0 and unit < SHORT_UNITS.size() - 1:
		v /= 1000.0
		unit += 1
	# Round down so "999.9K" never shows as "1000K".
	var text: String
	if v >= 100.0:
		text = str(floori(v))
	elif v >= 10.0:
		text = ("%.1f" % (floorf(v * 10.0) / 10.0)).rstrip("0").rstrip(".")
	else:
		text = ("%.2f" % (floorf(v * 100.0) / 100.0)).rstrip("0").rstrip(".")
	return ("-" if n < 0 else "") + text + SHORT_UNITS[unit]


## Always the full number with thousands separators.
static func format_full(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# --- Weekly events -------------------------------------------------------------

var _weekly_pill: PanelContainer
var _weekly_label: Label


func _setup_weekly() -> void:
	# Small teal pill while on the event planet.
	_weekly_pill = PanelContainer.new()
	_weekly_pill.name = "WeeklyPill"
	_weekly_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.180392, 0.768627, 0.713726, 0.92)
	sb.set_corner_radius_all(24)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_weekly_pill.add_theme_stylebox_override("panel", sb)
	# Left side, just under the goal bar and above the toast row.
	_weekly_pill.position = Vector2(32, 312)
	_weekly_label = Label.new()
	_weekly_label.add_theme_font_size_override("font_size", 32)
	_weekly_label.add_theme_color_override("font_color", Color.WHITE)
	_weekly_pill.add_child(_weekly_label)
	add_child(_weekly_pill)
	move_child(_weekly_pill, %RushPill.get_index())
	WeeklyEvents.progress_changed.connect(func(_p: int, _t: int) -> void: _update_weekly_pill())
	# A finished event pays out at once (WeeklyEvents claims it).
	WeeklyEvents.claimed.connect(func(ev: Dictionary) -> void:
		show_toast("Weekly event complete! Unlocked: %s! Wear it from the ? menu (Wardrobe)." % ev.get("reward", {}).get("name", "reward"))
		EventBus.sfx_requested.emit("unlock")
		_update_weekly_pill())
	# Older saves can hold a finished event that was never claimed.
	if WeeklyEvents.can_claim():
		WeeklyEvents.claim.call_deferred()
	_update_weekly_pill()
	if WeeklyEvents.should_announce():
		var ev := WeeklyEvents.current()
		_announce_weekly.call_deferred("Weekly event: %s! %s." % [ev.get("name", ""), WeeklyEvents.goal_text(ev)])


func _announce_weekly(text: String) -> void:
	await get_tree().create_timer(1.5).timeout
	show_toast(text)


func _update_weekly_pill() -> void:
	if _weekly_pill == null:
		return
	var ev := WeeklyEvents.current()
	_weekly_pill.visible = WeeklyEvents.is_active_here() and not WeeklyEvents.is_claimed()
	if not _weekly_pill.visible:
		return
	_weekly_label.text = "%s  %s" % [ev.get("name", ""), WeeklyEvents.progress_text()]


# --- Upgrades count -----------------------------------------------------------

## Everything is bought in the Upgrades menu (new unlocks, station levels,
## captain and robots). Its button carries a gold count of what can be
## bought right now, and bounces (with a pop) when something new becomes
## affordable, at most every BUY_PULSE_COOLDOWN seconds. Tapping the goal
## bar opens the menu too.
func _setup_upgrades_count() -> void:
	var badge := %UpgradesButton.get_node("Badge") as Control
	badge.offset_left = -56.0
	badge.offset_right = -6.0
	badge.offset_top = 4.0
	badge.offset_bottom = 54.0
	_upgrades_count = Label.new()
	_upgrades_count.name = "Count"
	_upgrades_count.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrades_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrades_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_upgrades_count.add_theme_font_size_override("font_size", 28)
	_upgrades_count.add_theme_color_override("font_color", Color("#2B2D42"))
	_upgrades_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(_upgrades_count)
	for sig: Signal in [EventBus.credits_changed, EventBus.unlock_purchased, EventBus.station_upgraded]:
		sig.connect(func(_a: Variant = null, _b: Variant = null) -> void: _buy_dirty = true)
	_watch_director.call_deferred()
	var goal: Control = $Goal
	goal.mouse_filter = Control.MOUSE_FILTER_STOP
	goal.gui_input.connect(func(event: InputEvent) -> void:
		var tapped: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
		if tapped:
			goal.accept_event()
			open_menu(upgrades_menu))


func _watch_director() -> void:
	var director := get_tree().get_first_node_in_group("unlock_director") as UnlockDirector
	if director:
		director.offers_changed.connect(func() -> void: _buy_dirty = true)
	_buy_dirty = true


## How many things the Upgrades menu can buy right now.
func upgrades_count() -> int:
	return _buy_keys.size()


func _update_upgrades_count() -> void:
	_buy_dirty = false
	var director := get_tree().get_first_node_in_group("unlock_director") as UnlockDirector
	var keys := UpgradesMenu.affordable_keys(director)
	var fresh := false
	for k in keys:
		if not _buy_keys.has(k):
			fresh = true
	_buy_keys = keys
	# During the tutorial the count only shows at its "buy" step.
	var may_show := GameState.tutorial_done or GameState.tutorial_step == "buy"
	var badge := %UpgradesButton.get_node("Badge") as Control
	_set_badge(badge, may_show and not keys.is_empty())
	_upgrades_count.text = str(keys.size()) if keys.size() < 100 else "99+"
	if fresh and may_show and _buy_pulse_cd <= 0.0 and not any_menu_open():
		_buy_pulse_cd = BUY_PULSE_COOLDOWN
		EventBus.sfx_requested.emit("popup")
		_pulse_upgrades_button()


## The Upgrades button bounces twice: something new can be bought.
func _pulse_upgrades_button() -> void:
	var b: Button = %UpgradesButton
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	for i in 2:
		tw.tween_property(b, "scale", Vector2.ONE * 1.12, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Daily crate button -----------------------------------------------------------

## A gold "Free crate" button above the Boost button while today's free
## Mystery Crate (or a bonus roll) is waiting; after that it offers the
## second daily crate for a rewarded ad, then hides until tomorrow.
func _setup_crate_button() -> void:
	crate_button = Button.new()
	crate_button.name = "CrateButton"
	crate_button.anchor_left = 1.0
	crate_button.anchor_right = 1.0
	crate_button.anchor_top = 0.5
	crate_button.anchor_bottom = 0.5
	crate_button.offset_left = -AD_LEFT - 184.0
	crate_button.offset_right = -AD_LEFT
	crate_button.offset_top = -470.0
	crate_button.offset_bottom = -310.0
	_dress_side_button(crate_button, UiArt.make("mystery_crate", Vector2(82, 74)))
	var sb := _ad_style(Color("#B57CF2"))
	_make_room_for_picture(sb)
	for state in ["normal", "hover", "pressed", "disabled"]:
		crate_button.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		crate_button.add_theme_color_override(c, Color.WHITE)
	_crate_tag = _ad_tag(crate_button, "FREE", Palette.CASH_GREEN)
	add_child(crate_button)
	move_child(crate_button, %BoostButton.get_index() + 1)
	crate_button.pressed.connect(_on_crate_pressed)
	Daily.changed.connect(_update_crate_button)
	AdsManager.rewarded_ready_changed.connect(func(_ok: bool) -> void: _update_crate_button())
	EventBus.tutorial_finished.connect(_update_crate_button)
	var t := Timer.new()
	t.wait_time = 30.0
	t.autostart = true
	t.timeout.connect(_update_crate_button)  # a new day brings a new free crate
	add_child(t)
	_update_crate_button()


func _update_crate_button() -> void:
	if crate_button == null:
		return
	var free := Daily.can_roll()
	var ad := Daily.ad_roll_available() and AdsManager.is_rewarded_ready()
	crate_button.visible = GameState.tutorial_done and (free or ad)
	crate_button.text = "CRATE"
	_crate_tag.text = "FREE" if free else "▶ AD"
	(_crate_tag.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Palette.CASH_GREEN if free else Palette.DINER_RED
	if free and crate_button.visible:
		if _crate_pulse == null or not _crate_pulse.is_valid():
			crate_button.pivot_offset = Vector2(92, 80)
			_crate_pulse = crate_button.create_tween().set_loops()
			_crate_pulse.tween_property(crate_button, "scale", Vector2.ONE * 1.07, 0.5).set_trans(Tween.TRANS_SINE)
			_crate_pulse.tween_property(crate_button, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	elif _crate_pulse:
		_crate_pulse.kill()
		_crate_pulse = null
		crate_button.scale = Vector2.ONE


func _on_crate_pressed() -> void:
	if Daily.can_roll():
		Daily.roll_crate()
	elif Daily.ad_roll_available():
		await Daily.roll_crate_with_ad()
	Analytics.log_event("crate_button", {"free": Daily.can_roll()})
	_update_crate_button()


# --- Notifications ask ------------------------------------------------------------

var notif_ask: Control


## Asks once (phones, second session on) whether the player wants "come
## back" notifications, before the OS prompt. Returns true if it's showing.
func _maybe_ask_notifications(force: bool = false) -> bool:
	if notif_ask or any_menu_open() or not (force or (Notifier.should_ask() and SaveManager.enabled)):
		return false
	notif_ask = Control.new()
	notif_ask.name = "NotificationAsk"
	notif_ask.theme = load("res://assets/ui/theme.tres")
	notif_ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notif_ask.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.12, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	notif_ask.add_child(dim)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -440
	card.offset_right = 440
	card.offset_top = -300
	card.offset_bottom = 300
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	notif_ask.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	card.add_child(col)
	var title := Label.new()
	title.text = "Want a heads-up, Captain?"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var body := Label.new()
	body.text = "We'll let you know when your diner is full of cash, your free crate is ready, or an event is ending. Never more than 2 a day, never at night."
	body.theme_type_variation = &"MutedLabel"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(760, 0)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(body)
	for yes in [true, false]:
		var b := Button.new()
		b.name = "Yes" if yes else "No"
		b.text = "Yes please" if yes else "Not now"
		b.custom_minimum_size = Vector2(0, 100)
		if not yes:
			b.theme_type_variation = &"ToggleButton"
		b.pressed.connect(func() -> void:
			Notifier.answer_ask(yes)
			EventBus.sfx_requested.emit("popup" if yes else "drop")
			notif_ask.queue_free()
			notif_ask = null
			_maybe_show_login())
		col.add_child(b)
	add_child(notif_ask)
	EventBus.sfx_requested.emit("popup")
	return true


# --- Planet bar ---------------------------------------------------------------------

var planet_bar: PlanetBar


## Planet progress bar with chests, just under the goal.
func _setup_planet_bar() -> void:
	planet_bar = PlanetBar.new()
	add_child(planet_bar)
	move_child(planet_bar, $Goal.get_index() + 1)
	planet_bar.chest_opened.connect(func(_i: int, text: String) -> void:
		show_toast("Chest opened: %s!" % text))


# --- Weekend event diner -------------------------------------------------------
# A pink tent button on the left (under the crate) while the weekend diner is
# open: from home it opens the event card ("Let's go!"); inside the event it
# is the way back home. A one-time toast announces each weekend's diner.

func _setup_weekend() -> void:
	weekend_menu = (load("res://scenes/ui/menus/weekend_menu.tscn") as PackedScene).instantiate()
	add_child(weekend_menu)
	move_child(weekend_menu, recap_menu.get_index() + 1)
	_menus.append(weekend_menu)
	weekend_menu.closed.connect(_on_menu_closed)
	_weekend_button = Button.new()
	_weekend_button.name = "WeekendButton"
	_weekend_button.anchor_left = 1.0
	_weekend_button.anchor_right = 1.0
	_weekend_button.anchor_top = 0.5
	_weekend_button.anchor_bottom = 0.5
	_weekend_button.offset_left = -AD_LEFT - 184.0
	_weekend_button.offset_right = -AD_LEFT
	_weekend_button.offset_top = -290.0
	_weekend_button.offset_bottom = -130.0
	_dress_side_button(_weekend_button, UiArt.make("tent", Vector2(82, 74)))
	var sb := _ad_style(Color("#F0507E"))
	_make_room_for_picture(sb)
	for state in ["normal", "hover", "pressed", "disabled"]:
		_weekend_button.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		_weekend_button.add_theme_color_override(c, Color.WHITE)
	_weekend_tag = _ad_tag(_weekend_button, "", Color("#7B2CBF"))
	add_child(_weekend_button)
	move_child(_weekend_button, crate_button.get_index() + 1)
	_weekend_button.pressed.connect(func() -> void:
		weekend_menu.show_mode(WeekendMenu.Mode.INSIDE if WeekendEvent.inside() else WeekendMenu.Mode.INFO)
		open_menu(weekend_menu))
	joystick.blockers.append(_weekend_button)
	WeekendEvent.changed.connect(_update_weekend_button)
	EventBus.tutorial_finished.connect(_update_weekend_button)
	WeekendEvent.prize_won.connect(func(_m: Dictionary) -> void:
		EventBus.sfx_requested.emit("unlock")
		AudioManager.haptic_double()
		await get_tree().create_timer(1.6).timeout
		weekend_menu.show_mode(WeekendMenu.Mode.WON)
		open_menu(weekend_menu))
	var tick := Timer.new()
	tick.wait_time = 1.0
	tick.autostart = true
	tick.timeout.connect(_update_weekend_button)
	add_child(tick)
	_update_weekend_button()
	if WeekendEvent.available() and not WeekendEvent.inside() and not WeekendEvent.has_visited():
		_announce_weekly.call_deferred("Weekend event: the %s is open! Tap the pink tent button to visit." % WeekendEvent.map_name())


func _update_weekend_button() -> void:
	if _weekend_button == null:
		return
	if WeekendEvent.inside():
		if not WeekendEvent.is_open() and not _weekend_closing:
			# The weekend ended while playing: head home (progress is kept
			# until the next weekend replaces it).
			_weekend_closing = true
			show_toast("The %s has closed for this weekend. Heading home!" % WeekendEvent.map_name())
			get_tree().create_timer(2.5).timeout.connect(func() -> void: WeekendEvent.leave(get_tree()))
		_weekend_button.visible = true
		_weekend_button.text = "◀ HOME"
		_weekend_tag.text = WeekendEvent.time_text(WeekendEvent.seconds_left())
		return
	# Gone once the prize is won, until next weekend's diner opens.
	var show := WeekendEvent.available() and not WeekendEvent.is_complete()
	_weekend_button.visible = show
	if not show:
		return
	_weekend_button.text = "WEEKEND"
	_weekend_tag.text = WeekendEvent.time_text(WeekendEvent.seconds_left())
	var pulse := not WeekendEvent.has_visited()
	if pulse and (_weekend_pulse == null or not _weekend_pulse.is_valid()):
		_weekend_button.pivot_offset = Vector2(92, 80)
		_weekend_pulse = _weekend_button.create_tween().set_loops()
		_weekend_pulse.tween_property(_weekend_button, "scale", Vector2.ONE * 1.07, 0.5).set_trans(Tween.TRANS_SINE)
		_weekend_pulse.tween_property(_weekend_button, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	elif not pulse and _weekend_pulse != null and _weekend_pulse.is_valid():
		_weekend_pulse.kill()
		_weekend_button.scale = Vector2.ONE
