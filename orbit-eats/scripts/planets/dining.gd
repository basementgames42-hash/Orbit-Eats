class_name Dining
extends Node3D
## Dining area: owns the tables and the walking route customers use to get
## from the counter queue to the tables (around the counter) and back.

@export var route_path: NodePath

var tables: Array[Table] = []
var _route: Array[Vector3] = []


func _ready() -> void:
	for c in get_children():
		if c is Table:
			tables.append(c)
	var route_root := get_node_or_null(route_path)
	if route_root:
		for m: Node3D in route_root.get_children():
			_route.append(m.global_position)


## Returns {"table": Table, "seat": int} for a free seat, or {}.
func find_free_seat() -> Dictionary:
	var free: Array[Dictionary] = []
	for t in tables:
		var i := t.free_seat_index()
		if i >= 0:
			free.append({"table": t, "seat": i})
	return free.pick_random() if not free.is_empty() else {}


func route_in() -> Array[Vector3]:
	return _route.duplicate()


func route_out() -> Array[Vector3]:
	var r := _route.duplicate()
	r.reverse()
	return r
