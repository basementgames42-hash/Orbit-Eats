class_name CarrierZone
extends Area3D
## Floor zone that tracks carriers (captain, robots) standing in it and emits
## `carrier_tick` every time a carrier's `pickup_time` elapses while inside.
## Draws a flat floor marker sized from its BoxShape3D.

signal carrier_entered(carrier: Node3D)
signal carrier_exited(carrier: Node3D)
signal carrier_tick(carrier: Node3D)

@export var marker_color: Color = Color(1, 0.956863, 0.878431, 0.35)
@export var active_color: Color = Color(1, 0.788235, 0.235294, 0.6)

var carriers: Array[Node3D] = []
var _timers: Dictionary = {}  # carrier -> seconds accumulated
var _marker_mat: StandardMaterial3D
var _marker: MeshInstance3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_marker()


## Rebuild the floor marker after the collision shape was changed in code.
func rebuild_marker() -> void:
	if _marker:
		_marker.queue_free()
		_marker = null
	_build_marker()


func _build_marker() -> void:
	var shape_node := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null or not (shape_node.shape is BoxShape3D):
		return
	var size: Vector3 = (shape_node.shape as BoxShape3D).size
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x, size.z)
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.albedo_color = marker_color
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = _marker_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(shape_node.position.x, 0.02 - position.y, shape_node.position.z)
	add_child(mi)
	_marker = mi


func has_carriers() -> bool:
	return not carriers.is_empty()


## True if any carrier in the zone can serve customers (captain or Cashier-bot).
func has_server() -> bool:
	for c in carriers:
		if c.get("is_server"):
			return true
	return false


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("carrier") or carriers.has(body):
		return
	carriers.append(body)
	_timers[body] = 0.0
	_update_marker()
	carrier_entered.emit(body)


func _on_body_exited(body: Node3D) -> void:
	if not carriers.has(body):
		return
	carriers.erase(body)
	_timers.erase(body)
	_update_marker()
	carrier_exited.emit(body)


func _update_marker() -> void:
	if _marker_mat:
		_marker_mat.albedo_color = active_color if has_carriers() else marker_color


func _physics_process(delta: float) -> void:
	for c in carriers.duplicate():
		if not is_instance_valid(c):
			carriers.erase(c)
			continue
		var interval := maxf(0.02, float(c.get("pickup_time")))
		_timers[c] += delta
		while _timers[c] >= interval:
			_timers[c] -= interval
			carrier_tick.emit(c)
