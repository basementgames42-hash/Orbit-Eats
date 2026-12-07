class_name CrateReveal
extends Control
## Full-screen Mystery Crate opening: the crate drops in, shakes harder and
## harder, then bursts open (flash, light rays, sparkles) to reveal the
## reward with its rarity. Tap to collect. Runs while the game is paused and
## sits above the menus. Everything is drawn in code, no textures.

signal finished

const RARITIES := {
	"common": {"name": "Common", "color": Color("#F2E8CF")},
	"rare": {"name": "Rare!", "color": Color("#4EA8DE")},
	"epic": {"name": "Epic!", "color": Color("#B57CF2")},
	"legendary": {"name": "LEGENDARY!", "color": Color("#FFC93C")},
}
const CRATE_BODY := Color("#7B4FBF")
const CRATE_DARK := Color("#4A2C80")
const CRATE_BAND := Color("#FFC93C")

var _reward: Dictionary = {}
var _text: String = ""
var _rarity: Dictionary = RARITIES["common"]
var _backdrop: ColorRect
var _rays: Control
var _crate: Control
var _lid: Control
var _icon: Control
var _title: Label
var _sub: Label
var _tap: Label
var _flash: ColorRect
var _sparkles: CPUParticles2D
var _can_close: bool = false
var _ray_spin: float = 0.0


## Shows the reveal for one crate roll.
static func play(parent: Node, reward_text: String, reward: Dictionary) -> CrateReveal:
	var r := CrateReveal.new()
	r._reward = reward
	r._text = reward_text
	r._rarity = RARITIES[rarity_of(reward)]
	parent.add_child(r)
	return r


## How rare a crate reward is (sets the colours and the banner).
static func rarity_of(reward: Dictionary) -> String:
	match str(reward.get("type", "")):
		"star_token":
			return "legendary"
		"gear_crate":
			return "epic"
		"gems":
			return "epic" if int(reward.get("amount", 0)) >= 20 else "rare"
		"boost", "staff_boost":
			return "rare"
		"credits":
			return "rare" if float(reward.get("minutes", 0)) >= 30 else "common"
	return "common"


func _ready() -> void:
	name = "CrateReveal"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if size.x < 10.0:
		size = get_viewport_rect().size
	_build()
	_animate()


func _build() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.04, 0.03, 0.12, 0.78)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.modulate.a = 0.0
	add_child(_backdrop)

	_rays = Control.new()
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.size = Vector2(1400, 1400)
	_rays.pivot_offset = _rays.size * 0.5
	_rays.modulate.a = 0.0
	_rays.draw.connect(_draw_rays)
	add_child(_rays)

	_crate = Control.new()
	_crate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crate.size = Vector2(340, 280)
	_crate.pivot_offset = Vector2(170, 280)
	_crate.draw.connect(_draw_crate)
	add_child(_crate)
	_lid = Control.new()
	_lid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lid.size = Vector2(380, 80)
	_lid.position = Vector2(-20, -40)
	_lid.pivot_offset = Vector2(190, 40)
	_lid.draw.connect(_draw_lid)
	_crate.add_child(_lid)

	_icon = Control.new()
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.size = Vector2(240, 240)
	_icon.pivot_offset = _icon.size * 0.5
	_icon.scale = Vector2.ZERO
	_icon.draw.connect(_draw_icon)
	add_child(_icon)

	_title = _make_label(78, _rarity["color"])
	_title.text = _rarity["name"]
	_sub = _make_label(46, Color.WHITE)
	_sub.text = _text.substr(0, 1).to_upper() + _text.substr(1)
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tap = _make_label(36, Color(1, 1, 1, 0.85))
	_tap.text = "Tap to collect"

	_sparkles = CPUParticles2D.new()
	_sparkles.emitting = false
	_sparkles.one_shot = true
	_sparkles.amount = 70
	_sparkles.lifetime = 1.4
	_sparkles.explosiveness = 0.95
	_sparkles.direction = Vector2.UP
	_sparkles.spread = 180.0
	_sparkles.initial_velocity_min = 420.0
	_sparkles.initial_velocity_max = 980.0
	_sparkles.gravity = Vector2(0, 900)
	_sparkles.damping_min = 40.0
	_sparkles.damping_max = 120.0
	_sparkles.scale_amount_min = 6.0
	_sparkles.scale_amount_max = 16.0
	_sparkles.angular_velocity_min = -360.0
	_sparkles.angular_velocity_max = 360.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(_rarity["color"], 0.0))
	_sparkles.color_ramp = ramp
	_sparkles.color = _rarity["color"].lightened(0.3)
	add_child(_sparkles)

	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 1)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	add_child(_flash)
	resized.connect(_layout)
	_layout()


func _make_label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.2))
	l.add_theme_constant_override("outline_size", 18)
	l.modulate.a = 0.0
	add_child(l)
	return l


func _layout() -> void:
	if size.x < 10.0:
		return
	var c := size * Vector2(0.5, 0.45)
	_rays.position = c - _rays.size * 0.5
	if not _crate.has_meta("dropped"):
		_crate.position = Vector2(c.x - _crate.size.x * 0.5, c.y - _crate.size.y * 0.5 + 60)
	_icon.position = c - _icon.size * 0.5
	_sparkles.position = c
	for l: Label in [_title, _sub, _tap]:
		l.size.x = size.x - 120
		l.position.x = 60
	_title.position.y = c.y - 330
	_sub.position.y = c.y + 240
	_tap.position.y = size.y * 0.82


func _animate() -> void:
	var calm := bool(GameState.get_setting("reduce_motion", false))
	var rest_y := _crate.position.y
	_crate.set_meta("dropped", true)
	var tw := create_tween()
	tw.tween_property(_backdrop, "modulate:a", 1.0, 0.25)
	# Drop in with a bounce.
	_crate.position.y = -_crate.size.y - 40
	tw.tween_property(_crate, "position:y", rest_y, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: EventBus.sfx_requested.emit("thud"))
	if not calm:
		# Three shakes, each harder, with a squash and a tick.
		for i in 3:
			var amt := 0.08 + i * 0.07
			tw.tween_interval(0.18 - i * 0.04)
			tw.tween_callback(func() -> void:
				EventBus.sfx_requested.emit("pad_tick")
				_crate.scale = Vector2(1.08 + i * 0.04, 0.92 - i * 0.03))
			tw.tween_property(_crate, "rotation", amt, 0.06)
			tw.tween_property(_crate, "rotation", -amt, 0.1)
			tw.tween_property(_crate, "rotation", 0.0, 0.06)
			tw.parallel().tween_property(_crate, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.12)
	tw.tween_callback(_burst)


func _burst() -> void:
	EventBus.sfx_requested.emit("crate_open")
	_flash.modulate.a = 0.85
	var tw := create_tween().set_parallel()
	tw.tween_property(_flash, "modulate:a", 0.0, 0.35)
	# The lid flies off, spinning; the crate sinks away.
	tw.tween_property(_lid, "position", _lid.position + Vector2(160, -520), 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(_lid, "rotation", 1.8, 0.6)
	tw.tween_property(_lid, "modulate:a", 0.0, 0.6)
	tw.tween_property(_crate, "scale", Vector2(1.25, 0.6), 0.12)
	tw.tween_property(_crate, "modulate:a", 0.0, 0.3).set_delay(0.08)
	tw.tween_property(_crate, "position:y", _crate.position.y + 120, 0.3).set_delay(0.08)
	var tw2 := create_tween().set_parallel()
	tw2.tween_property(_rays, "modulate:a", 1.0, 0.3)
	tw2.tween_property(_rays, "scale", Vector2.ONE, 0.5).from(Vector2(0.3, 0.3)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_property(_icon, "scale", Vector2.ONE, 0.5).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_property(_title, "modulate:a", 1.0, 0.3).set_delay(0.3)
	tw2.tween_property(_title, "scale", Vector2.ONE, 0.4).from(Vector2(1.6, 1.6)).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw2.tween_property(_sub, "modulate:a", 1.0, 0.3).set_delay(0.5)
	tw2.tween_property(_tap, "modulate:a", 1.0, 0.3).set_delay(0.9)
	tw2.chain().tween_callback(func() -> void:
		_can_close = true
		var pulse := _tap.create_tween().set_loops()
		pulse.tween_property(_tap, "modulate:a", 0.35, 0.6)
		pulse.tween_property(_tap, "modulate:a", 1.0, 0.6))
	_title.pivot_offset = Vector2(_title.size.x * 0.5, 40)
	_sparkles.restart()
	_sparkles.emitting = true
	if _rarity == RARITIES["legendary"]:
		EventBus.camera_shake.emit(0.4)


func _process(delta: float) -> void:
	_ray_spin += delta * 0.35
	_rays.rotation = _ray_spin
	if _icon.scale.x > 0.01:
		_icon.position.y = size.y * 0.45 - _icon.size.y * 0.5 + sin(_ray_spin * 6.0) * 8.0


func _gui_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tapped:
		accept_event()
		if _can_close:
			close()


## Fades out and frees itself.
func close() -> void:
	if not _can_close:
		return
	_can_close = false
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func() -> void:
		finished.emit()
		queue_free())


# --- Drawing -------------------------------------------------------------------

func _draw_rays() -> void:
	var c := _rays.size * 0.5
	var col: Color = _rarity["color"]
	var n := 14
	for i in n:
		var a := TAU * i / n
		var w := 0.11
		var pts := PackedVector2Array([c, c + Vector2.from_angle(a - w) * 700.0, c + Vector2.from_angle(a + w) * 700.0])
		_rays.draw_colored_polygon(pts, Color(col, 0.22))
	for r in [260.0, 190.0, 120.0]:
		_rays.draw_circle(c, r, Color(col, 0.12))


func _draw_crate() -> void:
	var s := _crate.size
	var body := Rect2(0, 20, s.x, s.y - 20)
	_crate.draw_rect(Rect2(body.position + Vector2(0, 14), body.size), CRATE_DARK)  # shadow lip
	_crate.draw_rect(body, CRATE_BODY)
	# Planks.
	for i in range(1, 4):
		var y := body.position.y + body.size.y * i / 4.0
		_crate.draw_line(Vector2(10, y), Vector2(s.x - 10, y), CRATE_DARK, 4.0)
	# Gold corner bands and a centre strap.
	for x in [0.0, s.x - 34.0]:
		_crate.draw_rect(Rect2(x, body.position.y, 34, body.size.y), CRATE_BAND)
		_crate.draw_rect(Rect2(x + 6, body.position.y, 6, body.size.y), CRATE_BAND.lightened(0.35))
	_crate.draw_rect(Rect2(s.x * 0.5 - 22, body.position.y, 44, body.size.y), CRATE_BAND)
	# A big "?" badge on the front.
	var c := Vector2(s.x * 0.5, body.position.y + body.size.y * 0.52)
	_crate.draw_circle(c, 58, CRATE_DARK)
	_crate.draw_circle(c, 50, Color("#FFF4E0"))
	var font := ThemeDB.fallback_font
	_crate.draw_string(font, c + Vector2(-22, 26), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 78, CRATE_BODY)
	# Highlight.
	_crate.draw_rect(Rect2(40, body.position.y + 8, s.x - 80, 8), Color(1, 1, 1, 0.18))


func _draw_lid() -> void:
	var s := _lid.size
	_lid.draw_rect(Rect2(0, 12, s.x, s.y - 12), CRATE_DARK)
	_lid.draw_rect(Rect2(0, 0, s.x, s.y - 18), CRATE_BODY.lightened(0.1))
	_lid.draw_rect(Rect2(s.x * 0.5 - 22, 0, 44, s.y - 18), CRATE_BAND)
	_lid.draw_rect(Rect2(10, 6, s.x - 20, 8), Color(1, 1, 1, 0.22))


func _draw_icon() -> void:
	var c := _icon.size * 0.5
	var col: Color = _rarity["color"]
	_icon.draw_circle(c, 112, Color(col, 0.25))
	match str(_reward.get("type", "")):
		"credits":
			_icon.draw_circle(c + Vector2(0, 6), 84, Color("#D9A21B"))
			_icon.draw_circle(c, 84, Color("#FFC93C"))
			_icon.draw_circle(c, 62, Color("#FFD866"))
			_icon.draw_string(ThemeDB.fallback_font, c + Vector2(-30, 34), "₡", HORIZONTAL_ALIGNMENT_LEFT, -1, 96, Color("#B8860B"))
		"gems":
			var pts := PackedVector2Array([c + Vector2(0, -95), c + Vector2(80, -20), c + Vector2(0, 100), c + Vector2(-80, -20)])
			_icon.draw_colored_polygon(pts, Color("#74DDF2"))
			_icon.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -95), c + Vector2(48, -20), c + Vector2(-48, -20)]), Color(1, 1, 1, 0.55))
			_icon.draw_colored_polygon(PackedVector2Array([c + Vector2(-80, -20), c + Vector2(0, 100), c + Vector2(-20, -20)]), Color(0, 0, 0, 0.12))
		"star_token":
			_icon.draw_colored_polygon(_star(c + Vector2(0, 6), 100, 44), Color("#D9A21B"))
			_icon.draw_colored_polygon(_star(c, 100, 44), Color("#FFC93C"))
			_icon.draw_colored_polygon(_star(c, 56, 25), Color("#FFE38A"))
		"gear_crate":
			var teeth := PackedVector2Array()
			for i in 32:
				var a := TAU * i / 32.0
				var r := 92.0 if (i / 2) % 2 == 0 else 72.0
				teeth.append(c + Vector2.from_angle(a) * r)
			_icon.draw_colored_polygon(teeth, Color("#B57CF2"))
			_icon.draw_circle(c, 34, Color("#2B1A4A"))
		"boost", "staff_boost":
			var bolt := PackedVector2Array([c + Vector2(20, -100), c + Vector2(-60, 14), c + Vector2(-6, 14),
				c + Vector2(-26, 100), c + Vector2(62, -18), c + Vector2(8, -18)])
			_icon.draw_colored_polygon(bolt, Color("#2EC4B6") if _reward.get("type") == "staff_boost" else Color("#FFC93C"))
		_:
			_icon.draw_circle(c, 80, col)


static func _star(c: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var r := outer if i % 2 == 0 else inner
		pts.append(c + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * r)
	return pts
