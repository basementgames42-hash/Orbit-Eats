class_name JellyRiver
extends Node3D
## Sugar Moon's twist (planet_candy.json "jelly_pads"). A chocolate river
## runs across the diner between the kitchen (north) and the counter
## (south). Candy-cane bridges cross it at both ends: the long way round.
## Jelly launch pads come in pairs either side of the river: step on one
## and it boings you over to its partner. One pair is there from the start;
## the "jelly_pads_N" unlocks add more.
##
##   "jelly_pads": {"river": [z_centre, width, x_half], "flight": 0.65, "height": 1.8, "delay": 0.2,
##                  "pairs": [{"a": [x, z], "b": [x, z], "unlock": ""}, ...]}

const CHOC_SHADER := """
shader_type spatial;
uniform vec2 size = vec2(16.0, 1.8);
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void fragment() {
	vec2 p = UV * size;
	// Sine-wave flow (no time-scrolled noise: that went blocky on phones).
	float t = mod(TIME, 628.3185);
	float flow = 0.5 + 0.25 * sin(p.x * 1.5 - t * 1.2 + sin(p.y * 3.0 + noise(p * 0.7) * 3.0) * 1.5)
		+ 0.25 * sin(p.x * 4.0 - t * 2.0 + p.y * 2.0 + sin(p.x * 0.7) * 2.0);
	vec3 col = mix(vec3(0.30, 0.15, 0.08), vec3(0.52, 0.28, 0.14), flow);
	float swirl = smoothstep(0.62, 0.7, flow);
	col = mix(col, vec3(0.95, 0.85, 0.7), swirl * 0.5);
	ALBEDO = col;
	ROUGHNESS = 0.15;
	SPECULAR = 0.8;
}
"""

var cfg: Dictionary = {}
var _pairs: Array[Dictionary] = []   # {a: Vector3, b: Vector3, unlock, built, nodes: [Node3D, Node3D]}
var _captain: Captain
var _on_pad: int = -1                # pad index the captain stands on (pair * 2 + side)
var _hold: float = 0.0
var _armed: bool = true              # must step off a pad before it fires again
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
			"unlock": str(p.get("unlock", "")), "built": false, "nodes": []})
	_refresh(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh(true))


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
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(_river_hx * 2.0, _river_w)
	water.mesh = pm
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = CHOC_SHADER
	m.shader = sh
	m.set_shader_parameter("size", pm.size)
	water.material_override = m
	water.position.y = 0.04
	body.add_child(water)
	# Marshmallow banks and candy rocks.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for side in [-1.0, 1.0]:
		var n := int(_river_hx * 2.0 / 0.55)
		for i in n:
			var x := -_river_hx + (i + 0.5) * _river_hx * 2.0 / n
			var mm := _cyl(0.2, 0.22, Color("#FFF1F5") if i % 3 else Color("#FFC8DD"))
			mm.position = Vector3(x, 0.11, side * (_river_w * 0.5 + 0.05))
			body.add_child(mm)
	for i in 7:
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.12, 0.22)
		sm.height = sm.radius * 1.4
		rock.mesh = sm
		rock.material_override = Palette.mat([Color("#FF8FAB"), Color("#9BF6FF"), Color("#FDFFB6")][i % 3], 0.2, 0.3)
		rock.position = Vector3(rng.randf_range(-_river_hx + 1, _river_hx - 1), 0.06, rng.randf_range(-0.5, 0.5))
		body.add_child(rock)
	# Candy-cane bridges at both ends (gaps, so no collider there).
	for sx in [-1.0, 1.0]:
		var bx: float = sx * (_river_hx + (10.0 - _river_hx) * 0.5)
		var bridge := Node3D.new()
		bridge.name = "CaneBridge"
		bridge.position = Vector3(bx, 0, _river_z)
		add_child(bridge)
		var deck := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(10.0 - _river_hx, 0.08, _river_w + 0.6)
		deck.mesh = bm
		deck.material_override = Palette.mat(Color("#C8A27A"))
		deck.position.y = 0.06
		bridge.add_child(deck)
		var under := MeshInstance3D.new()
		var pm2 := PlaneMesh.new()
		pm2.size = Vector2(10.0 - _river_hx, _river_w)
		under.mesh = pm2
		under.material_override = m
		under.position.y = 0.02
		bridge.add_child(under)
		for rx in [-0.7, 0.7]:
			for k in 4:
				var post := _cyl(0.05, 0.9, Color("#FFFFFF") if k % 2 == 0 else Color("#E63946"))
				post.position = Vector3(rx * (10.0 - _river_hx) * 0.5, 0.45, -_river_w * 0.5 - 0.2 + k * (_river_w + 0.4) / 3.0)
				bridge.add_child(post)
			var rail := _cyl(0.04, _river_w + 0.6, Color("#E63946"))
			rail.rotation.x = PI * 0.5
			rail.position = Vector3(rx * (10.0 - _river_hx) * 0.5, 0.9, 0)
			bridge.add_child(rail)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _cyl(r: float, h: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = Palette.mat(c, 0.0, 0.4)
	return mi


func _refresh(animate: bool) -> void:
	for p in _pairs:
		if p["built"]:
			continue
		var u := str(p["unlock"])
		if u.is_empty() or GameState.is_unlocked(u):
			p["built"] = true
			var cols := [Color("#FF5D8F"), Color("#4CC9F0"), Color("#B5E48C"), Color("#FFD166"), Color("#C77DFF")]
			var c: Color = cols[_pairs.find(p) % cols.size()]
			for key in ["a", "b"]:
				var pad := _make_pad(c)
				add_child(pad)
				pad.global_position = p[key]
				(p["nodes"] as Array).append(pad)
				if animate:
					Juice.drop_in(pad, 0.7)


## A wobbly jelly disc with a ring of gumdrops.
func _make_pad(c: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "JellyPad"
	var jelly := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.2
	sm.is_hemisphere = true
	jelly.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, 0.78)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.4
	jelly.material_override = m
	jelly.scale = Vector3(1, 0.3, 1)
	jelly.name = "Jelly"
	root.add_child(jelly)
	for k in 8:
		var a := TAU * k / 8.0
		var gd := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.09
		gm.height = 0.18
		gm.is_hemisphere = true
		gd.mesh = gm
		gd.material_override = Palette.mat([Color("#FF5D8F"), Color("#FFD166"), Color("#4CC9F0"), Color("#B5E48C")][k % 4], 0.3, 0.3)
		gd.position = Vector3(cos(a) * 0.72, 0, sin(a) * 0.72)
		root.add_child(gd)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


# --- Launching -------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	for p in _pairs:
		for n: Node3D in p["nodes"]:
			var j := n.get_node("Jelly") as Node3D
			j.scale = Vector3(1.0 + sin(_t * 3.0 + n.position.x) * 0.03, 0.3 + sin(_t * 3.0 + n.position.x) * 0.03, 1.0)
	if _captain == null or not is_instance_valid(_captain) or _captain.jumping:
		return
	var idx := _pad_under(_captain.global_position)
	if idx < 0:
		_on_pad = -1
		_hold = 0.0
		_armed = true
		return
	if idx != _on_pad:
		_on_pad = idx
		_hold = 0.0
	if not _armed:
		return
	_hold += delta
	if _hold >= float(cfg.get("delay", 0.2)):
		launch(idx)


func _pad_under(pos: Vector3) -> int:
	for i in _pairs.size():
		var p := _pairs[i]
		if not p["built"]:
			continue
		for s in 2:
			var c: Vector3 = p["a"] if s == 0 else p["b"]
			if Vector2(pos.x - c.x, pos.z - c.z).length() < 0.55:
				return i * 2 + s
	return -1


## Boing the captain from pad `idx` to its partner.
func launch(idx: int) -> void:
	var p := _pairs[idx / 2]
	var to: Vector3 = p["b"] if idx % 2 == 0 else p["a"]
	var from_node: Node3D = (p["nodes"] as Array)[idx % 2]
	_armed = false
	_on_pad = (idx / 2) * 2 + (1 - idx % 2)  # landing on the partner: don't fire it straight back
	_hold = 0.0
	var j := from_node.get_node("Jelly") as Node3D
	j.scale = Vector3(1.3, 0.12, 1.3)
	_captain.start_jump(to, float(cfg.get("flight", 0.65)), float(cfg.get("height", 1.8)))
	TwistFx.first_contact("jelly_pads", cfg, _captain)
	TwistManager.register_success("jelly_pads")
