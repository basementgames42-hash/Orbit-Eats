class_name MockStoreBackend
extends StoreBackend
## Fake app store for development and tests: a "purchase" shows a confirm
## sheet (Buy / Cancel) and never charges anything. Like a real store
## account it remembers non-consumables separately from the game save
## (user://mock_store.json), so Reset save + Restore Purchases can be tested.
## Tests set `auto_result` (1 = buy, 0 = cancel) to skip the sheet.

const THEME := preload("res://assets/ui/theme.tres")
const ACCOUNT_PATH := "user://mock_store.json"

var auto_result: int = -1
var prices: Dictionary = {}      # product id -> price text
var names: Dictionary = {}       # product id -> display name
var owned: Dictionary = {}       # product id -> true ("store account")
var consumables: Dictionary = {} # product id -> true (never kept as owned)
var persist: bool = true

var _overlay: CanvasLayer
var _label: Label
var _pending: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if persist and FileAccess.file_exists(ACCOUNT_PATH):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACCOUNT_PATH))
		if data is Array:
			for id in data:
				owned[str(id)] = true


func price(product_id: String) -> String:
	return str(prices.get(product_id, "$0.99"))


func purchase(product_id: String) -> void:
	_pending = product_id
	if auto_result >= 0:
		_finish.call_deferred(auto_result == 1)
		return
	_build_overlay()
	_label.text = "MOCK STORE\n\nBuy %s for %s?\n(No real money in this build.)" % [names.get(product_id, product_id), price(product_id)]
	_overlay.visible = true


func restore() -> void:
	(func() -> void: restore_finished.emit(owned.keys())).call_deferred()


func _finish(success: bool) -> void:
	if _overlay:
		_overlay.visible = false
	var id := _pending
	_pending = ""
	if success and not consumables.has(id):
		owned[id] = true
		_save_account()
	purchase_finished.emit(id, success)


func _save_account() -> void:
	if not persist:
		return
	var f := FileAccess.open(ACCOUNT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(owned.keys()))


## True while the confirm sheet is up (tests use this).
func is_showing() -> bool:
	return _overlay != null and _overlay.visible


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
	bg.color = Color(0.05, 0.05, 0.1, 0.9)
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
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_font_size_override("font_size", 48)
	box.add_child(_label)
	var buy := Button.new()
	buy.name = "Buy"
	buy.text = "Buy (mock)"
	buy.custom_minimum_size = Vector2(0, 110)
	buy.pressed.connect(_finish.bind(true))
	box.add_child(buy)
	var cancel := Button.new()
	cancel.name = "Cancel"
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(0, 110)
	cancel.pressed.connect(_finish.bind(false))
	box.add_child(cancel)
