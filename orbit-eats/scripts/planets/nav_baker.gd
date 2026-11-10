class_name NavBaker
extends NavigationRegion3D
## Bakes the planet's navigation mesh at startup from static colliders in the
## "navmesh_source" group (floor, walls, stations, counter, tables), so moving
## props in the editor never leaves a stale navmesh behind.
## Locked stations and tables are baked as obstacles too, so nothing needs to
## be rebaked when they unlock.

signal baked

var is_baked: bool = false


func _ready() -> void:
	bake_finished.connect(func() -> void:
		is_baked = true
		baked.emit())
	_bake.call_deferred()


func _bake() -> void:
	bake_navigation_mesh(false)
