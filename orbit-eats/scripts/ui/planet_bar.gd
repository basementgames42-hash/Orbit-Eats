class_name PlanetBar
extends Control
## Slim planet progress bar under the goal: fills through the planet's unlock
## order, with chests at the points in global "planet_chests" and the rocket
## at the end. A chest that's been reached bounces and glows; tapping it
## opens it (gems, a Mystery Crate, boost time). Hidden during the tutorial.

signal chest_opened(index: int, text: String)

const TRACK_H := 16.0
const CHEST := 70.0
const PAD_X := 26.0
const FILL := Color("#5AD8FF")
const FILL_DARK := Color("#2E8FB8")

var _chests: Array[Button] = []
var _shown_progress: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	name = "PlanetBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	offset_left = -300
	offset_right = 300
	offset_top = 304
	offset_bottom = 304 + CHEST
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	for i in GameState.planet_chests().size():
		var b := Button.new()
		b.name = "Chest%d" % i
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(CHEST, CHEST)
		b.size = Vector2(CHEST, CHEST)
		b.pivot_offset = b.size * 0.5
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.draw.connect(_draw_chest.bind(b, i))
		b.pressed.connect(_on_chest_pressed.bind(i))
		add_child(b)
		_chests.append(b)
	resized.connect(_layout)
	for sig: Signal in [EventBus.unlock_purchased, EventBus.planet_changed]:
		sig.connect(func(_a: Variant = null) -> void: refresh())
	EventBus.tutorial_finished.connect(refresh)
	_shown_progress = GameState.planet_progress()
	refresh()
	_layout.call_deferred()


var _was_ready: Dictionary = {}


func refresh() -> void:
	visible = GameState.tutorial_done and not GameState.planet_chests().is_empty()
	for i in _chests.size():
		var ready := GameState.chest_ready(i)
		if ready and not _was_ready.get(i, true) and visible:
			# Just reached: pulse the bar and point it out (once ever).
			pivot_offset = size * 0.5
			scale = Vector2.ONE * 1.08
			create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			EventBus.sfx_requested.emit("popup")
			EventBus.onboarding_hint.emit("planet_chest", "A chest is ready! Tap it on the progress bar under your goal.")
		_was_ready[i] = ready
	for i in _chests.size():
		_chests[i].disabled = not GameState.chest_ready(i)
		_chests[i].mouse_filter = Control.MOUSE_FILTER_STOP if GameState.chest_ready(i) else Control.MOUSE_FILTER_IGNORE
		_chests[i].queue_redraw()
	queue_redraw()


func _track_rect() -> Rect2:
	var y := size.y * 0.5 - TRACK_H * 0.5
	return Rect2(PAD_X, y, size.x - PAD_X * 2.0 - 30.0, TRACK_H)


func _layout() -> void:
	var tr := _track_rect()
	var chests := GameState.planet_chests()
	for i in _chests.size():
		var at := float((chests[i] as Dictionary).get("at", 0.5))
		_chests[i].position = Vector2(tr.position.x + tr.size.x * at - CHEST * 0.5, size.y * 0.5 - CHEST * 0.5 - 4.0)
		_chests[i].pivot_offset = _chests[i].size * 0.5


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var target := GameState.planet_progress()
	if not is_equal_approx(_shown_progress, target):
		_shown_progress = move_toward(_shown_progress, target, delta * 0.6)
		queue_redraw()
	# Ready chests bounce and wiggle to be tapped.
	for i in _chests.size():
		var b := _chests[i]
		if GameState.chest_ready(i):
			var k := fposmod(_t * 1.3 + i * 0.2, 1.0)
			var hop := absf(sin(k * PI)) if k < 0.5 else 0.0
			b.scale = Vector2.ONE * (1.0 + 0.12 * hop)
			b.rotation = sin(_t * 14.0) * 0.08 * hop
			b.queue_redraw()
		elif b.rotation != 0.0:
			b.rotation = 0.0


func _draw() -> void:
	# Soft pill behind everything.
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.09, 0.2, 0.7)
	bg.set_corner_radius_all(int(size.y * 0.5))
	draw_style_box(bg, Rect2(Vector2(0, 6), Vector2(size.x, size.y - 12)))
	var tr := _track_rect()
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.set_corner_radius_all(int(TRACK_H * 0.5))
	draw_style_box(track, tr)
	if _shown_progress > 0.0:
		var fill := StyleBoxFlat.new()
		fill.bg_color = FILL
		fill.border_width_bottom = 4
		fill.border_color = FILL_DARK
		fill.set_corner_radius_all(int(TRACK_H * 0.5))
		draw_style_box(fill, Rect2(tr.position, Vector2(maxf(tr.size.x * _shown_progress, TRACK_H), tr.size.y)))
	# Rocket at the finish.
	var rc := Vector2(tr.end.x + 22.0, size.y * 0.5)
	var done := _shown_progress >= 0.999
	if done:
		draw_circle(rc, 24.0, Color(1.0, 0.8, 0.3, 0.25 + 0.15 * sin(_t * 4.0)))
	var body := Color(1, 0.96, 0.88) if done else Color(0.75, 0.78, 0.86)
	var red := Palette.DINER_RED if done else Color(0.6, 0.45, 0.5)
	draw_colored_polygon(PackedVector2Array([rc + Vector2(-7, 12), rc + Vector2(7, 12), rc + Vector2(7, -6), rc + Vector2(0, -18), rc + Vector2(-7, -6)]), body)
	draw_colored_polygon(PackedVector2Array([rc + Vector2(-7, -6), rc + Vector2(0, -18), rc + Vector2(7, -6)]), red)
	draw_colored_polygon(PackedVector2Array([rc + Vector2(-7, 4), rc + Vector2(-13, 14), rc + Vector2(-7, 12)]), red)
	draw_colored_polygon(PackedVector2Array([rc + Vector2(7, 4), rc + Vector2(13, 14), rc + Vector2(7, 12)]), red)
	draw_circle(rc + Vector2(0, -1), 3.2, Color("#457B9D"))


## A little treasure chest: closed and grey until reached, gold and glowing
## when ready, open and faded once claimed.
func _draw_chest(b: Button, i: int) -> void:
	var c := b.size * 0.5
	var ready := GameState.chest_ready(i)
	var claimed := GameState.chest_claimed(i)
	var w := 52.0
	var h := 40.0
	var gold := Color("#FFC93C")
	var wood := Color("#B5643C")
	if not ready and not claimed:
		gold = Color(0.62, 0.62, 0.7)
		wood = Color(0.42, 0.42, 0.52)
	if claimed:
		gold = gold.lerp(Color(0.6, 0.6, 0.7), 0.5)
		wood = wood.lerp(Color(0.4, 0.4, 0.5), 0.5)
	if ready:
		b.draw_circle(c, 34.0, Color(1.0, 0.85, 0.3, 0.3 + 0.15 * sin(_t * 6.0)))
	var base := Rect2(c + Vector2(-w * 0.5, -h * 0.15), Vector2(w, h * 0.65))
	b.draw_rect(base.grow(2.0), Palette.DARK)
	b.draw_rect(base, wood)
	b.draw_rect(Rect2(base.position + Vector2(w * 0.42, 0), Vector2(w * 0.16, base.size.y)), gold)
	if claimed:
		# Lid flipped open behind, with a check.
		var lid := Rect2(c + Vector2(-w * 0.5, -h * 0.75), Vector2(w, h * 0.42))
		b.draw_rect(lid.grow(2.0), Palette.DARK)
		b.draw_rect(lid, wood.darkened(0.2))
		b.draw_polyline(PackedVector2Array([c + Vector2(-7, 4), c + Vector2(-2, 9), c + Vector2(8, -2)]), Color(0.55, 1.0, 0.6), 4.0)
	else:
		var lid := Rect2(c + Vector2(-w * 0.5 - 2, -h * 0.5), Vector2(w + 4, h * 0.38))
		b.draw_rect(lid.grow(2.0), Palette.DARK)
		b.draw_rect(lid, wood.lightened(0.08))
		b.draw_rect(Rect2(lid.position + Vector2(0, lid.size.y - 4), Vector2(lid.size.x, 4)), gold)
		b.draw_rect(Rect2(c + Vector2(-4, -h * 0.25), Vector2(8, 9)), gold.lightened(0.2))
		if ready:
			# Sparkles.
			for k in 3:
				var a := _t * 2.0 + k * TAU / 3.0
				var p := c + Vector2(cos(a), sin(a) * 0.6) * 32.0 + Vector2(0, -6)
				b.draw_circle(p, 2.5 + sin(_t * 8.0 + k) * 1.0, Color(1, 1, 0.85, 0.9))


func _on_chest_pressed(i: int) -> void:
	var chest := GameState.claim_chest(i)
	if chest.is_empty():
		return
	var b := _chests[i]
	b.rotation = 0.0
	b.scale = Vector2.ONE * 1.5
	b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	EventBus.sfx_requested.emit("crate_open")
	EventBus.camera_shake.emit(0.25)
	AudioManager.haptic_double()
	var text := GameState.chest_reward_text(chest)
	chest_opened.emit(i, text)
	refresh()
