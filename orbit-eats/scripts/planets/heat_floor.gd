class_name HeatFloor
extends Node3D
## Magma Market's heat-cycle tiles: lanes of magma tiles (planet config
## "heat_tiles" → lanes) on the same 2 m grid as the IceFloor. Each tile
## cycles Cool → Warming (pulsing warning) → Hot, and tiles along a lane are
## offset by wave_step so the heat rolls along it like a wave. A Cooling
## Pipe (the lane's "pipe" unlock) cools a lane for good. During an Eruption
## everything cycles tile_speed_multiplier× faster.
## The heat twist asks `is_hot(position)`; robots ask `blocks(...)`.

enum Heat { COOL, WARMING, HOT }

@export var size_tiles: Vector2i = Vector2i(10, 8)
@export var tile_size: float = 2.0

var lanes: Array[Dictionary] = []
var _cell_lane: Dictionary = {}   # Vector2i -> lane index
var _cell_index: Dictionary = {}  # Vector2i -> index along its lane
var _piped: Dictionary = {}       # lane index -> true
var _tiles: Dictionary = {}       # Vector2i -> {"mat": StandardMaterial3D, "glow": MeshInstance3D}
var _pipes: Dictionary = {}       # lane index -> Node3D
var _cfg: Dictionary
var _t: float = 0.0
var _warned: bool = false
static var _glow_mesh: PlaneMesh


func _ready() -> void:
	add_to_group("heat_floor")
	_cfg = BalanceDB.get_planet_value("heat_tiles", {})
	for l: Dictionary in _cfg.get("lanes", []):
		var cells: Array[Vector2i] = []
		for c: Array in l["cells"]:
			cells.append(Vector2i(int(c[0]), int(c[1])))
		var lane := {"id": l["id"], "pipe": str(l.get("pipe", "")), "phase": float(l.get("phase", 0.0)), "cells": cells}
		for i in cells.size():
			_cell_lane[cells[i]] = lanes.size()
			_cell_index[cells[i]] = i
		lanes.append(lane)
	for cell: Vector2i in _cell_lane:
		_build_tile(cell)
	for i in lanes.size():
		if GameState.is_unlocked(lanes[i]["pipe"]):
			_lay_pipe(i, false)
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		for i in lanes.size():
			if lanes[i]["pipe"] == id:
				_lay_pipe(i, true))


# --- Grid --------------------------------------------------------------------

func cell_of(world_pos: Vector3) -> Vector2i:
	var local := to_local(world_pos)
	return Vector2i(floori(local.x / tile_size + size_tiles.x * 0.5), floori(local.z / tile_size + size_tiles.y * 0.5))


func cell_center(cell: Vector2i) -> Vector3:
	return to_global(Vector3((cell.x - size_tiles.x * 0.5 + 0.5) * tile_size, 0, (cell.y - size_tiles.y * 0.5 + 0.5) * tile_size))


func is_magma(cell: Vector2i) -> bool:
	return _cell_lane.has(cell)


func magma_cell_count() -> int:
	return _cell_lane.size()


func is_piped(lane_index: int) -> bool:
	return _piped.has(lane_index)


# --- Heat state --------------------------------------------------------------

func cycle_length() -> float:
	return float(_cfg.get("cool_time", 6.0)) + float(_cfg.get("warming_time", 2.0)) + float(_cfg.get("hot_time", 3.0))


## Where `cell` is in its cycle (seconds from the start of Cool).
func _cycle_time(cell: Vector2i) -> float:
	var lane: Dictionary = lanes[_cell_lane[cell]]
	return fposmod(_t + float(lane["phase"]) - float(_cell_index[cell]) * float(_cfg.get("wave_step", 0.35)), cycle_length())


func heat_of(cell: Vector2i) -> Heat:
	if not _cell_lane.has(cell) or _piped.has(_cell_lane[cell]):
		return Heat.COOL
	var t := _cycle_time(cell)
	var cool := float(_cfg.get("cool_time", 6.0))
	if t < cool:
		return Heat.COOL
	if t < cool + float(_cfg.get("warming_time", 2.0)):
		return Heat.WARMING
	return Heat.HOT


func is_hot(world_pos: Vector3) -> bool:
	return heat_of(cell_of(world_pos)) == Heat.HOT


## Robots: true if moving from `from` in direction `dir` would step onto a
## hot (or about-to-be-hot) tile. A robot already standing on one may leave.
func blocks(from: Vector3, dir: Vector3) -> bool:
	var here := cell_of(from)
	var ahead := cell_of(from + dir.normalized() * 0.8)
	if ahead == here or heat_of(here) == Heat.HOT:
		return false
	return heat_of(ahead) != Heat.COOL


## Nearest spot just off the hot tile under `pos`, at least `min_distance`
## away, preferring the direction the captain came from (`back`).
func escape_point(pos: Vector3, back: Vector3, min_distance: float) -> Vector3:
	var cell := cell_of(pos)
	var centre := cell_center(cell)
	var best := Vector3.ZERO
	var best_score := INF
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n := cell + d
		if n.x < 0 or n.y < 0 or n.x >= size_tiles.x or n.y >= size_tiles.y or heat_of(n) == Heat.HOT:
			continue
		var dir := Vector3(d.x, 0, d.y)
		# Distance from pos to the edge shared with that neighbour.
		var edge := (centre + dir * tile_size * 0.5 - pos).dot(dir)
		var dist := maxf(edge + 0.45, min_distance)
		var score := dist - (dir.dot(back.normalized()) * 0.8 if back.length() > 0.01 else 0.0)
		if score < best_score:
			best_score = score
			best = pos + dir * dist
	return best if best_score < INF else pos + back.normalized() * min_distance


# --- Visuals -----------------------------------------------------------------

func _build_tile(cell: Vector2i) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = cell_center(cell) + Vector3.UP * 0.008
	root.rotation.y = float((cell.x * 3 + cell.y * 5) % 4) * PI * 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#FF6B35")
	mat.emission_enabled = true
	mat.emission = Color("#FF6B35")
	mat.emission_energy_multiplier = 0.3
	var art := ModelFactory.glb("magma_tile")
	if art:
		root.add_child(art)
		var cracks := art.find_child("cracks", true, false) as MeshInstance3D
		if cracks:
			cracks.material_override = mat
	else:
		for k in 3:
			var crack := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(tile_size * 0.8, 0.02, 0.08)
			crack.mesh = bm
			crack.material_override = mat
			crack.rotation.y = k * 1.1
			crack.position.y = 0.01
			root.add_child(crack)
	# Hot glow: an additive orange sheet over the whole tile.
	if _glow_mesh == null:
		_glow_mesh = PlaneMesh.new()
		_glow_mesh.size = Vector2(tile_size * 0.96, tile_size * 0.96)
	var glow := MeshInstance3D.new()
	glow.mesh = _glow_mesh
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.albedo_color = Color(1.0, 0.42, 0.1, 0.0)
	glow.material_override = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = 0.03
	root.add_child(glow)
	_tiles[cell] = {"mat": mat, "glow": glow, "gm": gm}


func _lay_pipe(lane_index: int, animate: bool) -> void:
	if _piped.has(lane_index):
		return
	_piped[lane_index] = true
	var cells: Array[Vector2i] = lanes[lane_index]["cells"]
	var a := cell_center(cells[0])
	var b := cell_center(cells[cells.size() - 1])
	var dir := (b - a).normalized() if cells.size() > 1 else Vector3.RIGHT
	var length := a.distance_to(b) + tile_size * 0.9
	var pipe := Node3D.new()
	pipe.name = "CoolingPipe_" + str(lanes[lane_index]["id"])
	add_child(pipe)
	pipe.global_position = (a + b) * 0.5
	pipe.rotation.y = atan2(-dir.x, -dir.z)
	var art := ModelFactory.glb("cooling_pipe")
	if art:
		art.scale = Vector3(1, 1, length / 2.0)
		pipe.add_child(art)
	else:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.12
		cyl.height = length
		cyl.radial_segments = 10
		cyl.rings = 1
		mi.mesh = cyl
		mi.material_override = Palette.mat(Color("#8ECAE6"), 0.4)
		mi.rotation_degrees = Vector3(90, 0, 0)
		mi.position.y = 0.12
		pipe.add_child(mi)
	for c in cells:
		var t: Dictionary = _tiles[c]
		(t["mat"] as StandardMaterial3D).albedo_color = Color("#5C677D")
		(t["mat"] as StandardMaterial3D).emission = Color("#8ECAE6")
		(t["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.25
		(t["gm"] as StandardMaterial3D).albedo_color.a = 0.0
	if animate:
		Juice.drop_in(pipe, 1.5)


func _process(delta: float) -> void:
	var speed := 1.0
	if Economy.rush_active:
		speed = float(BalanceDB.get_planet_value("rush", {}).get("tile_speed_multiplier", 1.0))
	_t += delta * speed
	var cool := float(_cfg.get("cool_time", 6.0))
	var warm := float(_cfg.get("warming_time", 2.0))
	for cell: Vector2i in _tiles:
		if _piped.has(_cell_lane[cell]):
			continue
		var t: Dictionary = _tiles[cell]
		var mat: StandardMaterial3D = t["mat"]
		var gm: StandardMaterial3D = t["gm"]
		match heat_of(cell):
			Heat.COOL:
				mat.emission_energy_multiplier = 0.3
				gm.albedo_color.a = 0.0
			Heat.WARMING:
				var into := (_cycle_time(cell) - cool) / warm
				mat.emission_energy_multiplier = 0.8 + absf(sin(_t * 9.0)) * (1.0 + into * 1.5)
				gm.albedo_color.a = absf(sin(_t * 9.0)) * 0.18 * into
			Heat.HOT:
				mat.emission_energy_multiplier = 4.0
				gm.albedo_color.a = 0.5 + sin(_t * 6.0) * 0.08
	_check_first_warning()


## Teaching: the first time the first lane starts warming, slow time down
## briefly and show the hint.
func _check_first_warning() -> void:
	if _warned or lanes.is_empty() or GameState.hints_seen.has("heat_warning") or _piped.has(0):
		return
	var first: Vector2i = lanes[0]["cells"][0]
	for c: Vector2i in lanes[0]["cells"]:
		if heat_of(c) == Heat.WARMING:
			first = c
			break
	if heat_of(first) != Heat.WARMING:
		return
	_warned = true
	GameState.hints_seen["heat_warning"] = true
	TwistManager.mark_seen("heat_tiles")
	TwistManager.show_hint("heat_tiles", str(_cfg.get("warning_hint", "")), true)
	Engine.time_scale = float(_cfg.get("slowmo_scale", 0.35))
	get_tree().create_timer(float(_cfg.get("slowmo_seconds", 0.8)), true, false, true).timeout.connect(
		func() -> void: Engine.time_scale = 1.0)
