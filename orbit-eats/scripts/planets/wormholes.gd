class_name Wormholes
extends Node3D
## Event Horizon's twist (planet_horizon.json "wormholes"). Wormhole portals
## stand around the station. Step into one and you pop out of its partner
## (same colour) across the room. Every so often the black hole's pull
## reshuffles which portals are paired: they flicker first, then change
## colour. The "wormholes_N" unlocks open more portals; the last is the
## Stabiliser, which stops the reshuffling.
##
##   "wormholes": {"shuffle_every": 25, "warn": 2.5, "radius": 0.6, "cooldown": 1.0,
##                 "portals": [{"pos": [x, z], "unlock": ""}, ...], "stabiliser": "wormholes_4"}

const COLORS := [Color("#FF6B6B"), Color("#4CC9F0"), Color("#B5E48C"), Color("#FFD166"), Color("#C77DFF")]

var cfg: Dictionary = {}
var _portals: Array[Dictionary] = []   # {pos, unlock, node, open}
var _pairs: Dictionary = {}            # portal index -> partner index
var _captain: Captain
var _cool: float = 0.0
var _t_shuffle: float = 0.0
var warning: bool = false
var _t: float = 0.0


func _ready() -> void:
	add_to_group("wormholes")
	cfg = BalanceDB.get_planet_value("wormholes", {})
	_captain = get_parent().get_node_or_null("Captain") as Captain
	for p: Dictionary in cfg.get("portals", []):
		var a: Array = p["pos"]
		_portals.append({"pos": Vector3(float(a[0]), 0, float(a[1])), "unlock": str(p.get("unlock", "")), "node": null, "open": false})
	_refresh(false)
	EventBus.unlock_purchased.connect(func(_id: String) -> void: _refresh(true))


func open_count() -> int:
	var n := 0
	for p in _portals:
		if p["open"]:
			n += 1
	return n


func stable() -> bool:
	var s := str(cfg.get("stabiliser", ""))
	return not s.is_empty() and GameState.is_unlocked(s)


func partner_of(i: int) -> int:
	return int(_pairs.get(i, -1))


func portal_position(i: int) -> Vector3:
	return _portals[i]["pos"]


# --- Portals ---------------------------------------------------------------------

func _refresh(animate: bool) -> void:
	var changed := false
	for p in _portals:
		if p["open"]:
			continue
		var u := str(p["unlock"])
		if u.is_empty() or GameState.is_unlocked(u):
			p["open"] = true
			var node := _make_portal()
			add_child(node)
			node.global_position = p["pos"]
			p["node"] = node
			changed = true
			if animate:
				Juice.drop_in(node, 0.7)
	if changed:
		_pair_in_order()


## Pairs open portals 0-1, 2-3, ... (a fresh, predictable layout).
func _pair_in_order() -> void:
	var open: Array[int] = []
	for i in _portals.size():
		if _portals[i]["open"]:
			open.append(i)
	_apply_pairs(open)


func _apply_pairs(order: Array[int]) -> void:
	_pairs.clear()
	var k := 0
	while k + 1 < order.size():
		_pairs[order[k]] = order[k + 1]
		_pairs[order[k + 1]] = order[k]
		_color(order[k], COLORS[(k / 2) % COLORS.size()])
		_color(order[k + 1], COLORS[(k / 2) % COLORS.size()])
		k += 2
	if k < order.size():  # odd one out stays dark
		_color(order[k], Color("#495057"))


func _color(i: int, c: Color) -> void:
	var node: Node3D = _portals[i]["node"]
	if node == null:
		return
	var ring := node.get_node("Ring") as MeshInstance3D
	(ring.material_override as StandardMaterial3D).emission = c
	(ring.material_override as StandardMaterial3D).albedo_color = c
	var swirl := node.get_node("Swirl") as MeshInstance3D
	(swirl.material_override as ShaderMaterial).set_shader_parameter("tint", c)
	node.set_meta("color", c)


## Shuffle the pairs (the black hole tugs at them).
func shuffle() -> void:
	var open: Array[int] = []
	for i in _portals.size():
		if _portals[i]["open"]:
			open.append(i)
	if open.size() < 4:
		return  # one pair: nothing to swap
	var old := _pairs.duplicate()
	for attempt in 6:
		open.shuffle()
		var same := true
		for k in range(0, open.size() - 1, 2):
			if int(old.get(open[k], -1)) != open[k + 1]:
				same = false
		if not same:
			break
	_apply_pairs(open)
	EventBus.sfx_requested.emit("whoosh" if ResourceLoader.exists("res://assets/audio/sfx/whoosh.wav") else "jump")


const SWIRL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.3, 0.8, 1.0, 1.0);
void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float a = atan(p.y, p.x);
	float s = sin(a * 3.0 + r * 10.0 - TIME * 5.0) * 0.5 + 0.5;
	float disc = smoothstep(1.0, 0.85, r);
	ALBEDO = tint.rgb * disc * (0.35 + 0.65 * s) * (1.2 - r) + vec3(1.0) * smoothstep(0.25, 0.0, r) * 0.6;
}
"""


func _make_portal() -> Node3D:
	var root := Node3D.new()
	root.name = "Portal"
	var base := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.7
	cm.bottom_radius = 0.8
	cm.height = 0.1
	base.mesh = cm
	base.material_override = Palette.mat(Color("#2B2D42"), 0.0, 0.3)
	base.position.y = 0.05
	root.add_child(base)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.62
	tm.outer_radius = 0.74
	ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.emission_enabled = true
	rm.emission_energy_multiplier = 2.2
	rm.albedo_color = Color.WHITE
	ring.material_override = rm
	ring.rotation.x = PI * 0.5
	ring.position.y = 0.85
	root.add_child(ring)
	var swirl := MeshInstance3D.new()
	swirl.name = "Swirl"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.3, 1.3)
	swirl.mesh = qm
	var sh := Shader.new()
	sh.code = SWIRL_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	swirl.material_override = sm
	swirl.position.y = 0.85
	root.add_child(swirl)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


# --- Teleporting -----------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_cool = maxf(0.0, _cool - delta)
	for p in _portals:
		var n: Node3D = p["node"]
		if n:
			var ring := n.get_node("Ring") as Node3D
			ring.rotation.y += delta * 1.5
			n.get_node("Swirl").visible = not warning or int(_t * 8.0) % 2 == 0
			# Face the swirl toward the camera's side (south).
			(n.get_node("Swirl") as Node3D).rotation.y = 0.0
	if not stable():
		_t_shuffle += delta
		var every := float(cfg.get("shuffle_every", 25.0))
		warning = _t_shuffle >= every - float(cfg.get("warn", 2.5))
		if _t_shuffle >= every:
			_t_shuffle = 0.0
			warning = false
			shuffle()
	else:
		warning = false
	if _captain == null or not is_instance_valid(_captain) or _captain.jumping or _cool > 0.0:
		return
	var i := portal_at(_captain.global_position)
	if i >= 0 and partner_of(i) >= 0:
		teleport(i)


func portal_at(pos: Vector3) -> int:
	for i in _portals.size():
		if not _portals[i]["open"]:
			continue
		var c: Vector3 = _portals[i]["pos"]
		if Vector2(pos.x - c.x, pos.z - c.z).length() < float(cfg.get("radius", 0.6)):
			return i
	return -1


## Pop the captain out of portal `i`'s partner, a step toward the room's middle.
func teleport(i: int) -> void:
	var j := partner_of(i)
	if j < 0:
		return
	var out: Vector3 = _portals[j]["pos"]
	var step := Vector3(-out.x, 0, -out.z).normalized() * 1.0
	_captain.global_position = Vector3(out.x, _captain.global_position.y, out.z) + step
	_captain.velocity = Vector3.ZERO
	_cool = float(cfg.get("cooldown", 1.0))
	TwistFx.first_contact("wormholes", cfg, _captain)
	TwistManager.register_success("wormholes")
	EventBus.camera_shake.emit(0.05)
