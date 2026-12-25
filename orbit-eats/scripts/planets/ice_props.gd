class_name IceProps
extends Node3D
## Scenery round Frostbite Station, built in code: snowy fir trees, an igloo,
## a snowman, a sled, ice shards, snow drifts, and a few penguins hopping
## about behind the back wall. No colliders: it's all scenery.

var _penguins: Array[Node3D] = []
var _home: Array[Vector3] = []
var _t: float = 0.0
var _calm: bool = false


func _ready() -> void:
	_calm = bool(GameState.get_setting("reduce_motion", false))
	var k := PropKit.new()
	SceneProps.igloo(k, Vector3(-11.6, -0.05, -9.6), 1.9, 0.5)
	SceneProps.snowman(k, Vector3(8.4, -0.05, -9.2), 1.05, -0.25)
	SceneProps.sled(k, Vector3(11.4, -0.05, -3.4), 0.5)
	k.commit(self, "Camp", true, true)
	var trees := PropKit.new()
	trees.detail = 0.8
	var spots: Array[Vector3] = [Vector3(-7.4, 0, -13.2), Vector3(-4.3, 0, -11.6), Vector3(-14.6, 0, -5.6), Vector3(5.6, 0, -12.6), Vector3(11.4, 0, -11.2), Vector3(13.6, 0, -7.4),
		Vector3(-12.4, 0, 1.2), Vector3(12.6, 0, 2.6), Vector3(-13.0, 0, 7.0), Vector3(12.0, 0, 8.6)]
	for i in spots.size():
		SceneProps.snow_pine(trees, spots[i] + Vector3(0, -0.06, 0), 2.9 + 0.45 * ((i * 2) % 4), i * 0.7, Color("#4C9A86").darkened(0.05 * (i % 3)))
	trees.commit(self, "Firs", true, true)
	var drifts := PropKit.new()
	drifts.rough = 0.95
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 22:
		var a := TAU * i / 22.0 + rng.randf() * 0.2
		var at := Vector3(cos(a) * rng.randf_range(11.0, 14.5), -0.12, sin(a) * rng.randf_range(9.2, 12.4))
		if at.z > 7.0 and absf(at.x) < 6.5:
			continue
		if i % 4 == 0:
			SceneProps.ice_shards(drifts, at + Vector3(0, 0.05, 0), rng.randf_range(0.7, 1.05), a)
		else:
			for j in 4:   # a few lumps blown together
				var r := rng.randf_range(0.34, 0.62)
				drifts.ball(r, at + Vector3((j - 1.5) * 0.5, 0.06, rng.randf_range(-0.25, 0.25)), Color("#DCEBFF"), Vector3(1.25, 0.62, 1.0), 0.14)
	drifts.commit(self, "Drifts", true, true)
	for at: Vector3 in [Vector3(3.6, -0.05, -9.0), Vector3(4.5, -0.05, -9.5), Vector3(5.3, -0.05, -8.9)]:
		var bird := PropKit.place(SceneProps.penguin(), self, "Penguin", true)
		bird.position = at
		bird.scale = Vector3.ONE * (1.15 if _penguins.is_empty() else 0.95)
		bird.rotation.y = 0.3 - 0.3 * _penguins.size()
		_penguins.append(bird)
		_home.append(at)


func _process(delta: float) -> void:
	if _calm:
		return
	_t += delta
	for i in _penguins.size():
		# A waddle, and now and then a little hop.
		var hop := maxf(sin(_t * 0.9 + i * 2.1) - 0.8, 0.0) * 5.0
		_penguins[i].rotation.z = sin(_t * 3.0 + i * 1.7) * 0.09
		_penguins[i].position = _home[i] + Vector3(sin(_t * 0.5 + i) * 0.18, absf(sin(_t * 6.0)) * 0.22 * hop, 0)
