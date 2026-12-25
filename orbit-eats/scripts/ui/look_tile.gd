class_name LookTile
extends PanelContainer
## One look (outfit, hat, extra, tray or robot skin) as a small card: a
## picture of it being worn, its name, and a button to wear or buy it. The
## Shop and the Wardrobe both use these.

const PICTURE := Vector2(252, 212)
const TINTS := {"outfit": Color("#FFE3DC"), "hat": Color("#FFF0C9"), "extra": Color("#DDF1FB"),
	"tray": Color("#E9E4FB"), "robot_skin": Color("#D8F5F0")}

var slot: String = ""
var id: String = ""       # "" = the standard look
var _to_shop: Callable    # opens the Shop, for looks that come in a pack


static func make(slot_id: String, look_id: String, to_shop: Callable = Callable()) -> LookTile:
	var t := LookTile.new()
	t.slot = slot_id
	t.id = look_id
	t._to_shop = to_shop
	return t


## The picture on a card: the look worn on its own.
static func picture(slot_id: String, look_id: String, sz: Vector2 = PICTURE) -> Control:
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = TINTS.get(slot_id, Color("#EEF1F6"))
	sb.set_corner_radius_all(22)
	frame.add_theme_stylebox_override("panel", sb)
	frame.add_child(Portrait.look(slot_id, look_id, sz))
	return frame


func _ready() -> void:
	var have := id.is_empty() or Cosmetics.owned(id)
	var worn := Cosmetics.equipped(slot) == id
	var price := Cosmetics.gem_price(id)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.set_corner_radius_all(28)
	sb.set_border_width_all(5 if worn else 2)
	sb.border_width_bottom = 5
	sb.border_color = Color("#2EC4B6") if worn else Color(0.168627, 0.176471, 0.258824, 0.1)
	sb.set_content_margin_all(14)
	add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var pic := picture(slot, id)
	if not have and price <= 0:
		pic.modulate = Color(1, 1, 1, 0.55)
	col.add_child(pic)
	var title := Label.new()
	title.text = str(Cosmetics.def(id).get("name", "Standard"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 31)
	title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col.add_child(title)
	var source := str(Cosmetics.def(id).get("source", ""))
	if not have and price <= 0:
		var how := Label.new()
		how.text = source
		how.theme_type_variation = &"MutedLabel"
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		how.add_theme_font_size_override("font_size", 25)
		col.add_child(how)
	var b := Button.new()
	b.name = "Wear_%s_%s" % [slot, id if not id.is_empty() else "default"]
	b.custom_minimum_size = Vector2(0, 84)
	b.add_theme_font_size_override("font_size", 32)
	if have:
		b.text = "Wearing" if worn else "Wear"
		b.disabled = worn
		b.theme_type_variation = &"ToggleButton" if worn else &""
		if not worn:
			UpgradesMenu.style_buy_button(b, Color("#2EC4B6"))
		b.pressed.connect(_wear)
	elif price > 0:
		MenuPanel.price_in_gems(b, price)
		UpgradesMenu.style_buy_button(b, Color("#2EC4B6"))
		b.disabled = GameState.gems < price
		b.pressed.connect(_buy)
	elif source.begins_with("Shop: ") and _to_shop.is_valid():
		b.text = "See in Shop"
		b.pressed.connect(_to_shop)
	else:
		b.text = "Locked"
		b.disabled = true
	col.add_child(b)


func _wear() -> void:
	if Cosmetics.equip(slot, id):
		EventBus.sfx_requested.emit("pickup")


func _buy() -> void:
	if Cosmetics.buy(id):
		EventBus.sfx_requested.emit("unlock")
		EventBus.toast_requested.emit("%s is yours!" % Cosmetics.def(id).get("name", id))
