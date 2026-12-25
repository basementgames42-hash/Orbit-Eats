class_name JellyRiver
extends Node3D
## Sugar Moon's twist (planet_candy.json "jelly_pads"). A chocolate river
## runs across the diner between the kitchen (north) and the counter
## (south). Wafer bridges cross it at both ends: the long way round.
## Jelly launch pads come in pairs either side of the river. Push towards the
## river from anywhere on a pad and it boings you straight over to its
## partner, at any walking speed; push back the other way to return at once.
## Walking past along the river never sets one off. Standing still in the
## middle of a pad works too. One pair is there from the start; the
## "jelly_pads_N" unlocks add more.
##
##   "jelly_pads": {"river": [z_centre, width, x_half], "flight": 0.55, "height": 1.6, "delay": 0.3,
##                  "pairs": [{"a": [x, z], "b": [x, z], "unlock": ""}, ...]}

const CHOC_SHADER := """
shader_type spatial;
uniform vec2 size = vec2(20.0, 1.8);
void fragment() {
	vec2 p = UV * size;
	// Long lazy streaks made of sine waves (they stay smooth on phones).
	float t = mod(TIME, 628.3185);
	float bend = sin(p.x * 0.55 - t * 0.35) * 0.5 + sin(p.x * 0.23 + t * 0.2) * 0.6;
	float a = sin(p.y * 5.2 + bend * 2.2 + sin(p.x * 0.8 - t * 0.9) * 0.8);
	float b = sin(p.y * 8.6 - bend * 1.6 + sin(p.x * 1.3 - t * 1.3 + p.y) * 1.1);
	vec3 col = mix(vec3(0.36, 0.18, 0.10), vec3(0.50, 0.27, 0.15), 0.5 + 0.5 * a);
	col = mix(col, vec3(0.70, 0.44, 0.27), smoothstep(0.72, 0.98, b) * 0.55);
	// A darker rim along both banks gives the river some depth.
	float edge = min(UV.y, 1.0 - UV.y) * size.y;
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.5, edge));
	ALBEDO = col;
	ROUGHNESS = 0.4;
	SPECULAR = 0.35;
}
"""
const CATCH := 0.95      # you can take off from anywhere this close to a pad's middle
const PAD_R := 0.72      # the jelly's radius
const PAD_H := 0.22      # how high you stand on it
const BRIDGE_H := 0.1
const COLORS: Array[Color] = [Color("#FF5D8F"), Color("#35B4EA"), Color("#6CC551"), Color("#FFB020"), Color("#A86BEF")]
const CANDY: Array[Color] = [Color("#FF8FAB"), Color("#8EE3EF"), Color("#FFE08A"), Color("#B9E5A0"), Color("#CDB4F6")]

## One launch pad and its wobble (a spring: 0 at rest, below 0 squashed).
class Pad:
	var at: Vector3
	var jelly: Node3D
	var squash: float = 0.0
	var speed: float = 0.0

var cfg: Dictionary = {}
var _pairs: Array[Dictionary] = []   # {a, b: Vector3, unlock, built, pads: [Pad, Pad]}
var _captain: Captain
var _still: float = 0.0              # how long the captain has stood still on a pad
var _armed: bool = true              # standing still only fires a pad you walked onto
var _shouted: bool = false
var _t: float = 0.0
var _river_z: float = -1.7
var _river_w: float = 1.8
var _river_hx: float = 8.4


func _ready() -> void:
	add_to_group("jelly_river")
	cfg = BalanceDB.get_planet_value("jelly_pads", {})
	var r: Array = cfg.get("river", [-1.7, 1.8, 8.4])
	_river_z = float(r[0])
	_river_w = float(r[1])
	_river_hx = float(r[2])
	_captain = get_parent().get_node_or_null("Captain") as Captain
	_build_river()
	for p: Dictionary in cfg.get("pairs", []):
		var a: Array = p["a"]
		var b: Array = p["b"]
		_pairs.append({"a": Vector3(float(a[0]), 0, float(a[1])), "b": Vector3(float(b[0]), 0, float(b[1])),
			"unlock": str(p.get("unlock", "")), "built": false, "pads": []})
	_refresh(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh(true))
	EventBus.captain_landed.connect(_on_landed)


func built_pairs() -> int:
	var n := 0
	for p in _pairs:
		if p["built"]:
			n += 1
	return n


func pad_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in _pairs:
		if p["built"]:
			out.append(p["a"])
			out.append(p["b"])
	return out


func in_river(pos: Vector3) -> bool:
	return absf(pos.z - _river_z) < _river_w * 0.5 and absf(pos.x) < _river_hx


## Feet go on top of the jelly and the bridges.
func floor_height(pos: Vector3) -> float:
	if absf(pos.x) > _river_hx and absf(pos.z - _river_z) < _river_w * 0.5 + 0.3:
		return BRIDGE_H
	for p in _pairs:
		for pad: Pad in p["pads"]:
			var d := Vector2(pos.x - pad.at.x, pos.z - pad.at.z).length()
			if d < PAD_R:
				return PAD_H * smoothstep(PAD_R, PAD_R * 0.6, d) * clampf(1.0 + pad.squash, 0.35, 1.3)
	return 0.0


# --- Build -----------------------------------------------------------------------

func _build_river() -> void:
	var body := StaticBody3D.new()
	body.name = "RiverBank"
	body.add_to_group("navmesh_source")
	body.position = Vector3(0, 0, _river_z)
	add_child(body)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(_river_hx * 2.0, 1.2, _river_w)
	shape.shape = bs
	shape.position.y = 0.6
	body.add_child(shape)
	var river := MeshInstance3D.new()
	river.name = "River"
	var pm := PlaneMesh.new()
	pm.size = Vector2(20.0, _river_w)
	river.mesh = pm
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CHOC_SHADER
	m.shader = sh
	m.set_shader_parameter("size", pm.size)
	river.material_override = m
	river.position.y = 0.03
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(river)
	var k := PropKit.new()
	_draw_banks(k)
	for side in [-1.0, 1.0]:
		_draw_bridge(k, side * (_river_hx + (10.0 - _river_hx) * 0.5), 10.0 - _river_hx)
	k.commit(body, "Banks", false, false)


## Marshmallows along both banks and a few sweets floating by.
func _draw_banks(k: PropKit) -> void:
	k.rough = 0.95
	var n := int(_river_hx * 2.0 / 0.5)
	for side in [-1.0, 1.0]:
		for i in n:
			var x := -_river_hx + (i + 0.5) * _river_hx * 2.0 / n
			var tall := 0.2 + 0.05 * sin(i * 2.4 + side)
			var c: Color = [Color("#FFF7F2"), Color("#FFC4DA"), Color("#FFF7F2"), Color("#D9F1F7")][i % 4]
			k.cyl(0.225, 0.215, tall, Vector3(x, tall * 0.5, side * (_river_w * 0.5 + 0.04)), c, 0.0, Vector3(0, i, 0), 0.07, 12)
	k.rough = 0.35
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 7:
		var at := Vector3(-_river_hx + 1.0 + i * (_river_hx * 2.0 - 2.0) / 6.0 + rng.randf_range(-0.4, 0.4), 0.05, rng.randf_range(-0.42, 0.42))
		var c := CANDY[i % CANDY.size()]
		match i % 3:
			0:  # a gumdrop
				k.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.17, 0), Vector2(0.18, 0.05), Vector2(0.14, 0.17), Vector2(0.07, 0.23), Vector2(0, 0.24)]), at, c)
			1:  # a wrapped sweet
				k.push(at + Vector3(0, 0.04, 0), Vector3(0, rng.randf_range(-0.7, 0.7), 0))
				k.ball(0.13, Vector3.ZERO, c, Vector3(1.15, 0.9, 0.9))
				for s in [-1.0, 1.0]:
					k.cyl(0.0, 0.1, 0.13, Vector3(s * 0.2, 0, 0), c.lightened(0.35), 0.0, Vector3(0, 0, -s * PI * 0.5), 0.01, 10)
				k.pop()
			2:  # a round biscuit with chocolate chips
				k.push(at, Vector3(0.12, 0, 0.1))
				k.cyl(0.2, 0.19, 0.08, Vector3.ZERO, Color("#E0A661"), 0.0, Vector3.ZERO, 0.03)
				for j in 5:
					k.ball(0.026, Vector3(cos(j * 1.9) * 0.11, 0.045, sin(j * 1.9) * 0.11), Color("#5A3018"))
				k.pop()


## A wafer bridge with candy-cane railings.
func _draw_bridge(k: PropKit, x: float, width: float) -> void:
	var long := _river_w + 0.6
	k.push(Vector3(x, 0, 0))
	k.rough = 0.9
	k.box(Vector3(width - 0.06, BRIDGE_H - 0.03, long), Vector3(0, BRIDGE_H * 0.5 - 0.015, 0), Color("#B97F4A"), 0.03)
	var nx := 4
	var nz := 6
	for ix in nx:
		for iz in nz:
			var cell := Vector2((width - 0.12) / nx, (long - 0.06) / nz)
			k.box(Vector3(cell.x - 0.05, 0.05, cell.y - 0.05), Vector3((ix - (nx - 1) * 0.5) * cell.x, BRIDGE_H - 0.025, (iz - (nz - 1) * 0.5) * cell.y),
				Color("#E9BC82"), 0.02)
	k.rough = 0.35
	var stripes: Array[Color] = [Color("#E63950"), Color("#FFF8F5")]
	for s in [-1.0, 1.0]:
		var rx: float = s * (width * 0.5 - 0.1)
		for z in [-long * 0.5 + 0.12, 0.0, long * 0.5 - 0.12]:
			k.cane(0.055, 0.78, Vector3(rx, 0.39, z), stripes, 1.5)
			k.ball(0.1, Vector3(rx, 0.82, z), CANDY[0] if s < 0.0 else CANDY[1])
		k.cane(0.045, long - 0.2, Vector3(rx, 0.66, 0), stripes, 5.0, Vector3(PI * 0.5, 0, 0))
	k.pop()


func _refresh(animate: bool) -> void:
	for i in _pairs.size():
		var p := _pairs[i]
		if p["built"]:
			continue
		var u := str(p["unlock"])
		if u.is_empty() or GameState.is_unlocked(u):
			p["built"] = true
			for side in 2:
				var pad := _make_pad(COLORS[i % COLORS.size()], p["a" if side == 0 else "b"], side == 0)
				(p["pads"] as Array).append(pad)
				if animate:
					Juice.drop_in(pad.jelly.get_parent(), 0.7)


## A glossy jelly in a candy-stripe ring. The arrows on top point over the river.
func _make_pad(c: Color, at: Vector3, kitchen_side: bool) -> Pad:
	var root := Node3D.new()
	root.name = "JellyPad"
	add_child(root)
	root.global_position = at
	PropKit.place(PropKit.cached("jelly_ring_" + c.to_html(), func(k: PropKit) -> void:
		k.cyl(0.8, 0.78, 0.06, Vector3(0, 0.03, 0), c.darkened(0.45), 0.0, Vector3.ZERO, 0.02)
		k.rough = 0.3
		for i in 16:
			var pts := PackedVector3Array()
			for j in 4:
				var a := TAU * (i + j / 3.0) / 16.0
				pts.append(Vector3(cos(a) * 0.82, 0.07, sin(a) * 0.82))
			k.tube(pts, 0.085, Color("#FFFAF6") if i % 2 == 0 else c.darkened(0.06), 0.06, -1.0, false, 8), false), root, "Ring", false)
	var jelly := PropKit.place(PropKit.cached("jelly_%s_%s" % [c.to_html(), kitchen_side], func(k: PropKit) -> void:
		k.rough = 0.3
		var wall := PackedVector2Array([Vector2(0, 0.0), Vector2(0.7, 0.0), Vector2(PAD_R, 0.07), Vector2(0.66, 0.18), Vector2(0.52, 0.235), Vector2(0.3, 0.25), Vector2(0, 0.255)])
		k.lathe(wall, Vector3(0, 0.05, 0), Color(c.r, c.g, c.b, 0.8), 0.22, Vector3.ZERO, 32)
		# Two chevrons on top, pointing over the river.
		k.push(Vector3(0, 0.318, 0), Vector3(0, PI if kitchen_side else 0.0, 0))
		for i in 2:
			var y := -0.2 + i * 0.24
			k.plate(PackedVector2Array([Vector2(-0.26, y - 0.13), Vector2(0, y + 0.07), Vector2(0.26, y - 0.13), Vector2(0.26, y + 0.02), Vector2(0, y + 0.22), Vector2(-0.26, y + 0.02)]),
				0.03, Vector3.ZERO, Color.WHITE, 0.01, 0.35, Vector3(-PI * 0.5, 0, 0))
		k.pop(), false), root, "Jelly", false)
	var pad := Pad.new()
	pad.at = at
	pad.jelly = jelly
	return pad


# --- Launching -------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_wobble(delta)
	if _captain == null or not is_instance_valid(_captain) or _captain.jumping:
		return
	var idx := _pad_under(_captain.global_position)
	if idx < 0:
		_still = 0.0
		_armed = true
		return
	var want := _captain.input_direction()
	var over := want.y if idx % 2 == 0 else -want.y   # how much they push towards the river
	if over > 0.3 and over > absf(want.x) * 0.5:
		launch(idx)
		return
	# Standing still in the middle works as well, but not right after landing.
	if want.length() < 0.1 and _armed:
		_still += delta
		if _still >= float(cfg.get("delay", 0.3)):
			launch(idx)
	else:
		_still = 0.0


## The jelly under the captain's feet gives a little, springs and settles.
func _wobble(delta: float) -> void:
	var d := minf(delta, 0.03)
	var feet := Vector3.INF
	if _captain and is_instance_valid(_captain) and not _captain.jumping:
		feet = _captain.global_position
	for i in _pairs.size():
		for pad: Pad in _pairs[i]["pads"]:
			var press := -0.25 if feet != Vector3.INF and Vector2(feet.x - pad.at.x, feet.z - pad.at.z).length() < PAD_R else 0.0
			pad.speed += ((press - pad.squash) * 240.0 - pad.speed * 7.0) * d
			pad.squash = clampf(pad.squash + pad.speed * d, -0.65, 0.6)
			var idle := sin(_t * 2.6 + pad.at.x + pad.at.z) * 0.025
			var wide := 1.0 - pad.squash * 0.22
			pad.jelly.scale = Vector3(wide, 1.0 + pad.squash + idle, wide)


func _pad_under(pos: Vector3) -> int:
	var best := -1
	var near := CATCH
	for i in _pairs.size():
		var pads: Array = _pairs[i]["pads"]
		for s in pads.size():
			var c: Vector3 = (pads[s] as Pad).at
			var d := Vector2(pos.x - c.x, pos.z - c.z).length()
			if d < near:
				near = d
				best = i * 2 + s
	return best


## Boing the captain from pad `idx` to its partner.
func launch(idx: int) -> void:
	var p := _pairs[idx / 2]
	var from: Pad = (p["pads"] as Array)[idx % 2]
	var to: Pad = (p["pads"] as Array)[1 - idx % 2]
	_armed = false
	_still = 0.0
	from.squash = -0.6
	from.speed = 0.0
	_captain.start_jump(to.at, float(cfg.get("flight", 0.55)), float(cfg.get("height", 1.6)))
	Juice.dust_puff(get_parent(), from.at + Vector3.UP * 0.15, 0.7, 7)
	if not _shouted:
		_shouted = true
		TwistFx.first_contact("jelly_pads", cfg, _captain)
	TwistManager.register_success("jelly_pads")


func _on_landed(at: Vector3) -> void:
	for p in _pairs:
		for pad: Pad in p["pads"]:
			if Vector2(at.x - pad.at.x, at.z - pad.at.z).length() < PAD_R:
				pad.speed = -11.0
