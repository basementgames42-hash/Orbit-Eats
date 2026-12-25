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
	if asset == "captain":
		ChefHat.rebuild(model.find_child("captain_head", true, false) as MeshInstance3D)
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

## The dish a product shows. The weekend diners sell the Moon's products under
## their own names, so there each one names its own model.
static func dish(product_id: String) -> String:
	return str(BalanceDB.get_product(product_id).get("model", product_id))


static func food(product_id: String) -> Node3D:
	var id := dish(product_id)
	if FoodBuilder.IDS.has(id):
		return FoodBuilder.build(id)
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
	if AlienBuilder.IDS.has(species_id):
		return AlienBuilder.build(species_id)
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
	var spec := ToyBuilder.look("station", station_id)
	if not spec.is_empty():
		return ToyBuilder.station(station_id, spec)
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
	var root := Node3D.new()
	root.name = "table"
	PropKit.place(SceneProps.table(BalanceDB.current_planet_id), root, "Table")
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


# --- Character look --------------------------------------------------------

## Customers, the captain and robots get a clean cartoon look:
##  - smooth shading: normals are rebuilt so round shapes read round, while
##    real corners (hat brims, boots, edges between two colours) stay crisp;
##  - soft toon lighting: a gentle light-to-shade band instead of plastic
##    falloff, a soft matte finish, extra colour and a warm rim light;
##  - a thin dark outline (an inverted hull, constant width on screen) so
##    they pop off bright floors on small phone screens.
## One shader each, cheap on mobile; the rebuilt meshes are cached.
const CHARACTER_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float rim_strength = 0.28;
uniform float saturation = 1.22;
uniform float shade = 0.5;        // how bright the shaded side stays
uniform float light_gain = 1.0;   // the web renderer lights more strongly
void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(vec3(l), c, saturation);
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * rim * rim_strength * ALBEDO * 1.6;
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.05, 0.3, ndl) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(shade, 1.0, band) * (light_gain / PI);
}
"""
const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;
uniform vec4 color : source_color = vec4(0.14, 0.12, 0.22, 1.0);
uniform float width = 2.6;         // pixels at 1080 wide
void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	if (length(dir) > 0.0001) {
		dir = normalize(dir);
	}
	float px = width * VIEWPORT_SIZE.x / 1080.0;
	clip.xy += dir * px * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}
void fragment() {
	ALBEDO = color.rgb;
}
"""
## Edges sharper than this stay crisp when smoothing.
const SMOOTH_ANGLE_DEG := 55.0
## Character light gain under the Compatibility renderer (web) while the sun
## casts shadows, on top of Perf's dimmer sun (see Perf, which sets it).
const COMPAT_LIGHT_GAIN := 0.55
static var _light_gain: float = 1.0
const OUTLINE_META := &"char_outline"
static var _char_shader: Shader
static var _outline_mat: ShaderMaterial
static var _char_mats: Dictionary = {}  # Texture2D -> ShaderMaterial
static var _smoothed: Dictionary = {}   # Mesh -> [smooth Mesh, hull Mesh]


## The same look for characters and hats built in code (PropKit bakes their
## colours into the mesh).
const TOON_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float rim_strength = 0.28;
uniform float shade = 0.5;
uniform float light_gain = 1.0;
void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.15;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color.rgb * rim * rim_strength * COLOR.rgb * 1.6 + COLOR.rgb * UV.x;
}
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.05, 0.3, ndl) * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(shade, 1.0, band) * (light_gain / PI);
}
"""
static var _toon_mat: ShaderMaterial
static var _hulls: Dictionary = {}      # Mesh -> its outline mesh


static func toon_material() -> ShaderMaterial:
	if _toon_mat == null:
		var sh := Shader.new()
		sh.code = TOON_SHADER
		_toon_mat = ShaderMaterial.new()
		_toon_mat.shader = sh
		_toon_mat.set_shader_parameter("light_gain", _light_gain)
	return _toon_mat


## A PropKit mesh as a character part: toon light and a dark outline.
static func toon(mesh: ArrayMesh, part_name: String = "Body") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.set_surface_override_material(0, toon_material())
	if not _hulls.has(mesh):
		var solid := ArrayMesh.new()
		solid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
		_hulls[mesh] = solid
	var hull := MeshInstance3D.new()
	hull.name = "Outline"
	hull.mesh = _hulls[mesh]
	hull.material_override = outline_material()
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.set_meta(OUTLINE_META, true)
	mi.add_child(hull)
	return mi


static func character_material(tex: Texture2D) -> ShaderMaterial:
	if _char_mats.has(tex):
		return _char_mats[tex]
	if _char_shader == null:
		_char_shader = Shader.new()
		_char_shader.code = CHARACTER_SHADER
	var m := ShaderMaterial.new()
	m.shader = _char_shader
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("light_gain", _light_gain)
	_char_mats[tex] = m
	return m


## Light strength for every character, the ones already made included.
static func set_light_gain(gain: float) -> void:
	_light_gain = gain
	for m: ShaderMaterial in _char_mats.values():
		m.set_shader_parameter("light_gain", gain)
	if _toon_mat:
		_toon_mat.set_shader_parameter("light_gain", gain)


## The light for a character preview in a menu. It casts no shadows, so it
## undoes the light gain meant for a planet's shadow-casting sun.
static func preview_light() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 150, 0)
	light.light_energy = 0.74 / _light_gain
	return light


static func outline_material() -> ShaderMaterial:
	if _outline_mat == null:
		var sh := Shader.new()
		sh.code = OUTLINE_SHADER
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = sh
	return _outline_mat


## The palette texture of an asset material (plain or character), or null.
static func palette_texture_of(m: Material) -> Texture2D:
	if m is StandardMaterial3D:
		return (m as StandardMaterial3D).albedo_texture
	if m is ShaderMaterial and (m as ShaderMaterial).shader == _char_shader and _char_shader != null:
		return (m as ShaderMaterial).get_shader_parameter("albedo_tex")
	return null


## Gives every palette-textured mesh under `root` the character look. Safe
## to call again (cosmetics changes): meshes are smoothed and outlined once.
static func make_character(root: Node) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi: MeshInstance3D in meshes:
		if mi.get_meta(OUTLINE_META, false):
			continue
		var tex := palette_texture_of(mi.material_override)
		if tex == null:
			continue
		mi.material_override = character_material(tex)
		if mi.mesh == null or mi.has_meta(&"char_smoothed"):
			continue
		var pair := smoothed_meshes(mi.mesh)
		mi.mesh = pair[0]
		mi.set_meta(&"char_smoothed", true)
		var hull := MeshInstance3D.new()
		hull.name = "Outline"
		hull.mesh = pair[1]
		hull.material_override = outline_material()
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hull.set_meta(OUTLINE_META, true)
		mi.add_child(hull)


## Builds the smoothed meshes for these species ahead of time.
static func prewarm_characters(species_ids: Array[String]) -> void:
	for id in species_ids:
		var v := species(id)
		make_character(v)
		v.free()


## [smooth-shaded copy, outline hull] of a mesh, built once and cached. The
## copy averages each corner's normal with neighbouring faces that bend less
## than SMOOTH_ANGLE_DEG; the hull averages all of them, so the outline
## stays closed around corners.
static func smoothed_meshes(mesh: Mesh) -> Array:
	if _smoothed.has(mesh):
		return _smoothed[mesh]
	var smooth := ArrayMesh.new()
	var hull := ArrayMesh.new()
	var cos_t := cos(deg_to_rad(SMOOTH_ANGLE_DEG))
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for i in verts.size():
				idx[i] = i
		var old_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var has_n := old_n.size() == verts.size()
		# Face normals (area-weighted) and which faces touch each position.
		var face_n: Array[Vector3] = []
		var by_pos: Dictionary = {}
		for f in idx.size() / 3:
			var a := verts[idx[f * 3]]
			var b := verts[idx[f * 3 + 1]]
			var c := verts[idx[f * 3 + 2]]
			var n := (b - a).cross(c - a)  # length = 2 x area
			# Point it the same way as the exported normals (outwards);
			# Godot's clockwise front faces otherwise point it inwards.
			var ref := (old_n[idx[f * 3]] + old_n[idx[f * 3 + 1]] + old_n[idx[f * 3 + 2]]) if has_n else -n
			if n.dot(ref) < 0.0:
				n = -n
			face_n.append(n)
			for k in 3:
				var key := (verts[idx[f * 3 + k]] * 10000.0).round()
				if not by_pos.has(key):
					by_pos[key] = []
				(by_pos[key] as Array).append(f)
		# Each vertex's own face direction: its exported normal, or its face.
		var own: PackedVector3Array = PackedVector3Array()
		own.resize(verts.size())
		for f in idx.size() / 3:
			for k in 3:
				var v := idx[f * 3 + k]
				own[v] = old_n[v] if has_n else face_n[f].normalized()
		var sn := PackedVector3Array()
		var hn := PackedVector3Array()
		sn.resize(verts.size())
		hn.resize(verts.size())
		for v in verts.size():
			var key := (verts[v] * 10000.0).round()
			var sum_s := Vector3.ZERO
			var sum_h := Vector3.ZERO
			for f: int in by_pos.get(key, []):
				var fn: Vector3 = face_n[f]
				sum_h += fn
				if fn.normalized().dot(own[v]) >= cos_t:
					sum_s += fn
			sn[v] = sum_s.normalized() if sum_s.length() > 0.0 else own[v]
			hn[v] = sum_h.normalized() if sum_h.length() > 0.0 else own[v]
		var a_s := arrays.duplicate()
		a_s[Mesh.ARRAY_NORMAL] = sn
		a_s[Mesh.ARRAY_TANGENT] = null
		smooth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_s)
		smooth.surface_set_material(s, mesh.surface_get_material(s))
		var a_h := arrays.duplicate()
		a_h[Mesh.ARRAY_NORMAL] = hn
		a_h[Mesh.ARRAY_TANGENT] = null
		hull.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a_h)
	_smoothed[mesh] = [smooth, hull]
	return _smoothed[mesh]
