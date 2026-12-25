class_name PaletteModel
extends Node3D
## Places a Blender asset (assets/models/<planet>/<asset>.glb) with the
## shared palette material. Used for scene props like the airlock and rocket
## so they show in the editor too.

@export var asset: String = "":
	set(v):
		asset = v
		_rebuild()
@export var planet: String = "":
	set(v):
		planet = v
		_rebuild()
## Blender assets face -Y (arriving as +Z); turn them to face -Z.
@export var face_forward: bool = true:
	set(v):
		face_forward = v
		_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta("palette_model"):
			c.queue_free()
	if asset.is_empty():
		return
	var built := SceneProps.built(asset)
	if built:
		PropKit.place(built, self, asset).set_meta("palette_model", true)
		return
	var model := ModelFactory.glb(asset, face_forward, planet)
	if model:
		model.set_meta("palette_model", true)
		add_child(model)
