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

const MARKER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec4 color : source_color = vec4(1.0, 0.96, 0.88, 0.35);
uniform vec2 size = vec2(1.6, 1.2);
uniform float corner = 0.3;
float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
vec4 over(vec4 top, vec4 under) {
	float a = top.a + under.a * (1.0 - top.a);
	return vec4((top.rgb * top.a + under.rgb * under.a * (1.0 - top.a)) / max(a, 0.001), a);
}
void fragment() {
	// A faint fill with a crisp thin rim and soft rounded corners. The rim
	// casts a soft shade, so it shows up on pale floors too.
	vec2 p = (UV - 0.5) * size;
	float d = rounded_box(p, size * 0.5 - 0.08, min(corner, min(size.x, size.y) * 0.5 - 0.08));
	float aa = max(fwidth(d), 0.002);
	float off = abs(d + 0.035);
	vec4 c = vec4(0.22, 0.12, 0.25, 0.42 * (1.0 - smoothstep(0.015, 0.085, off)));
	c = over(vec4(color.rgb, (1.0 - smoothstep(-aa, aa, d)) * color.a * 0.32), c);
	c = over(vec4(mix(color.rgb, vec3(1.0), 0.5), (1.0 - smoothstep(0.0, aa * 1.5, off - 0.026)) * min(1.0, color.a * 2.2)), c);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
"""

var carriers: Array[Node3D] = []
var _timers: Dictionary = {}  # carrier -> seconds accumulated
var _marker_mat: ShaderMaterial
var _marker: MeshInstance3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_marker()


## Rebuild the floor marker after the collision shape was changed in code.
## Rounder corners (a big value makes a circle).
func set_marker_corner(r: float) -> void:
	if _marker_mat:
		_marker_mat.set_shader_parameter("corner", r)


func set_marker_visible(on: bool) -> void:
	if _marker:
		_marker.visible = on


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
	# A rounded zone with a soft fill and a brighter border, not a hard square.
	_marker_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MARKER_SHADER
	_marker_mat.shader = sh
	_marker_mat.set_shader_parameter("size", Vector2(size.x, size.z))
	_set_marker_color(marker_color)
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
	if not is_instance_valid(body):
		_forget_freed()  # a carrier freed while standing in the zone
		return
	if not carriers.has(body):
		return
	carriers.erase(body)
	_timers.erase(body)
	_update_marker()
	carrier_exited.emit(body)


## Drops carriers that were freed while inside (no exit to match them).
func _forget_freed() -> void:
	# Rebuilt rather than erased: a typed array refuses freed objects.
	var kept: Array[Node3D] = []
	for c in carriers:
		if is_instance_valid(c):
			kept.append(c)
	carriers = kept
	for k in _timers.keys():
		if not is_instance_valid(k):
			_timers.erase(k)
	_update_marker()


func _update_marker() -> void:
	if _marker_mat:
		_set_marker_color(active_color if has_carriers() else marker_color)


func _set_marker_color(c: Color) -> void:
	_marker_mat.set_shader_parameter("color", c)


func _physics_process(delta: float) -> void:
	if not carriers.all(func(c: Variant) -> bool: return is_instance_valid(c)):
		_forget_freed()
	for c in carriers.duplicate():
		var interval := maxf(0.02, float(c.get("pickup_time")))
		_timers[c] += delta
		while _timers[c] >= interval:
			_timers[c] -= interval
			carrier_tick.emit(c)
