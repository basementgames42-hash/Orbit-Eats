extends SceneTree
## Renders the engine boot splash (assets/icon/boot_splash.png, 1080×1920):
## the boot screens' space background with the ORBIT EATS title, so the very
## first frame (and the web page's download screen) already looks like the
## game instead of Godot's default logo.
##   godot --path . --audio-driver Dummy -s res://tools/make_boot_splash.gd -- --no-save
## (Needs a window to render; it closes itself.)

const OUT := "res://assets/icon/boot_splash.png"


func _initialize() -> void:
	# Loaded at runtime: naming the Boot class directly would compile it
	# before the autoloads exist.
	await process_frame
	var boot_script: GDScript = load("res://scripts/boot/boot.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(1080, 1920)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var ui := Control.new()
	ui.theme = preload("res://assets/ui/theme.tres")
	ui.size = Vector2(1080, 1920)
	vp.add_child(ui)
	var bg := BootBackground.new()
	bg.size = ui.size
	ui.add_child(bg)
	# A moment with no shooting star crossing the title.
	(bg.material as ShaderMaterial).set_shader_parameter("time_offset", 2.5)
	var box := VBoxContainer.new()
	box.position = Vector2.ZERO
	box.size = Vector2(1080, 1920 - float(boot_script.SKY_BOTTOM_MARGIN))
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 36)
	ui.add_child(box)
	box.add_child(boot_script.make_title())
	var sub := Label.new()
	sub.text = "A diner at the edge of space"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 44)
	sub.add_theme_color_override("font_color", Palette.COIN_GOLD)
	box.add_child(sub)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var err := img.save_png(OUT)
	print("boot splash written: ", OUT, " (", img.get_width(), "x", img.get_height(), ") err=", err)
	quit(0 if err == OK else 1)
