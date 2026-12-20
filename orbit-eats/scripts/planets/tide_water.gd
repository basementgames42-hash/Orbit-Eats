class_name TideWater
extends Node3D
## Coral Cove's tide (planet_coral.json "tides"). The whole diner floor
## floods on a slow cycle: Low tide → Rising (the water creeps in, warning)
## → High tide (wade at `slow` × speed anywhere off the boardwalks) → Ebb.
## The boardwalks are raised plank paths that stay dry; the starting ones
## are there from the first visit and the "tides_N" unlocks lay more.
## When the tide goes out it leaves pearls on the sand for the captain to
## scoop up (they wash away at the next high tide).
##
##   "tides": {"slow": 0.5, "low_time": 14, "rise_time": 4, "high_time": 9, "ebb_time": 3,
##             "boardwalks": [{"from": [x, z], "to": [x, z], "width": 1.6, "unlock": ""}, ...],
##             "pearl_spots": [[x, z], ...], "pearls": 3, "pearl_value": 0.6}
## pearl_value is a multiple of the planet's first food price.

enum Phase { LOW, RISING, HIGH, EBB }

const WATER_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform vec4 shallow : source_color = vec4(0.45, 0.85, 0.9, 1.0);
uniform vec4 deep : source_color = vec4(0.1, 0.55, 0.75, 1.0);
uniform float level = 0.0;
uniform vec2 area = vec2(20.0, 16.0);
varying vec2 wp;
// Smooth sine waves (no hashed noise): hashed noise lost precision on phone
// GPUs as TIME grew and drew blocky square patches in the water.
float waves(vec2 p, float t) {
	float a = sin(p.x * 1.7 + sin(p.y * 1.3 + t * 0.9) * 1.2 + t * 0.7);
	float b = sin(p.y * 1.9 + sin(p.x * 1.1 - t * 0.8) * 1.2 - t * 0.6);
	return a * b;
}
void vertex() { wp = (UV - 0.5) * area; }
void fragment() {
	// The water comes in from the south (the sea side) as the level rises.
	float front = (1.0 - (wp.y / area.y + 0.5)) ;           // 0 at the south wall, 1 at the north
	float reach = level * 1.25 - front;
	float t = mod(TIME, 628.3185);
	float n = (0.5 + 0.5 * sin(wp.x * 1.4 + t * 1.1) * sin(wp.y * 0.9 - t * 0.7)) * 0.12;
	float wet = smoothstep(0.0, 0.08, reach + n);
	if (wet < 0.01) { discard; }
	float foam = smoothstep(0.1, 0.0, abs(reach + n - 0.02)) * step(level, 0.98);
	float c1 = waves(wp * 1.4, t);
	float c2 = waves(wp * 2.3 + vec2(3.1, 1.7), t * 1.3);
	float caustic = pow(clamp(1.0 - abs(c1 + c2 * 0.6) * 0.9, 0.0, 1.0), 4.0) * 1.3;
	vec3 col = mix(shallow.rgb, deep.rgb, clamp(level * 0.8, 0.0, 1.0)) + vec3(caustic * 0.35);
	col = mix(col, vec3(1.0), foam * 0.8);
	ALBEDO = col;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = wet * mix(0.45, 0.72, level) + foam * 0.2;
}
"""

var cfg: Dictionary = {}
var phase: Phase = Phase.LOW
var level: float = 0.0          # 0 dry .. 1 high tide
var _phase_t: float = 0.0
var _water: MeshInstance3D
var _water_mat: ShaderMaterial
var _walks: Array[Dictionary] = []   # {from: Vector2, to: Vector2, width, unlock, built: bool, root}
var _pearls: Array[Node3D] = []
var _captain: Node3D
var _ripple_t: float = 0.0
var _spin_t: float = 0.0


func _ready() -> void:
	add_to_group("tide_water")
	cfg = BalanceDB.get_planet_value("tides", {})
	for w: Dictionary in cfg.get("boardwalks", []):
		var f: Array = w["from"]
		var t: Array = w["to"]
		_walks.append({"from": Vector2(float(f[0]), float(f[1])), "to": Vector2(float(t[0]), float(t[1])),
			"width": float(w.get("width", 1.6)), "unlock": str(w.get("unlock", "")), "built": false, "root": null})
	_build_water()
	for i in _walks.size():
		if _walk_open(i):
			_build_walk(i, false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void:
		for i in _walks.size():
			if not _walks[i]["built"] and _walk_open(i):
				_build_walk(i, true))
	_captain = get_parent().get_node_or_null("Captain")


func _walk_open(i: int) -> bool:
	var u := str(_walks[i]["unlock"])
	return u.is_empty() or GameState.is_unlocked(u)


# --- Cycle -------------------------------------------------------------------

func _time(key: String, def: float) -> float:
	return maxf(0.1, float(cfg.get(key, def)))


func _process(delta: float) -> void:
	_phase_t += delta
	match phase:
		Phase.LOW:
			level = 0.0
			if _phase_t >= _time("low_time", 14.0):
				_set_phase(Phase.RISING)
		Phase.RISING:
			level = clampf(_phase_t / _time("rise_time", 4.0), 0.0, 1.0)
			if _phase_t >= _time("rise_time", 4.0):
				_set_phase(Phase.HIGH)
		Phase.HIGH:
			level = 1.0
			if _phase_t >= _time("high_time", 9.0):
				_set_phase(Phase.EBB)
		Phase.EBB:
			level = 1.0 - clampf(_phase_t / _time("ebb_time", 3.0), 0.0, 1.0)
			if _phase_t >= _time("ebb_time", 3.0):
				_set_phase(Phase.LOW)
	_water_mat.set_shader_parameter("level", level)
	_water.visible = level > 0.001
	_water.position.y = lerpf(0.01, 0.07, level)
	_update_pearls(delta)
	_ripples(delta)


func _set_phase(p: Phase) -> void:
	phase = p
	_phase_t = 0.0
	match p:
		Phase.RISING:
			EventBus.sfx_requested.emit("pad_tick")
			TwistManager.show_hint("tides", str(cfg.get("warning_hint", "Tide's coming in! Get on the boardwalks.")))
		Phase.HIGH:
			for pearl in _pearls:
				if is_instance_valid(pearl):
					pearl.queue_free()
			_pearls.clear()
		Phase.LOW:
			_spawn_pearls()


## Skip ahead to a phase (tests and the debug panel).
func force_phase(p: Phase) -> void:
	_set_phase(p)
	level = 1.0 if p == Phase.HIGH else 0.0
	_water_mat.set_shader_parameter("level", level)


# --- Queries -----------------------------------------------------------------

## True where the captain wades: deep enough water and not on a boardwalk.
func is_flooded(world_pos: Vector3) -> bool:
	if level < 0.6:
		return false
	if absf(world_pos.x) > floor_half().x or absf(world_pos.z) > floor_half().y:
		return false
	return not on_boardwalk(world_pos)


func on_boardwalk(world_pos: Vector3) -> bool:
	var p := Vector2(world_pos.x, world_pos.z)
	for w in _walks:
		if not w["built"]:
			continue
		if _dist_to_segment(p, w["from"], w["to"]) <= float(w["width"]) * 0.5:
			return true
	return false


func floor_half() -> Vector2:
	return Vector2(10, 8)


func built_walks() -> int:
	var n := 0
	for w in _walks:
		if w["built"]:
			n += 1
	return n


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := 0.0 if ab.length_squared() < 0.0001 else clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


# --- Visuals -----------------------------------------------------------------

func _build_water() -> void:
	_water = MeshInstance3D.new()
	_water.name = "Water"
	var pm := PlaneMesh.new()
	pm.size = floor_half() * 2.0
	_water.mesh = pm
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	_water_mat.shader = sh
	_water_mat.set_shader_parameter("area", floor_half() * 2.0)
	_water.material_override = _water_mat
	_water.visible = false
	add_child(_water)


## Planks across the path on low posts, with a rope edge.
func _build_walk(i: int, animate: bool) -> void:
	var w: Dictionary = _walks[i]
	w["built"] = true
	var a: Vector2 = w["from"]
	var b: Vector2 = w["to"]
	var width: float = w["width"]
	var dir := (b - a)
	var length := dir.length()
	if length < 0.01:
		_build_deck(w, animate)
		return
	var root := Node3D.new()
	root.name = "Boardwalk%d" % i
	root.position = Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
	root.rotation.y = atan2(dir.x, dir.y)  # local +z runs along the walk
	add_child(root)
	w["root"] = root
	var wood := [Palette.mat(Color("#B07D4F")), Palette.mat(Color("#9C6B42")), Palette.mat(Color("#C08A58"))]
	var n := maxi(1, int((length + width * 0.5) / 0.36))
	for k in n:
		var plank := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width, 0.06, 0.3)
		plank.mesh = bm
		plank.material_override = wood[k % 3]
		plank.position = Vector3(randf_range(-0.03, 0.03), 0.11 + 0.006 * float(i % 4), -(length + width * 0.5) * 0.5 + 0.18 + k * 0.36)
		plank.rotation.y = randf_range(-0.03, 0.03)
		plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(plank)
	# Stringers underneath and squat posts at the ends.
	for side in [-1.0, 1.0]:
		var s := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.1, 0.08, length + width * 0.5)
		s.mesh = sb
		s.material_override = Palette.mat(Color("#7A5232"))
		s.position = Vector3(side * width * 0.4, 0.05, 0)
		root.add_child(s)
	if animate:
		Juice.drop_in(root, 1.2)
		EventBus.sfx_requested.emit("thud")


## A round plank deck (under a table): a disc with plank lines and a rim.
func _build_deck(w: Dictionary, animate: bool) -> void:
	var a: Vector2 = w["from"]
	var r := float(w["width"]) * 0.5
	var root := Node3D.new()
	root.name = "Deck"
	root.position = Vector3(a.x, 0, a.y)
	add_child(root)
	w["root"] = root
	var n := int(r * 2.0 / 0.36)
	for k in n:
		var z := -r + 0.18 + k * 0.36
		var half := sqrt(maxf(r * r - z * z, 0.01))
		var plank := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(half * 2.0, 0.06, 0.32)
		plank.mesh = bm
		plank.material_override = Palette.mat([Color("#B07D4F"), Color("#9C6B42"), Color("#C08A58")][k % 3])
		plank.position = Vector3(0, 0.135, z)
		plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(plank)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.08
	tm.outer_radius = r + 0.04
	rim.mesh = tm
	rim.scale = Vector3(1, 0.6, 1)
	rim.position.y = 0.1
	rim.material_override = Palette.mat(Color("#7A5232"))
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)
	if animate:
		Juice.drop_in(root, 1.2)


func _ripples(delta: float) -> void:
	if _captain == null or not is_instance_valid(_captain):
		return
	_ripple_t -= delta
	if _ripple_t > 0.0 or not is_flooded(_captain.global_position):
		return
	var v: Variant = _captain.get("velocity")
	if not (v is Vector3) or (v as Vector3).length() < 0.4:
		return
	_ripple_t = 0.22
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.28
	tm.outer_radius = 0.36
	r.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.7)
	r.material_override = m
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(r)
	r.global_position = _captain.global_position + Vector3(0, 0.09, 0)
	r.scale = Vector3(1, 0.2, 1)
	var tw := r.create_tween().set_parallel()
	tw.tween_property(r, "scale", Vector3(2.6, 0.2, 2.6), 0.7)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(r.queue_free)


# --- Pearls ------------------------------------------------------------------

func pearl_value() -> int:
	var prods: Array = BalanceDB.get_planet_value("products", [])
	var base := float(prods[0].get("price", 100)) if not prods.is_empty() else 100.0
	return maxi(1, roundi(base * float(cfg.get("pearl_value", 0.6))))


func pearls_left() -> int:
	var n := 0
	for p in _pearls:
		if is_instance_valid(p):
			n += 1
	return n


func _spawn_pearls() -> void:
	var spots: Array = cfg.get("pearl_spots", [])
	if spots.is_empty():
		return
	spots = spots.duplicate()
	spots.shuffle()
	for i in mini(int(cfg.get("pearls", 3)), spots.size()):
		var s: Array = spots[i]
		_pearls.append(_make_pearl(Vector3(float(s[0]), 0, float(s[1]))))


func _make_pearl(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Pearl"
	add_child(root)
	root.global_position = pos
	# Open clam: two flattened halves, the top one tilted back.
	var shell := Palette.mat(Color("#FFB4A2"))
	for k in 2:
		var half := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.26
		sm.height = 0.52
		sm.is_hemisphere = true
		half.mesh = sm
		half.material_override = shell
		half.scale = Vector3(1, 0.35, 0.9)
		if k == 0:
			half.rotation.x = PI
			half.position.y = 0.09
		else:
			half.position = Vector3(0, 0.1, -0.2)
			half.rotation.x = -1.1
		root.add_child(half)
	var pearl := MeshInstance3D.new()
	var pm := SphereMesh.new()
	pm.radius = 0.1
	pm.height = 0.2
	pearl.mesh = pm
	pearl.material_override = Palette.mat(Color("#FFFDF5"), 0.6, 0.15)
	pearl.position = Vector3(0, 0.16, 0.02)
	pearl.name = "Gem"
	root.add_child(pearl)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.scale = Vector3.ONE * 0.01
	root.create_tween().tween_property(root, "scale", Vector3.ONE * 1.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


func _update_pearls(delta: float) -> void:
	_spin_t += delta
	for p in _pearls:
		if not is_instance_valid(p):
			continue
		var gem := p.get_node_or_null("Gem") as Node3D
		if gem:
			gem.position.y = 0.16 + sin(_spin_t * 3.0 + p.position.x) * 0.03
		if _captain and is_instance_valid(_captain) and p.global_position.distance_to(_captain.global_position) < 0.9:
			collect(p)


func collect(p: Node3D) -> void:
	if not _pearls.has(p):
		return
	_pearls.erase(p)
	var value := pearl_value()
	GameState.add_credits(value)
	FloatingText.spawn(get_parent(), p.global_position + Vector3.UP * 1.2, "+" + MenuPanel.money(value), Palette.COIN_GOLD, 70)
	EventBus.sfx_requested.emit("coin")
	TwistManager.register_success("tides")
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "position:y", p.position.y + 1.2, 0.3)
	tw.tween_property(p, "scale", Vector3.ONE * 0.01, 0.3)
	tw.chain().tween_callback(p.queue_free)


func pearl_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for p in _pearls:
		if is_instance_valid(p):
			out.append(p)
	return out
