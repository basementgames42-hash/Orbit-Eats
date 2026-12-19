class_name CashPile
extends Node3D
## A growing pile of cash left by paying customers. Carriers with
## `collects_cash` scoop it all up by walking onto it.
## Cash left lying around too long gets swiped: a countdown shows over the
## pile for the last few seconds, then part of it vanishes (global "cash":
## steal_seconds, steal_warning_seconds, steal_fraction). Off in the tutorial.

## Lift the bills (e.g. onto a tabletop) without moving the floor zone.
@export var pile_offset: Vector3 = Vector3.ZERO
## Override the pickup zone size (zero keeps the scene's shape).
@export var zone_size: Vector3 = Vector3.ZERO

@onready var bills_root: Node3D = $Bills
@onready var zone: CarrierZone = $Zone

var total: int = 0
var bill_value: int = 5
var max_visible: int = 40
var _bills: Array[Node3D] = []
var _save_id: String = ""
var _spare: Array[Node3D] = []
var _steal_left: float = -1.0
var _timer_label: Label3D
var _vacuum_t: float = 0.0
## The sneaky alien walking up to swipe the pile (null when none).
var _thief: Node3D = null
var _thief_sack: Node3D = null
var _thief_tween: Tween
var _thief_from: Vector3
var _hide_empty_marker := false


func _ready() -> void:
	var cfg: Dictionary = BalanceDB.get_global("cash", {})
	bill_value = maxi(1, int(cfg.get("bill_value", bill_value)))
	max_visible = int(cfg.get("max_visible_bills", max_visible))
	bills_root.position = pile_offset
	if zone_size != Vector3.ZERO:
		var shape_node: CollisionShape3D = zone.get_node("CollisionShape3D")
		var box := BoxShape3D.new()
		box.size = zone_size
		shape_node.shape = box
		zone.rebuild_marker()
		# Table piles: a soft round marker, only while there's cash to grab.
		zone.set_marker_corner(9.0)
		_hide_empty_marker = true
	zone.carrier_entered.connect(_try_collect)
	zone.carrier_tick.connect(_try_collect)
	# Uncollected cash survives closing the game.
	var scene := get_tree().current_scene
	_save_id = str(scene.get_path_to(self)) if scene and scene.is_ancestor_of(self) else str(get_path())
	var saved := int(GameState.cash_piles.get(_save_id, 0))
	if saved > 0:
		total = 0
		add(saved)


func add(amount: int) -> void:
	if total <= 0:
		_steal_left = _steal_seconds(BalanceDB.get_global("cash", {}))
	total += amount
	_remember()
	var wanted := mini(max_visible, ceili(float(total) / float(bill_value)))
	while _bills.size() < wanted:
		var bill := _get_bill()
		var target := _slot(_bills.size())
		_bills.append(bill)
		bill.position = target + Vector3.UP * 0.8
		bill.rotation.y = randf_range(-0.04, 0.04)  # neat stacks, just not machine-perfect
		bill.create_tween().tween_property(bill, "position", target, 0.25) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _slot(i: int) -> Vector3:
	var layer := i / 4
	var col := i % 2
	var row := (i / 2) % 2
	return Vector3((col - 0.5) * 0.4, 0.04 + layer * 0.07, (row - 0.5) * 0.24)


func _try_collect(carrier: Node3D) -> void:
	if total <= 0 or not carrier.get("collects_cash"):
		return
	var amount := total
	total = 0
	_steal_left = -1.0
	_show_timer(-1.0)
	_remember()
	if _thief:
		_thief_flee(true)  # beaten to it: the thief runs off empty-handed
	var interval := float(BalanceDB.get_global("cash", {}).get("collect_interval", 0.03))
	for i in range(_bills.size() - 1, -1, -1):
		var bill := _bills[i]
		var delay := (_bills.size() - 1 - i) * interval
		var tw := bill.create_tween()
		tw.tween_interval(delay)
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(carrier):
				var target := bills_root.to_local(carrier.global_position + Vector3.UP * 0.9)
				bill.position = bill.position.lerp(target, t), 0.0, 1.0, 0.25)
		tw.tween_callback(_recycle.bind(bill))
	_bills.clear()
	GameState.add_credits(amount)
	EventBus.cash_collected.emit(amount, global_position)
	FloatingText.spawn(get_parent(), carrier.global_position + Vector3.UP * 1.8, "+%s%s" % [BalanceDB.get_global("currency_symbol", ""), str(amount)])


func _get_bill() -> Node3D:
	var bill: Node3D = _spare.pop_back() if not _spare.is_empty() else ModelFactory.cash_bill()
	if bill.get_parent() == null:
		bills_root.add_child(bill)
	bill.visible = true
	return bill


func _recycle(bill: Node3D) -> void:
	bill.visible = false
	_spare.append(bill)


func _remember() -> void:
	if _save_id.is_empty():
		return
	if total > 0:
		GameState.cash_piles[_save_id] = total
	else:
		GameState.cash_piles.erase(_save_id)


# --- Theft -------------------------------------------------------------------

func _process(delta: float) -> void:
	if _hide_empty_marker:
		zone.set_marker_visible(total > 0)
	if total <= 0:
		return
	var cfg: Dictionary = BalanceDB.get_global("cash", {})
	if GameState.is_unlocked("cash_vacuum"):
		_show_timer(-1.0)
		_vacuum_t += delta
		if _vacuum_t >= float(cfg.get("vacuum_seconds", 6.0)):
			_vacuum_t = 0.0
			_vacuum_collect()
		return
	if _thief or _steal_left < 0.0 or not GameState.penalties_active():
		return
	_steal_left -= delta
	var warn := float(cfg.get("steal_warning_seconds", 15.0))
	_show_timer(_steal_left if _steal_left <= warn else -1.0)
	if _steal_left <= warn:
		# Shown once ever, before the first theft can happen.
		EventBus.onboarding_hint.emit("cash_theft_warn", "Quick! Cash left lying around gets swiped when its red timer hits zero. Walk over it to grab it!")
	if _steal_left <= 0.0:
		_send_thief()


## Seconds until this pile gets swiped (-1 when empty or off).
func seconds_until_stolen() -> float:
	return _steal_left if total > 0 else -1.0


func _show_timer(seconds: float) -> void:
	if seconds < 0.0:
		if _timer_label:
			_timer_label.visible = false
		return
	if _timer_label == null:
		_timer_label = Label3D.new()
		_timer_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_timer_label.no_depth_test = true
		_timer_label.fixed_size = false
		_timer_label.pixel_size = 0.006
		_timer_label.font_size = 96
		_timer_label.outline_size = 24
		_timer_label.modulate = Color("#FF5A5F")
		_timer_label.outline_modulate = Color(0.1, 0.05, 0.15)
		_timer_label.position = pile_offset + Vector3(0, 1.0, 0)
		add_child(_timer_label)
	_timer_label.visible = true
	_timer_label.text = "%ds" % ceili(seconds) if seconds > 0.0 else "!"
	var pulse := 1.0 + 0.12 * absf(sin(seconds * PI))
	_timer_label.scale = Vector3.ONE * pulse


## Where the thief sneaks in from: a few metres from the pile, as close to
## the diner's entrance side (the customers' spawn point) as it can get with
## a clear straight walk to the pile, so it never walks through counters,
## tables or walls.
func _thief_start() -> Vector3:
	var pile_pos := global_position + pile_offset
	pile_pos.y = global_position.y
	var dir := Vector3(1, 0, 1).normalized()
	var scene := get_tree().current_scene
	var spawn := scene.find_child("SpawnPoint", true, false) as Node3D if scene else null
	if spawn:
		var d := spawn.global_position - pile_pos
		d.y = 0.0
		if d.length() > 0.5:
			dir = d.normalized()
	var dist := float(BalanceDB.get_global("cash", {}).get("thief_distance", 5.0))
	if not is_inside_tree():
		return pile_pos + dir * dist
	var space := get_world_3d().direct_space_state
	for step: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
		var cand := dir.rotated(Vector3.UP, deg_to_rad(30.0 * step))
		for reach: float in [1.0, 0.7]:
			var start: Vector3 = pile_pos + cand * dist * reach
			if _clear_walk(space, start, pile_pos):
				return start
	return pile_pos + dir * dist


## True when nothing solid stands between `a` and just short of `b`, and `a`
## itself is in the open.
func _clear_walk(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var up := Vector3.UP * 0.45
	var point := PhysicsPointQueryParameters3D.new()
	point.position = a + up
	point.collision_mask = 1
	if not space.intersect_point(point, 1).is_empty():
		return false
	var end := b + (a - b).normalized() * 0.75
	var ray := PhysicsRayQueryParameters3D.create(a + up, end + up, 1)
	return space.intersect_ray(ray).is_empty()


## The countdown ran out: a masked alien sneaks up to the pile with a loot
## sack. Grabbing the cash before it arrives sends it off empty-handed.
func _send_thief() -> void:
	_steal_left = -1.0
	_show_timer(0.0)
	var start := _thief_start()
	_thief_from = start
	var target := global_position + pile_offset
	target.y = global_position.y
	var to_pile := target - start
	to_pile.y = 0.0
	# Stop just short of the bills.
	target = start + to_pile.normalized() * maxf(to_pile.length() - 0.55, 0.0)
	_thief = _make_thief()
	add_child(_thief)
	_thief.global_position = start
	_face_thief(to_pile)
	_thief.scale = Vector3.ONE * 0.2
	Juice.dust_puff(get_parent(), start, 0.6)
	EventBus.sfx_requested.emit("jump")
	var speed := float(BalanceDB.get_global("cash", {}).get("thief_speed", 4.0))
	var secs := maxf(start.distance_to(target) / speed, 0.3)
	_thief_tween = _thief.create_tween()
	_thief_tween.tween_property(_thief, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_thief_tween.tween_method(_thief_walk.bind(start, target), 0.0, 1.0, secs)
	_thief_tween.tween_callback(_thief_arrived)


## Tiptoe hop along the line from `a` to `b`.
func _thief_walk(t: float, a: Vector3, b: Vector3) -> void:
	if _thief == null:
		return
	var pos := a.lerp(b, t)
	pos.y += absf(sin(t * PI * 7.0)) * 0.12
	_thief.global_position = pos


func _face_thief(dir: Vector3) -> void:
	dir.y = 0.0
	if _thief and dir.length() > 0.01:
		_thief.global_rotation.y = atan2(-dir.x, -dir.z)  # models face -Z


func _thief_arrived() -> void:
	if _thief == null:
		return
	if total <= 0:
		_thief_flee(true)
		return
	_steal(BalanceDB.get_global("cash", {}))
	# A quick gloating wiggle, then off it goes.
	var tw := _thief.create_tween()
	tw.tween_property(_thief, "rotation:z", 0.25, 0.08)
	tw.tween_property(_thief, "rotation:z", -0.25, 0.12)
	tw.tween_property(_thief, "rotation:z", 0.0, 0.08)
	tw.tween_callback(_thief_flee.bind(false))


## Runs back the way it came, shrinking away. Empty-handed, it shrugs first.
func _thief_flee(empty: bool) -> void:
	if _thief == null:
		return
	if _thief_tween:
		_thief_tween.kill()
	var thief := _thief
	_thief = null
	_thief_sack = null
	_show_timer(-1.0)
	if empty:
		FloatingText.spawn(get_parent(), thief.global_position + Vector3.UP * 1.5, "Too slow!", Palette.CREAM, 56)
		AudioManager.haptic(AudioManager.HAPTIC_FIRM)
	var from := thief.global_position
	from.y = global_position.y
	var away := _thief_from - from
	away.y = 0.0
	if away.length() < 0.5:
		away = Vector3(0, 0, 4)
	var to := from + away.normalized() * maxf(away.length(), 3.0)
	thief.global_rotation.y = atan2(-away.x, -away.z)
	var speed := float(BalanceDB.get_global("cash", {}).get("thief_speed", 4.0)) * 1.6
	var secs := maxf(from.distance_to(to) / speed, 0.3)
	var tw := thief.create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(thief):
			var p := from.lerp(to, t)
			p.y += absf(sin(t * PI * 9.0)) * 0.15
			thief.global_position = p, 0.0, 1.0, secs)
	tw.parallel().tween_property(thief, "scale", Vector3.ONE * 0.1, 0.25).set_delay(maxf(secs - 0.25, 0.0))
	tw.tween_callback(func() -> void:
		if is_instance_valid(thief):
			Juice.dust_puff(get_parent(), thief.global_position, 0.5)
			thief.queue_free())


## A customer species in a bandit mask, holding a loot sack.
func _make_thief() -> Node3D:
	var root := Node3D.new()
	root.name = "Thief"
	root.top_level = true
	var kinds := ["gloomer", "blorp", "zipper"]
	var body := ModelFactory.species(kinds[randi() % kinds.size()])
	ModelFactory.make_character(body)
	root.add_child(body)
	var box := _model_bounds(body)
	var h := maxf(box.size.y, 0.6)
	var r := maxf(maxf(box.size.x, box.size.z) * 0.5, 0.25)
	var mid := box.get_center()
	# Bandit mask: a dark band round the head with two tails at the back.
	var band := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 1.06
	cyl.bottom_radius = r * 1.06
	cyl.height = h * 0.11
	cyl.radial_segments = 20
	band.mesh = cyl
	band.material_override = Palette.mat(Palette.DARK)
	band.position = Vector3(mid.x, box.position.y + h * 0.72, mid.z)
	root.add_child(band)
	for side in [-1.0, 1.0]:
		var tail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, h * 0.08, 0.22)
		tail.mesh = bm
		tail.material_override = Palette.mat(Palette.DARK)
		tail.position = band.position + Vector3(side * 0.07, -h * 0.03, r * 1.1)
		tail.rotation = Vector3(0.5, side * 0.35, 0)
		root.add_child(tail)
	# Loot sack held at the side.
	_thief_sack = Node3D.new()
	_thief_sack.position = Vector3(r + 0.12, box.position.y + h * 0.35, 0)
	var sack := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.36
	sack.mesh = sm
	sack.material_override = Palette.mat(Color("#B08A5A"))
	_thief_sack.add_child(sack)
	var knot := MeshInstance3D.new()
	var km := CylinderMesh.new()
	km.top_radius = 0.06
	km.bottom_radius = 0.04
	km.height = 0.12
	knot.mesh = km
	knot.material_override = Palette.mat(Color("#8A6A42"))
	knot.position.y = 0.2
	_thief_sack.add_child(knot)
	root.add_child(_thief_sack)
	return root


static func _model_bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := _relative_xform(node, mi) * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out if not first else AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 1.0, 0.6))


static func _relative_xform(root: Node3D, n: Node3D) -> Transform3D:
	var x := Transform3D.IDENTITY
	var cur: Node = n
	while cur and cur != root:
		if cur is Node3D:
			x = (cur as Node3D).transform * x
		cur = cur.get_parent()
	return x


## The thief takes part of the pile: those bills fly into its sack.
func _steal(cfg: Dictionary) -> void:
	var amount := clampi(roundi(total * float(cfg.get("steal_fraction", 0.5))), 1, total)
	total -= amount
	_remember()
	var keep := mini(max_visible, ceili(float(total) / float(bill_value))) if total > 0 else 0
	var sack := _thief_sack
	var n := 0
	while _bills.size() > keep:
		var bill: Node3D = _bills.pop_back()
		var start := bill.position
		var tw := bill.create_tween()
		tw.tween_interval(n * 0.03)
		tw.tween_method(func(t: float) -> void:
			var end := bills_root.to_local(sack.global_position) if is_instance_valid(sack) else start + Vector3.UP * 2.0
			bill.position = start.lerp(end, t) + Vector3.UP * sin(t * PI) * 0.6, 0.0, 1.0, 0.3)
		tw.tween_callback(_recycle.bind(bill))
		n += 1
	if sack:
		var puff := sack.create_tween()
		puff.tween_property(sack, "scale", Vector3.ONE * 1.5, 0.3 + n * 0.03).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	FloatingText.spawn(get_parent(), global_position + pile_offset + Vector3.UP * 1.6, "Swiped! -%s" % MenuPanel.money(amount), Color("#FF5A5F"), 60)
	EventBus.sfx_requested.emit("sad")
	EventBus.cash_stolen.emit(amount, global_position)
	EventBus.onboarding_hint.emit("cash_theft", "Some cash got swiped! Collect it sooner, or buy the Cash Vacuum to collect it for you.")
	_show_timer(-1.0)
	_steal_left = _steal_seconds(cfg) if total > 0 else -1.0


## The Cash Vacuum unlock: the pile whooshes up into the credits by itself.
func _vacuum_collect() -> void:
	var amount := total
	total = 0
	_steal_left = -1.0
	_remember()
	if _thief:
		_thief_flee(true)
	for bill in _bills:
		var tw := bill.create_tween().set_parallel()
		tw.tween_property(bill, "position", bill.position + Vector3(0, 2.5, 0), 0.35).set_ease(Tween.EASE_IN)
		tw.tween_property(bill, "scale", Vector3.ONE * 0.2, 0.35)
		tw.chain().tween_callback(func() -> void:
			bill.scale = Vector3.ONE
			_recycle(bill))
	_bills.clear()
	GameState.add_credits(amount)
	EventBus.cash_collected.emit(amount, global_position)
	EventBus.sfx_requested.emit("coin")
	FloatingText.spawn(get_parent(), global_position + pile_offset + Vector3.UP * 1.4, "+%s" % MenuPanel.money(amount))


## Seconds before uncollected cash is swiped (planets can be gentler).
static func _steal_seconds(cfg: Dictionary) -> float:
	var planet: Dictionary = BalanceDB.get_planet_value("penalties", {})
	return float(planet.get("steal_seconds", cfg.get("steal_seconds", 45.0)))
