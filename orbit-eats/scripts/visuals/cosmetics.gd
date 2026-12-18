class_name Cosmetics
extends RefCounted
## The Wardrobe: cosmetics (global.json "cosmetics") earned from Codex
## rewards and Weekly Events, one equipped per slot (outfit, hat, extra,
## tray, robot skin) in GameState.equipped.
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


static func _swaps_for(slot_ids: Array) -> Dictionary:
	var out := {}
	for slot: String in slot_ids:
		var id := equipped(slot)
		if not id.is_empty():
			out.merge(def(id).get("swaps", {}), true)
	return out


static func captain_swaps() -> Dictionary:
	return _swaps_for(["outfit", "tray"])


static func robot_swaps() -> Dictionary:
	return _swaps_for(["robot_skin"])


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
static func apply_captain(model: Node3D, head: Node3D) -> void:
	var art := model.find_child("captain", false, false) as Node3D
	# Recolour only the art (the tray's carried food lives under the model too).
	if art:
		_recolour(art, captain_swaps())
		ModelFactory.make_character(art)
	for n in model.find_children("*", "Node3D", true, false):
		if n.get_meta(ACCESSORY_META, false) and n.get_parent() and not n.get_parent().get_meta(ACCESSORY_META, false):
			n.get_parent().remove_child(n)
			n.queue_free()
	# The art model is turned 180° to face -Z; accessories go inside it so
	# "front" is local +Z like the rest of the Blender model.
	var body_space: Node3D = art.get_child(0) if art and art.get_child_count() > 0 else model
	var head_space: Node3D = head if head else body_space
	for slot in ["hat", "extra"]:
		var id := equipped(slot)
		if id.is_empty():
			continue
		var kind := str(def(id).get("accessory", ""))
		var acc := accessory(kind)
		if acc == null:
			continue
		var parent := head_space if kind in ["crown", "halo", "goggles", "badge", "antenna", "planet_hat", "top_hat", "carhop_cap", "lantern_hat"] else body_space
		parent.add_child(acc)


## `art` is the robot model from ModelFactory.robot (not the node holding
## its carry stack).
static func apply_robot(art: Node3D) -> void:
	_recolour(art, robot_swaps())
	ModelFactory.make_character(art)


static func _mark(n: Node3D) -> Node3D:
	n.set_meta(ACCESSORY_META, true)
	for c in n.find_children("*", "Node3D", true, false):
		c.set_meta(ACCESSORY_META, true)
	return n


static func _part(mesh: Mesh, color: Color, pos: Vector3, emission: float = 0.0, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Palette.mat(color, emission)
	mi.position = pos
	mi.rotation_degrees = rot
	return mi


static func _cyl(r: float, h: float, top: float = -1.0, seg: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 8
	return t


## Builds a hat/extra accessory (positions in the captain model's space:
## chef hat top ≈ 1.52 m, face front at +Z ≈ 0.28, neck ≈ 0.68, feet at 0).
static func accessory(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Accessory_" + kind
	match kind:
		"crown":
			root.add_child(_part(_cyl(0.19, 0.12), Palette.COIN_GOLD, Vector3(0, 1.56, 0), 0.4))
			for i in 5:
				var a := i * TAU / 5.0
				root.add_child(_part(_cyl(0.05, 0.14, 0.0, 6), Palette.COIN_GOLD, Vector3(cos(a) * 0.16, 1.69, sin(a) * 0.16), 0.4))
			var gem := SphereMesh.new()
			gem.radius = 0.045
			gem.height = 0.09
			root.add_child(_part(gem, Color("#FF6B35"), Vector3(0, 1.57, 0.19), 2.0))
		"halo":
			root.add_child(_part(_torus(0.17, 0.23), Color("#F7F3FF"), Vector3(0, 1.75, 0), 1.8))
		"goggles":
			root.add_child(_part(_torus(0.29, 0.33), Color("#4A3470"), Vector3(0, 1.08, 0)))
			for x in [-0.11, 0.11]:
				root.add_child(_part(_cyl(0.075, 0.06), Color("#CDB4DB"), Vector3(x, 1.08, 0.3), 0.8, Vector3(90, 0, 0)))
				root.add_child(_part(_torus(0.07, 0.095), Palette.CHROME, Vector3(x, 1.08, 0.33), 0.0, Vector3(90, 0, 0)))
		"badge":
			root.add_child(_part(_cyl(0.08, 0.03), Color("#7B4B2A"), Vector3(0, 1.28, 0.24), 0.0, Vector3(80, 0, 0)))
			root.add_child(_part(_cyl(0.05, 0.035), Palette.CREAM, Vector3(0, 1.28, 0.255), 0.3, Vector3(80, 0, 0)))
		"scarf":
			root.add_child(_part(_torus(0.27, 0.42), Color("#8ECAE6"), Vector3(0, 0.72, 0)))
			var tail := BoxMesh.new()
			tail.size = Vector3(0.14, 0.34, 0.06)
			root.add_child(_part(tail, Color("#F1FAFF"), Vector3(0.2, 0.56, 0.36), 0.0, Vector3(10, 0, 15)))
		"boots":
			for x in [-0.15, 0.15]:
				var boot := BoxMesh.new()
				boot.size = Vector3(0.18, 0.12, 0.26)
				root.add_child(_part(boot, Color("#FF6B35"), Vector3(x, 0.06, 0.04), 1.6))
		"antenna":
			root.add_child(_part(_cyl(0.025, 0.32), Palette.CHROME, Vector3(0, 1.66, 0)))
			var star := SphereMesh.new()
			star.radius = 0.08
			star.height = 0.16
			root.add_child(_part(star, Palette.COIN_GOLD, Vector3(0, 1.86, 0), 2.0))
		"bow_tie":
			for x in [-0.09, 0.09]:
				var wing := _cyl(0.09, 0.14, 0.0, 4)
				root.add_child(_part(wing, Palette.DINER_RED, Vector3(x, 0.66, 0.33), 0.0, Vector3(0, 0, 90 if x > 0 else -90)))
			var knot := SphereMesh.new()
			knot.radius = 0.04
			knot.height = 0.08
			root.add_child(_part(knot, Color("#B8323F"), Vector3(0, 0.66, 0.34)))
		"top_hat":
			# Ringmaster Hat: tall red top hat with a gold band and a star.
			root.add_child(_part(_cyl(0.27, 0.03), Color("#2B2D42"), Vector3(0, 1.54, 0)))
			root.add_child(_part(_cyl(0.17, 0.3), Palette.DINER_RED, Vector3(0, 1.7, 0), 0.2))
			root.add_child(_part(_cyl(0.175, 0.06), Palette.COIN_GOLD, Vector3(0, 1.59, 0), 0.5))
			root.add_child(_part(_cyl(0.172, 0.02), Color("#2B2D42"), Vector3(0, 1.855, 0)))
			var star := SphereMesh.new()
			star.radius = 0.045
			star.height = 0.09
			root.add_child(_part(star, Color("#FFF3B0"), Vector3(0, 1.6, 0.175), 2.0))
		"carhop_cap":
			# Carhop Cap: a teal soda-jerk cap with a red stripe and a star badge.
			root.add_child(_part(_cyl(0.2, 0.14, 0.19), Color("#2EC4B6"), Vector3(0, 1.6, 0)))
			root.add_child(_part(_cyl(0.205, 0.04), Palette.DINER_RED, Vector3(0, 1.58, 0)))
			root.add_child(_part(_cyl(0.16, 0.02), Color("#F1FAEE"), Vector3(0, 1.55, 0.16)))
			var badge := SphereMesh.new()
			badge.radius = 0.04
			badge.height = 0.08
			root.add_child(_part(badge, Palette.COIN_GOLD, Vector3(0, 1.63, 0.2), 1.2))
		"lantern_hat":
			# Paper Lantern Hat: a little glowing lantern on a gold stand.
			root.add_child(_part(_cyl(0.06, 0.08), Color("#3E2420"), Vector3(0, 1.56, 0)))
			var lamp := SphereMesh.new()
			lamp.radius = 0.14
			lamp.height = 0.34
			root.add_child(_part(lamp, Color("#FF8C42"), Vector3(0, 1.77, 0), 2.0))
			root.add_child(_part(_cyl(0.07, 0.03), Color("#3E2420"), Vector3(0, 1.93, 0)))
			root.add_child(_part(_cyl(0.01, 0.12), Palette.COIN_GOLD, Vector3(0, 1.58, 0), 0.6))
		"planet_hat":
			var ball := SphereMesh.new()
			ball.radius = 0.13
			ball.height = 0.26
			root.add_child(_part(ball, Color("#CDB4DB"), Vector3(0, 1.66, 0)))
			root.add_child(_part(_torus(0.17, 0.23), Palette.COIN_GOLD, Vector3(0, 1.66, 0), 0.6, Vector3(20, 0, 15)))
		_:
			return null
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _mark(root)
