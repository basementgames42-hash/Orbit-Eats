class_name MockAdBackend
extends AdBackend
## Fake ad network for development and tests. "Loading" takes
## mock_load_seconds; showing an ad covers the screen with a countdown for
## mock_ad_seconds. "Skip" closes early without a reward, to test that path.
## Set `fill` to false to simulate "no ad available".

const THEME := preload("res://assets/ui/theme.tres")

var fill: bool = true:
	set(v):
		fill = v
		if not fill:
			_rewarded_loaded = false
			rewarded_availability_changed.emit(false)
		else:
			load_rewarded()
var ad_seconds: float = 3.0
var load_seconds: float = 1.0

var _rewarded_loaded: bool = false
var _interstitial_loaded: bool = false
var _loading: bool = false
var _overlay: CanvasLayer
var _label: Label
var _left: float = 0.0
var _rewarded_showing: bool = false
var _placement: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


func load_rewarded() -> void:
	if _rewarded_loaded or _loading or not fill:
		return
	_loading = true
	await get_tree().create_timer(load_seconds, true, false, true).timeout
	_loading = false
	if fill:
		_rewarded_loaded = true
		rewarded_availability_changed.emit(true)


func is_rewarded_loaded() -> bool:
	return _rewarded_loaded and fill


func show_rewarded(placement: String) -> void:
	if not is_rewarded_loaded():
		rewarded_finished.emit(false)
		return
	_rewarded_loaded = false
	rewarded_availability_changed.emit(false)
	_open(placement, true)


func load_interstitial() -> void:
	_interstitial_loaded = fill


func is_interstitial_loaded() -> bool:
	return _interstitial_loaded and fill


func show_interstitial(placement: String) -> void:
	_interstitial_loaded = false
	_open(placement, false)


## What each rewarded placement gives, shown on the ad card.
const REWARDS := {
	"boost": "+5 min of boosted earnings",
	"offline_x3": "×3 offline earnings",
	"vip_tip": "VIP prize",
	"star_token": "+1 Star Token",
	"staff_boost": "Faster robots for 2 min",
	"mystery_crate": "One more Mystery Crate roll",
}

var _root: Control
var _card: PanelContainer
var _reward_label: Label
var _ring: Control


func _open(placement: String, rewarded: bool) -> void:
	_placement = placement
	_rewarded_showing = rewarded
	_left = ad_seconds
	_build_overlay()
	_overlay.visible = true
	set_process(true)
	_refresh_label()
	# Fade the screen in and pop the card.
	_root.modulate.a = 0.0
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2.ONE * 0.85
	var tw := _root.create_tween().set_parallel()
	tw.tween_property(_root, "modulate:a", 1.0, 0.2)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A clean ad card: "AD" badge, what the video earns, a countdown ring, and
## a small Skip. (The real ad network's own screen replaces this in store
## builds.)
func _build_overlay() -> void:
	if _overlay:
		return
	_overlay = CanvasLayer.new()
	_overlay.layer = 128
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay)
	_root = Control.new()
	_root.theme = THEME
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.12, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	_card = PanelContainer.new()
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.custom_minimum_size = Vector2(800, 0)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.resized.connect(func() -> void: _card.pivot_offset = _card.size * 0.5)
	_root.add_child(_card)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 26)
	_card.add_child(col)
	var badge := Label.new()
	badge.text = "AD"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_theme_font_size_override("font_size", 30)
	badge.add_theme_color_override("font_color", Color.WHITE)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color("#E84855")
	bsb.set_corner_radius_all(18)
	bsb.content_margin_left = 22
	bsb.content_margin_right = 22
	bsb.content_margin_top = 4
	bsb.content_margin_bottom = 4
	badge.add_theme_stylebox_override("normal", bsb)
	col.add_child(badge)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 52)
	col.add_child(_label)
	_reward_label = Label.new()
	_reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_label.add_theme_font_size_override("font_size", 38)
	_reward_label.add_theme_color_override("font_color", Color("#2EC4B6"))
	col.add_child(_reward_label)
	_ring = Control.new()
	_ring.custom_minimum_size = Vector2(170, 170)
	_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_ring.draw.connect(_draw_ring)
	col.add_child(_ring)
	var note := Label.new()
	note.text = "Test build: no real ad is shown."
	note.theme_type_variation = &"MutedLabel"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip (no reward)"
	skip.theme_type_variation = &"ToggleButton"
	skip.custom_minimum_size = Vector2(420, 96)
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.pressed.connect(func() -> void: _close(false))
	col.add_child(skip)


## Countdown ring: a gold arc that empties as the video plays, seconds inside.
func _draw_ring() -> void:
	var c := _ring.size * 0.5
	var r := minf(c.x, c.y) - 10.0
	_ring.draw_arc(c, r, 0, TAU, 64, Color(0.17, 0.18, 0.26, 0.12), 14.0)
	var k := clampf(_left / maxf(ad_seconds, 0.01), 0.0, 1.0)
	_ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * k, 64, Color("#FFC93C"), 14.0, true)
	var f := ThemeDB.fallback_font
	_ring.draw_string(f, Vector2(0, c.y + 22), str(ceili(_left)), HORIZONTAL_ALIGNMENT_CENTER, _ring.size.x, 64, Color("#2B2D42"))


func _refresh_label() -> void:
	_label.text = "Watch to earn" if _rewarded_showing else "Thanks for playing!"
	_reward_label.text = str(REWARDS.get(_placement, "A reward")) if _rewarded_showing else "Back to the diner in a moment"
	_ring.queue_redraw()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_close(true)
	else:
		_refresh_label()


func _close(completed: bool) -> void:
	if not _overlay or not _overlay.visible:
		return
	set_process(false)
	_overlay.visible = false
	if _rewarded_showing:
		rewarded_finished.emit(completed)
	else:
		interstitial_finished.emit()


## True while the fake ad covers the screen (tests use this).
func is_showing() -> bool:
	return _overlay != null and _overlay.visible


## Test helper: press Skip.
func skip() -> void:
	_close(false)
