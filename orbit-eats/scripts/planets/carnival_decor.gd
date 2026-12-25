class_name CarnivalDecor
extends Node3D
## The Comet Carnival's look (weekend event diner): a comet in the night sky,
## a Ferris wheel and striped big tops behind the diner, bunting and curly
## lamps along the walls, and the Prize Booth by the back wall. The diner is
## laid out as a midway ring: a turning carousel in the middle (a collider,
## so everyone walks round it), food booths round its north side and tables
## round the south.

## Where the booth stands: against the back wall, behind the carousel.
const BOOTH_POS := Vector3(0, 0, -6.9)
const CAROUSEL_POS := Vector3(0, 0, -1.6)
const CAROUSEL_R := 1.7
const HORSES := 5
const HORSE_RIDE := 1.08          # how far from the middle they gallop
const WHEEL_POS := Vector3(6.7, 0, -13.0)
const WHEEL_R := 2.7
const WHEEL_CARS := 10

const COMET_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, fog_disabled;
void vertex() {
	vec4 centre = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(centre.xy + VERTEX.xy, centre.z, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0 - vec2(-0.58, 0.42);
	vec2 dir = normalize(vec2(1.4, -0.95));
	float along = dot(q, dir);
	float side = dot(q, vec2(-dir.y, dir.x));
	float t = mod(TIME, 628.3185);
	float wide = 0.075 + max(along, 0.0) * 0.17;
	float s = side / wide;
	float streaks = 0.72 + 0.28 * sin(s * 7.0 + sin(along * 5.0 - t * 0.7) * 1.3);
	float tail = smoothstep(-0.02, 0.1, along) * smoothstep(1.65, 0.05, along) * exp(-s * s * 1.7) * streaks;
	float glow = exp(-dot(q, q) * 34.0);
	float core = smoothstep(0.095, 0.075, length(q));
	vec3 col = mix(vec3(0.62, 0.95, 1.0), vec3(1.0, 0.55, 0.82), clamp(along * 0.85, 0.0, 1.0));
	ALBEDO = mix(col, vec3(1.0, 1.0, 0.96), max(core, glow * 0.5));
	ALPHA = clamp(tail * 0.8 + glow * 0.75 + core, 0.0, 1.0) * smoothstep(1.0, 0.9, max(abs(UV.x * 2.0 - 1.0), abs(UV.y * 2.0 - 1.0)));
}
"""

var _wheel: Node3D
var _cars: Array[Node3D] = []
var _carousel: Node3D
var _horses: Array[Node3D] = []
var _t: float = 0.0


func _ready() -> void:
	_build_comet()
	_build_wheel()
	_build_grounds()
	_build_trimmings()
	_build_booth()
	_build_carousel()
	if bool(GameState.get_setting("reduce_motion", false)):
		set_process(false)


func _process(delta: float) -> void:
	_t += delta
	_wheel.rotation.z = _t * 0.12
	for car in _cars:
		car.rotation.z = -_wheel.rotation.z + sin(_t * 1.1 + car.position.x) * 0.05  # they hang level
	_carousel.rotation.y = _t * 0.45
	for i in _horses.size():
		_horses[i].position.y = 0.98 + sin(_t * 2.4 + i * TAU * 2.0 / HORSES) * 0.13


## Draws a prop with PropKit as one mesh on its own node.
func _prop(prop_name: String, make: Callable, parent: Node3D = null, shadow: bool = false, grounded: bool = true) -> MeshInstance3D:
	var k := PropKit.new()
	make.call(k)
	return k.commit(parent if parent else self, prop_name, shadow, grounded)


# --- Outside -----------------------------------------------------------------------

func _build_comet() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Comet"
	var q := QuadMesh.new()
	q.size = Vector2(21, 21)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = COMET_SHADER
	m.render_priority = -90  # in front of the stars, behind everything else
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 40.0
	mi.position = Vector3(-3.0, -5.4, -50)
	add_child(mi)


func _build_wheel() -> void:
	var root := Node3D.new()
	root.name = "FerrisWheel"
	root.position = WHEEL_POS
	add_child(root)
	var hub := WHEEL_R + 0.75
	_prop("Stand", func(k: PropKit) -> void: FairProps.wheel_stand(k, hub, 1.5, FairProps.CREAM), root)
	_wheel = Node3D.new()
	_wheel.name = "Wheel"
	_wheel.position.y = hub
	root.add_child(_wheel)
	_prop("Rims", func(k: PropKit) -> void: FairProps.wheel(k, WHEEL_R, WHEEL_CARS, Color("#FF7EB6"), FairProps.CREAM), _wheel, false, false)
	ChaseLights.add(_wheel, ChaseLights.ring(Vector3(0, 0, 0.42), WHEEL_R, 30, true), 0.075).speed = 4.0
	for i in WHEEL_CARS:
		var a := TAU * i / WHEEL_CARS
		var color: Color = SceneProps.PARTY[i % SceneProps.PARTY.size()]
		var car := PropKit.place(PropKit.cached("gondola" + color.to_html(), FairProps.gondola.bind(color), false), _wheel, "Car%d" % i, false)
		car.position = Vector3(cos(a), sin(a), 0) * WHEEL_R
		_cars.append(car)


## Big tops, a popcorn wagon, balloons and lamps round the diner.
func _build_grounds() -> void:
	_prop("Fairground", func(k: PropKit) -> void:
		for t: Array in [[Vector3(-6.6, 0, -13.4), 2.25, 4.5, "#F2545B"], [Vector3(-12.4, 0, -11.0), 1.8, 3.7, "#2EC4B6"],
				[Vector3(13.2, 0, -10.4), 1.8, 3.6, "#8E5BD0"], [Vector3(-14.4, 0, 0.6), 1.7, 3.3, "#FF7EB6"], [Vector3(14.6, 0, 1.6), 1.7, 3.3, "#FFC93C"]]:
			var at: Vector3 = t[0]
			FairProps.big_top(k, at, t[1], t[2], Color(str(t[3])), atan2(-at.x, 4.0 - at.z))
		FairProps.popcorn_cart(k, Vector3(-12.7, 0, -5.4), 0.6)
		FairProps.popcorn_cart(k, Vector3(12.9, 0, 6.6), -0.5)
		FairProps.balloons(k, Vector3(12.5, 0, -5.4), SceneProps.PARTY, 9, 1.2)
		FairProps.balloons(k, Vector3(-12.6, 0, 6.4), SceneProps.PARTY, 9, 1.2)
		for at: Vector3 in [Vector3(-11.3, 0, -8.9), Vector3(11.3, 0, -8.9), Vector3(-11.5, 0, 3.4), Vector3(11.5, 0, 3.4)]:
			FairProps.lamp(k, at, 2.7, Color("#4A3A7A"), Color("#FFE7AE"), 0.0 if at.z < 0.0 else PI * 0.5))
	for at: Vector3 in [Vector3(-11.3, 2.9, -8.9), Vector3(11.3, 2.9, -8.9)]:
		var light := OmniLight3D.new()
		light.light_color = Color("#FFD9A0")
		light.light_energy = 1.0
		light.omni_range = 6.0
		light.position = at
		add_child(light)


## Bunting and bulbs between posts along the back and side walls.
func _build_trimmings() -> void:
	_prop("Bunting", func(k: PropKit) -> void:
		var tops: Array[Vector3] = []
		for z: float in [7.6, 3.6, -0.3, -4.2, -8.2]:
			tops.append(Vector3(-10.2, 0, z))
		for x: float in [-6.8, -3.6]:
			tops.append(Vector3(x, 0, -8.2))
		var count := tops.size()
		for i in count:   # the other side mirrors it
			tops.append(Vector3(-tops[count - 1 - i].x, 0, tops[count - 1 - i].z))
		k.rough = 0.45
		for i in tops.size():
			k.cane(0.05, 2.5, tops[i] + Vector3(0, 1.25, 0), [FairProps.CREAM, FairProps.RED], 5.0, Vector3.ZERO, 4)
			k.ball(0.1, tops[i] + Vector3(0, 2.55, 0), FairProps.GOLD)
			if i == 0 or i == count:   # the sign hangs in the gap
				continue
			var a := tops[i - 1] + Vector3(0, 2.45, 0)
			var b := tops[i] + Vector3(0, 2.45, 0)
			SceneProps.bunting(k, a, b, 0.2, SceneProps.PARTY, 0.5, 0.3)
			SceneProps.bulbs(k, a, b, 0.05, [Color("#FFE7AE")], 0.62, 0.055, 0.9), null, false, false)


# --- Inside --------------------------------------------------------------------------

func _build_booth() -> void:
	PrizeBooth.build(self, BOOTH_POS, Vector3(2.6, 2.0, 1.6), Vector3(0, 1.06, 0.36), Vector3(0, 3.02, 0.16),
			[Vector3(-1.25, 1.03, 0.8), Vector3(1.25, 1.03, 0.8)], Color("#3A1F5C"), Color("#FF7EB6"), func(k: PropKit) -> void:
		k.rough = 0.6
		for i in 8:
			k.box(Vector3(0.325, 0.96, 1.36), Vector3((i - 3.5) * 0.32, 0.48, 0), FairProps.RED if i % 2 else FairProps.CREAM, 0.03)
		k.box(Vector3(2.76, 0.12, 1.56), Vector3(0, 1.0, 0), FairProps.GOLD, 0.045)
		k.box(Vector3(2.66, 0.12, 1.46), Vector3(0, 0.06, 0), Color("#7B4BB8"), 0.04)
		for x: float in [-1.26, 1.26]:
			for z: float in [-0.6, 0.6]:
				k.cane(0.05, 1.56, Vector3(x, 1.8, z - 0.08), [FairProps.GOLD, FairProps.CREAM], 4.0, Vector3.ZERO, 4)
		for turn: float in [0.0, PI]:
			k.awning(3.0, 0.72, 0.24, 0.15, Vector3(0, 2.78, -0.1), [FairProps.RED, FairProps.CREAM], 12, Vector3(0, turn, 0))
		k.tube(PackedVector3Array([Vector3(-1.52, 2.79, -0.1), Vector3(1.52, 2.79, -0.1)]), 0.05, FairProps.GOLD, 0.0, -1.0, true)
		for x: float in [-1.54, 1.54]:
			k.ball(0.09, Vector3(x, 2.79, -0.1), FairProps.GOLD))


## The carousel: a turning deck and canopy with horses that bob up and down,
## in a fixed fence (the collider).
func _build_carousel() -> void:
	var body := StaticBody3D.new()
	body.name = "Carousel"
	body.position = CAROUSEL_POS
	body.add_to_group("navmesh_source")
	add_child(body)
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = CAROUSEL_R
	round_shape.height = 2.0
	shape.shape = round_shape
	shape.position.y = 1.0
	body.add_child(shape)
	_prop("Base", FairProps.carousel_base.bind(CAROUSEL_R), body, true)
	_carousel = Node3D.new()
	_carousel.name = "Turning"
	body.add_child(_carousel)
	_prop("Canopy", FairProps.carousel_top.bind(CAROUSEL_R, HORSES, HORSE_RIDE), _carousel)
	ChaseLights.add(_carousel, ChaseLights.ring(Vector3(0, 2.52, 0), CAROUSEL_R + 0.1, 24), 0.055).speed = 5.0
	var coats: Array[Color] = [Color("#FFF6EA"), Color("#FFB3CF"), Color("#A8E6E0"), Color("#FFE19A"), Color("#CDB6F2")]
	var manes: Array[Color] = [Color("#FFC24D"), Color("#8E5BD0"), Color("#FF7EB6"), Color("#F2545B"), Color("#FFF6EA")]
	var saddles: Array[Color] = [Color("#F2545B"), Color("#2EC4B6"), Color("#8E5BD0"), Color("#4A8FE0"), Color("#FF7EB6")]
	for i in HORSES:
		var a := TAU * i / HORSES
		var horse := _prop("Horse%d" % i, FairProps.horse.bind(coats[i], manes[i], saddles[i]), _carousel, false, false)
		horse.position = Vector3(cos(a) * HORSE_RIDE, 0.98, sin(a) * HORSE_RIDE)
		horse.rotation.y = PI - a  # nose first the way it turns
		_horses.append(horse)
