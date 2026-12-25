class_name ChaseLights
extends Node3D
## A row of marquee bulbs where every third one goes dark in turn, so the
## light seems to run along. The bulbs are three meshes (each with a lit and
## a dim version), however many there are.

## Steps a second (the Prize Booth speeds up once its prize is won).
var speed: float = 2.5

var _groups: Array[MeshInstance3D] = []
var _lit: Array[Mesh] = []
var _dim: Array[Mesh] = []
var _step: int = -1
var _t: float = 0.0


## Bulbs at `points` (in `parent`'s space), `r` metres round.
static func add(parent: Node3D, points: PackedVector3Array, r: float = 0.06, color: Color = Color("#FFE7AE")) -> ChaseLights:
	var c := ChaseLights.new()
	c.name = "ChaseLights"
	for g in 3:
		for lit: bool in [true, false]:
			var k := PropKit.new()
			k.detail = 0.6
			for i in range(g, points.size(), 3):
				k.ball(r, points[i], color if lit else color.darkened(0.35), Vector3.ONE, 0.95 if lit else 0.05)
			(c._lit if lit else c._dim).append(k.mesh(false))
		c._groups.append(PropKit.place(c._lit[g], c, "Bulbs%d" % g, false))
	parent.add_child(c)
	return c


## `count` points spread evenly from `a` to `b`, both ends included.
static func line(a: Vector3, b: Vector3, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in count:
		out.append(a.lerp(b, float(i) / maxi(1, count - 1)))
	return out


## `count` points round a circle that faces up (or +z when `upright`).
static func ring(centre: Vector3, r: float, count: int, upright: bool = false) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in count:
		var a := TAU * i / count
		out.append(centre + (Vector3(cos(a), sin(a), 0) if upright else Vector3(cos(a), 0, sin(a))) * r)
	return out


func _ready() -> void:
	if bool(GameState.get_setting("reduce_motion", false)):
		set_process(false)


func _process(delta: float) -> void:
	_t += delta * speed
	var step := int(_t) % 3
	if step == _step:
		return
	_step = step
	for g in 3:
		_groups[g].mesh = _dim[g] if g == step else _lit[g]
