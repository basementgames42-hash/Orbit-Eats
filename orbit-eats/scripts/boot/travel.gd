class_name Travel
extends Control
## Planet transition screen (design doc "Planet Transition" steps 2–4):
## a short galaxy-map flyover with the ship moving from one planet to the
## next while the destination loads, then the interstitial-ad slot
## (AdsManager decides whether one may show), then the new planet — where
## the HUD shows its intro card on the first visit.
##
## Start a trip with `Travel.begin(get_tree(), "ice")`.

const SCENE := "res://scenes/boot/travel.tscn"
const FLY_SECONDS := 3.0

static var from_planet: String = ""
static var to_planet: String = ""

var _t: float = 0.0
var _path: String
var _loaded: PackedScene
var _done: bool = false
var _label: Label


## Switches the save to `planet_id`, saves, and plays the travel screen.
## `from` overrides where the flight starts (a Franchise reset has already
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
	_path = "res://scenes/planets/%s.tscn" % to_planet
	if ResourceLoader.has_cached(_path):
		_loaded = load(_path)
	else:
		ResourceLoader.load_threaded_request(_path)
	_label = Label.new()
	_label.text = "Next stop: %s" % BalanceDB.planet_info(to_planet).get("name", to_planet)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 56)
	_label.add_theme_color_override("font_color", Palette.CREAM)
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_top = 260
	_label.offset_left = -500
	_label.offset_right = 500
	add_child(_label)
	AudioManager.play_music(to_planet)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _loaded == null:
		var status := ResourceLoader.load_threaded_get_status(_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_loaded = ResourceLoader.load_threaded_get(_path)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loaded = load(_path)
	if not _done and _loaded != null and _t >= FLY_SECONDS:
		_done = true
		_arrive()


func _arrive() -> void:
	await AdsManager.show_interstitial("planet_transition")
	get_tree().change_scene_to_packed(_loaded)


func _planet_pos(index: int, count: int) -> Vector2:
	var p := float(index) / maxf(1.0, count - 1)
	return Vector2(size.x * (0.18 + 0.64 * p), size.y * (0.75 - 0.4 * p + sin(p * PI) * -0.08))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#14162B"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 120:
		var a := 0.3 + 0.5 * sin(_t * 2.0 + i)
		draw_circle(Vector2(rng.randf() * size.x, rng.randf() * size.y), rng.randf_range(1.5, 4.0), Color(1, 1, 1, a))
	var ids := BalanceDB.planet_ids()
	var colors := {"moon": Palette.CRATER_GREY, "ice": Color("#8ECAE6"), "gas": Color("#CDB4DB"), "lava": Color("#FF6B35")}
	for i in ids.size() - 1:
		draw_dashed_line(_planet_pos(i, ids.size()), _planet_pos(i + 1, ids.size()), Color(1, 1, 1, 0.35), 6, 24)
	var font := ThemeDB.fallback_font
	for i in ids.size():
		var id := ids[i]
		var known := GameState.planets_reached.has(id) or id == to_planet
		var pos := _planet_pos(i, ids.size())
		draw_circle(pos, 70, colors.get(id, Palette.CHROME) if known else Color(0.3, 0.32, 0.4))
		var name: String = BalanceDB.planet_info(id).get("name", id) if known else "???"
		draw_string(font, pos + Vector2(-160, 120), name, HORIZONTAL_ALIGNMENT_CENTER, 320, 34, Palette.CREAM)
	# The ship.
	var a_i := ids.find(from_planet)
	var b_i := ids.find(to_planet)
	if a_i < 0:
		a_i = b_i
	var k := clampf(_t / FLY_SECONDS, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var a := _planet_pos(a_i, ids.size())
	var b := _planet_pos(b_i, ids.size())
	var ship := a.lerp(b, k) + Vector2(0, -90 - sin(k * PI) * 120)
	var dir := (b - a).normalized() if a != b else Vector2.UP
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([ship + dir * 40, ship - dir * 25 + side * 20, ship - dir * 25 - side * 20]), Palette.CREAM)
	draw_circle(ship - dir * 32, 12 + sin(_t * 30.0) * 4, Palette.COIN_GOLD)
