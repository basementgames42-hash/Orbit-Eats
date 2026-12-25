class_name PlanetTheme
extends Node3D
## Base for the hand-built looks of planets 5-8 (Coral Cove, Dune Diner,
## Volt Vista, Fungi Grove). Each planet has a subclass that builds its own
## floor, walls, sign, gate, architecture and ambient effects, so no two
## planets share the Magma Market glass box any more.
##
## The scene keeps the plain wall colliders under "Walls" (North, West,
## East, SouthWest, SouthEast); this node hides their placeholder meshes and
## calls _dress_wall() for each. Solid scenery that blocks the way is made
## with obstacle_box()/obstacle_round(): StaticBody3Ds in the
## "navmesh_source" group, built in _ready(), so the deferred navmesh bake
## walks around them.

const FLOOR_SHADER := preload("res://assets/shaders/themed_floor.gdshader")

## Floor area (metres) and the floor plane's material (subclasses tint it).
var floor_size := Vector2(20, 16)
var floor_mat: ShaderMaterial
var calm: bool = false
var _t: float = 0.0


func _ready() -> void:
	calm = bool(GameState.get_setting("reduce_motion", false))
	var root := get_parent()
	PlanetGround.apply(root)
	var lamp := root.get_node_or_null("KitchenLight") as Light3D
	if lamp:
		lamp.light_specular = 0.0  # it left a white blot on shiny floors
	_build_floor()
	var walls := root.get_node_or_null("Walls")
	if walls:
		for body in walls.get_children():
			var mesh_node := body.get_node_or_null("Mesh") as MeshInstance3D
			if mesh_node == null or not (mesh_node.mesh is BoxMesh):
				continue
			mesh_node.visible = false
			_dress_wall(body as Node3D, (mesh_node.mesh as BoxMesh).size, mesh_node.position)
	var airlock := root.get_node_or_null("Airlock") as Node3D
	if airlock and _build_gate(airlock):
		for c in airlock.get_children():
			if c.name == "Model":
				(c as Node3D).visible = false
	_build_sign()
	_architecture()
	_fx()


func _process(delta: float) -> void:
	_t += delta
	if not calm:
		_animate(delta)


# --- For subclasses -----------------------------------------------------------

## The themed_floor.gdshader mode (0 sand, 1 flagstones, 2 circuits, 3 moss).
func _floor_mode() -> int:
	return 0


## Colours a/b/c and the glow colour for the floor shader.
func _floor_colors() -> Array[Color]:
	return [Color("#EAD9B5"), Color("#DFCB9F"), Color("#BFA67A"), Color.WHITE]


## Dress one boundary wall. `size` is the collider box, `centre` its local offset.
func _dress_wall(_body: Node3D, _size: Vector3, _centre: Vector3) -> void:
	pass


## Build the entrance at the south door (child of the Airlock node, at the
## door's centre). Return true to hide the default airlock model.
func _build_gate(_airlock: Node3D) -> bool:
	return false


## The diner's sign above the back wall.
func _build_sign() -> void:
	pass


## Buildings, furniture and anything solid inside or around the diner.
func _architecture() -> void:
	pass


## Particles, lights and other ambience.
func _fx() -> void:
	pass


## Per-frame animation (skipped with Reduce Motion).
func _animate(_delta: float) -> void:
	pass


# --- Helpers ------------------------------------------------------------------

func _build_floor() -> void:
	var floor_node := get_parent().get_node_or_null("Floor")
	if floor_node:
		for c in floor_node.get_children():
			if c is Node3D and not (c is CollisionShape3D):
				(c as Node3D).visible = false
	var mi := MeshInstance3D.new()
	mi.name = "ThemeFloor"
	var pm := PlaneMesh.new()
	pm.size = floor_size
	mi.mesh = pm
	mi.position.y = 0.002
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = FLOOR_SHADER
	floor_mat.set_shader_parameter("mode", _floor_mode())
	floor_mat.set_shader_parameter("area", floor_size)
	var c := _floor_colors()
	floor_mat.set_shader_parameter("col_a", c[0])
	floor_mat.set_shader_parameter("col_b", c[1])
	floor_mat.set_shader_parameter("col_c", c[2])
	floor_mat.set_shader_parameter("glow", c[3])
	mi.material_override = floor_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func mat(color: Color, emission: float = 0.0, roughness: float = 0.8) -> StandardMaterial3D:
	return Palette.mat(color, emission, roughness)


func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot_y: float = 0.0, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var edge := clampf(minf(size.x, minf(size.y, size.z)) * 0.2, 0.004, 0.06)
	mi.mesh = PropKit.cached("tbox%s" % size, func(k: PropKit) -> void: k.box(size, Vector3.ZERO, Color.WHITE, edge), false)
	mi.position = pos
	mi.rotation.y = rot_y
	mi.material_override = material
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, material: Material,
		segments: int = 16, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	# Thin parts are always round; big ones keep a shape asked for on purpose (a hexagon).
	var r := maxf(r_top, r_bottom)
	var seg := 0 if r < 0.35 else (segments if segments <= 6 else maxi(segments, 28))
	mi.mesh = PropKit.cached("tcyl%.3f|%.3f|%.3f|%d" % [r_top, r_bottom, height, seg], func(k: PropKit) -> void:
		k.cyl(r_bottom, r_top, height, Vector3.ZERO, Color.WHITE, 0.0, Vector3.ZERO, clampf(minf(r, height) * 0.15, 0.004, 0.05), seg), false)
	mi.position = pos
	mi.material_override = material
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func ball(parent: Node3D, radius: float, pos: Vector3, material: Material, squash: Vector3 = Vector3.ONE,
		shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = PropKit.cached("tball%.3f" % radius, func(k: PropKit) -> void: k.ball(radius, Vector3.ZERO, Color.WHITE), false)
	mi.position = pos
	mi.scale = squash
	mi.material_override = material
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func ring(parent: Node3D, inner: float, outer: float, pos: Vector3, material: Material, shadow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = clampi(int(outer * 18.0), 20, 64)
	tm.ring_segments = 10
	mi.mesh = tm
	mi.position = pos
	mi.material_override = material
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A solid block the captain, customers and robots walk around.
func obstacle_box(size: Vector3, pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.add_to_group("navmesh_source")
	body.position = pos
	body.rotation.y = rot_y
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position.y = size.y * 0.5
	body.add_child(cs)
	add_child(body)
	return body


## A solid round post or pool edge (cylinder collider).
func obstacle_round(radius: float, height: float, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.add_to_group("navmesh_source")
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	cs.shape = shape
	cs.position.y = height * 0.5
	body.add_child(cs)
	add_child(body)
	return body


## A Label3D sign face (for wooden, stone or neon signs).
func label(parent: Node3D, text: String, pos: Vector3, color: Color, outline: Color, size: int = 96,
		pixel: float = 0.005) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Fonts.heavy
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = 22
	l.modulate = color
	l.outline_modulate = outline
	l.position = pos
	l.double_sided = false
	parent.add_child(l)
	return l


## Drifting particles over the diner (dust, spores, sparks, bubbles...).
func particles(amount: int, lifetime: float, emit_box: Vector3, pos: Vector3, color: Color, size: float,
		velocity: Vector3, spread: float = 30.0, glow: float = 0.0, flat: bool = false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = emit_box
	p.position = pos
	p.direction = velocity.normalized() if velocity.length() > 0.0 else Vector3.UP
	p.spread = spread
	p.initial_velocity_min = velocity.length() * 0.6
	p.initial_velocity_max = velocity.length() * 1.2
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if flat:  # lies along the floor, so it can't slice through it
		qm.orientation = PlaneMesh.FACE_Y
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.albedo_texture = PropKit.dot_texture()  # round and soft, not a square
	m.vertex_color_use_as_albedo = true
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	qm.material = m
	p.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.2, Color(1, 1, 1, 1))
	g.add_point(0.8, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Draws a prop with PropKit as one mesh: make(kit) adds its parts.
func prop(prop_name: String, make: Callable, pos: Vector3 = Vector3.ZERO, parent: Node3D = null, shadow: bool = true, grounded: bool = false) -> MeshInstance3D:
	var k := PropKit.new()
	make.call(k)
	var mi := k.commit(parent if parent else self, prop_name, shadow, grounded)
	mi.position = pos
	return mi


## A side profile or outline from a flat list of numbers.
static func _pts(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in v.size() / 2:
		out.append(Vector2(v[i * 2], v[i * 2 + 1]))
	return out


## Wall length along its long axis and whether it runs east-west.
static func wall_axis(size: Vector3) -> Array:
	var along_x := size.x >= size.z
	return [size.x if along_x else size.z, along_x]


## A child node lined up with a wall: x runs along the wall, z across it
## (+z points into the diner for every wall).
func wall_frame(body: Node3D, size: Vector3, centre: Vector3) -> Node3D:
	var along_x := size.x >= size.z
	var root := Node3D.new()
	root.name = "Dress"
	root.position = Vector3(centre.x, 0, centre.z)
	body.add_child(root)
	# Face the room: point local +z at the diner's middle.
	var to_mid := -body.global_position
	to_mid.y = 0
	if along_x:
		root.rotation.y = 0.0 if to_mid.z >= 0.0 else PI
	else:
		root.rotation.y = PI * 0.5 if to_mid.x >= 0.0 else -PI * 0.5
	return root
