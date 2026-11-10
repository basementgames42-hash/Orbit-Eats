class_name Boot
extends Control
## Launch flow before gameplay (design doc "Launch Flow"):
##  1. Splash (studio name, ~2 s)
##  2. Privacy and consent — first launch only
##  3. Loading screen — planet art, progress bar, rotating tips; the planet
##     scene loads in the background (the save was already loaded by
##     SaveManager at startup)
## The title screen (first launch only), offline earnings popup and planet
## intro then run inside the planet scene's HUD, over the live diner.

signal finished(planet: PackedScene)

enum Phase { SPLASH, CONSENT, LOADING, DONE }

## Switch to the planet scene when loading finishes (tests turn this off and
## listen for `finished` instead).
@export var change_scene: bool = true

const THEME := preload("res://assets/ui/theme.tres")

var phase: Phase = Phase.SPLASH
var planet_path: String = ""

var _splash: Control
var _consent: Control
var _loading: Control
var _bar: ProgressBar
var _tip: Label
var _tip_index: int = 0
var _tip_timer: float = 0.0
var _load_time: float = 0.0
var _loaded: PackedScene


func _ready() -> void:
	theme = THEME
	set_anchors_preset(Control.PRESET_FULL_RECT)
	planet_path = "res://scenes/planets/%s.tscn" % BalanceDB.current_planet_id
	var bg := BootBackground.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_build_splash()
	_build_consent()
	_build_loading()
	# Start loading straight away; the splash and consent hide the wait.
	if ResourceLoader.has_cached(planet_path):
		_loaded = load(planet_path)
	else:
		ResourceLoader.load_threaded_request(planet_path)
	_show_splash()


func _cfg() -> Dictionary:
	return BalanceDB.get_global("boot", {})


# --- Splash -------------------------------------------------------------------

func _build_splash() -> void:
	_splash = _centered_box()
	var studio := _label(str(_cfg().get("studio_name", "")), 72, Palette.CREAM)
	studio.name = "Studio"
	_splash.add_child(studio)
	_splash.add_child(_label("presents", 36, Palette.CHROME))


func _show_splash() -> void:
	phase = Phase.SPLASH
	_splash.modulate.a = 0.0
	var secs := float(_cfg().get("splash_seconds", 2.0))
	var tw := create_tween()
	tw.tween_property(_splash, "modulate:a", 1.0, secs * 0.25)
	tw.tween_interval(secs * 0.5)
	tw.tween_property(_splash, "modulate:a", 0.0, secs * 0.25)
	tw.tween_callback(_after_splash)


func _after_splash() -> void:
	_splash.visible = false
	if GameState.needs_consent():
		_show_consent()
	else:
		_show_loading()


# --- Consent (first launch) -------------------------------------------------

func _build_consent() -> void:
	_consent = PanelContainer.new()
	_consent.anchor_left = 0.0
	_consent.anchor_right = 1.0
	_consent.anchor_top = 0.5
	_consent.anchor_bottom = 0.5
	_consent.offset_left = 70
	_consent.offset_right = -70
	_consent.offset_top = -420
	_consent.offset_bottom = 420
	_consent.visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 28)
	_consent.add_child(col)
	var title := Label.new()
	title.text = "Your privacy, Captain"
	title.theme_type_variation = &"HeaderLabel"
	col.add_child(title)
	var body := Label.new()
	body.text = "Orbit Eats is free and shows optional ads. With your OK we can show ads that match your interests and collect anonymous gameplay stats to make the game better. You can change this any time in Settings."
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(body)
	var accept := Button.new()
	accept.name = "AcceptAll"
	accept.text = "Accept all"
	accept.custom_minimum_size = Vector2(0, 120)
	accept.pressed.connect(_choose_consent.bind(true, true))
	col.add_child(accept)
	var essentials := Button.new()
	essentials.name = "Essentials"
	essentials.text = "Only essentials"
	essentials.theme_type_variation = &"ToggleButton"
	essentials.custom_minimum_size = Vector2(0, 110)
	essentials.pressed.connect(_choose_consent.bind(false, false))
	col.add_child(essentials)
	add_child(_consent)


func _show_consent() -> void:
	phase = Phase.CONSENT
	_consent.visible = true
	_consent.modulate.a = 0.0
	create_tween().tween_property(_consent, "modulate:a", 1.0, 0.25)


func _choose_consent(personalized_ads: bool, share_stats: bool) -> void:
	GameState.set_consent(personalized_ads, share_stats)
	SaveManager.queue_save()
	AdsManager.request_tracking_authorization()
	_consent.visible = false
	_show_loading()


# --- Loading ------------------------------------------------------------------

func _build_loading() -> void:
	_loading = _centered_box()
	_loading.visible = false
	_loading.offset_top = 300
	var title := _label("ORBIT EATS", 110, Palette.CREAM)
	title.add_theme_constant_override("outline_size", 28)
	title.add_theme_color_override("font_outline_color", Palette.DINER_RED)
	_loading.add_child(title)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(700, 28)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_loading.add_child(_bar)
	_tip = _label("", 38, Palette.CREAM)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(800, 120)
	_loading.add_child(_tip)


func _show_loading() -> void:
	phase = Phase.LOADING
	_loading.visible = true
	_load_time = 0.0
	var tips: Array = _cfg().get("tips", [])
	_tip_index = randi() % maxi(1, tips.size())
	_show_tip()


func _show_tip() -> void:
	var tips: Array = _cfg().get("tips", [])
	_tip.text = "Tip: " + str(tips[_tip_index % tips.size()]) if not tips.is_empty() else ""


func _process(delta: float) -> void:
	if phase != Phase.LOADING:
		return
	_load_time += delta
	_tip_timer += delta
	if _tip_timer >= float(_cfg().get("tip_seconds", 2.5)):
		_tip_timer = 0.0
		_tip_index += 1
		_show_tip()
	if _loaded != null:
		_bar.value = 1.0
		if _load_time >= float(_cfg().get("min_loading_seconds", 0.8)):
			_enter_game()
		return
	var progress := []
	var status := ResourceLoader.load_threaded_get_status(planet_path, progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_bar.value = float(progress[0]) if not progress.is_empty() else 0.0
		ResourceLoader.THREAD_LOAD_LOADED:
			_loaded = ResourceLoader.load_threaded_get(planet_path)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("Boot: failed to load %s" % planet_path)
			_loaded = load(planet_path)
			_enter_game()


func _enter_game() -> void:
	phase = Phase.DONE
	Analytics.log_event("boot_complete", {"seconds": snappedf(Time.get_ticks_msec() / 1000.0, 0.1)})
	finished.emit(_loaded)
	if change_scene:
		get_tree().change_scene_to_packed(_loaded)


# --- Helpers --------------------------------------------------------------------

func _centered_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 30)
	add_child(box)
	return box


func _label(text: String, size_px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	return l
