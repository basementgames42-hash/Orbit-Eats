class_name CarnivalDecor
extends Node3D
## The Comet Carnival's look (weekend event diner): a night sky with a comet,
## a Ferris wheel and striped tents behind the diner, bunting and lamp posts
## along the walls, and the Prize Booth by the back wall. The diner is laid
## out as a midway ring: a turning carousel in the middle (a collider, so
## everyone walks round it), food booths round its north side and tables
## round the south.
## The booth shows the weekend's prize (the Ringmaster Hat) on a turning
## pedestal and lights up with confetti when the Grand Prize is bought.
## Everything is built in code; only the booth has a collider.

const STRIPE_SHADER := """
shader_type spatial;
uniform vec4 color_a : source_color = vec4(0.85, 0.2, 0.27, 1.0);
uniform vec4 color_b : source_color = vec4(0.97, 0.93, 0.86, 1.0);
uniform float count = 12.0;
uniform bool linear = false;   // stripes along x instead of around y
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float t = linear ? lp.x * count : atan(lp.x, lp.z) / 6.2831853 * count;
	ALBEDO = mix(color_a.rgb, color_b.rgb, step(0.5, fract(t)));
	ROUGHNESS = 0.75;
}
"""

const FLAG_COLORS := ["#E63946", "#FFC93C", "#2EC4B6", "#FF7EB6", "#F1FAEE"]
## Where the booth stands: against the back wall, behind the tables.
const BOOTH_POS := Vector3(0, 0, -6.9)
const CAROUSEL_POS := Vector3(0, 0, -1.6)
const CAROUSEL_R := 1.7
const PRIZE_UNLOCK := "grand_prize"

var _wheel: Node3D
var _carousel: Node3D
var _horses: Array[Node3D] = []
var _gondolas: Array[Node3D] = []
var _prize: Node3D
var _booth_lights: Array[MeshInstance3D] = []
var _won: bool = false
var _t: float = 0.0
var _calm: bool = false


func _ready() -> void:
	_calm = bool(GameState.get_setting("reduce_motion", false))
	_build_sky()
	_build_wheel(Vector3(6.5, 0, -16.5), 5.2)
	_build_tent(Vector3(-5.5, 0, -13.0), 2.6, 3.6, Color("#E63946"))
	_build_tent(Vector3(-12.5, 0, -11.0), 2.0, 3.0, Color("#2EC4B6"))
	_build_tent(Vector3(15.0, 0, -9.0), 2.2, 3.2, Color("#7B2CBF"))
	_build_tent(Vector3(-14.5, 0, 1.5), 1.8, 2.8, Color("#FF7EB6"))
	_build_tent(Vector3(14.5, 0, 3.5), 1.8, 2.8, Color("#FFC93C"))
	_build_bunting(Vector3(-10.2, 2.35, -8.2), Vector3(10.2, 2.35, -8.2))
	_build_bunting(Vector3(-10.2, 2.35, -8.2), Vector3(-10.2, 2.35, 6.0))
	_build_bunting(Vector3(10.2, 2.35, -8.2), Vector3(10.2, 2.35, 6.0))
	for p in [Vector3(-11.2, 0, -9.2), Vector3(11.2, 0, -9.2), Vector3(-11.2, 0, 3.0), Vector3(11.2, 0, 3.0)]:
		_build_lamp(p)
	_build_booth()
	_build_carousel()
	_won = GameState.is_unlocked(PRIZE_UNLOCK)
	_set_booth_lit(_won)
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		if id == PRIZE_UNLOCK:
			_celebrate())


func _process(delta: float) -> void:
	_t += delta
	var speed := 0.0 if _calm else 0.12
	if _wheel:
		_wheel.rotation.z += delta * speed
		for g in _gondolas:
			g.global_rotation = Vector3.ZERO  # cars hang level
	if _carousel:
		_carousel.rotation.y += delta * (0.0 if _calm else 0.45)
		for i in _horses.size():
			_horses[i].position.y = 0.95 + (0.0 if _calm else sin(_t * 2.4 + i * 1.3) * 0.18)
	if _prize:
		_prize.rotation.y += delta * (2.2 if _won else 0.9) * (0.3 if _calm else 1.0)
		_prize.position.y = 1.55 + (0.0 if _calm else sin(_t * 2.0) * 0.06)
	if _won:
		for i in _booth_lights.size():
			var on := int(_t * 4.0 + i) % 2 == 0 or _calm
			_booth_lights[i].material_override = Palette.mat(Color("#FFF3B0") if on else Color("#FFC93C"), 3.0 if on else 0.8)


# --- Builders --------------------------------------------------------------------

func _add(mesh: Mesh, color: Color, pos: Vector3, emission: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Palette.mat(color, emission)
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _cyl(r: float, h: float, top: float = -1.0, seg: int = 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 5
	return s


func _stripes(a: Color, b: Color, count: float, linear: bool = false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = STRIPE_SHADER
	m.shader = sh
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("count", count)
	m.set_shader_parameter("linear", linear)
	return m


## Stars over the back half of the sky, and a comet with a glowing tail.
func _build_sky() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _sphere(0.12)
	mm.instance_count = 160
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in mm.instance_count:
		var a := rng.randf_range(-PI * 0.85, PI * 0.85)
		var r := rng.randf_range(38.0, 60.0)
		var pos := Vector3(sin(a) * r, rng.randf_range(6.0, 34.0), -absf(cos(a)) * r - 10.0)
		var s := rng.randf_range(0.5, 1.6)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * s), pos))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	stars.material_override = Palette.mat(Color("#FFF1FA"), 2.5)
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)
	var head := Vector3(-20.0, 24.0, -46.0)
	_add(_sphere(1.4), Color("#BFF4FF"), head, 4.0)
	var dir := Vector3(1.0, 0.35, 0.15).normalized()
	for i in 9:
		var k := float(i + 1)
		var tail := _add(_sphere(1.3 - k * 0.12), Color("#7FE0FF").lerp(Color("#FF7EB6"), k / 9.0), head + dir * k * 1.6, 2.2)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_wheel(at: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.name = "FerrisWheel"
	root.position = at
	add_child(root)
	var hub_y := radius + 1.2
	# A-frame legs.
	for side in [-1.0, 1.0]:
		for lean in [-1.0, 1.0]:
			var leg := _add(_box(Vector3(0.22, hub_y + 0.6, 0.22)), Color("#E9ECF5"), Vector3(lean * radius * 0.33, hub_y * 0.5, side * 0.7), 0.0, root)
			leg.rotation.z = lean * -0.33
	_wheel = Node3D.new()
	_wheel.position.y = hub_y
	root.add_child(_wheel)
	_add(_cyl(0.45, 1.6), Color("#FFC93C"), Vector3.ZERO, 0.6, _wheel).rotation.x = PI * 0.5
	var rim := TorusMesh.new()
	rim.inner_radius = radius - 0.16
	rim.outer_radius = radius + 0.06
	rim.rings = 48
	rim.ring_segments = 6
	for z in [-0.45, 0.45]:
		var r := _add(rim, Color("#FF7EB6"), Vector3(0, 0, z), 0.5, _wheel)
		r.rotation.x = PI * 0.5
	var spokes := 12
	for i in spokes:
		var a := TAU * i / spokes
		var spoke := _add(_box(Vector3(0.08, radius, 0.08)), Color("#E9ECF5"), Vector3(cos(a), sin(a), 0) * radius * 0.5, 0.0, _wheel)
		spoke.rotation.z = a - PI * 0.5
		var car_holder := Node3D.new()
		car_holder.position = Vector3(cos(a), sin(a), 0) * radius
		_wheel.add_child(car_holder)
		var car := Node3D.new()
		car_holder.add_child(car)
		_add(_box(Vector3(0.75, 0.55, 0.75)), Color(FLAG_COLORS[i % FLAG_COLORS.size()]), Vector3(0, -0.5, 0), 0.3, car)
		_add(_cyl(0.48, 0.08, 0.3), Color("#F1FAEE"), Vector3(0, -0.17, 0), 0.0, car)
		_gondolas.append(car)
	for i in 24:
		var a := TAU * (i + 0.5) / 24.0
		_add(_sphere(0.11), Color("#FFF3B0") if i % 2 == 0 else Color("#7FE0FF"), Vector3(cos(a), sin(a), 0) * radius + Vector3(0, 0, 0.5), 3.0, _wheel)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_tent(at: Vector3, radius: float, height: float, accent: Color) -> void:
	var tent := Node3D.new()
	tent.position = at
	add_child(tent)
	var wall := MeshInstance3D.new()
	wall.mesh = _cyl(radius, height * 0.45, -1.0, 24)
	wall.material_override = _stripes(accent, Color("#F7F1E3"), 14.0)
	wall.position.y = height * 0.225
	tent.add_child(wall)
	var roof := MeshInstance3D.new()
	roof.mesh = _cyl(radius * 1.12, height * 0.55, 0.0, 24)
	roof.material_override = _stripes(accent, Color("#F7F1E3"), 14.0)
	roof.position.y = height * 0.45 + height * 0.275
	tent.add_child(roof)
	_add(_cyl(0.04, 0.5), Color("#E9ECF5"), Vector3(0, height + 0.25, 0), 0.0, tent)
	var flag := _add(_box(Vector3(0.4, 0.24, 0.03)), Color("#FFC93C"), Vector3(0.2, height + 0.4, 0), 0.6, tent)
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A dark doorway on the side facing the diner.
	_add(_box(Vector3(radius * 0.6, height * 0.36, 0.05)), Color("#2B1B3D"), Vector3(0, height * 0.18, radius - 0.02), 0.0, tent)
	tent.rotation.y = atan2(-at.x, -at.z)  # local +Z (the door) faces the diner
	for mi in tent.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A sagging line of pennant flags with a bulb between every other flag.
func _build_bunting(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var count := int(length / 0.7)
	var flag_mesh := PrismMesh.new()
	flag_mesh.size = Vector3(0.34, 0.38, 0.02)
	var along := (to - from).normalized()
	var yaw := atan2(-along.z, along.x)
	for i in count + 1:
		var f := float(i) / float(count)
		var pos := from.lerp(to, f)
		var flag := _add(flag_mesh, Color(FLAG_COLORS[i % FLAG_COLORS.size()]), pos + Vector3(0, -0.2, 0), 0.25)
		flag.rotation = Vector3(0, yaw, PI)
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i % 2 == 1:
			var bulb := _add(_sphere(0.07), Color("#FFF3B0"), pos + Vector3(0, -0.04, 0), 3.0)
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cord := _add(_box(Vector3(length, 0.025, 0.025)), Color("#3A2D5C"), (from + to) * 0.5)
	cord.rotation.y = yaw


func _build_lamp(at: Vector3) -> void:
	_add(_cyl(0.07, 3.0), Color("#2B2D42"), at + Vector3(0, 1.5, 0))
	_add(_cyl(0.22, 0.12), Color("#2B2D42"), at + Vector3(0, 0.06, 0))
	_add(_sphere(0.26), Color("#FFE8A8"), at + Vector3(0, 3.15, 0), 3.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color("#FFD9A0")
	light.light_energy = 1.2
	light.omni_range = 6.0
	light.position = at + Vector3(0, 3.0, 0)
	add_child(light)


## The Prize Booth: a striped stall with an awning, a "PRIZES" sign, marquee
## bulbs and the weekend prize turning on a pedestal.
func _build_booth() -> void:
	var booth := StaticBody3D.new()
	booth.name = "PrizeBooth"
	booth.position = BOOTH_POS
	booth.add_to_group("navmesh_source")
	add_child(booth)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.0, 1.6)
	shape.shape = box
	shape.position.y = 1.0
	booth.add_child(shape)
	var front := MeshInstance3D.new()
	front.mesh = _box(Vector3(2.6, 1.0, 1.4))
	front.material_override = _stripes(Color("#E63946"), Color("#F7F1E3"), 2.4, true)
	front.position.y = 0.5
	booth.add_child(front)
	_add(_box(Vector3(2.8, 0.1, 1.6)), Color("#FFC93C"), Vector3(0, 1.05, 0), 0.3, booth)
	for x in [-1.25, 1.25]:
		_add(_cyl(0.06, 1.5), Color("#F1FAEE"), Vector3(x, 1.8, 0.6), 0.0, booth)
		_add(_cyl(0.06, 1.5), Color("#F1FAEE"), Vector3(x, 1.8, -0.6), 0.0, booth)
	var awning := MeshInstance3D.new()
	awning.mesh = _box(Vector3(3.0, 0.14, 1.9))
	awning.material_override = _stripes(Color("#E63946"), Color("#F7F1E3"), 2.4, true)
	awning.position = Vector3(0, 2.62, 0.1)
	awning.rotation.x = deg_to_rad(-10.0)
	booth.add_child(awning)
	var sign := Label3D.new()
	sign.text = "PRIZES"
	sign.pixel_size = 0.006
	sign.font_size = 72
	sign.outline_size = 18
	sign.modulate = Color("#FFF3B0")
	sign.outline_modulate = Color("#7A1E2C")
	sign.position = Vector3(0, 3.0, 0.75)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	booth.add_child(sign)
	for i in 9:
		var bulb := _add(_sphere(0.07), Color("#FFC93C"), Vector3(-1.2 + i * 0.3, 1.12, 0.78), 0.8, booth)
		_booth_lights.append(bulb)
	# The prize on a pedestal, turning.
	_add(_cyl(0.32, 0.5, 0.26), Color("#F1FAEE"), Vector3(0, 1.35, 0), 0.0, booth)
	_prize = Node3D.new()
	_prize.position = Vector3(0, 1.55, 0)
	booth.add_child(_prize)
	var prize_id := str(WeekendEvent.map_for("carnival").get("prize", {}).get("id", "ringmaster_hat"))
	var kind := str(Cosmetics.def(prize_id).get("accessory", "top_hat"))
	var acc := Cosmetics.accessory(kind)
	if acc:
		acc.scale = Vector3.ONE * 2.0
		acc.position.y = -1.53 * 2.0  # accessories sit at head height; drop to the pedestal
		_prize.add_child(acc)
	for mi in booth.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The carousel: a striped canopy on a turning platform with horses that
## bob up and down, in a fixed fence (the collider).
func _build_carousel() -> void:
	var body := StaticBody3D.new()
	body.name = "Carousel"
	body.position = CAROUSEL_POS
	body.add_to_group("navmesh_source")
	add_child(body)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = CAROUSEL_R
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	body.add_child(shape)
	# Fence ring with gold posts.
	_add(_cyl(CAROUSEL_R, 0.12, CAROUSEL_R, 32), Color("#7B2CBF"), Vector3(0, 0.06, 0), 0.0, body)
	for i in 16:
		var a := TAU * i / 16.0
		_add(_cyl(0.04, 0.55), Color("#FFC93C"), Vector3(cos(a) * CAROUSEL_R, 0.35, sin(a) * CAROUSEL_R), 0.3, body)
	var rail := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = CAROUSEL_R - 0.03
	tm.outer_radius = CAROUSEL_R + 0.03
	rail.mesh = tm
	rail.material_override = Palette.mat(Color("#FFC93C"), 0.3)
	rail.position.y = 0.62
	body.add_child(rail)
	# The turning part.
	_carousel = Node3D.new()
	body.add_child(_carousel)
	_add(_cyl(CAROUSEL_R - 0.25, 0.16, CAROUSEL_R - 0.25, 32), Color("#F7F1E3"), Vector3(0, 0.2, 0), 0.0, _carousel)
	_add(_cyl(0.14, 2.6), Color("#FFC93C"), Vector3(0, 1.5, 0), 0.4, _carousel)
	var canopy := MeshInstance3D.new()
	canopy.mesh = _cyl(CAROUSEL_R - 0.05, 0.75, 0.05, 16)
	canopy.material_override = _stripes(Color("#E63946"), Color("#F7F1E3"), 8.0)
	canopy.position.y = 2.95
	_carousel.add_child(canopy)
	_add(_sphere(0.16), Color("#FFC93C"), Vector3(0, 3.42, 0), 1.2, _carousel)
	for i in 12:
		var a := TAU * i / 12.0
		_add(_sphere(0.06), Color("#FFF3B0"), Vector3(cos(a) * (CAROUSEL_R - 0.1), 2.6, sin(a) * (CAROUSEL_R - 0.1)), 2.5, _carousel)
	var cols := [Color("#FF7EB6"), Color("#2EC4B6"), Color("#FFC93C"), Color("#8ECAE6")]
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var r := CAROUSEL_R - 0.6
		_add(_cyl(0.025, 2.3), Color("#E9ECEF"), Vector3(cos(a) * r, 1.45, sin(a) * r), 0.2, _carousel)
		var horse := Node3D.new()
		horse.position = Vector3(cos(a) * r, 0.95, sin(a) * r)
		horse.rotation.y = -a
		_carousel.add_child(horse)
		_add(_box(Vector3(0.18, 0.24, 0.55)), cols[i], Vector3.ZERO, 0.0, horse)
		_add(_box(Vector3(0.14, 0.3, 0.16)), cols[i], Vector3(0, 0.2, 0.26), 0.0, horse)
		_add(_box(Vector3(0.12, 0.12, 0.22)), cols[i], Vector3(0, 0.33, 0.38), 0.0, horse)
		_add(_box(Vector3(0.04, 0.2, 0.12)), Color("#F7F1E3"), Vector3(0, 0.38, 0.22), 0.0, horse)
		for lx in [-0.06, 0.06]:
			for lz in [-0.2, 0.2]:
				_add(_box(Vector3(0.05, 0.3, 0.05)), cols[i].darkened(0.2), Vector3(lx, -0.24, lz), 0.0, horse)
		_horses.append(horse)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _set_booth_lit(on: bool) -> void:
	for b in _booth_lights:
		b.material_override = Palette.mat(Color("#FFF3B0") if on else Color("#FFC93C"), 3.0 if on else 0.8)


## Grand Prize bought: marquee chase lights, a faster spin and confetti.
func _celebrate() -> void:
	_won = true
	var conf := CPUParticles3D.new()
	conf.position = BOOTH_POS + Vector3(0, 2.6, 0)
	conf.amount = 90
	conf.one_shot = true
	conf.explosiveness = 0.9
	conf.lifetime = 2.2
	conf.direction = Vector3.UP
	conf.spread = 60.0
	conf.initial_velocity_min = 4.0
	conf.initial_velocity_max = 7.0
	conf.gravity = Vector3(0, -7.0, 0)
	conf.angular_velocity_min = -360.0
	conf.angular_velocity_max = 360.0
	conf.mesh = _box(Vector3(0.12, 0.02, 0.08))
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	grad.colors = PackedColorArray([Color("#E63946"), Color("#FFC93C"), Color("#2EC4B6"), Color("#FF7EB6"), Color("#F1FAEE")])
	conf.color_initial_ramp = grad
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	conf.material_override = m
	add_child(conf)
	conf.emitting = true
	get_tree().create_timer(3.0).timeout.connect(conf.queue_free)
