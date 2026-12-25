class_name UnlockPad
extends Node3D
## Glowing price pad. While a cash-collecting carrier (the captain) stands on
## it, credits drain into it. Partial payments are kept. Emits `purchased`
## once fully paid. Used both for unlocks and for station upgrades.

signal purchased(pad: UnlockPad)

const SHADER := preload("res://assets/shaders/unlock_pad.gdshader")
const TAG_SHADER := preload("res://assets/shaders/pad_tag.gdshader")

## Unique id used to remember partial payments (GameState.pad_paid).
@export var pad_id: String = ""
## Which unlock_order entry this pad buys (used by the UnlockDirector).
@export var unlock_id: String = ""
@export var radius: float = 1.0
@export var glow_color: Color = Color(1, 0.788235, 0.235294, 1)

var cost: int = 0
var title: String = ""
## Seconds to drain a full price; below 0 uses unlock_pad.drain_time.
## Station upgrade pads drain faster so standing on one chains levels.
var drain_time: float = -1.0

var _zone: Area3D
var _label: Label3D
var _tag: MeshInstance3D   # the dark card behind the words
var _mat: ShaderMaterial
var _standing: Node3D = null
var _stand_time: float = 0.0
var _drain_accum: float = 0.0
var _coin_timer: float = 0.0
var _coins: Array[Node3D] = []
var _done: bool = false


func _ready() -> void:
	if pad_id.is_empty():
		pad_id = unlock_id if not unlock_id.is_empty() else String(get_path())
	_build()
	EventBus.credits_changed.connect(func(_c: int, _d: int) -> void: _refresh())


func setup(p_cost: int, p_title: String) -> void:
	cost = p_cost
	title = p_title
	_done = false
	_refresh()


func paid() -> int:
	return int(GameState.pad_paid.get(pad_id, 0))


func remaining() -> int:
	return maxi(0, cost - paid())


func _build() -> void:
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 1.06
	cyl.height = 0.1
	cyl.radial_segments = 28
	cyl.rings = 1
	base.mesh = cyl
	base.material_override = Palette.mat(Palette.DARK)
	base.position.y = 0.05
	add_child(base)

	var top := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	top.mesh = plane
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("glow_color", glow_color)
	top.material_override = _mat
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top.position.y = 0.105
	add_child(top)

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	# Big, heavily outlined text so prices read on a phone screen.
	_label.pixel_size = 0.0052
	_label.font_size = int(72 * clampf(radius, 0.9, 1.15))
	_label.outline_size = 0
	_label.font = Fonts.heavy
	_label.line_spacing = -8.0
	# On a card in front of the circle, over any sign or roof behind it.
	_label.render_priority = 31
	_label.position = Vector3(0, 0.12, radius + 0.5)
	add_child(_label)
	_tag = MeshInstance3D.new()
	_tag.mesh = QuadMesh.new()
	var tag_mat := ShaderMaterial.new()
	tag_mat.shader = TAG_SHADER
	tag_mat.render_priority = 30
	_tag.material_override = tag_mat
	_tag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tag.position = _label.position
	add_child(_tag)

	_zone = Area3D.new()
	_zone.collision_layer = 0
	_zone.collision_mask = 2  # captain only: robots never spend credits
	_zone.monitorable = false
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius * 0.85
	cs.height = 1.0
	shape.shape = cs
	shape.position.y = 0.5
	_zone.add_child(shape)
	add_child(_zone)
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)


func _refresh() -> void:
	if _label == null:
		return
	var symbol: String = BalanceDB.get_global("currency_symbol", "")
	_label.text = "%s\n%s%s" % [title, symbol, HUD.format_number(remaining())]
	var affordable := GameState.credits > 0
	_label.modulate = Palette.CREAM if affordable else Palette.CHROME
	_mat.set_shader_parameter("fill", float(paid()) / float(maxi(cost, 1)))
	var words := _label.font.get_multiline_string_size(_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, _label.font_size) * _label.pixel_size
	var card := words + Vector2(0.44, 0.16)
	(_tag.mesh as QuadMesh).size = card
	(_tag.material_override as ShaderMaterial).set_shader_parameter("size", card)


func _on_body_entered(body: Node3D) -> void:
	if body.get("collects_cash"):
		_standing = body
		_stand_time = 0.0
		_drain_accum = 0.0
		_mat.set_shader_parameter("active", 1.0)


func _on_body_exited(body: Node3D) -> void:
	if body == _standing:
		_standing = null
		_mat.set_shader_parameter("active", 0.0)


func _physics_process(delta: float) -> void:
	if _standing == null or _done or not visible or cost <= 0:
		return
	var cfg: Dictionary = BalanceDB.get_global("unlock_pad", {})
	if remaining() <= 0:  # already paid in full (an old save, or the price came down)
		_finish()
		return
	_stand_time += delta
	if _stand_time < float(cfg.get("start_delay", 0.25)) or GameState.credits <= 0:
		return
	# Drain the full price in about drain_time seconds, with a minimum rate so
	# cheap pads don't feel sluggish.
	var seconds := drain_time if drain_time > 0.0 else float(cfg.get("drain_time", 1.5))
	var rate := maxf(float(cost) / seconds, float(cfg.get("min_drain_per_second", 60)))
	_drain_accum += rate * delta
	var amount := mini(mini(int(_drain_accum), remaining()), GameState.credits)
	if amount <= 0:
		return
	_drain_accum -= amount
	if not GameState.try_spend(amount):
		return
	GameState.pad_paid[pad_id] = paid() + amount
	_coin_timer -= delta
	if _coin_timer <= 0.0:
		_coin_timer = float(cfg.get("coin_interval", 0.06))
		_fly_coin()
		EventBus.sfx_requested.emit("pad_tick")
	_refresh()
	if remaining() <= 0:
		_finish()


func _finish() -> void:
	_done = true
	GameState.pad_paid.erase(pad_id)
	purchased.emit(self)


func _fly_coin() -> void:
	var coin: Node3D
	if _coins.is_empty():
		coin = ModelFactory.coin()
		add_child(coin)
	else:
		coin = _coins.pop_back()
	coin.visible = true
	var start := to_local(_standing.global_position + Vector3.UP * 1.0)
	var end := Vector3(randf_range(-0.2, 0.2), 0.15, randf_range(-0.2, 0.2))
	coin.position = start
	var tw := coin.create_tween()
	tw.tween_method(func(t: float) -> void:
		coin.position = start.lerp(end, t) + Vector3.UP * sin(t * PI) * 0.8, 0.0, 1.0, 0.3)
	tw.tween_callback(func() -> void:
		coin.visible = false
		_coins.append(coin))


## Pop-in animation used when a pad is revealed.
func reveal() -> void:
	visible = true
	scale = Vector3.ONE * 0.1
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh()


func hide_pad() -> void:
	visible = false
	_standing = null
	process_mode = Node.PROCESS_MODE_DISABLED


func show_pad() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	reveal()
	# Re-detect a captain who's already standing here.
	for body in _zone.get_overlapping_bodies():
		_on_body_entered(body)
