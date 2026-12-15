class_name Travel
extends Control
## Planet transition screen (design doc "Planet Transition" steps 2–4): a
## space map with every planet drawn in its own style, the route between
## them, and a little rocket flying from one planet to the next (with a
## flame and a trail) while the destination loads. A "Next stop" card names
## the planet and its new twist. On arrival the planet pops, the screen
## fades out, the interstitial-ad slot runs (AdsManager decides whether one
## may show), and the new planet fades in (HUD, via Travel.arriving).
##
## Start a trip with `Travel.begin(get_tree(), "ice")`.

const SCENE := "res://scenes/boot/travel.tscn"
const FLY_SECONDS := 3.0
const PLANET_RADIUS := 96.0

## Planet looks on the map (base, detail, accent).
const LOOKS := {
	"moon": ["#A3ADBF", "#7A8396", "#D7DEEA"],
	"ice": ["#DDF1FB", "#8ECAE6", "#FFAFCC"],
	"gas": ["#FFB563", "#CDB4DB", "#6A4C93"],
	"lava": ["#3A3247", "#FF6B35", "#FFD166"],
}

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
var _trail: Array[Vector3] = []  # x, y, age
var _card: PanelContainer
var _fade: ColorRect
var _stars: Array[Vector3] = []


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
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 140:
		_stars.append(Vector3(rng.randf(), rng.randf(), rng.randf() * TAU))
	_build_card()
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	create_tween().tween_property(_fade, "modulate:a", 0.0, 0.4)
	AudioManager.play_music(to_planet)


## "NEXT STOP / Frostbite Station / New twist: Ice Floors" card at the top.
func _build_card() -> void:
	_card = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.18, 0.82)
	sb.border_color = Color(1, 0.79, 0.24, 0.9)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(36)
	sb.content_margin_left = 56
	sb.content_margin_right = 56
	sb.content_margin_top = 30
	sb.content_margin_bottom = 34
	_card.add_theme_stylebox_override("panel", sb)
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.offset_top = 210
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	_card.add_child(col)
	var going_back := BalanceDB.planet_ids().find(to_planet) < BalanceDB.planet_ids().find(from_planet)
	col.add_child(_centered("BACK TO" if going_back else "NEXT STOP", 34, Palette.COIN_GOLD))
	col.add_child(_centered(str(BalanceDB.planet_info(to_planet).get("name", to_planet)), 66, Palette.CREAM))
	var twist := str(BalanceDB.planet_config(to_planet).get("twists", {}).get("new", ""))
	if not twist.is_empty() and not going_back:
		var tdef: Dictionary = BalanceDB.get_global("twists", {}).get("defs", {}).get(twist, {})
		col.add_child(_centered("New twist: %s" % tdef.get("name", twist), 34, Color("#A8DADC")))
	add_child(_card)
	# Pop in after the fade.
	await get_tree().process_frame
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2.ONE * 0.6
	_card.modulate.a = 0.0
	var tw := _card.create_tween().set_parallel()
	tw.tween_property(_card, "scale", Vector2.ONE, 0.4).set_delay(0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "modulate:a", 1.0, 0.25).set_delay(0.25)


func _centered(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _process(delta: float) -> void:
	_t += delta
	for i in range(_trail.size() - 1, -1, -1):
		_trail[i].z += delta
		if _trail[i].z > 0.8:
			_trail.remove_at(i)
	if _arrived_at < 0.0 and _t <= FLY_SECONDS:
		var s := _ship_state()
		_trail.append(Vector3(s["pos"].x - s["dir"].x * 34.0, s["pos"].y - s["dir"].y * 34.0, 0.0))
	queue_redraw()
	if _loaded == null:
		var status := ResourceLoader.load_threaded_get_status(_path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_loaded = ResourceLoader.load_threaded_get(_path)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loaded = load(_path)
	if _arrived_at < 0.0 and _t >= FLY_SECONDS:
		_arrived_at = _t
		EventBus.sfx_requested.emit("unlock")
	if not _done and _loaded != null and _arrived_at >= 0.0 and _t >= _arrived_at + 0.7:
		_done = true
		_arrive()


## Fade out, run the interstitial slot, then hand over to the new planet.
func _arrive() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.3)
	await tw.finished
	await AdsManager.show_interstitial("planet_transition")
	arriving = true
	get_tree().change_scene_to_packed(_loaded)


# --- Drawing ---------------------------------------------------------------------

## Up to four planets around this trip (the whole route no longer fits).
func _window_ids() -> Array[String]:
	var all := BalanceDB.planet_ids()
	var a := all.find(from_planet)
	var b := all.find(to_planet)
	if a < 0:
		a = b
	var start := clampi(mini(a, b) - 1, 0, maxi(all.size() - 4, 0))
	return all.slice(start, mini(start + 4, all.size()))


func _planet_pos(index: int, count: int) -> Vector2:
	var p := float(index) / maxf(1.0, count - 1)
	# A gentle zig-zag from bottom-left to top-right, below the card.
	var x := size.x * (0.26 + 0.48 * p) + (size.x * 0.14 if index % 2 == 1 else -size.x * 0.04)
	return Vector2(x, size.y * (0.85 - 0.5 * p))


func _route_point(a: Vector2, b: Vector2, k: float) -> Vector2:
	# A curved hop between two planets.
	var mid := a.lerp(b, 0.5) + (b - a).orthogonal().normalized() * -90.0
	return a.lerp(mid, k).lerp(mid.lerp(b, k), k)


func _ship_state() -> Dictionary:
	var ids := _window_ids()
	var a_i := ids.find(from_planet)
	var b_i := ids.find(to_planet)
	if a_i < 0:
		a_i = b_i
	var a := _planet_pos(a_i, ids.size())
	var b := _planet_pos(b_i, ids.size())
	var k := clampf(_t / FLY_SECONDS, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var lift := Vector2(0, -PLANET_RADIUS - 30.0)
	var pos := _route_point(a + lift, b + lift, k)
	var ahead := _route_point(a + lift, b + lift, minf(k + 0.02, 1.0))
	var dir := (ahead - pos).normalized() if ahead.distance_to(pos) > 0.01 else Vector2.UP
	if a_i == b_i:
		dir = Vector2.UP
	return {"pos": pos, "dir": dir, "k": k, "a": a_i, "b": b_i}


func _draw() -> void:
	# Sky: a deep gradient, soft nebula glows, twinkling stars.
	var bands := 24
	for i in bands:
		var c := Color("#0F1226").lerp(Color("#2B1F4D"), float(i) / bands)
		draw_rect(Rect2(0, size.y * i / bands, size.x, size.y / bands + 1), c)
	draw_circle(Vector2(size.x * 0.2, size.y * 0.35), size.x * 0.45, Color(0.45, 0.25, 0.65, 0.07))
	draw_circle(Vector2(size.x * 0.85, size.y * 0.7), size.x * 0.4, Color(0.18, 0.55, 0.75, 0.06))
	for st in _stars:
		var a := 0.35 + 0.45 * sin(_t * 2.0 + st.z)
		draw_circle(Vector2(st.x * size.x, st.y * size.y), 1.5 + (st.z / TAU) * 2.5, Color(1, 1, 1, a))
	var ids := _window_ids()
	var s := _ship_state()
	# Route: dotted curves; the leg being flown lights up gold behind the ship.
	for i in ids.size() - 1:
		var a := _planet_pos(i, ids.size())
		var b := _planet_pos(i + 1, ids.size())
		var flown_leg: bool = (i == mini(int(s["a"]), int(s["b"]))) and int(s["a"]) != int(s["b"])
		for d in 18:
			var k := (d + 0.5) / 18.0
			var p := _route_point(a, b, k)
			var lit: bool = flown_leg and ((k <= s["k"]) if s["b"] > s["a"] else (k >= 1.0 - s["k"]))
			draw_circle(p, 6.0 if lit else 4.0, Color(1, 0.79, 0.24, 0.95) if lit else Color(1, 1, 1, 0.28))
	# Planets.
	for i in ids.size():
		var id := ids[i]
		var known := GameState.planets_reached.has(id) or id == to_planet or id == from_planet
		var pos := _planet_pos(i, ids.size())
		var r := PLANET_RADIUS
		if id == to_planet and _arrived_at >= 0.0:
			var e := clampf((_t - _arrived_at) / 0.4, 0.0, 1.0)
			r *= 1.0 + sin(e * PI) * 0.18
			draw_arc(pos, PLANET_RADIUS + 20.0 + e * 70.0, 0, TAU, 48, Color(1, 0.79, 0.24, 1.0 - e), 6.0)
		if id == to_planet:
			draw_circle(pos, r + 18.0 + sin(_t * 3.0) * 4.0, Color(1, 0.79, 0.24, 0.16))
		_draw_planet(id, pos, r, known)
		var name: String = BalanceDB.planet_info(id).get("name", id) if known else "Coming up"
		_draw_label(pos + Vector2(0, r + 42.0), name, id == to_planet)
	_draw_trail()
	_draw_ship(s["pos"], s["dir"])


func _draw_planet(id: String, c: Vector2, r: float, known: bool) -> void:
	if not known:
		draw_circle(c, r, Color("#2A2D45"))
		draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.18), 3.0)
		var f := ThemeDB.fallback_font
		draw_string(f, c + Vector2(-r, 26), "?", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 72, Color(1, 1, 1, 0.35))
		return
	var look: Array = LOOKS.get(id, BalanceDB.planet_config(id).get("look", {}).get("map", LOOKS["moon"]))
	var base := Color(look[0])
	var detail := Color(look[1])
	var accent := Color(look[2])
	if id == "gas":
		_draw_ring(c, r, accent, true)
	draw_circle(c, r, base)
	match id:
		"moon":
			for cr in [Vector3(-0.35, -0.25, 0.22), Vector3(0.3, 0.2, 0.28), Vector3(-0.1, 0.45, 0.14), Vector3(0.45, -0.4, 0.12)]:
				draw_circle(c + Vector2(cr.x, cr.y) * r, cr.z * r, detail)
		"ice":
			for k in 4:
				var y := -0.6 + k * 0.38
				var half := sqrt(maxf(0.0, 1.0 - y * y)) * r * 0.9
				draw_line(c + Vector2(-half, y * r), c + Vector2(half, y * r + 8.0), detail, 9.0)
			draw_circle(c + Vector2(0, -r * 0.82), r * 0.32, Color.WHITE)
		"gas":
			for k in 7:
				var y := -0.78 + k * 0.26
				var half := sqrt(maxf(0.0, 1.0 - y * y)) * r
				draw_line(c + Vector2(-half, y * r), c + Vector2(half, y * r), detail if k % 2 == 0 else accent.lightened(0.3), 14.0)
		"lava":
			var pts := [Vector2(-0.6, -0.2), Vector2(-0.2, 0.0), Vector2(0.1, -0.35), Vector2(0.4, -0.1), Vector2(0.65, 0.25)]
			for k in pts.size() - 1:
				draw_line(c + pts[k] * r, c + pts[k + 1] * r, detail, 7.0)
			draw_line(c + Vector2(-0.2, 0.0) * r, c + Vector2(-0.1, 0.55) * r, detail, 6.0)
			draw_line(c + Vector2(0.1, -0.35) * r, c + Vector2(0.25, -0.7) * r, accent, 5.0)
	# Shading: a soft dark crescent and a highlight.
	draw_circle(c + Vector2(r * 0.28, r * 0.22), r * 0.92, Color(0.05, 0.05, 0.15, 0.22))
	draw_circle(c + Vector2(-r * 0.35, -r * 0.38), r * 0.22, Color(1, 1, 1, 0.18))
	draw_arc(c, r, 0, TAU, 64, accent.lightened(0.2), 3.0)
	if id == "gas":
		_draw_ring(c, r, accent, false)


## Gas giant ring: back half before the planet, front half after it.
func _draw_ring(c: Vector2, r: float, color: Color, back: bool) -> void:
	var pts := PackedVector2Array()
	var from := PI if back else 0.0
	for k in 25:
		var a := from + PI * k / 24.0
		pts.append(c + Vector2(cos(a) * r * 1.55, sin(a) * r * 0.32).rotated(-0.25))
	draw_polyline(pts, Color(color, 0.85), 10.0)


func _draw_label(pos: Vector2, text: String, highlight: bool) -> void:
	var f := ThemeDB.fallback_font
	var fs := 34
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 44.0
	var rect := Rect2(pos - Vector2(w * 0.5, 30), Vector2(w, 50))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 0.79, 0.24, 0.95) if highlight else Color(0.08, 0.09, 0.18, 0.75)
	sb.set_corner_radius_all(25)
	draw_style_box(sb, rect)
	draw_string(f, Vector2(rect.position.x, pos.y + 8), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs,
		Palette.DARK if highlight else Palette.CREAM)


func _draw_trail() -> void:
	for p in _trail:
		var a := 1.0 - p.z / 0.8
		draw_circle(Vector2(p.x, p.y), 4.0 + p.z * 22.0, Color(1.0, 0.85, 0.6, a * 0.35))


## A little rocket: cream body, red nose and fins, blue window, flickering flame.
func _draw_ship(pos: Vector2, dir: Vector2) -> void:
	var side := Vector2(-dir.y, dir.x)
	var flick := 1.0 + sin(_t * 40.0) * 0.18
	var tail := pos - dir * 26.0
	draw_colored_polygon(PackedVector2Array([tail + side * 10.0, tail - side * 10.0, tail - dir * 34.0 * flick]), Color("#FF8C42"))
	draw_colored_polygon(PackedVector2Array([tail + side * 5.0, tail - side * 5.0, tail - dir * 18.0 * flick]), Color("#FFE8A3"))
	draw_colored_polygon(PackedVector2Array([tail + side * 12.0, tail + side * 26.0 - dir * 6.0, tail + side * 12.0 + dir * 18.0]), Palette.DINER_RED)
	draw_colored_polygon(PackedVector2Array([tail - side * 12.0, tail - side * 26.0 - dir * 6.0, tail - side * 12.0 + dir * 18.0]), Palette.DINER_RED)
	var body := PackedVector2Array([pos + dir * 14.0 + side * 15.0, pos + dir * 14.0 - side * 15.0, tail - side * 13.0, tail + side * 13.0])
	draw_colored_polygon(body, Palette.CREAM)
	draw_colored_polygon(PackedVector2Array([pos + dir * 14.0 + side * 15.0, pos + dir * 14.0 - side * 15.0, pos + dir * 42.0]), Palette.DINER_RED)
	draw_circle(pos + dir * 2.0, 8.0, Color("#457B9D"))
	draw_circle(pos + dir * 4.0 - side * 3.0, 3.0, Color(1, 1, 1, 0.7))
