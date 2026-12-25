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
var _floor_mat: ShaderMaterial

## The strip the Plow-bot has sanded: sandy grit with its tyre tracks.
const GRIT_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
uniform vec2 size = vec2(12.0, 2.0);
float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec2 p = UV * size;
	float wob = sin(p.x * 2.1) * 0.07 + sin(p.x * 5.3 + 1.7) * 0.035;
	float d = min(min(p.x, size.x - p.x) + sin(p.y * 6.0) * 0.05, min(p.y, size.y - p.y) + wob);
	float edge = smoothstep(0.06, 0.26, d);
	vec2 g = p * 9.0;
	vec2 c = floor(g);
	vec2 f = fract(g) - 0.5 - (vec2(hash(c + 3.1), hash(c + 7.7)) - 0.5) * 0.5;
	float grain = step(0.4, hash(c)) * smoothstep(0.26, 0.14, length(f));
	float side = abs(abs(p.y - size.y * 0.5) - 0.42);
	float tread = smoothstep(0.15, 0.12, side) * smoothstep(0.3, 0.4, abs(fract(p.x * 2.6 + side * 2.0) - 0.5) * 2.0);
	vec3 col = mix(vec3(0.95, 0.89, 0.78), vec3(0.74, 0.56, 0.36), grain);
	col = mix(col, vec3(0.86, 0.75, 0.59), tread * 0.7);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	ALPHA = edge * clamp(0.5 + 0.4 * grain + 0.25 * tread, 0.0, 0.92);
}
"""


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


## One smooth floor surface (snow, or basalt on Magma Market) with the ice
## cells drawn as rounded glossy patches that merge where cells touch.
func _build_tiles() -> void:
	var style := "basalt" if base_tile.begins_with("basalt") else "snow"
	_floor_mat = FloorSkin.build(self, style, size_tiles, tile_size, 1, 0.002)
	var cells := {}
	for c: Vector2i in _ice:
		cells[c] = Color(1, 0, 0, 1)
	_floor_mat.set_shader_parameter("mask", FloorSkin.mask_texture(size_tiles, cells))


func _lay_mat(id: String, animate: bool) -> void:
	for c: Vector2i in _mats[id]:
		_covered[c] = true
		var mat := PropKit.place(SceneProps.boardwalk_tile(), self, "Boardwalk", false)
		mat.global_position = cell_center(c) + Vector3.UP * (0.012 + 0.003 * posmod(c.x + c.y, 2))  # neighbours overlap a little
		if animate:
			Juice.drop_in(mat, 1.0)


func _set_gritted(on: bool) -> void:
	for n in _grit_nodes:
		n.queue_free()
	_grit_nodes.clear()
	_gritted.clear()
	if not on:
		return
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in plow_lane():
		_gritted[c] = true
		var at := cell_center(c)
		lo = lo.min(Vector2(at.x, at.z) - Vector2.ONE * tile_size * 0.5)
		hi = hi.max(Vector2(at.x, at.z) + Vector2.ONE * tile_size * 0.5)
	if _gritted.is_empty():
		return
	var plane := MeshInstance3D.new()
	plane.name = "Grit"
	var pm := PlaneMesh.new()
	pm.size = hi - lo
	plane.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = GRIT_SHADER
	m.set_shader_parameter("size", pm.size)
	plane.material_override = m
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
	plane.global_position = Vector3((lo.x + hi.x) * 0.5, 0.012, (lo.y + hi.y) * 0.5)
	_grit_nodes.append(plane)
