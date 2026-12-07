class_name ModelFactory
extends RefCounted
## Models for everything in the diner. Each builder returns a Node3D with its
## origin at the base centre, facing -Z.
##
## Blender-built .glb assets in assets/models/<planet>/ are used when present
## (they share one palette material); otherwise the primitive greybox
## version below is built, so a missing asset never breaks the game.

const ITEM_HEIGHT := 0.2
const MODEL_DIR := "res://assets/models/%s/%s.glb"
const PALETTE_TEXTURE := "res://assets/textures/palette.png"
## Asset names for station ids (the rest use their own id).
const STATION_MODELS := {"grill": "grill", "soda": "soda_machine", "fryer": "crater_fryer", "combo": "combo_station"}

static var _scenes: Dictionary = {}
static var _palette_mat: StandardMaterial3D
static var _variants: Dictionary = {}  # swaps key -> StandardMaterial3D


## The one material every Blender asset uses: the shared 256×256 palette.
static func palette_material() -> StandardMaterial3D:
	if _palette_mat == null:
		_palette_mat = StandardMaterial3D.new()
		_palette_mat.albedo_texture = load(PALETTE_TEXTURE)
		_palette_mat.roughness = 0.8
		_palette_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return _palette_mat


## The palette material with some swatches recoloured (Wardrobe outfits and
## robot skins). `swaps`: palette swatch name (global.json "palette_names")
## -> colour. Swatches are 32 px squares on an 8×8 grid of the 256 px texture.
static func palette_variant(swaps: Dictionary) -> StandardMaterial3D:
	if swaps.is_empty():
		return palette_material()
	var keys := swaps.keys()
	keys.sort()
	var key := ""
	for k in keys:
		key += "%s=%s;" % [k, swaps[k]]
	if _variants.has(key):
		return _variants[key]
	var img := (load(PALETTE_TEXTURE) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var names: Array = BalanceDB.get_global("palette_names", [])
	var cell := img.get_width() / 8
	for name in swaps:
		var i := names.find(name)
		if i < 0:
			continue
		img.fill_rect(Rect2i((i % 8) * cell, (i / 8) * cell, cell, cell), Color(str(swaps[name])))
	img.generate_mipmaps()
	var mat := palette_material().duplicate() as StandardMaterial3D
	mat.albedo_texture = ImageTexture.create_from_image(img)
	_variants[key] = mat
	return mat


static func has_model(asset: String, planet: String = "") -> bool:
	return not _model_path(asset, planet).is_empty()


## Looks for `asset` in the given planet's folder, else in every planet folder
## (so shared props like the counter come from the Moon set).
static func _model_path(asset: String, planet: String = "") -> String:
	var folders: Array[String] = []
	if not planet.is_empty():
		folders.append(planet)
	folders.append_array(BalanceDB.planet_ids())
	for f in folders:
		var path := MODEL_DIR % [f, asset]
		if ResourceLoader.exists(path):
			return path
	return ""


## Instances a Blender asset with the shared palette material, or null if it
## doesn't exist. Blender assets face -Y, which arrives in Godot facing +Z, so
## by default they're turned 180° to face -Z like everything else.
static func glb(asset: String, face_forward: bool = true, planet: String = "") -> Node3D:
	var path := _model_path(asset, planet)
	if path.is_empty():
		return null
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var scene: PackedScene = _scenes[path]
	if scene == null:
		return null
	var model: Node3D = scene.instantiate()
	apply_palette(model)
	var root := Node3D.new()
	root.name = asset
	if face_forward:
		model.rotation.y = PI
	root.add_child(model)
	return root


static func apply_palette(node: Node) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = palette_material()
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = palette_material()


static func _mesh(mesh: Mesh, color: Color, pos: Vector3 = Vector3.ZERO, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Palette.mat(color, emission)
	mi.position = pos
	return mi


static func _box(size: Vector3, color: Color, pos: Vector3, emission: float = 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, color, pos, emission)


static func _cyl(radius: float, height: float, color: Color, pos: Vector3, top_radius: float = -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top_radius < 0.0 else top_radius
	c.height = height
	c.radial_segments = 12
	c.rings = 1
	return _mesh(c, color, pos)


static func _sphere(radius: float, color: Color, pos: Vector3, squash: float = 1.0, emission: float = 0.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0 * squash
	s.radial_segments = 14
	s.rings = 7
	return _mesh(s, color, pos, emission)


# --- Food ------------------------------------------------------------------

static func food(product_id: String) -> Node3D:
	var model := glb(product_id)
	if model:
		return model
	var root := Node3D.new()
	root.name = product_id
	match product_id:
		"space_burger":
			root.add_child(_cyl(0.13, 0.05, Palette.BUN, Vector3(0, 0.025, 0)))
			root.add_child(_cyl(0.14, 0.05, Palette.PATTY_GREEN, Vector3(0, 0.075, 0)))
			root.add_child(_sphere(0.13, Palette.BUN, Vector3(0, 0.1, 0), 0.6))
		"cosmic_soda":
			root.add_child(_cyl(0.09, 0.18, Palette.DINER_RED, Vector3(0, 0.09, 0), 0.11))
			root.add_child(_cyl(0.015, 0.12, Palette.CREAM, Vector3(0.03, 0.22, 0)))
			var ring := _cyl(0.07, 0.01, Palette.COIN_GOLD, Vector3(0.03, 0.24, 0))
			ring.rotation_degrees = Vector3(0, 0, 25)
			root.add_child(ring)
		"moon_fries":
			root.add_child(_box(Vector3(0.2, 0.13, 0.13), Palette.DINER_RED, Vector3(0, 0.065, 0)))
			for i in 4:
				root.add_child(_box(Vector3(0.03, 0.1, 0.03), Palette.COIN_GOLD, Vector3(-0.06 + i * 0.04, 0.15, 0)))
		"moon_meal":
			root.add_child(_box(Vector3(0.26, 0.16, 0.2), Palette.CREAM, Vector3(0, 0.08, 0)))
			root.add_child(_box(Vector3(0.27, 0.03, 0.21), Palette.DINER_RED, Vector3(0, 0.12, 0)))
		_:
			root.add_child(_box(Vector3(0.2, 0.15, 0.2), Palette.CHROME, Vector3(0, 0.075, 0)))
	return root


# --- Customers -------------------------------------------------------------

static func species(species_id: String) -> Node3D:
	var model := glb(species_id)
	if model:
		return model
	var root := Node3D.new()
	root.name = species_id
	match species_id:
		"blorp":
			root.add_child(_sphere(0.4, Palette.BLORP_GREEN, Vector3(0, 0.36, 0), 0.9))
			_add_eye(root, Vector3(0, 0.48, -0.32), 0.15)
			root.add_child(_sphere(0.08, Palette.BLORP_GREEN, Vector3(-0.38, 0.3, -0.05)))
			root.add_child(_sphere(0.08, Palette.BLORP_GREEN, Vector3(0.38, 0.3, -0.05)))
		"zipper":
			root.add_child(_cyl(0.18, 0.9, Palette.ZIPPER_YELLOW, Vector3(0, 0.6, 0), 0.14))
			_add_eye(root, Vector3(0, 0.9, -0.15), 0.08)
			root.add_child(_cyl(0.02, 0.35, Palette.ZIPPER_YELLOW, Vector3(-0.08, 1.2, 0)))
			root.add_child(_cyl(0.02, 0.35, Palette.ZIPPER_YELLOW, Vector3(0.08, 1.2, 0)))
			root.add_child(_box(Vector3(0.14, 0.1, 0.24), Palette.CREAM, Vector3(-0.1, 0.05, -0.04)))
			root.add_child(_box(Vector3(0.14, 0.1, 0.24), Palette.CREAM, Vector3(0.1, 0.05, -0.04)))
		"gloomer":
			root.add_child(_cyl(0.3, 1.0, Palette.GLOOMER_PURPLE, Vector3(0, 0.5, 0), 0.22))
			_add_eye(root, Vector3(-0.1, 0.8, -0.22), 0.07)
			_add_eye(root, Vector3(0.1, 0.8, -0.22), 0.07)
			root.add_child(_cyl(0.3, 0.12, Palette.DINER_RED, Vector3(0, 0.62, 0)))
		"vip":
			root.add_child(_sphere(0.45, Palette.COIN_GOLD, Vector3(0, 0.45, 0), 1.0, 0.6))
			_add_eye(root, Vector3(0, 0.55, -0.36), 0.15)
			root.add_child(_cyl(0.2, 0.25, Palette.DARK, Vector3(0, 0.98, 0)))
		_:
			root.add_child(_sphere(0.4, Palette.CHROME, Vector3(0, 0.4, 0)))
	return root


static func _add_eye(root: Node3D, pos: Vector3, radius: float) -> void:
	root.add_child(_sphere(radius, Color.WHITE, pos))
	root.add_child(_sphere(radius * 0.5, Palette.DARK, pos + Vector3(0, 0, -radius * 0.7)))


# --- Stations --------------------------------------------------------------

static func station(station_id: String) -> Node3D:
	var model := glb(str(BalanceDB.get_station(station_id).get("model", STATION_MODELS.get(station_id, station_id))))
	if model:
		return model
	var root := Node3D.new()
	root.name = station_id
	match station_id:
		"grill":
			root.add_child(_box(Vector3(1.5, 0.9, 1.0), Palette.CHROME, Vector3(0, 0.45, 0)))
			root.add_child(_box(Vector3(1.3, 0.06, 0.8), Palette.DARK, Vector3(0, 0.93, 0)))
			root.add_child(_box(Vector3(1.0, 0.03, 0.5), Palette.DINER_RED, Vector3(0, 0.97, 0), 0.8))
			root.add_child(_cyl(0.08, 0.8, Palette.CHROME, Vector3(-0.5, 1.3, 0.35)))
			root.add_child(_cyl(0.08, 0.8, Palette.CHROME, Vector3(0.5, 1.3, 0.35)))
			root.add_child(_cyl(0.02, 0.5, Palette.DARK, Vector3(0, 1.2, 0.4)))
			root.add_child(_sphere(0.05, Palette.DINER_RED, Vector3(0, 1.47, 0.4), 1.0, 1.0))
		"soda":
			root.add_child(_box(Vector3(1.3, 0.95, 0.5), Palette.CHROME, Vector3(0, 0.475, -0.25)))
			root.add_child(_box(Vector3(1.3, 1.8, 0.5), Palette.DINER_RED, Vector3(0, 0.9, 0.25)))
			root.add_child(_box(Vector3(1.0, 0.5, 0.05), Palette.DOME_BLUE, Vector3(0, 1.45, -0.01), 0.3))
			for i in 3:
				root.add_child(_sphere(0.1, [Palette.EARTH_BLUE, Palette.COIN_GOLD, Palette.BLORP_GREEN][i], Vector3(-0.35 + i * 0.35, 1.08, -0.05)))
		"fryer":
			root.add_child(_box(Vector3(1.4, 0.9, 1.0), Palette.CHROME, Vector3(0, 0.45, 0)))
			root.add_child(_cyl(0.32, 0.1, Palette.COIN_GOLD, Vector3(0.3, 0.92, 0.2)))
			root.add_child(_box(Vector3(0.3, 0.5, 0.3), Palette.DARK, Vector3(-0.45, 1.15, 0.3)))
		"combo":
			root.add_child(_box(Vector3(1.5, 0.9, 1.0), Palette.CREAM, Vector3(0, 0.45, 0)))
			root.add_child(_box(Vector3(1.52, 0.12, 1.02), Palette.DINER_RED, Vector3(0, 0.7, 0)))
			root.add_child(_cyl(0.18, 0.5, Palette.CHROME, Vector3(0.45, 1.15, 0.3), 0.26))
			root.add_child(_cyl(0.18, 0.5, Palette.CHROME, Vector3(-0.45, 1.15, 0.3), 0.26))
			root.add_child(_sphere(0.08, Palette.COIN_GOLD, Vector3(0, 1.1, 0.35), 1.0, 1.0))
		_:
			root.add_child(_box(Vector3(1.4, 1.0, 1.0), Palette.CREAM, Vector3(0, 0.5, 0)))
	return root


# --- Misc ------------------------------------------------------------------

static func cash_bill() -> Node3D:
	var model := glb("cash_bill")
	if model:
		model.get_child(0).position.y = -0.035  # glb origin is at its base
		return model
	return _box(Vector3(0.36, 0.07, 0.2), Palette.CASH_GREEN, Vector3.ZERO)


static func coin() -> Node3D:
	var model := glb("credit_coin")
	if model:
		model.rotation_degrees = Vector3(90, 0, 0)
		return model
	var c := _cyl(0.12, 0.04, Palette.COIN_GOLD, Vector3.ZERO)
	c.material_override = Palette.mat(Palette.COIN_GOLD, 0.4, 0.3)
	c.rotation_degrees = Vector3(90, 0, 0)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c


static func table() -> Node3D:
	var model := glb("diner_table")
	if model:
		return model
	var root := Node3D.new()
	root.name = "table"
	root.add_child(_cyl(0.08, 0.6, Palette.CHROME, Vector3(0, 0.3, 0)))
	root.add_child(_cyl(0.3, 0.05, Palette.CHROME, Vector3(0, 0.025, 0)))
	root.add_child(_cyl(0.6, 0.08, Palette.CREAM, Vector3(0, 0.62, 0)))
	root.add_child(_cyl(0.62, 0.03, Palette.DINER_RED, Vector3(0, 0.575, 0)))
	return root


## Robot staff (greybox). variant: cook_bot, waiter_bot, cashier_bot, busser_bot.
static func robot(variant: String) -> Node3D:
	var model := glb(variant)
	if model:
		return model
	var root := Node3D.new()
	root.name = variant
	if variant == "golem_bot":
		# Chunky stacked stone blocks with the teal screen face.
		root.add_child(_box(Vector3(0.5, 0.35, 0.4), Color("#5C5C66"), Vector3(0, 0.18, 0)))
		root.add_child(_box(Vector3(0.75, 0.5, 0.55), Color("#6B6B75"), Vector3(0, 0.6, 0)))
		root.add_child(_box(Vector3(0.5, 0.4, 0.45), Color("#5C5C66"), Vector3(0, 1.05, 0)))
		root.add_child(_box(Vector3(0.36, 0.22, 0.04), Palette.ROBOT_TEAL, Vector3(0, 1.07, -0.24), 1.2))
		root.add_child(_box(Vector3(0.2, 0.45, 0.2), Color("#5C5C66"), Vector3(-0.5, 0.6, 0)))
		root.add_child(_box(Vector3(0.2, 0.45, 0.2), Color("#5C5C66"), Vector3(0.5, 0.6, 0)))
		return root
	root.add_child(_cyl(0.3, 0.1, Palette.DARK, Vector3(0, 0.12, 0), 0.22))
	var body := CapsuleMesh.new()
	body.radius = 0.28
	body.height = 0.75
	body.radial_segments = 12
	body.rings = 3
	root.add_child(_mesh(body, Palette.ROBOT_TEAL, Vector3(0, 0.55, 0)))
	root.add_child(_box(Vector3(0.34, 0.24, 0.05), Palette.DARK, Vector3(0, 0.66, -0.26)))
	root.add_child(_box(Vector3(0.05, 0.08, 0.02), Palette.ROBOT_TEAL, Vector3(-0.07, 0.68, -0.29), 1.5))
	root.add_child(_box(Vector3(0.05, 0.08, 0.02), Palette.ROBOT_TEAL, Vector3(0.07, 0.68, -0.29), 1.5))
	match variant:
		"cook_bot":
			root.add_child(_cyl(0.16, 0.18, Color.WHITE, Vector3(0, 1.0, 0)))
			root.add_child(_sphere(0.18, Color.WHITE, Vector3(0, 1.12, 0), 0.6))
		"waiter_bot":
			root.add_child(_box(Vector3(0.4, 0.03, 0.3), Palette.CHROME, Vector3(0.3, 0.6, -0.25)))
		"cashier_bot":
			root.add_child(_box(Vector3(0.2, 0.08, 0.04), Palette.DINER_RED, Vector3(0, 0.45, -0.27)))
		"busser_bot":
			root.add_child(_cyl(0.02, 0.6, Palette.BUN, Vector3(0.3, 0.45, -0.1)))
			root.add_child(_box(Vector3(0.18, 0.12, 0.08), Palette.COIN_GOLD, Vector3(0.3, 0.12, -0.1)))
		"drone_bot":
			root.add_child(_cyl(0.03, 0.25, Palette.CHROME, Vector3(0, 1.0, 0)))
			var prop := Node3D.new()
			prop.name = "propeller"
			prop.position = Vector3(0, 1.13, 0)
			prop.add_child(_box(Vector3(0.9, 0.03, 0.1), Palette.CHROME, Vector3.ZERO))
			prop.add_child(_box(Vector3(0.1, 0.03, 0.9), Palette.CHROME, Vector3.ZERO))
			root.add_child(prop)
	return root


## Base-origin fuel tank (empty = dark, full = gold).
static func fuel_tank(full: bool) -> Node3D:
	var model := glb("fuel_tank_full" if full else "fuel_tank_empty")
	if model:
		return model
	var root := Node3D.new()
	var t := _cyl(0.22, 1.1, Palette.COIN_GOLD if full else Palette.DARK, Vector3(0, 0.55, 0))
	if full:
		t.material_override = Palette.mat(Palette.COIN_GOLD, 0.8)
	root.add_child(t)
	return root


# --- Character look --------------------------------------------------------

## Customers, the captain and robots: the palette texture with a little extra
## colour and a warm rim light, so they read clearly against bright floors
## (Frostbite's snow) on small phone screens. One shader, cheap on mobile.
const CHARACTER_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float rim_strength = 0.45;
uniform float saturation = 1.18;
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(l), c, saturation);
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * rim * rim_strength;
}
"""
static var _char_shader: Shader
static var _char_mats: Dictionary = {}  # Texture2D -> ShaderMaterial


static func character_material(tex: Texture2D) -> ShaderMaterial:
	if _char_mats.has(tex):
		return _char_mats[tex]
	if _char_shader == null:
		_char_shader = Shader.new()
		_char_shader.code = CHARACTER_SHADER
	var m := ShaderMaterial.new()
	m.shader = _char_shader
	m.set_shader_parameter("albedo_tex", tex)
	_char_mats[tex] = m
	return m


## The palette texture of an asset material (plain or character), or null.
static func palette_texture_of(m: Material) -> Texture2D:
	if m is StandardMaterial3D:
		return (m as StandardMaterial3D).albedo_texture
	if m is ShaderMaterial and (m as ShaderMaterial).shader == _char_shader and _char_shader != null:
		return (m as ShaderMaterial).get_shader_parameter("albedo_tex")
	return null


## Gives every palette-textured mesh under `root` the character look.
static func make_character(root: Node) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		var tex := palette_texture_of(mi.material_override)
		if tex:
			mi.material_override = character_material(tex)
