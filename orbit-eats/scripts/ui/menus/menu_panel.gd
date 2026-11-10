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


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	EventBus.sfx_requested.emit("popup")
	refresh()
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2.ONE * 0.85
	panel.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.15)
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func refresh() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	_build()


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
