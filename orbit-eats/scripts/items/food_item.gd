class_name FoodItem
extends Node3D
## A single pooled food item. It moves between station piles, carry stacks,
## the counter and customers by reparenting and flying to its new slot.
## Hot items (hot food twist) steam while warm; their warmth timer starts when
## they're picked up and pauses under a Heat Lamp.

const SCENE_PATH := "res://scenes/items/food_item.tscn"
const FLY_TIME := 0.18

var product_id: String = ""
var hot: bool = false
var warmth_left: float = 0.0
var warmth_total: float = 1.0
var warmth_started: bool = false
var warmth_paused: bool = false

var _visuals: Dictionary = {}  # dish -> Node3D (pooled items are reused on every planet)
var _tween: Tween
var _steam: Node3D
var _steam_time: float = 0.0
var _pulse_left: float = 0.0
static var _steam_mat: StandardMaterial3D


static func spawn(product: String, parent: Node) -> FoodItem:
	var item: FoodItem = Pools.acquire(load(SCENE_PATH), parent)
	item.setup(product)
	return item


func setup(product: String) -> void:
	product_id = product
	for v: Node3D in _visuals.values():
		v.visible = false
	var dish := ModelFactory.dish(product)
	if not _visuals.has(dish):
		var v := ModelFactory.food(product)
		add_child(v)
		_visuals[dish] = v
	_visuals[dish].visible = true
	var hf := TwistManager.hot_food()
	hot = hf != null and hf.is_hot(product)
	warmth_total = hf.warmth_time() if hot else 1.0
	warmth_left = warmth_total
	warmth_started = false
	warmth_paused = false
	_pulse_left = 0.0
	if hot and _steam == null:
		_build_steam()
	if _steam:
		_steam.visible = hot
	set_process(hot)


# --- Hot food ------------------------------------------------------------------

func is_warm() -> bool:
	return hot and warmth_left > 0.0


## Starts cooling (called when the item is first picked up).
func start_warmth() -> void:
	if hot:
		warmth_started = true


## A few seconds of bigger steam, used when teaching the twist.
func pulse_steam(seconds: float = 2.5) -> void:
	_pulse_left = seconds


## Snapshot used for payment ("served warm?").
func serve_state() -> Dictionary:
	var s := {"warm": is_warm()}
	if has_meta("sparkle"):  # Prism Peak: caught in a prism beam
		s["sparkle"] = true
	return s


func _build_steam() -> void:
	if _steam_mat == null:
		_steam_mat = StandardMaterial3D.new()
		_steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_steam_mat.albedo_color = Color(1, 1, 1, 0.75)
	_steam = Node3D.new()
	_steam.name = "Steam"
	add_child(_steam)
	var puff := SphereMesh.new()
	puff.radius = 0.065
	puff.height = 0.13
	puff.radial_segments = 8
	puff.rings = 4
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = puff
		mi.material_override = _steam_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_steam.add_child(mi)


func _process(delta: float) -> void:
	if not hot:
		return
	if warmth_started and not warmth_paused and warmth_left > 0.0:
		warmth_left = maxf(0.0, warmth_left - delta)
	var warm := warmth_left > 0.0
	_steam.visible = warm
	if not warm:
		return
	_steam_time += delta
	_pulse_left = maxf(0.0, _pulse_left - delta)
	var flicker_window := float(BalanceDB.get_global("twists", {}).get("steam_flicker_seconds", 5.0))
	if warmth_started and warmth_left < flicker_window:
		_steam.visible = fmod(_steam_time, 0.4) < 0.25  # running out: flicker
	var big := 1.0 + (0.8 + sin(_steam_time * 14.0) * 0.4 if _pulse_left > 0.0 else 0.0)
	for i in _steam.get_child_count():
		var p := fmod(_steam_time * 0.8 + i / 3.0, 1.0)  # 0..1 rise phase
		var puff := _steam.get_child(i) as Node3D
		puff.position = Vector3(sin(p * TAU + i * 2.1) * 0.06, 0.24 + p * 0.45 * big, 0)
		puff.scale = Vector3.ONE * (1.0 - p * 0.6) * big


## Reparent to new_parent (keeping the world position) and fly to local_target.
func fly_to(new_parent: Node3D, local_target: Vector3, on_done: Callable = Callable()) -> void:
	if _tween:
		_tween.kill()
	if get_parent() != new_parent:
		reparent(new_parent, true)
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	_tween = create_tween()
	var start := position
	var peak := (start + local_target) * 0.5 + Vector3.UP * 0.6
	_tween.tween_method(func(t: float) -> void:
		position = start.lerp(peak, t).lerp(peak.lerp(local_target, t), t), 0.0, 1.0, FLY_TIME)
	if on_done.is_valid():
		_tween.tween_callback(on_done)


## Pop into existence at local_target (used when a station produces an item).
func pop_in(local_target: Vector3) -> void:
	if _tween:
		_tween.kill()
	position = local_target + Vector3.UP * 0.3
	scale = Vector3.ONE * 0.2
	_tween = create_tween().set_parallel()
	_tween.tween_property(self, "position", local_target, 0.15)
	_tween.tween_property(self, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_flying() -> bool:
	return _tween != null and _tween.is_running()


func release() -> void:
	Pools.release(self)


func _on_pool_release() -> void:
	set_process(false)
	if has_meta("sparkle"):
		remove_meta("sparkle")
		var fx := get_node_or_null("Sparkle")
		if fx:
			fx.queue_free()
	warmth_paused = false
	if _tween:
		_tween.kill()
		_tween = null
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	scale = Vector3.ONE
