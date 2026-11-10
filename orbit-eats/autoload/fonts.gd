extends Node
## Adds a fallback font to Godot's default font so symbols it lacks
## (₡, ⚙, ♥, ☹, →) still render. Desktop builds could borrow these from
## system fonts, but web builds can't, so the fallback ships with the game.

const FALLBACKS := ["res://assets/fonts/DejaVuSans-Bold.ttf"]


func _ready() -> void:
	var base := ThemeDB.fallback_font
	if base == null:
		return
	var list: Array[Font] = base.fallbacks.duplicate()
	for path in FALLBACKS:
		var f: Font = load(path)
		if f and not list.has(f):
			list.append(f)
	base.fallbacks = list
