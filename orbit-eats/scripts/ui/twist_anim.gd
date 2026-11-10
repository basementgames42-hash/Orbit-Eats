class_name TwistAnim
extends Control
## The 3-second looping illustration on a twist card, drawn in 2D so it works
## in menus while the game is paused.

const LOOP := 3.0

@export var twist_id: String = "hot_food"

var _t: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(200, 200)


func _process(delta: float) -> void:
	_t = fmod(_t + delta, LOOP)
	queue_redraw()


func _draw() -> void:
	draw_circle(size * 0.5, minf(size.x, size.y) * 0.48, Color(1, 0.956863, 0.878431))
	match twist_id:
		"hot_food":
			_draw_hot_food()
		"ice_floor":
			_draw_ice()
		"low_gravity":
			_draw_gravity()
		"heat_tiles":
			_draw_heat()


func _phase() -> float:
	return _t / LOOP


## Burger with rising steam; "+25%" pops up near the end of the loop.
func _draw_hot_food() -> void:
	var c := size * 0.5 + Vector2(0, 30)
	var bun := Palette.BUN
	draw_rect(Rect2(c + Vector2(-50, 10), Vector2(100, 18)), bun)
	draw_rect(Rect2(c + Vector2(-56, -6), Vector2(112, 16)), Palette.PATTY_GREEN)
	var top := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		top.append(c + Vector2(cos(a) * 52, -6 + sin(a) * 34))
	draw_colored_polygon(top, bun)
	for i in 3:
		var p := fmod(_phase() * 2.0 + i / 3.0, 1.0)
		var base := c + Vector2(-30 + i * 30, -50 - p * 50)
		var pts := PackedVector2Array()
		for k in 6:
			pts.append(base + Vector2(sin(k * 1.2 + p * TAU) * 6, -k * 6))
		draw_polyline(pts, Color(0.55, 0.6, 0.68, 1.0 - p), 5.0, true)
	if _phase() > 0.6:
		var s := clampf((_phase() - 0.6) * 6.0, 0.0, 1.0)
		var font := ThemeDB.fallback_font
		draw_string(font, c + Vector2(10, -90), "+25%", HORIZONTAL_ALIGNMENT_LEFT, -1, int(34 * s), Palette.DINER_RED)


func _draw_ice() -> void:
	var c := size * 0.5
	draw_rect(Rect2(c + Vector2(-70, 20), Vector2(140, 20)), Color("#8ECAE6"))
	var x := -50.0 + _phase() * 100.0
	draw_circle(c + Vector2(x, 0), 18, Palette.DINER_RED)
	draw_line(c + Vector2(x - 40, 0), c + Vector2(x - 22, 0), Color("#8ECAE6"), 4)


func _draw_gravity() -> void:
	var c := size * 0.5
	var p := _phase()
	draw_rect(Rect2(c + Vector2(-80, 40), Vector2(50, 14)), Color("#CDB4DB"))
	draw_rect(Rect2(c + Vector2(30, 40), Vector2(50, 14)), Color("#CDB4DB"))
	var pos := c + Vector2(-55 + p * 110, 30 - sin(p * PI) * 70)
	draw_circle(pos, 16, Palette.DINER_RED)


func _draw_heat() -> void:
	var c := size * 0.5
	var glow := 0.5 + 0.5 * sin(_phase() * TAU)
	for i in 3:
		var col := Color("#2B2D42").lerp(Color("#FF6B35"), glow if i == 1 else 0.0)
		draw_rect(Rect2(c + Vector2(-75 + i * 52, -20), Vector2(46, 46)), col)
