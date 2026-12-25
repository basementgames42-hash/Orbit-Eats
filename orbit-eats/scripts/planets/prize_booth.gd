class_name PrizeBooth
extends StaticBody3D
## The weekend diners' Prize Booth (the "grand_prize" unlock's showcase):
## this weekend's prize turning on a gold pedestal under a PRIZES sign, with
## chase lights along the counter. Once the Grand Prize is bought the lights
## race, the prize spins faster and stars burst out. Each map draws its own
## booth around it.

const PRIZE_UNLOCK := "grand_prize"

var _prize: Node3D
var _prize_y: float = 0.0
var _lights: ChaseLights
var _won: bool = false
var _calm: bool = false
var _t: float = 0.0


## Builds the booth at `pos` with a `size` collider. `draw` adds the booth
## itself to a PropKit; the prize stands on `prize_at`, the sign (colours
## `board` and `neon`) hangs at `sign_at` and the bulbs run between the two
## ends in `bulbs`.
static func build(parent: Node3D, pos: Vector3, size: Vector3, prize_at: Vector3, sign_at: Vector3, bulbs: Array[Vector3],
		board: Color, neon: Color, draw: Callable) -> PrizeBooth:
	var b := PrizeBooth.new()
	b.name = "PrizeBooth"
	b.position = pos
	b.add_to_group("navmesh_source")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	b.add_child(shape)
	var k := PropKit.new()
	draw.call(k)
	k.rough = 0.35
	k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(0.3, 0), Vector2(0.31, 0.05), Vector2(0.21, 0.1), Vector2(0.19, 0.2), Vector2(0.27, 0.27), Vector2(0.27, 0.31), Vector2(0, 0.31)]), prize_at, FairProps.GOLD, 0.1)
	k.commit(b, "Booth", true, true)
	b._hang_sign(sign_at, board, neon)
	b._lights = ChaseLights.add(b, ChaseLights.line(bulbs[0], bulbs[1], 13), 0.055)
	b._show_prize(prize_at + Vector3(0, 0.36, 0))
	parent.add_child(b)
	return b


func _ready() -> void:
	_calm = bool(GameState.get_setting("reduce_motion", false))
	_won = GameState.is_unlocked(PRIZE_UNLOCK)
	_lights.speed = 7.0 if _won else 2.5
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == PRIZE_UNLOCK:
			_celebrate())


func _process(delta: float) -> void:
	if _prize == null or _calm:
		return
	_t += delta
	_prize.rotation.y += delta * (2.2 if _won else 0.9)
	_prize.position.y = _prize_y + sin(_t * 2.0) * 0.05


func _hang_sign(at: Vector3, board: Color, neon: Color) -> void:
	var k := PropKit.new()
	k.rough = 0.4
	k.plate(PropKit.rounded(Vector2(2.0, 0.56), 0.2), 0.12, at, FairProps.CREAM, 0.04)
	k.plate(PropKit.rounded(Vector2(1.86, 0.42), 0.15), 0.05, at + Vector3(0, 0, 0.055), board, 0.015)
	k.push(at + Vector3(0, 0, 0.085), Vector3(PI * 0.5, 0, 0))
	k.tube(PropKit.loop(Vector2(1.77, 0.34), 0.12), 0.018, neon, 1.0)
	k.pop()
	k.commit(self, "SignBoard", false, false)
	var label := Label3D.new()
	label.text = "PRIZES"
	label.font = Fonts.heavy
	label.font_size = 72
	label.pixel_size = 0.0045
	label.outline_size = 16
	label.modulate = Color("#FFF8EC")
	label.outline_modulate = neon.darkened(0.45)
	label.position = at + Vector3(0, 0, 0.1)
	label.double_sided = false
	add_child(label)


## The map's prize hat, blown up to over a metre across, slowly turning.
func _show_prize(at: Vector3) -> void:
	var prize_id := str(WeekendEvent.map_for(BalanceDB.current_planet_id).get("prize", {}).get("id", "ringmaster_hat"))
	var hat := Cosmetics.accessory(str(Cosmetics.def(prize_id).get("accessory", "top_hat")))
	if hat == null:
		return
	_prize = Node3D.new()
	_prize.name = "Prize"
	_prize.position = at
	_prize_y = at.y
	# Hats are drawn where they sit on the chef's head; bring this one down
	# to the pedestal and centre it.
	var box := AABB()
	for mi: MeshInstance3D in hat.find_children("*", "MeshInstance3D", true, false):
		box = mi.get_aabb() if box.size == Vector3.ZERO else box.merge(mi.get_aabb())
	var size := 1.15 / maxf(0.01, maxf(box.size.x, box.size.z))
	hat.scale = Vector3.ONE * size
	hat.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * size
	_prize.add_child(hat)
	add_child(_prize)
	var glow := PropKit.halo(1.7, Color(1.0, 0.84, 0.45, 0.3))
	glow.position = at + Vector3(0, 0.25, -0.5)
	add_child(glow)


func _celebrate() -> void:
	_won = true
	_lights.speed = 7.0
	for i in 3:
		get_tree().create_timer(0.35 * i).timeout.connect(func() -> void:
			if is_inside_tree():
				Juice.star_burst(get_parent(), global_position + Vector3((i - 1) * 0.8, 2.4, 0.4), SceneProps.PARTY, 30, 1.7))
