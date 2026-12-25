class_name SkyDeck
extends Node3D
## Nimbus Station's floating platforms, built from the planet config's
## "sky_deck" block at startup:
##  - platforms: floor rects [x0, z0, x1, z1] with collision (baked into the
##    navmesh), checker diner flooring, a rim with a low railing, and puffy
##    clouds underneath ("ledge" widens the look past the north edge, so
##    stalls standing there don't hang over it);
##  - lanes: the crossings between platforms. Each lane gets a Jump Pad pair
##    (placed in the scene), an invisible "sky lane" collider that only the
##    navmesh sees (so robots plan routes across and fly over the gap), and a
##    captain-only blocker in the edge opening — until its Sky Bridge (if it
##    has one) is built, which replaces the jump pads with a walkway;
##  - docks: cloud piers where customers float in.
## The ORBIT EATS sign floats behind the decks, held up by two balloons.
## Captain-only colliders use physics layer 4 (value 8); the sky lanes use
## layer 5 (value 16), which the navmesh parses but nothing collides with.

const CAPTAIN_ONLY_LAYER := 8
const SKY_LANE_LAYER := 16
const FLOOR_SHADER := """
shader_type spatial;
// Soft diner checker: lower contrast, smooth (anti-aliased) square edges,
// thin seams, and drifting cloud shadows so the deck doesn't look boxy.
uniform vec4 color_a : source_color = vec4(0.94, 0.89, 0.86, 1.0);
uniform vec4 color_b : source_color = vec4(0.78, 0.67, 0.88, 1.0);
uniform vec4 seam : source_color = vec4(0.70, 0.60, 0.80, 1.0);
uniform float cell = 1.0;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz / cell;
	// Smooth checker: product of two soft square waves.
	vec2 w = fwidth(p) * 1.5;
	vec2 s = smoothstep(-w, w, sin(p * 3.14159) * 0.3);
	float k = abs(s.x - s.y);
	vec3 col = mix(color_a.rgb, color_b.rgb, k);
	// Thin seams between squares.
	vec2 f = abs(fract(p) - 0.5);
	float edge = 1.0 - smoothstep(0.46, 0.5, max(f.x, f.y));
	col = mix(seam.rgb, col, 0.75 + 0.25 * edge);
	// Drifting cloud shadows.
	float t = mod(TIME, 628.3185);
	float cloud = sin(world_pos.x * 0.5 + t * 0.2 + sin(world_pos.z * 0.45) * 1.3) * sin(world_pos.z * 0.6 - t * 0.1 + sin(world_pos.x * 0.35) * 1.2);
	col *= 0.98 + cloud * 0.03;
	ALBEDO = col;
	ROUGHNESS = 0.7;
}
"""

signal bridge_built(lane_id: String)

var platforms: Array[Rect2] = []
var platform_ids: Array[String] = []
var lanes: Array[Dictionary] = []
var _openings: Dictionary = {}  # lane_id -> Array[Node] (captain blockers)
var _bridges: Dictionary = {}   # lane_id -> Node3D (bridge root, hidden until built)
var _built: Dictionary = {}     # lane_id -> true
var _floor_mat: ShaderMaterial
var _docks: Array[Rect2] = []
var _sign: Node3D
var _t: float = 0.0


func _ready() -> void:
	add_to_group("sky_deck")
	add_to_group("navmesh_source")
	var cfg: Dictionary = BalanceDB.get_planet_value("sky_deck", {})
	_floor_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FLOOR_SHADER
	_floor_mat.shader = sh
	for p: Dictionary in cfg.get("platforms", []):
		var r: Array = p["rect"]
		var rect := Rect2(Vector2(r[0], r[1]), Vector2(float(r[2]) - float(r[0]), float(r[3]) - float(r[1])))
		platforms.append(rect)
		platform_ids.append(str(p.get("id", "")))
	for l: Dictionary in cfg.get("lanes", []):
		var lane := l.duplicate()
		lane["a3"] = Vector3(float(l["a"][0]), 0, float(l["a"][1]))
		lane["b3"] = Vector3(float(l["b"][0]), 0, float(l["b"][1]))
		lanes.append(lane)
	for d: Array in cfg.get("docks", []):
		_docks.append(Rect2(Vector2(d[0], d[1]), Vector2(float(d[2]) - float(d[0]), float(d[3]) - float(d[1]))))
	for i in platforms.size():
		_build_platform(platforms[i], i, float((cfg["platforms"][i] as Dictionary).get("ledge", 0.0)))
	for lane in lanes:
		_build_lane(lane)
	for d in _docks:
		_build_dock(d)
	_build_sign()
	_build_gate()
	EventBus.unlock_purchased.connect(func(id: String) -> void:
		for lane in lanes:
			if str(lane.get("bridge", "")) == id:
				_build_bridge(lane, true))
	for lane in lanes:
		if GameState.is_unlocked(str(lane.get("bridge", "-"))):
			_build_bridge(lane, false)


# --- Queries -------------------------------------------------------------------

## Index of the platform under `pos`, or -1 over a gap.
func platform_index(pos: Vector3, margin: float = 0.05) -> int:
	var p := Vector2(pos.x, pos.z)
	for i in platforms.size():
		if platforms[i].grow(margin).has_point(p):
			return i
	return -1


## True over open sky: not on a platform and not on a built Sky Bridge.
func is_over_gap(pos: Vector3) -> bool:
	if platform_index(pos) >= 0:
		return false
	for lane in lanes:
		if _built.has(lane["id"]) and _lane_rect(lane, 0.0).has_point(Vector2(pos.x, pos.z)):
			return false
	return true


func has_bridge(lane_id: String) -> bool:
	return _built.has(lane_id)


## The lane between two platforms (either direction), or {}.
func lane_between(pa: int, pb: int) -> Dictionary:
	for lane in lanes:
		var la := _lane_platform(lane, "a3")
		var lb := _lane_platform(lane, "b3")
		if (la == pa and lb == pb) or (la == pb and lb == pa):
			return lane
	return {}


## Where to send someone at `from` who wants to reach `to`: `to` itself when
## they're on the same platform, else the near end of the lane towards it.
func route_waypoint(from: Vector3, to: Vector3) -> Vector3:
	var pa := platform_index(from, 0.6)
	var pb := platform_index(to, 0.6)
	if pa < 0 or pb < 0 or pa == pb:
		return to
	var lane := lane_between(pa, pb)
	if lane.is_empty():
		lane = lane_between(pa, 0)  # go via the main platform
	if lane.is_empty():
		return to
	return lane["a3"] if _lane_platform(lane, "a3") == pa else lane["b3"]


func _lane_platform(lane: Dictionary, key: String) -> int:
	# Lane ends sit on platform edges: step back from the gap to find the deck.
	var a: Vector3 = lane[key]
	var other: Vector3 = lane["b3" if key == "a3" else "a3"]
	return platform_index(a + (a - other).normalized() * 0.3)


func _lane_rect(lane: Dictionary, extra: float) -> Rect2:
	var a: Vector3 = lane["a3"]
	var b: Vector3 = lane["b3"]
	var w := float(lane.get("width", 1.8))
	var r := Rect2(Vector2(minf(a.x, b.x), minf(a.z, b.z)), Vector2.ZERO)
	r = r.expand(Vector2(maxf(a.x, b.x), maxf(a.z, b.z)))
	if absf(a.x - b.x) < absf(a.z - b.z):
		return r.grow_individual(w * 0.5, extra, w * 0.5, extra)
	return r.grow_individual(extra, w * 0.5, extra, w * 0.5)


# --- Building ------------------------------------------------------------------

func _build_platform(rect: Rect2, index: int, ledge: float) -> void:
	var root := Node3D.new()
	root.name = "Platform%d" % index
	add_child(root)
	var centre := Vector3(rect.get_center().x, 0, rect.get_center().y)
	# Floor collision (navmesh source).
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(rect.size.x, 1.0, rect.size.y)
	cs.shape = shape
	cs.position = centre + Vector3(0, -0.5, 0)
	body.add_child(cs)
	root.add_child(body)
	# The slab you see: checker flooring in a purple rim with a gold band.
	var seen := rect.grow_side(SIDE_TOP, ledge)
	var mid := Vector3(seen.get_center().x, 0, seen.get_center().y)
	var flat := Vector3(-PI * 0.5, 0, 0)
	var top := PropKit.new()
	top.plate(PropKit.rounded(seen.size, 0.5, 5), 0.3, mid + Vector3(0, -0.15, 0), Color.WHITE, 0.02, 0.0, flat)
	var floor_mesh := top.commit(root, "Floor", false, false)
	floor_mesh.material_override = _floor_mat
	var k := PropKit.new()
	k.rough = 0.5
	k.plate(PropKit.rounded(seen.size + Vector2.ONE * 0.44, 0.7, 5), 0.42, mid + Vector3(0, -0.235, 0), RIM, 0.09, 0.0, flat)
	k.plate(PropKit.rounded(seen.size + Vector2.ONE * 0.5, 0.73, 5), 0.09, mid + Vector3(0, -0.25, 0), GOLD, 0.03, 0.1, flat)
	_railing(k, rect, seen)
	k.commit(root, "Rim", false, false)
	_add_clouds(root, seen, 0.0, index * 17)
	_build_edge_blockers(root, rect)


const RIM := Color("#8E63C9")
const GOLD := Color("#FFD15C")
const CREAM := Color("#EBDDF0")

## A low railing round a deck, open where lanes and docks join it.
func _railing(k: PropKit, rect: Rect2, seen: Rect2) -> void:
	var out := 0.08
	var edges := [
		[Vector2(seen.position.x, seen.position.y - out), Vector2(seen.end.x, seen.position.y - out), rect.position.y],
		[Vector2(seen.position.x, seen.end.y + out), Vector2(seen.end.x, seen.end.y + out), rect.end.y],
		[Vector2(seen.position.x - out, seen.position.y), Vector2(seen.position.x - out, seen.end.y), rect.position.x],
		[Vector2(seen.end.x + out, seen.position.y), Vector2(seen.end.x + out, seen.end.y), rect.end.x],
	]
	for e: Array in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var level := absf(a.y - b.y) < 0.01
		var edge: float = e[2]
		var gaps: Array = []
		for lane in lanes:
			for key: String in ["a3", "b3"]:
				var p: Vector3 = lane[key]
				if absf((p.z if level else p.x) - edge) < 0.05:
					var along := p.x if level else p.z
					var half := float(lane.get("width", 1.8)) * 0.5 + 0.12
					gaps.append([along - half, along + half])
		for d in _docks:
			var near := d.position.y if level else d.position.x
			var far := d.end.y if level else d.end.x
			if absf(near - edge) < 0.05 or absf(far - edge) < 0.05:
				gaps.append([d.position.x + 0.1, d.end.x - 0.1] if level else [d.position.y + 0.1, d.end.y - 0.1])
		gaps.sort_custom(func(g1: Array, g2: Array) -> bool: return g1[0] < g2[0])
		var from := (a.x if level else a.y) + 0.12
		var end := (b.x if level else b.y) - 0.12
		for g: Array in gaps + [[end, end]]:
			var to: float = minf(float(g[0]), end)
			if to > from + 0.3:
				_rail_run(k, level, a.y if level else a.x, from, to)
			from = maxf(from, float(g[1]))


func _rail_run(k: PropKit, level: bool, side: float, from: float, to: float) -> void:
	var n := maxi(1, roundi((to - from) / 1.5))
	for i in n + 1:
		var s := lerpf(from, to, float(i) / n)
		var at := Vector3(s, 0, side) if level else Vector3(side, 0, s)
		k.lathe(PackedVector2Array([Vector2(0, -0.1), Vector2(0.095, -0.1), Vector2(0.095, 0.02), Vector2(0.055, 0.08), Vector2(0.05, 0.44), Vector2(0, 0.44)]), at, CREAM, 0.0, Vector3.ZERO, 10)
		k.ball(0.085, at + Vector3(0, 0.49, 0), GOLD, Vector3.ONE, 0.1)
	for y: float in [0.4, 0.2]:
		var p0 := Vector3(from, y, side) if level else Vector3(side, y, from)
		var p1 := Vector3(to, y, side) if level else Vector3(side, y, to)
		k.tube(PackedVector3Array([p0, p1]), 0.036 if y > 0.3 else 0.024, Color("#D9C2F2"), 0.0, -1.0, true, 6)


## Soft clouds hugging the deck from below: a ring of puffs just outside each
## edge (their tops stay under the floor, so nothing pokes up onto the deck or
## the stalls), all one mesh that fades into the cloud sea further down.
func _add_clouds(root: Node3D, rect: Rect2, y: float, seed_offset: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + seed_offset
	var k := PropKit.new()
	k.detail = 0.6
	var step := 1.35
	var pts: Array = []  # [position on the edge, outward direction]
	var x := rect.position.x
	while x <= rect.end.x + 0.01:
		pts.append([Vector2(x, rect.position.y), Vector2(0, -1)])
		pts.append([Vector2(x, rect.end.y), Vector2(0, 1)])
		x += step
	var z := rect.position.y + step
	while z < rect.end.y - 0.01:
		pts.append([Vector2(rect.position.x, z), Vector2(-1, 0)])
		pts.append([Vector2(rect.end.x, z), Vector2(1, 0)])
		z += step
	for e: Array in pts:
		var edge: Vector2 = e[0]
		var out: Vector2 = e[1]
		var along := Vector2(-out.y, out.x)
		# One big puff tucked under the rim, a smaller one or two spilling out.
		var r := rng.randf_range(0.85, 1.2)
		var at := edge + out * 0.2 + along * rng.randf_range(-0.3, 0.3)
		k.ball(r, Vector3(at.x, y - 0.42 - r * 0.86, at.y), Color.WHITE, Vector3(1.0, 0.86, 1.0))
		for i in 1 + rng.randi() % 2:
			var r2 := rng.randf_range(0.5, 0.8)
			at = edge + out * rng.randf_range(0.75, 1.25) + along * rng.randf_range(-0.7, 0.7)
			k.ball(r2, Vector3(at.x, y - 0.8 - r2 * 0.8 - rng.randf_range(0.0, 0.5), at.y), Color.WHITE, Vector3(1.0, 0.84, 1.0))
	if _cloud_mat == null:
		_cloud_mat = ShaderMaterial.new()
		_cloud_mat.shader = Shader.new()
		_cloud_mat.shader.code = CLOUD_SHADER
	var bank := k.commit(root, "Clouds", false, false)
	bank.material_override = _cloud_mat


const CLOUD_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;  // lit softly below, so puffs melt together
uniform vec4 lit : source_color = vec4(1.0, 0.98, 0.99, 1.0);
uniform vec4 shade : source_color = vec4(0.80, 0.70, 0.93, 1.0);
uniform vec4 below : source_color = vec4(0.62, 0.49, 0.80, 1.0);
varying vec3 at;
varying vec3 up;
void vertex() {
	// A slow, gentle drift so the clouds feel alive.
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * 0.035 * sin(mod(TIME, 628.3185) * 0.8 + w.x * 1.3 + w.z * 0.9);
	at = w;
	up = NORMAL;
}
void fragment() {
	float sun = dot(normalize(up), normalize(vec3(-0.4, 0.8, 0.42)));
	vec3 col = mix(shade.rgb, lit.rgb, smoothstep(-0.25, 0.8, sun));
	col = mix(col, below.rgb, smoothstep(-0.9, -2.9, at.y) * 0.85);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col + vec3(1.0, 0.82, 0.86) * fres * 0.12;
}
"""
static var _cloud_mat: ShaderMaterial


## Invisible captain-only walls along the deck edges, with an opening at each
## lane end (closed by a separate blocker until the lane's bridge exists).
func _build_edge_blockers(root: Node3D, rect: Rect2) -> void:
	var edges := [
		[Vector2(rect.position.x, rect.position.y), Vector2(rect.end.x, rect.position.y)],
		[Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.end.y)],
		[Vector2(rect.position.x, rect.position.y), Vector2(rect.position.x, rect.end.y)],
		[Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x, rect.end.y)],
	]
	for e: Array in edges:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var horizontal := absf(a.y - b.y) < 0.01
		# Openings on this edge: [from, to] along the edge axis.
		var cuts: Array = []
		for lane in lanes:
			for key in ["a3", "b3"]:
				var p: Vector3 = lane[key]
				var on_edge := absf(p.z - a.y) < 0.05 if horizontal else absf(p.x - a.x) < 0.05
				var along := p.x if horizontal else p.z
				var lo := a.x if horizontal else a.y
				var hi := b.x if horizontal else b.y
				if on_edge and along > lo and along < hi:
					var w := float(lane.get("width", 1.8)) * 0.5
					cuts.append([along - w, along + w, lane["id"]])
		cuts.sort_custom(func(c1: Array, c2: Array) -> bool: return c1[0] < c2[0])
		var start := a.x if horizontal else a.y
		var finish := b.x if horizontal else b.y
		var cursor := start - 0.2
		for c: Array in cuts:
			_blocker(root, horizontal, a, cursor, float(c[0]))
			var opening := _blocker(root, horizontal, a, float(c[0]), float(c[1]))
			if not _openings.has(c[2]):
				_openings[c[2]] = []
			_openings[c[2]].append(opening)
			cursor = float(c[1])
		_blocker(root, horizontal, a, cursor, finish + 0.2)


func _blocker(root: Node3D, horizontal: bool, edge_point: Vector2, from: float, to: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = CAPTAIN_ONLY_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var length := maxf(to - from, 0.05)
	shape.size = Vector3(length, 2.0, 0.3) if horizontal else Vector3(0.3, 2.0, length)
	cs.shape = shape
	var mid := (from + to) * 0.5
	cs.position = Vector3(mid, 1.0, edge_point.y) if horizontal else Vector3(edge_point.x, 1.0, mid)
	body.add_child(cs)
	root.add_child(body)
	return body


func _build_lane(lane: Dictionary) -> void:
	# The sky lane: navmesh-only floor across the gap, so robots path over it.
	var rect := _lane_rect(lane, 0.4)
	var body := StaticBody3D.new()
	body.name = "SkyLane_" + str(lane["id"])
	body.collision_layer = SKY_LANE_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(rect.size.x, 1.0, rect.size.y)
	cs.shape = shape
	cs.position = Vector3(rect.get_center().x, -0.5, rect.get_center().y)
	body.add_child(cs)
	add_child(body)


## The Sky Bridge for a lane: walkway, railings and captain-only floor.
func _build_bridge(lane: Dictionary, animate: bool) -> void:
	var id: String = lane["id"]
	if _built.has(id):
		return
	_built[id] = true
	for blocker: Node in _openings.get(id, []):
		blocker.queue_free()
	_openings.erase(id)
	var a: Vector3 = lane["a3"]
	var b: Vector3 = lane["b3"]
	var dir := (b - a).normalized()
	var length := a.distance_to(b) + 0.6
	var width := float(lane.get("width", 1.8))
	var root := Node3D.new()
	root.name = "Bridge_" + id
	add_child(root)
	root.position = (a + b) * 0.5
	root.rotation.y = atan2(-dir.x, -dir.z)  # local -Z runs along the lane
	_bridge_look(root, width, length)
	# Captain-only floor plus side rails.
	var body := StaticBody3D.new()
	body.collision_layer = CAPTAIN_ONLY_LAYER
	body.collision_mask = 0
	for spec: Array in [[Vector3(width, 1.0, length), Vector3(0, -0.5, 0)],
			[Vector3(0.2, 2.0, length), Vector3(-width * 0.5 - 0.1, 1.0, 0)],
			[Vector3(0.2, 2.0, length), Vector3(width * 0.5 + 0.1, 1.0, 0)]]:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = spec[0]
		cs.shape = shape
		cs.position = spec[1]
		body.add_child(cs)
	root.add_child(body)
	if animate:
		root.scale = Vector3(1, 1, 0.05)
		create_tween().tween_property(root, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Juice.dust_puff(get_parent(), root.global_position, 1.4)
	bridge_built.emit(id)


## Planks between two beams, with rope rails.
func _bridge_look(root: Node3D, width: float, length: float) -> void:
	var k := PropKit.new()
	k.rough = 0.7
	for s in [-1.0, 1.0]:
		k.box(Vector3(0.16, 0.2, length), Vector3(s * (width * 0.5 - 0.02), -0.07, 0), RIM, 0.05)
	var n := maxi(3, roundi(length / 0.34))
	for i in n:
		var z := -length * 0.5 + (i + 0.5) * length / n
		k.box(Vector3(width - 0.06, 0.07, length / n - 0.045), Vector3(0, 0.005, z), Color("#E2CFE9") if i % 2 == 0 else Color("#C9ACE2"), 0.022)
	for s: float in [-1.0, 1.0]:
		var posts := 3
		for i in posts:
			var z := (float(i) / (posts - 1) - 0.5) * (length - 0.3)
			var foot := Vector3(s * (width * 0.5 + 0.02), 0, z)
			k.lathe(PackedVector2Array([Vector2(0, -0.1), Vector2(0.09, -0.1), Vector2(0.09, 0.05), Vector2(0.05, 0.1), Vector2(0.045, 0.62), Vector2(0, 0.62)]), foot, CREAM, 0.0, Vector3.ZERO, 10)
			k.ball(0.085, foot + Vector3(0, 0.67, 0), GOLD, Vector3.ONE, 0.1)
			if i > 0:   # the rope sags between posts
				var before := foot - Vector3(0, 0, (length - 0.3) / (posts - 1))
				k.tube(PackedVector3Array([before + Vector3(0, 0.56, 0), (before + foot) * 0.5 + Vector3(0, 0.42, 0), foot + Vector3(0, 0.56, 0)]), 0.032, Color("#FF8FB0"))
	k.commit(root, "Look", true, false)


## A plank pier where customers float in (visual only).
func _build_dock(rect: Rect2) -> void:
	var root := Node3D.new()
	root.name = "Dock"
	add_child(root)
	var k := PropKit.new()
	k.rough = 0.75
	var mid := Vector3(rect.get_center().x, 0, rect.get_center().y)
	k.plate(PropKit.rounded(rect.size + Vector2.ONE * 0.2, 0.4), 0.2, mid + Vector3(0, -0.2, 0), RIM, 0.06, 0.0, Vector3(-PI * 0.5, 0, 0))
	# Planks run across the way people walk.
	var south := rect.size.x > rect.size.y and rect.position.y > 5.0
	var run := rect.size.y if south else rect.size.x
	var n := roundi(run / 0.46)
	for i in n:
		var s := (i + 0.5) * run / n
		var tone := [Color("#D9C1E8"), Color("#C8AADF"), Color("#D1B6E4")][i % 3] as Color
		if south:
			k.box(Vector3(rect.size.x - 0.12, 0.08, run / n - 0.05), Vector3(mid.x, -0.07, rect.position.y + s), tone, 0.025)
		else:
			k.box(Vector3(run / n - 0.05, 0.08, rect.size.y - 0.12), Vector3(rect.position.x + s, -0.07, mid.z), tone, 0.025)
	# A lamp on each outer corner.
	var corners: Array[Vector2] = [Vector2(rect.position.x, rect.end.y), rect.end]
	if not south:
		var x := rect.position.x if mid.x < 0.0 else rect.end.x
		corners = [Vector2(x, rect.position.y), Vector2(x, rect.end.y)]
	for c in corners:
		var at := Vector3(lerpf(c.x, mid.x, 0.04), 0, lerpf(c.y, mid.z, 0.05))
		k.lathe(PackedVector2Array([Vector2(0, -0.1), Vector2(0.17, -0.1), Vector2(0.15, 0.06), Vector2(0.06, 0.14), Vector2(0.05, 1.15), Vector2(0, 1.15)]), at, CREAM)
		k.ball(0.19, at + Vector3(0, 1.28, 0), Color("#FFE08A"), Vector3.ONE, 0.8)
		k.lathe(PackedVector2Array([Vector2(0, 1.42), Vector2(0.2, 1.42), Vector2(0.1, 1.54), Vector2(0, 1.6)]), at, RIM)
	k.commit(root, "Pier", false, false)
	_add_clouds(root, rect, -0.1, int(rect.position.x * 3.0))


## The sign floats behind the gap between the upper decks, on two balloons.
func _build_sign() -> void:
	if platforms.is_empty():
		return
	_sign = Node3D.new()
	_sign.name = "NeonSign"
	_sign.position = SIGN_AT
	add_child(_sign)
	var w := GlassWalls.sign_board(_sign, GlassWalls.STYLES["gas"])
	var k := PropKit.new()
	for s: float in [-1.0, 1.0]:
		var colors: Array[Color] = [Color("#FF7FA6") if s < 0.0 else Color("#7FC8F2"), Color("#FFF6E8")]
		k.push(Vector3(s * (w * 0.5 + 0.12), 0.15, -0.15), Vector3(0, 0, -s * 0.1))
		k.gores(PackedVector2Array([Vector2(0.03, 0.62), Vector2(0.2, 0.76), Vector2(0.44, 1.06), Vector2(0.54, 1.38), Vector2(0.47, 1.7), Vector2(0.27, 1.92), Vector2(0, 2.0)]), 10, Vector3.ZERO, colors, Vector3.ZERO, 0.1)
		k.lathe(PackedVector2Array([Vector2(0, 0.52), Vector2(0.09, 0.52), Vector2(0.03, 0.64), Vector2(0, 0.64)]), Vector3.ZERO, GOLD)
		k.tube(PackedVector3Array([Vector3(0, 0.54, 0), Vector3(-s * 0.05, 0.05, 0.02)]), 0.022, CREAM, 0.0, -1.0, true)
		k.pop()
	k.commit(_sign, "Balloons", false, false)


const SIGN_AT := Vector3(0, 2.2, -12.0)


## The way in from the main pier.
func _build_gate() -> void:
	for d in _docks:
		if d.position.y > 5.0:
			var root := Node3D.new()
			root.name = "Gate"
			root.position = Vector3(0, 0, d.position.y - 0.1)
			add_child(root)
			GlassWalls.gate(root, GlassWalls.STYLES["gas"])


func _process(delta: float) -> void:
	if _sign == null or bool(GameState.get_setting("reduce_motion", false)):
		return
	_t += delta
	_sign.position = SIGN_AT + Vector3(0, sin(_t * 1.1) * 0.07, 0)
	_sign.rotation.z = sin(_t * 0.8) * 0.012
