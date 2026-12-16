class_name ZoneFloor
extends HeatFloor
## The lane twist for planets 5+, described entirely in the planet config
## under its twist id (e.g. planet_coral.json "tides"). Same lanes and
## Calm → Warning → Active cycle as Magma Market's heat tiles (HeatFloor);
## what an active lane does to the captain is the twist's "effect" (see
## ZoneTwist): slow (tides, goo), push (wind, currents, belts), boost (sugar
## lanes), stun (lightning) or bounce. A lane's "pipe" unlock covers it for
## good (boardwalks, windbreaks, grounding rods...).
## Visuals: one overlay with a themed animated pattern per "style".

const STYLES := {"ripples": 0, "streaks": 1, "sparks": 2, "chevrons": 3, "bubbles": 4, "glitter": 5}

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D level_tex : filter_linear, repeat_disable;
uniform vec2 area = vec2(20.0, 16.0);
uniform vec4 calm_color : source_color = vec4(0.4, 0.6, 0.7, 1.0);
uniform vec4 active_color : source_color = vec4(0.1, 0.5, 0.8, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 cover_color : source_color = vec4(0.6, 0.45, 0.3, 1.0);
uniform int pattern = 0;
uniform vec2 flow = vec2(1.0, 0.0);
float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
void fragment() {
	float m = texture(mask, UV).r;
	if (m < 0.04) { discard; }
	vec4 L = texture(level_tex, UV);
	float level = clamp(L.g, 0.0, 1.0);
	float covered = L.b;
	vec2 p = (UV - 0.5) * area;
	float t = TIME;
	float pat = 0.0;
	if (pattern == 0) {        // ripples
		pat = smoothstep(0.88, 1.0, sin(length(p - floor(p / 2.0) * 2.0 - 1.0) * 12.0 - t * 3.0)) * 0.55;
	} else if (pattern == 1) { // wind streaks
		vec2 q = vec2(dot(p, flow), dot(p, vec2(-flow.y, flow.x)));
		pat = smoothstep(0.85, 1.0, sin(q.y * 6.0 + hash(floor(q * vec2(0.5, 3.0))) * 6.0)) * smoothstep(0.3, 1.0, fract(q.x * 0.25 - t * 1.6));
	} else if (pattern == 2) { // sparks
		vec2 c = floor(p * 3.0 + vec2(t * 7.0, 0.0));
		pat = step(0.93, hash(c + floor(t * 9.0)));
	} else if (pattern == 3) { // chevrons
		vec2 q = vec2(dot(p, flow), dot(p, vec2(-flow.y, flow.x)));
		pat = smoothstep(0.55, 0.7, fract(q.x * 0.9 - abs(q.y) * 0.6 - t * 1.2));
	} else if (pattern == 4) { // goo bubbles
		vec2 c = floor(p * 2.0);
		vec2 f = fract(p * 2.0) - 0.5;
		float r = 0.12 + 0.2 * fract(hash(c) + t * 0.4);
		pat = smoothstep(r, r - 0.05, length(f)) * step(0.55, hash(c + 3.1));
	} else {                   // glitter
		vec2 c = floor(p * 4.0);
		pat = step(0.9, hash(c)) * (0.5 + 0.5 * sin(t * 6.0 + hash(c) * 20.0));
	}
	vec3 col = mix(calm_color.rgb, active_color.rgb, level) + accent.rgb * pat * (0.25 + level * 0.6);
	float alpha = smoothstep(0.04, 0.5, m) * mix(0.55, 0.92, level);
	col = mix(col, cover_color.rgb, step(0.5, covered));
	alpha = mix(alpha, smoothstep(0.04, 0.5, m) * 0.95, step(0.5, covered));
	ALBEDO = col;
	ALPHA = alpha;
}
"""

var twist_id: String = ""
var effect: String = "slow"
var _mat: ShaderMaterial


func _ready() -> void:
	twist_id = _find_twist_id()
	effect = str(BalanceDB.get_planet_value(twist_id, {}).get("effect", "slow"))
	super()
	add_to_group("zone_floor")


## The planet's twist whose config has "lanes" and an "effect".
func _find_twist_id() -> String:
	var t: Dictionary = BalanceDB.get_planet_value("twists", {})
	for key in ["new", "returning"]:
		var id := str(t.get(key, ""))
		var cfg: Variant = BalanceDB.get_planet_value(id, null)
		if cfg is Dictionary and (cfg as Dictionary).has("effect"):
			return id
	return "zone"


func _config_key() -> String:
	return twist_id


## Only hazards hold the robots back; push and boost lanes they just cross.
func blocks(from: Vector3, dir: Vector3) -> bool:
	if effect in ["push", "boost"]:
		return false
	return super(from, dir)


## The direction an active lane pushes (its "dir", or along the lane).
func lane_dir(world_pos: Vector3) -> Vector3:
	var cell := cell_of(world_pos)
	if not _cell_lane.has(cell):
		return Vector3.ZERO
	var lane: Dictionary = lanes[_cell_lane[cell]]
	var src: Dictionary = (_cfg.get("lanes", []) as Array)[_cell_lane[cell]]
	if src.has("dir"):
		var d: Array = src["dir"]
		return Vector3(float(d[0]), 0, float(d[1])).normalized()
	var cells: Array[Vector2i] = lane["cells"]
	if cells.size() < 2:
		return Vector3.RIGHT
	return (cell_center(cells[cells.size() - 1]) - cell_center(cells[0])).normalized()


func _build_skin() -> void:
	var area := Vector2(size_tiles) * tile_size
	var mi := MeshInstance3D.new()
	mi.name = "ZoneSkin"
	var pm := PlaneMesh.new()
	pm.size = area
	mi.mesh = pm
	mi.position.y = 0.008
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	var look: Dictionary = _cfg.get("look", {})
	_mat.set_shader_parameter("area", area)
	_mat.set_shader_parameter("calm_color", Color(str(look.get("calm", "#5FA8CF"))))
	_mat.set_shader_parameter("active_color", Color(str(look.get("active", "#1E6FA8"))))
	_mat.set_shader_parameter("accent", Color(str(look.get("accent", "#FFFFFF"))))
	_mat.set_shader_parameter("cover_color", Color(str(look.get("cover", "#A47148"))))
	_mat.set_shader_parameter("pattern", int(STYLES.get(str(look.get("style", "ripples")), 0)))
	var flow: Array = look.get("flow", [1, 0])
	_mat.set_shader_parameter("flow", Vector2(float(flow[0]), float(flow[1])).normalized())
	mi.material_override = _mat
	add_child(mi)
	var cells := {}
	for cell: Vector2i in _cell_lane:
		cells[cell] = Color(1, 0, 0, 1)
		_tiles[cell] = {}
		shown_heat[cell] = 0.1
	_mat.set_shader_parameter("mask", FloorSkin.mask_texture(size_tiles, cells))
	_heat_img = Image.create(size_tiles.x, size_tiles.y, false, Image.FORMAT_RGBA8)
	_heat_img.fill(Color(0, 0, 0, 1))
	_heat_tex = ImageTexture.create_from_image(_heat_img)
	_mat.set_shader_parameter("level_tex", _heat_tex)


## Covers a lane for good: a row of planks/plates in the cover colour.
func _lay_pipe(lane_index: int, animate: bool) -> void:
	if _piped.has(lane_index):
		return
	_piped[lane_index] = true
	var look: Dictionary = _cfg.get("look", {})
	var col := Color(str(look.get("cover", "#A47148")))
	var root := Node3D.new()
	root.name = "Cover_" + str(lanes[lane_index]["id"])
	add_child(root)
	for c: Vector2i in lanes[lane_index]["cells"]:
		var centre := to_local(cell_center(c))
		for k in 3:
			var plank := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(tile_size * 0.92, 0.07, tile_size * 0.28)
			plank.mesh = b
			plank.material_override = Palette.mat(col.darkened(0.08 * float(k % 2)))
			plank.position = centre + Vector3(0, 0.04, (float(k) - 1.0) * tile_size * 0.31)
			plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(plank)
		_set_cell_heat(c, 0.0, true)
	if _heat_tex:
		_heat_tex.update(_heat_img)
	if animate:
		Juice.drop_in(root, 1.5)
