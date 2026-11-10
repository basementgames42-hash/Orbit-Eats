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


func _open(placement: String, rewarded: bool) -> void:
	_placement = placement
	_rewarded_showing = rewarded
	_left = ad_seconds
	_build_overlay()
	_overlay.visible = true
	set_process(true)
	_refresh_label()


func _build_overlay() -> void:
	if _overlay:
		return
	_overlay = CanvasLayer.new()
	_overlay.layer = 128
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay)
	var root := Control.new()
	root.theme = THEME
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.1, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 140
	box.offset_right = -140
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 40)
	root.add_child(box)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_font_size_override("font_size", 56)
	box.add_child(_label)
	var skip := Button.new()
	skip.name = "Skip"
	skip.text = "Skip (no reward)"
	skip.custom_minimum_size = Vector2(0, 110)
	skip.pressed.connect(func() -> void: _close(false))
	box.add_child(skip)


func _refresh_label() -> void:
	_label.text = "MOCK %s AD\n%s\n%d" % ["REWARDED" if _rewarded_showing else "INTERSTITIAL", _placement, ceili(_left)]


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
