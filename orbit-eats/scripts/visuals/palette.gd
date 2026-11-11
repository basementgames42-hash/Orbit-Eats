class_name Palette
extends RefCounted
## Shared colours from the design doc, plus a material cache so every greybox
## mesh with the same colour shares one material.

const DINER_RED := Color("#E84855")
const CREAM := Color("#FFF4E0")
const CHROME := Color("#B8C4CC")
const ROBOT_TEAL := Color("#2EC4B6")
const COIN_GOLD := Color("#FFC93C")

const CRATER_GREY := Color("#8D99AE")
const DOME_BLUE := Color("#A8DADC")
const EARTH_BLUE := Color("#457B9D")

const BLORP_GREEN := Color("#7BD389")
const ZIPPER_YELLOW := Color("#FFE156")
const GLOOMER_PURPLE := Color("#8E6CC4")
const PATTY_GREEN := Color("#6EE36E")
const BUN := Color("#E9A55B")
const CASH_GREEN := Color("#5CB85C")
const DARK := Color("#2B2D42")

const CLOUD_LILAC := Color("#CDB4DB")
const SUNSET_ORANGE := Color("#FFB563")
const STORM_PURPLE := Color("#6A4C93")

static var _cache: Dictionary = {}


static func mat(color: Color, emission: float = 0.0, roughness: float = 0.8) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), emission, roughness]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	_cache[key] = m
	return m
