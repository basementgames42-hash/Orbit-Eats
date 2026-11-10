class_name GuideArrows
extends Node3D
## "Go here" guidance: a bouncing gold arrow above the target, plus a floor
## arrow by the captain's feet pointing towards it when it's far away.
## Used by the UnlockDirector (next unlock pad) and the Tutorial.

## Show the floor arrow when the captain is farther than this.
@export var guide_distance: float = 4.0
@export var arrow_height: float = 2.0

var captain: Node3D
var _target: Node3D
var _arrow: Node3D
var _guide: Node3D
var _time: float = 0.0


func _ready() -> void:
	_arrow = Node3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.4
	cone.bottom_radius = 0.0
	cone.height = 0.7
	cone.radial_segments = 12
	cone.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = Palette.mat(Palette.COIN_GOLD, 1.2)
	_arrow.add_child(mi)
	add_child(_arrow)

	_guide = Node3D.new()
	var flat := CylinderMesh.new()
	flat.top_radius = 0.0
	flat.bottom_radius = 0.32
	flat.height = 0.6
	flat.radial_segments = 3
	flat.rings = 1
	var gi := MeshInstance3D.new()
	gi.mesh = flat
	gi.material_override = Palette.mat(Palette.COIN_GOLD, 0.8)
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.rotation_degrees = Vector3(-90, 0, 0)  # point along -Z
	gi.scale = Vector3(1, 1, 0.15)
	_guide.add_child(gi)
	add_child(_guide)
	_hide()


## Point at `target` (any Node3D), or clear with null.
func point_at(target: Node3D) -> void:
	_target = target
	if target == null:
		_hide()


func target() -> Node3D:
	return _target


func _hide() -> void:
	_arrow.visible = false
	_guide.visible = false


func _process(delta: float) -> void:
	_time += delta
	if _target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree():
		_hide()
		return
	var pos := _target.global_position
	_arrow.visible = true
	_arrow.global_position = pos + Vector3.UP * (arrow_height + absf(sin(_time * 4.0)) * 0.5)
	_arrow.rotation.y += delta * 2.0
	if captain:
		var to := pos - captain.global_position
		to.y = 0.0
		_guide.visible = to.length() > guide_distance
		if _guide.visible:
			var dir := to.normalized()
			_guide.global_position = captain.global_position + dir * (1.3 + sin(_time * 6.0) * 0.12) + Vector3.UP * 0.08
			_guide.rotation.y = atan2(-dir.x, -dir.z)
