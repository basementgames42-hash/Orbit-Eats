class_name Travel
extends Control
## The trip between two planets (design doc "Planet Transition" steps 2–4).
## The planet you left drops away, the rocket flies through the stars and the
## next planet grows ahead of it, while the destination loads. A title names
## it and a card shows its new twist. On arrival the rocket dives in with a
## burst of stars, the screen fades out, the interstitial-ad slot runs
## (AdsManager decides whether one may show), and the new planet fades in
## (HUD, via Travel.arriving). Magma Market has no rocket: its beacon beams
## the captain up, so from there they float along in a bubble of light.
##
## Start a trip with `Travel.begin(get_tree(), "ice")`.

const SCENE := "res://scenes/boot/travel.tscn"
const FLY_SECONDS := 3.2
const FOV := 50.0
const TO_RADIUS := 2.75
const FROM_RADIUS := 5.6

const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never, cull_disabled;
uniform vec3 tint : source_color = vec3(1.0);
uniform float inner = 0.5;     // the planet's edge, as a share of the quad
uniform float power = 1.0;
uniform float wave = -1.0;     // 0-1: a ring of light running outwards instead
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float halo = pow(clamp(1.0 - (d - inner) / (1.0 - inner), 0.0, 1.0), 2.6) * smoothstep(inner - 0.12, inner, d);
	float ring = smoothstep(wave - 0.13, wave - 0.03, d) * (1.0 - smoothstep(wave - 0.03, wave, d)) * (1.0 - wave);
	ALBEDO = tint * power * (wave >= 0.0 ? ring : halo);
}
"""

## The bubble of light: clear in the middle, glowing round the edge.
const BUBBLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;
uniform vec3 tint : source_color = vec3(0.31, 0.94, 0.86);
void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	float swirl = 0.5 + 0.5 * sin(UV.y * 18.0 + sin(UV.x * 12.5664) * 2.0 - mod(TIME, 628.3185) * 2.0);
	ALBEDO = mix(tint, vec3(1.0), edge * 0.4) * (0.1 + edge * 0.95 + swirl * 0.06);
}
"""

static var from_planet: String = ""
static var to_planet: String = ""
## Set when the travel screen hands over to the new planet, so its HUD fades
## in from black.
static var arriving: bool = false

var _t: float = 0.0
var _path: String
var _loaded: PackedScene
var _done: bool = false
var _arrived_at: float = -1.0
var _fade: ColorRect

var _space: Node3D
var _cam: Camera3D
var _dome: MeshInstance3D
var _from: Node3D
var _to: Node3D
var _ship: Node3D
var _flame: Node3D
var _trail: CPUParticles3D
var _streaks: CPUParticles3D
var _ring: MeshInstance3D
var _heading: float = -0.4   # the ship's lean, in radians
var _bubble: bool = false


## Switches the save to `planet_id`, saves, and plays the travel screen.
## `from` overrides where the flight starts (when the planet has already
## moved the save back to the first planet).
static func begin(tree: SceneTree, planet_id: String, from: String = "") -> void:
	from_planet = from if not from.is_empty() else GameState.current_planet
	to_planet = planet_id
	tree.paused = false
	GameState.switch_planet(planet_id)
	SaveManager.save_game()
	Analytics.check_planet_reached()
	tree.change_scene_to_file(SCENE)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://assets/ui/theme.tres")
	if to_planet.is_empty():
		to_planet = GameState.current_planet
	if from_planet.is_empty():
		from_planet = to_planet
	_path = "res://scenes/planets/%s.tscn" % to_planet
	if ResourceLoader.has_cached(_path):
		_loaded = load(_path)
	else:
		ResourceLoader.load_threaded_request(_path)
	Perf.settle(FLY_SECONDS + 6.0)
	_build_space()
	_build_title()
	_build_twist()
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.45)
	AudioManager.play_music(to_planet)
	_fly(0.0)


## True when this trip returns to a planet earlier in the line.
func _going_back() -> bool:
	var ids := BalanceDB.planet_ids()
	return ids.find(to_planet) < ids.find(from_planet)


# --- Words ------------------------------------------------------------------------

## "NEXT STOP / Frostbite Station / Planet 2 of 14" at the top.
func _build_title() -> void:
	var col := VBoxContainer.new()
	col.name = "Title"
	col.set_anchors_preset(Control.PRESET_TOP_WIDE)
	col.offset_top = 190
	col.offset_left = 50
	col.offset_right = -50
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var ids := BalanceDB.planet_ids()
	var planet_name := str(BalanceDB.planet_info(to_planet).get("name", to_planet))
	var fit := mini(104, int(900.0 / maxf(1.0, Fonts.heavy_width(planet_name))))
	col.add_child(_words("BACK TO" if _going_back() else "NEXT STOP", 42, Palette.COIN_GOLD, 14))
	col.add_child(_words(planet_name, fit, Palette.CREAM, 26))
	col.add_child(_words("Planet %d of %d" % [ids.find(to_planet) + 1, ids.size()], 36, Color("#BFD3FF"), 12))
	col.modulate.a = 0.0
	await get_tree().process_frame
	col.pivot_offset = col.size * 0.5
	col.scale = Vector2.ONE * 0.7
	var tw := col.create_tween().set_parallel()
	tw.tween_property(col, "scale", Vector2.ONE, 0.45).set_delay(0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(col, "modulate:a", 1.0, 0.25).set_delay(0.3)


func _words(text: String, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Fonts.heavy)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("#1B1838"))
	l.add_theme_constant_override("outline_size", outline)
	return l


## What's new there, on a card that slides up from the bottom.
func _build_twist() -> void:
	var twist := str(BalanceDB.planet_config(to_planet).get("twists", {}).get("new", ""))
	if twist.is_empty() or _going_back():
		return
	var card := TwistCard.make(twist, "NEW TWIST")
	card.name = "TwistCard"
	card.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_left = 60
	card.offset_right = -60
	card.offset_bottom = -130
	card.modulate.a = 0.0
	add_child(card)
	await get_tree().process_frame
	var home := card.position.y
	card.position.y = home + 260.0
	var tw := card.create_tween().set_parallel()
	tw.tween_property(card, "position:y", home, 0.5).set_delay(0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.2).set_delay(0.65)


# --- The scene ----------------------------------------------------------------------

func _build_space() -> void:
	var calm := bool(GameState.get_setting("reduce_motion", false))
	_space = Node3D.new()
	_space.name = "Space"
	add_child(_space)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0F1226")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#A9B6E8")
	env.ambient_light_energy = 0.55
	we.environment = env
	_space.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 42, 0)
	sun.light_energy = 0.85
	sun.light_specular = 0.4
	_space.add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.5
	_cam.far = 220.0
	_space.add_child(_cam)
	_cam.current = true
	_dome = SpaceBackdrop.star_dome(to_planet)
	_space.add_child(_dome)
	_from = _planet(from_planet, FROM_RADIUS)
	_to = _planet(to_planet, TO_RADIUS)
	_build_streaks(calm)
	_ship = Node3D.new()
	_ship.name = "Ship"
	_space.add_child(_ship)
	if from_planet == "lava":
		_build_bubble()
	else:
		_build_rocket()
	_ring = _glow(Color("#FFE9B8"), TO_RADIUS * 3.6, 0.5)
	_ring.visible = false
	_space.add_child(_ring)


func _planet(id: String, radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = id.capitalize()
	var ball := SpaceBackdrop.planet_ball(id, radius)
	ball.name = "Ball"
	root.add_child(ball)
	var share := 0.62
	var halo := _glow(Color(str(SpaceBackdrop.style_of(id)["rim"])), radius / share, share)
	halo.name = "Halo"
	halo.position.z = -0.2
	root.add_child(halo)
	_space.add_child(root)
	return root


func _glow(tint: Color, radius: float, inner: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := RocketBuilder.shader_material(GLOW_SHADER)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("inner", inner)
	m.set_shader_parameter("power", 0.75)
	mi.material_override = m
	return mi


## The rocket, its middle on the Ship node, with the crew's tanks full.
func _build_rocket() -> void:
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = -1.7
	_ship.add_child(body)
	PropKit.place(RocketBuilder.hull(), body, "Hull", false)
	var hatch := PropKit.place(RocketBuilder.hatch(), body, "Hatch", false)
	hatch.position = RocketBuilder.HATCH - Vector3(RocketBuilder.HATCH_R, 0, 0)
	for i in 3:
		var a := PI * 0.5 - (i - 1) * 0.9
		var holder := Node3D.new()
		holder.position = Vector3(cos(a), 0, sin(a)) * 0.93 + Vector3.UP * 0.02
		holder.rotation.y = PI * 0.5 - a
		body.add_child(holder)
		var soda := PropKit.place(RocketBuilder.soda(), holder, "Soda", false)
		soda.position.y = RocketBuilder.SODA_FROM
		soda.scale.y = RocketBuilder.SODA_HEIGHT
		var m := RocketBuilder.shader_material(RocketBuilder.SODA_SHADER)
		m.set_shader_parameter("tint", RocketBuilder.FLAVOURS[i])
		soda.material_override = m
		PropKit.place(RocketBuilder.tank(), holder, "Tank", false)
	_flame = RocketBuilder.flame()
	_flame.position.y = RocketBuilder.NOZZLE_Y
	body.add_child(_flame)
	RocketBuilder.set_flame(_flame, 1.0)
	_trail = RocketBuilder.smoke(70, 0.6, 0.8, true)
	_trail.position.y = -1.6
	_trail.direction = Vector3.DOWN
	_trail.spread = 5.0
	_trail.gravity = Vector3.ZERO
	_trail.initial_velocity_min = 9.0
	_trail.initial_velocity_max = 13.0
	body.add_child(_trail)
	_trail.emitting = true


## The captain in a bubble of light (beamed up from Magma Market's beacon).
func _build_bubble() -> void:
	_bubble = true
	var cap := Portrait.dressed_captain()
	cap.scale = Vector3.ONE * 1.25
	cap.position.y = -1.15
	cap.rotation.y = PI   # facing us
	_ship.add_child(cap)
	var ball := MeshInstance3D.new()
	ball.name = "Bubble"
	var s := SphereMesh.new()
	s.radius = 1.9
	s.height = 3.8
	s.radial_segments = 48
	s.rings = 24
	ball.mesh = s
	ball.material_override = RocketBuilder.shader_material(BUBBLE_SHADER)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ship.add_child(ball)
	PropKit.place(PropKit.cached("travel_shine", func(k: PropKit) -> void:
		k.ball(0.2, Vector3(-0.95, 1.1, 1.2), Color.WHITE, Vector3(1.3, 0.8, 0.5), 0.8, Vector3(0, 0, 0.75))
		k.ball(0.09, Vector3(-1.28, 0.68, 1.2), Color.WHITE, Vector3(1, 1, 0.5), 0.8), false), _ship, "Shine", false)
	_trail = CPUParticles3D.new()
	_trail.amount = 60
	_trail.lifetime = 1.0
	_trail.local_coords = false
	_trail.mesh = PropKit.dot(0.5, true)
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_trail.emission_sphere_radius = 0.9
	_trail.direction = Vector3(-0.35, -1.0, 0)
	_trail.spread = 9.0
	_trail.gravity = Vector3.ZERO
	_trail.initial_velocity_min = 7.0
	_trail.initial_velocity_max = 12.0
	_trail.color = Color(0.35, 0.95, 0.88, 0.8)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	_trail.scale_amount_curve = shrink
	_ship.add_child(_trail)


## Thin streaks of starlight rushing past.
func _build_streaks(calm: bool) -> void:
	_streaks = CPUParticles3D.new()
	_streaks.name = "Streaks"
	_streaks.amount = 14 if calm else 44
	_streaks.lifetime = 1.1
	_streaks.preprocess = 1.0
	_streaks.local_coords = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 2.6)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = PropKit.dot_texture()
	quad.material = m
	_streaks.mesh = quad
	_streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_streaks.emission_box_extents = Vector3(15, 3, 9)
	_streaks.direction = Vector3.DOWN
	_streaks.spread = 0.0
	_streaks.gravity = Vector3.ZERO
	_streaks.initial_velocity_min = 26.0
	_streaks.initial_velocity_max = 44.0
	_streaks.scale_amount_min = 0.5
	_streaks.scale_amount_max = 1.2
	_streaks.color = Color(0.75, 0.86, 1.0, 0.5)
	_space.add_child(_streaks)


# --- The flight ------------------------------------------------------------------------

## A point `depth` metres ahead of the camera, at x, y on screen (-1 to 1).
func _spot(x: float, y: float, depth: float) -> Vector3:
	var half := depth * tan(deg_to_rad(FOV * 0.5))
	var aspect := size.x / maxf(size.y, 1.0)
	return Vector3(x * half * aspect, y * half, -depth)


## Places everything for `k`, the share of the trip flown.
func _fly(k: float) -> void:
	_dome.rotation = Vector3(-k * 0.35, 0, k * 0.12)
	# The old planet drops away behind.
	var away := smoothstep(0.0, 0.55, k)
	_from.position = _spot(-0.5, -1.0, 15.0).lerp(_spot(-1.3, -2.6, 21.0), away)
	_from.visible = away < 1.0
	# The next one comes up ahead.
	var near := smoothstep(0.05, 0.96, k)
	var ahead := _spot(lerpf(0.52, 0.06, near), lerpf(0.36, 0.13, near), lerpf(78.0, 17.0, near))
	_to.position = ahead
	# The ship: up from the old planet, a cruise, then a dive into the new one.
	var from_at := _spot(-0.46, -0.66, 13.0)
	var cruise := _spot(-0.2, -0.17, 13.6) + Vector3(sin(_t * 1.9) * 0.16, sin(_t * 2.7) * 0.12, 0)
	var rise := smoothstep(0.0, 0.34, k)
	var dive := clampf((k - 0.76) / 0.24, 0.0, 1.0)
	var goal := ahead + Vector3(0, 0, TO_RADIUS * 0.9)
	_ship.position = from_at.lerp(cruise, rise).lerp(goal, dive * dive)
	var grown := lerpf(1.0, 0.05, pow(dive, 1.6))
	_ship.visible = dive < 1.0
	# Lean the way it's going, seen on screen.
	var way := Vector2(ahead.x, ahead.y) / -ahead.z - Vector2(_ship.position.x, _ship.position.y) / -_ship.position.z
	if dive < 0.8 and way.length() > 0.01:
		_heading = lerp_angle(_heading, -atan2(way.x, way.y), 0.12)
	var pitch := -lerpf(0.42, 1.0, smoothstep(0.7, 1.0, k))
	var lean := _heading
	if _bubble:  # it floats along upright, bobbing
		pitch = 0.12
		lean = _heading * 0.35 + sin(_t * 1.3) * 0.12
	_ship.basis = Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, sin(_t * 1.6) * 0.22) * Basis.from_scale(Vector3.ONE * grown)
	_streaks.transform = Transform3D(Basis(Vector3.BACK, _heading), Vector3(0, 0, -21)) * Transform3D(Basis.IDENTITY, Vector3(0, 17, 0))


func _process(delta: float) -> void:
	_t += delta
	_from.get_node("Ball").rotate_y(delta * 0.12)
	_to.get_node("Ball").rotate_y(delta * 0.25)
	_fly(clampf(_t / FLY_SECONDS, 0.0, 1.0))
	if _loaded == null:
		var status := ResourceLoader.load_threaded_get_status(_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_loaded = ResourceLoader.load_threaded_get(_path)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loaded = load(_path)
	if _arrived_at < 0.0 and _t >= FLY_SECONDS:
		_arrived_at = _t
		_touch_down()
	if not _done and _loaded != null and _arrived_at >= 0.0 and _t >= _arrived_at + 0.8:
		_done = true
		_arrive()


## The rocket reaches the planet: it pops, with a ring of light and stars.
func _touch_down() -> void:
	EventBus.sfx_requested.emit("unlock")
	_streaks.emitting = false
	if _trail:
		_trail.emitting = false
	_ring.visible = true
	_ring.position = _to.position + Vector3(0, 0, TO_RADIUS + 0.3)
	var m := _ring.material_override as ShaderMaterial
	m.set_shader_parameter("power", 0.9)
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("wave", v), 0.2, 1.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var pop := create_tween()
	pop.tween_property(_to, "scale", Vector3.ONE * 1.14, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pop.tween_property(_to, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var style := SpaceBackdrop.style_of(to_planet)
	Juice.star_burst(_space, _to.position + Vector3(0, 0.4, TO_RADIUS + 0.4), [Palette.COIN_GOLD, Color.WHITE, Color(str(style["rim"])), Palette.DINER_RED], 30, 1.5)


## Fade out, run the interstitial slot, then hand over to the new planet.
func _arrive() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.3)
	await tw.finished
	await AdsManager.show_interstitial("planet_transition")
	arriving = true
	get_tree().change_scene_to_packed(_loaded)
