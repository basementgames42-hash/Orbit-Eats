extends EventTheme
## Starlight Drive-In (weekend event diner): a retro open-air movie lot at
## night. A giant glowing screen behind the north fence, a snack bar along
## the east side, the ticket booth (the counter) out west by the gate, and
## tables beside parked convertibles with speaker posts. White picket fence
## with string lights, a "DRIVE-IN" marquee arch at the gate, and the
## projection booth (the Prize Booth) aiming its beam at the screen.

const CARS := [Vector3(-4.8, 0, -5.0), Vector3(0.6, 0, -5.0), Vector3(-4.8, 0, -0.8), Vector3(0.6, 0, -0.8)]
const CAR_COLORS := [Color("#FF5D8F"), Color("#2EC4B6"), Color("#FFC93C"), Color("#8ECAE6")]
const NEON_PINK := Color("#FF5D8F")
const NEON_TEAL := Color("#3DDCCB")

var _screen_mat: ShaderMaterial
var _bulbs: Array[MeshInstance3D] = []
var _beam: MeshInstance3D

const SCREEN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.25;
	// A soft cartoon space movie: drifting planets on a starry gradient.
	vec3 sky = mix(vec3(0.10, 0.06, 0.30), vec3(0.55, 0.25, 0.75), uv.y);
	float stars = step(0.995, fract(sin(dot(floor(uv * vec2(160.0, 70.0)), vec2(12.9898, 78.233))) * 43758.5453));
	vec2 p1 = vec2(fract(0.2 + t * 0.3), 0.55 + 0.1 * sin(t * 2.0));
	float planet = smoothstep(0.13, 0.12, length((uv - p1) * vec2(2.2, 1.0)));
	vec2 p2 = vec2(fract(0.75 - t * 0.2), 0.3);
	float moon = smoothstep(0.07, 0.065, length((uv - p2) * vec2(2.2, 1.0)));
	vec3 col = sky + stars;
	col = mix(col, vec3(1.0, 0.55, 0.35), planet);
	col = mix(col, vec3(0.95, 0.95, 1.0), moon);
	// Flicker of the projector.
	col *= 0.92 + 0.08 * sin(TIME * 37.0);
	ALBEDO = col;
	EMISSION = col * 0.6;
}
"""


func _floor_mode() -> int:
	return 4


func _floor_colors() -> Array[Color]:
	return [Color("#2B2D42"), Color("#3A3D57"), Color("#F1FAEE"), Color.WHITE]


# --- Fence ---------------------------------------------------------------------

func _dress_wall(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var root := wall_frame(body, size, centre)
	var length: float = wall_axis(size)[0]
	var n := maxi(2, int(length / 0.36))
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		box(root, Vector3(0.16, 1.0, 0.06), Vector3(x, 0.5, 0), mat(Color("#F1FAEE")), 0.0, false)
		box(root, Vector3(0.11, 0.11, 0.06), Vector3(x, 1.0, 0), mat(Color("#F1FAEE")), PI * 0.25, false).rotation = Vector3(0, 0, PI * 0.25)
	for y in [0.3, 0.75]:
		box(root, Vector3(length, 0.08, 0.05), Vector3(0, y, -0.05), mat(Color("#DDE3EA")), 0.0, false)
	# String lights between taller posts.
	var posts := maxi(1, roundi(length / 3.0))
	for i in posts + 1:
		var x := -length * 0.5 + length * float(i) / posts
		cyl(root, 0.05, 0.06, 2.3, Vector3(x, 1.15, 0.05), mat(Color("#4A4E69")), 8, false)
	for i in posts:
		var x0 := -length * 0.5 + length * float(i) / posts
		var x1 := -length * 0.5 + length * float(i + 1) / posts
		for k in 6:
			var f := (k + 0.5) / 6.0
			var sag := sin(f * PI) * 0.35
			var b := ball(root, 0.06, Vector3(lerpf(x0, x1, f), 2.25 - sag, 0.08), mat([Color("#FFF3B0"), NEON_PINK, NEON_TEAL][(i + k) % 3], 2.0), Vector3.ONE, false)
			_bulbs.append(b)


# --- Gate and sign ---------------------------------------------------------------

func _build_gate(airlock: Node3D) -> bool:
	var root := Node3D.new()
	root.name = "MarqueeArch"
	airlock.add_child(root)
	for x in [-1.6, 1.6]:
		box(root, Vector3(0.35, 3.0, 0.35), Vector3(x, 1.5, 0), mat(Color("#E63946")))
		ball(root, 0.22, Vector3(x, 3.15, 0), mat(Color("#FFC93C"), 1.5))
	box(root, Vector3(3.9, 0.8, 0.3), Vector3(0, 3.1, 0), mat(Color("#2B2D42")))
	label(root, "DRIVE-IN", Vector3(0, 3.1, 0.17), Color("#FFF3B0"), Color("#E63946"), 110, 0.0055)
	marquee(root, Vector3(-1.85, 3.55, 0.17), Vector3(1.85, 3.55, 0.17), 14, Color("#FFC93C"))
	marquee(root, Vector3(-1.85, 2.65, 0.17), Vector3(1.85, 2.65, 0.17), 14, Color("#FFC93C"))
	no_shadows(root)
	return true


func _build_sign() -> void:
	# A googie star sign over the snack bar corner.
	var root := Node3D.new()
	root.name = "GoogieSign"
	root.position = Vector3(-6.5, 0, -7.7)
	add_child(root)
	cyl(root, 0.1, 0.12, 3.2, Vector3(0, 1.6, 0), mat(Color("#4A4E69")), 8)
	var board := box(root, Vector3(4.2, 1.0, 0.18), Vector3(0, 3.0, 0), mat(Color("#2EC4B6")))
	board.rotation.z = 0.06
	label(root, "STARLIGHT", Vector3(0, 3.05, 0.11), Color("#FFF3B0"), Color("#1B263B"), 96, 0.0055).rotation.z = 0.06
	var star := Node3D.new()
	star.position = Vector3(2.3, 3.7, 0)
	root.add_child(star)
	for k in 4:
		var spike := box(star, Vector3(0.12, 0.9, 0.08), Vector3.ZERO, mat(Color("#FFC93C"), 2.0), 0.0, false)
		spike.rotation.z = PI * 0.25 * k
	no_shadows(root)


# --- Scenery ---------------------------------------------------------------------

func _architecture() -> void:
	_screen()
	_cars()
	_snack_bar()
	_projection_booth()
	_outside()


func _screen() -> void:
	var root := Node3D.new()
	root.name = "MovieScreen"
	root.position = Vector3(1.5, 0, -14.5)
	add_child(root)
	for x in [-6.2, -2.0, 2.0, 6.2]:
		box(root, Vector3(0.3, 4.0, 0.3), Vector3(x, 2.0, -0.3), mat(Color("#4A4E69")))
		box(root, Vector3(0.18, 3.0, 0.18), Vector3(x, 1.4, -1.4), mat(Color("#4A4E69")), 0.0).rotation.x = 0.5
	box(root, Vector3(13.4, 6.4, 0.3), Vector3(0, 6.6, -0.2), mat(Color("#1B1D2E")))
	var scr := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(12.6, 5.8)
	scr.mesh = qm
	_screen_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SCREEN_SHADER
	_screen_mat.shader = sh
	scr.material_override = _screen_mat
	scr.position = Vector3(0, 6.6, 0.0)
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(scr)
	label(root, "NOW SHOWING: ATTACK OF THE 50 FT PANCAKE", Vector3(0, 3.0, 0.2), Color("#FFF3B0"), Color("#1B263B"), 72, 0.006)
	var glow := OmniLight3D.new()
	glow.light_color = Color("#B79CFF")
	glow.light_energy = 1.6
	glow.omni_range = 16.0
	glow.position = Vector3(0, 6.0, 4.0)
	root.add_child(glow)


## Parked convertibles beside the tables, each with a speaker post.
func _cars() -> void:
	for i in CARS.size():
		var p: Vector3 = CARS[i]
		obstacle_box(Vector3(1.3, 1.0, 2.5), p)
		var car := Node3D.new()
		car.name = "Car%d" % i
		car.position = p
		add_child(car)
		var c: Color = CAR_COLORS[i]
		box(car, Vector3(1.25, 0.45, 2.4), Vector3(0, 0.42, 0), mat(c, 0.0, 0.35))
		box(car, Vector3(1.15, 0.25, 0.9), Vector3(0, 0.75, -0.75), mat(c.lightened(0.1), 0.0, 0.35))
		box(car, Vector3(1.05, 0.35, 0.05), Vector3(0, 0.95, -0.25), mat(Color("#BDE0FE"), 0.3, 0.1)).rotation.x = -0.4
		box(car, Vector3(1.0, 0.2, 0.9), Vector3(0, 0.7, 0.45), mat(Color("#F1FAEE")))
		# Tail fins and chrome.
		for x in [-0.55, 0.55]:
			box(car, Vector3(0.08, 0.3, 0.7), Vector3(x, 0.78, 0.9), mat(c.darkened(0.1)))
			ball(car, 0.1, Vector3(x * 0.8, 0.5, -1.22), mat(Color("#FFF3B0"), 2.0), Vector3(1, 1, 0.4), false)
			ball(car, 0.07, Vector3(x * 0.8, 0.5, 1.22), mat(Color("#FF3B3B"), 2.0), Vector3(1, 1, 0.4), false)
			for z in [-0.75, 0.75]:
				cyl(car, 0.22, 0.22, 0.16, Vector3(x * 1.05, 0.22, z), mat(Color("#1B1D2E")), 12).rotation.z = PI * 0.5
		box(car, Vector3(1.3, 0.08, 0.1), Vector3(0, 0.3, -1.22), mat(Color("#DDE3EA"), 0.0, 0.2))
		# Speaker post by the driver's door.
		var sp := Node3D.new()
		sp.position = p + Vector3(-0.95, 0, -0.3)
		add_child(sp)
		cyl(sp, 0.04, 0.05, 1.1, Vector3(0, 0.55, 0), mat(Color("#4A4E69")), 8)
		box(sp, Vector3(0.22, 0.3, 0.14), Vector3(0, 1.15, 0), mat(Color("#8D99AE")))
		ball(sp, 0.05, Vector3(0.0, 1.3, 0.0), mat(Color("#FF5D8F"), 2.0), Vector3.ONE, false)
		no_shadows(sp)


## Neon-trimmed snack bar canopy over the east stations.
func _snack_bar() -> void:
	var root := Node3D.new()
	root.name = "SnackBar"
	add_child(root)
	box(root, Vector3(0.7, 3.0, 10.6), Vector3(10.05, 1.5, -1.6), mat(Color("#F1FAEE")))
	box(root, Vector3(0.9, 0.14, 10.6), Vector3(9.85, 3.05, -1.6), mat(Color("#E63946")))
	box(root, Vector3(0.08, 0.1, 10.6), Vector3(9.4, 2.98, -1.6), mat(NEON_TEAL, 3.0), 0.0, false)
	var sign := label(root, "SNACKS", Vector3(9.35, 3.5, -1.6), Color("#FFF3B0"), Color("#E63946"), 110, 0.006)
	sign.rotation.y = -PI * 0.5
	# Giant popcorn box on the roof.
	var pop := Node3D.new()
	pop.position = Vector3(9.4, 2.9, 4.6)
	root.add_child(pop)
	cyl(pop, 0.55, 0.4, 1.0, Vector3(0, 0.5, 0), mat(Color("#F1FAEE")), 12)
	for k in 6:
		box(pop, Vector3(0.12, 1.0, 0.02), Vector3(cos(TAU * k / 6.0) * 0.48, 0.5, sin(TAU * k / 6.0) * 0.48), mat(Color("#E63946")), -TAU * k / 6.0 + PI * 0.5)
	for k in 9:
		ball(pop, 0.2, Vector3(randf_range(-0.35, 0.35), 1.05 + randf() * 0.2, randf_range(-0.35, 0.35)), mat(Color("#FFF3B0"), 0.3))
	no_shadows(root)


func _projection_booth() -> void:
	prize_booth(Vector3(4.2, 0, -6.9), 0.0, Vector3(2.4, 2.2, 1.4), Vector3(0, 1.45, 0.1), func(b: Node3D) -> void:
		box(b, Vector3(2.4, 1.2, 1.4), Vector3(0, 0.6, 0), mat(Color("#2B2D42")))
		box(b, Vector3(2.6, 0.1, 1.6), Vector3(0, 1.22, 0), mat(Color("#FFC93C"), 0.3))
		box(b, Vector3(2.4, 0.9, 0.12), Vector3(0, 2.3, -0.65), mat(Color("#2B2D42")))
		box(b, Vector3(2.6, 0.14, 1.6), Vector3(0, 2.8, 0), mat(Color("#E63946")))
		label(b, "PRIZES", Vector3(0, 3.15, 0.7), Color("#FFF3B0"), Color("#7A1E2C"), 80, 0.006)
		marquee(b, Vector3(-1.1, 1.3, 0.72), Vector3(1.1, 1.3, 0.72), 9, Color("#FFC93C"))
		# Projector on the roof, beam to the screen.
		cyl(b, 0.25, 0.25, 0.6, Vector3(0.7, 3.15, 0), mat(Color("#8D99AE")), 12).rotation.x = PI * 0.5
		_beam = cyl(b, 0.05, 1.8, 7.0, Vector3(0.7, 4.6, -3.8), mat(Color(0.9, 0.85, 1.0, 1.0), 0.6), 16, false)
		_beam.rotation.x = -PI * 0.5 + 0.38
		var bm := StandardMaterial3D.new()
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color(0.85, 0.8, 1.0, 0.12)
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_beam.material_override = bm)


func _outside() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# Parked cars outside the fence, and desert palms against the night.
	for i in 6:
		var p := Vector3(-14.0 + i * 5.4, 0, 11.5 + rng.randf_range(-0.5, 0.5))
		if absf(p.x) < 2.5:
			continue
		var car := Node3D.new()
		car.position = p
		car.rotation.y = rng.randf_range(-0.2, 0.2)
		add_child(car)
		var c: Color = CAR_COLORS[i % 4].darkened(0.2)
		box(car, Vector3(1.25, 0.45, 2.4), Vector3(0, 0.42, 0), mat(c))
		box(car, Vector3(1.1, 0.3, 1.0), Vector3(0, 0.8, 0.1), mat(c.lightened(0.1)))
	for p in [Vector3(-13.5, 0, -6.0), Vector3(14.0, 0, -9.0), Vector3(-15.0, 0, 3.0), Vector3(15.5, 0, 4.0)]:
		var palm := Node3D.new()
		palm.position = p
		add_child(palm)
		cyl(palm, 0.14, 0.24, 4.6, Vector3(0, 2.3, 0), mat(Color("#6C584C")), 8)
		for k in 7:
			var leaf := box(palm, Vector3(0.35, 0.05, 1.9), Vector3(0, 4.6, 0.85), mat(Color("#2D6A4F")), 0.0, false)
			var h := Node3D.new()
			h.position.y = 0
			palm.add_child(h)
			h.rotation.y = TAU * k / 7.0
			leaf.reparent(h)
			leaf.rotation.x = 0.45


func _fx() -> void:
	particles(18, 6.0, Vector3(10, 1.5, 8), Vector3(0, 1.6, 0), Color(1.0, 0.95, 0.6, 1.0), 0.05, Vector3(0.05, 0.08, 0.0), 180.0, 3.0)


func _event_animate(_delta: float) -> void:
	for i in _bulbs.size():
		var on := int(_t * 1.5 + i * 0.37) % 3 != 0
		_bulbs[i].visible = on or i % 2 == 0
	if _beam:
		(_beam.material_override as StandardMaterial3D).albedo_color.a = 0.1 + 0.03 * sin(_t * 23.0)
