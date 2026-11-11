class_name IceFloor
extends Node3D
## Frostbite Station's floor: a 10×8 grid of 2 m tiles where the planet
## config's "ice_cells" are slippery ice and the rest is snow. Snow Mats
## (unlocks) cover ice cells, and a hired Plow-bot grits the "plow_lane";
## both turn those cells back into normal floor.
## The ice twist asks `is_icy(position)` every physics frame.

@export var size_tiles: Vector2i = Vector2i(10, 8)
@export var tile_size: float = 2.0
@export var top_height: float = 0.11
## Tile under everything that isn't ice (snow on Frostbite, basalt on Magma Market).
@export var base_tile: String = "snow_tile"

var _ice: Dictionary = {}       # Vector2i -> true
var _covered: Dictionary = {}   # Vector2i -> true (snow mat)
var _gritted: Dictionary = {}   # Vector2i -> true (plow lane, once the Plow-bot is hired)
var _mats: Dictionary = {}      # mat id -> Array[Vector2i]
var _grit_nodes: Array[Node3D] = []
static var _grit_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("ice_floor")
	for c: Array in BalanceDB.get_planet_value("ice_cells", []):
		_ice[Vector2i(int(c[0]), int(c[1]))] = true
	for m: Dictionary in BalanceDB.get_planet_value("snow_mats", []):
		var cells: Array[Vector2i] = []
		for c: Array in m["cells"]:
			cells.append(Vector2i(int(c[0]), int(c[1])))
		_mats[m["id"]] = cells
	_build_tiles()
	for id: String in _mats:
		if GameState.is_unlocked(id):
			_lay_mat(id, false)
	_set_gritted(GameState.is_unlocked("plow_bot"))
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if _mats.has(id):
			_lay_mat(id, true)
		elif id == "plow_bot":
			_set_gritted(true))


func cell_of(world_pos: Vector3) -> Vector2i:
	var local := to_local(world_pos)
	return Vector2i(floori(local.x / tile_size + size_tiles.x * 0.5), floori(local.z / tile_size + size_tiles.y * 0.5))


func cell_center(cell: Vector2i) -> Vector3:
	return to_global(Vector3((cell.x - size_tiles.x * 0.5 + 0.5) * tile_size, 0, (cell.y - size_tiles.y * 0.5 + 0.5) * tile_size))


## True if standing here slides (ice that isn't matted or gritted).
func is_icy(world_pos: Vector3) -> bool:
	var c := cell_of(world_pos)
	return _ice.has(c) and not _covered.has(c) and not _gritted.has(c)


func ice_cell_count() -> int:
	return _ice.size()


func is_covered(cell: Vector2i) -> bool:
	return _covered.has(cell)


func plow_lane() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Array in BalanceDB.get_planet_value("plow_lane", []):
		out.append(Vector2i(int(c[0]), int(c[1])))
	return out


func _build_tiles() -> void:
	var meshes := {"ice": _mesh_of("ice_tile"), "snow": _mesh_of(base_tile)}
	var lists := {"ice": [], "snow": []}
	for x in size_tiles.x:
		for z in size_tiles.y:
			lists["ice" if _ice.has(Vector2i(x, z)) else "snow"].append(Vector2i(x, z))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for kind: String in lists:
		if meshes[kind] == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[kind]
		mm.instance_count = lists[kind].size()
		for k in lists[kind].size():
			var c: Vector2i = lists[kind][k]
			var basis := Basis(Vector3.UP, rng.randi_range(0, 3) * PI * 0.5)
			mm.set_instance_transform(k, Transform3D(basis, to_local(cell_center(c)) + Vector3.UP * (-top_height + 0.01)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = ModelFactory.palette_material()
		add_child(mmi)


func _mesh_of(asset: String) -> Mesh:
	var model := ModelFactory.glb(asset)
	if model == null:
		return null
	var found := model.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh if not found.is_empty() else null
	model.free()
	return mesh


func _lay_mat(id: String, animate: bool) -> void:
	for c: Vector2i in _mats[id]:
		_covered[c] = true
		var mat := ModelFactory.glb("snow_mat")
		if mat == null:
			continue
		add_child(mat)
		mat.global_position = cell_center(c) + Vector3.UP * 0.012
		if animate:
			Juice.drop_in(mat, 1.0)


func _set_gritted(on: bool) -> void:
	for n in _grit_nodes:
		n.queue_free()
	_grit_nodes.clear()
	_gritted.clear()
	if not on:
		return
	if _grit_mat == null:
		_grit_mat = StandardMaterial3D.new()
		_grit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_grit_mat.albedo_color = Color(0.63, 0.4, 0.24, 0.45)
		_grit_mat.roughness = 1.0
	for c in plow_lane():
		_gritted[c] = true
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(tile_size * 0.92, tile_size * 0.92)
		plane.mesh = pm
		plane.material_override = _grit_mat
		plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plane)
		plane.global_position = cell_center(c) + Vector3.UP * 0.015
		_grit_nodes.append(plane)
