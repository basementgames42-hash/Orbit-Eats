class_name ChefHat
extends RefCounted
## The captain's chef hat, rebuilt in code. The Blender captain's hat is three
## stacked white blobs (it read as a snowman), merged into the head mesh. We
## cut those triangles out (white and blue faces above the face) and add a
## proper toque: a straight band with the blue stripe and a puffy, pleated
## crown. It uses palette swatches, so the character pass smooths and
## outlines it like the rest of the model. Top stays at ≈1.55 m, where hat
## cosmetics expect it.

const CUT_ABOVE := 0.97
const WHITE_UV := Vector2(0.19, 0.19)
const BLUE_UV := Vector2(0.44, 0.44)

static var _head_cache: Dictionary = {}  # source mesh -> trimmed mesh
static var _hat_mesh: ArrayMesh


static func rebuild(head: MeshInstance3D) -> void:
	if head == null or head.mesh == null or head.has_meta(&"chef_hat"):
		return
	head.set_meta(&"chef_hat", true)
	if not _head_cache.has(head.mesh):
		_head_cache[head.mesh] = _trim(head.mesh)
	head.mesh = _head_cache[head.mesh]
	var hat := MeshInstance3D.new()
	hat.name = "chef_hat"
	hat.mesh = _hat()
	hat.material_override = head.material_override if head.material_override else ModelFactory.palette_material()
	head.add_child(hat)


static func _is_hat_uv(uv: Vector2) -> bool:
	return uv.distance_to(WHITE_UV) < 0.04 or uv.distance_to(BLUE_UV) < 0.04


## The head mesh without the old hat's triangles.
static func _trim(mesh: Mesh) -> Mesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			for i in verts.size():
				idx.append(i)
		var keep := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			# Old-hat faces: all hat colours, reaching above the face.
			# Away from the face (z < 0.12) the cut can go lower: nothing
			# else there is white.
			var hat := not uvs.is_empty()
			var high := false
			var low_back := true
			for k in 3:
				var v := idx[t + k]
				high = high or verts[v].y >= CUT_ABOVE
				low_back = low_back and verts[v].z < 0.1 and verts[v].y >= 0.78
				if not uvs.is_empty() and not _is_hat_uv(uvs[v]):
					hat = false
			hat = hat and (high or low_back)
			if not hat:
				keep.append(idx[t])
				keep.append(idx[t + 1])
				keep.append(idx[t + 2])
		arr[Mesh.ARRAY_INDEX] = keep
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out


## Band + stripe + a crown of puffs, one mesh with flat palette UVs.
static func _hat() -> ArrayMesh:
	if _hat_mesh:
		return _hat_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var band := CylinderMesh.new()
	band.top_radius = 0.262
	band.bottom_radius = 0.3
	band.height = 0.27
	band.radial_segments = 28
	band.rings = 2
	_add(st, band, Transform3D(Basis(), Vector3(0, 1.115, 0)), WHITE_UV)
	var stripe := CylinderMesh.new()
	stripe.top_radius = 0.296
	stripe.bottom_radius = 0.306
	stripe.height = 0.065
	stripe.radial_segments = 28
	stripe.rings = 1
	_add(st, stripe, Transform3D(Basis(), Vector3(0, 1.01, 0)), BLUE_UV)
	# Crown: six pleated puffs round a taller middle one.
	for i in 6:
		var a := TAU * i / 6.0
		var puff := SphereMesh.new()
		puff.radius = 0.16
		puff.height = 0.3
		puff.radial_segments = 16
		puff.rings = 8
		_add(st, puff, Transform3D(Basis(), Vector3(cos(a) * 0.17, 1.33, sin(a) * 0.17)), WHITE_UV)
	var top := SphereMesh.new()
	top.radius = 0.2
	top.height = 0.34
	top.radial_segments = 18
	top.rings = 9
	_add(st, top, Transform3D(Basis(), Vector3(0, 1.39, 0)), WHITE_UV)
	st.generate_normals()
	_hat_mesh = st.commit()
	return _hat_mesh


static func _add(st: SurfaceTool, prim: PrimitiveMesh, xf: Transform3D, uv: Vector2) -> void:
	var arr := prim.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in idx:
		st.set_uv(uv)
		st.add_vertex(xf * verts[i])
