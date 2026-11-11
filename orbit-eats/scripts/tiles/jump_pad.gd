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
var _visual: Node3D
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
	_visual = ModelFactory.glb("jump_pad")
	if _visual == null:
		_visual = Node3D.new()
		var base := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius * 1.08
		cyl.height = 0.14
		cyl.radial_segments = 20
		cyl.rings = 1
		base.mesh = cyl
		base.material_override = Palette.mat(Palette.STORM_PURPLE)
		base.position.y = 0.07
		_visual.add_child(base)
	add_child(_visual)
	# Glowing ring that pulses so the pad reads as "step here".
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.7
	torus.outer_radius = radius * 0.86
	torus.rings = 20
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring.material_override = Palette.mat(Palette.SUNSET_ORANGE, 1.6)
	_ring.position.y = 0.16
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	# Arrow pointing across the gap.
	if target:
		var arrow := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = radius * 0.4
		cone.height = radius * 0.7
		cone.radial_segments = 3
		cone.rings = 1
		arrow.mesh = cone
		arrow.material_override = Palette.mat(Palette.CREAM, 0.6)
		arrow.rotation_degrees = Vector3(-90, 0, 0)
		arrow.scale = Vector3(1, 1, 0.2)
		arrow.position.y = 0.18
		var holder := Node3D.new()
		holder.name = "Arrow"
		holder.add_child(arrow)
		add_child(holder)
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
