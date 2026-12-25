class_name ToyBuilder
extends RefCounted
## Specs for the code-built stalls of planets 5+, read from the planet config
## ("looks": {"station": {id: {"base", "accent", "top"}}}); StallBuilder draws
## them. A Blender .glb with the same name in assets/models still wins
## (ModelFactory checks it first). Food is in FoodBuilder, aliens in
## AlienBuilder.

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


# --- Stations (≈1.4 × 1 m, facing -Z) ---------------------------------------------

static func station(id: String, spec: Dictionary) -> Node3D:
	return StallBuilder.build(id, spec)
