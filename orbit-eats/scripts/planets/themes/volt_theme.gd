extends PlanetTheme
## Volt Vista: a dark neon power lab. Riveted metal walls with glowing
## strips and hazard bands, tesla coils arcing in the corners, a humming
## reactor core in the middle of the kitchen island with power cables
## running to each station, neon booth dividers, a glowing sign and storm
## towers outside struck by lightning. Every glow follows the PowerGrid: in
## a blackout the neon dies and only the red alarm and breakers light up.

const METAL := Color("#3A3F58")
const METAL_DARK := Color("#272A3B")
const NEON := Color("#C77DFF")
const YELLOW := Color("#FFF35C")
const CORE := Vector3(0, 0, -3.4)

var _neon: Array[StandardMaterial3D] = []
var _neon_energy: Array[float] = []
var _rings: Array[Node3D] = []
var _arcs: Array[MeshInstance3D] = []
var _coils: Array[Vector3] = []
var _plasma: MeshInstance3D
var _bolt: MeshInstance3D
var _flash: DirectionalLight3D
var _next_strike: float = 4.0
var _power: float = 1.0


func _floor_mode() -> int:
	return 2


func _floor_colors() -> Array[Color]:
	return [Color("#3B4058"), Color("#343850"), Color("#1D1F2B"), NEON]


func _ready() -> void:
	super()
	var grid := get_parent().get_node_or_null("PowerGrid") as PowerGrid
	if grid:
		grid.power_changed.connect(_on_power)


## A glowing material that dims with the power.
func neon(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_neon.append(m)
	_neon_energy.append(energy)
	return m


func _on_power(level: float) -> void:
	if absf(level - _power) < 0.01:
		return
	_power = level
	for i in _neon.size():
		_neon[i].emission_energy_multiplier = _neon_energy[i] * lerpf(0.04, 1.0, level)
	if floor_mat:
		floor_mat.set_shader_parameter("power", level)
	if _plasma:
		_plasma.visible = level > 0.2


# --- Walls --------------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var h := 1.4
	box(root, Vector3(length + 0.2, h, 0.4), Vector3(0, h * 0.5, 0), mat(METAL, 0.0, 0.45))
	# Panel seams and rivet strips.
	var panels := maxi(1, roundi(length / 2.0))
	for i in panels + 1:
		var x := -length * 0.5 + length * float(i) / panels
		box(root, Vector3(0.12, h + 0.08, 0.46), Vector3(x, (h + 0.08) * 0.5, 0), mat(METAL_DARK, 0.0, 0.4), 0.0, false)
	# Neon strip along the top and a hazard band at the bottom.
	box(root, Vector3(length + 0.22, 0.07, 0.1), Vector3(0, h + 0.02, 0.18), neon(NEON, 3.0), 0.0, false)
	var stripes := int(length / 0.4)
	for k in stripes:
		box(root, Vector3(0.2, 0.18, 0.42), Vector3(-length * 0.5 + (k + 0.5) * length / stripes, 0.09, 0), mat(Color("#FFD60A") if k % 2 == 0 else Color("#15151E")), 0.0, false)
	# Glowing wall lights.
	for i in range(1, panels, 2):
		var x := -length * 0.5 + length * (float(i) + 0.5) / panels
		box(root, Vector3(0.5, 0.12, 0.06), Vector3(x, 1.0, 0.22), neon(YELLOW, 2.0), 0.0, false)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "LabDoors"
	airlock.add_child(root)
	for side in [-1.0, 1.0]:
		box(root, Vector3(0.6, 2.6, 0.7), Vector3(side * 1.55, 1.3, 0), mat(METAL_DARK, 0.0, 0.4))
		box(root, Vector3(0.08, 2.4, 0.08), Vector3(side * 1.25, 1.3, 0.36), neon(NEON, 3.5), 0.0, false)
		# Open door leaves tucked into the frame.
		box(root, Vector3(0.5, 2.3, 0.12), Vector3(side * 1.55, 1.2, -0.42), mat(METAL, 0.0, 0.4))
	box(root, Vector3(3.7, 0.5, 0.7), Vector3(0, 2.75, 0), mat(METAL_DARK, 0.0, 0.4))
	box(root, Vector3(3.3, 0.08, 0.08), Vector3(0, 2.52, 0.36), neon(NEON, 3.5), 0.0, false)
	label(root, "OPEN 24/7", Vector3(0, 2.78, 0.37), Color(1.6, 1.5, 0.6), Color("#7B2CBF"), 56)
	no_shadows(root)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "NeonSign"
	root.position = Vector3(0, 0, 0.1)
	north.add_child(root)
	for x in [-2.2, 2.2]:
		box(root, Vector3(0.12, 1.0, 0.12), Vector3(x, 1.9, -0.1), mat(METAL_DARK))
	box(root, Vector3(5.0, 1.0, 0.1), Vector3(0, 2.5, 0), mat(Color("#14121F")))
	for y in [2.04, 2.96]:
		box(root, Vector3(4.9, 0.05, 0.05), Vector3(0, y, 0.07), neon(YELLOW, 3.0), 0.0, false)
	label(root, "VOLT VISTA", Vector3(0.3, 2.5, 0.08), Color(1.7, 1.55, 1.9), NEON, 104, 0.0052)
	# A lightning bolt beside the name.
	var bolt := Node3D.new()
	bolt.position = Vector3(-2.05, 2.5, 0.08)
	root.add_child(bolt)
	for seg in [[Vector3(0.06, 0.18, 0), 0.45], [Vector3(-0.05, 0.0, 0), -0.6], [Vector3(0.04, -0.2, 0), 0.45]]:
		var s := box(bolt, Vector3(0.09, 0.3, 0.05), seg[0], neon(YELLOW, 4.0), 0.0, false)
		s.rotation.z = float(seg[1])


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_core()
	_island()
	_booths()
	_coils_in_corners()
	_outside()


func _core() -> void:
	obstacle_round(1.0, 2.0, CORE)
	var root := Node3D.new()
	root.name = "Reactor"
	root.position = CORE
	add_child(root)
	cyl(root, 1.0, 1.1, 0.5, Vector3(0, 0.25, 0), mat(METAL_DARK, 0.0, 0.35), 20)
	cyl(root, 0.85, 0.85, 0.08, Vector3(0, 0.52, 0), neon(NEON, 2.5), 20, false)
	# Glass tube with plasma inside.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.6, 1.0, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	cyl(root, 0.55, 0.55, 2.2, Vector3(0, 1.6, 0), glass, 20, false)
	_plasma = cyl(root, 0.2, 0.28, 2.1, Vector3(0, 1.6, 0), neon(Color("#E0AAFF"), 5.0), 12, false)
	cyl(root, 0.75, 0.6, 0.35, Vector3(0, 2.85, 0), mat(METAL_DARK, 0.0, 0.35), 20)
	ball(root, 0.22, Vector3(0, 3.15, 0), neon(YELLOW, 3.0), Vector3.ONE, false)
	for k in 3:
		var r := ring(root, 0.62, 0.7, Vector3(0, 1.0 + k * 0.6, 0), neon(YELLOW if k == 1 else NEON, 2.5))
		r.rotation.x = 0.25 * (k - 1)
		_rings.append(r)
	var light := OmniLight3D.new()
	light.light_color = NEON
	light.light_energy = 1.6
	light.omni_range = 7.0
	light.position = Vector3(0, 1.8, 0)
	root.add_child(light)
	var grid := get_parent().get_node_or_null("PowerGrid") as PowerGrid
	if grid:
		grid.power_changed.connect(func(l: float) -> void: light.light_energy = 1.6 * l)


## The raised hex island under the kitchen, with glowing cables from the
## core to each station.
func _island() -> void:
	var plate := cyl(self, 3.4, 3.5, 0.06, CORE + Vector3(0, 0.03, 0), mat(Color("#2E3247"), 0.0, 0.35), 6, false)
	plate.rotation.y = PI / 6.0
	var rim := ring(self, 3.35, 3.5, CORE + Vector3(0, 0.06, 0), neon(NEON, 2.0))
	rim.scale = Vector3(1, 0.3, 1)
	for st in get_parent().get_node("Stations").get_children():
		if not (st is Node3D):
			continue
		var p := (st as Node3D).global_position
		var d := p - CORE
		d.y = 0
		var length := d.length()
		if length < 0.1 or length > 3.5:
			continue
		var cable := box(self, Vector3(0.12, 0.05, length), CORE + d * 0.5 + Vector3(0, 0.04, 0), neon(YELLOW, 1.6), atan2(d.x, d.z), false)
		cable.name = "Cable"


## Neon dividers between the booths along the side walls.
func _booths() -> void:
	for z in [-3.8, -0.2]:
		for side in [-1.0, 1.0]:
			var x: float = side * 8.85
			obstacle_box(Vector3(1.9, 1.2, 0.18), Vector3(x, 0, z))
			box(self, Vector3(1.9, 1.15, 0.16), Vector3(x, 0.58, z), mat(METAL_DARK, 0.0, 0.4))
			box(self, Vector3(1.9, 0.06, 0.2), Vector3(x, 1.18, z), neon(YELLOW if side > 0 else NEON, 3.0), 0.0, false)


func _coils_in_corners() -> void:
	for p in [Vector3(-9.3, 0, -7.5), Vector3(9.3, 0, -7.5), Vector3(-9.3, 0, 7.5), Vector3(9.3, 0, 7.5)]:
		_coil(p)
	for i in 4:
		var a := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.05, 1.0)
		a.mesh = bm
		a.material_override = neon(Color("#E0AAFF"), 6.0)
		a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.visible = false
		add_child(a)
		_arcs.append(a)


func _coil(p: Vector3) -> void:
	var root := Node3D.new()
	root.position = p
	add_child(root)
	cyl(root, 0.4, 0.5, 0.4, Vector3(0, 0.2, 0), mat(METAL_DARK, 0.0, 0.4), 12)
	cyl(root, 0.14, 0.18, 2.4, Vector3(0, 1.6, 0), mat(Color("#B87333"), 0.0, 0.35), 10)
	for k in 6:
		ring(root, 0.16, 0.26, Vector3(0, 0.7 + k * 0.32, 0), mat(Color("#D08B4C"), 0.0, 0.3))
	ring(root, 0.3, 0.55, Vector3(0, 2.85, 0), mat(Color("#B8C4CC"), 0.0, 0.25))
	ball(root, 0.24, Vector3(0, 3.05, 0), neon(Color("#E0AAFF"), 3.0))
	_coils.append(p + Vector3(0, 3.05, 0))


func _outside() -> void:
	# Storm towers out on the plain, and a storm cloud deck overhead.
	for p in [Vector3(-14.0, 0, -9.0), Vector3(14.5, 0, -6.0), Vector3(-15.0, 0, 5.0), Vector3(15.0, 0, 6.0), Vector3(2.0, 0, -15.0)]:
		var t := Node3D.new()
		t.position = p
		add_child(t)
		for k in 4:
			var leg := box(t, Vector3(0.16, 6.0, 0.16), Vector3(cos(k * PI * 0.5) * 0.7, 3.0, sin(k * PI * 0.5) * 0.7), mat(Color("#4A4E69")))
			leg.rotation = Vector3(sin(k * PI * 0.5) * 0.1, 0, -cos(k * PI * 0.5) * 0.1)
		for k in 3:
			box(t, Vector3(1.4 - k * 0.3, 0.08, 1.4 - k * 0.3), Vector3(0, 1.5 + k * 1.6, 0), mat(Color("#4A4E69")), 0.0, false)
		ball(t, 0.35, Vector3(0, 6.2, 0), neon(YELLOW, 3.0), Vector3.ONE, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 10:
		var c := ball(self, rng.randf_range(3.0, 5.0), Vector3(rng.randf_range(-22, 22), rng.randf_range(13, 16), rng.randf_range(-26, -12)),
			mat(Color("#2B2240").lightened(rng.randf() * 0.1)), Vector3(1.6, 0.6, 1.0), false)
		c.name = "Cloud"
	_bolt = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 1.0, 0.18)
	_bolt.mesh = bm
	_bolt.material_override = mat(Color("#F5E9FF"), 8.0)
	_bolt.visible = false
	add_child(_bolt)
	_flash = DirectionalLight3D.new()
	_flash.light_color = Color("#E9DDFF")
	_flash.light_energy = 0.0
	_flash.rotation = Vector3(-1.2, 0.3, 0)
	add_child(_flash)


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	particles(24, 3.0, Vector3(3, 1.5, 3), CORE + Vector3(0, 1.5, 0), Color(0.9, 0.7, 1.0, 0.8), 0.06, Vector3(0, 0.4, 0), 180.0, 2.0)


func _animate(delta: float) -> void:
	for i in _rings.size():
		_rings[i].rotation.y += delta * (1.2 + i * 0.6) * _power
		_rings[i].position.y = 1.0 + i * 0.6 + sin(_t * 2.0 + i) * 0.08
	if _plasma:
		_plasma.scale = Vector3(1.0 + sin(_t * 13.0) * 0.12, 1, 1.0 + cos(_t * 11.0) * 0.12)
	# Arcs between neighbouring coils, flickering.
	for i in _arcs.size():
		var on := _power > 0.5 and fmod(_t * (2.3 + i * 0.7) + i * 0.37, 1.0) < 0.18
		_arcs[i].visible = on
		if on:
			var a := _coils[i]
			var b := _coils[i] + Vector3(randf_range(-0.6, 0.6), randf_range(-0.9, 0.1), randf_range(-0.6, 0.6))
			_arcs[i].global_position = (a + b) * 0.5
			_arcs[i].look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
			_arcs[i].scale = Vector3(1, 1, a.distance_to(b))
	# Lightning strikes a storm tower now and then.
	_next_strike -= delta
	if _next_strike <= 0.0:
		_next_strike = randf_range(5.0, 11.0)
		var towers := [Vector3(-14.0, 6.2, -9.0), Vector3(14.5, 6.2, -6.0), Vector3(2.0, 6.2, -15.0)]
		var top: Vector3 = towers[randi() % towers.size()]
		_bolt.position = top + Vector3(0, 4.5, 0)
		_bolt.scale = Vector3(1, 9.0, 1)
		_bolt.visible = true
		_flash.light_energy = 1.2
	if _bolt.visible:
		_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 6.0)
		if _flash.light_energy <= 0.0:
			_bolt.visible = false
