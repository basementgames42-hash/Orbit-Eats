class_name SkyDeck
extends Node3D
## Nimbus Station's floating platforms, built from the planet config's
## "sky_deck" block at startup:
##  - platforms: floor rects [x0, z0, x1, z1] with collision (baked into the
##    navmesh), checker diner flooring, a trim and puffy clouds underneath;
##  - lanes: the crossings between platforms. Each lane gets a Jump Pad pair
##    (placed in the scene), an invisible "sky lane" collider that only the
##    navmesh sees (so robots plan routes across and fly over the gap), and a
##    captain-only blocker in the edge opening — until its Sky Bridge (if it
##    has one) is built, which replaces the jump pads with a walkway;
##  - docks: cloud piers where customers float in.
## Captain-only colliders use physics layer 4 (value 8); the sky lanes use
## layer 5 (value 16), which the navmesh parses but nothing collides with.

const CAPTAIN_ONLY_LAYER := 8
const SKY_LANE_LAYER := 16
const FLOOR_SHADER := """
shader_type spatial;
// Soft diner checker: lower contrast, smooth (anti-aliased) square edges,
// thin seams, and drifting cloud shadows so the deck doesn't look boxy.
uniform vec4 color_a : source_color = vec4(0.99, 0.95, 0.89, 1.0);
uniform vec4 color_b : source_color = vec4(0.82, 0.73, 0.90, 1.0);
uniform vec4 seam : source_color = vec4(0.70, 0.60, 0.80, 1.0);
uniform float cell = 1.0;
varying vec3 world_pos;
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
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
	float cloud = noise(world_pos.xz * 0.12 + vec2(TIME * 0.02, TIME * 0.01));
	col *= 0.93 + cloud * 0.1;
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
	for i in platforms.size():
		_build_platform(platforms[i], i)
	for lane in lanes:
		_build_lane(lane)
	for d: Array in cfg.get("docks", []):
		_build_dock(Rect2(Vector2(d[0], d[1]), Vector2(float(d[2]) - float(d[0]), float(d[3]) - float(d[1]))))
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

func _build_platform(rect: Rect2, index: int) -> void:
	var root := Node3D.new()
	root.name = "Platform%d" % index
	add_child(root)
	var centre := Vector3(rect.get_center().x, 0, rect.get_center().y)
	# Floor collision (navmesh source) and checker flooring.
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(rect.size.x, 1.0, rect.size.y)
	cs.shape = shape
	cs.position = centre + Vector3(0, -0.5, 0)
	body.add_child(cs)
	root.add_child(body)
	var top := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(rect.size.x, 0.3, rect.size.y)
	top.mesh = bm
	top.material_override = _floor_mat
	top.position = centre + Vector3(0, -0.15, 0)
	root.add_child(top)
	# Diner-red trim around the deck.
	var trim := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(rect.size.x + 0.3, 0.32, rect.size.y + 0.3)
	trim.mesh = tm
	trim.material_override = Palette.mat(Palette.DINER_RED)
	trim.position = centre + Vector3(0, -0.2, 0)
	root.add_child(trim)
	_add_clouds(root, rect, 0.0, index * 17)
	_build_edge_blockers(root, rect)


## Puffy clouds under and around a deck.
func _add_clouds(root: Node3D, rect: Rect2, y: float, seed_offset: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + seed_offset
	var step := 2.2
	var perimeter: Array[Vector2] = []
	var x := rect.position.x
	while x <= rect.end.x + 0.01:
		perimeter.append(Vector2(x, rect.position.y))
		perimeter.append(Vector2(x, rect.end.y))
		x += step
	var z := rect.position.y + step
	while z < rect.end.y - 0.01:
		perimeter.append(Vector2(rect.position.x, z))
		perimeter.append(Vector2(rect.end.x, z))
		z += step
	for p in perimeter:
		var c := _cloud(rng.randf_range(0.9, 1.5))
		c.position = Vector3(p.x + rng.randf_range(-0.4, 0.4), y - rng.randf_range(0.45, 0.8), p.y + rng.randf_range(-0.4, 0.4))
		c.rotation.y = rng.randf() * TAU
		root.add_child(c)
	# A big soft cloud bank underneath.
	var under := _cloud(1.0)
	under.scale = Vector3(rect.size.x * 0.55, 1.4, rect.size.y * 0.55)
	under.position = Vector3(rect.get_center().x, y - 1.3, rect.get_center().y)
	root.add_child(under)


func _cloud(size: float) -> Node3D:
	var art := ModelFactory.glb("cloud_puff")
	if art:
		art.scale = Vector3.ONE * size
		return art
	var root := Node3D.new()
	var col := Color(0.97, 0.94, 1.0)
	for o: Vector3 in [Vector3.ZERO, Vector3(0.5, -0.1, 0.2), Vector3(-0.45, -0.12, -0.15)]:
		var s := SphereMesh.new()
		s.radius = 0.6 * size
		s.height = 0.9 * size
		s.radial_segments = 10
		s.rings = 5
		var mi := MeshInstance3D.new()
		mi.mesh = s
		mi.material_override = Palette.mat(col)
		mi.position = o * size
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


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
	var art := ModelFactory.glb("sky_bridge")
	if art:
		art.scale = Vector3(width / 1.8, 1, length / 3.0)
		root.add_child(art)
	else:
		root.add_child(_bridge_greybox(width, length))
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


func _bridge_greybox(width: float, length: float) -> Node3D:
	var root := Node3D.new()
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(width, 0.2, length)
	deck.mesh = dm
	deck.material_override = Palette.mat(Palette.CREAM)
	deck.position.y = -0.1
	root.add_child(deck)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.08, 0.08, length)
		rail.mesh = rm
		rail.material_override = Palette.mat(Palette.CHROME)
		rail.position = Vector3(side * width * 0.5, 0.8, 0)
		root.add_child(rail)
		for k in 4:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.08, 0.8, 0.08)
			post.mesh = pm
			post.material_override = Palette.mat(Palette.CHROME)
			post.position = Vector3(side * width * 0.5, 0.4, -length * 0.5 + length * (k + 0.5) / 4.0)
			root.add_child(post)
	return root


## A cloud pier where customers float in (visual only).
func _build_dock(rect: Rect2) -> void:
	var root := Node3D.new()
	root.name = "Dock"
	add_child(root)
	var top := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(rect.size.x, 0.25, rect.size.y)
	top.mesh = bm
	top.material_override = Palette.mat(Palette.CLOUD_LILAC)
	top.position = Vector3(rect.get_center().x, -0.18, rect.get_center().y)
	root.add_child(top)
	_add_clouds(root, rect, -0.1, int(rect.position.x * 3.0))
