class_name Portrait
extends TextureRect
## A still 3D picture for menus: an alien, or the captain or a robot wearing
## some look. Each is rendered once, a few per frame, and remembered, so long
## pages of them stay smooth on phones.

const AT_ONCE := 3       # how many are rendered at the same time
const SHARPNESS := 1.5   # rendered this much bigger than shown

static var _cache: Dictionary = {}          # key -> Texture2D
static var _queue: Array[Portrait] = []

var key: String = ""
var _build: Callable
var _from: Vector3        # the side it's photographed from
var _box: AABB            # the part to show (none = all of it)
var _vp: SubViewport
var _waited: int = 0

const FRONT := Vector3(-0.36, 0.3, -1.0)
const HEAD_BOX := AABB(Vector3(-0.42, 0.72, -0.42), Vector3(0.84, 0.98, 0.84))
## What to look at on the captain for each kind of extra, and for trays.
const CLOSE_UPS := {
	"badge": AABB(Vector3(-0.32, 0.74, -0.4), Vector3(0.64, 0.8, 0.7)),
	"scarf": AABB(Vector3(-0.4, 0.3, -0.5), Vector3(0.8, 0.74, 0.8)),
	"bow_tie": AABB(Vector3(-0.36, 0.42, -0.5), Vector3(0.72, 0.62, 0.8)),
	"boots": AABB(Vector3(-0.32, 0.0, -0.35), Vector3(0.64, 0.5, 0.6)),
	"tray": AABB(Vector3(-0.42, 0.34, -0.85), Vector3(0.84, 0.55, 0.9)),
}


## An alien as it looks in the diner, or its dark outline.
static func alien(species_id: String, known: bool, sz: Vector2) -> Portrait:
	return _make("alien:%s:%s" % [species_id, known], sz, func() -> Node3D:
		var model := ModelFactory.species(species_id)
		if known:
			ModelFactory.make_character(model)
		else:
			_silhouette(model)
		return model, Vector3(-0.42, 0.28, -1.0))


## The captain wearing `look` (slot -> cosmetic id); `box` closes in on a part.
static func captain(look: Dictionary, sz: Vector2, box: AABB = AABB()) -> Portrait:
	return _make("captain:%s:%s" % [look, box], sz, func() -> Node3D:
		return dressed_captain(look), FRONT, box)


## A single look: hats from close by, boots at the feet, outfits in full.
static func look(slot: String, id: String, sz: Vector2) -> Portrait:
	if slot == "robot_skin":
		return robot(id, sz)
	var box := AABB()
	if slot == "tray":
		box = CLOSE_UPS["tray"]
	elif not id.is_empty():
		var kind := str(Cosmetics.def(id).get("accessory", ""))
		box = CLOSE_UPS.get(kind, HEAD_BOX if slot == "hat" else AABB())
		if kind in ["antenna", "planet_hat", "halo"]:
			box = box.expand(Vector3(0, 2.05, 0))
	return captain({slot: id}, sz, box)


## The waiter robot in a skin ("" = the usual one).
static func robot(skin: String, sz: Vector2) -> Portrait:
	return _make("robot:" + skin, sz, func() -> Node3D:
		return dressed_robot({"robot_skin": skin}), FRONT)


static func dressed_captain(worn: Variant = null) -> Node3D:
	var root := Node3D.new()
	var art := ModelFactory.glb("captain")
	if art:
		root.add_child(art)
		Cosmetics.apply_captain(root, art.find_child("captain_head", true, false), worn)
	return root


static func dressed_robot(worn: Variant = null) -> Node3D:
	var root := ModelFactory.robot("waiter_bot")
	Cosmetics.apply_robot(root, worn)
	return root


static func _make(k: String, sz: Vector2, build: Callable, from: Vector3, box: AABB = AABB()) -> Portrait:
	var p := Portrait.new()
	p.key = "%s@%dx%d" % [k, sz.x, sz.y]
	p.custom_minimum_size = sz
	p._build = build
	p._from = from
	p._box = box
	return p


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func _ready() -> void:
	if _cache.has(key):
		texture = _cache[key]
	if texture != null or DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_queue.append(self)
	modulate.a = 0.0


func _exit_tree() -> void:
	_queue.erase(self)


func _process(_delta: float) -> void:
	if _cache.has(key):
		_show(_cache[key])
	elif _vp == null:
		if _queue.find(self) < AT_ONCE:
			_start()
	else:
		_waited += 1
		if _waited >= 2:
			var img := _vp.get_texture().get_image()
			if img != null and not img.is_empty():
				_cache[key] = ImageTexture.create_from_image(img)
				_show(_cache[key])


func _show(t: Texture2D) -> void:
	texture = t
	_queue.erase(self)
	set_process(false)
	if _vp:
		_vp.queue_free()
		_vp = null
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func _start() -> void:
	_vp = stage(Vector2i(custom_minimum_size * SHARPNESS))
	var model: Node3D = _build.call()
	_vp.add_child(model)
	thicken_outlines(model)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	aim(_vp, _box if _box.has_volume() else bounds(model), _from)


## A little photo studio: a see-through viewport with a light and a camera.
static func stage(px: Vector2i, fov: float = 26.0) -> SubViewport:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = px
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.86, 0.89, 1.0)
	env.environment.ambient_light_energy = 0.34
	vp.add_child(env)
	vp.add_child(ModelFactory.preview_light())
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.fov = fov
	vp.add_child(cam)
	return vp


## Points a stage's camera at `box` from the side `from`, as close as it fits.
static func aim(vp: SubViewport, box: AABB, from: Vector3, margin: float = 1.02) -> void:
	var cam := vp.get_node("Camera") as Camera3D
	var turn := Basis.looking_at(-from.normalized())
	var mid := box.get_center()
	var half := Vector3.ZERO
	for i in 8:
		var p := (box.get_endpoint(i) - mid) * turn
		half = half.max(p.abs())
	var spread := tan(deg_to_rad(cam.fov) * 0.5)
	var dist := maxf(half.y / spread, half.x / (spread * vp.size.x / maxf(vp.size.y, 1.0))) * margin + half.z * 0.5
	cam.transform = Transform3D(turn, mid + turn.z * dist)


## Everything visible in `root`, in its own space.
static func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.get_meta(ModelFactory.OUTLINE_META, false):
			continue
		var xf := Transform3D.IDENTITY
		var up: Node = mi
		var shown := true
		while up != root and up is Node3D:
			xf = (up as Node3D).transform * xf
			shown = shown and (up as Node3D).visible
			up = up.get_parent()
		if not shown:
			continue
		var b: AABB = Transform3D(root.transform.basis, Vector3.ZERO) * (xf * mi.get_aabb())
		out = b if first else out.merge(b)
		first = false
	return out


static var _bold: ShaderMaterial


## Outlines are a set number of pixels wide: a picture this small needs them
## heavier to look like the characters do in the diner.
static func thicken_outlines(root: Node) -> void:
	if _bold == null:
		_bold = ModelFactory.outline_material().duplicate() as ShaderMaterial
		_bold.set_shader_parameter("width", 9.0)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		if n.get_meta(ModelFactory.OUTLINE_META, false):
			(n as MeshInstance3D).material_override = _bold


static var _shadow_mat: StandardMaterial3D


static func _silhouette(model: Node) -> void:
	if _shadow_mat == null:
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.albedo_color = Color("#4A4F6B")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _shadow_mat
