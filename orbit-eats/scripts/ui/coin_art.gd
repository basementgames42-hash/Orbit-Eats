class_name CoinArt
extends Control
## The game's gold coin, as big as the control allows (see Ink.coin).


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	Ink.coin(self, size * 0.5, minf(size.x, size.y) * 0.5)
