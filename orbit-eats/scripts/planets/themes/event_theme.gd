class_name EventTheme
extends PlanetTheme
## Shared parts for the Weekend Diner event maps (Starlight Drive-In, Nebula
## Night Market; the Comet Carnival keeps its own CarnivalDecor). Adds the
## Prize Booth: a node named "PrizeBooth" (the grand_prize unlock's
## showcase) with this weekend's prize turning on a pedestal, and marquee
## lights and confetti once the Grand Prize is bought.

const PRIZE_UNLOCK := "grand_prize"

var _prize: Node3D
var _prize_y: float = 0.0
var _marquee: Array[MeshInstance3D] = []
var _won: bool = false


## Event planet id (the scene's config).
func event_id() -> String:
	return BalanceDB.current_planet_id


## Builds the booth: `dress` gets the booth root to add its own look; the
## prize sits on a pedestal at `prize_pos` (booth space).
func prize_booth(pos: Vector3, rot_y: float, size: Vector3, prize_pos: Vector3, dress: Callable) -> Node3D:
	var body := StaticBody3D.new()
	body.name = "PrizeBooth"
	body.position = pos
	body.rotation.y = rot_y
	body.add_to_group("navmesh_source")
	add_child(body)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	dress.call(body)
	cyl(body, 0.26, 0.32, 0.5, prize_pos + Vector3(0, -0.25, 0), mat(Color("#F1FAEE")), 16)
	_prize = Node3D.new()
	_prize.position = prize_pos + Vector3(0, 0.2, 0)
	_prize_y = _prize.position.y
	body.add_child(_prize)
	var prize_id := str(WeekendEvent.map_for(event_id()).get("prize", {}).get("id", ""))
	var kind := str(Cosmetics.def(prize_id).get("accessory", ""))
	if not kind.is_empty():
		var acc := Cosmetics.accessory(kind)
		if acc:
			acc.scale = Vector3.ONE * 2.0
			acc.position.y = -1.53 * 2.0  # accessories sit at head height
			_prize.add_child(acc)
	no_shadows(body)
	_won = GameState.is_unlocked(PRIZE_UNLOCK)
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == PRIZE_UNLOCK:
			_celebrate(body))
	return body


## A row of marquee bulbs (they chase once the prize is won).
func marquee(parent: Node3D, from: Vector3, to: Vector3, count: int, color: Color) -> void:
	for i in count:
		var b := ball(parent, 0.06, from.lerp(to, float(i) / maxf(1.0, count - 1.0)), mat(color, 1.0), Vector3.ONE, false)
		_marquee.append(b)


func _animate(delta: float) -> void:
	if _prize:
		_prize.rotation.y += delta * (2.2 if _won else 0.9)
		_prize.position.y = _prize_y + sin(_t * 2.0) * 0.06
	if _won:
		for i in _marquee.size():
			var on := int(_t * 4.0 + i) % 2 == 0
			_marquee[i].material_override = mat(Color("#FFF3B0") if on else Color("#FFC93C"), 3.0 if on else 0.8)
	_event_animate(delta)


func _event_animate(_delta: float) -> void:
	pass


func _celebrate(body: Node3D) -> void:
	_won = true
	var conf := CPUParticles3D.new()
	conf.position = body.position + Vector3(0, 2.6, 0)
	conf.amount = 90
	conf.one_shot = true
	conf.explosiveness = 0.9
	conf.lifetime = 2.2
	conf.direction = Vector3.UP
	conf.spread = 60.0
	conf.initial_velocity_min = 4.0
	conf.initial_velocity_max = 7.0
	conf.gravity = Vector3(0, -7.0, 0)
	conf.angular_velocity_min = -360.0
	conf.angular_velocity_max = 360.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.02, 0.08)
	conf.mesh = bm
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	grad.colors = PackedColorArray([Color("#E63946"), Color("#FFC93C"), Color("#2EC4B6"), Color("#FF7EB6")])
	conf.color_initial_ramp = grad
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	conf.material_override = m
	add_child(conf)
	conf.emitting = true
	get_tree().create_timer(3.0).timeout.connect(conf.queue_free)
