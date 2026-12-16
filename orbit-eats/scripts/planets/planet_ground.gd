class_name PlanetGround
extends RefCounted
## Dresses a planet scene's "Outside" disc (the ground around the diner)
## with the planet_ground shader: soft two-tone patches, fine grain and a
## surface style per planet (craters, snow drifts, lava cracks, sand
## ripples, soft mottling), fading darker at the rim. The old flat crater
## discs are hidden. The colour comes from the disc's existing material, so
## every planet keeps its own tint. A planet config can override with
## "ground": {"style": 0-4, "accent": "#hex", "glow": "#hex"}.

const SHADER := preload("res://assets/shaders/planet_ground.gdshader")
const STYLES := {
	"moon": 0, "volt": 0, "gear": 0, "horizon": 0,
	"ice": 1, "prism": 1,
	"lava": 2,
	"dune": 3, "coral": 3,
}


static func apply(root: Node) -> void:
	if root == null:
		return
	var outside := root.get_node_or_null("Outside") as MeshInstance3D
	if outside == null:
		return
	var base := Color(0.4, 0.4, 0.45)
	var old := outside.get_surface_override_material(0)
	if old == null:
		old = outside.material_override
	if old is StandardMaterial3D:
		base = (old as StandardMaterial3D).albedo_color
	var cfg: Dictionary = BalanceDB.get_planet_value("ground", {})
	var style := int(cfg.get("style", STYLES.get(BalanceDB.current_planet_id, 4)))
	var accent := Color(str(cfg["accent"])) if cfg.has("accent") else base.lightened(0.14)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("accent_color", accent)
	mat.set_shader_parameter("glow_color", Color(str(cfg.get("glow", "#FF7A1A"))))
	mat.set_shader_parameter("style", style)
	var cyl := outside.mesh as CylinderMesh
	if cyl:
		mat.set_shader_parameter("disc_radius", cyl.top_radius)
	mat.set_shader_parameter("disc_centre", Vector2(outside.global_position.x, outside.global_position.z))
	outside.set_surface_override_material(0, mat)
	outside.material_override = null
	for c in root.get_children():
		if c is MeshInstance3D and str(c.name).begins_with("OutsideCrater"):
			(c as MeshInstance3D).visible = false
