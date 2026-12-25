extends Node
## Adds a fallback font to Godot's default font so symbols it lacks
## (₡, ⚙, ♥, ☹, →) still render. Desktop builds could borrow these from
## system fonts, but web builds can't, so the fallback ships with the game.
##
## Text in the 3D view is drawn much smaller than its font size, which breaks
## the letters up unless the font has mipmaps, so both fonts get them.

const FALLBACKS := ["res://assets/fonts/DejaVuSans-Bold.ttf"]

## Extra-bold, for signs that have to be read from across the room.
var heavy := FontVariation.new()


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
	for f in [base] + list:
		if f is FontFile:
			(f as FontFile).generate_mipmaps = true
	heavy.base_font = base
	heavy.variation_embolden = 0.9
	heavy.spacing_glyph = 1


## How wide `text` is in the heavy font, in multiples of its size.
func heavy_width(text: String) -> float:
	return heavy.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0
