extends Node
## Simple object pool keyed by PackedScene path. Pooled nodes may implement
## `_on_pool_acquire()` / `_on_pool_release()` to reset themselves.

var _free: Dictionary = {}  # scene path -> Array[Node]


func acquire(scene: PackedScene, parent: Node) -> Node:
	var key := scene.resource_path
	var list: Array = _free.get(key, [])
	var node: Node
	if list.is_empty():
		node = scene.instantiate()
		node.set_meta("pool_key", key)
	else:
		node = list.pop_back()
	parent.add_child(node)
	if node.has_method("_on_pool_acquire"):
		node._on_pool_acquire()
	return node


func release(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node.has_method("_on_pool_release"):
		node._on_pool_release()
	var key: String = node.get_meta("pool_key", "")
	if node.get_parent():
		node.get_parent().remove_child(node)
	if key.is_empty():
		node.queue_free()
		return
	if not _free.has(key):
		_free[key] = []
	_free[key].append(node)


func _exit_tree() -> void:
	for list: Array in _free.values():
		for n: Node in list:
			n.free()
	_free.clear()
