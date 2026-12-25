class_name GlassWalls
extends Node3D
## Dresses the diner's boundary walls (Moon, Ice, Magma Market and Comet
## Carnival): each wall's flat translucent slab is swapped for a railing with
## a soft base, round posts, a rail on top and glass panes in between; the
## doorway gets a low gate and the back wall the diner's sign. STYLES gives
## every planet its own colours and trimmings (snow and icicles, basalt...).
## Collision is untouched (it lives on the walls' StaticBody3Ds).

const GLASS_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.66, 0.85, 0.86, 1.0);
uniform float length_m = 10.0;
void fragment() {
	// Brighter towards the frame, clearer in the middle.
	float v = UV.y;
	float edge = smoothstep(0.35, 0.0, v) + smoothstep(0.65, 1.0, v);
	// A diagonal sheen sliding slowly along the pane.
	float x = UV.x * length_m;
	float at = abs(fract((x - v * 0.8) * 0.18 - mod(TIME, 100.0) * 0.04) - 0.5);
	float band = smoothstep(0.44, 0.47, at) + smoothstep(0.36, 0.38, at) * smoothstep(0.42, 0.4, at);
	ALBEDO = tint.rgb + vec3(0.25) * band + vec3(0.15) * edge;
	ALPHA = clamp(0.16 + edge * 0.18 + band * 0.2, 0.0, 0.7);
}
"""

const STYLES := {
	"moon": {"base": "#E9EDF5", "band": "#E84855", "post": "#CDD5E2", "cap": "#FFD15C", "board": "#2A2547", "gate": "#F2F4FA", "lamp": "#5FE3D2"},
	"ice": {"base": "#D3E8F7", "band": "#4FB3E6", "post": "#BFDCF0", "cap": "#FFFFFF", "board": "#1F3C6B", "gate": "#DDEFFB", "lamp": "#7FE3FF", "snow": true},
	"gas": {"base": "#EBDDF0", "band": "#8E63C9", "post": "#FFD15C", "cap": "#FFD15C", "board": "#43266B", "gate": "#E9DAF0", "lamp": "#FFD15C", "cloud": true},
	"lava": {"base": "#6E5663", "band": "#FF8A3D", "post": "#C99A6B", "cap": "#FFC46B", "board": "#33202B", "gate": "#7C616E", "lamp": "#FFB347", "rock": true},
	"carnival": {"base": "#FFF3E0", "band": "#FF5D8F", "post": "#FFD15C", "cap": "#5CC8E8", "board": "#3A1F5C", "gate": "#FFF3E0", "lamp": "#FFD15C"},
}

@export var glass_tint: Color = Color(0.66, 0.85, 0.86, 1.0)
@export var height: float = 1.12
@export var post_spacing: float = 1.7

var _style: Dictionary = {}


func _ready() -> void:
	PlanetGround.apply(get_parent())  # the planet surface around the diner
	_style = STYLES.get(BalanceDB.current_planet_id, STYLES["moon"])
	for body in get_children():
		var mesh_node := body.get_node_or_null("Mesh") as MeshInstance3D
		if mesh_node == null or not (mesh_node.mesh is BoxMesh):
			continue
		var size: Vector3 = (mesh_node.mesh as BoxMesh).size
		mesh_node.visible = false
		_dress(body as Node3D, size, mesh_node.position)
	_hang_sign()
	_build_gate()


func _color(key: String) -> Color:
	return Color(str(_style[key]))


# --- Railing -------------------------------------------------------------------

func _dress(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var root := Node3D.new()
	root.name = "Glass"
	root.position = Vector3(centre.x, 0, centre.z)
	if not along_x:
		root.rotation.y = PI * 0.5
	body.add_child(root)
	var snow: bool = _style.get("snow", false)
	var rock: bool = _style.get("rock", false)
	var north := body.name == "North"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(body.name)
	var k := PropKit.new()
	k.rough = 0.9 if rock else 0.45
	# The base, with a coloured band.
	k.box(Vector3(length + 0.12, 0.26, 0.5), Vector3(0, 0.13, 0), _color("base"), 0.07)
	k.box(Vector3(length + 0.15, 0.09, 0.54), Vector3(0, 0.12, 0), _color("band"), 0.03)
	# Posts with round caps, ends included, and a rail joining them.
	var count := maxi(1, roundi(length / post_spacing))
	for i in count + 1:
		var x := -length * 0.5 + length * float(i) / count
		k.lathe(PackedVector2Array([Vector2(0, 0.2), Vector2(0.12, 0.2), Vector2(0.12, 0.3), Vector2(0.075, 0.36), Vector2(0.07, height), Vector2(0, height)]), Vector3(x, 0, 0), _color("post"))
		k.ball(0.105, Vector3(x, height + 0.05, 0), _color("cap"))
		if snow:
			k.ball(0.13, Vector3(x, height + 0.12, 0), Color.WHITE, Vector3(1, 0.62, 1))
	k.tube(PackedVector3Array([Vector3(-length * 0.5, height - 0.02, 0), Vector3(length * 0.5, height - 0.02, 0)]), 0.05, _color("post"), 0.0, -1.0, true)
	if snow:
		_snow(k, length, rng, north)
	if rock:   # rubble piled along the foot
		for i in int(length * 1.3):
			k.rock(rng.randf_range(0.12, 0.24), Vector3(rng.randf_range(-0.5, 0.5) * length, 0.04, 0.3 * (1 if i % 2 else -1)), _color("base").darkened(rng.randf_range(0.1, 0.3)), Vector3(1.2, 0.8, 1), i, i)
	k.commit(root, "Railing", false, true)
	# One glass pane along the whole wall.
	var pane := MeshInstance3D.new()
	pane.name = "Pane"
	var qm := QuadMesh.new()
	qm.size = Vector2(length, height - 0.3)
	pane.mesh = qm
	pane.position = Vector3(0, 0.26 + (height - 0.3) * 0.5, 0)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = GLASS_SHADER
	mat.set_shader_parameter("tint", glass_tint)
	mat.set_shader_parameter("length_m", length)
	pane.material_override = mat
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)


## Snow lying on the base and the rail, with icicles on the back wall.
func _snow(k: PropKit, length: float, rng: RandomNumberGenerator, icicles: bool) -> void:
	k.rough = 0.95
	var n := roundi(length / 0.8)
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * length / n
		k.ball(0.34, Vector3(x + rng.randf_range(-0.15, 0.15), 0.27, rng.randf_range(-0.05, 0.05)), Color("#F7FBFF"), Vector3(1.5, rng.randf_range(0.2, 0.42), 0.72))
	for i in roundi(length / 1.7):
		var x := rng.randf_range(-0.47, 0.47) * length
		k.ball(0.1, Vector3(x, height + 0.03, 0), Color.WHITE, Vector3(rng.randf_range(2.0, 4.0), 0.55, 0.95))
	if icicles:
		k.rough = 0.2
		for i in roundi(length / 0.34):
			var x := -length * 0.5 + (i + rng.randf()) * 0.34
			if absf(x) < length * 0.5:
				var h := rng.randf_range(0.12, 0.36)
				k.lathe(PackedVector2Array([Vector2(0, -h), Vector2(0.018, -h * 0.55), Vector2(0.038, 0), Vector2(0, 0.01)]), Vector3(x, height - 0.05, 0.02), Color("#CDEBFF"), 0.1, Vector3.ZERO, 7)


# --- Sign ----------------------------------------------------------------------

## The diner's sign on posts above the back (north) wall, facing the room:
## the planet's "sign_text" (default ORBIT EATS) on a dark board framed by a
## glowing tube in the planet's "sign_color".
func _hang_sign() -> void:
	var north := get_node_or_null("North") as Node3D
	if north == null:
		return
	var root := Node3D.new()
	root.name = "NeonSign"
	root.position = Vector3(0, float(BalanceDB.get_planet_value("sign_height", 2.3)), 0)
	north.add_child(root)
	var w := sign_board(root, _style)
	var k := PropKit.new()
	k.rough = 0.4
	for s in [-1.0, 1.0]:
		k.tube(PackedVector3Array([Vector3(s * w * 0.38, 0.2 - root.position.y, -0.14), Vector3(s * w * 0.38, 0.1, -0.14)]), 0.08, _color("post"), 0.0, -1.0, true)
	k.commit(root, "Posts", false, false)


## The sign itself, centred on `root` and facing +z. Returns its width.
static func sign_board(root: Node3D, style: Dictionary) -> float:
	var text := str(BalanceDB.get_planet_value("sign_text", "ORBIT EATS"))
	var neon := Color(str(BalanceDB.get_planet_value("sign_color", "#FF5D8F")))
	var w := 0.75 + 0.42 * text.length()
	var h := 1.08
	var k := PropKit.new()
	k.rough = 0.4
	k.plate(PropKit.rounded(Vector2(w, h), 0.3), 0.16, Vector3.ZERO, Color(str(style["base"])), 0.05)
	k.plate(PropKit.rounded(Vector2(w - 0.2, h - 0.2), 0.22), 0.06, Vector3(0, 0, 0.075), Color(str(style["board"])), 0.02)
	k.push(Vector3(0, 0, 0.115), Vector3(PI * 0.5, 0, 0))
	k.tube(PropKit.loop(Vector2(w - 0.32, h - 0.32), 0.18), 0.03, neon.lightened(0.15), 1.0)
	k.pop()
	_trim_sign(k, w, h)
	k.commit(root, "Board", false, false)
	var label := Label3D.new()
	label.text = text
	label.font = Fonts.heavy
	label.font_size = 108
	label.pixel_size = 0.0055
	label.outline_size = 24
	label.modulate = Color("#FFF8EC")
	label.outline_modulate = neon.darkened(0.25)
	label.position = Vector3(0, 0, 0.13)
	label.double_sided = false
	root.add_child(label)
	return w


## Little extras round the board, one set per planet.
static func _trim_sign(k: PropKit, w: float, h: float) -> void:
	var gold := Color("#FFD15C")
	match BalanceDB.current_planet_id:
		"ice":
			k.rough = 0.95
			for i in 9:   # snow lying on top
				k.ball(0.2, Vector3((i - 4) * w * 0.112, h * 0.5 + 0.02, 0), Color.WHITE, Vector3(1.7, 0.5 + 0.22 * ((i * 5) % 3), 0.75))
			k.rough = 0.3
			for s in [-1.0, 1.0]:   # snowflakes
				for a in 3:
					k.box(Vector3(0.6, 0.07, 0.07), Vector3(s * w * 0.5, 0.36, 0.1), Color("#BFEAFF"), 0.03, 0.3, Vector3(0, 0, PI * a / 3.0))
		"lava":
			for s in [-1.0, 1.0]:   # flames
				k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(0.2, 0.08), Vector2(0.24, 0.26), Vector2(0.14, 0.52), Vector2(0, 0.86)]), Vector3(s * w * 0.5, 0.2, 0.04), Color("#FF7A2E"), 0.55)
				k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(0.12, 0.05), Vector2(0.14, 0.17), Vector2(0.07, 0.34), Vector2(0, 0.52)]), Vector3(s * w * 0.5, 0.22, 0.17), Color("#FFD35C"), 0.75)
		"gas":
			k.rough = 0.95
			for s in [-1.0, 1.0]:   # little clouds tucked round the corners
				for i in 4:
					k.ball([0.26, 0.2, 0.17, 0.2][i], Vector3(s * (w * 0.5 - [0.02, 0.34, -0.24, 0.16][i]), -h * 0.5 + [0.1, 0.0, 0.02, -0.08][i], 0.12), Color("#FFF6FD"), Vector3(1.15, 0.9, 0.8))
			k.rough = 0.4
			k.plate(PropKit.star(5, 0.2, 0.095), 0.09, Vector3(0, h * 0.5 + 0.1, 0.04), gold, 0.03, 0.4)
		_:
			# A rocket on one corner, a star and a ringed planet on the other.
			k.push(Vector3(-w * 0.5 - 0.02, h * 0.42, 0.08), Vector3(0, 0, 0.5))
			k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(0.11, 0), Vector2(0.17, 0.2), Vector2(0.14, 0.46), Vector2(0, 0.52)]), Vector3(0, -0.2, 0), Color("#FFF8EC"))
			k.lathe(PackedVector2Array([Vector2(0, 0.24), Vector2(0.145, 0.24), Vector2(0.1, 0.4), Vector2(0, 0.56)]), Vector3.ZERO, Color("#E84855"))
			k.ball(0.06, Vector3(0, 0.08, 0.15), Color("#7FD8FF"), Vector3(1, 1, 0.6), 0.3)
			for s in [-1.0, 1.0]:
				k.plate(PackedVector2Array([Vector2(0, 0.12), Vector2(0, -0.14), Vector2(s * 0.16, -0.24), Vector2(s * 0.15, -0.06)]), 0.05, Vector3(s * 0.12, -0.04, 0), Color("#E84855"), 0.015)
			k.lathe(PackedVector2Array([Vector2(0, -0.52), Vector2(0.07, -0.34), Vector2(0.08, -0.22), Vector2(0, -0.2)]), Vector3.ZERO, gold, 0.8)
			k.pop()
			k.ball(0.24, Vector3(w * 0.5, h * 0.42, 0.05), Color("#FF9F6E"))
			k.torus(0.37, 0.04, Vector3(w * 0.5, h * 0.42, 0.05), gold, 0.15, Vector3(0.45, 0, -0.35), Vector3(1, 0.4, 1))
			k.plate(PropKit.star(5, 0.17, 0.08), 0.08, Vector3(w * 0.5 - 0.6, h * 0.5 + 0.12, 0.02), gold, 0.03, 0.3, Vector3(0, 0, 0.2))


# --- Gate ----------------------------------------------------------------------

## A low, rounded airlock in the doorway (low, so the queue behind it shows).
func _build_gate() -> void:
	var airlock := get_node_or_null("../Airlock") as Node3D
	if airlock == null:
		return
	var old := airlock.get_node_or_null("Model") as Node3D
	if old == null or not old.visible:
		return
	old.visible = false
	var root := Node3D.new()
	root.name = "Gate"
	airlock.add_child(root)
	gate(root, _style)


## The gate, standing on `root` with its sign facing +z.
static func gate(root: Node3D, style: Dictionary) -> void:
	var k := PropKit.new()
	var body := Color(str(style["gate"]))
	var band := Color(str(style["band"]))
	var lamp := Color(str(style["lamp"]))
	var post := Color(str(style["post"]))
	var board := Color(str(style["board"]))
	k.rough = 0.85 if style.get("rock", false) else 0.45
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.78, 0.2, 0.86), Vector3(s * 1.62, 0.1, 0), body.darkened(0.25), 0.06)
		k.box(Vector3(0.58, 1.6, 0.66), Vector3(s * 1.62, 0.92, 0), body, 0.13)
		k.box(Vector3(0.61, 0.15, 0.69), Vector3(s * 1.62, 0.5, 0), band, 0.05)
		# A round window with a light behind it.
		k.plate(PropKit.circle(0.17), 0.06, Vector3(s * 1.62, 1.08, 0.33), post, 0.02)
		k.plate(PropKit.circle(0.115), 0.04, Vector3(s * 1.62, 1.08, 0.36), lamp, 0.015, 0.7)
		# The sliding door, tucked away.
		k.box(Vector3(0.22, 1.3, 0.16), Vector3(s * 1.28, 0.78, 0), body.darkened(0.12), 0.04)
		k.box(Vector3(0.05, 1.3, 0.18), Vector3(s * 1.165, 0.78, 0), band, 0.02)
	k.box(Vector3(4.0, 0.5, 0.78), Vector3(0, 1.8, 0), body, 0.19)
	k.box(Vector3(4.03, 0.1, 0.81), Vector3(0, 1.62, 0), band, 0.035)
	k.plate(PropKit.rounded(Vector2(1.5, 0.4), 0.17), 0.08, Vector3(0, 1.83, 0.39), board, 0.025)
	for s: float in [-1.0, 1.0]:
		k.ball(0.07, Vector3(s * 0.98, 1.84, 0.39), lamp, Vector3(1, 1, 0.7), 0.85)
		k.ball(0.07, Vector3(s * 1.3, 1.84, 0.39), lamp, Vector3(1, 1, 0.7), 0.85)
	k.lathe(PackedVector2Array([Vector2.ZERO, Vector2(0.2, 0), Vector2(0.17, 0.06), Vector2(0, 0.06)]), Vector3(0, 2.04, 0), post)
	k.ball(0.13, Vector3(0, 2.13, 0), band.lightened(0.15), Vector3(1, 0.85, 1), 0.7)
	if style.get("snow", false):
		k.rough = 0.95
		for i in 7:
			k.ball(0.3, Vector3((i - 3) * 0.56, 2.04, 0.02 * (i % 2)), Color.WHITE, Vector3(1.4, 0.42 + 0.16 * ((i * 2) % 3), 1.15))
		k.rough = 0.2
		for i in 11:
			var h := 0.1 + 0.06 * ((i * 7) % 4)
			k.lathe(PackedVector2Array([Vector2(0, -h), Vector2(0.02, -h * 0.5), Vector2(0.04, 0), Vector2(0, 0.01)]), Vector3((i - 5) * 0.33, 1.58, 0.36), Color("#CDEBFF"), 0.1, Vector3.ZERO, 7)
	if style.get("cloud", false):   # clouds resting on the lintel's ends
		k.rough = 0.95
		for s: float in [-1.0, 1.0]:
			for i in 4:
				k.ball([0.36, 0.27, 0.25, 0.2][i], Vector3(s * (1.72 + [0.0, 0.34, -0.36, -0.62][i]), 2.06 + [0.06, -0.04, -0.02, -0.04][i], 0.08), Color("#EDE3F2"), Vector3(1.1, 0.82, 1))
	k.commit(root, "Frame", false, true)
	var open := Label3D.new()
	open.text = "OPEN"
	open.font = Fonts.heavy
	open.font_size = 60
	open.pixel_size = 0.0055
	open.outline_size = 14
	open.modulate = lamp.lightened(0.35)
	open.outline_modulate = board.darkened(0.3)
	open.position = Vector3(0, 1.83, 0.445)
	open.double_sided = false
	root.add_child(open)
