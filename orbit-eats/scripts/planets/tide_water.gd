class_name TideWater
extends Node3D
## Coral Cove's tide (planet_coral.json "tides"). The whole diner floor
## floods on a slow cycle: Low tide → Rising (the water creeps in, warning)
## → High tide (wade at `slow` × speed anywhere off the boardwalks) → Ebb.
## The boardwalks are raised plank paths ("from"/"to") and decks ("rect")
## that stay dry; the starting ones are there from the first visit and the
## "tides_N" unlocks lay more. Planks are cut to fit where walks meet, so no
## two ever overlap, and everyone steps up onto them (floor_height).
## When the tide goes out it leaves pearls on the sand for the captain to
## scoop up (they wash away at the next high tide).
##
##   "tides": {"slow": 0.5, "low_time": 14, "rise_time": 4, "high_time": 9, "ebb_time": 3,
##             "boardwalks": [{"from": [x, z], "to": [x, z], "width": 1.6, "unlock": ""},
##                            {"rect": [x0, z0, x1, z1], "unlock": "tides_1"}, ...],
##             "pearl_spots": [[x, z], ...], "pearls": 3, "pearl_value": 0.6}
## pearl_value is a multiple of the planet's first food price, upgrades included.

enum Phase { LOW, RISING, HIGH, EBB }

const HIGH_WATER := 0.045   # the water's height at high tide: under the planks and the stalls' platforms
const DECK_TOP := 0.11
const PLANK := 0.045        # thickness
const WOOD := ["#C99C68", "#B98850", "#D6AC78", "#AE7D4A", "#C39257"]
const BEAM := "#7D5636"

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
var _walks: Array[Dictionary] = []   # {area: PackedVector2Array, along: Vector2, unlock, built}
var _pearls: Array[Node3D] = []
var _captain: Node3D
var _ripple_t: float = 0.0
var _spin_t: float = 0.0


func _ready() -> void:
	add_to_group("tide_water")
	cfg = BalanceDB.get_planet_value("tides", {})
	for w: Dictionary in cfg.get("boardwalks", []):
		_walks.append(_read_walk(w))
	_build_water()
	for i in _walks.size():
		if _walk_open(i):
			_build_walk(i, false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void:
		for i in _walks.size():
			if not _walks[i]["built"] and _walk_open(i):
				_build_walk(i, true))
	_captain = get_parent().get_node_or_null("Captain")


## A walk's outline on the floor (x, z) and which way it runs.
static func _read_walk(w: Dictionary) -> Dictionary:
	var out := {"unlock": str(w.get("unlock", "")), "built": false, "deck": w.has("rect")}
	if w.has("rect"):
		var r: Array = w["rect"]
		var a := Vector2(float(r[0]), float(r[1]))
		var b := Vector2(float(r[2]), float(r[3]))
		out["area"] = PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])
		out["along"] = Vector2.RIGHT
		return out
	var from := Vector2(float(w["from"][0]), float(w["from"][1]))
	var to := Vector2(float(w["to"][0]), float(w["to"][1]))
	var half := float(w.get("width", 1.6)) * 0.5
	var along := (to - from).normalized()
	var side := along.orthogonal() * half
	from -= along * half * 0.5
	to += along * half * 0.5
	out["area"] = PackedVector2Array([from + side, to + side, to - side, from - side])
	out["along"] = along
	return out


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
	_water.position.y = lerpf(0.008, HIGH_WATER, level)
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
		if w["built"] and Geometry2D.is_point_in_polygon(p, w["area"]):
			return true
	return false


## How high the floor is there: everyone's feet go on top of the planks.
func floor_height(world_pos: Vector3) -> float:
	return DECK_TOP if on_boardwalk(world_pos) else 0.0


func floor_half() -> Vector2:
	return Vector2(10, 8)


func built_walks() -> int:
	var n := 0
	for w in _walks:
		if w["built"]:
			n += 1
	return n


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


## Lays walk `i`: planks cut to fit round the walks that are already there,
## beams under the edges and mooring posts along them. One mesh.
func _build_walk(i: int, animate: bool) -> void:
	var w: Dictionary = _walks[i]
	var laid: Array[PackedVector2Array] = []
	for other in _walks:
		if other["built"]:
			laid.append(other["area"])
	w["built"] = true
	var area: PackedVector2Array = w["area"]
	var mid := (area[0] + area[2]) * 0.5
	var k := PropKit.new()
	k.rough = 0.95
	for board: Array in (_deck_boards(area) if w["deck"] else _walk_boards(area, w["along"])):
		var pieces: Array[PackedVector2Array] = [board[0]]
		for l in laid:
			var left: Array[PackedVector2Array] = []
			for piece in pieces:
				left.append_array(Geometry2D.clip_polygons(piece, l))
			pieces = left
		for piece in pieces:
			if piece.size() >= 3 and _area_of(piece) > 0.015:
				var local := PackedVector2Array()
				for p in piece:
					local.append((p - mid).snapped(Vector2(0.001, 0.001)))
				k.plate(local, PLANK, Vector3(0, DECK_TOP - PLANK * 0.5, 0), Color(str(board[1])), 0.008, 0.0, Vector3(PI * 0.5, 0, 0))
	_edges(k, area, mid, laid)
	var root := k.commit(self, "Boardwalk%d" % i, false, false)
	root.position = Vector3(mid.x, 0, mid.y)
	if animate:
		Juice.drop_in(root, 1.2)
		EventBus.sfx_requested.emit("thud")


static func _area_of(poly: PackedVector2Array) -> float:
	var sum := 0.0
	for i in poly.size():
		sum += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(sum) * 0.5


## Short planks across a path, their ends a little uneven.
static func _walk_boards(area: PackedVector2Array, along: Vector2) -> Array:
	var out := []
	var side := (area[0] - area[3]) * 0.5
	var from := (area[0] + area[3]) * 0.5
	var length := area[0].distance_to(area[1])
	var n := maxi(1, roundi(length / 0.36))
	var step := length / n
	for j in n:
		var a := from + along * (j * step + 0.012)
		var b := from + along * ((j + 1) * step - 0.012)
		var s0 := side * (1.0 + 0.045 * sin(j * 2.7))
		var s1 := side * (1.0 + 0.045 * sin(j * 4.1 + 1.0))
		out.append([PackedVector2Array([a + s0, b + s0, b - s1, a - s1]), WOOD[(j * 3) % WOOD.size()]])
	return out


## Long boards in staggered rows inside a darker frame.
static func _deck_boards(area: PackedVector2Array) -> Array:
	var out := []
	var a := area[0]
	var b := area[2]
	var f := 0.2
	for r: Rect2 in [Rect2(a.x, a.y, b.x - a.x, f), Rect2(a.x, b.y - f, b.x - a.x, f),
			Rect2(a.x, a.y + f, f, b.y - a.y - f * 2.0), Rect2(b.x - f, a.y + f, f, b.y - a.y - f * 2.0)]:
		out.append([_rect_poly(r.grow(-0.008)), "#A06F3F"])
	var inner := Rect2(a + Vector2(f, f), b - a - Vector2(f, f) * 2.0)
	var rows := roundi(inner.size.y / 0.36)
	var h := inner.size.y / rows
	for j in rows:
		var cuts := [0.0, 0.34 + 0.32 * float((j * 5) % 3) * 0.5, 1.0]
		for c in 2:
			var x0 := inner.position.x + inner.size.x * float(cuts[c])
			var x1 := inner.position.x + inner.size.x * float(cuts[c + 1])
			out.append([_rect_poly(Rect2(x0, inner.position.y + j * h, x1 - x0, h).grow(-0.012)), WOOD[(j * 2 + c * 3) % WOOD.size()]])
	return out


static func _rect_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## Beams under the long edges, and mooring posts where no other walk (built
## or still to come) crosses the edge.
func _edges(k: PropKit, area: PackedVector2Array, mid: Vector2, laid: Array[PackedVector2Array]) -> void:
	for e in 4:
		var a := area[e]
		var b := area[(e + 1) % 4]
		var length := a.distance_to(b)
		if length < 2.0:
			continue
		var dir := (b - a) / length
		var inwards := (mid - (a + b) * 0.5).normalized()
		var c := (a + b) * 0.5 - mid + inwards * 0.09
		k.box(Vector3(0.1, DECK_TOP - PLANK - 0.004, length - 0.06), Vector3(c.x, (DECK_TOP - PLANK) * 0.5, c.y), Color(BEAM), 0.0, 0.0, Vector3(0, atan2(dir.x, dir.y), 0))
		var posts := maxi(1, roundi(length / 2.5))
		for j in posts + 1:
			var p := a + dir * lerpf(0.1, length - 0.1, float(j) / posts) - inwards * 0.03
			var clear := true
			for other in _walks:
				if other["area"] != area and not Geometry2D.offset_polygon(other["area"], 0.12).is_empty() \
						and Geometry2D.is_point_in_polygon(p, Geometry2D.offset_polygon(other["area"], 0.12)[0]):
					clear = false
			if clear:
				var at := Vector3(p.x - mid.x, 0, p.y - mid.y)
				k.cyl(0.085, 0.075, 0.24, at + Vector3(0, 0.12, 0), Color(BEAM), 0.0, Vector3.ZERO, 0.02, 9)
				k.torus(0.08, 0.016, at + Vector3(0, 0.17, 0), Color("#F1E2C0"))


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
	r.global_position = _captain.global_position + Vector3(0, HIGH_WATER + 0.03, 0)
	r.scale = Vector3(1, 0.2, 1)
	var tw := r.create_tween().set_parallel()
	tw.tween_property(r, "scale", Vector3(2.6, 0.2, 2.6), 0.7)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.chain().tween_callback(r.queue_free)


# --- Pearls ------------------------------------------------------------------

func pearl_value() -> int:
	var prods: Array = BalanceDB.get_planet_value("products", [])
	var base := Economy.order_value([str(prods[0]["id"])]) if not prods.is_empty() else 100.0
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
	PropKit.place(PropKit.cached("coral_clam", _draw_clam), root, "Clam", false)
	var gem := PropKit.place(PropKit.cached("coral_pearl", func(k: PropKit) -> void:
		k.rough = 0.15
		k.ball(0.105, Vector3.ZERO, Color("#FFF9F2"), Vector3.ONE, 0.35)
		k.ball(0.03, Vector3(-0.035, 0.05, 0.075), Color.WHITE, Vector3.ONE, 1.0), false), root, "Gem", false)
	gem.position = Vector3(0, 0.17, 0.04)
	root.scale = Vector3.ONE * 0.01
	root.create_tween().tween_property(root, "scale", Vector3.ONE * 1.2, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


## An open scallop: two ridged fans joined at the back, a dark inside.
static func _draw_clam(k: PropKit) -> void:
	for half in 2:
		if half == 0:
			k.push(Vector3(0, 0.05, -0.2))
		else:
			k.push(Vector3(0, 0.09, -0.2), Vector3(-1.15, 0, 0))
		var out := Color("#FF9E8C") if half == 1 else Color("#F48C7F")
		for i in 7:
			var a := (i - 3) * 0.3
			var reach := 0.24 - 0.012 * absf(i - 3)
			k.ball(0.075, Vector3(sin(a) * reach, 0.0, cos(a) * reach), out.lerp(Color("#FFE0D2"), 0.55 * float(i % 2)), Vector3(0.8, 0.45, 2.5), 0.0, Vector3(0, a, 0))
		k.ball(0.17, Vector3(0, 0.035, 0.24), Color("#FFE9DF"), Vector3(1.15, 0.2, 1.1))
		k.pop()
	k.ball(0.07, Vector3(0, 0.07, -0.22), Color("#D96F63"), Vector3(1.8, 0.8, 0.8))


func _update_pearls(delta: float) -> void:
	_spin_t += delta
	for p in _pearls:
		if not is_instance_valid(p):
			continue
		var gem := p.get_node_or_null("Gem") as Node3D
		if gem:
			gem.position.y = 0.17 + sin(_spin_t * 3.0 + p.position.x) * 0.02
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
