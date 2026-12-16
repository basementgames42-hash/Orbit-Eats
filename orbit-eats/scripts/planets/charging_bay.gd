class_name ChargingBay
extends Node3D
## Robot charging bay (staff hire point). Each hired robot spawns here, and
## idle robots come back to their slot.

const ROBOT_SCENES := {
	"cook_bot": preload("res://scenes/actors/robots/cook_bot.tscn"),
	"waiter_bot": preload("res://scenes/actors/robots/waiter_bot.tscn"),
	"cashier_bot": preload("res://scenes/actors/robots/cashier_bot.tscn"),
	"busser_bot": preload("res://scenes/actors/robots/busser_bot.tscn"),
	"plow_bot": preload("res://scenes/actors/robots/plow_bot.tscn"),
	"drone_bot": preload("res://scenes/actors/robots/drone_bot.tscn"),
	"golem_bot": preload("res://scenes/actors/robots/golem_bot.tscn"),
}

@export var slot_offsets: Array[Vector3] = [
	Vector3(-0.8, 0, -0.5), Vector3(0.8, 0, -0.5), Vector3(-0.8, 0, 0.6), Vector3(0.8, 0, 0.6), Vector3(0, 0, 0)]

## staff_id -> Robot. Hires with "count" > 1 (Nimbus's three Cashier-bots)
## add the extra robots as "<staff_id>_2", "<staff_id>_3".
var robots: Dictionary = {}


var _ring_mat: StandardMaterial3D
var _t: float = 0.0
## The pad, ring, slot dots and label: hidden until the first robot is hired,
## so a new player isn't left wondering what the empty teal circle is for.
var _look: Array[Node3D] = []


func _ready() -> void:
	_restyle_pad()
	_add_label()
	_set_look_visible(false)
	EventBus.unlock_purchased.connect(_on_unlock)
	for staff: Dictionary in BalanceDB.get_planet_value("staff", []):
		if GameState.is_unlocked(staff["id"]):
			_spawn.call_deferred(staff["id"], false)


## The bay used to be a big flat glowing disc that ran into the pads around
## it. Now: a smaller dark pad with a glowing teal ring and a little marker
## for each robot slot, pulsing gently.
func _restyle_pad() -> void:
	var pad := get_node_or_null("Pad") as MeshInstance3D
	if pad == null:
		return
	var base := CylinderMesh.new()
	base.top_radius = 1.25
	base.bottom_radius = 1.32
	base.height = 0.08
	base.radial_segments = 32
	base.rings = 1
	pad.mesh = base
	pad.material_override = Palette.mat(Color("#2F3346"))
	pad.position.y = 0.04
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.04
	tm.outer_radius = 1.16
	tm.rings = 48
	tm.ring_segments = 6
	ring.mesh = tm
	ring.scale = Vector3(1, 0.25, 1)
	ring.position.y = 0.09
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Palette.ROBOT_TEAL
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Palette.ROBOT_TEAL
	_ring_mat.emission_energy_multiplier = 1.2
	ring.material_override = _ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	_look.append(pad)
	_look.append(ring)
	var dot_mat := Palette.mat(Palette.ROBOT_TEAL.darkened(0.35), 0.4)
	for off in slot_offsets:
		var dot := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.22
		dm.bottom_radius = 0.22
		dm.height = 0.02
		dm.radial_segments = 16
		dm.rings = 1
		dot.mesh = dm
		dot.material_override = dot_mat
		dot.position = Vector3(off.x, 0.09, off.z) * Vector3(0.8, 1, 0.8)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dot)
		_look.append(dot)


## "ROBOT BAY" painted on the floor in front of the pad.
func _add_label() -> void:
	var l := Label3D.new()
	l.text = "ROBOT BAY"
	l.font_size = 64
	l.pixel_size = 0.006
	l.outline_size = 14
	l.modulate = Palette.ROBOT_TEAL.lightened(0.35)
	l.outline_modulate = Color("#2F3346")
	l.rotation_degrees = Vector3(-90, 0, 0)
	l.position = Vector3(0, 0.1, 1.62)
	add_child(l)
	_look.append(l)


func _set_look_visible(on: bool) -> void:
	for n in _look:
		n.visible = on
	set_process(on)


func _process(delta: float) -> void:
	if _ring_mat == null:
		return
	_t += delta
	_ring_mat.emission_energy_multiplier = 1.0 + sin(_t * 2.0) * 0.35


func _on_unlock(id: String) -> void:
	if ROBOT_SCENES.has(id):
		_spawn(id, true)


func _spawn(staff_id: String, animate: bool) -> void:
	if robots.has(staff_id) or not ROBOT_SCENES.has(staff_id):
		return
	var count := 1
	for s: Dictionary in BalanceDB.get_planet_value("staff", []):
		if s["id"] == staff_id:
			count = maxi(1, int(s.get("count", 1)))
	for i in count:
		_spawn_one(staff_id, i, animate)


func _spawn_one(staff_id: String, index: int, animate: bool) -> void:
	if not _look.is_empty() and not _look[0].visible:
		_set_look_visible(true)
	var robot: Robot = ROBOT_SCENES[staff_id].instantiate()
	robot.instance_index = index
	var slot := to_global(slot_offsets[robots.size() % slot_offsets.size()])
	robot.home = slot
	get_parent().add_child(robot)
	robot.global_position = slot
	robots[staff_id if index == 0 else "%s_%d" % [staff_id, index + 1]] = robot
	if animate:
		robot.model.scale = Vector3.ONE * 0.1
		robot.create_tween().tween_property(robot.model, "scale", Vector3.ONE, 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
