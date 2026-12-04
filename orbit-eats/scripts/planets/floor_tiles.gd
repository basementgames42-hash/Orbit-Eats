class_name FloorTiles
extends Node3D
## The Moon's floor: one smooth FloorSkin surface (soft panels, crater dents,
## darker edges by the walls) instead of a grid of boxy tile models.

@export var size_tiles: Vector2i = Vector2i(10, 8)
@export var tile_size: float = 2.0
@export var style: String = "moon"


func _ready() -> void:
	# The node sits 0.5 m below the floor top (it's under the floor's collider).
	var holder := Node3D.new()
	holder.position.y = -position.y
	add_child(holder)
	FloorSkin.build(holder, style, size_tiles, tile_size, 0, 0.002)
