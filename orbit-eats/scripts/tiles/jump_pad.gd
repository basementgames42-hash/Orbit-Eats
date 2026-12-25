class_name JumpPad
extends Node3D
## Low gravity Jump Pad: walking into it floats the captain across the gap
## to the paired pad (`target_path`). Robots and customers ignore it. When
## the lane's Sky Bridge is built (see SkyDeck) the pad switches off and
## disappears, since the walkway replaces it.

@export var target_path: NodePath
@export var lane_id: String = ""
@export var radius: float = 0.75

var target: JumpPad
var active: bool = true
var _visual: MeshInstance3D
var _ring: MeshInstance3D
var _area: Area3D
var _time: float = 0.0


func _ready() -> void:
	add_to_group("jump_pads")
	target = get_node_or_null(target_path) as JumpPad
	_build_visual()
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2  # the captain
	_area.monitorable = false
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 1.0
	cs.shape = shape
	cs.position.y = 0.5
	_area.add_child(cs)
	add_child(_area)
	# Landing inside the far pad doesn't fire it: the captain entered it
	# mid-jump, so they have to step out and back in to jump again.
	_area.body_entered.connect(_on_body_entered)
	var deck := get_tree().get_first_node_in_group("sky_deck") as SkyDeck
	if deck:
		deck.bridge_built.connect(func(id: String) -> void:
			if id == lane_id:
				_set_active(false))
		if deck.has_bridge(lane_id):
			_set_active(false)


func _build_visual() -> void:
	var k := PropKit.new()
	k.rough = 0.5
	var r := radius
	k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(r * 1.12, 0), Vector2(r * 1.14, 0.05), Vector2(r * 1.04, 0.13), Vector2(r * 0.94, 0.14), Vector2(0, 0.14)]), Vector3.ZERO, Color("#6A4C93"))
	k.torus(r * 1.02, 0.045, Vector3(0, 0.12, 0), Color("#FFD15C"), 0.1)
	k.lathe(PackedVector2Array([Vector2(0, 0.12), Vector2(r * 0.72, 0.12), Vector2(r * 0.7, 0.17), Vector2(r * 0.45, 0.21), Vector2(0, 0.225)]), Vector3.ZERO, Color("#7650B0"))
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		k.ball(0.045, Vector3(cos(a) * r * 1.02, 0.15, sin(a) * r * 1.02), Color("#FFF1FA"), Vector3(1, 0.7, 1), 0.3)
	_visual = k.commit(self, "Look", true, false)
	# A glowing ring that pulses, so the pad reads as "step here".
	var ring := PropKit.new()
	ring.torus(r * 0.8, 0.055, Vector3.ZERO, Color("#FFB347"), 0.9, Vector3.ZERO, Vector3(1, 0.7, 1))
	_ring = ring.commit(self, "Ring", false, false)
	_ring.position.y = 0.16
	# An arrow pointing across the gap.
	if target:
		var arrow := PropKit.new()
		arrow.plate(PackedVector2Array([Vector2(0, 0.4), Vector2(-0.36, 0.0), Vector2(-0.14, 0.0), Vector2(-0.14, -0.32), Vector2(0.14, -0.32), Vector2(0.14, 0.0), Vector2(0.36, 0.0)]), 0.1, Vector3(0, 0.27, 0), Color("#FFFDF5"), 0.03, 0.35, Vector3(-PI * 0.5, 0, 0))
		var holder := Node3D.new()
		holder.name = "Arrow"
		add_child(holder)
		arrow.commit(holder, "Shape", false, false)
		var dir := target.global_position - global_position
		holder.rotation.y = atan2(-dir.x, -dir.z)


func _set_active(on: bool) -> void:
	active = on
	visible = on
	_area.monitoring = on


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	var pulse := 1.0 + sin(_time * 5.0) * 0.08
	_ring.scale = Vector3(pulse, 1, pulse)
	var arrow := get_node_or_null("Arrow") as Node3D
	if arrow:
		arrow.position.y = 0.05 + absf(sin(_time * 3.0)) * 0.08


func _on_body_entered(body: Node3D) -> void:
	var captain := body as Captain
	if captain == null or not active or target == null or captain.jumping:
		return
	launch(captain)


func launch(captain: Captain) -> void:
	var twist := TwistManager.modules.get("low_gravity") as LowGravityTwist
	var duration := twist.float_time() if twist else 1.2
	var height := twist.arc_height() if twist else 2.0
	var land := twist.landing_point(global_position, target.global_position) if twist \
		else target.global_position
	if twist:
		twist.on_jump(captain)
	captain.start_jump(land, duration, height)
	var t := create_tween()
	_ring.scale = Vector3.ONE * 1.6
	t.tween_property(_ring, "scale", Vector3.ONE, 0.3)
