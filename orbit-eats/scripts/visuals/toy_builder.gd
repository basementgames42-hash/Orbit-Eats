class_name ToyBuilder
extends RefCounted
## Code-built toy models for planets 5+, from short specs in the planet
## config ("looks": {"food": {id: spec}, "station": {...}, "species": {...}}),
## in the same chunky diorama style as the Blender sets. A Blender .glb with
## the same name in assets/models still wins (ModelFactory checks it first).
##
## food:    {"shape": bun|cup|box|bowl|skewer|plate|slice|roll|cone|donut|orb,
##           "a", "b", "c"}
## station: {"base", "accent", "top": pot|tank|grill|oven|tap|press|dome|
##           crystal|coil|mixer|belt}
## species: {"body": blob|tall|squat|crab|jelly|fish|orb|cone, "color",
##           "belly", "eyes": 1-3, "extra": antenna|horns|fins|shell|crown|
##           leaf|spikes|halo|ears, "size"}

static var _cache: Dictionary = {}  # "kind:id" -> spec


## The spec for `id` from any planet's config, or {}.
static func look(kind: String, id: String) -> Dictionary:
	var key := kind + ":" + id
	if _cache.has(key):
		return _cache[key]
	var found: Dictionary = {}
	var ids: Array[String] = [BalanceDB.current_planet_id]
	ids.append_array(BalanceDB.planet_ids())
	for pid in ids:
		var looks: Dictionary = BalanceDB.planet_config(pid).get("looks", {})
		var spec: Variant = (looks.get(kind, {}) as Dictionary).get(id)
		if spec is Dictionary:
			found = spec
			break
	_cache[key] = found
	return found


# --- Primitives ------------------------------------------------------------------

static func _mi(mesh: Mesh, color: Color, pos: Vector3, emission: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Palette.mat(color, emission)
	mi.position = pos
	return mi


static func box(size: Vector3, color: Color, pos: Vector3, emission: float = 0.0) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(b, color, pos, emission)


static func cyl(r: float, h: float, color: Color, pos: Vector3, top: float = -1.0, seg: int = 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0.0 else top
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return _mi(c, color, pos)


static func ball(r: float, color: Color, pos: Vector3, squash: float = 1.0, emission: float = 0.0) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0 * squash
	s.radial_segments = 16
	s.rings = 8
	return _mi(s, color, pos, emission)


static func _c(spec: Dictionary, key: String, fallback: String) -> Color:
	return Color(str(spec.get(key, fallback)))


# --- Food (about 0.25 m, stacks on a tray) ----------------------------------------

static func food(id: String, spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var a := _c(spec, "a", "#FFC93C")
	var b := _c(spec, "b", "#E84855")
	var c := _c(spec, "c", "#FFF4E0")
	match str(spec.get("shape", "orb")):
		"bun":
			root.add_child(cyl(0.13, 0.05, a, Vector3(0, 0.025, 0)))
			root.add_child(cyl(0.14, 0.05, b, Vector3(0, 0.075, 0)))
			root.add_child(cyl(0.145, 0.015, c, Vector3(0, 0.105, 0)))
			root.add_child(ball(0.13, a, Vector3(0, 0.12, 0), 0.6))
		"cup":
			root.add_child(cyl(0.085, 0.2, a, Vector3(0, 0.1, 0), 0.105))
			root.add_child(cyl(0.106, 0.03, c, Vector3(0, 0.205, 0)))
			root.add_child(cyl(0.015, 0.14, b, Vector3(0.03, 0.26, 0)))
		"box":
			root.add_child(box(Vector3(0.2, 0.13, 0.13), a, Vector3(0, 0.065, 0)))
			for i in 4:
				root.add_child(box(Vector3(0.03, 0.11, 0.03), b, Vector3(-0.06 + i * 0.04, 0.16, (i % 2) * 0.02)))
		"bowl":
			root.add_child(cyl(0.14, 0.09, a, Vector3(0, 0.045, 0), 0.09))
			root.add_child(ball(0.12, b, Vector3(0, 0.1, 0), 0.55))
			root.add_child(ball(0.04, c, Vector3(0.05, 0.15, 0.03)))
			root.add_child(ball(0.035, c, Vector3(-0.05, 0.14, -0.02)))
		"skewer":
			root.add_child(cyl(0.012, 0.32, c, Vector3(0, 0.16, 0)))
			for i in 3:
				root.add_child(ball(0.065, a if i % 2 == 0 else b, Vector3(0, 0.08 + i * 0.08, 0)))
		"plate":
			root.add_child(cyl(0.16, 0.03, Color("#F1FAEE"), Vector3(0, 0.015, 0)))
			root.add_child(ball(0.08, a, Vector3(-0.06, 0.07, 0), 0.7))
			root.add_child(ball(0.07, b, Vector3(0.06, 0.06, 0.03), 0.7))
			root.add_child(box(Vector3(0.06, 0.05, 0.1), c, Vector3(0.04, 0.05, -0.07)))
		"slice":
			var w := cyl(0.15, 0.09, a, Vector3(0, 0.045, 0), -1.0, 3)
			root.add_child(w)
			root.add_child(cyl(0.152, 0.02, b, Vector3(0, 0.1, 0), -1.0, 3))
			root.add_child(ball(0.03, c, Vector3(0.03, 0.12, 0)))
		"roll":
			for i in 3:
				var x := (float(i) - 1.0) * 0.09
				root.add_child(cyl(0.05, 0.08, a, Vector3(x, 0.04, 0)))
				root.add_child(cyl(0.035, 0.082, c, Vector3(x, 0.04, 0)))
				root.add_child(cyl(0.018, 0.084, b, Vector3(x, 0.04, 0)))
		"cone":
			var cone := cyl(0.07, 0.17, a, Vector3(0, 0.085, 0), 0.0)
			cone.rotation.x = PI
			cone.position.y = 0.085
			root.add_child(cone)
			root.add_child(ball(0.09, b, Vector3(0, 0.2, 0)))
			root.add_child(ball(0.03, c, Vector3(0, 0.29, 0)))
		"donut":
			var tor := TorusMesh.new()
			tor.inner_radius = 0.04
			tor.outer_radius = 0.13
			tor.rings = 18
			tor.ring_segments = 10
			root.add_child(_mi(tor, a, Vector3(0, 0.045, 0)))
			var icing := TorusMesh.new()
			icing.inner_radius = 0.05
			icing.outer_radius = 0.125
			icing.rings = 18
			icing.ring_segments = 8
			var top := _mi(icing, b, Vector3(0, 0.06, 0))
			top.scale = Vector3(1, 0.7, 1)
			root.add_child(top)
		_:
			root.add_child(ball(0.11, a, Vector3(0, 0.11, 0), 1.0, 0.3))
			root.add_child(ball(0.04, b, Vector3(0.05, 0.19, 0.04)))
	return root


# --- Stations (≈1.4 × 1 m, facing -Z) ---------------------------------------------

static func station(id: String, spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var base := _c(spec, "base", "#B8C4CC")
	var accent := _c(spec, "accent", "#E84855")
	root.add_child(box(Vector3(1.45, 0.86, 1.0), base, Vector3(0, 0.43, 0)))
	root.add_child(box(Vector3(1.5, 0.08, 1.05), accent, Vector3(0, 0.9, 0)))
	root.add_child(box(Vector3(1.3, 0.1, 0.04), accent.darkened(0.2), Vector3(0, 0.2, -0.51)))
	match str(spec.get("top", "pot")):
		"pot":
			root.add_child(cyl(0.3, 0.35, Color("#5C677D"), Vector3(0.2, 1.12, 0.1)))
			root.add_child(cyl(0.27, 0.03, accent, Vector3(0.2, 1.3, 0.1), -1.0, 16))
			for i in 3:
				root.add_child(ball(0.06, Color(1, 1, 1, 1), Vector3(0.15 + i * 0.06, 1.42 + i * 0.05, 0.1), 1.0, 0.3))
		"tank":
			root.add_child(cyl(0.3, 0.7, Color("#BDE0FE"), Vector3(0.2, 1.3, 0.15)))
			root.add_child(cyl(0.27, 0.45, accent, Vector3(0.2, 1.2, 0.15), -1.0, 16))
			root.add_child(cyl(0.32, 0.06, base.darkened(0.3), Vector3(0.2, 1.68, 0.15)))
		"grill":
			root.add_child(box(Vector3(1.2, 0.05, 0.75), Color("#2B2D42"), Vector3(0, 0.96, 0)))
			root.add_child(box(Vector3(0.9, 0.03, 0.45), accent, Vector3(0, 0.99, 0), 1.0))
			root.add_child(cyl(0.07, 0.7, base.darkened(0.2), Vector3(-0.5, 1.3, 0.35)))
			root.add_child(cyl(0.07, 0.7, base.darkened(0.2), Vector3(0.5, 1.3, 0.35)))
		"cloud_oven":
			# A rounded oven with a little smooth cloud puffing from its chimney.
			root.add_child(box(Vector3(1.1, 0.62, 0.72), base.darkened(0.1), Vector3(0, 1.25, 0.12)))
			root.add_child(box(Vector3(0.72, 0.32, 0.04), accent, Vector3(0, 1.24, -0.25), 1.2))
			root.add_child(cyl(0.1, 0.28, base.darkened(0.3), Vector3(0.38, 1.7, 0.25)))
			for c: Array in [[Vector3(0.38, 1.98, 0.25), 0.17], [Vector3(0.24, 2.03, 0.25), 0.13], [Vector3(0.52, 2.02, 0.22), 0.12], [Vector3(0.4, 2.13, 0.27), 0.11]]:
				var puff := ball(float(c[1]), Color("#FBF8FF"), c[0], 0.85, 0.25)
				(puff.mesh as SphereMesh).radial_segments = 18
				(puff.mesh as SphereMesh).rings = 9
				root.add_child(puff)
		"oven":
			root.add_child(box(Vector3(1.1, 0.7, 0.75), base.darkened(0.15), Vector3(0, 1.3, 0.1)))
			root.add_child(box(Vector3(0.7, 0.35, 0.04), accent, Vector3(0, 1.28, -0.27), 1.2))
			root.add_child(cyl(0.12, 0.5, base.darkened(0.3), Vector3(0.35, 1.9, 0.25)))
		"tap":
			root.add_child(box(Vector3(1.3, 1.0, 0.45), accent, Vector3(0, 1.4, 0.25)))
			root.add_child(box(Vector3(1.0, 0.4, 0.05), Color("#BDE0FE"), Vector3(0, 1.55, 0.01), 0.4))
			for i in 3:
				root.add_child(cyl(0.05, 0.16, base, Vector3(-0.35 + i * 0.35, 1.0, -0.05)))
		"press":
			root.add_child(box(Vector3(0.12, 0.9, 0.12), base.darkened(0.3), Vector3(-0.5, 1.35, 0.2)))
			root.add_child(box(Vector3(0.12, 0.9, 0.12), base.darkened(0.3), Vector3(0.5, 1.35, 0.2)))
			root.add_child(box(Vector3(1.15, 0.18, 0.5), accent, Vector3(0, 1.7, 0.2)))
			root.add_child(box(Vector3(0.7, 0.15, 0.4), base.darkened(0.15), Vector3(0, 1.2, 0.2)))
		"dome":
			root.add_child(ball(0.45, Color("#BDE0FE"), Vector3(0.1, 1.0, 0.1), 0.8, 0.2))
			root.add_child(ball(0.18, accent, Vector3(0.1, 1.05, 0.1), 1.0, 0.8))
		"crystal":
			for i in 3:
				var cr := cyl(0.12, 0.6 - i * 0.12, accent, Vector3(-0.3 + i * 0.3, 1.2 - i * 0.06, 0.2), 0.0, 5)
				cr.material_override = Palette.mat(accent, 1.2)
				root.add_child(cr)
		"coil":
			for i in 4:
				var tor := TorusMesh.new()
				tor.inner_radius = 0.22
				tor.outer_radius = 0.28
				tor.rings = 16
				tor.ring_segments = 6
				root.add_child(_mi(tor, accent, Vector3(0.25, 1.05 + i * 0.12, 0.15), 0.8))
			root.add_child(ball(0.12, Color("#FFF3B0"), Vector3(0.25, 1.62, 0.15), 1.0, 3.0))
		"mixer":
			root.add_child(cyl(0.28, 0.4, Color("#BDE0FE"), Vector3(0.25, 1.15, 0.1), 0.34))
			root.add_child(cyl(0.22, 0.25, accent, Vector3(0.25, 1.08, 0.1)))
			root.add_child(box(Vector3(0.18, 0.6, 0.2), base.darkened(0.25), Vector3(-0.35, 1.25, 0.25)))
		"belt":
			root.add_child(box(Vector3(1.3, 0.06, 0.6), Color("#2B2D42"), Vector3(0, 0.97, 0)))
			for i in 5:
				root.add_child(box(Vector3(0.06, 0.07, 0.6), accent, Vector3(-0.5 + i * 0.25, 0.99, 0)))
			root.add_child(box(Vector3(0.3, 0.6, 0.3), base.darkened(0.2), Vector3(0.55, 1.3, 0.25)))
	return root


# --- Aliens (≈1 m, facing -Z like the Blender ones) ---------------------------------

static func species(id: String, spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var col := _c(spec, "color", "#8ECAE6")
	var belly := _c(spec, "belly", "#FFF4E0")
	var s := float(spec.get("size", 1.0))
	var eye_y := 0.55
	var face_z := -0.33
	match str(spec.get("body", "blob")):
		"blob":
			root.add_child(ball(0.4, col, Vector3(0, 0.36, 0), 0.9))
			root.add_child(ball(0.26, belly, Vector3(0, 0.3, -0.18), 0.8))
			eye_y = 0.5
			face_z = -0.33
		"tall":
			root.add_child(cyl(0.2, 0.95, col, Vector3(0, 0.55, 0), 0.15))
			root.add_child(ball(0.21, col, Vector3(0, 1.05, 0)))
			root.add_child(box(Vector3(0.14, 0.1, 0.24), belly, Vector3(-0.1, 0.05, -0.04)))
			root.add_child(box(Vector3(0.14, 0.1, 0.24), belly, Vector3(0.1, 0.05, -0.04)))
			eye_y = 1.05
			face_z = -0.18
		"squat":
			root.add_child(cyl(0.38, 0.55, col, Vector3(0, 0.3, 0), 0.32))
			root.add_child(ball(0.32, col, Vector3(0, 0.58, 0), 0.6))
			root.add_child(cyl(0.28, 0.3, belly, Vector3(0, 0.3, -0.12), 0.24))
			eye_y = 0.62
			face_z = -0.28
		"crab":
			root.add_child(ball(0.38, col, Vector3(0, 0.4, 0), 0.6))
			for x in [-1.0, 1.0]:
				root.add_child(ball(0.13, col.darkened(0.1), Vector3(x * 0.46, 0.45, -0.18), 0.8))
				root.add_child(ball(0.08, col.darkened(0.1), Vector3(x * 0.55, 0.55, -0.3)))
				for k in 3:
					var leg := cyl(0.03, 0.3, col.darkened(0.2), Vector3(x * (0.25 + k * 0.08), 0.12, 0.08 * k), 0.02)
					leg.rotation.z = x * 0.6
					root.add_child(leg)
			eye_y = 0.72
			face_z = -0.2
		"jelly":
			root.add_child(ball(0.38, col, Vector3(0, 0.62, 0), 0.75, 0.4))
			for i in 6:
				var a := TAU * i / 6.0
				root.add_child(cyl(0.035, 0.45, col.lightened(0.2), Vector3(cos(a) * 0.22, 0.25, sin(a) * 0.22), 0.015))
			eye_y = 0.66
			face_z = -0.3
		"fish":
			var body := ball(0.34, col, Vector3(0, 0.55, 0))
			body.scale = Vector3(0.85, 1.0, 1.2)
			root.add_child(body)
			root.add_child(ball(0.22, belly, Vector3(0, 0.48, -0.16), 0.9))
			var tail := cyl(0.18, 0.08, col.darkened(0.15), Vector3(0, 0.6, 0.46), 0.0, 3)
			tail.rotation.x = PI * 0.5
			root.add_child(tail)
			root.add_child(box(Vector3(0.06, 0.25, 0.3), col.darkened(0.15), Vector3(0, 0.9, 0.05)))
			eye_y = 0.62
			face_z = -0.32
		"orb":
			root.add_child(ball(0.36, col, Vector3(0, 0.75, 0), 1.0, 0.6))
			root.add_child(cyl(0.12, 0.35, col.darkened(0.25), Vector3(0, 0.2, 0), 0.04))
			eye_y = 0.78
			face_z = -0.32
		"cone":
			root.add_child(cyl(0.38, 1.0, col, Vector3(0, 0.5, 0), 0.08))
			root.add_child(ball(0.12, col.lightened(0.2), Vector3(0, 1.02, 0)))
			root.add_child(cyl(0.3, 0.25, belly, Vector3(0, 0.25, -0.06), 0.26))
			eye_y = 0.7
			face_z = -0.22
	var eyes := int(spec.get("eyes", 2))
	for i in eyes:
		var x := (float(i) - float(eyes - 1) * 0.5) * 0.16
		root.add_child(ball(0.075, Color.WHITE, Vector3(x, eye_y, face_z)))
		root.add_child(ball(0.04, Color("#1A1A22"), Vector3(x, eye_y, face_z - 0.055)))
	var top := eye_y + 0.25
	match str(spec.get("extra", "")):
		"antenna":
			for x in [-0.1, 0.1]:
				root.add_child(cyl(0.02, 0.3, col.darkened(0.2), Vector3(x, top + 0.1, 0)))
				root.add_child(ball(0.05, _c(spec, "belly", "#FFC93C"), Vector3(x, top + 0.27, 0), 1.0, 1.2))
		"horns":
			for x in [-0.15, 0.15]:
				var h := cyl(0.06, 0.22, Color("#FFF4E0"), Vector3(x, top + 0.02, 0), 0.0)
				h.rotation.z = -x * 2.5
				root.add_child(h)
		"fins":
			for x in [-1.0, 1.0]:
				var f := cyl(0.14, 0.04, col.darkened(0.15), Vector3(x * 0.38, 0.5, 0), 0.0, 3)
				f.rotation.z = x * 1.2
				root.add_child(f)
		"shell":
			root.add_child(ball(0.36, _c(spec, "belly", "#F4A261"), Vector3(0, 0.55, 0.22), 0.8))
		"crown":
			root.add_child(cyl(0.16, 0.1, Palette.COIN_GOLD, Vector3(0, top, 0), -1.0, 8))
			for i in 5:
				var a := TAU * i / 5.0
				root.add_child(cyl(0.035, 0.1, Palette.COIN_GOLD, Vector3(cos(a) * 0.13, top + 0.09, sin(a) * 0.13), 0.0, 6))
		"leaf":
			var leaf := ball(0.14, Color("#5C9E5C"), Vector3(0.04, top + 0.04, 0), 0.35)
			leaf.rotation.z = 0.5
			root.add_child(leaf)
			root.add_child(cyl(0.02, 0.12, Color("#3F6E3F"), Vector3(0, top - 0.04, 0)))
		"spikes":
			for i in 5:
				var a := -0.9 + i * 0.45
				var sp := cyl(0.05, 0.18, col.darkened(0.25), Vector3(sin(a) * 0.18, top - 0.05 + cos(a) * 0.06, 0.08), 0.0, 6)
				sp.rotation.z = -a
				root.add_child(sp)
		"halo":
			var tor := TorusMesh.new()
			tor.inner_radius = 0.14
			tor.outer_radius = 0.19
			tor.rings = 20
			tor.ring_segments = 6
			root.add_child(_mi(tor, Color("#FFF3B0"), Vector3(0, top + 0.12, 0), 2.0))
		"ears":
			for x in [-1.0, 1.0]:
				root.add_child(ball(0.11, col, Vector3(x * 0.24, top - 0.02, 0.02), 1.3))
	root.scale = Vector3.ONE * s
	return root
