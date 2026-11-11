class_name MeteorShower
extends Node3D
## Eruption bonus: while the rush is on, glowing Credit meteors fall onto
## random walkable spots. Walk over one to grab it before it cools
## (lifetime seconds). Value: income_seconds of the current income rate,
## at least min_value. Config: rush → "meteors".

@export var captain_path: NodePath

var _captain: Node3D
var _cfg: Dictionary
var _next: float = 0.0
var meteors: Array[Node3D] = []


func _ready() -> void:
	_captain = get_node_or_null(captain_path)
	_cfg = BalanceDB.get_planet_value("rush", {}).get("meteors", {})
	if _cfg.is_empty():
		set_process(false)


func meteor_value() -> int:
	var by_income := GameState.avg_income_per_min / 60.0 * float(_cfg.get("income_seconds", 12.0))
	return maxi(int(_cfg.get("min_value", 1500)), roundi(by_income))


func _process(delta: float) -> void:
	_update_meteors(delta)
	if not Economy.rush_active:
		return
	_next -= delta
	if _next <= 0.0:
		var iv: Array = _cfg.get("interval", [2.5, 5.0])
		_next = randf_range(float(iv[0]), float(iv[1]))
		var spot := _random_spot()
		if spot != Vector3.INF:
			spawn_meteor(spot)


func _random_spot() -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.INF
	for i in 6:
		var p := NavigationServer3D.map_get_random_point(map, 1, true)
		if _captain == null or p.distance_to(_captain.global_position) > 1.5:
			return Vector3(p.x, 0.0, p.z)
	return Vector3.INF


func spawn_meteor(spot: Vector3) -> Node3D:
	var m := Node3D.new()
	m.name = "Meteor"
	var art := ModelFactory.glb("credit_meteor")
	if art == null:
		art = Node3D.new()
		var s := SphereMesh.new()
		s.radius = 0.32
		s.height = 0.56
		s.radial_segments = 10
		s.rings = 5
		var rock := MeshInstance3D.new()
		rock.mesh = s
		rock.material_override = Palette.mat(Color("#3A3A44"))
		rock.position.y = 0.28
		art.add_child(rock)
		var coin := ModelFactory.coin()
		coin.position = Vector3(0, 0.6, 0)
		coin.scale = Vector3.ONE * 1.6
		art.add_child(coin)
	m.add_child(art)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#FFD166")
	glow.light_energy = 1.5
	glow.omni_range = 2.5
	glow.position.y = 0.6
	m.add_child(glow)
	add_child(m)
	m.set_meta("life", float(_cfg.get("lifetime", 10.0)))
	m.set_meta("landed", false)
	# Fall from the sky with a streak, then thump down.
	m.global_position = spot + Vector3(2.5, 12.0, -4.0)
	var t := m.create_tween()
	t.tween_property(m, "global_position", spot, 0.7).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		m.set_meta("landed", true)
		Juice.dust_puff(get_parent(), spot, 0.8, 10)
		EventBus.camera_shake.emit(0.1)
		EventBus.sfx_requested.emit("thud"))
	meteors.append(m)
	return m


func _update_meteors(delta: float) -> void:
	for m: Node3D in meteors.duplicate():
		if not is_instance_valid(m):
			meteors.erase(m)
			continue
		m.rotate_y(delta * 1.5)
		if not m.get_meta("landed"):
			continue
		var life: float = m.get_meta("life") - delta
		m.set_meta("life", life)
		if _captain:
			var d := m.global_position - _captain.global_position
			d.y = 0.0
			if d.length() < float(_cfg.get("pickup_radius", 1.1)):
				_collect(m)
				continue
		if life <= 0.0:
			meteors.erase(m)
			var t := m.create_tween()
			t.tween_property(m, "scale", Vector3.ONE * 0.05, 0.4)
			t.tween_callback(m.queue_free)
		elif life < 2.5:
			m.visible = fmod(life, 0.4) > 0.15  # about to cool: blink


func _collect(m: Node3D) -> void:
	meteors.erase(m)
	var value := meteor_value()
	GameState.add_credits(value)
	EventBus.cash_collected.emit(value, m.global_position)
	EventBus.meteor_collected.emit(value)
	var symbol: String = BalanceDB.get_global("currency_symbol", "")
	FloatingText.spawn(get_parent(), m.global_position + Vector3.UP * 1.2, "+%s%s" % [symbol, HUD.format_number(value)], Palette.COIN_GOLD, 90)
	m.queue_free()
