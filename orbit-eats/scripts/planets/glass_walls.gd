class_name GlassWalls
extends Node3D
## Dresses the diner's boundary walls: each wall's flat translucent slab is
## swapped for a chrome-framed glass railing (base rail, top rail, posts) with
## glass panes that have a tinted body, brighter edges and a slow diagonal
## sheen. Collision is untouched (it lives on the walls' StaticBody3Ds).

const GLASS_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 tint : source_color = vec4(0.66, 0.85, 0.86, 1.0);
uniform float length_m = 10.0;
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	// Brighter towards the frame, clearer in the middle.
	float v = UV.y;
	float edge = smoothstep(0.35, 0.0, v) + smoothstep(0.65, 1.0, v);
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	// A diagonal sheen sliding slowly along the pane.
	float x = UV.x * length_m;
	float band = smoothstep(0.2, 0.0, abs(fract((x - v * 0.8) * 0.18 - TIME * 0.04) - 0.5) - 0.32);
	vec3 col = tint.rgb + vec3(0.25) * band + vec3(0.15) * edge;
	ALBEDO = col;
	ALPHA = clamp(0.14 + edge * 0.18 + fres * 0.25 + band * 0.22, 0.0, 0.7);
}
"""

@export var glass_tint: Color = Color(0.66, 0.85, 0.86, 1.0)
@export var frame_color: Color = Color(0.72, 0.77, 0.82, 1.0)
@export var height: float = 1.15
@export var post_spacing: float = 2.6


func _ready() -> void:
	PlanetGround.apply(get_parent())  # the planet surface around the diner
	for body in get_children():
		var mesh_node := body.get_node_or_null("Mesh") as MeshInstance3D
		if mesh_node == null or not (mesh_node.mesh is BoxMesh):
			continue
		var size: Vector3 = (mesh_node.mesh as BoxMesh).size
		mesh_node.visible = false
		_dress(body as Node3D, size, mesh_node.position)
	_hang_sign()


## A neon diner sign on posts above the back (north) wall, facing the room:
## the planet's "sign_text" (default ORBIT EATS) in glowing letters on a dark
## board framed by a neon tube.
func _hang_sign() -> void:
	var north := get_node_or_null("North") as Node3D
	if north == null:
		return
	var text := str(BalanceDB.get_planet_value("sign_text", "ORBIT EATS"))
	var neon := Color(str(BalanceDB.get_planet_value("sign_color", "#FF5D8F")))
	var root := Node3D.new()
	root.name = "NeonSign"
	root.position = Vector3(0, height + 0.75, 0.05)
	north.add_child(root)
	var w := 0.5 + 0.34 * text.length()
	var h := 0.86
	root.add_child(_box(Vector3(w, h, 0.08), Vector3.ZERO, Palette.mat(Color("#1E1B33"))))
	var tube := Palette.mat(neon, 3.0)
	for y in [-h * 0.5 + 0.06, h * 0.5 - 0.06]:
		root.add_child(_box(Vector3(w - 0.12, 0.05, 0.05), Vector3(0, y, 0.06), tube))
	for x in [-w * 0.5 + 0.06, w * 0.5 - 0.06]:
		root.add_child(_box(Vector3(0.05, h - 0.12, 0.05), Vector3(x, 0, 0.06), tube))
	for x in [-w * 0.32, w * 0.32]:
		root.add_child(_box(Vector3(0.07, 0.75, 0.07), Vector3(x, -h * 0.5 - 0.37, -0.02), Palette.mat(frame_color)))
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.pixel_size = 0.0052
	label.outline_size = 26
	label.modulate = Color(1.6, 1.5, 1.35)  # over-bright, so the glow picks it up
	label.outline_modulate = neon
	label.position = Vector3(0, 0, 0.07)
	label.double_sided = false
	root.add_child(label)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _dress(body: Node3D, size: Vector3, centre: Vector3) -> void:
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var thick := size.z if along_x else size.x
	var root := Node3D.new()
	root.name = "Glass"
	root.position = Vector3(centre.x, 0, centre.z)
	if not along_x:
		root.rotation.y = PI * 0.5
	body.add_child(root)
	var frame := Palette.mat(frame_color)
	# Base and top rails.
	root.add_child(_box(Vector3(length, 0.16, thick + 0.1), Vector3(0, 0.08, 0), Palette.mat(frame_color.darkened(0.25))))
	root.add_child(_box(Vector3(length, 0.07, thick * 0.6), Vector3(0, height, 0), frame))
	# Posts, evenly spaced, ends included.
	var count := maxi(1, roundi(length / post_spacing))
	for i in count + 1:
		var px := -length * 0.5 + length * float(i) / count
		root.add_child(_box(Vector3(0.12, height, 0.16), Vector3(px, height * 0.5, 0), frame))
	# One glass pane along the whole wall.
	var pane := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(length, height - 0.2)
	pane.mesh = qm
	pane.position = Vector3(0, 0.16 + (height - 0.2) * 0.5, 0)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GLASS_SHADER
	mat.shader = sh
	mat.set_shader_parameter("tint", glass_tint)
	mat.set_shader_parameter("length_m", length)
	pane.material_override = mat
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	return mi
