class_name MoonProps
extends Node3D
## Little lunar details outside the Moon diner, built in code: a satellite
## dish and a planted Orbit Eats flag behind the back wall, a parked moon
## rover, a few rocks, and blinking landing lights along the walk up to the
## airlock. No colliders: it's all scenery.

var _blinkers: Array[MeshInstance3D] = []
var _dish: Node3D
var _t: float = 0.0
var _calm: bool = false


func _ready() -> void:
	_calm = bool(GameState.get_setting("reduce_motion", false))
	_build_dish(Vector3(7.5, 0, -11.2))
	_build_flag(Vector3(-5.5, 0, -10.6))
	_build_rover(Vector3(-12.6, 0, 4.5))
	for p in [Vector3(12.2, 0, 6.0), Vector3(-11.6, 0, -8.8), Vector3(3.2, 0, -10.4), Vector3(13.0, 0, -6.5)]:
		_rock(p)
	for i in 4:
		var z := 9.4 + i * 1.1
		for x in [-1.7, 1.7]:
			_blinkers.append(_add(_sphere(0.09), Color("#FFC93C"), Vector3(x, 0.12, z), 2.5))
			_add(_cyl(0.13, 0.08), Color("#3A3F58"), Vector3(x, 0.04, z))
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_t += delta
	if _dish and not _calm:
		_dish.rotation.y = sin(_t * 0.4) * 0.6
	# The landing lights chase toward the door.
	for i in _blinkers.size():
		var step := int(_t * 3.0) % 4
		var lit := _calm or (3 - i / 2) == step
		_blinkers[i].material_override = Palette.mat(Color("#FFE38A") if lit else Color("#8A6A1F"), 3.0 if lit else 0.3)


func _add(mesh: Mesh, color: Color, pos: Vector3, emission: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Palette.mat(color, emission)
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r: float, h: float, top: float = -1.0, seg: int = 14) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s


func _build_dish(at: Vector3) -> void:
	var base := Node3D.new()
	base.position = at
	add_child(base)
	_add(_cyl(0.5, 0.3, 0.4), Color("#B8C4CC"), Vector3(0, 0.15, 0), 0.0, base)
	_add(_cyl(0.1, 1.6), Color("#8A93A6"), Vector3(0, 1.0, 0), 0.0, base)
	_dish = Node3D.new()
	_dish.position.y = 1.85
	base.add_child(_dish)
	var bowl := _add(_cyl(1.1, 0.35, 0.25, 20), Color("#E9ECF5"), Vector3(0, 0, 0.1), 0.0, _dish)
	bowl.rotation.x = deg_to_rad(-60)
	var arm := _add(_cyl(0.04, 0.9), Color("#8A93A6"), Vector3(0, 0.25, 0.45), 0.0, _dish)
	arm.rotation.x = deg_to_rad(-60)
	_add(_sphere(0.1), Color("#FF5D8F"), Vector3(0, 0.62, 0.72), 3.0, _dish)


func _build_flag(at: Vector3) -> void:
	_add(_cyl(0.04, 2.6), Color("#E9ECF5"), at + Vector3(0, 1.3, 0))
	_add(_box(Vector3(1.2, 0.72, 0.03)), Palette.DINER_RED, at + Vector3(0.62, 2.18, 0))
	_add(_box(Vector3(1.2, 0.14, 0.035)), Palette.CREAM, at + Vector3(0.62, 2.18, 0))
	_add(_sphere(0.14), Palette.COIN_GOLD, at + Vector3(0.62, 2.18, 0.03), 0.6)
	_add(_cyl(0.3, 0.1, 0.2), Color("#7A8396"), at + Vector3(0, 0.05, 0))


func _build_rover(at: Vector3) -> void:
	var r := Node3D.new()
	r.position = at
	r.rotation.y = deg_to_rad(25)
	add_child(r)
	_add(_box(Vector3(1.6, 0.35, 1.0)), Color("#E9ECF5"), Vector3(0, 0.6, 0), 0.0, r)
	_add(_box(Vector3(0.7, 0.4, 0.8)), Palette.DINER_RED, Vector3(-0.3, 0.95, 0), 0.0, r)
	_add(_box(Vector3(0.36, 0.3, 0.7)), Color("#8ECAE6"), Vector3(0.15, 0.98, 0), 0.6, r)
	for x in [-0.6, 0.6]:
		for z in [-0.55, 0.55]:
			var wheel := _add(_cyl(0.3, 0.2, -1.0, 12), Color("#2B2D42"), Vector3(x, 0.3, z), 0.0, r)
			wheel.rotation.x = PI * 0.5
	_add(_cyl(0.03, 0.8), Color("#8A93A6"), Vector3(0.6, 1.1, 0.3), 0.0, r)
	_add(_sphere(0.08), Color("#2EC4B6"), Vector3(0.6, 1.52, 0.3), 2.5, r)


func _rock(at: Vector3) -> void:
	var s := _sphere(0.5)
	var rock := _add(s, Color("#7A8396"), at + Vector3(0, 0.15, 0))
	rock.scale = Vector3(1.2, 0.6, 0.9)
