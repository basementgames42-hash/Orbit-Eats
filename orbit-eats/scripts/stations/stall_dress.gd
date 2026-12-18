class_name StallDress
extends Node3D
## The dressing every food and drink station gets on top of its model, on
## every planet: a menu board behind it showing its food and name under a
## little striped valance with two lamps, a plinth with a glowing trim in
## the planet's sign colour, and steam (hot food) or sparkles (cold food and
## drinks) rising while it cooks. The station gives a little squash-bounce
## when it finishes an item (Station._produce calls bounce()).

var station: Station
var _fx: CPUParticles3D
var _lamps: Array[MeshInstance3D] = []
var _t: float = 0.0
var _bounce: Tween


func setup(st: Station) -> void:
	station = st
	name = "StallDress"
	var accent := Color(str(BalanceDB.get_planet_value("sign_color", "#FF5D8F")))
	var product := BalanceDB.get_product(st.product_id)
	var hot := bool(product.get("hot", false))
	_plinth(accent)
	_board(accent, str(product.get("name", "")), st.product_id)
	_cook_fx(hot)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _mat(c: Color, emission: float = 0.0, rough: float = 0.6) -> StandardMaterial3D:
	return Palette.mat(c, emission, rough)


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _plinth(accent: Color) -> void:
	_add_box(self, Vector3(1.75, 0.07, 1.3), Vector3(0, 0.035, 0.05), _mat(Color("#2B2D42")))
	# Glowing trim along the front and sides.
	_add_box(self, Vector3(1.77, 0.025, 0.04), Vector3(0, 0.06, -0.6), _mat(accent, 2.2))
	for x in [-0.885, 0.885]:
		_add_box(self, Vector3(0.04, 0.025, 1.3), Vector3(x, 0.06, 0.05), _mat(accent, 2.2))


func _board(accent: Color, title: String, product_id: String) -> void:
	var root := Node3D.new()
	root.name = "MenuBoard"
	root.position = Vector3(0, 0, 0.64)
	add_child(root)
	var frame := accent.darkened(0.35)
	for x in [-0.72, 0.72]:
		_add_box(root, Vector3(0.07, 2.0, 0.07), Vector3(x, 1.0, 0.02), _mat(frame))
	_add_box(root, Vector3(1.5, 0.78, 0.06), Vector3(0, 1.48, 0.02), _mat(frame))
	_add_box(root, Vector3(1.36, 0.64, 0.02), Vector3(0, 1.48, -0.02), _mat(Color("#FFF8EC"), 0.25))
	# Striped valance along the top.
	for i in 8:
		var stripe := _add_box(root, Vector3(0.19, 0.16, 0.22), Vector3(-0.665 + i * 0.19, 1.96, -0.06),
			_mat(accent if i % 2 == 0 else Color("#FFF8EC")))
		stripe.rotation.x = 0.35
	# Two little lamps on the corners.
	for x in [-0.72, 0.72]:
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		bulb.mesh = sm
		bulb.material_override = _mat(Color("#FFF3B0"), 2.5)
		bulb.position = Vector3(x, 2.08, -0.02)
		root.add_child(bulb)
		_lamps.append(bulb)
	# The food it makes, on the board, and its name.
	var icon := ModelFactory.food(product_id)
	if icon:
		icon.scale = Vector3.ONE * 1.3
		icon.position = Vector3(0, 1.3, -0.12)
		root.add_child(icon)
		icon.rotation.y = 0.5
	var l := Label3D.new()
	l.text = title.to_upper()
	l.font_size = 40
	# Shrink long names so they fit the board on one line.
	l.pixel_size = minf(0.0042, 1.22 / maxf(1.0, title.length() * 25.0))
	l.outline_size = 10
	l.modulate = Color("#2B2D42")
	l.outline_modulate = Color("#FFF8EC")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector3(0, 1.7, -0.04)
	l.rotation.y = PI  # the board faces the station's front (-z)
	l.double_sided = false
	root.add_child(l)


func _cook_fx(hot: bool) -> void:
	_fx = CPUParticles3D.new()
	_fx.name = "CookFx"
	_fx.amount = 10 if hot else 8
	_fx.lifetime = 1.4
	_fx.position = Vector3(0, 1.15, 0)
	_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fx.emission_box_extents = Vector3(0.45, 0.05, 0.3)
	_fx.direction = Vector3.UP
	_fx.spread = 15.0
	_fx.gravity = Vector3.ZERO
	_fx.initial_velocity_min = 0.35
	_fx.initial_velocity_max = 0.6
	var sm := SphereMesh.new()
	sm.radius = 0.055 if hot else 0.035
	sm.height = sm.radius * 2.0
	_fx.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	_fx.material_override = m
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.5, 1.0))
	curve.add_point(Vector2(1, 0.2 if hot else 0.0))
	_fx.scale_amount_curve = curve
	var grad := Gradient.new()
	if hot:
		grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
	else:
		grad.colors = PackedColorArray([Color(0.8, 0.95, 1, 0.0), Color(0.9, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	_fx.color_ramp = grad
	_fx.emitting = false
	add_child(_fx)


func _process(delta: float) -> void:
	if station == null:
		return
	_t += delta
	var cooking := station.is_active() and station.pile_count() < int(station._cfg.get("capacity", 6)) and station.twist_rate > 0.0
	if _fx.emitting != cooking:
		_fx.emitting = cooking
	var calm := bool(GameState.get_setting("reduce_motion", false))
	for i in _lamps.size():
		_lamps[i].scale = Vector3.ONE * (1.0 if calm else 1.0 + 0.1 * sin(_t * 3.0 + i * PI))


## A little squash-and-stretch when an item is done.
func bounce(target: Node3D) -> void:
	if target == null or bool(GameState.get_setting("reduce_motion", false)):
		return
	if _bounce:
		_bounce.kill()
	target.scale = Vector3(1.06, 0.9, 1.06)
	_bounce = target.create_tween()
	_bounce.tween_property(target, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
