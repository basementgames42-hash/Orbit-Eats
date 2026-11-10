class_name Shards
extends Node3D
## A dropped item that shattered on the ice: a little burst of icy pieces
## that stay on the floor until a Plow-bot clears them (or they melt away
## after shard_lifetime seconds).

static var _mesh: BoxMesh
static var _mat: StandardMaterial3D

var _life: float = 0.0


static func spawn(parent: Node, world_pos: Vector3, _product_id: String) -> Shards:
	var s := Shards.new()
	parent.add_child(s)
	s.global_position = Vector3(world_pos.x, 0.0, world_pos.z)
	s._burst(world_pos.y)
	return s


func _ready() -> void:
	add_to_group("shards")
	_life = float(BalanceDB.get_planet_value("ice_floor", {}).get("shard_lifetime", 90.0))


func _burst(from_height: float) -> void:
	if _mesh == null:
		_mesh = BoxMesh.new()
		_mesh.size = Vector3(0.09, 0.03, 0.07)
		_mat = Palette.mat(Color("#8ECAE6"), 0.2, 0.2)
	for i in 7:
		var p := MeshInstance3D.new()
		p.mesh = _mesh
		p.material_override = _mat
		add_child(p)
		var angle := TAU * i / 7.0 + randf_range(-0.3, 0.3)
		var land := Vector3(cos(angle), 0.02, sin(angle)) * randf_range(0.25, 0.6)
		p.position = Vector3(0, from_height, 0)
		p.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "position:x", land.x, 0.35)
		tw.tween_property(p, "position:z", land.z, 0.35)
		tw.tween_property(p, "position:y", 0.02, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "rotation:x", 0.0, 0.35)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		clear()


## Swept up (Plow-bot) or melted.
func clear() -> void:
	if is_queued_for_deletion():
		return
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.25)
	tw.tween_callback(queue_free)
	remove_from_group("shards")
