class_name PlanetDecor
extends Node3D
## Scenery around the diner for planets 5+, from the planet config:
##   "decor": {"props": [{"kind": "coral", "color": "#FF7F7F", "accent": ...}, ...],
##             "lights": "#hex" (optional glowing bits)}
## Props are placed on fixed spots outside the walls (behind the back wall
## and down both sides, clear of the entrance), cycling through the list.
## Kinds: coral, kelp, dune, cactus, crystal, mushroom, pylon, gear, candy,
## rock, tree, spire, bubble, ring. No colliders: it's scenery.

const SPOTS := [
	Vector3(-6.5, 0, -11.0), Vector3(-1.5, 0, -12.5), Vector3(4.5, 0, -11.5), Vector3(9.5, 0, -10.5),
	Vector3(-12.0, 0, -8.0), Vector3(13.0, 0, -6.0), Vector3(-13.5, 0, -1.0), Vector3(12.5, 0, 1.5),
	Vector3(-12.5, 0, 5.5), Vector3(13.5, 0, 7.0), Vector3(-10.5, 0, -12.0), Vector3(1.5, 0, -15.0),
]

var _spinners: Array[Node3D] = []
var _bobbers: Array[Node3D] = []
var _t: float = 0.0
var _calm: bool = false


func _ready() -> void:
	_calm = bool(GameState.get_setting("reduce_motion", false))
	var cfg: Dictionary = BalanceDB.get_planet_value("decor", {})
	var props: Array = cfg.get("props", [])
	if props.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(BalanceDB.current_planet_id)
	for i in SPOTS.size():
		var spec: Dictionary = props[i % props.size()]
		var node := _build(str(spec.get("kind", "rock")), Color(str(spec.get("color", "#8A93A6"))),
			Color(str(spec.get("accent", spec.get("color", "#FFFFFF")))), rng)
		node.position = SPOTS[i]
		node.rotation.y = rng.randf() * TAU
		var s := rng.randf_range(0.85, 1.25)
		node.scale = Vector3.ONE * s
		add_child(node)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	if _calm:
		return
	_t += delta
	for s in _spinners:
		s.rotation.y += delta * 0.6
	for i in _bobbers.size():
		_bobbers[i].position.y = _bobbers[i].get_meta("base_y", 0.0) + sin(_t * 1.5 + i) * 0.25


func _build(kind: String, col: Color, acc: Color, rng: RandomNumberGenerator) -> Node3D:
	var n := Node3D.new()
	n.name = kind.capitalize()
	match kind:
		"coral":
			for k in 5:
				var a := rng.randf() * TAU
				var h := rng.randf_range(0.8, 2.0)
				var br := ToyBuilder.cyl(0.12, h, col if k % 2 == 0 else acc, Vector3(cos(a) * 0.35, h * 0.5, sin(a) * 0.35), 0.06, 8)
				br.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				n.add_child(br)
				n.add_child(ToyBuilder.ball(0.13, acc.lightened(0.2), br.position + Vector3(0, h * 0.5, 0)))
		"kelp":
			for k in 3:
				var x := (k - 1) * 0.4
				for j in 4:
					n.add_child(ToyBuilder.ball(0.18, col.darkened(0.08 * j), Vector3(x + sin(j * 1.3 + k) * 0.12, 0.3 + j * 0.45, 0), 1.4))
		"dune":
			var d := ToyBuilder.ball(2.2, col, Vector3(0, -0.6, 0), 0.5)
			d.scale = Vector3(1.6, 1.0, 1.0)
			n.add_child(d)
		"cactus":
			n.add_child(ToyBuilder.cyl(0.25, 1.8, col, Vector3(0, 0.9, 0)))
			n.add_child(ToyBuilder.ball(0.25, col, Vector3(0, 1.8, 0)))
			n.add_child(ToyBuilder.cyl(0.14, 0.7, col, Vector3(0.45, 1.2, 0)))
			n.add_child(ToyBuilder.box(Vector3(0.5, 0.2, 0.2), col, Vector3(0.25, 0.9, 0)))
			n.add_child(ToyBuilder.ball(0.1, acc, Vector3(0, 2.05, 0), 1.0, 0.6))
		"crystal":
			for k in 4:
				var h := rng.randf_range(0.8, 2.4)
				var c := ToyBuilder.cyl(0.25, h, col if k % 2 == 0 else acc, Vector3(rng.randf_range(-0.5, 0.5), h * 0.5, rng.randf_range(-0.5, 0.5)), 0.0, 5)
				c.material_override = Palette.mat(col if k % 2 == 0 else acc, 0.9)
				c.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
				n.add_child(c)
		"mushroom":
			n.add_child(ToyBuilder.cyl(0.18, 1.2, Color("#FFF4E0"), Vector3(0, 0.6, 0), 0.14))
			var cap := ToyBuilder.ball(0.8, col, Vector3(0, 1.3, 0), 0.55)
			n.add_child(cap)
			for k in 5:
				var a := TAU * k / 5.0
				n.add_child(ToyBuilder.ball(0.12, acc, Vector3(cos(a) * 0.45, 1.48, sin(a) * 0.45), 0.5, 0.4))
		"pylon":
			n.add_child(ToyBuilder.cyl(0.35, 0.3, Color("#2B2D42"), Vector3(0, 0.15, 0)))
			n.add_child(ToyBuilder.cyl(0.08, 2.6, col, Vector3(0, 1.6, 0)))
			for k in 3:
				var tor := TorusMesh.new()
				tor.inner_radius = 0.18
				tor.outer_radius = 0.26
				tor.rings = 14
				tor.ring_segments = 6
				var ring := MeshInstance3D.new()
				ring.mesh = tor
				ring.material_override = Palette.mat(col, 0.3)
				ring.position = Vector3(0, 1.2 + k * 0.45, 0)
				n.add_child(ring)
			n.add_child(ToyBuilder.ball(0.2, acc, Vector3(0, 3.0, 0), 1.0, 3.0))
		"gear":
			var g := Node3D.new()
			g.position.y = 1.6
			g.rotation.x = PI * 0.5
			n.add_child(g)
			g.add_child(ToyBuilder.cyl(1.2, 0.3, col, Vector3.ZERO, -1.0, 20))
			for k in 10:
				var a := TAU * k / 10.0
				var tooth := ToyBuilder.box(Vector3(0.35, 0.3, 0.35), col, Vector3(cos(a) * 1.3, 0, sin(a) * 1.3))
				tooth.rotation.y = -a
				g.add_child(tooth)
			g.add_child(ToyBuilder.cyl(0.3, 0.35, acc, Vector3.ZERO))
			n.add_child(ToyBuilder.box(Vector3(0.3, 1.6, 0.3), col.darkened(0.3), Vector3(0, 0.8, 0)))
			_spinners.append(g)
		"candy":
			n.add_child(ToyBuilder.cyl(0.06, 2.0, Color("#FFF4E0"), Vector3(0, 1.0, 0)))
			var disc := ToyBuilder.cyl(0.6, 0.15, col, Vector3(0, 2.3, 0), -1.0, 24)
			disc.rotation.x = PI * 0.5
			n.add_child(disc)
			var swirl := ToyBuilder.cyl(0.35, 0.17, acc, Vector3(0, 2.3, 0), -1.0, 24)
			swirl.rotation.x = PI * 0.5
			n.add_child(swirl)
		"tree":
			n.add_child(ToyBuilder.cyl(0.18, 1.4, Color("#7B4B2A"), Vector3(0, 0.7, 0)))
			n.add_child(ToyBuilder.ball(0.8, col, Vector3(0, 1.8, 0)))
			n.add_child(ToyBuilder.ball(0.55, acc, Vector3(0.4, 2.3, 0.1)))
		"spire":
			n.add_child(ToyBuilder.cyl(0.6, 3.6, col, Vector3(0, 1.8, 0), 0.05, 6))
			n.add_child(ToyBuilder.ball(0.15, acc, Vector3(0, 3.7, 0), 1.0, 3.0))
		"bubble":
			for k in 3:
				var b := ToyBuilder.ball(0.3 + k * 0.12, col, Vector3((k - 1) * 0.7, 1.5 + k * 0.8, 0), 1.0, 0.5)
				b.set_meta("base_y", b.position.y)
				n.add_child(b)
				_bobbers.append(b)
		"ring":
			var tor := TorusMesh.new()
			tor.inner_radius = 1.0
			tor.outer_radius = 1.25
			tor.rings = 28
			tor.ring_segments = 8
			var r := MeshInstance3D.new()
			r.mesh = tor
			r.material_override = Palette.mat(col, 0.8)
			r.position.y = 1.6
			r.rotation.x = PI * 0.5
			n.add_child(r)
			n.add_child(ToyBuilder.ball(0.25, acc, Vector3(0, 1.6, 0), 1.0, 2.5))
			_spinners.append(n)
		_:
			var rock := ToyBuilder.ball(0.6, col, Vector3(0, 0.25, 0), 0.6)
			rock.scale = Vector3(1.3, 1.0, 0.9)
			n.add_child(rock)
	return n
