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


## Shrinks the panel to its content (between MIN_HEIGHT and the full
## height), keeping it centred in the same area.
func _fit_height() -> void:
	var max_h := size.y - MARGIN_TOP - MARGIN_BOTTOM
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
	panel.offset_top = MARGIN_TOP + extra
	panel.offset_bottom = -MARGIN_BOTTOM - extra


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


static func money(amount: int) -> String:
	return "%s%s" % [BalanceDB.get_global("currency_symbol", ""), HUD.format_number(amount)]
