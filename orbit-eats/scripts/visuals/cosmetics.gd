class_name Cosmetics
extends RefCounted
## The Wardrobe: looks (global.json "cosmetics") from alien collections,
## weekend events and the Shop ("gems": its price in Star Gems), one equipped
## per slot (outfit, hat, extra, tray, robot skin) in GameState.equipped.
##  - Outfits, the Golden Tray and robot skins recolour the shared palette
##    ("swaps": palette swatch name -> colour), so they fit every model.
##  - Hats and extras are small accessories attached to the captain.

const ACCESSORY_META := "cosmetic_accessory"


static func defs() -> Array:
	return BalanceDB.get_global("cosmetics", [])


static func slots() -> Array:
	return BalanceDB.get_global("cosmetic_slots", [])


static func def(id: String) -> Dictionary:
	for c: Dictionary in defs():
		if c["id"] == id:
			return c
	return {}


static func in_slot(slot: String) -> Array:
	return defs().filter(func(c: Dictionary) -> bool: return c.get("slot") == slot)


static func owned(id: String) -> bool:
	return GameState.cosmetics.has(id)


## The equipped cosmetic id for a slot ("" = default look).
static func equipped(slot: String) -> String:
	var id := str(GameState.equipped.get(slot, ""))
	return id if owned(id) else ""


static func equip(slot: String, id: String) -> bool:
	if not id.is_empty() and (not owned(id) or def(id).get("slot") != slot):
		return false
	if id.is_empty():
		GameState.equipped.erase(slot)
	else:
		GameState.equipped[slot] = id
	EventBus.cosmetics_changed.emit()
	return true


## What a look costs in Star Gems (0 = not for sale).
static func gem_price(id: String) -> int:
	return int(def(id).get("gems", 0))


## Buys a look with Star Gems and puts it on.
static func buy(id: String) -> bool:
	var price := gem_price(id)
	if owned(id) or price <= 0 or not GameState.try_spend_gems(price):
		return false
	GameState.cosmetics[id] = true
	Analytics.log_event("look_bought", {"look": id, "gems": price})
	equip(str(def(id).get("slot", "")), id)
	return true


## The look for a slot: from `look` (slot -> id) if given, else what's equipped.
static func _worn(slot: String, look: Variant) -> String:
	return str((look as Dictionary).get(slot, "")) if look is Dictionary else equipped(slot)


static func _swaps_for(slot_ids: Array, look: Variant = null) -> Dictionary:
	var out := {}
	for slot: String in slot_ids:
		var id := _worn(slot, look)
		if not id.is_empty():
			out.merge(def(id).get("swaps", {}), true)
	return out


static func captain_swaps(look: Variant = null) -> Dictionary:
	return _swaps_for(["outfit", "tray"], look)


static func robot_swaps(look: Variant = null) -> Dictionary:
	return _swaps_for(["robot_skin"], look)


# --- Applying ------------------------------------------------------------------

static func _recolour(root: Node, swaps: Dictionary) -> void:
	var mat := ModelFactory.palette_variant(swaps)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).get_meta(ACCESSORY_META, false):
			continue
		var m := (mi as MeshInstance3D).material_override
		# Only palette-textured meshes (Blender assets), not greybox colours.
		if m is ShaderMaterial and ModelFactory.palette_texture_of(m) != null:
			(mi as MeshInstance3D).material_override = ModelFactory.character_material(mat.albedo_texture)
		elif m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture != null:
			(mi as MeshInstance3D).material_override = mat


## Recolours the captain's art model and attaches the equipped hat/extra.
## `model` is the captain's Model node; `head` its captain_head (or null).
## `look` (slot -> id) shows a look that isn't equipped, for pictures.
static func apply_captain(model: Node3D, head: Node3D, look: Variant = null) -> void:
	var art := model.find_child("captain", false, false) as Node3D
	# Recolour only the art (the tray's carried food lives under the model too).
	if art:
		_recolour(art, captain_swaps(look))
		ModelFactory.make_character(art)
	for n in model.find_children("*", "Node3D", true, false):
		if n.get_meta(ACCESSORY_META, false) and n.get_parent() and not n.get_parent().get_meta(ACCESSORY_META, false):
			n.get_parent().remove_child(n)
			n.queue_free()
	# The art model is turned 180° to face -Z; accessories go inside it so
	# "front" is local +Z like the rest of the Blender model.
	var body_space: Node3D = art.get_child(0) if art and art.get_child_count() > 0 else model
	var head_space: Node3D = head if head else body_space
	var toque := head.get_node_or_null("chef_hat") as Node3D if head else null
	if toque:
		toque.visible = not FULL_HATS.has(str(def(_worn("hat", look)).get("accessory", "")))
	for slot in ["hat", "extra"]:
		var id := _worn(slot, look)
		if id.is_empty():
			continue
		var kind := str(def(id).get("accessory", ""))
		var acc := accessory(kind)
		if acc == null:
			continue
		var parent := head_space if HEAD_KINDS.has(kind) else body_space
		parent.add_child(acc)


## `art` is the robot model from ModelFactory.robot (not the node holding
## its carry stack).
static func apply_robot(art: Node3D, look: Variant = null) -> void:
	_recolour(art, robot_swaps(look))
	ModelFactory.make_character(art)


static func _mark(n: Node3D) -> Node3D:
	n.set_meta(ACCESSORY_META, true)
	for c in n.find_children("*", "Node3D", true, false):
		c.set_meta(ACCESSORY_META, true)
	return n


## Worn on the head (the rest hang on the body).
const HEAD_KINDS: Array[String] = ["crown", "halo", "goggles", "badge", "antenna", "planet_hat", "top_hat", "carhop_cap", "lantern_hat"]
## Whole hats that go on instead of the chef's hat.
const FULL_HATS: Array[String] = ["top_hat", "carhop_cap", "lantern_hat"]
const GOLD := Color("#FFC93C")
const INK := Color("#2B2D42")


## A hat or extra, or null. Positions are in the captain model's space: chef
## hat from 0.98 to 1.55 m, face front at +Z ≈ 0.28, neck ≈ 0.68, feet at 0.
static func accessory(kind: String) -> Node3D:
	if not HEAD_KINDS.has(kind) and not kind in ["scarf", "boots", "bow_tie"]:
		return null
	var root := Node3D.new()
	root.name = "Accessory_" + kind
	root.add_child(ModelFactory.toon(PropKit.cached("wear_" + kind, _draw_accessory.bind(kind), false), "Part"))
	return _mark(root)


static func _draw_accessory(k: PropKit, kind: String) -> void:
	match kind:
		"crown":  # Volcano Crown: gold, with lava bubbling inside
			k.lathe(PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.235, 0.0), Vector2(0.24, 0.05), Vector2(0.225, 0.14), Vector2(0.2, 0.14)]), Vector3(0, 1.47, 0), GOLD, 0.12)
			k.ball(0.2, Vector3(0, 1.55, 0), Color("#FF5A1F"), Vector3(1, 0.42, 1), 0.7)
			k.ball(0.055, Vector3(0.05, 1.635, 0.05), Color("#FFD23F"), Vector3.ONE, 0.8)
			for i in 6:
				var a := TAU * i / 6.0 + PI * 0.5
				var out := Vector3(cos(a), 0, sin(a))
				k.cyl(0.062, 0.012, 0.16, Vector3(0, 1.66, 0) + out * 0.215, GOLD, 0.12)
				k.ball(0.036, Vector3(0, 1.755, 0) + out * 0.215, Color("#FF6B35") if i % 2 == 0 else Color("#FFF0B8"), Vector3.ONE, 0.5)
			k.crystal(0.055, 0.13, Vector3(0, 1.48, 0.235), Color("#E63946"), 0.4)
		"halo":  # Cloud Halo: a ring of little clouds
			for i in 9:
				var a := TAU * i / 9.0
				k.ball(0.1 + 0.02 * (i % 3), Vector3(cos(a) * 0.29, 1.76 + 0.016 * (i % 2), sin(a) * 0.29), Color("#FFFFFF") if i % 2 == 0 else Color("#D9ECFF"), Vector3(1, 0.85, 1), 0.3)
		"goggles":  # Storm Goggles, pushed up onto the hat band
			k.torus(0.292, 0.032, Vector3(0, 1.1, 0), Color("#5A3E85"), 0.0, Vector3.ZERO, Vector3(1, 1.5, 1))
			for x in [-0.115, 0.115]:
				k.cyl(0.105, 0.105, 0.09, Vector3(x, 1.1, 0.29), Color("#3A2A58"), 0.0, Vector3(PI * 0.5, 0, x * 0.0), 0.02)
				k.torus(0.095, 0.022, Vector3(x, 1.1, 0.335), Color("#E9EEF5"), 0.0, Vector3(PI * 0.5, 0, 0))
				k.cyl(0.088, 0.088, 0.03, Vector3(x, 1.1, 0.33), Color("#5CE1F2"), 0.35, Vector3(PI * 0.5, 0, 0), 0.01)
				k.ball(0.022, Vector3(x - 0.03, 1.135, 0.348), Color.WHITE, Vector3(1.3, 0.8, 0.5), 0.6)
		"badge":  # Cocoa Mug Badge, pinned to the front of the hat
			k.cyl(0.118, 0.118, 0.035, Vector3(0, 1.155, 0.285), GOLD, 0.1, Vector3(PI * 0.5 - 0.1, 0, 0), 0.012)
			k.cyl(0.098, 0.098, 0.03, Vector3(0, 1.155, 0.298), Color("#FFF4E0"), 0.0, Vector3(PI * 0.5 - 0.1, 0, 0), 0.008)
			k.box(Vector3(0.088, 0.085, 0.04), Vector3(-0.012, 1.14, 0.318), Color("#C2453D"), 0.018)
			k.torus(0.026, 0.009, Vector3(0.042, 1.14, 0.32), Color("#C2453D"), 0.0, Vector3(PI * 0.5, 0, 0))
			for x in [-0.036, -0.008, 0.018]:
				k.ball(0.021, Vector3(x, 1.188, 0.322), Color.WHITE, Vector3.ONE, 0.2)
		"scarf":  # Snowflake Scarf
			k.torus(0.31, 0.085, Vector3(0, 0.7, 0.01), Color("#6DB9E8"), 0.0, Vector3(0.06, 0, 0), Vector3(1, 0.95, 1))
			for i in 9:
				var a := TAU * i / 9.0
				k.ball(0.05, Vector3(cos(a) * 0.36, 0.735, sin(a) * 0.36), Color.WHITE, Vector3(0.75, 1.15, 0.75))
			for s: Array in [[0.17, 0.36, 0.12], [0.03, 0.27, -0.05]]:
				k.push(Vector3(s[0], 0.66, 0.37), Vector3(-0.12, 0, s[2]))
				k.box(Vector3(0.14, s[1], 0.05), Vector3(0, -s[1] * 0.5, 0), Color("#6DB9E8"), 0.02)
				k.box(Vector3(0.146, 0.05, 0.056), Vector3(0, -s[1] + 0.085, 0), Color.WHITE, 0.015)
				for x in [-0.045, 0.0, 0.045]:
					k.cyl(0.017, 0.012, 0.07, Vector3(x, -s[1] - 0.025, 0), Color.WHITE)
				k.pop()
			k.push(Vector3(0.165, 0.52, 0.42), Vector3(-0.12, 0, 0.12))
			for i in 3:
				k.box(Vector3(0.1, 0.018, 0.016), Vector3.ZERO, Color.WHITE, 0.006, 0.4, Vector3(0, 0, PI * i / 3.0))
			k.pop()
		"boots":  # Ember Boots
			for x in [-0.15, 0.15]:
				k.ball(1.0, Vector3(x, 0.035, 0.085), Color("#FFB627"), Vector3(0.13, 0.04, 0.178), 0.8)   # glowing sole
				k.ball(1.0, Vector3(x, 0.105, 0.11), Color("#3B2F4A"), Vector3(0.118, 0.095, 0.15))
				k.cyl(0.108, 0.112, 0.2, Vector3(x, 0.15, 0.0), Color("#3B2F4A"), 0.0, Vector3.ZERO, 0.02)
				k.torus(0.104, 0.034, Vector3(x, 0.255, 0.0), GOLD, 0.15)
				# Flames licking up from the toe and the ankle.
				for f: Array in [[Vector3(0, 0.1, 0.235), 0.0, 1.05], [Vector3(signf(x) * 0.122, 0.12, 0.06), signf(x) * PI * 0.5, 1.15]]:
					k.push(Vector3(x, 0, 0) + f[0], Vector3(-0.2 if is_zero_approx(f[1]) else 0.0, f[1], 0), Vector3.ONE * f[2])
					k.plate(PackedVector2Array([Vector2(0.01, 0.12), Vector2(0.05, 0.03), Vector2(0.055, -0.03), Vector2(0.025, -0.065), Vector2(-0.025, -0.065), Vector2(-0.055, -0.03), Vector2(-0.045, 0.04), Vector2(-0.025, 0.015)]),
						0.024, Vector3.ZERO, Color("#FF6A1F"), 0.006, 0.5)
					k.plate(PackedVector2Array([Vector2(0, 0.05), Vector2(0.026, 0.0), Vector2(0.026, -0.03), Vector2(0, -0.052), Vector2(-0.026, -0.03), Vector2(-0.026, 0.0)]),
						0.024, Vector3(0, 0, 0.008), Color("#FFD23F"), 0.004, 0.7)
					k.pop()
		"antenna":  # Star Antenna
			k.cyl(0.07, 0.055, 0.05, Vector3(0, 1.57, 0), INK)
			k.tube(PackedVector3Array([Vector3(0, 1.58, 0), Vector3(0.015, 1.7, 0), Vector3(0, 1.8, 0)]), 0.02, Color("#C9D2DE"))
			k.plate(PropKit.star(5, 0.15, 0.075), 0.07, Vector3(0, 1.92, 0), GOLD, 0.028, 0.45)
		"bow_tie":
			for s in [-1.0, 1.0]:
				k.plate(PackedVector2Array([Vector2(0, 0.03), Vector2(s * 0.15, 0.095), Vector2(s * 0.175, 0.06), Vector2(s * 0.175, -0.06), Vector2(s * 0.15, -0.095), Vector2(0, -0.03)]),
					0.07, Vector3(0, 0.665, 0.345), Color("#E63946"), 0.022)
			k.box(Vector3(0.07, 0.085, 0.09), Vector3(0, 0.665, 0.35), Color("#B51F33"), 0.03)
		"top_hat":  # Ringmaster Hat
			k.lathe(PackedVector2Array([Vector2(0, 0.0), Vector2(0.4, 0.02), Vector2(0.43, 0.055), Vector2(0.41, 0.07), Vector2(0.28, 0.04), Vector2(0.27, 0.05)]), Vector3(0, 0.95, 0), Color("#C62839"))
			k.lathe(PackedVector2Array([Vector2(0.275, 0.0), Vector2(0.265, 0.2), Vector2(0.3, 0.44), Vector2(0.28, 0.465), Vector2(0, 0.45)]), Vector3(0, 0.98, 0), Color("#E63946"))
			k.lathe(PackedVector2Array([Vector2(0.27, 0.0), Vector2(0.288, 0.01), Vector2(0.283, 0.1), Vector2(0.262, 0.11)]), Vector3(0, 0.995, 0), GOLD, 0.1)
			k.plate(PropKit.star(5, 0.1, 0.048), 0.04, Vector3(0, 1.06, 0.3), Color("#FFF6CF"), 0.012, 0.4)
		"carhop_cap":  # Carhop Cap: a soda-jerk cap at a jaunty angle
			k.push(Vector3(0, 0.96, 0), Vector3(0, 0, -0.1), Vector3(0.86, 1, 1.16))
			k.lathe(PackedVector2Array([Vector2(0, 0.0), Vector2(0.32, 0.0), Vector2(0.33, 0.03), Vector2(0.31, 0.2), Vector2(0.25, 0.27), Vector2(0.12, 0.3), Vector2(0, 0.305)]), Vector3.ZERO, Color("#2EC4B6"))
			k.box(Vector3(0.02, 0.03, 0.3), Vector3(0, 0.294, 0), Color("#1E948A"), 0.008)   # the fold along the top
			k.lathe(PackedVector2Array([Vector2(0.31, 0.0), Vector2(0.342, 0.0), Vector2(0.34, 0.075), Vector2(0.31, 0.08)]), Vector3(0, 0.005, 0), Color("#FFF4E0"))
			k.lathe(PackedVector2Array([Vector2(0.31, 0.0), Vector2(0.346, 0.0), Vector2(0.345, 0.028), Vector2(0.31, 0.03)]), Vector3(0, 0.027, 0), Color("#E63946"))
			k.pop()
			k.plate(PropKit.star(5, 0.075, 0.036), 0.035, Vector3(0.0, 1.1, 0.375), GOLD, 0.01, 0.35, Vector3(-0.15, 0, 0))
		"lantern_hat":  # Paper Lantern Hat
			k.push(Vector3(0, 0.045, 0))
			k.cyl(0.3, 0.29, 0.05, Vector3(0, 0.965, 0), Color("#4A2A22"))
			var ribs := PackedVector2Array([Vector2(0.24, 0.0)])
			for i in 6:
				var t := (i + 0.5) / 6.0
				var r := 0.25 + 0.1 * sin(t * PI)
				ribs.append(Vector2(r + 0.012, t * 0.42 - 0.012))
				ribs.append(Vector2(r - 0.012, t * 0.42 + 0.03))
			ribs.append(Vector2(0.24, 0.42))
			k.lathe(ribs, Vector3(0, 0.98, 0), Color("#FF8A3D"), 0.5)
			k.cyl(0.25, 0.23, 0.05, Vector3(0, 1.42, 0), Color("#4A2A22"))
			k.cyl(0.13, 0.09, 0.05, Vector3(0, 1.465, 0), GOLD, 0.1)
			k.tube(PackedVector3Array([Vector3(0.24, 1.42, 0.05), Vector3(0.33, 1.4, 0.07), Vector3(0.35, 1.3, 0.08)]), 0.012, GOLD)
			k.cyl(0.03, 0.018, 0.12, Vector3(0.35, 1.24, 0.08), Color("#E63946"))
			k.pop()
		"planet_hat":  # Planet Hat: a ringed planet in orbit over the hat
			k.ball(0.17, Vector3(0, 1.76, 0), Color("#B48CF2"))
			k.torus(0.158, 0.024, Vector3(0, 1.79, 0), Color("#D8C2FF"), 0.0, Vector3.ZERO, Vector3(1, 0.8, 1))
			k.torus(0.155, 0.022, Vector3(0, 1.7, 0), Color("#8E63D9"), 0.0, Vector3.ZERO, Vector3(1, 0.8, 1))
			k.torus(0.265, 0.034, Vector3(0, 1.76, 0), GOLD, 0.2, Vector3(0.36, 0, 0.26), Vector3(1, 0.35, 1))
			k.ball(0.04, Vector3(0.22, 1.92, 0.06), Color("#FFF0B8"), Vector3.ONE, 0.4)
