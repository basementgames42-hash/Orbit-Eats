class_name PropKit
extends RefCounted
## Builds clean, rounded toy props in code and merges each one into a single
## mesh, so a stall or a palm tree is one draw call instead of thirty.
##
##   var k := PropKit.new()
##   k.box(Vector3(1.4, 0.8, 1.0), Vector3(0, 0.4, 0), Color.RED)
##   k.ball(0.2, Vector3(0, 1.0, 0), Color.WHITE)
##   k.commit(parent, "Stall")
##
## Colours are baked into the vertices; `emit` makes a part glow; a colour
## with alpha under 1 goes into a second, see-through surface (glass, jars).
## push()/pop() nest a local frame, for parts that are turned or repeated.
## Shapes are cached by size, and cached() reuses a whole prop.

const SHADER := """
shader_type spatial;
render_mode cull_back;
uniform float ground_ao = 0.0;    // darkens the foot of a prop that stands on the floor
varying float v_ao;
void vertex() {
	// Vertex colours are sRGB; the Mobile renderer lights in linear colour
	// (the web one, Compatibility, works in sRGB all the way).
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
	v_ao = 1.0 - ground_ao * (1.0 - smoothstep(0.0, 0.7, VERTEX.y));
}
void fragment() {
	ALBEDO = COLOR.rgb * v_ao;
	ROUGHNESS = UV.y;
	SPECULAR = 0.4;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = COLOR.rgb * (UV.x + rim * 0.16);
}
"""
const GLASS_SHADER := """
shader_type spatial;
render_mode cull_back, depth_draw_never;
void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.08;
	ALPHA = clamp(COLOR.a + rim * 0.45, 0.0, 1.0);
	EMISSION = COLOR.rgb * (UV.x + rim * 0.35);
}
"""

static var _tpl: Dictionary = {}       # shape key -> [verts, normals, tris as Vector3]
static var _props: Dictionary = {}     # prop key -> ArrayMesh
static var _mats: Dictionary = {}      # "ground" / "plain" / "glass" -> ShaderMaterial
static var _dots: Dictionary = {}      # soft particle meshes and their materials

## One surface being built. The triangle corners are kept as floats so they can
## be offset natively, without a slow script loop.
class Part:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()  # (emission, roughness)
	var tris := PackedVector3Array()

var _solid := Part.new()
var _glass := Part.new()
var _frame := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []
## Roughness for the next shapes (0 = mirror, 1 = chalk).
var rough: float = 0.75
## How finely round parts are cut: 1 for props you stand next to, less for
## things that are small or many at once (customers, food).
var detail: float = 1.0


# --- Local frames -------------------------------------------------------------------

func push(pos: Vector3, rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> void:
	_stack.append(_frame)
	_frame = _frame * Transform3D(Basis.from_euler(rot) * Basis.from_scale(scale), pos)


func pop() -> void:
	_frame = _stack.pop_back()


# --- Shapes -------------------------------------------------------------------------

## A box with rounded-looking edges (a small bevel with blended normals).
func box(size: Vector3, pos: Vector3, color: Color, bevel: float = 0.04, emit: float = 0.0, rot: Vector3 = Vector3.ZERO) -> void:
	_put(_box_shape(size, bevel), pos, rot, Vector3.ONE, color, emit)


func ball(radius: float, pos: Vector3, color: Color, squash: Vector3 = Vector3.ONE, emit: float = 0.0, rot: Vector3 = Vector3.ZERO) -> void:
	_put(_ball_shape(radius * maxf(squash.x, maxf(squash.y, squash.z)), detail), pos, rot, squash * radius, color, emit)


## A cylinder or cone standing on its centre, with softened rims.
func cyl(r_bottom: float, r_top: float, height: float, pos: Vector3, color: Color, emit: float = 0.0,
		rot: Vector3 = Vector3.ZERO, bevel: float = 0.02, seg: int = 0) -> void:
	var h := height * 0.5
	var b := minf(bevel, minf(h * 0.9, maxf(r_bottom, r_top) * 0.5))
	var pts := PackedVector2Array([Vector2(0, -h)])
	if r_bottom > b:
		pts.append(Vector2(r_bottom - b, -h))
	pts.append(Vector2(r_bottom, -h + b))
	pts.append(Vector2(r_top, h - b))
	if r_top > b:
		pts.append(Vector2(r_top - b, h))
	pts.append(Vector2(0, h))
	lathe(pts, pos, color, emit, rot, seg)


## Spins a side profile (x = radius, y = height, bottom to top) round the
## y axis: pots, jars, barrels, posts, domes.
func lathe(profile: PackedVector2Array, pos: Vector3, color: Color, emit: float = 0.0, rot: Vector3 = Vector3.ZERO, seg: int = 0) -> void:
	var r := 0.0
	for p in profile:
		r = maxf(r, p.x)
	if seg <= 0:
		seg = _cut(_segments(r), detail)
	_put(_lathe_shape(profile, seg), pos, rot, Vector3.ONE, color, emit)


## A turned shape like lathe(), cut in `count` slices that take turns with
## `colors`: umbrellas, tent roofs, beach balls, hot-air balloons. A fully
## see-through colour leaves its slice out (an opening).
func gores(profile: PackedVector2Array, count: int, pos: Vector3, colors: Array[Color], rot: Vector3 = Vector3.ZERO, emit: float = 0.0, seg: int = 3) -> void:
	var shape := _lathe_shape(profile, seg, TAU / count)
	push(pos, rot)
	for i in count:
		if colors[i % colors.size()].a > 0.0:
			_put(shape, Vector3.ZERO, Vector3(0, TAU * i / count, 0), Vector3.ONE, colors[i % colors.size()], emit)
	pop()


func torus(ring_r: float, tube_r: float, pos: Vector3, color: Color, emit: float = 0.0, rot: Vector3 = Vector3.ZERO, squash: Vector3 = Vector3.ONE) -> void:
	_put(_torus_shape(ring_r, tube_r, detail), pos, rot, squash, color, emit)


## A round pipe along `points` (smoothed into a curve unless `straight`).
## `r_end` tapers it (tails, horns, branches); -1 keeps it even.
func tube(points: PackedVector3Array, radius: float, color: Color, emit: float = 0.0, r_end: float = -1.0, straight: bool = false, sides: int = 0) -> void:
	_put(_tube_shape(points, radius, radius if r_end < 0.0 else r_end, straight, sides, detail), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, color, emit)


## A flat shape cut from `outline` (x, y), `depth` thick along z with a soft
## edge: stars, gears, fins, letters, signs.
func plate(outline: PackedVector2Array, depth: float, pos: Vector3, color: Color, bevel: float = 0.02, emit: float = 0.0, rot: Vector3 = Vector3.ZERO) -> void:
	_put(_plate_shape(outline, depth, bevel), pos, rot, Vector3.ONE, color, emit)


## A curved leaf, frond, petal or wing growing along +z from `pos`, arching
## by `arc` radians (positive droops), folded by `cup` along its middle.
## Shades from `color` at the stem to `tip`. `teeth` cuts a frilly edge.
func leaf(length: float, width: float, arc: float, pos: Vector3, rot: Vector3, color: Color, tip: Color = Color(0, 0, 0, 0),
		cup: float = 0.15, teeth: int = 0, blunt: float = 1.0) -> void:
	var s := _leaf_shape(length, width, arc, cup, teeth, blunt)
	var t: Color = color if tip.a <= 0.0 else tip
	_put(s, pos, rot, Vector3.ONE, color, 0.0, t)


## A smooth pebble or boulder; `variant` picks its lumps.
func rock(radius: float, pos: Vector3, color: Color, squash: Vector3 = Vector3.ONE, variant: int = 0, rot_y: float = 0.0) -> void:
	_put(_rock_shape(variant % 6), pos, Vector3(0, rot_y, 0), squash * radius, color, 0.0)


## A cut gem or crystal: `sides` flat faces, a pointed top and a stubby foot.
func crystal(radius: float, height: float, pos: Vector3, color: Color, emit: float = 0.0, rot: Vector3 = Vector3.ZERO, sides: int = 6) -> void:
	_put(_crystal_shape(sides), pos, rot, Vector3(radius, height, radius), color, emit)


## A pole with barber stripes (candy canes, fairground posts).
func cane(radius: float, height: float, pos: Vector3, colors: Array[Color], turns: float = 2.0, rot: Vector3 = Vector3.ZERO, strips: int = 6) -> void:
	for i in strips:
		_put(_cane_shape(radius, height, turns, strips, i), pos, rot, Vector3.ONE, colors[i % colors.size()], 0.0)


## A striped shop awning: hangs from its back edge at `pos` (centre), falls
## `drop` over `depth` towards -z and ends in a scalloped fringe.
func awning(width: float, depth: float, drop: float, fringe: float, pos: Vector3, colors: Array[Color], stripes: int, rot: Vector3 = Vector3.ZERO) -> void:
	var w := width / stripes
	var shape := _awning_shape(w, depth, drop, fringe)
	push(pos, rot)
	for i in stripes:
		_put(shape, Vector3(-width * 0.5 + (i + 0.5) * w, 0, 0), Vector3.ZERO, Vector3.ONE, colors[i % colors.size()], 0.0)
	pop()


# --- Handy outlines for plate() -------------------------------------------------------

static func star(points: int, outer: float, inner: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var a := PI * 0.5 + PI * i / points
		out.append(Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	return out


static func gear(teeth: int, outer: float, root: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in teeth:
		var a := TAU * i / teeth
		var s := TAU / teeth
		out.append(Vector2.from_angle(a - s * 0.30) * root)
		out.append(Vector2.from_angle(a - s * 0.20) * outer)
		out.append(Vector2.from_angle(a + s * 0.20) * outer)
		out.append(Vector2.from_angle(a + s * 0.30) * root)
	return out


static func rounded(size: Vector2, radius: float, steps: int = 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var h := size * 0.5
	var r := minf(radius, minf(h.x, h.y))
	for c in 4:
		var mid := Vector2((h.x - r) * (1.0 if c == 0 or c == 3 else -1.0), (h.y - r) * (1.0 if c < 2 else -1.0))
		for i in steps + 1:
			out.append(mid + Vector2.from_angle(PI * 0.5 * (c + float(i) / steps)) * r)
	return out


## A closed, flat path round a rounded rectangle (x, z) at height `y`, for tube().
static func loop(size: Vector2, radius: float, y: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in rounded(size, radius):
		out.append(Vector3(p.x, y, p.y))
	out.append(out[0])
	return out


static func circle(radius: float, seg: int = 20) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in seg:
		out.append(Vector2.from_angle(TAU * i / seg) * radius)
	return out


# --- Finishing ------------------------------------------------------------------------

func is_empty() -> bool:
	return _solid.verts.is_empty() and _glass.verts.is_empty()


## Everything drawn so far as one mesh (a solid surface, then glass).
func mesh(grounded: bool = true) -> ArrayMesh:
	var m := ArrayMesh.new()
	for part: Part in [_solid, _glass]:
		if part.verts.is_empty():
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = part.verts
		a[Mesh.ARRAY_NORMAL] = part.normals
		a[Mesh.ARRAY_COLOR] = part.colors
		a[Mesh.ARRAY_TEX_UV] = part.uvs
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(Array(part.tris.to_byte_array().to_float32_array()))
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, material("glass" if part == _glass else ("ground" if grounded else "plain")))
	return m


## Adds the finished prop to `parent`. `grounded` softly darkens its foot
## (for props whose origin is on the floor).
func commit(parent: Node, prop_name: String = "Prop", shadow: bool = true, grounded: bool = true) -> MeshInstance3D:
	return place(mesh(grounded), parent, prop_name, shadow)


static func place(m: Mesh, parent: Node, prop_name: String = "Prop", shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = prop_name
	mi.mesh = m
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent:
		parent.add_child(mi)
	return mi


## The mesh for `key`, drawn by `draw` (given a PropKit) only the first time.
static func cached(key: String, draw: Callable, grounded: bool = true) -> ArrayMesh:
	if not _props.has(key):
		var k := PropKit.new()
		draw.call(k)
		_props[key] = k.mesh(grounded)
	return _props[key]


static func material(kind: String) -> ShaderMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var sh := Shader.new()
	sh.code = GLASS_SHADER if kind == "glass" else SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	if kind == "ground":
		m.set_shader_parameter("ground_ao", 0.32)
	_mats[kind] = m
	return m


## A soft round particle, `size` metres across, coloured by the emitter
## (`glow` adds light instead of covering what is behind it).
static func dot(size: float, glow: bool = false) -> QuadMesh:
	var key := "dot%.3f%s" % [size, glow]
	if not _dots.has(key):
		var q := QuadMesh.new()
		q.size = Vector2(size, size)
		q.material = dot_material(glow)
		_dots[key] = q
	return _dots[key]


static func dot_material(glow: bool = false) -> StandardMaterial3D:
	var key := "mat%s" % glow
	if not _dots.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		if glow:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = dot_texture()
		_dots[key] = m
	return _dots[key]


## A soft glow that always faces the camera, to sit behind something shiny
## (cheaper than a light, and any number can be on screen).
static func halo(size: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_texture = dot_texture()
	m.albedo_color = color
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


const PUFF_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 way;
void vertex() { way = MODEL_NORMAL_MATRIX * NORMAL; }
void fragment() {
	vec3 c = COLOR.rgb;
	float lit = smoothstep(-0.45, 0.4, dot(normalize(way), normalize(vec3(-0.35, 0.8, 0.5))));
	c *= mix(vec3(0.74, 0.77, 0.88), vec3(1.0), lit);
	if (!OUTPUT_IS_SRGB) { c = pow(c, vec3(2.2)); }
	ALBEDO = c;
}
"""


## A round cartoon puff of smoke or dust, `size` metres across, for particles:
## solid and softly shaded, so it shows up on pale floors too. Let it shrink
## away instead of fading.
static func puff(size: float) -> SphereMesh:
	var key := "puff%.3f" % size
	if not _dots.has(key):
		if not _dots.has("puffmat"):
			var sh := Shader.new()
			sh.code = PUFF_SHADER
			var m := ShaderMaterial.new()
			m.shader = sh
			_dots["puffmat"] = m
		var s := SphereMesh.new()
		s.radius = size * 0.5
		s.height = size
		s.radial_segments = 14
		s.rings = 7
		s.material = _dots["puffmat"]
		_dots[key] = s
	return _dots[key]


## A white disc that fades out towards its edge.
static func dot_texture() -> Texture2D:
	if not _dots.has("tex"):
		var img := Image.create_empty(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				img.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(0.35, 1.0, d)))
		img.generate_mipmaps()
		_dots["tex"] = ImageTexture.create_from_image(img)
	return _dots["tex"]


# --- Adding a shape ---------------------------------------------------------------------

func _put(shape: Array, pos: Vector3, rot: Vector3, scale: Vector3, color: Color, emit: float, tip: Color = Color(0, 0, 0, 0)) -> void:
	var xf := _frame * Transform3D(Basis.from_euler(rot) * Basis.from_scale(scale), pos)
	var part: Part = _glass if color.a < 0.995 else _solid
	var verts: PackedVector3Array = shape[0]
	var normals: PackedVector3Array = shape[1]
	var tris: PackedVector3Array = shape[2]
	var count := verts.size()
	var base := float(part.verts.size())
	part.verts.append_array(xf * verts)
	part.normals.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * normals)
	var cols := PackedColorArray()
	cols.resize(count)
	cols.fill(color)
	if tip.a > 0.0 and shape.size() > 3:
		var w: PackedFloat32Array = shape[3]
		for i in count:
			cols[i] = color.lerp(tip, w[i])
	part.colors.append_array(cols)
	var uv := PackedVector2Array()
	uv.resize(count)
	uv.fill(Vector2(emit, rough))
	part.uvs.append_array(uv)
	# A mirrored frame turns triangles inside out, so swap two corners back.
	var order := Basis.IDENTITY if xf.basis.determinant() > 0.0 else Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	part.tris.append_array(Transform3D(order, Vector3(base, base, base)) * tris)


# --- Shape makers (each built once) --------------------------------------------------------

## `seg` faces thinned out to `d`, always an even number.
static func _cut(seg: int, d: float) -> int:
	return maxi(6, ceili(seg * d * 0.5) * 2)


static func _segments(radius: float) -> int:
	if radius < 0.06:
		return 8
	if radius < 0.16:
		return 12
	if radius < 0.6:
		return 20
	return 32


static func _from_primitive(m: PrimitiveMesh) -> Array:
	var a := m.get_mesh_arrays()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var tris := PackedVector3Array()
	tris.resize(idx.size() / 3)
	for i in tris.size():
		tris[i] = Vector3(idx[i * 3], idx[i * 3 + 1], idx[i * 3 + 2])
	return [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], tris]


## A unit ball, with more faces the bigger it will be drawn.
static func _ball_shape(radius: float, d: float = 1.0) -> Array:
	var seg := _cut(10 if radius < 0.09 else (16 if radius < 0.35 else (24 if radius < 1.2 else 40)), d)
	var key := "ball%d" % seg
	if not _tpl.has(key):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = seg
		s.rings = maxi(4, seg / 2 - 1)
		_tpl[key] = _from_primitive(s)
	return _tpl[key]


static func _torus_shape(ring_r: float, tube_r: float, d: float = 1.0) -> Array:
	var key := "torus%.3f|%.3f|%.2f" % [ring_r, tube_r, d]
	if not _tpl.has(key):
		var t := TorusMesh.new()
		t.inner_radius = maxf(0.0, ring_r - tube_r)
		t.outer_radius = ring_r + tube_r
		t.rings = _cut(14 if ring_r < 0.12 else (22 if ring_r < 0.6 else 40), d)
		t.ring_segments = _cut(8 if tube_r < 0.1 else 14, d)
		_tpl[key] = _from_primitive(t)
	return _tpl[key]


## 24 corners like a plain box, but pulled in by the bevel and joined with
## slim edge faces; the normals blend across them, which reads as round.
static func _box_shape(size: Vector3, bevel: float) -> Array:
	var b := minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.49)
	var key := "box%.3f|%.3f|%.3f|%.3f" % [size.x, size.y, size.z, b]
	if _tpl.has(key):
		return _tpl[key]
	var h := size * 0.5
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	# index[axis][corner]: the copy of a corner that lies on the face of `axis`.
	var at: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for axis in 3:
		for c in 8:
			var s := Vector3(1.0 if c & 1 else -1.0, 1.0 if c & 2 else -1.0, 1.0 if c & 4 else -1.0)
			var p := (h - Vector3.ONE * b) * s
			p[axis] = h[axis] * s[axis]
			var nn := Vector3.ZERO
			nn[axis] = s[axis]
			at[axis].append(v.size())
			v.append(p)
			n.append(nn)
	for axis in 3:
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for side in 2:
			# The flat face.
			var c0 := side << axis
			_quad(t, v, n, at[axis][c0], at[axis][c0 | (1 << u)], at[axis][c0 | (1 << u) | (1 << w)], at[axis][c0 | (1 << w)])
			# The edge shared with the next axis' faces.
			for other in 2:
				var e0 := (side << axis) | (other << u)
				var e1 := e0 | (1 << w)
				_quad(t, v, n, at[axis][e0], at[axis][e1], at[u][e1], at[u][e0])
	for c in 8:
		_tri(t, v, n, at[0][c], at[1][c], at[2][c])
	_tpl[key] = [v, n, t]
	return _tpl[key]


## Adds a triangle, wound so it faces the way its corners' normals point
## (Godot's front faces run clockwise).
static func _tri(t: PackedVector3Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int) -> void:
	var face := (v[b] - v[a]).cross(v[c] - v[a])
	if face.dot(n[a] + n[b] + n[c]) > 0.0:
		t.append(Vector3(a, c, b))
	else:
		t.append(Vector3(a, b, c))


static func _quad(t: PackedVector3Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int, d: int) -> void:
	_tri(t, v, n, a, b, c)
	_tri(t, v, n, a, c, d)


static func _lathe_shape(profile: PackedVector2Array, seg: int, sweep: float = TAU) -> Array:
	var key := "lathe%d|%.3f%s" % [seg, sweep, str(profile)]
	if _tpl.has(key):
		return _tpl[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	var count := profile.size()
	# Each profile segment's outward direction and length.
	var dirs := PackedVector2Array()
	for i in count - 1:
		var d := profile[i + 1] - profile[i]
		dirs.append(Vector2(d.y, -d.x))  # length kept: longer sides pull harder
	for i in count - 1:
		if dirs[i].length_squared() < 0.0000001:
			continue
		var n0 := _blend(dirs, i, -1)
		var n1 := _blend(dirs, i, 1)
		var base := v.size()
		for s in seg + 1:
			var a := sweep * s / seg
			var c := cos(a)
			var z := sin(a)
			v.append(Vector3(c * profile[i].x, profile[i].y, z * profile[i].x))
			n.append(Vector3(c * n0.x, n0.y, z * n0.x))
			v.append(Vector3(c * profile[i + 1].x, profile[i + 1].y, z * profile[i + 1].x))
			n.append(Vector3(c * n1.x, n1.y, z * n1.x))
		for s in seg:
			var q := base + s * 2
			if profile[i].x > 0.0001:
				t.append(Vector3(q, q + 2, q + 1))
			if profile[i + 1].x > 0.0001:
				t.append(Vector3(q + 1, q + 2, q + 3))
	# Fix the winding once for the whole shape.
	if t.size() > 0:
		var f := t[t.size() / 2]
		var face := (v[int(f.y)] - v[int(f.x)]).cross(v[int(f.z)] - v[int(f.x)])
		if face.dot(n[int(f.x)] + n[int(f.y)] + n[int(f.z)]) > 0.0:
			t = Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3.ZERO) * t
	_tpl[key] = [v, n, t]
	return _tpl[key]


## The normal at one end of segment `i`: blended with its neighbour unless
## the corner between them is sharp (more than about 65 degrees).
static func _blend(dirs: PackedVector2Array, i: int, step: int) -> Vector2:
	var own := dirs[i]
	var j := i + step
	if j < 0 or j >= dirs.size() or dirs[j].length_squared() < 0.0000001:
		return own.normalized()
	if own.normalized().dot(dirs[j].normalized()) < 0.42:
		return own.normalized()
	return (own + dirs[j]).normalized()


static func _tube_shape(points: PackedVector3Array, r0: float, r1: float, straight: bool, sides: int, d: float = 1.0) -> Array:
	var key := "tube%.3f|%.3f|%s|%d|%.2f%s" % [r0, r1, straight, sides, d, str(points)]
	if _tpl.has(key):
		return _tpl[key]
	var path := points
	if not straight and points.size() > 2:
		path = PackedVector3Array()
		var last := points.size() - 1
		var steps := maxi(2, roundi(5.0 * d))
		for i in last:
			# Neighbours further off than this piece is long would make it swing
			# out past the corner (a long straight side next to a tight bend).
			var reach := points[i].distance_to(points[i + 1]) * 1.6
			var a := points[i] + (points[maxi(i - 1, 0)] - points[i]).limit_length(reach)
			var b := points[i + 1] + (points[mini(i + 2, last)] - points[i + 1]).limit_length(reach)
			for k in steps:
				path.append(points[i].cubic_interpolate(points[i + 1], a, b, float(k) / steps))
		path.append(points[last])
	if sides <= 0:
		sides = _cut(6 if maxf(r0, r1) < 0.04 else (10 if maxf(r0, r1) < 0.15 else 16), d)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	var count := path.size()
	var fwd := (path[1] - path[0]).normalized()
	var side := fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
	for i in count:
		var dir := (path[mini(i + 1, count - 1)] - path[maxi(i - 1, 0)]).normalized()
		side = (side - dir * side.dot(dir)).normalized()
		var up := side.cross(dir)
		var r := lerpf(r0, r1, float(i) / (count - 1))
		for s in sides:
			var a := TAU * s / sides
			var o := side * cos(a) + up * sin(a)
			v.append(path[i] + o * r)
			n.append(o)
	for i in count - 1:
		for s in sides:
			var a := i * sides + s
			var b := i * sides + (s + 1) % sides
			_quad(t, v, n, a, b, b + sides, a + sides)
	# Rounded ends.
	for e in 2:
		var i := 0 if e == 0 else count - 1
		var dir := ((path[0] - path[1]) if e == 0 else (path[count - 1] - path[count - 2])).normalized()
		var r := r0 if e == 0 else r1
		var tip := v.size()
		v.append(path[i] + dir * r * 0.7)
		n.append(dir)
		for s in sides:
			_tri(t, v, n, i * sides + s, i * sides + (s + 1) % sides, tip)
	_tpl[key] = [v, n, t]
	return _tpl[key]


static func _plate_shape(outline: PackedVector2Array, depth: float, bevel: float) -> Array:
	var key := "plate%.3f|%.3f%s" % [depth, bevel, str(outline)]
	if _tpl.has(key):
		return _tpl[key]
	var pts := outline
	if Geometry2D.is_polygon_clockwise(pts):
		pts = outline.duplicate()
		pts.reverse()
	var count := pts.size()
	var h := depth * 0.5
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	# Outward direction of each edge, then each corner pulled in by the bevel.
	var out := PackedVector2Array()
	for i in count:
		var d := (pts[(i + 1) % count] - pts[i]).normalized()
		out.append(Vector2(d.y, -d.x))
	var inner := PackedVector2Array()
	for i in count:
		var m := out[i] + out[(i + count - 1) % count]
		m = m.normalized() / maxf(0.35, m.normalized().dot(out[i])) if m.length() > 0.001 else out[i]
		inner.append(pts[i] - m * bevel)
	var faces := Geometry2D.triangulate_polygon(inner)
	if faces.is_empty():
		faces = Geometry2D.triangulate_polygon(pts)
	for side: float in [1.0, -1.0]:
		var base := v.size()
		for p in inner:
			v.append(Vector3(p.x, p.y, h * side))
			n.append(Vector3(0, 0, side))
		for f in faces.size() / 3:
			_tri(t, v, n, base + faces[f * 3], base + faces[f * 3 + 1], base + faces[f * 3 + 2])
	# The rim: front face -> outline -> back face, soft across the bevel.
	var zh := maxf(0.0, h - bevel)
	for i in count:
		var j := (i + 1) % count
		var na := out[i]
		var nb := out[i]
		var prev := out[(i + count - 1) % count]
		var next := out[j]
		if prev.dot(out[i]) > 0.6:
			na = (prev + out[i]).normalized()
		if next.dot(out[i]) > 0.6:
			nb = (next + out[i]).normalized()
		var b := v.size()
		v.append(Vector3(pts[i].x, pts[i].y, zh))
		n.append(Vector3(na.x, na.y, 0))
		v.append(Vector3(pts[j].x, pts[j].y, zh))
		n.append(Vector3(nb.x, nb.y, 0))
		v.append(Vector3(pts[j].x, pts[j].y, -zh))
		n.append(Vector3(nb.x, nb.y, 0))
		v.append(Vector3(pts[i].x, pts[i].y, -zh))
		n.append(Vector3(na.x, na.y, 0))
		if zh > 0.0:
			_quad(t, v, n, b, b + 1, b + 2, b + 3)
		_quad(t, v, n, i, j, b + 1, b)
		_quad(t, v, n, count + i, count + j, b + 2, b + 3)
	_tpl[key] = [v, n, t]
	return _tpl[key]


static func _leaf_shape(length: float, width: float, arc: float, cup: float, teeth: int, blunt: float) -> Array:
	var key := "leaf%.3f|%.3f|%.3f|%.3f|%d|%.2f" % [length, width, arc, cup, teeth, blunt]
	if _tpl.has(key):
		return _tpl[key]
	var rows := maxi(7, teeth * 2 + 1)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	var w := PackedFloat32Array()
	var p := Vector3.ZERO
	var spine := PackedVector3Array()
	var up := PackedVector3Array()
	for i in rows:
		var f := float(i) / (rows - 1)
		var a := -arc * f + arc * 0.25
		up.append(Vector3(0, cos(a), -sin(a)))
		spine.append(p)
		p += Vector3(0, sin(a), cos(a)) * length / (rows - 1)
	for side: float in [1.0, -1.0]:
		var base := v.size()
		for i in rows:
			var f := float(i) / (rows - 1)
			var half := width * 0.5 * pow(maxf(0.0, sin(PI * pow(f, 0.62 / blunt))), 0.75)
			if i == 0:
				half = width * 0.1
			if teeth > 0 and i % 2 == 1:
				half *= 0.62
			for k in 3:
				var x := float(k - 1)
				v.append(spine[i] + Vector3(x * half, 0, 0) - up[i] * absf(x) * half * cup * 2.0 - up[i] * (0.012 if side < 0.0 else 0.0))
				n.append((up[i] + Vector3(x * (0.35 + cup), 0, 0)).normalized() * side)
				w.append(f)
		for i in rows - 1:
			for k in 2:
				var q := base + i * 3 + k
				_quad(t, v, n, q, q + 1, q + 4, q + 3)
	_tpl[key] = [v, n, t, w]
	return _tpl[key]


static func _rock_shape(variant: int) -> Array:
	var key := "rock%d" % variant
	if _tpl.has(key):
		return _tpl[key]
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 14
	s.rings = 8
	var shape := _from_primitive(s)
	var v: PackedVector3Array = shape[0]
	var n: PackedVector3Array = shape[1]
	var o := variant * 7.31
	for i in v.size():
		var d := n[i]
		var bump := sin(d.x * 2.3 + o) * 0.10 + sin(d.z * 2.7 + o * 1.7) * 0.10 + sin(d.y * 3.1 + d.x * 1.9 + o * 0.6) * 0.07
		v[i] = d * (1.0 + bump)
	# Fresh normals for the lumpy surface.
	var sums := {}
	for f: Vector3 in shape[2]:
		var a := v[int(f.x)]
		var fn := (v[int(f.z)] - a).cross(v[int(f.y)] - a)
		for c: float in [f.x, f.y, f.z]:
			var pk := (v[int(c)] * 1000.0).round()
			sums[pk] = (sums.get(pk, Vector3.ZERO) as Vector3) + fn
	for i in v.size():
		var sum: Vector3 = sums.get((v[i] * 1000.0).round(), Vector3.ZERO)
		if sum.length() > 0.0:
			n[i] = sum.normalized()
	_tpl[key] = [v, n, shape[2]]
	return _tpl[key]


static func _crystal_shape(sides: int) -> Array:
	var key := "crystal%d" % sides
	if _tpl.has(key):
		return _tpl[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	var rings := [[0.72, 0.0], [1.0, 0.18], [0.86, 0.68]]
	for s in sides:
		var a0 := TAU * s / sides
		var a1 := TAU * (s + 1) / sides
		var mid := (a0 + a1) * 0.5
		for r in 3:
			var lo: Array = rings[r]
			var top: bool = r == 2
			var hi: Array = [0.0, 1.0] if top else rings[r + 1]
			var b := v.size()
			var tilt := (float(lo[0]) - float(hi[0])) / maxf(0.01, float(hi[1]) - float(lo[1]))
			var nn := Vector3(cos(mid), tilt * 0.35, sin(mid)).normalized()
			v.append(Vector3(cos(a0) * lo[0], lo[1], sin(a0) * lo[0]))
			v.append(Vector3(cos(a1) * lo[0], lo[1], sin(a1) * lo[0]))
			v.append(Vector3(cos(a1) * hi[0], hi[1], sin(a1) * hi[0]))
			n.append_array([nn, nn, nn])
			_tri(t, v, n, b, b + 1, b + 2)
			if not top:
				v.append(Vector3(cos(a0) * hi[0], hi[1], sin(a0) * hi[0]))
				n.append(nn)
				_tri(t, v, n, b, b + 2, b + 3)
	_tpl[key] = [v, n, t]
	return _tpl[key]


static func _cane_shape(radius: float, height: float, turns: float, strips: int, strip: int) -> Array:
	var key := "cane%.3f|%.3f|%.2f|%d|%d" % [radius, height, turns, strips, strip]
	if _tpl.has(key):
		return _tpl[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	var rows := maxi(6, int(turns * 14.0))
	for i in rows + 1:
		var f := float(i) / rows
		for k in 3:
			var a := TAU * ((strip + k * 0.5) / strips + turns * f)
			var o := Vector3(cos(a), 0, sin(a))
			v.append(o * radius + Vector3(0, (f - 0.5) * height, 0))
			n.append(o)
	for i in rows:
		for k in 2:
			var q := i * 3 + k
			_quad(t, v, n, q, q + 1, q + 4, q + 3)
	# This strip's wedge of the flat top.
	var c := v.size()
	v.append(Vector3(0, height * 0.5, 0))
	n.append(Vector3.UP)
	for k in 3:
		v.append(v[rows * 3 + k])
		n.append(Vector3.UP)
	_tri(t, v, n, c, c + 1, c + 2)
	_tri(t, v, n, c, c + 2, c + 3)
	_tpl[key] = [v, n, t]
	return _tpl[key]


## One stripe of an awning: a gently rounded slope, then a fringe that ends
## in a half circle. Both sides are built so it reads from below too.
static func _awning_shape(w: float, depth: float, drop: float, fringe: float) -> Array:
	var key := "awn%.3f|%.3f|%.3f|%.3f" % [w, depth, drop, fringe]
	if _tpl.has(key):
		return _tpl[key]
	var line := PackedVector2Array()  # (z, y) down the slope
	for i in 6:
		var f := i / 5.0
		line.append(Vector2(-depth * f, -drop * (f * 0.55 + f * f * 0.45)))
	line.append(Vector2(-depth - 0.015, -drop - fringe * 0.45))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector3Array()
	var last := line.size() - 1
	for side: float in [1.0, -1.0]:
		var base := v.size()
		for i in last + 1:
			var d := (line[mini(i + 1, last)] - line[maxi(i - 1, 0)]).normalized()
			var nn := Vector3(0, -d.x, d.y) * side  # up and forwards
			var push_in := Vector3(0, -0.012, 0.012) if side < 0.0 else Vector3.ZERO
			for x: float in [-0.5, 0.5]:
				v.append(Vector3(x * w, line[i].y, line[i].x) + push_in)
				n.append(nn)
		for i in last:
			var q := base + i * 2
			_quad(t, v, n, q, q + 1, q + 3, q + 2)
		# The half-round end of the fringe.
		var fn := Vector3(0, 0, -side)
		var c := v.size()
		var end := Vector3(0, line[last].y, line[last].x) + (Vector3(0, -0.012, 0.012) if side < 0.0 else Vector3.ZERO)
		v.append(end)
		n.append(fn)
		for k in 7:
			var a := PI * k / 6.0
			v.append(end + Vector3(cos(a) * w * 0.5, -sin(a) * fringe * 0.55, 0))
			n.append(fn)
		for k in 6:
			_tri(t, v, n, c, c + 1 + k, c + 2 + k)
	_tpl[key] = [v, n, t]
	return _tpl[key]
