class_name StallDress
extends Node3D
## What every food and drink stall gets on top of its machine, on every
## planet: a sign with a picture of its food (StallSign), a rounded plinth
## with a trim that turns silver, gold and glowing as the stall levels up,
## and steam (hot food) or sparkles (cold food and drinks) while it cooks.
## The stall squash-bounces when it finishes an item (Station._produce).

const PLINTH := Vector2(1.9, 1.36)
## Taller than Coral Cove's high tide: at the same height the two surfaces
## flicker through each other.
const PLINTH_H := 0.13

var station: Station
var sign_board: StallSign
var _fx: CPUParticles3D
var _trim: MeshInstance3D
## The mastery trim the stall wears ("" before the first one).
var trim_name: String = ""
var _spin: Array[Node3D] = []   # turning parts of the machine (StallBuilder "Spin")
var _bounce: Tween


func setup(st: Station) -> void:
	station = st
	name = "StallDress"
	var planet_color := Color(str(BalanceDB.get_planet_value("sign_color", "#FF5D8F")))
	var accent := Color(str(ToyBuilder.look("station", st.station_id).get("accent", planet_color.to_html())))
	var product := BalanceDB.get_product(st.product_id)
	_plinth(planet_color)
	sign_board = StallSign.new()
	add_child(sign_board)
	var top := StallSign.bounds(st.visual_root).end.y
	sign_board.setup(st, str(product.get("name", "")), st.product_id, accent, top)
	_cook_fx(bool(product.get("hot", false)))
	for n in st.visual_root.find_children("Spin*", "Node3D", true, false):
		_spin.append(n)


# --- Plinth -----------------------------------------------------------------------------

func _plinth(accent: Color) -> void:
	var dark := Color("#33364F").lerp(accent, 0.12)
	PropKit.place(PropKit.cached("plinth:" + dark.to_html(), func(k: PropKit) -> void:
		k.plate(PropKit.rounded(PLINTH, 0.24), PLINTH_H, Vector3(0, PLINTH_H * 0.5, 0.05), dark, 0.03, 0.0, Vector3(PI * 0.5, 0, 0)), false), self, "Plinth", false)
	_trim = PropKit.place(null, self, "Trim", false)
	set_trim({})


## The line round the plinth: the planet's colour at first, then the mastery
## trims {"color", "glow"} (global.json "station_levels").
func set_trim(tier: Dictionary) -> void:
	trim_name = str(tier.get("name", ""))
	var color := Color(str(tier.get("color", BalanceDB.get_planet_value("sign_color", "#FF5D8F"))))
	var glow := float(tier.get("glow", 0.0)) * 0.6 + (0.35 if tier.is_empty() else 0.15)
	var thick := 0.022 if tier.is_empty() else 0.042
	_trim.mesh = PropKit.cached("trim:%s:%.2f:%.3f" % [color.to_html(), glow, thick], func(k: PropKit) -> void:
		k.tube(PropKit.loop(PLINTH - Vector2.ONE * 0.05, 0.22, PLINTH_H), thick, color, glow, -1.0, true, 8), false)
	_trim.position.z = 0.05


# --- Cooking ----------------------------------------------------------------------------

func _cook_fx(hot: bool) -> void:
	_fx = CPUParticles3D.new()
	_fx.name = "CookFx"
	_fx.amount = 8
	_fx.lifetime = 1.2
	# Low and in front of the machine: the steam fades before it reaches the
	# name on the sign behind.
	_fx.position = Vector3(0, 1.2, -0.05)
	_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fx.emission_box_extents = Vector3(0.42, 0.05, 0.12)
	_fx.direction = Vector3.UP
	_fx.spread = 12.0
	_fx.gravity = Vector3.ZERO
	_fx.initial_velocity_min = 0.3
	_fx.initial_velocity_max = 0.55
	_fx.mesh = PropKit.dot(0.34) if hot else PropKit.dot(0.16, true)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.6, 1.0))
	curve.add_point(Vector2(1, 1.15 if hot else 0.0))
	_fx.scale_amount_curve = curve
	var grad := Gradient.new()
	if hot:
		grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.0)])
	else:
		grad.colors = PackedColorArray([Color(0.8, 0.95, 1, 0.0), Color(0.9, 1, 1, 1.0), Color(1, 1, 1, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	_fx.color_ramp = grad
	_fx.emitting = false
	add_child(_fx)


func _process(delta: float) -> void:
	if station == null:
		return
	var cooking := station.is_cooking()
	if _fx.emitting != cooking:
		_fx.emitting = cooking
	if cooking and not _spin.is_empty() and not bool(GameState.get_setting("reduce_motion", false)):
		for n in _spin:
			var step := delta * 2.6 * maxf(0.4, station.twist_rate)
			if str(n.get_meta(&"axis", "y")) == "z":
				n.rotate_z(step)
			else:
				n.rotate_y(step)


## A little squash-and-stretch when an item is done.
func bounce(target: Node3D) -> void:
	if target == null or bool(GameState.get_setting("reduce_motion", false)):
		return
	if _bounce:
		_bounce.kill()
	target.scale = Vector3(1.06, 0.9, 1.06)
	_bounce = target.create_tween()
	_bounce.tween_property(target, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
