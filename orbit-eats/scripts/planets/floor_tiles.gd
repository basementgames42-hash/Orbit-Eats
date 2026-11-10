class_name FloorTiles
extends Node3D
## Lays the planet floor out of the Blender floor tiles (2 m, two variants)
## with MultiMesh, randomly rotated so the dents don't repeat.

@export var size_tiles: Vector2i = Vector2i(10, 8)
@export var tile_size: float = 2.0
@export var variants: Array[String] = ["floor_tile_a", "floor_tile_b"]
@export var top_height: float = 0.11  # tile thickness incl. dents; tops end flush with y = 0
@export var tile_seed: int = 7


func _ready() -> void:
	var meshes: Array[Mesh] = []
	for v in variants:
		var model := ModelFactory.glb(v)
		if model == null:
			continue
		var mi := model.find_children("*", "MeshInstance3D", true, false)
		if not mi.is_empty():
			meshes.append((mi[0] as MeshInstance3D).mesh)
		model.free()
	if meshes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = tile_seed
	var cells: Array = []
	for x in size_tiles.x:
		for z in size_tiles.y:
			cells.append(Vector2i(x, z))
	var per_variant: Array = []
	for i in meshes.size():
		per_variant.append([])
	for c: Vector2i in cells:
		per_variant[rng.randi() % meshes.size()].append(c)
	var origin := Vector3(-(size_tiles.x - 1) * tile_size * 0.5, -top_height + 0.01, -(size_tiles.y - 1) * tile_size * 0.5)
	for i in meshes.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = meshes[i]
		mm.instance_count = per_variant[i].size()
		for k in per_variant[i].size():
			var c: Vector2i = per_variant[i][k]
			var basis := Basis(Vector3.UP, rng.randi_range(0, 3) * PI * 0.5)
			mm.set_instance_transform(k, Transform3D(basis, origin + Vector3(c.x * tile_size, 0, c.y * tile_size)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = ModelFactory.palette_material()
		add_child(mmi)
