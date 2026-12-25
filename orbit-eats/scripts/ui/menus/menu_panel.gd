class_name MenuPanel
extends Control
## Base for full-screen menus (Upgrades, Codex, Settings, Pause): dimmed
## background, a cream panel with a title and close button, and a scrolling
## content column. Subclasses fill `content` in `_build()`; `refresh()`
## rebuilds it. Opening a menu pauses the game; the HUD keeps one open at a time.

signal opened
signal closed

@export var title: String = "Menu"

@onready var dim: ColorRect = $Dim
@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = %Title
@onready var close_button: Button = %Close
@onready var content: VBoxContainer = %Content


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	title_label.text = title
	close_button.pressed.connect(close)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	_style_scroll_bar(_scroll_box().get_v_scroll_bar())


## A slim rounded bar with some room between it and the cards.
func _style_scroll_bar(bar: ScrollBar) -> void:
	const GAP := 16.0
	const WIDTH := 10.0
	for part: String in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.168627, 0.176471, 0.258824, 0.45 if part.begins_with("grabber") else 0.1)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = GAP + WIDTH
		sb.expand_margin_left = -GAP  # drawn narrower than the room it takes
		bar.add_theme_stylebox_override(part, sb)


## The panel's largest extent: these margins from the top and bottom of the
## screen. Short menus shrink to fit their content and sit centred.
const MARGIN_TOP := 200.0
const MARGIN_BOTTOM := 180.0
const MIN_HEIGHT := 360.0

var _open: bool = false
var _anim: Tween


func is_open() -> bool:
	return _open and visible


func open() -> void:
	if _anim:
		_anim.kill()
	_open = true
	visible = true
	dim.modulate.a = 1.0
	EventBus.sfx_requested.emit("popup")
	refresh()
	panel.modulate.a = 0.0
	opened.emit()
	_animate_in()


func _animate_in() -> void:
	# Wait one frame so wrapped labels have their real height, then size the
	# panel to its content and pop it in.
	await get_tree().process_frame
	if not is_open():
		return
	_fit_height()
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.85
	_anim = create_tween().set_parallel()
	_anim.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim.tween_property(panel, "modulate:a", 1.0, 0.15)


## Closing takes effect at once (is_open() is false, `closed` fires, the game
## can unpause); the panel then shrinks and fades out before hiding.
func close() -> void:
	if not is_open():
		return
	_open = false
	closed.emit()
	if _anim:
		_anim.kill()
	panel.pivot_offset = panel.size * 0.5
	_anim = create_tween().set_parallel()
	_anim.tween_property(panel, "scale", Vector2.ONE * 0.9, 0.12).set_ease(Tween.EASE_IN)
	_anim.tween_property(panel, "modulate:a", 0.0, 0.12)
	_anim.tween_property(dim, "modulate:a", 0.0, 0.12)
	_anim.chain().tween_callback(func() -> void:
		if not _open:
			visible = false
			panel.scale = Vector2.ONE
			dim.modulate.a = 1.0)


func refresh() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	_build()
	if is_open() and panel.modulate.a > 0.0:
		_refit_next_frame()


func _refit_next_frame() -> void:
	await get_tree().process_frame
	if is_open():
		_fit_height()


# --- Drag to scroll (phones) ------------------------------------------------------
# The one and only drag scroller for menus (the ScrollContainer's own touch
# drag is switched off, so the two never fight). A thumb that lands on a
# button and then moves past DRAG_DEADZONE scrolls the list instead of
# pressing the button, a flick keeps gliding with momentum, and a tap while
# the list glides just stops it. Touch arrives as emulated mouse events, so
# this handles mouse events only. The mouse wheel still scrolls as normal.

const DRAG_DEADZONE := 18.0
const MOMENTUM_DECAY := 0.05     # fraction of speed left after one second
const MIN_GLIDE_SPEED := 40.0    # px/s below which the glide stops
const CATCH_SPEED := 150.0       # a tap while gliding faster than this only stops it

var _tracking: bool = false
var _dragging: bool = false
var _press_pos: Vector2
var _drag_from_y: float = 0.0
var _drag_scroll: float = 0.0
var _scroll_pos: float = 0.0
var _velocity: float = 0.0
var _last_motion_ms: int = 0
var _held_buttons: Array[BaseButton] = []
var _restore_buttons: bool = false
var _scroll_ready: bool = false


func _scroll_box() -> ScrollContainer:
	return content.get_parent() as ScrollContainer


func _input(event: InputEvent) -> void:
	if not is_open():
		_tracking = false
		_dragging = false
		_velocity = 0.0
		return
	var scroll := _scroll_box()
	if scroll == null:
		return
	if not _scroll_ready:
		_scroll_ready = true
		scroll.scroll_deadzone = 1 << 20  # turn off the built-in touch drag
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if scroll.get_global_rect().has_point(mb.position):
				var gliding := absf(_velocity) > CATCH_SPEED
				_tracking = true
				_dragging = false
				_press_pos = mb.position
				_velocity = 0.0
				_last_motion_ms = Time.get_ticks_msec()
				if gliding:
					# Catch the glide: this touch drags or stops, never presses.
					_start_drag(mb.position.y, scroll)
		else:
			if _dragging:
				# Swallow the release so the button under the thumb isn't pressed.
				get_viewport().set_input_as_handled()
				_restore_buttons = true
				if Time.get_ticks_msec() - _last_motion_ms > 80:
					_velocity = 0.0  # held still before letting go: no glide
			_tracking = false
			_dragging = false
	elif event is InputEventMouseMotion and _tracking:
		var mm := event as InputEventMouseMotion
		if not _dragging and absf(mm.position.y - _press_pos.y) > DRAG_DEADZONE:
			_start_drag(mm.position.y, scroll)
		if _dragging:
			var now := Time.get_ticks_msec()
			var dt := maxf(float(now - _last_motion_ms) / 1000.0, 0.004)
			_last_motion_ms = now
			_velocity = lerpf(_velocity, -mm.relative.y / dt, 0.4)
			_scroll_pos = _clamp_scroll(scroll, _drag_scroll - (mm.position.y - _drag_from_y))
			scroll.scroll_vertical = roundi(_scroll_pos)
			get_viewport().set_input_as_handled()


## From here on the thumb drags the list 1:1 (no jump when the deadzone is
## crossed) and the button it started on won't fire.
func _start_drag(from_y: float, scroll: ScrollContainer) -> void:
	_dragging = true
	_drag_from_y = from_y
	_drag_scroll = float(scroll.scroll_vertical)
	_scroll_pos = _drag_scroll
	_cancel_button_press()


func _clamp_scroll(scroll: ScrollContainer, y: float) -> float:
	var bar := scroll.get_v_scroll_bar()
	return clampf(y, 0.0, maxf(bar.max_value - bar.page, 0.0))


## Stops any button under the thumb from firing when the drag ends: a
## disabled button forgets it was being pressed. Only enabled buttons are
## touched, and exactly those are re-enabled afterwards.
func _cancel_button_press() -> void:
	_held_buttons.clear()
	for b in content.find_children("*", "BaseButton", true, false):
		var btn := b as BaseButton
		if btn.is_visible_in_tree() and not btn.disabled and btn.get_global_rect().has_point(_press_pos):
			btn.disabled = true
			_held_buttons.append(btn)


func _process(delta: float) -> void:
	if _restore_buttons:
		_restore_buttons = false
		for btn in _held_buttons:
			if is_instance_valid(btn):
				btn.disabled = false
		_held_buttons.clear()
		if has_method("_update_buttons"):
			call("_update_buttons")  # re-check affordability
	if _dragging or _velocity == 0.0:
		return
	# Momentum after a flick, in fractional pixels so slow glides stay smooth.
	var scroll := _scroll_box()
	if scroll == null or not is_open():
		_velocity = 0.0
		return
	if absf(_scroll_pos - float(scroll.scroll_vertical)) > 1.5:
		_scroll_pos = float(scroll.scroll_vertical)  # moved by the wheel or code
	var next := _clamp_scroll(scroll, _scroll_pos + _velocity * delta)
	if is_equal_approx(next, _scroll_pos):
		_velocity = 0.0  # hit the top or bottom
		return
	_scroll_pos = next
	scroll.scroll_vertical = roundi(_scroll_pos)
	_velocity *= pow(MOMENTUM_DECAY, delta)
	if absf(_velocity) < MIN_GLIDE_SPEED:
		_velocity = 0.0


## Shrinks the panel to its content (between MIN_HEIGHT and the full
## height), keeping it centred in the same area.
func _fit_height() -> void:
	# Stay clear of the notch and the home indicator on phones.
	var safe := SafeArea.insets(get_viewport())
	var top := MARGIN_TOP + safe.x
	var bottom := MARGIN_BOTTOM + safe.y
	var max_h := size.y - top - bottom
	if max_h <= 0.0:
		return
	var vbox := panel.get_child(0) as VBoxContainer
	var header := title_label.get_parent() as Control
	var style := panel.get_theme_stylebox("panel")
	var pad := style.get_margin(SIDE_TOP) + style.get_margin(SIDE_BOTTOM) if style else 0.0
	var want := header.get_combined_minimum_size().y + float(vbox.get_theme_constant("separation")) \
		+ content.get_combined_minimum_size().y + pad + 8.0
	var h := clampf(want, minf(MIN_HEIGHT, max_h), max_h)
	var extra := (max_h - h) * 0.5
	panel.offset_top = top + extra
	panel.offset_bottom = -bottom - extra


## Override: add rows to `content`.
func _build() -> void:
	pass


# --- Small builders shared by menus -----------------------------------------

func add_section(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = &"SectionLabel"
	content.add_child(l)
	return l


func make_label(text: String, variation: StringName = &"", wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	if variation != &"":
		l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func make_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


const GEM_ICON := preload("res://assets/ui/gem.png")


## Prices a button in Star Gems: the gem and the number.
static func price_in_gems(b: Button, gems: int) -> void:
	b.text = HUD.format_number(gems)
	b.icon = GEM_ICON
	b.add_theme_constant_override("icon_max_width", 44)
	b.add_theme_constant_override("h_separation", 8)


## A heading with a small picture, and a line under it saying what it's about.
func add_heading(art: String, text: String, note: String = "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(UiArt.make(art, Vector2(64, 64)))
	var l := make_label(text, &"SectionLabel")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	if content.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		content.add_child(gap)
	content.add_child(row)
	if not note.is_empty():
		content.add_child(make_label(note, &"MutedLabel", true))
	return row


## Glides the page to one of its headings.
func scroll_to(node: Control) -> void:
	var scroll := _scroll_box()
	if scroll and is_instance_valid(node):
		_velocity = 0.0
		create_tween().tween_property(scroll, "scroll_vertical", int(_clamp_scroll(scroll, node.position.y - 6.0)), 0.35) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A button with a picture above its name, for tabs and shortcuts.
func make_picture_button(art: String, text: String, height: float = 138.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 27)
	b.clip_text = false
	var pic := UiArt.make(art, Vector2(66, 66))
	pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	pic.offset_left = -33.0
	pic.offset_right = 33.0
	pic.offset_top = 14.0
	pic.offset_bottom = 80.0
	b.add_child(pic)
	return b


## Styles for picture buttons: white cards, the chosen one teal.
static func style_picture_button(b: Button) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var on: bool = state in ["pressed", "hover_pressed"]
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#2EC4B6") if on else Color.WHITE
		sb.border_color = Color("#1E948A") if on else Color(0.168627, 0.176471, 0.258824, 0.14)
		sb.set_border_width_all(0 if on else 2)
		sb.border_width_bottom = 6
		if state == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.set_border_width_all(0)
		sb.set_corner_radius_all(26)
		sb.set_content_margin_all(6)
		sb.content_margin_top = 84.0
		sb.content_margin_bottom = 12.0
		b.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color("#2B2D42"))
	for c in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)


static func money(amount: int) -> String:
	return "%s%s" % [BalanceDB.get_global("currency_symbol", ""), HUD.format_number(amount)]
