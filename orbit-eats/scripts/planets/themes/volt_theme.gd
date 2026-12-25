extends PlanetTheme
## Volt Vista: a dark neon power lab. Riveted metal walls with glowing
## tubes and hazard bands, tesla coils arcing in the corners, a low humming
## reactor in the middle of the kitchen island with power cables running to
## each station, neon booth dividers, a glowing sign and storm towers
## outside struck by lightning. Every glow follows the PowerGrid: in a
## blackout the neon dies and only the red alarm and breakers light up.

const METAL := Color("#4A5174")
const METAL_DARK := Color("#2B2F45")
const STEEL := Color("#98A3C2")
const NEON := Color("#C46BFF")
const YELLOW := Color("#FFE14A")
const CORE := Vector3(0, 0, -4.4)
const TOWERS: Array[Vector3] = [Vector3(-13.6, 0, -9.5), Vector3(14.0, 0, -8.0), Vector3(3.2, 0, -14.5), Vector3(-14.6, 0, 5.0), Vector3(14.8, 0, 7.0)]
const TOWER_H := 5.4

var _neon: Array[StandardMaterial3D] = []
var _neon_energy: Array[float] = []
var _rings: Array[Node3D] = []
var _arcs: Array[MeshInstance3D] = []
var _coils: Array[Vector3] = []
var _plasma: MeshInstance3D
var _clouds: Node3D
var _bolts: Array[MeshInstance3D] = []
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
func neon(color: Color, energy: float = 1.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.7)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_neon.append(m)
	_neon_energy.append(energy)
	return m


## Glowing parts drawn as one mesh.
func _glow(prop_name: String, make: Callable, color: Color, energy: float = 1.1, pos: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := prop(prop_name, make, pos, parent, false)
	mi.material_override = neon(color, energy)
	return mi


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
	var seen := -1.0 if body.position.z > 4.0 else 1.0  # the side the camera sees
	var h := 1.3
	var panels := maxi(1, roundi(length / 2.0))
	prop("Wall", func(k: PropKit) -> void:
		k.rough = 0.45
		k.box(Vector3(length + 0.2, h, 0.34), Vector3(0, h * 0.5, 0), METAL, 0.03)
		k.box(Vector3(length + 0.26, 0.12, 0.46), Vector3(0, h, 0), METAL_DARK, 0.04)
		k.box(Vector3(length + 0.24, 0.24, 0.42), Vector3(0, 0.12, 0), Color("#1B1D2C"), 0.02)
		var stripe := _pts([-0.14, -0.09, 0.02, -0.09, 0.14, 0.09, -0.02, 0.09])
		var n := int(length / 0.36)
		for i in n:
			k.plate(stripe, 0.02, Vector3((i - (n - 1) * 0.5) * length / n, 0.12, seen * 0.212), Color("#FFC928"), 0.004, 0.0, Vector3(0, 0.0 if seen > 0.0 else PI, 0))
		for i in panels + 1:
			var x := -length * 0.5 + length * float(i) / panels
			k.box(Vector3(0.16, h + 0.04, 0.44), Vector3(x, (h + 0.04) * 0.5, 0), METAL_DARK, 0.03)
			for y: float in [0.42, 0.94]:
				k.ball(0.032, Vector3(x, y, seen * 0.222), STEEL, Vector3(1, 1, 0.5))
			if i < panels:
				var mid := x + length / panels * 0.5
				k.box(Vector3(length / panels - 0.42, 0.5, 0.37), Vector3(mid, 0.68, 0), METAL.lightened(0.09), 0.02)
				if i % 2 == 0:   # vents
					for v in 4:
						k.box(Vector3(0.7, 0.035, 0.02), Vector3(mid, 0.56 + v * 0.085, seen * 0.19), METAL_DARK, 0.006)
		# A copper pipe clipped along the top.
		k.tube(PackedVector3Array([Vector3(-length * 0.5, 1.12, seen * 0.25), Vector3(length * 0.5, 1.12, seen * 0.25)]), 0.045, Color("#D08B4C"), 0.0, -1.0, true), Vector3.ZERO, root, true, true)
	_glow("Tube", func(k: PropKit) -> void:
		k.tube(PackedVector3Array([Vector3(-length * 0.5, h + 0.09, seen * 0.08), Vector3(length * 0.5, h + 0.09, seen * 0.08)]), 0.042, Color.WHITE, 0.0, -1.0, true), NEON, 1.15, Vector3.ZERO, root)
	if panels > 1:
		_glow("Lamps", func(k: PropKit) -> void:
			for i in range(1, panels, 2):
				k.box(Vector3(0.62, 0.15, 0.05), Vector3(-length * 0.5 + length * (float(i) + 0.5) / panels, 0.7, seen * 0.2), Color.WHITE, 0.02), YELLOW, 1.0, Vector3.ZERO, root)


# --- Gate and sign ------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "LabDoors"
	airlock.add_child(root)
	prop("Frame", func(k: PropKit) -> void:
		k.rough = 0.45
		for side in [-1.0, 1.0]:
			k.box(Vector3(0.66, 2.0, 0.74), Vector3(side * 1.6, 1.0, 0), METAL, 0.09)
			k.box(Vector3(0.8, 0.3, 0.88), Vector3(side * 1.6, 0.15, 0), METAL_DARK, 0.05)
			for i in 3:
				k.plate(_pts([-0.16, -0.1, 0.02, -0.1, 0.16, 0.1, -0.02, 0.1]), 0.02, Vector3(side * 1.6 + (i - 1) * 0.24, 0.15, 0.442), Color("#FFC928"), 0.004)
			k.box(Vector3(0.36, 0.5, 0.05), Vector3(side * 1.6, 1.12, 0.37), METAL_DARK, 0.03)
			for i in 3:
				k.ball(0.045, Vector3(side * 1.6, 0.98 + 0.14 * i, 0.4), [Color("#6BE38A"), Color("#FFE14A"), Color("#FF5A6E")][i], Vector3(1, 1, 0.6), 0.7)
		k.box(Vector3(4.1, 0.6, 0.8), Vector3(0, 2.05, 0), METAL, 0.12)
		k.box(Vector3(3.1, 0.44, 0.06), Vector3(0, 2.05, 0.4), Color("#14121F"), 0.03)
		for side in [-1.0, 1.0]:   # little insulators on the corners
			for i in 3:
				k.lathe(_pts([0, 0, 0.17 - i * 0.03, 0, 0.17 - i * 0.03, 0.05, 0.07, 0.1, 0, 0.1]), Vector3(side * 1.75, 2.34 + i * 0.1, 0), Color("#F1EBDD")), Vector3.ZERO, root, false, true)
	_glow("Neon", func(k: PropKit) -> void:
		for side in [-1.0, 1.0]:
			k.ball(0.12, Vector3(side * 1.75, 2.74, 0), Color.WHITE)
		k.tube(PackedVector3Array([Vector3(-1.2, 0.3, 0.36), Vector3(-1.2, 1.68, 0.36), Vector3(1.2, 1.68, 0.36), Vector3(1.2, 0.3, 0.36)]), 0.04, Color.WHITE, 0.0, -1.0, true), NEON, 1.15, Vector3.ZERO, root)
	label(root, "OPEN 24/7", Vector3(0, 2.05, 0.44), Color("#FFF6A8"), Color("#8A35E0"), 60)
	return true


func _build_sign() -> void:
	var north := get_parent().get_node_or_null("Walls/North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "NeonSign"
	root.position = Vector3(0, 1.35, 0.0)  # above the menu boards, so it stays readable
	north.add_child(root)
	prop("Panel", func(k: PropKit) -> void:
		k.rough = 0.5
		for x in [-2.0, 2.0]:
			k.cyl(0.07, 0.07, 2.6, Vector3(x, 0.9, -0.1), STEEL)
		k.plate(PropKit.rounded(Vector2(5.7, 1.24), 0.3), 0.16, Vector3(0, 2.5, 0), METAL_DARK, 0.04)
		k.plate(PropKit.rounded(Vector2(5.4, 0.96), 0.22), 0.04, Vector3(0, 2.5, 0.075), Color("#14121F"), 0.01), Vector3.ZERO, root)
	_glow("Border", func(k: PropKit) -> void:
		var path := PackedVector3Array()
		for q in PropKit.rounded(Vector2(5.5, 1.06), 0.26, 5):
			path.append(Vector3(q.x, q.y + 2.5, 0.11))
		path.append(path[0])
		k.tube(path, 0.034, Color.WHITE, 0.0, -1.0, true), NEON, 1.2, Vector3.ZERO, root)
	_glow("Bolts", func(k: PropKit) -> void:
		var bolt := _pts([0.08, 0.36, -0.2, -0.05, -0.02, -0.05, -0.1, -0.36, 0.2, 0.08, 0.02, 0.08])
		for side in [-1.0, 1.0]:
			k.plate(bolt, 0.05, Vector3(side * 2.32, 2.5, 0.12), Color.WHITE, 0.012), YELLOW, 1.1, Vector3.ZERO, root)
	label(root, "ORBIT EATS", Vector3(0, 2.5, 0.11), Color("#FFFFFF"), Color("#A03CFF"), 112, 0.0054)


# --- Scenery ------------------------------------------------------------------

func _architecture() -> void:
	_core()
	_island()
	_booths()
	_racks()
	_coils_in_corners()
	_outside()


## A low reactor, so the stall behind it stays in view.
func _core() -> void:
	obstacle_round(1.0, 2.0, CORE)
	var root := Node3D.new()
	root.name = "Reactor"
	root.position = CORE
	add_child(root)
	prop("Base", func(k: PropKit) -> void:
		k.rough = 0.4
		k.lathe(_pts([0, 0, 1.02, 0, 1.02, 0.1, 0.93, 0.16, 0.88, 0.38, 0.72, 0.46, 0, 0.46]), Vector3.ZERO, METAL)
		k.torus(0.97, 0.04, Vector3(0, 0.13, 0), STEEL)
		k.torus(0.62, 0.06, Vector3(0, 0.46, 0), STEEL)
		for i in 8:
			var a := TAU * i / 8.0 + 0.2
			k.push(Vector3(cos(a) * 0.9, 0.27, sin(a) * 0.9), Vector3(0, PI * 0.5 - a, 0))
			k.box(Vector3(0.3, 0.15, 0.08), Vector3.ZERO, METAL_DARK, 0.025)
			k.ball(0.035, Vector3(0, 0, 0.045), YELLOW, Vector3(1, 1, 0.5), 0.8)
			k.pop()
		for i in 4:   # claws over the dome
			var a := TAU * i / 4.0 + PI * 0.25
			var out := Vector3(cos(a), 0, sin(a))
			k.tube(PackedVector3Array([out * 0.78 + Vector3(0, 0.4, 0), out * 0.76 + Vector3(0, 0.72, 0), out * 0.52 + Vector3(0, 1.02, 0), out * 0.16 + Vector3(0, 1.13, 0)]), 0.05, STEEL)
		k.lathe(_pts([0, 0, 0.2, 0, 0.17, 0.07, 0, 0.1]), Vector3(0, 1.09, 0), METAL_DARK)
		k.ball(0.6, Vector3(0, 0.5, 0), Color(0.82, 0.7, 1.0, 0.22), Vector3(1, 1.02, 1)), Vector3.ZERO, root, true, true)
	_plasma = _glow("Plasma", func(k: PropKit) -> void: k.ball(0.24, Vector3.ZERO, Color.WHITE), Color("#F3DCFF"), 1.2, Vector3(0, 0.7, 0), root)
	for i in 2:
		_rings.append(_glow("Ring", func(k: PropKit) -> void: k.torus(0.44 - i * 0.1, 0.026, Vector3.ZERO, Color.WHITE), YELLOW if i == 1 else NEON, 1.15, Vector3(0, 0.7, 0), root))
	var light := OmniLight3D.new()
	light.light_color = NEON
	light.light_energy = 1.4
	light.light_specular = 0.0
	light.omni_range = 6.0
	light.position = Vector3(0, 1.7, 0)
	root.add_child(light)
	var grid := get_parent().get_node_or_null("PowerGrid") as PowerGrid
	if grid:
		grid.power_changed.connect(func(l: float) -> void: light.light_energy = 1.4 * l)


## The raised round island under the kitchen, with cables from the core to
## each station.
func _island() -> void:
	prop("Island", func(k: PropKit) -> void:
		k.rough = 0.5
		k.lathe(_pts([3.48, 0, 3.44, 0.03, 3.36, 0.045, 0, 0.045]), Vector3.ZERO, METAL.darkened(0.12), 0.0, Vector3.ZERO, 64)
		for i in 24:
			var a := TAU * i / 24.0
			k.ball(0.035, Vector3(cos(a) * 3.1, 0.045, sin(a) * 3.1), STEEL, Vector3(1, 0.4, 1)), CORE, null, false)
	_glow("Rim", func(k: PropKit) -> void:
		k.lathe(_pts([3.33, 0.04, 3.32, 0.062, 3.24, 0.062, 3.23, 0.04]), Vector3.ZERO, Color.WHITE, 0.0, Vector3.ZERO, 64), NEON, 1.0, CORE)
	_glow("Cables", func(k: PropKit) -> void:
		for st in get_parent().get_node("Stations").get_children():
			if not (st is Node3D):
				continue
			var d := (st as Node3D).global_position - CORE
			d.y = 0.0
			if d.length() < 0.1 or d.length() > 3.5:
				continue
			var way := d.normalized()
			var side := Vector3(-way.z, 0, way.x) * 0.16
			for s in [-1.0, 1.0]:
				k.tube(PackedVector3Array([way * 0.95 + side * s, way * 1.2 + side * s * 1.5, way * (d.length() - 0.4) + side * s]) , 0.045, Color.WHITE)
	, YELLOW, 1.0, CORE + Vector3(0, 0.06, 0))


## Neon dividers between the booths along the side walls.
func _booths() -> void:
	for z in [-3.8, -0.2]:
		for side in [-1.0, 1.0]:
			var at := Vector3(side * 8.85, 0, z)
			obstacle_box(Vector3(1.9, 1.2, 0.18), at)
			prop("Divider", func(k: PropKit) -> void:
				k.rough = 0.45
				k.box(Vector3(1.9, 0.62, 0.2), Vector3(0, 0.31, 0), METAL, 0.04)
				k.box(Vector3(2.0, 0.09, 0.28), Vector3(0, 0.64, 0), METAL_DARK, 0.03)
				k.box(Vector3(1.6, 0.34, 0.22), Vector3(0, 0.32, 0), METAL.lightened(0.1), 0.02)
				for s in [-1.0, 1.0]:
					k.cyl(0.07, 0.07, 0.12, Vector3(s * 0.82, 0.72, 0), STEEL), at, null, true, true)
			_glow("Tube", func(k: PropKit) -> void:
				k.tube(PackedVector3Array([Vector3(-0.82, 0.74, 0), Vector3(-0.82, 1.0, 0), Vector3(-0.7, 1.13, 0), Vector3(0.7, 1.13, 0), Vector3(0.82, 1.0, 0), Vector3(0.82, 0.74, 0)]), 0.04, Color.WHITE), YELLOW if side > 0.0 else NEON, 1.15, at)


## Computer racks along the back wall, their lights blinking away.
func _racks() -> void:
	var spots: Array[Vector3] = [Vector3(-7.9, 0, -7.7), Vector3(-7.0, 0, -7.7), Vector3(7.0, 0, -7.7), Vector3(7.9, 0, -7.7)]
	for at in spots:
		obstacle_box(Vector3(0.84, 1.5, 0.5), at)
	prop("Racks", func(k: PropKit) -> void:
		k.rough = 0.5
		for at in spots:
			k.box(Vector3(0.82, 1.55, 0.5), at + Vector3(0, 0.78, 0), METAL_DARK.lightened(0.05), 0.05)
			for i in 5:
				k.box(Vector3(0.68, 0.2, 0.04), at + Vector3(0, 0.3 + i * 0.26, 0.25), METAL.lightened(0.05 * (i % 2)), 0.015)
			k.box(Vector3(0.5, 0.05, 0.3), at + Vector3(0, 1.57, 0), STEEL, 0.02), Vector3.ZERO, null, true, true)
	for tone in 3:
		_glow("Leds", func(k: PropKit) -> void:
			for s in spots.size():
				for i in 5:
					for j in 5:
						if (i * 7 + j * 3 + s * 5) % 3 == tone:
							k.box(Vector3(0.055, 0.055, 0.03), spots[s] + Vector3(-0.24 + j * 0.12, 0.3 + i * 0.26, 0.275), Color.WHITE, 0.01), [Color("#6BE38A"), YELLOW, NEON][tone], 1.1)


func _coils_in_corners() -> void:
	for p in [Vector3(-9.35, 0, -7.6), Vector3(9.35, 0, -7.6), Vector3(-9.35, 0, 7.55), Vector3(9.35, 0, 7.55)]:
		_coil(p)
	for i in 4:
		var a := _glow("Arc", func(k: PropKit) -> void:
			var rng := RandomNumberGenerator.new()
			rng.seed = i + 3
			var pts := PackedVector3Array()
			for j in 7:
				var out := 0.0 if j == 0 or j == 6 else 0.13
				pts.append(Vector3(rng.randf_range(-out, out), rng.randf_range(-out, out), 0.5 - j / 6.0))
			k.tube(pts, 0.03, Color.WHITE, 0.0, 0.012, true), Color("#F0DCFF"), 1.3)
		a.visible = false
		_arcs.append(a)


func _coil(p: Vector3) -> void:
	prop("Coil", func(k: PropKit) -> void:
		k.rough = 0.4
		k.lathe(_pts([0, 0, 0.48, 0, 0.48, 0.1, 0.38, 0.2, 0.34, 0.4, 0, 0.42]), Vector3.ZERO, METAL)
		k.torus(0.44, 0.03, Vector3(0, 0.12, 0), YELLOW.darkened(0.1))
		k.lathe(_pts([0, 0.4, 0.17, 0.4, 0.13, 2.7, 0, 2.7]), Vector3.ZERO, METAL_DARK)
		var wire := PackedVector3Array()
		for i in 61:
			var a := TAU * i / 10.0
			wire.append(Vector3(cos(a) * 0.2, 0.55 + i * 0.033, sin(a) * 0.2))
		k.tube(wire, 0.045, Color("#D98B4A"), 0.0, -1.0, true, 6)
		k.torus(0.36, 0.13, Vector3(0, 2.72, 0), Color("#C9D3E8"))
		k.lathe(_pts([0, 0, 0.3, 0, 0.28, 0.06, 0, 0.08]), Vector3(0, 2.68, 0), STEEL), p, null, true, true)
	_glow("Orb", func(k: PropKit) -> void: k.ball(0.19, Vector3.ZERO, Color.WHITE), Color("#E9C8FF"), 1.2, p + Vector3(0, 2.95, 0))
	_coils.append(p + Vector3(0, 2.95, 0))


func _outside() -> void:
	# Pylons out on the plain and a bank of storm clouds behind them.
	prop("Pylons", func(k: PropKit) -> void:
		k.rough = 0.5
		for at in TOWERS:
			_pylon(k, at))
	_glow("Beacons", func(k: PropKit) -> void:
		for at in TOWERS:
			k.ball(0.26, at + Vector3(0, TOWER_H + 0.42, 0), Color.WHITE), YELLOW, 1.1)
	_clouds = prop("StormClouds", func(k: PropKit) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		k.rough = 1.0
		for i in 9:
			var at := Vector3(-26.0 + i * 6.5, rng.randf_range(-1.6, 0.2), rng.randf_range(-24.0, -19.0))
			var tone := Color("#51457F").lightened(rng.randf() * 0.1)
			for j in 5:
				var s := [1.5, 2.3, 2.7, 2.0, 1.3][j] * rng.randf_range(0.9, 1.15) as float
				k.ball(s, at + Vector3((j - 2) * 1.9, s * 0.35, rng.randf_range(-0.6, 0.6)), tone.lightened(0.04 * (j % 3)), Vector3(1.1, 0.85, 1.0)), Vector3.ZERO, null, false)
	for i in 2:
		var bolt := prop("Lightning", func(k: PropKit) -> void: k.plate(_zigzag(i), 0.05, Vector3.ZERO, Color.WHITE, 0.01), Vector3.ZERO, null, false)
		bolt.material_override = mat(Color("#F5E9FF"), 1.5)
		bolt.visible = false
		_bolts.append(bolt)
	_flash = DirectionalLight3D.new()
	_flash.light_color = Color("#E9DDFF")
	_flash.light_energy = 0.0
	_flash.light_specular = 0.0
	_flash.rotation = Vector3(-1.2, 0.3, 0)
	add_child(_flash)


## A lightning bolt standing on its tip, nine metres tall.
static func _zigzag(seed_: int) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 9
	var left := PackedVector2Array([Vector2.ZERO])
	var right := PackedVector2Array()
	for i in range(1, 9):
		var x := rng.randf_range(0.25, 0.75) * (1.0 if i % 2 == 0 else -1.0)
		var w := 0.05 + i * 0.022
		left.append(Vector2(x - w, i * 1.12))
		right.insert(0, Vector2(x + w, i * 1.12 + 0.1))
	left.append_array(right)
	return left


func _pylon(k: PropKit, at: Vector3) -> void:
	k.push(at)
	var iron := Color("#7480A6")
	var corners: Array[Vector3] = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	for c in 4:
		var foot := corners[c] * 0.8
		var top := corners[c] * 0.18 + Vector3(0, TOWER_H, 0)
		var foot2 := corners[(c + 1) % 4] * 0.8
		var top2 := corners[(c + 1) % 4] * 0.18 + Vector3(0, TOWER_H, 0)
		k.tube(PackedVector3Array([foot, top]), 0.075, iron, 0.0, 0.055, true, 6)
		k.box(Vector3(0.34, 0.2, 0.34), foot + Vector3(0, 0.1, 0), METAL, 0.04)
		for i in 4:   # cross-braces, up one side of each face
			var f0 := i / 4.0
			var f1 := (i + 1) / 4.0
			k.tube(PackedVector3Array([foot.lerp(top, f0), foot2.lerp(top2, f1)]), 0.032, iron.darkened(0.12), 0.0, -1.0, true, 5)
			k.tube(PackedVector3Array([foot.lerp(top, f1), foot2.lerp(top2, f1)]), 0.036, iron, 0.0, -1.0, true, 5)
	for i in 3:
		k.lathe(_pts([0, 0, 0.27 - i * 0.05, 0, 0.27 - i * 0.05, 0.06, 0.1, 0.12, 0, 0.12]), Vector3(0, TOWER_H - 0.04 + i * 0.12, 0), Color("#F1EBDD"))
	for s in [-1.0, 1.0]:   # arms for the wires
		k.tube(PackedVector3Array([Vector3(0, TOWER_H - 0.9, 0), Vector3(s * 1.2, TOWER_H - 1.0, 0)]), 0.05, iron, 0.0, 0.035, true, 6)
		k.lathe(_pts([0, 0, 0.09, 0, 0.09, 0.05, 0.05, 0.1, 0.09, 0.14, 0.09, 0.19, 0, 0.2]), Vector3(s * 1.18, TOWER_H - 1.22, 0), Color("#F1EBDD"))
	k.pop()


# --- Ambience -----------------------------------------------------------------

func _fx() -> void:
	particles(18, 3.0, Vector3(2.6, 0.5, 2.6), CORE + Vector3(0, 0.6, 0), Color(0.9, 0.7, 1.0, 0.9), 0.09, Vector3(0, 0.4, 0), 40.0, 1.5)


func _animate(delta: float) -> void:
	for i in _rings.size():
		_rings[i].rotation = Vector3(sin(_t * 0.9 + i * 2.0) * 0.7 + i * 0.8, 0, _t * (1.4 + i * 0.7))
	if _plasma:
		_plasma.scale = Vector3.ONE * (1.0 + sin(_t * 5.0) * 0.07)
	if _clouds:
		_clouds.position.x = sin(_t * 0.05) * 2.5
	# Little arcs crackling off each coil.
	for i in _arcs.size():
		var beat := _t * (0.9 + i * 0.13) + i * 0.37
		var on := _power > 0.5 and fmod(beat, 1.0) < 0.16
		if on and not _arcs[i].visible:
			var a := _coils[i]
			var inward := Vector3(-signf(a.x), 0, -signf(a.z))
			var b := a + Vector3(inward.x * randf_range(0.3, 1.1), randf_range(-0.9, 0.35), inward.z * randf_range(0.2, 0.9))
			_arcs[i].global_position = (a + b) * 0.5
			_arcs[i].look_at(b)
			_arcs[i].scale = Vector3(1, 1, a.distance_to(b))
		_arcs[i].visible = on
	# Lightning strikes a pylon now and then.
	_next_strike -= delta
	if _next_strike <= 0.0:
		_next_strike = randf_range(6.0, 12.0)
		var bolt := _bolts[randi() % _bolts.size()]
		bolt.position = TOWERS[randi() % 3] + Vector3(0, TOWER_H + 0.6, 0)
		bolt.visible = true
		_flash.light_energy = 0.8
	if _flash.light_energy > 0.0:
		_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 2.6)
		if _flash.light_energy <= 0.0:
			for b in _bolts:
				b.visible = false
